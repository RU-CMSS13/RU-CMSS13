#define BASE_MECHA_MODULES list(\
	/obj/item/hardpoint/walker/hand/left,\
	/obj/item/hardpoint/walker/hand/right,\
	/obj/item/hardpoint/walker/leg/left,\
	/obj/item/hardpoint/walker/leg/right,\
	/obj/item/hardpoint/walker/reactor,\
	/obj/item/hardpoint/walker/reactor/enhanced,\
	/obj/item/hardpoint/walker/reactor/overclocked,\
	/obj/item/hardpoint/walker/head,\
	/obj/item/hardpoint/walker/spinal/powerful_cooling,\
	/obj/item/hardpoint/walker/spinal/artillery,\
	/obj/item/hardpoint/walker/spinal/tactical_missile,\
	/obj/item/hardpoint/walker/spinal/shield,\
	/obj/item/hardpoint/walker/spinal/jetpack,\
	/obj/item/hardpoint/walker/armor/paladin,\
	/obj/item/hardpoint/walker/armor/concussive,\
	/obj/item/hardpoint/walker/armor/caustic,\
	/obj/item/hardpoint/walker/armor/fire,\
	/obj/item/hardpoint/walker/armor/ballistic,\
)
#define BASE_MECHA_GUNS list(/obj/item/weapon/gun/mounted/mecha_wm88, /obj/item/weapon/gun/mounted/mecha_smartgun, /obj/item/weapon/gun/mounted/mecha_shotgun8g, /obj/item/weapon/gun/mounted/mecha_hmg, /obj/item/weapon/gun/flamer/mounted/mecha_flamer, /obj/item/weapon/gun/launcher/grenade/mounted/mecha_grenade_launcher, /obj/item/weapon/gun/mounted/mecha_plasma)

/obj/vehicle/walker
	name = "CW13 \"Enforcer\" Assault Walker"
	desc = "Relatively new combat walker of \"Enforcer\"-series. Unlike its predecessor, \"Carharodon\"-series, slower, but relays on its tough armor and rapid-firing weapons."

	icon = 'code_ru/icons/obj/vehicles/mech.dmi'
	icon_state = "mech_body"

	layer = BIG_XENO_LAYER
	opacity = FALSE
	can_buckle = FALSE

	move_delay = 4
	move_max_momentum = 9
	move_turn_momentum_loss_factor = 0
	move_momentum_build_factor = 2
	var/active_walking_legs = 0
	var/pivot_ready_at = 0
	var/pivot_timer

	hardpoints_allowed = BASE_MECHA_MODULES
	hardpoints_by_slot = list(
		WALKER_HARDPOIN_HEAD = null,
		WALKER_HARDPOIN_LEFT_HAND = null,
		WALKER_HARDPOIN_RIGHT_HAND = null,
		WALKER_HARDPOIN_LEFT_LEG = null,
		WALKER_HARDPOIN_RIGHT_LEG = null,
		WALKER_HARDPOIN_INTERNAL = null,
		WALKER_HARDPOIN_ARMOR = null,
		WALKER_HARDPOIN_SPINAL = null,
	)

	var/list/obj/item/hardpoint/walker/hardpoint_actions = list()

	req_access = list(ACCESS_MARINE_WALKER)
	unacidable = TRUE

	light_range = 8

	pixel_x = -16
	pixel_y = -22

	health = 750
	var/max_health = 750
	/// Max HP of destroyed, detached modules until a replacement is fitted.
	var/list/lost_module_capacity = list()
	var/chassis_destroyed = FALSE
	/// Restore only a pilot marker that was present or requested by the headset.
	var/restore_pilot_blip = FALSE

	var/selected_group = SELECTED_GROUP_HANDS
	/// Only the far arm goes behind the hull in profile.
	var/list/far_arm_images

	dmg_multipliers = list(
		"all" = 1,
		"acid" = 1.5,
		"slash" = 1,
		"bullet" = 0.5,
		"explosive" = 1.5,
		"blunt" = 0.8,
		"fire" = 0.5,
		"abstract" = 1,
	)

	misc_multipliers = list(
		"move" = 1,
		"reactor_buff" = 1,
		"scatter" = 1,
		"fire_delay" = 1,
		"same_guns_debuff" = 1,
	)

	var/list/verbs_list = list(
		/obj/vehicle/walker/proc/get_stats,
		/obj/vehicle/walker/proc/toggle_lights,
		/obj/vehicle/walker/proc/eject_magazine,
		/obj/vehicle/walker/proc/switch_weapons,
		/obj/vehicle/walker/proc/dir_look_lock,
		/obj/vehicle/walker/proc/name_walker,
	)
	var/list/actions_list = list(
		/datum/action/walker/lights,
		/datum/action/walker/eject_magazine,
		/datum/action/walker/get_stats,
		/datum/action/walker/dir_look_lock,
		/datum/action/walker/switch_weapons,
	)

	move_sounds = list(
		'code_ru/sound/vehicle/walker/mecha_step1.ogg',
		'code_ru/sound/vehicle/walker/mecha_step2.ogg',
		'code_ru/sound/vehicle/walker/mecha_step3.ogg',
		'code_ru/sound/vehicle/walker/mecha_step4.ogg',
		'code_ru/sound/vehicle/walker/mecha_step5.ogg',
	)
	turn_sounds = list(
		'code_ru/sound/vehicle/walker/mecha_turn1.ogg',
		'code_ru/sound/vehicle/walker/mecha_turn2.ogg',
		'code_ru/sound/vehicle/walker/mecha_turn3.ogg',
		'code_ru/sound/vehicle/walker/mecha_turn4.ogg',
	)
	flags_atom = FPRINT|USES_HEARING

	var/consume_energy_move = 1
	var/consume_energy_light = 2

	var/leg_pixel_y = 0
	var/legless_pixel_y = -22
	var/override_pixel_y = 0

	var/nickname


//////////////////////////////////////////////////////////////


/datum/admins/proc/spawn_mecha()
	set name = "Spawn Mecha"
	set category = "Admin.Events"

	if(!check_rights(R_ADMIN))
		return

	if(tgui_alert(src, "Are you sure you want start building mecha?", "Confirm", list("Yes", "No")) != "Yes")
		return

	var/obj/vehicle/walker/vessel = new
	for(var/slot in vessel.hardpoints_by_slot)
		var/list/hardpoints_options = list()
		for(var/obj/item/hardpoint/walker/hardpoint as anything in BASE_MECHA_MODULES)
			if(initial(hardpoint.slot) != slot)
				continue
			hardpoints_options += hardpoint

		var/obj/item/hardpoint/walker/selected_hardpoint = tgui_input_list(usr, "Select components for [slot] or skip by selecting nothing", "Mecha component", hardpoints_options)
		if(!selected_hardpoint)
			continue

		selected_hardpoint = new selected_hardpoint
		vessel.add_hardpoint(selected_hardpoint)
		if(selected_hardpoint.mount_class != GUN_MOUNT_MECHA)
			continue

		var/selected_gun = tgui_input_list(usr, "Select weapon for [slot] or skip by selecting nothing", "Mecha weapon", BASE_MECHA_GUNS)
		if(!selected_gun)
			continue

		selected_hardpoint.insert_gun(new selected_gun)

	if(tgui_alert(src, "Are you sure you want to spawn builded mecha?", "Confirm", list("Yes", "No")) != "Yes")
		vessel.moveToNullspace()// Funny issue due to OFFICIAL CM SHITCODE, so I have to nullspace it
		return

	vessel.forceMove(get_turf(usr))
	message_admins("[key_name_admin(usr)] spawned mecha.")


//////////////////////////////////////////////////////////////


/obj/structure/walker_wreckage
	name = "CW13 wreckage"
	desc = "Remains of some unfortunate walker. Completely unrepairable."
	icon = 'code_ru/icons/obj/vehicles/mech.dmi'
	icon_state = "wreck"
	density = TRUE
	anchored = TRUE
	opacity = FALSE
	pixel_x = -16


//////////////////////////////////////////////////////////////


/obj/structure/walker_wreckage/Initialize(mapload)
	. = ..()
	SSminimaps.add_marker(src, MINIMAP_FLAG_USCM, image('code_ru/icons/ui_icons/cw13_blips.dmi', null, "walker_wreck", HIGH_FLOAT_LAYER))

/obj/vehicle/walker/Initialize()
	. = ..()

	// The 64px chassis and its vis_contents are only visible from the anchor tile.
	appearance_flags |= TILE_BOUND
	recalculate_hardpoints()
	START_PROCESSING(SSobj, src)

	mob_overplay = new ()
	shadow_holder = new (src)
	shadow_holder.appearance_flags |= TILE_BOUND

	// Admin assembly starts in nullspace. Register once, after placement on a map.
	if(get_turf(src))
		register_walker_marker()
	else
		RegisterSignal(src, COMSIG_MOVABLE_MOVED, PROC_REF(on_walker_placed))

/obj/vehicle/walker/proc/on_walker_placed()
	SIGNAL_HANDLER
	if(!get_turf(src))
		return
	UnregisterSignal(src, COMSIG_MOVABLE_MOVED)
	register_walker_marker()

/obj/vehicle/walker/proc/register_walker_marker()
	// SSminimaps handles movement, Z changes and deletion of the chassis.
	SSminimaps.add_marker(src, MINIMAP_FLAG_USCM, image('code_ru/icons/ui_icons/cw13_blips.dmi', null, "walker", HIGH_FLOAT_LAYER))

/obj/vehicle/walker/Destroy(force)
	STOP_PROCESSING(SSobj, src)

	var/obj/item/hardpoint/walker/reactor/energy_source = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
	if(energy_source?.reserve_timer)
		deltimer(energy_source.reserve_timer)
		energy_source.reserve_timer = null

	if(seats[VEHICLE_DRIVER])
		seats[VEHICLE_DRIVER].unset_interaction()

	vis_contents.Cut()
	QDEL_NULL(mob_overplay)
	QDEL_NULL(shadow_holder)

	. = ..()

/obj/vehicle/walker/process(delta_time)
	if(light_state)
		var/light_consuming = consume_energy_light * delta_time
		if(!can_consume_energy(light_consuming, TRUE))
			switch_light_state(FALSE, TRUE)
		else
			consume_energy(light_consuming)

	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		selected.on_source_process(delta_time)

	if(seats[VEHICLE_DRIVER])
		var/mob/user = seats[VEHICLE_DRIVER]
		if(user.is_mob_incapacitated())
			visible_message(SPAN_WARNING("Warning, Pilot of [src] are incapacitated, required immediate medical assistance!"))
			return


//////////////////////////////////////////////////////////////
// INTERACTIONS

/obj/vehicle/walker/get_examine_text(mob/user)
	. = ..()

	if(!health)
		. += "It's busted!"
	else if(isobserver(user) || (ishuman(user) && (skillcheck(user, SKILL_ENGINEER, SKILL_ENGINEER_NOVICE) || skillcheck(user, SKILL_VEHICLE, SKILL_VEHICLE_CREWMAN))))
		. += "It's at [round(100 * health / max_health)]% integrity!"

// Only the driver's own open M103 EXT slot grid needs a cockpit exception.
/obj/vehicle/walker/handle_click(mob/living/carbon/human/user, atom/A, params)
	if(user.loc != src || seats[VEHICLE_DRIVER] != user || !istype(A, /atom/movable/screen/storage))
		return ..()
	var/obj/item/storage/belt/tank/walker/rig = user.s_active
	if(!istype(rig) || rig.loc != user || A != rig.boxes)
		return ..()
	if(!params[LEFT_CLICK] || params[ALT_CLICK] || params[SHIFT_CLICK] || params[CTRL_CLICK])
		return ..()
	if(user.is_mob_incapacitated() || user.is_mob_restrained())
		return TRUE
	var/obj/item/held = user.get_active_hand()
	if(!held)
		return ..()
	// Keep the rig's standard item, capacity and insertion checks.
	rig.attempt_item_insertion(held, FALSE, user)
	return TRUE

/obj/vehicle/walker/proc/exit_interaction()
	SIGNAL_HANDLER

	seats[VEHICLE_DRIVER].unset_interaction()

/obj/vehicle/walker/on_set_interaction(mob/living/user)
	give_action(user, /datum/action/human_action/mg_exit/walker)

	if(user.client)
		user.client.mouse_pointer_icon = file("icons/mecha/mecha_mouse.dmi")

	seats[VEHICLE_DRIVER] = user
	vehicle_faction = user.faction
	restore_pilot_blip = SSminimaps.has_marker(user)
	if(restore_pilot_blip)
		SSminimaps.remove_marker(user)
	user.forceMove(src)
	mob_overplay.add_mob_vis(user)
	user.reset_view(src)
	update_zoom_pixels(TRUE)
	user.visible_message(SPAN_NOTICE("[user] jumps in [src]."), SPAN_NOTICE("You jump in [src]!"))
	playsound_client(user.client, 'code_ru/sound/vehicle/walker/mecha_start.ogg', null, 20)
	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(playsound_client), user.client, 'code_ru/sound/vehicle/walker/mecha_online.ogg', null, 20), 2 SECONDS)

	to_chat(user, SPAN_HELPFUL("Press LMB/MMB for use left/right weapon."))

	add_verb(user, verbs_list)
	if(user.client)
		add_verb(user.client, verbs_list)
	for(var/datum/action/action as anything in actions_list)
		give_action(user, action, null, null, src)

	RegisterSignal(user, list(COMSIG_MOB_MG_EXIT, COMSIG_MOB_RESISTED, COMSIG_MOB_DEATH), PROC_REF(exit_interaction))
	RegisterSignal(user, COMSIG_MOB_LOGIN, PROC_REF(client_login_interaction))

	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		selected.pilot_entered(user)
	update_icon()

/obj/vehicle/walker/proc/client_login_interaction(mob/living/user)
	SIGNAL_HANDLER

	user.client.mouse_pointer_icon = file("icons/mecha/mecha_mouse.dmi")
	add_verb(user.client, verbs_list)
	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		if(!length(selected.verbs_list))
			continue
		add_verb(user.client, selected.verbs_list)

/obj/vehicle/walker/on_unset_interaction(mob/living/user)
	remove_action(user, /datum/action/human_action/mg_exit/walker)

	if(user.client)
		user.client.mouse_pointer_icon = initial(user.client.mouse_pointer_icon)

	update_zoom_pixels(FALSE, FALSE)
	user.reset_view(null)
	seats[VEHICLE_DRIVER] = null
	mob_overplay.remove_mob_vis(user)
	user.forceMove(get_turf(src))
	if(restore_pilot_blip && ishuman(user) && !QDELETED(user))
		var/mob/living/carbon/human/pilot = user
		pilot.update_minimap_icon()
	restore_pilot_blip = FALSE
	user.setDir(dir)
	user.visible_message(SPAN_NOTICE("[user] jumps out of [src]."), SPAN_NOTICE("You jump out of [src]."))

	cancel_pivot()
	remove_verb(user, verbs_list)
	if(user.client)
		remove_verb(user.client, verbs_list)
	for(var/datum/action/action as anything in actions_list)
		remove_action(user, action)

	SEND_SIGNAL(src, COMSIG_GUN_INTERRUPT_FIRE)
	UnregisterSignal(user, list(COMSIG_MOB_MG_EXIT, COMSIG_MOB_RESISTED, COMSIG_MOB_DEATH, COMSIG_MOB_LOGIN))

	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		selected.pilot_ejected(user)
	update_icon()

/obj/vehicle/walker/proc/update_zoom_pixels(auto_provider, selected_zoom, selected_zoom_size)
	var/mob/user = seats[VEHICLE_DRIVER]
	if(!user?.client)
		return

	if(auto_provider)
		var/obj/item/hardpoint/walker/zoom_provider = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
		if(zoom_provider)
			selected_zoom = zoom_provider.zoom
			selected_zoom_size = zoom_provider.zoom_size

	if(selected_zoom && selected_zoom_size)
		user.client.change_view(selected_zoom_size, src)
		var/tilesize = 32
		var/viewoffset = tilesize * selected_zoom_size / 2
		switch(dir)
			if(NORTH)
				user.client.set_pixel_x(0)
				user.client.set_pixel_y(viewoffset)
			if(SOUTH)
				user.client.set_pixel_x(0)
				user.client.set_pixel_y(-viewoffset)
			if(EAST)
				user.client.set_pixel_x(viewoffset)
				user.client.set_pixel_y(0)
			if(WEST)
				user.client.set_pixel_x(-viewoffset)
				user.client.set_pixel_y(0)

	else
		user.client.change_view(GLOB.world_view_size, src)
		user.client.set_pixel_x(0)
		user.client.set_pixel_y(0)

/obj/vehicle/walker/check_eye(mob/living/user)
	if(stat == DEAD || get_dist(user, src) > 1)
		user.unset_interaction()
		return

/obj/vehicle/walker/MouseDrop_T(mob/target, mob/living/carbon/human/user)
	. = ..()

	if(target != user || !istype(user))
		return

	if(!check_access(user.wear_id))
		to_chat(user, SPAN_DANGER("Access denied!"))
		return

	if(user.skills.get_skill_level(SKILL_POWERLOADER) <= SKILL_POWERLOADER_DEFAULT)
		to_chat(user, "You dont know how to operate it.")
		return

	if(seats[VEHICLE_DRIVER])
		to_chat(user, "There is someone occupying mecha right now.")
		return

	if(user.action_busy)
		return
	addtimer(CALLBACK(src, PROC_REF(raise_service_indicator), user), 1)
	if(!do_after(user, 5 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_GENERIC, src, INTERRUPT_MOVED) || QDELETED(src) || seats[VEHICLE_DRIVER])
		return

	user.drop_held_items()
	user.set_interaction(src)

/obj/vehicle/walker/hear_talk(mob/living/sourcemob, message, verb = "says", datum/language/language, italics, list/tts_heard_list)
	var/mob/driver = seats[VEHICLE_DRIVER]
	if(!driver)
		return

	if(driver != sourcemob)
		driver.hear_say(message, verb, language, "", italics, sourcemob, tts_heard_list = tts_heard_list)
		return

	var/list/mob/listeners = get_mobs_in_view(9, src)
	if(CONFIG_GET(string/tts_announce_voice))
		tts_heard_list = list(list(), list(), list())
		INVOKE_ASYNC(SStts, TYPE_PROC_REF(/datum/controller/subsystem/tts, queue_tts_message), src, message, CONFIG_GET(string/tts_announce_voice), tts_heard_list)
		listeners += driver

	var/list/mob/langchat_long_listeners = list()
	for(var/mob/listener as anything in listeners)
		if(!ishumansynth_strict(listener) && !isobserver(listener))
			listener.show_message("[src] broadcasts something, but you can't understand it.")
			continue
		tts_heard_list[1] += listener
		listener.show_message("<B>[src]</B> broadcasts, [FONT_SIZE_LARGE("\"[message]\"")]", SHOW_MESSAGE_AUDIBLE) // 2 stands for hearable message
		langchat_long_listeners += listener
	langchat_speech(message, langchat_long_listeners, driver.get_default_language())

/obj/vehicle/walker/proc/move_z_up(mob/user)
	if(flags_atom & NO_ZFALL)
		var/obj/item/hardpoint/walker/spinal/jetpack/flying_support = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
		if(istype(flying_support))
			flying_support.handle_move_z_up(user, src)

/obj/vehicle/walker/proc/move_z_down(mob/user)
	if(flags_atom & NO_ZFALL)
		var/obj/item/hardpoint/walker/spinal/jetpack/flying_support = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
		if(istype(flying_support))
			flying_support.handle_move_z_down(user, src)

/obj/vehicle/walker/proc/eject_magazine(mob/user)
	var/list/acceptible_modules = list()
	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		if(!selected.mounted_gun?.current_mag)
			continue
		acceptible_modules[selected.name] = selected.mounted_gun
	if(!length(acceptible_modules))
		return

	var/selected_module = tgui_input_list(user, "Select a gun to eject magazine.", "Eject Magazine", acceptible_modules)
	if(!selected_module)
		return
	var/obj/item/weapon/gun/mounted_gun = acceptible_modules[selected_module]
	if(!mounted_gun || !mounted_gun.current_mag)
		return FALSE
	mounted_gun.unload(user, TRUE)
	to_chat(user, SPAN_WARNING("WARNING! [mounted_gun] ammo magazine deployed."))
	visible_message("[src]'s system ejected used magazine.","")

// I forgot why I made this a proc and why did this way, however... ~upd 2 days later
/obj/vehicle/walker/proc/handle_weapon_groups(mob/user)
	var/selected_group_cache = selected_group
	var/obj/item/hardpoint/walker/spinal/tactical_missile/launcer = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(istype(launcer))
		if(selected_group == SELECTED_GROUP_HANDS && launcer.mounted_gun.current_mag?.current_rounds && can_consume_energy(0))
			selected_group = SELECTED_GROUP_SPINAL
			launcer.zoom = TRUE
			update_zoom_pixels(TRUE)
		else
			selected_group = SELECTED_GROUP_HANDS
			launcer.zoom = FALSE
			update_zoom_pixels(TRUE)
	else
		selected_group = SELECTED_GROUP_HANDS

	if(selected_group_cache == selected_group)
		return

	// Simple re-register of signals, I still don't want to do it clean way ~upd 2 days later
	// I was tired at this moment, sorry for shitcode, for now I see it this way, without coding threehundred shortcuts and mechanics for this one action
	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		selected.pilot_ejected(user)
		selected.pilot_entered(user)

	to_chat(user, SPAN_WARNING("New selected group is [selected_group == SELECTED_GROUP_SPINAL ? "spinal" : "hands"] weapons"))


//////////////////////////////////////////////////////////////


/obj/vehicle/walker/proc/consume_energy(amount)
	var/obj/item/hardpoint/walker/reactor/core = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
	if(!core?.fuel || core.reserve_timer || !core.turned_on || !core.health)
		return
	core.fuel.fuel_amount = max(0, core.fuel.fuel_amount - core.fuel_cost(amount))

/obj/vehicle/walker/proc/can_consume_energy(amount, allow_reserve = FALSE)
	var/obj/item/hardpoint/walker/reactor/core = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
	if(!core?.health || !core.turned_on)
		return FALSE
	if(core.reserve_timer)
		return allow_reserve
	return core.fuel && core.fuel.fuel_amount > 0 && core.fuel.fuel_amount >= core.fuel_cost(amount)

/obj/vehicle/walker/proc/on_reserve()
	var/obj/item/hardpoint/walker/reactor/core = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
	return !!core?.reserve_timer

/obj/vehicle/walker/proc/stop_spinal_systems()
	SEND_SIGNAL(src, COMSIG_GUN_INTERRUPT_FIRE)
	var/obj/item/hardpoint/walker/spinal/module = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(!module)
		return
	if(selected_group == SELECTED_GROUP_SPINAL && seats[VEHICLE_DRIVER])
		handle_weapon_groups(seats[VEHICLE_DRIVER])
	if(module.zoom)
		module.zoom = FALSE
		update_zoom_pixels(FALSE, FALSE)
	if(module.motion_detector?.active)
		module.motion_detector.turn_off(null, TRUE)
	if(istype(module, /obj/item/hardpoint/walker/spinal/powerful_cooling))
		module.remove_buff(src)
	if(istype(module, /obj/item/hardpoint/walker/spinal/shield))
		var/obj/item/hardpoint/walker/spinal/shield/projector = module
		projector.sync_field()
	if(istype(module, /obj/item/hardpoint/walker/spinal/jetpack))
		var/obj/item/hardpoint/walker/spinal/jetpack/pack = module
		if(pack.flying && !pack.prepaid_flight)
			pack.end_flight(src)

/// Local rupture damage bypasses external armour. A detached limb mutates hardpoints.
/obj/vehicle/walker/proc/internal_rupture()
	if(chassis_destroyed || !health)
		return
	visible_message(SPAN_HIGHDANGER("An internal explosion tears through [src]!"))
	playsound(src, 'code_ru/sound/vehicle/walker/cw13_module_break.ogg', 75, TRUE)
	health = max(0, health - 150)
	if(!health)
		destroy_chassis()
		return
	for(var/obj/item/hardpoint/walker/part as anything in hardpoints.Copy())
		if(QDELETED(part) || part.owner != src || !part.health || part.slot == WALKER_HARDPOIN_INTERNAL)
			continue
		part.take_damage_type(list(0, 30), "explosive", src, 30, 30)
		if(QDELETED(src))
			return
	update_icon()

/obj/vehicle/walker/install_hardpoint(obj/item/attacked_item, mob/user)
	var/obj/item/hardpoint/walker/part
	if(ispowerclamp(attacked_item))
		var/obj/item/powerloader_clamp/loader_clamp = attacked_item
		part = loader_clamp.loaded
	else
		part = attacked_item
	if(!istype(part) || QDELETED(part) || part.health <= 0)
		to_chat(user, SPAN_WARNING("This mount requires a serviceable replacement."))
		return FALSE
	return ..()

/obj/vehicle/walker/add_hardpoint(obj/item/hardpoint/added, mob/user)
	if(QDELETED(added) || added.health <= 0)
		return FALSE
	. = ..()
	if(!.)
		return
	lost_module_capacity -= added.slot
	recalculate_hardpoints()

/obj/vehicle/walker/remove_hardpoint(obj/item/hardpoint/old, mob/user)
	if(user && istype(old, /obj/item/hardpoint/walker/reactor) && !old.can_be_removed(user))
		return FALSE
	. = ..()
	if(!.)
		return
	// Parent has already removed buffs, cleared the slot and released the pilot's gun.
	if(!QDELETED(old) && istype(old, /obj/item/hardpoint/walker) && old.health <= 0)
		var/obj/item/hardpoint/walker/part = old
		lost_module_capacity[part.slot] = part.max_health
		part.drop_wreckage()
	recalculate_hardpoints()

/obj/vehicle/walker/pre_movement(direction)
	if(selected_group == SELECTED_GROUP_SPINAL)
		handle_weapon_groups(seats[VEHICLE_DRIVER])

	if(!can_consume_energy(consume_energy_move, TRUE))
		return FALSE

	var/obj/item/hardpoint/walker/spinal/jetpack/flying_support = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(!istype(flying_support))
		flying_support = null
	if(flying_support?.performing_action)
		return FALSE

	. = ..()
	if(!.)
		return

	if(flying_support)
		update_shadow(flying_support)
	consume_energy(consume_energy_move)

/obj/vehicle/walker/try_move(direction, force = FALSE)
	. = ..()
	if(. && !force && on_reserve() && next_move > world.time)
		next_move = world.time + (next_move - world.time) / 0.75

/obj/vehicle/walker/proc/cancel_pivot()
	if(pivot_timer)
		deltimer(pivot_timer)
		pivot_timer = null

/obj/vehicle/walker/proc/finish_pivot(mob/pilot, intermediate_dir, step_angle)
	pivot_timer = null
	if(QDELETED(pilot) || pilot != seats[VEHICLE_DRIVER] || pilot.loc != src || dir != intermediate_dir || dir_look_lock)
		return
	if(pilot.is_mob_incapacitated() || world.time < next_move)
		return
	if(try_rotate(step_angle))
		consume_energy(consume_energy_move)

/obj/vehicle/walker/try_rotate(deg)
	if(!deg || chassis_destroyed || !health || world.time < pivot_ready_at || next_move == INFINITY || !can_consume_energy(consume_energy_move, TRUE))
		return FALSE
	var/obj/item/hardpoint/walker/spinal/jetpack/pack = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(istype(pack) && pack.performing_action)
		return FALSE
	var/reversing = turn(dir, deg) == turn(dir, 180)
	if(reversing && dir_look_lock)
		return FALSE
	var/step_angle = reversing ? (deg < 0 ? -90 : 90) : deg
	. = ..(step_angle)
	if(!.)
		return
	if(active_walking_legs == 1)
		// Limit the pause after a slow pivot without granting extra momentum.
		next_move = min(next_move, world.time + move_delay * 1.5 * misc_multipliers["move"])
	cancel_pivot()
	var/pivot_delay = max(4, next_move - world.time + 2)
	if(on_reserve())
		pivot_delay /= 0.8
	pivot_ready_at = world.time + pivot_delay
	next_move = pivot_ready_at
	if(reversing)
		pivot_timer = addtimer(CALLBACK(src, PROC_REF(finish_pivot), seats[VEHICLE_DRIVER], dir, step_angle), ceil(pivot_ready_at - world.time), TIMER_STOPPABLE|TIMER_DELETE_ME)
	shadow_holder.dir = dir
	update_zoom_pixels(TRUE)

/obj/vehicle/walker/proc/recalculate_hardpoints()
	move_delay = initial(move_delay)
	move_max_momentum = initial(move_max_momentum)
	move_momentum_build_factor = initial(move_momentum_build_factor)
	move_turn_momentum_loss_factor = initial(move_turn_momentum_loss_factor)

	var/cached_move_delay = 0
	for(var/obj/item/hardpoint/walker/selected as anything in hardpoints)
		cached_move_delay += selected.weight

	var/list/motion_realted_hardpoints = list()
	if(flags_atom & NO_ZFALL)
		motion_realted_hardpoints += hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	else
		motion_realted_hardpoints += hardpoints_by_slot[WALKER_HARDPOIN_LEFT_LEG]
		motion_realted_hardpoints += hardpoints_by_slot[WALKER_HARDPOIN_RIGHT_LEG]

	active_walking_legs = 0
	for(var/obj/item/hardpoint/walker/motion_related as anything in motion_realted_hardpoints)
		if(!motion_related?.health)
			continue
		if(istype(motion_related, /obj/item/hardpoint/walker/leg))
			active_walking_legs++
		move_delay -= motion_related.move_delay
		move_max_momentum -= motion_related.move_max_momentum
		move_momentum_build_factor -= motion_related.move_momentum_build_factor
		move_turn_momentum_loss_factor -= motion_related.move_turn_momentum_loss_factor

	if(move_delay == initial(move_delay))
		next_move = INFINITY
	else
		if(flags_atom & NO_ZFALL)
			cached_move_delay /= 2
		move_delay += cached_move_delay
		if(active_walking_legs == 1)
			move_delay *= 0.9
			// The vehicle multiplies signed momentum by this factor on turns.
			move_turn_momentum_loss_factor = 0.75
		next_move = world.time + move_delay

/obj/vehicle/walker/proc/get_pixels_y()
	. = override_pixel_y
	if(flags_atom & NO_ZFALL)
		overlays += image('code_ru/icons/obj/vehicles/mech_effects.dmi', "mech_nozzle_effect")
		. += 16
	if(hardpoints_by_slot[WALKER_HARDPOIN_LEFT_LEG] || hardpoints_by_slot[WALKER_HARDPOIN_RIGHT_LEG])
		. += leg_pixel_y
	else
		. += legless_pixel_y

/obj/vehicle/walker/update_icon()
	overlays.Cut()
	if(far_arm_images)
		underlays -= far_arm_images
		far_arm_images = null
	// Preserve action indicators and client-side effects until their own cleanup.
	if(mob_overplay)
		vis_contents -= mob_overplay

	var/current_y = get_pixels_y()
	if(pixel_y != current_y)
		animate(src, pixel_y = current_y, time = UPDATE_TRANSFORM_ANIMATION_TIME)

	if(seats[VEHICLE_DRIVER] && !hardpoints_by_slot[WALKER_HARDPOIN_HEAD])
		mob_overplay.sync_cockpit(src)
		vis_contents += mob_overplay

	overlays += image(icon = icon, icon_state = "[icon_state]_effect", dir = dir)
	var/far_slot
	switch(dir)
		if(EAST)
			far_slot = WALKER_HARDPOIN_LEFT_HAND
		if(WEST)
			far_slot = WALKER_HARDPOIN_RIGHT_HAND
	for(var/obj/item/hardpoint/walker/hardpoint as anything in hardpoints)
		if(far_slot && hardpoint.slot == far_slot)
			far_arm_images = hardpoint.get_hardpoint_image()
			underlays += far_arm_images
		else
			overlays += hardpoint.get_hardpoint_image()

	add_damage_overlays()
	// The field is persistent. Its projector handles removal and state changes.
	var/obj/item/hardpoint/walker/spinal/shield/projector = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(istype(projector))
		projector.sync_field()

/obj/vehicle/walker/proc/add_damage_layer(state)
	overlays += image(icon = 'code_ru/icons/obj/vehicles/mech_wear.dmi', icon_state = state, dir = dir)

/obj/vehicle/walker/proc/add_damage_overlays()
	var/integrity = health / max_health
	if(integrity <= 0.8)
		var/stage = clamp(5 - ceil(integrity * 5), 1, 4)
		add_damage_layer("hull_[stage]")
		if(stage >= 3)
			add_damage_layer("smoke")
		if(stage == 4)
			add_damage_layer("burn")

	for(var/obj/item/hardpoint/walker/part as anything in hardpoints)
		var/remaining = part.health / part.max_health
		switch(part.slot)
			if(WALKER_HARDPOIN_HEAD)
				if(seats[VEHICLE_DRIVER] && remaining <= 0.7)
					add_damage_layer(remaining > 0 ? "cracks" : "shattered")
			if(WALKER_HARDPOIN_ARMOR)
				if(remaining <= 0.5)
					add_damage_layer("plate")
			if(WALKER_HARDPOIN_LEFT_HAND, WALKER_HARDPOIN_RIGHT_HAND)
				var/side = part.slot == WALKER_HARDPOIN_LEFT_HAND ? "left" : "right"
				if(remaining <= 0)
					add_damage_layer("socket_[side]")
				else if(remaining <= 0.5 && part.mounted_gun)
					add_damage_layer("arm_[side]")
			if(WALKER_HARDPOIN_LEFT_LEG, WALKER_HARDPOIN_RIGHT_LEG)
				if(remaining <= 0.5)
					var/side = part.slot == WALKER_HARDPOIN_LEFT_LEG ? "left" : "right"
					add_damage_layer("leg_[side]")
					if(remaining <= 0)
						add_damage_layer("arc_[side]")
			if(WALKER_HARDPOIN_INTERNAL)
				var/obj/item/hardpoint/walker/reactor/core = part
				if(remaining <= 0.4)
					add_damage_layer("leak")
				if(core.reserve_timer)
					if(integrity > 0.4)
						add_damage_layer("smoke")
					add_damage_layer("alarm")

/obj/vehicle/walker/proc/swith_visual_position(angle, pixel_shift)
	override_pixel_y = pixel_shift
	var/matrix/base = matrix()
	apply_transform(base.Turn(angle), UPDATE_TRANSFORM_ANIMATION_TIME)
	animate(src, pixel_y = get_pixels_y(), time = UPDATE_TRANSFORM_ANIMATION_TIME)
	if(flags_atom & NO_ZFALL)
		shadow_holder.apply_transform(base.Turn(angle), UPDATE_TRANSFORM_ANIMATION_TIME)
		animate(shadow_holder, pixel_y = pixel_shift, time = UPDATE_TRANSFORM_ANIMATION_TIME)


//////////////////////////////////////////////////////////////
// TGUI

/obj/vehicle/walker/ui_status(mob/user)
	. = ..()
	if(seats[VEHICLE_DRIVER] != user)
		return UI_CLOSE

/obj/vehicle/walker/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Walker")
		ui.open()
		ui.set_autoupdate(TRUE)

/obj/vehicle/walker/ui_data(mob/user)
	. = list()

	var/list/resist_name = list("Bio" = "acid", "Slash" = "slash", "Bullet" = "bullet", "Explosive" = "explosive", "Fire" = "fire", "Blunt" = "blunt")
	var/list/resist_data_list = list()
	for(var/selected in resist_name)
		var/resist = 1 - get_dmg_multi(resist_name[selected])
		resist_data_list += list(list(
			"name" = selected,
			"pct" = resist
		))

	.["resistance_data"] = resist_data_list
	.["hull_protection"] = round(100 * get_hull_protection(), 0.1)
	.["hull_integrity"] = health > 0 ? clamp(floor(100 * health / max_health), 1, 100) : 0
	.["lost_modules"] = length(lost_module_capacity)
	var/total_hp = clamp(health, 0, max_health)
	var/total_capacity = max_health
	for(var/lost_slot in lost_module_capacity)
		total_capacity += lost_module_capacity[lost_slot]
	.["hardpoint_data"] = list()

	var/static/list/diagnostic_zones = list(
		WALKER_HARDPOIN_LEFT_LEG = "leftLeg",
		WALKER_HARDPOIN_RIGHT_LEG = "rightLeg",
		WALKER_HARDPOIN_HEAD = "head",
		WALKER_HARDPOIN_LEFT_HAND = "leftArm",
		WALKER_HARDPOIN_RIGHT_HAND = "rightArm",
		WALKER_HARDPOIN_SPINAL = "back",
		WALKER_HARDPOIN_INTERNAL = "core",
		WALKER_HARDPOIN_ARMOR = "armor",
	)

	for(var/obj/item/hardpoint/walker/hardpoint as anything in hardpoints)
		total_capacity += hardpoint.max_health
		total_hp += clamp(hardpoint.health, 0, hardpoint.max_health)
		var/list/hardpoint_info = list()
		.["hardpoint_data"] += list(hardpoint_info)
		hardpoint_info["name"] = hardpoint.name
		hardpoint_info["weapon"] = hardpoint.mounted_gun?.item_state
		hardpoint_info["zone"] = diagnostic_zones[hardpoint.slot]
		hardpoint_info["hardpoint_data_additional"] = list()
		hardpoint.tgui_additional_data(hardpoint_info)

	// A destroyed hull is terminal. Fuel, ammo and shield charge are not HP.
	if(health <= 0)
		.["integrity"] = 0
	else if(total_hp >= total_capacity)
		.["integrity"] = 100
	else
		.["integrity"] = clamp(round(100 * total_hp / total_capacity, 1), 1, 99)


//////////////////////////////////////////////////////////////
// DAMAGE

/obj/vehicle/walker/proc/get_hull_protection()
	var/total_integrity = 0
	for(var/slot in hardpoints_by_slot)
		var/obj/item/hardpoint/walker/module = hardpoints_by_slot[slot]
		if(module && module.max_health > 0)
			total_integrity += clamp(module.health / module.max_health, 0, 1)
	return 0.3 * total_integrity / max(1, length(hardpoints_by_slot))

/obj/vehicle/walker/take_damage_type(damage, type, atom/attacker, zone_selected, obj/item/hardpoint/walker/attacked_hardpoint, ground_fire = FALSE)
	if(!damage || chassis_destroyed)
		return FALSE

	// Apply once, before the shield, plates, targeted module and hull split the hit.
	if(type == "slash" && isxeno(attacker) && get_dir(src, attacker) == turn(dir, 180))
		damage *= 1.25

	// WALKER_DAMAGE_TOTAL, WALKER_DAMAGE_REMAINING
	var/list/damages_applied = list(0, damage)
	var/obj/item/hardpoint/walker/spinal/shield/projector = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(istype(projector) && projector.health && projector.take_hits(damages_applied))
		return FALSE

	damages_applied[WALKER_DAMAGE_REMAINING] *= get_dmg_multi(type)
	if(!damages_applied[WALKER_DAMAGE_REMAINING])
		return FALSE

	. = TRUE

	var/protection = get_hull_protection()
	handle_modules_take_damage(damages_applied, type, attacker, zone_selected, attacked_hardpoint, ground_fire)
	if(damages_applied[WALKER_DAMAGE_REMAINING])
		damages_applied[WALKER_DAMAGE_REMAINING] *= 1 - protection
		damages_applied[WALKER_DAMAGE_TOTAL] += damages_applied[WALKER_DAMAGE_REMAINING]
		health = max(0, health - damages_applied[WALKER_DAMAGE_REMAINING])

	if(attacker)
		var/attacker_text = "[attacker]"
		if(ismob(attacker))
			var/mob/M = attacker
			attacker_text += " ([M.client ? M.client.ckey : "disconnected"])"
		log_attack("[src] took [damages_applied[WALKER_DAMAGE_TOTAL]] [type] damage from [attacker_text].")
	else
		log_attack("[src] took [damages_applied[WALKER_DAMAGE_TOTAL]] [type] damage.")

	if(health)
		if(damages_applied["module_broken"])
			playsound(src, 'code_ru/sound/vehicle/walker/cw13_module_break.ogg', 40, TRUE)
		else if(type == "slash" && isxeno(attacker))
			playsound(attacker, pick('sound/effects/metalhit.ogg', "alien_claw_metal"), 25, TRUE)
		update_icon()
	else
		destroy_chassis()

/obj/vehicle/walker/proc/destroy_chassis()
	if(chassis_destroyed || QDELETED(src))
		return
	chassis_destroyed = TRUE
	health = 0

	var/mob/living/pilot = seats[VEHICLE_DRIVER]
	if(pilot)
		to_chat(pilot, SPAN_DANGER("Chassis destroyed! Emergency ejection!"))
		pilot.unset_interaction()

	var/turf/center = get_turf(src)
	if(center)
		new /obj/structure/walker_wreckage(center)
		playsound(src, 'code_ru/sound/vehicle/walker/mecha_dead.ogg', 30)
	qdel(src)

/obj/vehicle/walker/proc/handle_modules_take_damage(damages_applied, type, atom/attacker, zone_selected, obj/item/hardpoint/walker/attacked_hardpoint, ground_fire = FALSE)
	if(!zone_selected && !attacked_hardpoint)
		var/list/eligible_hardpoints = list()
		for(attacked_hardpoint as anything in hardpoints)
			if(!attacked_hardpoint.can_take_damage())
				continue
			eligible_hardpoints += attacked_hardpoint

		attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_HEAD]
		// Flames on the floor cannot reach the seated pilot, even without glass.
		if(!ground_fire && seats[VEHICLE_DRIVER] && !attacked_hardpoint?.can_take_damage())
			seated_take_damage(damages_applied[WALKER_DAMAGE_REMAINING], type, attacker, seats[VEHICLE_DRIVER])

		var/damage_per_part = damages_applied[WALKER_DAMAGE_REMAINING] / max(length(eligible_hardpoints), 1)
		for(attacked_hardpoint as anything in eligible_hardpoints)
			attacked_hardpoint.take_damage_type(damages_applied, type, attacker, damage_per_part, damage_per_part)
		return

	var/obj/item/hardpoint/walker/hardpoint_armor = hardpoints_by_slot[WALKER_HARDPOIN_ARMOR]
	if(hardpoint_armor?.can_take_damage())
		hardpoint_armor.take_damage_type(damages_applied, type, attacker)

	var/head_attack = FALSE
	if(!attacked_hardpoint)
		switch(zone_selected)
			if("head", "eyes", "mouth")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_HEAD]
				head_attack = TRUE
			if("chest")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
			if("groin")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
			if("l_leg", "l_foot")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_LEFT_LEG]
			if("r_leg", "r_foot")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_RIGHT_LEG]
			if("l_arm", "l_hand")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_LEFT_HAND]
			if("r_arm", "r_hand")
				attacked_hardpoint = hardpoints_by_slot[WALKER_HARDPOIN_RIGHT_HAND]
			else
				attacked_hardpoint = pick(hardpoints.Copy() - hardpoint_armor)

	if(attacked_hardpoint?.can_take_damage())
		attacked_hardpoint.take_damage_type(damages_applied, type, attacker)
		return

	if(seats[VEHICLE_DRIVER] && head_attack)
		seated_take_damage(damages_applied[WALKER_DAMAGE_REMAINING], type, attacker, seats[VEHICLE_DRIVER])

/obj/vehicle/walker/proc/seated_take_damage(damage, type, atom/attacker, mob/living/user)
	if(isxeno(attacker))
		user.attack_alien(attacker)
	else
		user.apply_damage(damage, type == BURN ? BURN : BRUTE)

/obj/vehicle/walker/get_dmg_multi(type)
	if(!dmg_multipliers.Find(type))
		return 1
	return dmg_multipliers[type] * dmg_multipliers["all"]

/obj/vehicle/walker/ex_act(severity)
	take_damage_type(severity, "explosive")

// Only periodic turf fire uses this hook. Direct flame impacts still call flamer_fire_act.
/obj/vehicle/walker/handle_flamer_fire(obj/flamer_fire/fire, damage, delta_time)
	var/obj/item/hardpoint/walker/spinal/jetpack/pack = hardpoints_by_slot[WALKER_HARDPOIN_SPINAL]
	if(istype(pack) && pack.owner == src && pack.health > 0 && pack.flying)
		return
	take_damage_type(damage, "fire", fire.weapon_cause_data?.resolve_mob(), ground_fire = TRUE)

/obj/vehicle/walker/flamer_fire_act(dam, datum/cause_data/flame_cause_data)
	take_damage_type(dam, "fire", flame_cause_data?.resolve_mob())


//////////////////////////////////////////////////////////////
// ATTACKS

/obj/vehicle/walker/attackby(obj/item/attacking_item, mob/user)
	if(user.a_intent == INTENT_HARM)
		if(attacking_item.force > 40)
			take_damage_type(attacking_item.force / 10, "blunt", user)
		return ..()

	if(user.action_busy)
		return
	RegisterSignal(user, COMSIG_LIVING_PRE_DOAFTER, PROC_REF(queue_service_indicator))
	. = service_walker(attacking_item, user)
	if(!QDELETED(src) && !QDELETED(user))
		UnregisterSignal(user, COMSIG_LIVING_PRE_DOAFTER)

/// The busy ring is attached after PRE_DOAFTER, so adjust its layer on the next tick.
/obj/vehicle/walker/proc/queue_service_indicator(mob/user)
	SIGNAL_HANDLER
	addtimer(CALLBACK(src, PROC_REF(raise_service_indicator), user), 1)

/obj/vehicle/walker/proc/raise_service_indicator(mob/user)
	if(QDELETED(user) || !user.action_busy || user.loc == src || get_dist(user, src) > 1)
		return
	for(var/obj/effect/overlay/busy_ring/ring in user.vis_contents)
		// Keep the normal head offset and draw independently of the mob's render group.
		ring.appearance_flags |= KEEP_APART
		ring.layer = FLY_LAYER + 1

/obj/vehicle/walker/proc/service_walker(obj/item/attacking_item, mob/user)
	if(istype(attacking_item, /obj/item/walker_scrap))
		to_chat(user, SPAN_WARNING("[attacking_item] is beyond repair. You need a replacement."))
		return

	if(istype(attacking_item, /obj/item/hardpoint/walker))
		install_hardpoint(attacking_item, user)
		return

	if(ispowerclamp(attacking_item))
		var/obj/item/powerloader_clamp/clampy = attacking_item
		if(clampy.linked_powerloader && clampy.loaded && istype(clampy.loaded, /obj/item/hardpoint/walker))
			install_hardpoint(clampy, user)
			return

	if(HAS_TRAIT(attacking_item, TRAIT_TOOL_CROWBAR) || ispowerclamp(attacking_item))
		if(!seats[VEHICLE_DRIVER])
			uninstall_hardpoint(attacking_item, user)
			return

		if(do_after(user, 5 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_GENERIC, src, INTERRUPT_MOVED) && seats[VEHICLE_DRIVER])
			seats[VEHICLE_DRIVER].unset_interaction()
		return

	if(iswelder(attacking_item) || HAS_TRAIT(attacking_item, TRAIT_TOOL_WRENCH))
		var/obj/item/hardpoint/walker/reactor/core = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
		if(iswelder(attacking_item) && core?.reserve_timer)
			core.stabilize_core(attacking_item, user)
			return
		handle_repairs(attacking_item, user)
		if(!QDELETED(src))
			update_icon()
		return

	if(istype(attacking_item, /obj/item/fuel_cell/walker_reactor))
		var/obj/item/hardpoint/walker/reactor/walker_reactor = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
		walker_reactor?.replace_fuel(attacking_item, user)
		return

	var/list/mecha_hands = list()
	var/obj/item/hardpoint/walker/mecha_hardpoint
	for(mecha_hardpoint as anything in hardpoints)
		if(mecha_hardpoint.health <= 0)
			continue
		if(mecha_hardpoint.mount_class == GUN_MOUNT_MECHA || mecha_hardpoint.mounted_gun)
			mecha_hands[mecha_hardpoint.name] = mecha_hardpoint
	if(!length(mecha_hands))
		return
	var/selected_module = tgui_input_list(user, "With which hardpoint you want to interact?", "Hardpoints", mecha_hands)
	if(!selected_module)
		return
	mecha_hardpoint = mecha_hands[selected_module]
	if(QDELETED(mecha_hardpoint) || mecha_hardpoint.owner != src || mecha_hardpoint.health <= 0)
		return
	if(mecha_hardpoint.mounted_gun)
		mecha_hardpoint.try_reload(attacking_item, user)
		mecha_hardpoint.try_remove(attacking_item, user)
		return
	mecha_hardpoint.try_insert(attacking_item, user)
	return

/obj/vehicle/walker/attack_alien(mob/living/carbon/xenomorph/xeno)
	if(xeno.a_intent == INTENT_HELP && seats[VEHICLE_DRIVER])
		if(do_after(xeno, 5 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_GENERIC, src, INTERRUPT_MOVED) && seats[VEHICLE_DRIVER])
			seats[VEHICLE_DRIVER].unset_interaction()
		return XENO_NONCOMBAT_ACTION

	. = XENO_ATTACK_ACTION

	var/damage = xeno.melee_vehicle_damage + rand(-5,5)
	if(xeno.frenzy_aura > 0)
		damage += (xeno.frenzy_aura * FRENZY_DAMAGE_MULTIPLIER)
	if(xeno.caste == XENO_CASTE_RAVAGER || xeno.caste == XENO_CASTE_QUEEN)
		damage *= 2

	if(!damage)
		playsound(xeno, 'sound/weapons/alien_claw_swipe.ogg', 25, 1)
		xeno.visible_message(SPAN_DANGER("\The [xeno] swipes at \the [src] to no effect!"),
		SPAN_DANGER("We swipe at \the [src] to no effect!"))
		return

	xeno.animation_attack_on(src)

	if(take_damage_type(damage, "slash", xeno, check_zone(xeno.zone_selected)))
		xeno.visible_message(SPAN_DANGER("\The [xeno] slashes \the [src]!"),
		SPAN_DANGER("We slash \the [src]!"))
		return

	playsound(xeno, 'sound/weapons/alien_claw_swipe.ogg', 25, 1)
	xeno.visible_message(SPAN_DANGER("\The [xeno] tries to slash \the [src], however their attack seems to be deflected by some sort of field!"),
	SPAN_DANGER("We try to slash \the [src], however our attack seems to be deflected by some sort of field!"))

/obj/vehicle/walker/bullet_act(obj/projectile/proj)
	var/dam_type = "bullet"
	var/damage = proj.damage
	var/ammo_flags = proj.ammo?.flags_ammo_behavior | proj.projectile_override_flags

	if(proj.runtime_iff_group && get_target_lock(proj.runtime_iff_group))
		return

	if(ammo_flags & AMMO_ANTISTRUCT|AMMO_ANTIVEHICLE)
		damage = round(damage*ANTISTRUCT_DMG_MULT_TANK)
	if(ammo_flags & AMMO_ACIDIC)
		dam_type = "acid"

	bullet_ping(proj)
	take_damage_type(damage * (0.33 + proj.ammo.penetration/100), dam_type, proj.firer)


//////////////////////////////////////////////////////////////









// FOR SURE I DON'T WANT TO MESS AROUND WITH THAT FOR NOW

/obj/vehicle/walker/Bump(atom/obstacle)
	if(isxeno(obstacle))
		var/mob/living/carbon/xenomorph/xeno = obstacle

		if (xeno.mob_size >= MOB_SIZE_IMMOBILE)
			xeno.visible_message(SPAN_DANGER("\The [xeno] digs it's claws into the ground, anchoring itself in place and halting \the [src] in it's tracks!"),
				SPAN_DANGER("You dig your claws into the ground, stopping \the [src] in it's tracks!")
			)
			return

		switch(xeno.tier)
			if(1)
				xeno.visible_message(
					SPAN_DANGER("\The [src] smashes at [xeno], bringing him down!"),
					SPAN_DANGER("You got smashed by walking metal box!")
				)
				xeno.AdjustKnockDown(0.2 SECONDS)
				xeno.apply_damage(round((max_health / 100) * VEHICLE_TRAMPLE_DAMAGE_MIN), BRUTE)
				xeno.last_damage_data = create_cause_data("[initial(name)] roadkill", seats[VEHICLE_DRIVER])
				var/mob/living/driver = seats[VEHICLE_DRIVER]
				log_attack("[key_name(xeno)] was rammed by [key_name(driver)] with [src].")
			if(2)
				xeno.visible_message(
					SPAN_DANGER("\The [src] smashes at [xeno], shoving it away!"),
					SPAN_DANGER("You got smashed by walking metal box!")
				)
				var/direction_taken = pick(45, 0, -45)
				var/mob_moved = step(xeno, turn(last_move_dir, direction_taken))

				if(!mob_moved)
					mob_moved = step(xeno, turn(last_move_dir, -direction_taken))
			if(3)
				xeno.visible_message(SPAN_DANGER("\The [xeno] digs it's claws into the ground, anchoring itself in place and halting \the [src] in it's tracks!"),
					SPAN_DANGER("You dig your claws into the ground, stopping \the [src] in it's tracks!")
				)
		return
	if(istype(obstacle, /obj/structure/machinery/door))
		var/obj/structure/machinery/door/door = obstacle
		if(door.allowed(seats[VEHICLE_DRIVER]))
			door.open()
		else
			flick("door_deny", door)

	else if(ishuman(obstacle))
		step_away(obstacle, src, 0)
		return

	else if(istype(obstacle, /obj/structure/barricade))
		playsound(src, pick(move_sounds), 60, 1)
		var/obj/structure/barricade/cade = obstacle
		var/new_dir = get_dir(src, cade) ? get_dir(src, cade) : cade.dir
		var/turf/new_loc = get_step(loc, new_dir)
		if(!new_loc.density) forceMove(new_loc)
		return

//Breaking stuff
	else if(istype(obstacle, /obj/structure/closet) && !istype(obstacle, /obj/structure/closet/crate))
		crush_locker(obstacle)
		return
	else if(istype(obstacle, /obj/structure/fence))
		var/obj/structure/fence/F = obstacle
		F.visible_message(SPAN_DANGER("[src.name] smashes through [F]!"))
		take_damage_type(5, "blunt")
		F.health = 0
		F.healthcheck()
	else if(istype(obstacle, /obj/structure/surface/table))
		var/obj/structure/surface/table/T = obstacle
		T.visible_message(SPAN_DANGER("[src.name] crushes [T]!"))
		take_damage_type(5, "blunt")
		T.deconstruct(TRUE)
	else if(istype(obstacle, /obj/structure/showcase))
		var/obj/structure/showcase/S = obstacle
		S.visible_message(SPAN_DANGER("[src.name] bulldozes over [S]!"))
		take_damage_type(15, "blunt")
		S.deconstruct(TRUE)
	else if(istype(obstacle, /obj/structure/window/framed))
		var/obj/structure/window/framed/W = obstacle
		W.visible_message(SPAN_DANGER("[src.name] crashes through the [W]!"))
		take_damage_type(20, "blunt")
		W.shatter_window(1)
	else if(istype(obstacle, /obj/structure/window_frame))
		var/obj/structure/window_frame/WF = obstacle
		WF.visible_message(SPAN_DANGER("[src.name] runs over the [WF]!"))
		take_damage_type(20, "blunt")
		WF.deconstruct()
	else
		..()
