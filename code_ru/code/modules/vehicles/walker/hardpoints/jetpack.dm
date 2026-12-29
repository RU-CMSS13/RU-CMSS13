/obj/item/hardpoint/walker/spinal/jetpack
	icon_state = "jetpack"
	disp_icon_state = "jetpack"

	name = "\"B-2 Spirit\" Jetpack"
	desc = "Special \"B-2 Spirit\" modification, spread democracy where nobody can reach! Jump in and even faster move out of combat zone after delivering payload."

	verbs_list = list(/obj/vehicle/walker/proc/jetpack, /obj/vehicle/walker/proc/jetpack_evac, /obj/vehicle/walker/proc/z_up, /obj/vehicle/walker/proc/z_down)
	actions_list = list(/datum/action/walker/jetpack, /datum/action/walker/jetpack_evac, /datum/action/walker/move_z_up, /datum/action/walker/move_z_down)

	move_delay = 4
	move_max_momentum = 8
	move_turn_momentum_loss_factor = 1
	move_momentum_build_factor = 1

	var/fuel = 200
	var/fuel_max = 200
	var/fuel_recover_rate = 2

	var/flying = FALSE
	var/fuel_consumption_rate = 8
	var/fuel_timer_id
	/// Account for short flights between SSobj ticks, in world.time units.
	var/last_fuel_check = 0
	var/prepaid_flight = FALSE

	var/list/move_sounds = null
	var/list/turn_sounds = null
	var/list/cache_move_sounds = null
	var/list/cache_turn_sounds = null

	var/performing_action = FALSE

/obj/item/hardpoint/walker/spinal/jetpack/deactivate(obj/vehicle/walker/vessel)
	. = ..()

	if(flying)
		end_flight(vessel)

/obj/item/hardpoint/walker/spinal/jetpack/tgui_additional_data()
	. = ..()

	var/list/data = list()
	.["hardpoint_data_additional"] += list(data)
	data["value_name"] = "Fuel"
	data["current_value"] = fuel
	data["max_value"] = fuel_max

/obj/item/hardpoint/walker/spinal/jetpack/on_source_process(delta_time)
	. = ..()
	if(!.)
		return

	var/obj/vehicle/walker/vessel = owner
	if(prepaid_flight)
		return
	if(flying)
		burn_fuel()
		if(!fuel)
			vessel.visible_message(SPAN_WARNING("[vessel]'s jetpack runs out of fuel!"))
			end_flight(vessel)
		return

	// Only recharge for the part of this tick spent on the ground.
	var/ground_time = min(delta_time, (world.time - last_fuel_check) / (1 SECONDS))
	var/fuel_to_recover = min(fuel_recover_rate * ground_time, fuel_max - fuel)
	if(!fuel_to_recover || !vessel.can_consume_energy(fuel_to_recover * 2))
		return
	vessel.consume_energy(fuel_to_recover * 2)

	fuel = min(fuel + fuel_to_recover * vessel.misc_multipliers["reactor_buff"], fuel_max)

/obj/item/hardpoint/walker/spinal/jetpack/proc/burn_fuel()
	var/elapsed = (world.time - last_fuel_check) / (1 SECONDS)
	last_fuel_check = world.time
	var/previous_fuel = fuel
	fuel = max(0, fuel - fuel_consumption_rate * elapsed)
	// Crossing the threshold catches ticks that skip past 30% without repeating the alert.
	var/low_fuel_threshold = fuel_max * 0.3
	if(previous_fuel > low_fuel_threshold && fuel <= low_fuel_threshold)
		var/obj/vehicle/walker/vessel = owner
		if(!vessel)
			return
		var/mob/pilot = vessel.seats[VEHICLE_DRIVER]
		if(pilot?.client && pilot.loc == vessel)
			playsound_client(pilot.client, 'code_ru/sound/vehicle/walker/jetpack_low_fuel.ogg', null, 50)

/obj/item/hardpoint/walker/spinal/jetpack/proc/begin_transfer(obj/vehicle/walker/vessel)
	// A full tank buys the entire dropship transfer, including its animation.
	if(!health || performing_action || prepaid_flight || fuel < fuel_max || owner != vessel || !vessel.can_consume_energy(0))
		return FALSE
	if(flying)
		burn_fuel()
		if(fuel < fuel_max)
			return FALSE
	else
		start_flying(vessel)
	if(fuel_timer_id)
		deltimer(fuel_timer_id)
		fuel_timer_id = null
	prepaid_flight = TRUE
	fuel = 0
	return TRUE

/obj/item/hardpoint/walker/spinal/jetpack/proc/finish_transfer(obj/vehicle/walker/vessel)
	if(prepaid_flight && owner == vessel)
		end_flight(vessel)

/obj/item/hardpoint/walker/spinal/jetpack/proc/start_flying(obj/vehicle/walker/vessel)
	flying = TRUE
	last_fuel_check = world.time
	vessel.flags_atom |= NO_ZFALL
	cache_move_sounds = vessel.move_sounds
	cache_turn_sounds = vessel.turn_sounds
	vessel.move_sounds = move_sounds
	vessel.turn_sounds = turn_sounds
	vessel.update_shadow(src)
	vessel.recalculate_hardpoints()

/obj/item/hardpoint/walker/spinal/jetpack/proc/on_fuel_empty()
	fuel_timer_id = null
	if(!flying || prepaid_flight || !owner)
		return
	var/obj/vehicle/walker/vessel = owner
	fuel = 0
	vessel.visible_message(SPAN_WARNING("[vessel]'s jetpack runs out of fuel!"))
	end_flight(vessel)

/obj/item/hardpoint/walker/spinal/jetpack/proc/end_flight(obj/vehicle/walker/vessel)
	if(fuel_timer_id)
		deltimer(fuel_timer_id)
		fuel_timer_id = null
	if(!prepaid_flight)
		burn_fuel()
	prepaid_flight = FALSE
	flying = FALSE
	last_fuel_check = world.time
	vessel.flags_atom &= ~NO_ZFALL
	vessel.move_sounds = cache_move_sounds// initial() don't work on list? Since when?
	vessel.turn_sounds = cache_turn_sounds
	vessel.shadow_holder.forceMove(vessel)
	vessel.recalculate_hardpoints()
	vessel.update_icon()
	var/turf/under = get_turf(vessel)
	if(istype(under, /turf/open_space))
		under.on_throw_end(vessel)

/obj/item/hardpoint/walker/spinal/jetpack/proc/prepare_titan_raise(mob/user, obj/vehicle/walker/vessel)
	var/obj/structure/dropship_equipment/equipment
	for(var/shuttle_tag in list(DROPSHIP_ALAMO, DROPSHIP_NORMANDY))
		var/obj/docking_port/mobile/marine_dropship/dropship = SSshuttle.getShuttle(shuttle_tag)
		if(!dropship?.in_flyby)
			continue
		for(equipment as anything in dropship.equipments)
			if(!istype(equipment, /obj/structure/dropship_equipment/medevac_system) &&\
			!istype(equipment, /obj/structure/dropship_equipment/fulton_system) &&\
			!istype(equipment, /obj/structure/dropship_equipment/paradrop_system))
				equipment = null
				continue
			break
	if(!equipment)
		to_chat(user, SPAN_WARNING("Shuttle need to have recovery equipment!"))
		return
	var/area/vessel_area = get_area(get_turf(src))
	if(!vessel_area || vessel_area.ceiling > CEILING_GLASS)
		to_chat(user, SPAN_WARNING("Ceiling stops mech from flying."))
		return
	if(!begin_transfer(vessel))
		to_chat(user, SPAN_WARNING("Jetpack Evac requires a full tank. Land and recharge first."))
		return
	vessel.titan_raise(src, get_turf(equipment), 4 SECONDS)

/obj/item/hardpoint/walker/spinal/jetpack/proc/change_flying_state()
	if(flying)
		owner.visible_message(SPAN_WARNING("[owner] extinguishes [src] nozzles."))
		end_flight(owner)
	else
		owner.visible_message(SPAN_WARNING("[owner] ignites [src] nozzles."))
		start_flying(owner)
		// SSobj checks every two seconds. Land at the actual fuel deadline.
		var/flight_duration = ceil(fuel * (1 SECONDS) / fuel_consumption_rate)
		fuel_timer_id = addtimer(CALLBACK(src, PROC_REF(on_fuel_empty)), flight_duration, TIMER_STOPPABLE|TIMER_DELETE_ME)
		owner.update_icon()

/obj/item/hardpoint/walker/spinal/jetpack/proc/handle_move_z_up(mob/user, obj/vehicle/walker/vessel)
	if(!flying || performing_action || prepaid_flight)
		return
	burn_fuel()
	if(!fuel)
		end_flight(vessel)
		return
	var/turf/above = SSmapping.get_turf_above(get_turf(src))
	if(istype(above, /turf/open_space))
		visible_message(SPAN_WARNING("Nozzles of [src] burns hard to lift [vessel]."))
		var/turf/current = get_turf(src)
		if(!istype(current, /turf/open_space))
			if(fuel <= fuel_consumption_rate * 2)
				to_chat(user, SPAN_WARNING("Not enough fuel to complete the climb."))
				return
			vessel.flight_start(src, above, 2 SECONDS)
		else
			vessel.forceMove(above)
	else
		to_chat(user, SPAN_WARNING("Seems there no free space above us!"))

/obj/item/hardpoint/walker/spinal/jetpack/proc/handle_move_z_down(mob/user, obj/vehicle/walker/vessel)
	if(!flying || performing_action || prepaid_flight)
		return
	burn_fuel()
	if(!fuel)
		end_flight(vessel)
		return
	if(istype(get_turf(src), /turf/open_space))
		var/turf/below = SSmapping.get_turf_below(get_turf(src))
		visible_message(SPAN_WARNING("Nozzles of [src] burns less to descend [vessel]."))
		if(!istype(below, /turf/open_space))
			vessel.flight_end(src, below, 2 SECONDS)
		else
			vessel.forceMove(below)
	else
		to_chat(user, SPAN_WARNING("Seems there no free space below us!"))

/obj/item/hardpoint/walker/spinal/jetpack/proc/perform_action(time)
	performing_action = TRUE
	addtimer(VARSET_CALLBACK(src, performing_action, FALSE), time, TIMER_OVERRIDE|TIMER_UNIQUE|TIMER_DELETE_ME)
