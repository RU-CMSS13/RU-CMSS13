//Megaphone gaming
/obj/vehicle/multitile/proc/use_megaphone()
	set name = "Use Megaphone"
	set desc = "Let's you shout a message to peoples around the vehicle."
	set category = "Vehicle"

	var/mob/living/user = usr
	if(user.client)
		if(user.client?.prefs?.muted & MUTE_IC)
			to_chat(src, SPAN_DANGER("You cannot speak in IC (muted)."))
			return
	if(!ishumansynth_strict(user))
		to_chat(user, SPAN_DANGER("You don't know how to use this!"))
		return
	if(user.silent)
		return

	var/obj/vehicle/multitile/V = user.interactee
	if(!istype(V))
		return

	var/seat
	for(var/vehicle_seat in V.seats)
		if(V.seats[vehicle_seat] == user)
			seat = vehicle_seat
			break
	if(!seat)
		return

	if(world.time < V.next_shout)
		to_chat(user, SPAN_WARNING("You need to wait [(V.next_shout - world.time) / 10] seconds."))
		return

	var/message = tgui_input_text(user, "Shout a message?", "Megaphone", multiline = TRUE)
	if(!message)
		return
	// we know user is a human now, so adjust user for this check
	var/mob/living/carbon/human/humanoid = user
	var/list/new_message = humanoid.handle_speech_problems(message)
	message = new_message[1]
	message = capitalize(message)
	log_admin("[key_name(user)] used a vehicle megaphone to say: >[message]<")

	if(!user.is_mob_incapacitated())
		var/list/mob/listeners = get_mobs_in_view(9,V)
		var/list/mob/langchat_long_listeners = list()
		for(var/mob/listener in listeners)
			if(!ishumansynth_strict(listener) && !isobserver(listener))
				listener.show_message("[V] broadcasts something, but you can't understand it.")
				continue
			listener.show_message("<B>[V]</B> broadcasts, [FONT_SIZE_LARGE("\"[message]\"")]", SHOW_MESSAGE_AUDIBLE) // 2 stands for hearable message
			langchat_long_listeners += listener
		V.langchat_speech(message, langchat_listeners, user.get_default_language())

		V.next_shout = world.time + 10 SECONDS

// The M577, M888 and WY vehicles are independent subtypes. Only their main
// gunner replaces the standard crew mouse handlers. Movie drivers keep theirs.
/obj/vehicle/multitile
	var/apc_shift_fire = FALSE
	/// Actual weapon held down, which can differ from the selected hardpoint.
	var/obj/item/hardpoint/apc_firing_weapon
	var/apc_trigger_button

/obj/vehicle/multitile/proc/start_apc_driver_controls(mob/user)
	if(user.client)
		add_verb(user.client, /obj/vehicle/multitile/proc/switch_hardpoint)
	RegisterSignal(user, COMSIG_MOB_LOGGED_IN, PROC_REF(restore_apc_verbs))

/obj/vehicle/multitile/proc/end_apc_driver_controls(mob/user)
	UnregisterSignal(user, COMSIG_MOB_LOGGED_IN)
	if(user.client)
		remove_verb(user.client, /obj/vehicle/multitile/proc/switch_hardpoint)
	// The next driver must explicitly select the launcher before firing.
	var/obj/item/hardpoint/launcher = active_hp[VEHICLE_DRIVER]
	if(launcher)
		SEND_SIGNAL(launcher, COMSIG_GUN_INTERRUPT_FIRE)
		active_hp[VEHICLE_DRIVER] = null

/obj/vehicle/multitile/proc/start_apc_controls(mob/user)
	apc_shift_fire = FALSE
	if(user.client)
		add_verb(user.client, /obj/vehicle/multitile/proc/toggle_apc_alt_fire)
	RegisterSignal(user, COMSIG_MOB_LOGGED_IN, PROC_REF(restore_apc_verbs))
	RegisterSignal(user, COMSIG_MOB_MOUSEDOWN, PROC_REF(apc_gunner_down))
	RegisterSignal(user, COMSIG_MOB_MOUSEDRAG, PROC_REF(apc_gunner_drag))
	RegisterSignal(user, COMSIG_MOB_MOUSEUP, PROC_REF(apc_gunner_up))
	var/list/available = get_activatable_hardpoints(VEHICLE_GUNNER)
	if(!(active_hp[VEHICLE_GUNNER] in available))
		active_hp[VEHICLE_GUNNER] = apc_other_cannon(null)

/obj/vehicle/multitile/proc/restore_apc_verbs(mob/living/user)
	SIGNAL_HANDLER
	if(!user.client || user.interactee != src)
		return
	if(user == seats[VEHICLE_DRIVER])
		add_seated_verbs(user, VEHICLE_DRIVER)
		add_verb(user.client, /obj/vehicle/multitile/proc/switch_hardpoint)
	else if(user == seats[VEHICLE_GUNNER])
		add_seated_verbs(user, VEHICLE_GUNNER)
		add_verb(user.client, /obj/vehicle/multitile/proc/toggle_apc_alt_fire)

/obj/vehicle/multitile/proc/end_apc_controls(mob/user)
	UnregisterSignal(user, COMSIG_MOB_LOGGED_IN)
	// The parent unregisters all three mouse signals and interrupts the selected gun.
	stop_apc_trigger(active_hp[VEHICLE_GUNNER])
	if(user.client)
		remove_verb(user.client, /obj/vehicle/multitile/proc/toggle_apc_alt_fire)

/obj/vehicle/multitile/proc/toggle_apc_alt_fire()
	set name = "Toggle Middle/Shift Clicking"
	set category = "Vehicle"
	set desc = "Choose middle mouse or Shift + left click to fire the other APC cannon."

	var/mob/user = usr
	var/obj/vehicle/multitile/vehicle = user?.interactee
	if(!istype(vehicle) || !vehicle.has_apc_gunner() || vehicle.seats[VEHICLE_GUNNER] != user)
		return
	vehicle.stop_apc_trigger()
	vehicle.apc_shift_fire = !vehicle.apc_shift_fire
	var/binding = vehicle.apc_shift_fire ? "Shift + left click" : "middle mouse"
	to_chat(user, SPAN_NOTICE("Alternate cannon control: [binding]."))

/obj/vehicle/multitile/proc/apc_other_cannon(obj/item/hardpoint/selected)
	// Never fire a flare automatically, even if it is the only working module.
	for(var/obj/item/hardpoint/weapon in get_activatable_hardpoints(VEHICLE_GUNNER))
		if(weapon == selected)
			continue
		if(istype(weapon, /obj/item/hardpoint/primary/dualcannon) || istype(weapon, /obj/item/hardpoint/secondary/frontalcannon))
			return weapon
	return null

/obj/vehicle/multitile/proc/stop_apc_trigger(obj/item/hardpoint/interrupted_by_caller = null)
	var/obj/item/hardpoint/weapon = apc_firing_weapon
	apc_firing_weapon = null
	apc_trigger_button = null
	if(weapon != interrupted_by_caller && !QDELETED(weapon) && weapon.owner == src)
		SEND_SIGNAL(weapon, COMSIG_GUN_INTERRUPT_FIRE)

/obj/vehicle/multitile/proc/apc_gunner_down(mob/source, atom/object, turf/location, control, params)
	SIGNAL_HANDLER
	if(source != seats[VEHICLE_GUNNER] || source.interactee != src || source.is_mob_incapacitated())
		return
	if(QDELETED(object) || istype(object, /atom/movable/screen) || istype(object, /obj/structure/bed/chair/comfy/vehicle))
		return
	var/turf/target_turf = get_turf(object)
	if(!target_turf || target_turf.z != z || (!isturf(object) && !isturf(object.loc)))
		return
	// #664 sends a modifier list. Master passes the original BYOND parameter string.
	// Keep the original argument when forwarding to the hardpoint.
	var/list/mods = islist(params) ? params : params2list(params)
	if(mods[CTRL_CLICK] || mods[ALT_CLICK] || mods[RIGHT_CLICK] || mods[BUTTON4] || mods[BUTTON5])
		return
	if(mods[MIDDLE_CLICK] && (mods[LEFT_CLICK] || mods[SHIFT_CLICK]))
		return
	var/alternate = apc_shift_fire ? (mods[SHIFT_CLICK] && mods[LEFT_CLICK]) : mods[MIDDLE_CLICK]
	if(!alternate && (!mods[LEFT_CLICK] || mods[SHIFT_CLICK]))
		return

	var/obj/item/hardpoint/weapon = active_hp[VEHICLE_GUNNER]
	if(alternate)
		weapon = apc_other_cannon(weapon)
		if(!weapon)
			to_chat(source, SPAN_WARNING("No other working APC cannon is installed."))
			return COMSIG_MOB_CLICK_CANCELED
	else if(!weapon)
		weapon = apc_other_cannon(null)
		active_hp[VEHICLE_GUNNER] = weapon

	if(QDELETED(weapon) || weapon.owner != src || !uses_apc_gunner(weapon) || weapon.allowed_seat != VEHICLE_GUNNER || !weapon.is_activatable())
		to_chat(source, SPAN_WARNING("Select a working weapon with Change Active Hardpoint."))
		return COMSIG_MOB_CLICK_CANCELED

	// Only one trigger may be active. Releasing Shift first must not leave the gun firing.
	stop_apc_trigger()
	apc_firing_weapon = weapon
	apc_trigger_button = mods[MIDDLE_CLICK] ? MIDDLE_CLICK : LEFT_CLICK
	weapon.start_fire(source, object, location, control, params)
	return COMSIG_MOB_CLICK_CANCELED

/obj/vehicle/multitile/proc/apc_gunner_up(mob/source, atom/object, turf/location, control, params)
	SIGNAL_HANDLER
	if(source != seats[VEHICLE_GUNNER] || !apc_firing_weapon)
		return
	var/list/mods = islist(params) ? params : params2list(params)
	if(mods[BUTTON] && mods[BUTTON] != apc_trigger_button && mods[apc_trigger_button])
		return
	var/obj/item/hardpoint/weapon = apc_firing_weapon
	apc_firing_weapon = null
	apc_trigger_button = null
	if(!QDELETED(weapon) && weapon.owner == src)
		weapon.stop_fire(source, object, location, control, params)
	return COMSIG_MOB_CLICK_CANCELED

/obj/vehicle/multitile/proc/apc_gunner_drag(mob/source, atom/src_object, atom/over_object, turf/src_location, turf/over_location, src_control, over_control, params)
	SIGNAL_HANDLER
	if(source != seats[VEHICLE_GUNNER] || QDELETED(apc_firing_weapon) || apc_firing_weapon.owner != src)
		return
	if(QDELETED(over_object) || istype(over_object, /atom/movable/screen))
		return
	var/turf/target_turf = get_turf(over_object)
	if(!target_turf || target_turf.z != z)
		return
	apc_firing_weapon.change_target(source, src_object, over_object, src_location, over_location, src_control, over_control, params)

/obj/vehicle/multitile/proc/show_apc_controls(mob/user, seat)
	var/guide = "<b>Vehicle tab</b><br>Get Status Info shows vehicle and module condition.<br>"
	switch(seat)
		if(VEHICLE_GUNNER)
			guide += "<br><b>Gunner</b><br>Change Active Hardpoint opens the weapon list. Cycle Active Hardpoint selects the next working module.<br>"
			guide += "Left click fires the selection. Hold and drag to track a target.<br>"
			guide += "Toggle Middle/Shift Clicking switches the other cannon between middle mouse and Shift + left click.<br>"
			guide += "Current alternate control: [apc_shift_fire ? "Shift + left click" : "middle mouse"].<br>"
			guide += "The Vehicle keybinding Change Active Hardpoint cycles weapons and is unbound by default. Shift + left click your seat to return to the vehicle view."
		if(VEHICLE_DRIVER)
			guide += "<br><b>Driver</b><br>Toggle Door Locks controls access. Use Activate Horn or Ctrl + left click to sound the horn.<br>Choose the M-87F with Change Active Hardpoint, then left click to launch a flare."
			if(istype(src, /obj/vehicle/multitile/apc_max))
				guide += "<br>Use Megaphone broadcasts a message outside."
		if(VEHICLE_SUPPORT_GUNNER_ONE, VEHICLE_SUPPORT_GUNNER_TWO)
			guide += "<br><b>Support gunner</b><br>Left click fires the M56. Reload Firing Port Weapon starts a reload after confirmation."
	show_browser(user, guide, "Vehicle Controls Guide", "vehicle_help", width = 620, height = 340)
	onclose(user, "vehicle_help")

/obj/vehicle/multitile/apc/on_set_interaction(mob/user)
	if(seats[VEHICLE_GUNNER] == user)
		start_apc_controls(user)
		return
	if(seats[VEHICLE_DRIVER] == user && has_apc_gunner())
		start_apc_driver_controls(user)
	return ..()

/obj/vehicle/multitile/apc/on_unset_interaction(mob/user)
	if(seats[VEHICLE_GUNNER] == user)
		end_apc_controls(user)
	else if(seats[VEHICLE_DRIVER] == user && has_apc_gunner())
		end_apc_driver_controls(user)
	return ..()

/obj/vehicle/multitile/apc_max/on_set_interaction(mob/user)
	if(seats[VEHICLE_GUNNER] == user)
		start_apc_controls(user)
		return
	if(seats[VEHICLE_DRIVER] == user && has_apc_gunner())
		start_apc_driver_controls(user)
	return ..()

/obj/vehicle/multitile/apc_max/on_unset_interaction(mob/user)
	if(seats[VEHICLE_GUNNER] == user)
		end_apc_controls(user)
	else if(seats[VEHICLE_DRIVER] == user && has_apc_gunner())
		end_apc_driver_controls(user)
	return ..()

/obj/vehicle/multitile/apc_pmc/on_set_interaction(mob/user)
	if(seats[VEHICLE_GUNNER] == user)
		start_apc_controls(user)
		return
	if(seats[VEHICLE_DRIVER] == user && has_apc_gunner())
		start_apc_driver_controls(user)
	return ..()

/obj/vehicle/multitile/apc_pmc/on_unset_interaction(mob/user)
	if(seats[VEHICLE_GUNNER] == user)
		end_apc_controls(user)
	else if(seats[VEHICLE_DRIVER] == user && has_apc_gunner())
		end_apc_driver_controls(user)
	return ..()
