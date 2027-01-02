/obj/vehicle/walker/Collide(atom/A)
	if(QDELETED(A))
		return FALSE
	A.last_bumped = world.time
	A.Collided(src)
	if(QDELETED(A))
		return FALSE
	// Apply trample damage only after the step succeeds.
	if(ishuman(A))
		return TRUE
	return A.handle_vehicle_bump(src)

/obj/vehicle/walker/proc/trample_human(mob/living/carbon/human/victim)
	var/mob/living/driver = seats[VEHICLE_DRIVER]
	var/obj/limb/leg = victim.get_limb(pick("l_leg", "r_leg"))
	if(!leg || (leg.status & LIMB_DESTROYED))
		leg = victim.get_limb("chest")
	victim.KnockDown(2 SECONDS)
	victim.last_damage_data = create_cause_data("[initial(name)] roadkill", driver)
	if(victim.apply_damage(50, BRUTE, leg, no_limb_loss = TRUE, firer = driver))
		leg?.fracture(100)
	victim.visible_message(SPAN_DANGER("[src] steps on [victim]!"), SPAN_DANGER("[src] steps on you!"))
	playsound(loc, "punch", 25, 1)
	log_attack("[key_name(victim)] was trampled by [key_name(driver)] with [src].")
	if(victim.faction == driver.faction)
		to_chat(driver, SPAN_WARNING("You trampled an ally!"))
		msg_admin_ff("[key_name(driver)] trampled [key_name(victim)] with [src] in [get_area(src)] [ADMIN_JMP(driver)] [ADMIN_PM(driver)]", TRUE, loc.z)

/obj/vehicle/walker/Collided(atom/A)
	. = ..()

	var/mob/living/carbon/xenomorph/crusher/crusher = A
	if(!istype(crusher))
		return
	if(!HAS_TRAIT(crusher, TRAIT_LAUNCHED))
		return
	collision_result(250, crusher)

/obj/vehicle/walker/handle_charge_collision(mob/living/carbon/xenomorph/xeno, datum/action/xeno_action/onclick/charger_charge/charger_ability)
	xeno.visible_message(SPAN_DANGER("[xeno] rams into [src] and skids to a halt!"), SPAN_XENOWARNING("We ram into [src] and skid to a halt!"))
	collision_result(charger_ability.momentum * 20, xeno)
	charger_ability.stop_momentum()

/obj/vehicle/walker/onZImpact(turf/impact_turf, height)
	collision_result(height * 100, src)

// The fucking domino effect)))
/obj/vehicle/walker/proc/collision_result(damage, atom/collision_reason)
	take_damage_type(damage, "blunt", collision_reason)
	playsound(src, pick_weight(list('code_ru/sound/vehicle/walker/mecha_crusher.ogg' = 49, 'code_ru/sound/vehicle/walker/mecha_crusher_metal_pipe.ogg' = 1)), 35)
	var/turf/target = get_step(src, collision_reason.dir)
	var/list/cached_interactions = list()
	for(var/atom/movable/potential_atom in target)
		if(ismob(potential_atom))
			cached_interactions += potential_atom
			continue
		if(istype(potential_atom, /obj/vehicle/walker) && src != potential_atom)
			cached_interactions += potential_atom

	var/turn_angle = turning_angle(dir, collision_reason.dir)
	Move(target)
	rotate_hardpoints(turn_angle)
	if(flags_atom & NO_ZFALL)
		update_shadow(hardpoints_by_slot[WALKER_HARDPOIN_SPINAL])
		shadow_holder.dir = dir

	var/obj/item/hardpoint/walker/head_protection = hardpoints_by_slot[WALKER_HARDPOIN_HEAD]
	if(!head_protection && seats[VEHICLE_DRIVER] && prob(50))
		var/mob/living/unlucky_mob = seats[VEHICLE_DRIVER]
		unlucky_mob.unset_interaction()
		unlucky_mob.apply_damage(40, BRUTE)
		unlucky_mob.SetKnockDown(2 SECONDS)
		unlucky_mob.Move(get_step(src, collision_reason.dir))

	for(var/atom/movable/unlucky as anything in cached_interactions)
		if(ismob(unlucky))
			var/mob/living/unlucky_mob = unlucky
			unlucky_mob.apply_damage(damage * (unlucky_mob.mob_size + 0.5), BRUTE)
			unlucky_mob.SetKnockDown(2 SECONDS)
			continue
		if(istype(unlucky, /obj/vehicle/walker))
			var/obj/vehicle/walker/unlucky_vessel = unlucky
			unlucky_vessel.collision_result(damage, src)

	var/obj/item/hardpoint/walker/reactor/energy_source = hardpoints_by_slot[WALKER_HARDPOIN_INTERNAL]
	if(energy_source)
		energy_source.reboot_reactor(damage / 10)
	swith_visual_position(90, -20)
	addtimer(CALLBACK(src, PROC_REF(swith_visual_position), 0, 0), damage / 10 - 2, TIMER_OVERRIDE|TIMER_UNIQUE|TIMER_DELETE_ME)

/obj/structure/machinery/door/airlock/multi_tile/almayer/dropshiprear/handle_vehicle_bump(obj/vehicle/some_vehicle)
	. = ..()

	if(!istype(some_vehicle, /obj/vehicle/walker))
		return
	if(!linked_dropship?.in_flyby)
		return

	var/obj/vehicle/walker/vessel = some_vehicle
	vessel.prepare_titan_fall(linked_dropship)
