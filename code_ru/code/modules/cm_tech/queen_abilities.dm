#define TECH_BLOCKADE_SIZE 3

/datum/action/xeno_action/activable/blockade/proc/can_place_tech_blockade(mob/living/carbon/xenomorph/queen/queen, turf/location)
	if(!queen.ovipositor || !charges || !location || location.z != queen.z || !(location in view(queen)))
		return FALSE
	if(!is_ground_level(location.z))
		return FALSE
	var/turf/end = locate(location.x + TECH_BLOCKADE_SIZE - 1, location.y + TECH_BLOCKADE_SIZE - 1, location.z)
	if(!end)
		return FALSE
	for(var/turf/tile as anything in block(location, end))
		if(!istype(tile, /turf/open) || tile.density || !tile.weeds || tile.weeds.linked_hive != queen.hive)
			return FALSE
		for(var/atom/movable/occupant in tile)
			if(ismob(occupant) || occupant.density)
				return FALSE
	return TRUE

/datum/action/xeno_action/activable/blockade/use_ability(atom/target)
	var/mob/living/carbon/xenomorph/queen/queen = owner
	var/turf/location = get_turf(target)
	if(!istype(queen) || !can_place_tech_blockade(queen, location))
		to_chat(queen, SPAN_XENOWARNING("The blockade requires a clear three by three area of our weeds."))
		return FALSE
	if(!queen.check_state(TRUE) || !action_cooldown_check() || !check_plasma_owner(plasma_cost))
		return FALSE
	if(!do_after(queen, time_taken, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_BUILD))
		return FALSE
	if(!can_place_tech_blockade(queen, location) || !queen.check_state(TRUE) || !check_and_use_plasma_owner(plasma_cost))
		return FALSE
	var/obj/effect/alien/resin/resin_pillar/pillar = new pillar_type(location)
	pillar.start_decay(brittle_time, decay_time)
	apply_cooldown()
	return ..()

#undef TECH_BLOCKADE_SIZE

/datum/action/xeno_action/activable/place_queen_beacon/proc/valid_beacon_target(mob/living/carbon/xenomorph/queen/queen, turf/location)
	if(QDELETED(queen) || !queen.ovipositor || !charges || !location || location.density || location.z != queen.z)
		return FALSE
	if(location.weeds?.hivenumber != queen.hivenumber)
		return FALSE
	for(var/atom/movable/occupant in location)
		if(occupant.density)
			return FALSE
	return TRUE

/datum/action/xeno_action/activable/place_queen_beacon/use_ability(atom/target)
	var/mob/living/carbon/xenomorph/queen/queen = owner
	var/turf/location = get_turf(target)
	if(!istype(queen) || !queen.check_state() || !valid_beacon_target(queen, location))
		to_chat(queen, SPAN_XENOWARNING("The beacon needs a clear tile of our weeds on this level."))
		return FALSE
	if(!do_after(queen, 1 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_FRIENDLY))
		return FALSE
	if(!valid_beacon_target(queen, location))
		return FALSE
	xeno_message(SPAN_XENONOTICE("The Queen is rallying the hive to her beacon!"), hivenumber = queen.hivenumber)
	// Wait before transport rather than leaving movement-blocking signals on the entire hive.
	if(!do_after(queen, 3 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_FRIENDLY))
		return FALSE
	if(!queen.check_state() || !valid_beacon_target(queen, location))
		return FALSE
	for(var/mob/living/carbon/xenomorph/xeno as anything in queen.hive.totalXenos.Copy())
		if(xeno == queen || QDELETED(xeno) || xeno.stat == DEAD || xeno.hivenumber != queen.hivenumber || xeno.z != queen.z || xeno.buckled || !isturf(xeno.loc) || xeno.is_ventcrawling)
			continue
		to_chat(xeno, SPAN_XENONOTICE("You tunnel to the Queen's beacon!"))
		xeno.forceMove(location)
	return ..()

/datum/action/xeno_action/activable/tech_artillery_blob
	name = "Artillery Blob"
	ability_description = "Launch a purchased neurotoxic gas glob without changing the Queen's normal spit type."
	action_icon_state = "bombard"
	xeno_cooldown = 4 SECONDS
	charges = 0
	plasma_cost = /datum/ammo/xeno/boiler_gas::spit_cost

/datum/action/xeno_action/activable/tech_artillery_blob/use_ability(atom/target)
	var/mob/living/carbon/xenomorph/queen/queen = owner
	var/turf/location = get_turf(target)
	var/datum/ammo/xeno/boiler_gas/gas = GLOB.ammo_list[/datum/ammo/xeno/boiler_gas]
	if(!istype(queen) || !gas || !charges || !location || location.z != queen.z || get_dist(queen, location) > gas.max_range)
		return FALSE
	XENO_ACTION_CHECK(queen)
	queen.visible_message(SPAN_WARNING("[queen] prepares a massive gas glob!"), SPAN_XENONOTICE("We prepare to spit a massive gas glob!"))
	if(!do_after(queen, gas.spit_windup, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_HOSTILE))
		return FALSE
	if(QDELETED(location) || location.z != queen.z || get_dist(queen, location) > gas.max_range || !charges)
		return FALSE
	XENO_ACTION_CHECK_USE_PLASMA(queen)
	playsound(queen, 'sound/effects/blobattack.ogg', 25, TRUE)
	var/obj/projectile/projectile = new(get_turf(queen), create_cause_data(gas.name, queen))
	projectile.generate_bullet(gas)
	projectile.permutated += queen
	projectile.def_zone = queen.get_limbzone_target()
	projectile.fire_at(location, queen, queen, gas.max_range, gas.shell_speed)
	apply_cooldown()
	return ..()
