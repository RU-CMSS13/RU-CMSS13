// Validate the physical mount and the current pilot, including delayed shots.
/obj/item/weapon/gun/proc/check_walker_pilot(mob/user)
	var/static/list/weapon_groups = GROUPS_BY_ID
	if(!istype(user) || QDELETED(user) || user != get_gun_user())
		return FALSE
	if(loc == user)
		to_chat(user, SPAN_WARNING("This weapon can only be fired from a walker's cockpit."))
		return FALSE
	if(!(flags_mounted_gun_features & GUN_MOUNTED))
		return FALSE
	var/obj/item/hardpoint/walker/mount = gun_holder
	if(!istype(mount) || QDELETED(mount) || !mount.health || mount.mounted_gun != src || loc != mount)
		return FALSE
	var/obj/vehicle/walker/vessel = mount.owner
	if(!istype(vessel) || QDELETED(vessel) || vessel.chassis_destroyed || mount.loc != vessel)
		return FALSE
	if(vessel.hardpoints_by_slot[mount.slot] != mount || vessel.seats[VEHICLE_DRIVER] != user || user.loc != vessel)
		return FALSE
	if(!vessel.can_consume_energy(0, mount.accepts_reserve_power()))
		return FALSE
	return (mount.slot in weapon_groups[vessel.selected_group])

//////////////////////////////////////////////////////////////
// NORMAL GUNS


/obj/item/weapon/gun/mounted
	name = "placeholder"
	desc = "placeholder."

	icon = 'code_ru/icons/obj/vehicles/mech_guns.dmi'
	icon_state = "holder"
	item_state = "holder"

	item_icons = list()

	current_mag = null

	w_class = SIZE_HUGE
	flags_gun_features = GUN_AUTO_EJECTOR|GUN_WIELDED_FIRING_ONLY
	flags_mounted_gun_features = GUN_MOUNTING|GUN_ONLY_MOUNTING
	gun_category = GUN_CATEGORY_MOUNTED

	lineart_ru = TRUE

	var/build_in_zoom = 0
	var/pulse_state
	var/charge_time = 0
	var/discharge_time = 0
	var/charge_timer
	var/released_during_charge = FALSE

/obj/effect/walker_pulse
	icon = 'code_ru/icons/obj/vehicles/mech_pulse.dmi'
	pixel_x = -24
	pixel_y = -24
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	vis_flags = VIS_INHERIT_DIR|VIS_INHERIT_PLANE|VIS_INHERIT_LAYER

/obj/item/hardpoint/walker/proc/show_weapon_pulse(weapon, phase, duration)
	if(!owner)
		return
	var/mount = "spinal"
	if(slot == WALKER_HARDPOIN_LEFT_HAND)
		mount = "l_hand"
	else if(slot == WALKER_HARDPOIN_RIGHT_HAND)
		mount = "r_hand"
	var/obj/effect/walker_pulse/pulse = new
	owner.vis_contents += pulse
	flick("[weapon]_[mount]_[phase]", pulse)
	QDEL_IN(pulse, duration)

/obj/item/weapon/gun/mounted/proc/needs_charge()
	return TRUE

/obj/item/weapon/gun/mounted/start_fire(datum/source, atom/object, turf/location, control, params, bypass_checks = FALSE, charged = FALSE)
	if(!gun_holder && mount_class == GUN_MOUNT_MECHA)
		return FALSE
	if(!charge_time || charged)
		return ..(source, object, location, control, params, bypass_checks)
	var/obj/item/hardpoint/walker/hand/arm = gun_holder
	if(!istype(arm) || !arm.owner || !source || source != get_gun_user() || !object || istype(object, /atom/movable/screen))
		return FALSE
	if(!arm.can_fire(source, object, params, FALSE))
		return FALSE
	if(charge_timer)
		released_during_charge = FALSE
		return COMSIG_MOB_CLICK_HANDLED
	if(!needs_charge() || !has_ammunition())
		return ..(source, object, location, control, params, bypass_checks)
	if(world.time < last_fired + get_fire_delay())
		return FALSE

	released_during_charge = FALSE
	arm.show_weapon_pulse(pulse_state, "charge", charge_time)
	charge_timer = addtimer(CALLBACK(src, PROC_REF(finish_charge), source, object, location, control, params, bypass_checks, arm), charge_time, TIMER_STOPPABLE)
	return COMSIG_MOB_CLICK_HANDLED

/obj/item/weapon/gun/mounted/proc/finish_charge(mob/user, atom/object, turf/location, control, params, bypass_checks, obj/item/hardpoint/walker/hand/arm)
	charge_timer = null
	if(QDELETED(object) || gun_holder != arm || !check_walker_pilot(user))
		return
	start_fire(user, object, location, control, params, bypass_checks, TRUE)
	if(released_during_charge && gun_firemode == GUN_FIREMODE_AUTOMATIC)
		reset_fire()
		SEND_SIGNAL(src, COMSIG_GUN_STOP_FIRE)

/obj/item/weapon/gun/mounted/stop_fire(datum/source, atom/object, turf/location, control, params)
	if(charge_timer && source == get_gun_user() && callback_can_stop_fire?.Invoke(source, object, params))
		released_during_charge = TRUE
	return ..()

/obj/item/weapon/gun/mounted/set_gun_user(mob/to_set)
	if(charge_timer && to_set != get_gun_user())
		deltimer(charge_timer)
		charge_timer = null
	return ..()

/obj/item/weapon/gun/mounted/play_firing_sounds(obj/projectile/projectile_to_fire, mob/user)
	. = ..()
	var/obj/item/hardpoint/walker/arm = gun_holder
	if(pulse_state && istype(arm))
		arm.show_weapon_pulse(pulse_state, "fire", discharge_time)

/obj/item/weapon/gun/mounted/able_to_fire(mob/user, is_point_blank = FALSE)
	if(mount_class == GUN_MOUNT_MECHA && !check_walker_pilot(user))
		return FALSE
	return ..()

// The commander's warning shot bypasses able_to_fire().
/obj/item/weapon/gun/mounted/fire_into_air(mob/user)
	if(mount_class != GUN_MOUNT_MECHA)
		return ..()
	return FALSE

/obj/item/weapon/gun/mounted/update_icon()
	return


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/mounted/mecha_smartgun
	name = "M56 High-Caliber Mounted Smartgun"
	desc = "Modified version of standart USCM Smartgun System, mounted on military walkers"

	icon_state = "mech_smartgun_parts"
	item_state = "redy_smartgun"
	pulse_state = "m56"
	discharge_time = 0.3 SECONDS

	current_mag = /obj/item/ammo_magazine/walker/smartgun
	fire_sound = list('sound/weapons/heavy_weapon_firing_sounds/gun_smartgun1.ogg', 'sound/weapons/heavy_weapon_firing_sounds/gun_smartgun2.ogg', 'sound/weapons/heavy_weapon_firing_sounds/gun_smartgun3.ogg')

	start_automatic = TRUE
	start_semiauto = FALSE

	mount_class = GUN_MOUNT_MECHA

	charge_cost = 6

/obj/item/weapon/gun/mounted/mecha_smartgun/set_gun_config_values()
	. = ..()

	set_fire_delay(FIRE_DELAY_TIER_SG)

	fa_scatter_peak = 1
	fa_max_scatter = 0
	scatter = SCATTER_AMOUNT_TIER_1

	damage_mult = BASE_BULLET_DAMAGE_MULT

/obj/item/weapon/gun/mounted/mecha_smartgun/set_bullet_traits()
	LAZYADD(traits_to_give, list(
		BULLET_TRAIT_ENTRY_ID("iff", /datum/element/bullet_trait_iff)
	))


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/mounted/mecha_hmg
	name = "M30 Machine Gun"
	desc = "High-caliber machine gun firing small bursts of AP bullets, tearing into shreds unfortunate fellas on its way."

	icon_state = "mech_minigun_parts"
	item_state = "redy_minigun"
	pulse_state = "m30"
	discharge_time = 0.2 SECONDS

	current_mag = /obj/item/ammo_magazine/walker/hmg
	fire_sound = list('sound/weapons/gun_minigun.ogg')

	start_automatic = TRUE
	start_semiauto = FALSE

	mount_class = GUN_MOUNT_MECHA

	charge_cost = 2

/obj/item/weapon/gun/mounted/mecha_hmg/set_gun_config_values()
	. = ..()

	set_fire_delay(FIRE_DELAY_TIER_9)

	fa_scatter_peak = 1
	fa_max_scatter = 0
	scatter = SCATTER_AMOUNT_TIER_1 + SCATTER_AMOUNT_TIER_2

	damage_mult = BASE_BULLET_DAMAGE_MULT


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/mounted/mecha_wm88
	name = "M88 Mounted Automated Anti-Material rifle"
	desc = "Anti-material rifle mounted on walker for counter-fire against enemy vehicles, each successfull hit will increase firerate and armor penetration"

	icon_state = "mech_wm88_parts"
	item_state = "redy_wm88"

	current_mag = /obj/item/ammo_magazine/walker/wm88

	start_automatic = TRUE
	start_semiauto = FALSE

	mount_class = GUN_MOUNT_MECHA

	charge_cost = 40
	pulse_state = "m88"
	charge_time = 0.3 SECONDS
	discharge_time = 0.6 SECONDS
	var/basic_charge_cost = 40
	var/basic_fire_delay = 1.6 SECONDS

	var/overheat = 0
	var/overheat_rate = 1
	var/overheat_limit = 8
	var/overheat_rate_to_fire_delay = 1
	var/overheat_self_destruction_rate = 2// при финальном перегреве начнет получать урон при стрельбе умноженный на перегрев
	var/overheat_reset_cooldown = 3 SECONDS

	var/list/ammo_overheat_map = list()

	var/steam_effect = /obj/effect/particle_effect/smoke/bad/wm88

/obj/item/weapon/gun/mounted/mecha_wm88/Initialize(mapload)
	update_overheat_ammo_map()

	. = ..()

/obj/item/weapon/gun/mounted/mecha_wm88/needs_charge()
	return !overheat

/obj/item/weapon/gun/mounted/mecha_wm88/set_gun_config_values()
	. = ..()

	set_fire_delay(basic_fire_delay - overheat * overheat_rate_to_fire_delay)
	charge_cost = max(basic_charge_cost * overheat, basic_charge_cost)
	current_mag.default_ammo = ammo_overheat_map["[overheat]"]

	fa_scatter_peak = 1
	fa_max_scatter = 0
	scatter = SCATTER_AMOUNT_TIER_2

	damage_mult = BASE_BULLET_DAMAGE_MULT

/obj/item/weapon/gun/mounted/mecha_wm88/Destroy()
	for(var/value in ammo_overheat_map)
		ammo_overheat_map[value] = null

	. = ..()

/obj/item/weapon/gun/mounted/mecha_wm88/set_gun_user(mob/to_set)
	var/mob/cached_gun_user = get_gun_user()

	. = ..()

	if(to_set == cached_gun_user)
		if(!(comp_lookup[COMSIG_MOB_FIRED_GUN]) && to_set)
			RegisterSignal(cached_gun_user, COMSIG_MOB_FIRED_GUN, PROC_REF(after_fire_effect))
		return
	if(cached_gun_user)
		UnregisterSignal(cached_gun_user, list(COMSIG_MOB_FIRED_GUN))

	if(get_gun_user())
		RegisterSignal(get_gun_user(), COMSIG_MOB_FIRED_GUN, PROC_REF(after_fire_effect))

/obj/item/weapon/gun/mounted/mecha_wm88/set_bullet_traits()
	LAZYADD(traits_to_give, list(
		BULLET_TRAIT_ENTRY_ID("iff", /datum/element/bullet_trait_iff)
	))

/obj/item/weapon/gun/mounted/mecha_wm88/proc/update_overheat_ammo_map()
	var/static/list/options = list(// We have only five options, so just stick with it
		/datum/ammo/bullet/walker/wm88,
		/datum/ammo/bullet/walker/wm88/a20,
		/datum/ammo/bullet/walker/wm88/a30,
		/datum/ammo/bullet/walker/wm88/a40,
		/datum/ammo/bullet/walker/wm88/a50,
	)
	for(var/current_pos = 0 to overheat_limit)
		ammo_overheat_map["[current_pos]"] = options[max(ceil(current_pos / overheat_limit * options.len), 1)]

/obj/item/weapon/gun/mounted/mecha_wm88/proc/after_fire_effect(mob/living/user, obj/item/weapon/gun/used)
	if(src != used)
		return

	var/obj/item/hardpoint/walker/holding_hand = gun_holder
	if(holding_hand)
		holding_hand.recalculate_hardpoint_bonuses()

	overheat = min(overheat + overheat_rate, overheat_limit)
	if(overheat == overheat_limit)
		new steam_effect(get_turf(src))
		var/obj/item/hardpoint/walker/hand = gun_holder
		hand.owner.take_damage_type(overheat_self_destruction_rate * overheat, "abstract", null, null, hand)

	addtimer(CALLBACK(src, PROC_REF(reset_overheat_buff), user), overheat_reset_cooldown, TIMER_OVERRIDE|TIMER_UNIQUE|TIMER_DELETE_ME)

/obj/item/weapon/gun/mounted/mecha_wm88/proc/reset_overheat_buff(mob/user)
	SIGNAL_HANDLER

	overheat = 0
	var/obj/item/hardpoint/walker/arm = gun_holder
	if(arm?.owner && arm.mounted_gun == src)
		arm.recalculate_hardpoint_bonuses()
	else
		set_gun_config_values()

	to_chat(user, SPAN_WARNING("[src] beeps as it's extinguish."))

/obj/effect/particle_effect/smoke/bad/wm88
	smokeranking = SMOKE_RANK_MED
	time_to_live = 8

/obj/effect/particle_effect/smoke/bad/wm88/affect(mob/living/carbon/affected_mob)
	. = ..()
	if(!.)
		return FALSE

	if(affected_mob.internal != null && affected_mob.wear_mask && (affected_mob.wear_mask.flags_inventory & ALLOWINTERNALS))
		return FALSE
	if(issynth(affected_mob))
		return FALSE

	if(prob(20))
		affected_mob.drop_held_item()
	affected_mob.apply_damage(15, BURN)
	to_chat(affected_mob, SPAN_WARNING("YOUR FLASH IS BURNED BY HOT STEAM"))
	if(affected_mob.coughedtime < world.time && !affected_mob.stat)
		affected_mob.coughedtime = world.time + 2 SECONDS
		if(ishuman(affected_mob)) //Humans only to avoid issues
			affected_mob.emote("scream")


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/mounted/mecha_shotgun8g
	name = "M32 Mounted Shotgun"
	desc = "8 Gauge shotgun firing wave of AP bullets ineffective at distance, mounted on military walkers for devastation pacify"

	icon_state = "mech_shotgun8g_parts"
	item_state = "redy_shotgun8g"
	pulse_state = "m32"
	discharge_time = 0.5 SECONDS

	current_mag = /obj/item/ammo_magazine/walker/shotgun8g
	fire_sound = list('sound/weapons/gun_type23.ogg')

	mount_class = GUN_MOUNT_MECHA

	charge_cost = 4

/obj/item/weapon/gun/mounted/mecha_shotgun8g/set_gun_config_values()
	. = ..()

	set_fire_delay(FIRE_DELAY_TIER_SHOTGUN_BASE)


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/mounted/mecha_plasma
	name = "L55 \"Lazarus\" Heavy Plasma Cannon"
	desc = "This is for sure abomination of mobile ground unit weapons. This gun consume a lot of energy and can have literally deadly recoil. Only heavy platforms can use it. Very limited edition, result can vary due to low production scale."

	icon_state = "l55"
	item_state = "redy_l55"

	ammo = /datum/ammo/energy/walker/plasma
	fire_sound = list('sound/effects/phasein.ogg')

	mount_class = GUN_MOUNT_MECHA

	charge_cost = 2000
	pulse_state = "l55"
	charge_time = 0.6 SECONDS
	discharge_time = 1 SECONDS

/obj/item/weapon/gun/mounted/mecha_plasma/set_gun_config_values()
	. = ..()

	set_fire_delay(15 SECONDS)

/obj/item/weapon/gun/mounted/mecha_plasma/load_into_chamber()
	in_chamber = create_bullet(ammo, initial(name))
	return in_chamber

/obj/item/weapon/gun/mounted/mecha_plasma/has_ammunition()
	return TRUE

/obj/item/weapon/gun/mounted/mecha_plasma/reload_into_chamber()
	return TRUE



//////////////////////////////////////////////////////////////
// GRENADE LAUNCHERS


/obj/item/weapon/gun/launcher/grenade/mounted
	name = "placeholder"
	desc = "placeholder."

	icon = 'code_ru/icons/obj/vehicles/mech_guns.dmi'
	icon_state = "holder"
	item_state = "holder"

	item_icons = list()

	preload = null

	w_class = SIZE_HUGE
	flags_gun_features = GUN_UNUSUAL_DESIGN|GUN_AUTO_EJECTOR|GUN_WIELDED_FIRING_ONLY|GUN_RECOIL_BUILDUP
	flags_mounted_gun_features = GUN_MOUNTING|GUN_ONLY_MOUNTING
	gun_category = GUN_CATEGORY_MOUNTED

	start_automatic = TRUE
	start_semiauto = FALSE

	lineart_ru = TRUE

/obj/item/weapon/gun/launcher/grenade/mounted/start_fire(datum/source, atom/object, turf/location, control, params, bypass_checks = FALSE)
	var/obj/item/hardpoint/walker/hand/arm = gun_holder
	var/mob/pilot = get_gun_user()
	if(!istype(arm) || !arm.owner || arm.mounted_gun != src || !pilot || source != pilot || pilot.throw_mode)
		return FALSE
	var/atom/aim = get_turf_on_clickcatcher(object, pilot, params)
	if(QDELETED(aim) || !arm.can_fire(pilot, aim, params, FALSE))
		return FALSE

	set_target(aim)
	SEND_SIGNAL(src, COMSIG_GUN_FIRE)
	return COMSIG_MOB_CLICK_HANDLED

/obj/item/weapon/gun/launcher/grenade/mounted/Fire(atom/target, mob/living/user, params, reflex = FALSE, dual_wield)
	set waitfor = FALSE
	if(!user || user != get_gun_user() || !gun_holder || !target)
		return NONE
	if(length(cylinder.contents) && get_dist(get_turf(user), get_turf(target)) <= 2)
		var/obj/item/explosive/grenade/round_to_fire = cylinder.contents[1]
		if(round_to_fire.dangerous)
			to_chat(user, SPAN_WARNING("The grenade launcher beeps a warning noise. You are too close!"))
			return NONE
	return ..()

/obj/item/weapon/gun/launcher/grenade/mounted/handle_fire(atom/target, mob/living/user, params, reflex = FALSE, dual_wield, check_for_attachment_fire, akimbo, fired_by_akimbo)
	var/obj/item/hardpoint/walker/hand/arm = gun_holder
	fire_grenade(target, user)
	arm.show_weapon_pulse("g67", "fire", 0.6 SECONDS)
	return TRUE

/obj/item/weapon/gun/launcher/grenade/mounted/afterattack(atom/target, mob/user, flag)
	return

/obj/item/weapon/gun/launcher/grenade/mounted/able_to_fire(mob/living/user)
	if(!check_walker_pilot(user))
		return FALSE
	return ..()

/obj/item/weapon/gun/launcher/grenade/mounted/fire_into_air(mob/user)
	return FALSE

/obj/item/weapon/gun/launcher/grenade/mounted/update_icon()
	return


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/launcher/grenade/mounted/mecha_grenade_launcher
	name = "G67 \"Demoman\" Grenade Launcher"
	desc = "Developed for long range air support and cutting off reinforcements, do very well with wiping out enemy fortifications. Do you know why is there only good demomans? Because all bad is dead already."

	icon_state = "g67"
	item_state = "redy_g67"

	preload = /obj/item/explosive/grenade/incendiary/airburst

	mount_class = GUN_MOUNT_MECHA

	is_lobbing = TRUE
	direct_draw = FALSE
	internal_slots = 24

	charge_cost = 2

/obj/item/weapon/gun/launcher/grenade/mounted/mecha_grenade_launcher/set_gun_config_values()
	. = ..()

	set_fire_delay(FIRE_DELAY_TIER_1)




//////////////////////////////////////////////////////////////
// ROCKET LAUNCHERS


/obj/item/weapon/gun/launcher/rocket/mounted
	name = "placeholder"
	desc = "placeholder."

	icon = 'code_ru/icons/obj/vehicles/mech_guns.dmi'
	icon_state = "holder"
	item_state = "holder"

	item_icons = list()

	current_mag = null

	w_class = SIZE_HUGE
	flags_gun_features = GUN_AUTO_EJECTOR|GUN_WIELDED_FIRING_ONLY
	flags_mounted_gun_features = GUN_MOUNTING|GUN_ONLY_MOUNTING
	gun_category = GUN_CATEGORY_MOUNTED

	skill_locked = FALSE

	lineart_ru = TRUE

/obj/item/weapon/gun/launcher/rocket/mounted/able_to_fire(mob/living/user)
	if(!check_walker_pilot(user))
		return FALSE
	return ..()

/obj/item/weapon/gun/launcher/rocket/mounted/fire_into_air(mob/user)
	return FALSE

/obj/item/weapon/gun/launcher/rocket/mounted/update_icon()
	return


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/launcher/rocket/mounted/mecha_tactical_missile
	name = "Tactical Missile Launcher"
	desc = "Tactical missile launcher."

	icon_state = "m2558"
	item_state = "redy_m2558"

	current_mag = /obj/item/ammo_magazine/rocket/walker/brute
	mount_class = GUN_MOUNT_MECHA

	charge_cost = 150

	var/f_aiming_time = 3.5 SECONDS
	var/aiming = FALSE

/obj/item/weapon/gun/launcher/rocket/mounted/mecha_tactical_missile/proc/clear_missile_path(turf/origin, atom/target)
	var/turf/destination = get_turf(target)
	if(!origin || !destination || destination.z != origin.z || (target != destination && target.loc != destination))
		return FALSE
	var/list/turf/path = get_line(origin, destination, include_start_atom = FALSE)
	for(var/turf/tile in path)
		if(tile.opacity && tile != target)
			return FALSE
		for(var/obj/blocker in tile)
			if(blocker.opacity && blocker != target)
				return FALSE
	return TRUE

/obj/item/weapon/gun/launcher/rocket/mounted/mecha_tactical_missile/handle_fire(atom/target, mob/living/user, params, reflex = FALSE, dual_wield, check_for_attachment_fire, akimbo, fired_by_akimbo)
	if(aiming)
		return

	var/start_turf = get_turf(user)
	if(!(istype(target, /obj/structure) || istype(target, /turf/closed/wall) || istype(target, /mob)))
		to_chat(user, SPAN_WARNING("Invalid target!"))
		return

	if(!current_mag?.current_rounds)
		return

	if(!clear_missile_path(start_turf, target))
		to_chat(user, SPAN_WARNING("Target obscured!"))
		return

	aiming = TRUE
	var/beam = "laser_beam_guided"
	var/lockon = "sniper_lockon_guided"
	var/image/lockon_icon = image(icon = 'icons/effects/Targeted.dmi', icon_state = lockon)
	target.overlays += lockon_icon

	var/image/lockon_direction_icon
	lockon_direction_icon = image(icon = 'icons/effects/Targeted.dmi', icon_state = "[lockon]_direction", dir = get_cardinal_dir(target, user))
	target.overlays += lockon_direction_icon
	var/datum/beam/laser_beam
	laser_beam = target.beam(start_turf, beam, 'icons/effects/beam.dmi', (f_aiming_time + 1 SECONDS), beam_type = /obj/effect/ebeam/laser/intense)
	laser_beam.visuals.alpha = 0
	animate(laser_beam.visuals, alpha = initial(laser_beam.visuals.alpha), f_aiming_time, easing = SINE_EASING|EASE_OUT)

	if(do_after(user, f_aiming_time, INTERRUPT_ALL, BUSY_ICON_HOSTILE))
		if(!QDELETED(target) && check_walker_pilot(user) && current_mag?.current_rounds)
			var/obj/vehicle/walker/vessel = user.loc
			if(!vessel.can_consume_energy(0))
				to_chat(user, SPAN_WARNING("Reactor offline. Launch cancelled."))
			else if(clear_missile_path(get_turf(user), target))
				. = ..()
			else
				to_chat(user, SPAN_WARNING("Target obscured. Launch cancelled."))

	if(!QDELETED(target))
		target.overlays -= lockon_icon
		target.overlays -= lockon_direction_icon
	qdel(laser_beam)
	aiming = FALSE

/obj/item/weapon/gun/launcher/rocket/mounted/mecha_tactical_missile/make_rocket(mob/user, drop_override = 0, empty = TRUE)
	if(empty)
		return

	. = ..()




//////////////////////////////////////////////////////////////
// SHOTGUNS


/obj/item/weapon/gun/shotgun/mounted
	name = "placeholder"
	desc = "placeholder."

	icon = 'code_ru/icons/obj/vehicles/mech_guns.dmi'
	icon_state = "holder"
	item_state = "holder"

	item_icons = list()

	current_mag = null

	w_class = SIZE_HUGE
	flags_gun_features = GUN_UNUSUAL_DESIGN|GUN_WIELDED_FIRING_ONLY
	flags_mounted_gun_features = GUN_MOUNTING|GUN_ONLY_MOUNTING
	gun_category = GUN_CATEGORY_MOUNTED

	lineart_ru = TRUE

/obj/item/weapon/gun/shotgun/mounted/update_icon()
	return




//////////////////////////////////////////////////////////////
// FLAMETHROWERS


/obj/item/weapon/gun/flamer/mounted
	name = "placeholder"
	desc = "placeholder."

	icon = 'code_ru/icons/obj/vehicles/mech_guns.dmi'
	icon_state = "holder"
	item_state = "holder"

	item_icons = list()

	current_mag = null

	w_class = SIZE_HUGE
	flags_gun_features = GUN_UNUSUAL_DESIGN|GUN_WIELDED_FIRING_ONLY
	flags_mounted_gun_features = GUN_MOUNTING|GUN_ONLY_MOUNTING
	gun_category = GUN_CATEGORY_MOUNTED

	lineart_ru = TRUE

/obj/item/weapon/gun/flamer/mounted/able_to_fire(mob/user, is_point_blank = FALSE)
	if(!check_walker_pilot(user))
		return FALSE
	return ..()

/obj/item/weapon/gun/flamer/mounted/fire_into_air(mob/user)
	return FALSE

/obj/item/weapon/gun/flamer/mounted/update_icon()
	return


//////////////////////////////////////////////////////////////


/obj/item/weapon/gun/flamer/mounted/mecha_flamer
	name = "F40 \"Hellfire\" Flamethower"
	desc = "Powerful flamethower, that can send any unprotected target straight to hell."

	icon_state = "mech_flamer_parts"
	item_state = "redy_flamer"

	current_mag = /obj/item/ammo_magazine/flamer_tank/walker
	fire_sound = list('sound/weapons/gun_flamethrower2.ogg')

	mount_class = GUN_MOUNT_MECHA

	charge_cost = 1

/obj/item/weapon/gun/flamer/mounted/mecha_flamer/unleash_flame(atom/target, mob/living/user)
	var/obj/item/hardpoint/walker/hand/arm = gun_holder
	if(istype(arm) && length(current_mag?.reagents?.reagent_list))
		arm.show_weapon_pulse("f40", "fire", 0.6 SECONDS)
	return ..()

/obj/item/weapon/gun/launcher/rocket/mounted/mecha_tactical_missile/play_firing_sounds(obj/projectile/projectile_to_fire, mob/user)
	. = ..()
	var/obj/item/hardpoint/walker/launcher = gun_holder
	if(istype(launcher))
		launcher.show_weapon_pulse("m2558", "fire", 0.7 SECONDS)
