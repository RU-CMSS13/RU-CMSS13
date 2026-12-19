/proc/xeno_ai_castes()
	return list(XENO_CASTE_LARVA, XENO_CASTE_PREDALIEN_LARVA, XENO_CASTE_FACEHUGGER, XENO_CASTE_LESSER_DRONE, XENO_CASTE_RUNNER, XENO_CASTE_DRONE, XENO_CASTE_CARRIER, XENO_CASTE_HIVELORD, XENO_CASTE_BURROWER, XENO_CASTE_PRAETORIAN, XENO_CASTE_RAVAGER, XENO_CASTE_SENTINEL, XENO_CASTE_SPITTER, XENO_CASTE_LURKER, XENO_CASTE_WARRIOR, XENO_CASTE_DEFENDER, XENO_CASTE_QUEEN, XENO_CASTE_CRUSHER, XENO_CASTE_BOILER, XENO_CASTE_PREDALIEN, XENO_CASTE_HELLHOUND, XENO_CASTE_KING, XENO_CASTE_DESPOILER)

/// Spawn a selected hive xeno in any mode. Returns the mob or null.
/proc/spawn_ai_xeno(turf/spawn_turf, caste_name, hive_id = XENO_HIVE_NORMAL, with_ai = TRUE, allow_stack = FALSE)
	if(!(caste_name in xeno_ai_castes()) || !spawn_turf || istype(spawn_turf, /turf/open/space) || (!allow_stack && is_blocked_turf(spawn_turf)) || (with_ai && length(SSxeno_ai.ai_mobs) >= SSxeno_ai.max_active_bots))
		return
	if(allow_stack)
		for(var/atom/movable/obstacle in spawn_turf)
			if(obstacle.density && !isxeno(obstacle))
				return
	var/xeno_type = GLOB.RoleAuthority.get_caste_by_text(caste_name)
	if(!ispath(xeno_type, /mob/living/carbon/xenomorph))
		return
	var/mob/living/carbon/xenomorph/new_xeno = new xeno_type(spawn_turf, null, hive_id)
	if(QDELETED(new_xeno))
		return
	if(!with_ai || new_xeno.client || new_xeno.key)
		return new_xeno
	new_xeno.a_intent = (islarva(new_xeno) || isfacehugger(new_xeno)) ? INTENT_HELP : INTENT_HARM
	new /datum/xeno_ai_brain/xeno(new_xeno, SSxeno_ai.ai_mobs)
	return new_xeno

/datum/xeno_ai_brain/xeno
	var/mob/living/carbon/human/current_target
	var/ai_range = XENO_AI_DEFAULT_RANGE
	var/turf/home_turf
	var/next_home_search = 0
	var/next_ability = 0
	var/turf/travelling_turf
	var/linger_until = 0
	var/using_ability = FALSE
	var/next_strike = 0
	var/last_progress = 0
	var/turf/previous_tile
	var/mob/living/carbon/human/skip_target

/datum/xeno_ai_brain/xeno/New(mob/living/carbon/xenomorph/actor, list/registry)
	. = ..()
	hive_skips = list()
	cleanup_skips = list()

/datum/xeno_ai_brain/xeno/Destroy()
	if(wave_mode && actor && actor.stat == DEAD)
		record_wave_loss()
	release_lane()
	turret_target = null
	wave_mode = null
	drop_hive_job()
	if(assignment)
		leave_order()
	current_target = null
	skip_target = null
	return ..()

/datum/xeno_ai_brain/xeno/proc/valid_target(mob/living/carbon/human/candidate)
	if(QDELETED(candidate) || !isturf(candidate.loc) || candidate.z != actor.z || get_dist(actor, candidate) > ai_range)
		return FALSE
	if(islarva(actor) || candidate.stat == DEAD || candidate.hivenumber || (candidate.species?.flags & IS_SYNTHETIC))
		return FALSE
	if(candidate.alpha <= 45 && get_dist(actor, candidate) > 2)
		return FALSE
	if(isfacehugger(actor))
		return !(candidate.status_flags & XENO_HOST) && can_hug(candidate, actor.hivenumber)
	if(candidate.stat != CONSCIOUS || HAS_TRAIT(candidate, TRAIT_NESTED))
		return FALSE
	return !actor.can_not_harm(candidate) && !actor.hive?.is_ally(candidate)

/datum/xeno_ai_brain/xeno/proc/can_slash()
	return can_control() && !recovering && !low_health() && !islarva(actor) && !isfacehugger(actor) && !HAS_TRAIT(actor, TRAIT_XENO_CANNOT_SLASH) && actor.melee_damage_upper > 0 && !HAS_TRAIT(actor, TRAIT_ABILITY_BURROWED)

// Larvae never enter target selection or receive combat orders. Move away from a nearby
// threat without calling UnarmedAttack, including when the retreat path is blocked.
/datum/xeno_ai_brain/xeno/proc/shelter_larva()
	if(world.time < next_scan)
		return
	next_scan = world.time + 0.5 SECONDS
	var/mob/living/carbon/human/threat
	var/nearest = 7
	for(var/mob/living/carbon/human/person in view(6, actor))
		if(person.stat != CONSCIOUS || person.hivenumber || actor.hive?.is_ally(person))
			continue
		var/gap = get_dist(actor, person)
		if(gap < nearest)
			threat = person
			nearest = gap
	if(!threat)
		move_idle()
		return
	current_path = null
	QDEL_NULL(search)
	next_path_generation = 0
	var/turf/retreat
	var/best = nearest
	for(var/direction in shuffle(GLOB.cardinals))
		var/turf/open/tile = get_step(actor, direction)
		if(!istype(tile) || istype(tile, /turf/open/space) || istype(tile, /turf/open/jungle/impenetrable) || is_blocked_turf(tile) || LinkBlocked(actor, actor.loc, tile, list(actor)))
			continue
		var/score = get_dist(tile, threat)
		if(score < nearest)
			continue
		if(tile.weeds?.hivenumber == actor.hivenumber)
			score += 0.5
		if(score > best)
			best = score
			retreat = tile
	if(retreat)
		move_to_next_turf(retreat)

// Return to nearby weeds belonging to this hive.
/datum/xeno_ai_brain/xeno/proc/move_idle()
	if(home_turf && (home_turf.z != actor.z || get_dist(actor, home_turf) > 15 || home_turf.weeds?.hivenumber != actor.hivenumber))
		home_turf = null
	if(!home_turf && world.time >= next_home_search)
		next_home_search = world.time + 5 SECONDS
		var/turf/start_tile = actor.loc
		var/nearest = 16
		for(var/turf/tile as anything in RANGE_TURFS(15, start_tile))
			if(!tile.weeds || tile.weeds.hivenumber != actor.hivenumber || tile.density)
				continue
			var/gap = get_dist(actor, tile)
			if(gap >= nearest || (gap && is_blocked_turf(tile)))
				continue
			nearest = gap
			home_turf = tile
			if(!gap)
				break
	if(home_turf && actor.loc != home_turf)
		move_to_next_turf(home_turf)

/datum/xeno_ai_brain/xeno/proc/get_target(max_distance = INFINITY)
	var/list/viable_targets = list()
	var/mob/living/carbon/human/closest_target
	var/smallest_distance = INFINITY
	for(var/mob/living/carbon/human/potential_target as anything in GLOB.alive_human_list)
		if(potential_target == skip_target || !valid_target(potential_target))
			continue
		var/distance = get_dist(actor, potential_target)
		if(distance > max_distance)
			continue
		viable_targets += potential_target
		if(smallest_distance <= distance)
			continue
		closest_target = potential_target
		smallest_distance = distance
	skip_target = null
	if(!closest_target || smallest_distance < 5)
		return closest_target
	var/extra_check_distance = min(4, round(smallest_distance * 0.2))
	var/list/final_targets = list()
	for(var/mob/living/carbon/human/choice as anything in viable_targets)
		if(choice.stat == CONSCIOUS && get_dist(choice, closest_target) <= extra_check_distance)
			final_targets += choice
	return length(final_targets) ? pick(final_targets) : closest_target

/datum/xeno_ai_brain/xeno/proc/strike(atom/target)
	set waitfor = FALSE
	if(!can_slash() || QDELETED(target) || actor.z != target.z || world.time < max(actor.next_move, next_strike) || get_dist(actor, target) > 1)
		return
	if(ismob(target) && (!ishuman(target) || !valid_target(target)))
		return
	if(istype(target, /obj/structure/mineral_door/resin))
		var/obj/structure/mineral_door/resin/resin_door = target
		if(resin_door.hivenumber == actor.hivenumber || actor.ally_of_hivenumber(resin_door.hivenumber))
			return
	if(actor.action_busy || actor.launch_metadata)
		return
	var/mob/living/carbon/xenomorph/xeno = actor
	next_strike = world.time + 0.5 SECONDS
	xeno.face_atom(target)
	var/obj/structure/obstacle = target
	var/old_health
	if(wave_mode && istype(obstacle))
		old_health = obstacle.health
	xeno.UnarmedAttack(target, TRUE, list())
	if(!QDELETED(src) && wave_mode && !isnull(old_health) && (QDELETED(obstacle) || obstacle.health < old_health))
		wave_made_progress()

/datum/xeno_ai_brain/xeno/handle_obstacle(atom/blocker)
	if(istype(blocker, /obj/structure/mineral_door/resin))
		var/obj/structure/mineral_door/resin/door = blocker
		if(door.hivenumber == actor.hivenumber || actor.ally_of_hivenumber(door.hivenumber))
			// TryToSwitchState requires a client. Never toggle an already open door shut.
			if(!door.density)
				return FALSE
			if(can_control() && !actor.handcuffed && !door.isSwitchingStates && !door.open && actor.Adjacent(door))
				door.open()
			return TRUE
	if(!can_slash())
		return FALSE
	if(xeno_ai_breakable(blocker))
		// LinkBlocked may report the mount instead of the human standing on it.
		if(istype(blocker, /obj/structure/machinery/m56d_hmg/mg_turret/whiskey))
			var/mob/living/carbon/human/gunner = wo_gunner(blocker)
			if(gunner)
				current_target = gunner
				strike(gunner)
				return TRUE
		strike(blocker)
		return TRUE
	if(ishuman(blocker))
		var/mob/living/carbon/human/human = blocker
		if(valid_target(human))
			current_target = human
			strike(human)
			return TRUE
	return FALSE

/datum/xeno_ai_brain/xeno/proc/clear_approach()
	var/turf/last_tile = actor.loc
	for(var/turf/tile as anything in get_line(actor, current_target, FALSE))
		if(LinkBlocked(actor, last_tile, tile, list(current_target, actor)))
			return FALSE
		last_tile = tile
	return TRUE

// A facehugger climbs only onto prone or nested hosts. Upright hosts require Leap.
/datum/xeno_ai_brain/xeno/proc/handle_facehugger(gap)
	set waitfor = FALSE
	if(!can_control() || !isfacehugger(actor) || actor.on_fire || !valid_target(current_target))
		return
	if(!gap && current_target.body_position != LYING_DOWN && !HAS_TRAIT(current_target, TRAIT_NESTED))
		for(var/direction in GLOB.cardinals)
			var/turf/open/free_tile = get_step(actor, direction)
			if(istype(free_tile) && !istype(free_tile, /turf/open/space) && !is_blocked_turf(free_tile))
				move_to_next_turf(free_tile)
				return
		return
	if(gap > 1 || !clear_approach())
		move_to_next_turf(get_turf(current_target))
		return
	if(world.time < max(actor.next_move, next_ability))
		return
	next_ability = world.time + 0.5 SECONDS
	actor.face_atom(current_target)
	if(current_target.body_position == LYING_DOWN || HAS_TRAIT(current_target, TRAIT_NESTED))
		using_ability = TRUE
		actor.UnarmedAttack(current_target, TRUE, list())
		using_ability = FALSE
		return
	var/datum/action/xeno_action/activable/pounce/facehugger/leap = locate() in actor.actions
	if(!leap || leap.owner != actor || leap.hidden || !leap.action_cooldown_check() || !leap.can_use_action())
		return
	using_ability = TRUE
	leap.use_ability_wrapper(current_target)
	using_ability = FALSE

// Score only actions actually granted to this body. No caste receives new actions.
/datum/xeno_ai_brain/xeno/proc/action_priority(datum/action/xeno_action/skill, gap)
	if(istype(skill, /datum/action/xeno_action/onclick/lurker_invisibility))
		return (gap >= 3 && !HAS_TRAIT(actor, TRAIT_ABILITY_INVIS)) ? XENO_AI_PRIORITY_STEALTH : 0
	if(istype(skill, /datum/action/xeno_action/onclick/screech))
		return gap <= 4 ? XENO_AI_PRIORITY_URGENT : 0
	if(istype(skill, /datum/action/xeno_action/onclick/tremor))
		return gap <= 2 ? XENO_AI_PRIORITY_HIGH : 0
	if(istype(skill, /datum/action/xeno_action/activable/throw_hugger))
		var/mob/living/carbon/xenomorph/carrier/carrier = actor
		if(!istype(carrier) || gap > CARRIER_HUGGER_THROW_RANGE || carrier.on_fire || world.time < carrier.hugger_throw_cooldown || !can_hug(current_target, actor.hivenumber))
			return 0
		var/obj/item/held = carrier.get_active_hand()
		if(held)
			return istype(held, /obj/item/clothing/mask/facehugger) ? XENO_AI_PRIORITY_URGENT : 0
		return (carrier.huggers_cur > 0 && world.time >= carrier.hugger_retrieve_timer) ? XENO_AI_PRIORITY_PRIMARY : 0
	if(gap <= 1)
		if(istype(skill, /datum/action/xeno_action/activable/warrior_punch) || istype(skill, /datum/action/xeno_action/activable/headbutt) || istype(skill, /datum/action/xeno_action/activable/feral_smash))
			return XENO_AI_PRIORITY_HIGH
		if(istype(skill, /datum/action/xeno_action/onclick/rend) || istype(skill, /datum/action/xeno_action/onclick/crusher_stomp) || istype(skill, /datum/action/xeno_action/activable/scissor_cut))
			return XENO_AI_PRIORITY_PRIMARY
		if(istype(skill, /datum/action/xeno_action/onclick/paralyzing_slash) || istype(skill, /datum/action/xeno_action/onclick/lurker_assassinate))
			return XENO_AI_PRIORITY_SECONDARY
		if(istype(skill, /datum/action/xeno_action/activable/fling) || istype(skill, /datum/action/xeno_action/onclick/tail_sweep) || istype(skill, /datum/action/xeno_action/onclick/empower))
			return XENO_AI_PRIORITY_UTILITY
		return 0
	if(istype(skill, /datum/action/xeno_action/activable/pounce))
		var/datum/action/xeno_action/activable/pounce/leap = skill
		if(gap > leap.distance || !clear_approach())
			return 0
		return istype(leap, /datum/action/xeno_action/activable/pounce/base_prae_dash) ? XENO_AI_PRIORITY_DASH : XENO_AI_PRIORITY_PRIMARY
	if(istype(skill, /datum/action/xeno_action/activable/lunge))
		var/datum/action/xeno_action/activable/lunge/lunge = skill
		return (gap <= lunge.grab_range && clear_approach()) ? XENO_AI_PRIORITY_PRIMARY : 0
	if(istype(skill, /datum/action/xeno_action/activable/destroy))
		var/datum/action/xeno_action/activable/destroy/smash = skill
		return (gap <= smash.range && clear_approach()) ? XENO_AI_PRIORITY_PRIMARY : 0
	if(istype(skill, /datum/action/xeno_action/activable/xeno_spit))
		if(!actor.ammo || actor.plasma_stored < actor.ammo.spit_cost || gap > actor.ammo.max_range)
			return 0
		if(istype(skill, /datum/action/xeno_action/activable/xeno_spit/bombard) && gap < 5)
			return 0
		return XENO_AI_PRIORITY_RANGED
	if(gap > 7)
		return 0
	if(istype(skill, /datum/action/xeno_action/activable/acid_barrage))
		var/datum/action/xeno_action/activable/acid_barrage/burst = skill
		return (actor.ammo && !length(burst.timers)) ? XENO_AI_PRIORITY_RANGED : 0
	if(istype(skill, /datum/action/xeno_action/activable/slowing_spit))
		return XENO_AI_PRIORITY_RANGED
	if(istype(skill, /datum/action/xeno_action/activable/spray_acid))
		return gap <= 4 ? XENO_AI_PRIORITY_SECONDARY : 0
	if(istype(skill, /datum/action/xeno_action/activable/prae_acid_ball) || istype(skill, /datum/action/xeno_action/activable/runner_skillshot))
		return XENO_AI_PRIORITY_FALLBACK
	if(istype(skill, /datum/action/xeno_action/onclick/feralrush))
		return gap >= 3 ? XENO_AI_PRIORITY_FALLBACK : 0
	return 0

/datum/xeno_ai_brain/xeno/proc/try_ability()
	set waitfor = FALSE
	if(!can_control() || islarva(actor) || isfacehugger(actor) || !valid_target(current_target))
		return
	next_ability = world.time + 0.5 SECONDS
	var/gap = get_dist(actor, current_target)
	if(!(current_target in view(9, actor)))
		return
	var/datum/action/xeno_action/chosen
	var/best = 0
	for(var/datum/action/xeno_action/skill in actor.actions)
		if(skill.hidden || skill.owner != actor || !skill.action_cooldown_check() || actor.plasma_stored < skill.plasma_cost)
			continue
		var/weight = action_priority(skill, gap)
		if(weight > best && skill.can_use_action())
			chosen = skill
			best = weight
	if(!chosen)
		return
	var/is_ranged = istype(chosen, /datum/action/xeno_action/activable/xeno_spit) || istype(chosen, /datum/action/xeno_action/activable/slowing_spit) || istype(chosen, /datum/action/xeno_action/activable/acid_barrage)
	var/short_delay = istype(chosen, /datum/action/xeno_action/activable/throw_hugger) || istype(chosen, /datum/action/xeno_action/onclick/lurker_invisibility)
	actor.face_atom(current_target)
	using_ability = TRUE
	var/used = chosen.use_ability_wrapper(current_target)
	// The normal charge waits for a mouse-up event. AI has no client.
	if(!QDELETED(src) && can_control() && !QDELETED(chosen) && istype(chosen, /datum/action/xeno_action/activable/acid_barrage))
		var/datum/action/xeno_action/activable/acid_barrage/burst = chosen
		if(length(burst.timers) && chosen.owner == actor && current_target)
			burst.release_barrage(actor, current_target, get_turf(current_target), null, "")
	using_ability = FALSE
	if(QDELETED(src) || !can_control() || QDELETED(chosen))
		return
	if(!used && chosen.action_cooldown_check() && !short_delay)
		return
	next_strike = max(next_strike, world.time + 0.3 SECONDS)
	next_ability = world.time + (short_delay ? 0.6 SECONDS : 3 SECONDS)
	if(is_ranged)
		linger_until = world.time + 2 SECONDS
		travelling_turf = null

/datum/xeno_ai_brain/xeno
	var/recovering = FALSE
	var/turf/retreat_origin
	var/turf/recovery_goal
	var/list/recovery_queue
	var/list/recovery_predecessors
	var/recovery_index = 1
	var/next_recovery_check = 0
	var/turf/recovery_fallback
	var/turf/recovery_home
	var/recovery_home_until = 0

/datum/xeno_ai_brain/xeno/proc/low_health()
	return actor.maxHealth > 0 && actor.health * 100 <= actor.maxHealth * XENO_AI_RETREAT_HP

/datum/xeno_ai_brain/xeno/proc/reset_recovery_route()
	recovery_queue = null
	recovery_predecessors = null
	recovery_fallback = null
	recovery_index = 1
	recovery_goal = null
	recovery_home = null
	current_path = null
	current_target_turf = null
	QDEL_NULL(search)
	next_path_generation = 0
	blocked_since = 0
	avoid = null

/datum/xeno_ai_brain/xeno/proc/begin_recovery()
	recovering = TRUE
	release_lane()
	retreat_origin = get_turf(actor)
	next_recovery_check = 0
	drop_hive_job()
	if(assignment)
		leave_order()
	if(actor.pulling)
		actor.stop_pulling()
	current_target = null
	plant_site = null
	travelling_turf = null
	home_turf = null
	linger_until = 0
	reset_recovery_route()

/datum/xeno_ai_brain/xeno/proc/safe_to_rest(turf/tile)
	if(!ai_resin_floor(tile) || ai_resin_access(tile) || tile.weeds?.secreting)
		return FALSE
	if(locate(/obj/structure/barricade) in range(1, tile))
		return FALSE
	for(var/mob/living/carbon/human/person in range(3, tile))
		if(person.stat == CONSCIOUS && !person.hivenumber && !actor.hive?.is_ally(person))
			return FALSE
	return TRUE

// Search reachable tiles in small batches. Reuse the route without breaking obstacles.
/datum/xeno_ai_brain/xeno/proc/find_recovery_route()
	var/turf/start = get_turf(actor)
	if(!recovery_queue || recovery_queue[1] != start)
		reset_recovery_route()
		recovery_queue = list(start)
		recovery_predecessors = list()
		recovery_predecessors[start] = start
	var/budget = XENO_AI_SEARCH_BATCH
	while(recovery_index <= length(recovery_queue) && budget-- > 0)
		var/turf/here = recovery_queue[recovery_index++]
		var/gap = get_dist(here, retreat_origin)
		var/healing = (here.weeds && here.weeds.hivenumber == actor.hivenumber) || actor.caste?.innate_healing
		if((healing || (!recovery_fallback && gap >= 3)) && safe_to_rest(here))
			if(gap >= 3 && (healing || (here == start && actor.check_weeds_for_healing())))
				recovery_goal = here
				break
			if(!recovery_fallback || (healing && !recovery_fallback.weeds))
				recovery_fallback = here
		for(var/direction in GLOB.cardinals)
			var/turf/there = get_step(here, direction)
			if(!there || recovery_predecessors[there] || get_dist(start, there) > XENO_AI_RECOVERY_RADIUS || (locate(/mob/living) in there))
				continue
			if(!resin_bypass_step(here, there))
				continue
			recovery_predecessors[there] = here
			recovery_queue += there
	// Get away from the source of damage before searching a larger area.
	if(!recovery_goal && recovery_fallback && get_dist(start, retreat_origin) < 3 && get_dist(recovery_fallback, retreat_origin) >= 3)
		recovery_goal = recovery_fallback
	if(!recovery_goal && recovery_index <= length(recovery_queue))
		return
	if(!recovery_goal)
		recovery_goal = recovery_fallback
	if(recovery_goal)
		current_path = list()
		current_target_turf = recovery_goal
		var/turf/cursor = recovery_goal
		while(cursor != start)
			current_path += cursor
			cursor = recovery_predecessors[cursor]
	recovery_queue = null
	recovery_predecessors = null
	recovery_fallback = null

/datum/xeno_ai_brain/xeno/proc/process_recovery()
	if(!recovering)
		begin_recovery()
	if(actor.health * 100 >= actor.maxHealth * XENO_AI_RESUME_HP)
		if(actor.resting)
			actor.set_resting(FALSE, TRUE, TRUE)
			return
		recovering = FALSE
		retreat_origin = null
		reset_recovery_route()
		next_hive_build = 0
		next_scan = 0
		return
	if(world.time < next_recovery_check)
		return
	var/turf/here = get_turf(actor)
	if(!retreat_origin || retreat_origin.z != here.z)
		reset_recovery_route()
		retreat_origin = here
	if(recovery_goal && recovery_goal.z != here.z)
		reset_recovery_route()
	if(recovery_home)
		if(recovery_home.z != here.z || world.time >= recovery_home_until || get_dist(here, recovery_home) <= 1 || actor.check_weeds_for_healing())
			reset_recovery_route()
		else
			move_to_next_turf(recovery_home, peaceful = TRUE)
			return
	if(!recovery_goal)
		find_recovery_route()
		if(recovery_queue)
			return
	if(recovery_goal && here != recovery_goal)
		if(actor.resting || actor.body_position != STANDING_UP)
			actor.set_resting(FALSE, TRUE, TRUE)
			return
		if(!length(current_path) || is_blocked_turf(recovery_goal))
			reset_recovery_route()
			return
		move_to_next_turf(recovery_goal, peaceful = TRUE)
		return
	// Healing, damage delays and plasma costs are handled by the caste's normal life tick.
	if((actor.caste?.innate_healing || actor.check_weeds_for_healing()) && (safe_to_rest(here) || !recovery_goal))
		if(!actor.resting)
			actor.set_resting(TRUE, TRUE, TRUE)
		next_recovery_check = world.time + 1 SECONDS
		return
	reset_recovery_route()
	if(actor.resting)
		actor.set_resting(FALSE, TRUE, TRUE)
		return
	if(GLOB.ai_xeno_weeding && plantable(here))
		var/datum/action/xeno_action/onclick/plant_weeds/plant = locate() in actor.actions
		if(plant && !plant.hidden && plant.can_use_action() && plant.action_cooldown_check())
			next_recovery_check = world.time + 2 SECONDS
			plant_here(plant)
			return
	var/turf/core = nearest_hive_marker()
	if(core && get_dist(here, core) > 1)
		recovery_home = core
		recovery_home_until = world.time + 8 SECONDS
	next_recovery_check = world.time + 1 SECONDS

/datum/xeno_ai_brain/xeno/process_ai()
	if(!can_control() || using_ability || actor.launch_metadata || actor.action_busy || actor.stat != CONSCIOUS || actor.buckled || actor.evolving)
		return
	if(recovering || low_health())
		process_recovery()
		return
	if(actor.body_position != STANDING_UP)
		actor.set_resting(FALSE)
		return
	if(islarva(actor))
		shelter_larva()
		return
	if(follow_pve_order())
		drop_hive_job()
		return
	if(wave_mode && !assignment && !isfacehugger(actor))
		check_wave_stall()
		if(world.time >= ignore_distractions_until)
			try_wave_breach()
			if(!can_control() || using_ability || actor.launch_metadata || actor.action_busy || world.time < next_strike)
				return
	if(!assignment && istype(SSticker.mode, /datum/game_mode/whiskey_outpost) && attack_wo_turret())
		return
	if(wave_mode && !assignment && !isfacehugger(actor))
		if(follow_wave_route())
			return
		if(!can_control())
			return
	if(previous_tile != actor.loc)
		previous_tile = actor.loc
		last_progress = world.time
	if(current_target && world.time - last_progress > 12 SECONDS)
		skip_target = current_target
		next_scan = 0
		last_progress = world.time
		current_path = null
		QDEL_NULL(search)
	var/mob/living/carbon/human/old_target = current_target
	if(current_target && !valid_target(current_target))
		current_target = null
		next_scan = 0
	if(world.time >= next_scan && assignment?.kind != XENO_AI_ORDER_ATTACK)
		current_target = get_target()
		next_scan = world.time + (current_target ? 10 SECONDS : rand(0.6 SECONDS, 1.2 SECONDS))
	if(old_target != current_target)
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
		travelling_turf = null
		linger_until = 0
		last_progress = world.time
	if(!current_target)
		if(fortify_hive())
			return
		if(expand_weeds())
			return
		move_idle()
		return
	if(hive_site)
		drop_hive_job()
	var/distance = get_dist(actor, current_target)
	if(isfacehugger(actor))
		handle_facehugger(distance)
		return
	if(distance > XENO_AI_DEFAULT_RANGE && ai_range > XENO_AI_DEFAULT_RANGE && plant_wave_weeds())
		return
	if(distance <= 1)
		var/atom/barrier = LinkBlocked(actor, actor.loc, current_target.loc, list(actor, current_target))
		if(!barrier)
			if(world.time >= next_ability && world.time >= actor.next_move)
				try_ability()
				if(!can_control() || using_ability || !valid_target(current_target) || actor.launch_metadata || actor.action_busy || next_strike > world.time)
					return
			strike(current_target)
			return
		if(handle_obstacle(barrier))
			return
	if(distance > 1 && distance <= 9 && world.time >= next_ability)
		try_ability()
		if(!can_control() || using_ability || !valid_target(current_target) || actor.launch_metadata || actor.action_busy)
			return
	// Keep a short gap after a successful spit.
	if(world.time < linger_until && current_target.stat == CONSCIOUS && distance <= 7)
		if(!travelling_turf || travelling_turf.z != actor.z || get_dist(travelling_turf, current_target) > 6 || get_dist(travelling_turf, current_target) < 4)
			var/list/choices = list()
			for(var/turf/open/candidate in view(3, actor))
				var/gap = get_dist(candidate, current_target)
				if(gap >= 4 && gap <= 6 && !is_blocked_turf(candidate))
					choices += candidate
			if(length(choices))
				travelling_turf = pick(choices)
		if(travelling_turf)
			move_to_next_turf(travelling_turf)
			return
	move_to_next_turf(get_turf(current_target))
