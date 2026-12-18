/// Each route is a reverse distance field shared by the wave bots approaching one pillbox.
/datum/wo_ai_lane
	var/south_area
	var/north_area
	var/bunker_area
	var/list/distance = list()
	var/list/pending
	var/list/frontier
	var/cursor
	var/turf/rally
	var/turf/pending_rally
	var/assigned = 0

/datum/wo_ai_lane/New(south, north, bunker)
	. = ..()
	south_area = south
	north_area = north
	bunker_area = bunker

/datum/wo_ai_lane/proc/begin_scan(level)
	pending = list()
	frontier = list()
	pending_rally = null
	cursor = 1
	if(!GLOB.areas_by_type[bunker_area])
		return
	for(var/turf/open/tile in get_area_turfs(bunker_area))
		if(tile.z != level || tile.density || (locate(/obj/structure/blocker) in tile))
			continue
		frontier += tile
		pending[tile] = 0

/// A connection across the front to a different pillbox does not open this lane.
/datum/wo_ai_lane/proc/accepts(turf/tile)
	if(!istype(tile, /turf/open) || tile.density || istype(tile, /turf/open/space) || istype(tile, /turf/open/jungle/impenetrable))
		return FALSE
	if(locate(/obj/structure/blocker) in tile)
		return FALSE
	var/area/zone = get_area(tile)
	return istype(zone, south_area) || istype(zone, north_area) || istype(zone, /area/whiskey_outpost/outside/south) || istype(zone, /area/whiskey_outpost/outside/river) || istype(zone, /area/whiskey_outpost/inside/caves)

/datum/wo_ai_lane/proc/can_breach(atom/blocker)
	if(!blocker || ismob(blocker))
		return TRUE
	// Mounted guns handle alien slashes in their own attack_alien override.
	if(istype(blocker, /obj/structure/machinery/m56d_hmg/mg_turret/whiskey))
		return wo_ai_turret(blocker)
	if(!xeno_ai_breakable(blocker))
		return FALSE
	if(istype(blocker, /obj/structure))
		var/obj/structure/structure = blocker
		return !structure.unslashable
	return TRUE

/// Check links in the direction the xeno will actually travel. Ignore temporary crowds.
/datum/wo_ai_lane/proc/scan(mob/living/carbon/xenomorph/actor)
	var/budget = WO_AI_LANE_BATCH
	while(cursor <= length(frontier) && budget-- > 0)
		var/turf/here = frontier[cursor++]
		for(var/direction in GLOB.cardinals)
			var/turf/from_tile = get_step(here, direction)
			if(!from_tile || !isnull(pending[from_tile]) || !accepts(from_tile))
				continue
			var/atom/blocker = LinkBlocked(actor, from_tile, here, list(actor))
			if(!can_breach(blocker))
				continue
			pending[from_tile] = pending[here] + 1
			frontier += from_tile
			if(!pending_rally && istype(get_area(from_tile), /area/whiskey_outpost/outside/south))
				pending_rally = from_tile
	return cursor > length(frontier)

/datum/game_mode/whiskey_outpost
	var/list/ai_lanes
	var/next_lane_scan = 0
	var/last_lane_tick = -1

/datum/game_mode/whiskey_outpost/proc/update_lanes(mob/living/carbon/xenomorph/actor)
	if(world.time < next_lane_scan || last_lane_tick == world.time)
		return
	last_lane_tick = world.time
	if(!ai_lanes)
		ai_lanes = list(
			new /datum/wo_ai_lane(/area/whiskey_outpost/outside/lane/one_south, /area/whiskey_outpost/outside/lane/one_north, /area/whiskey_outpost/inside/bunker/pillbox/one),
			new /datum/wo_ai_lane(/area/whiskey_outpost/outside/lane/two_south, /area/whiskey_outpost/outside/lane/two_north, /area/whiskey_outpost/inside/bunker/pillbox/two),
			new /datum/wo_ai_lane(/area/whiskey_outpost/outside/lane/three_south, /area/whiskey_outpost/outside/lane/three_north, /area/whiskey_outpost/inside/bunker/pillbox/three),
			new /datum/wo_ai_lane(/area/whiskey_outpost/outside/lane/four_south, /area/whiskey_outpost/outside/lane/four_north, /area/whiskey_outpost/inside/bunker/pillbox/four),
		)
	var/complete = TRUE
	for(var/datum/wo_ai_lane/lane as anything in ai_lanes)
		if(isnull(lane.frontier))
			lane.begin_scan(actor.z)
		if(!lane.scan(actor))
			complete = FALSE
	if(!complete)
		return

	// Publish all four routes together so shorter scans cannot claim the entire wave.
	for(var/datum/wo_ai_lane/lane as anything in ai_lanes)
		lane.distance = lane.pending
		lane.rally = null
		for(var/turf/spot as anything in xeno_spawns)
			if(!isnull(lane.distance[spot]))
				lane.rally = lane.pending_rally
				break
		lane.frontier = null
		lane.pending = null
	next_lane_scan = world.time + WO_AI_LANE_REFRESH

/datum/xeno_ai_brain/xeno
	var/datum/game_mode/whiskey_outpost/wave_mode
	var/datum/wo_ai_lane/wave_lane
	var/turf/wave_previous
	var/wave_progress = 0
	var/wave_best = INFINITY
	var/returning_to_lane = FALSE
	var/wave_retry = 0
	var/obj/structure/machinery/turret_target
	var/next_turret_scan = 0
	var/turret_timeout = 0

/proc/wo_ai_turret(obj/structure/machinery/gun)
	if(QDELETED(gun) || gun.health <= 0)
		return FALSE
	return istype(gun, /obj/structure/machinery/m56d_hmg/mg_turret/whiskey) || (istype(gun, /obj/structure/machinery/defenses/sentry) && !gun.unslashable)

/// A mounted marine shares the gun's turf. Recheck the operator before each swing.
/datum/xeno_ai_brain/xeno/proc/wo_gunner(obj/structure/machinery/gun)
	if(!istype(gun, /obj/structure/machinery/m56d_hmg/mg_turret/whiskey))
		return
	var/mob/living/carbon/human/gunner = gun.operator
	if(ishuman(gunner) && gunner.loc == gun.loc && valid_target(gunner))
		return gunner

/datum/xeno_ai_brain/xeno/proc/clear_turret_target()
	turret_target = null
	current_path = null
	QDEL_NULL(search)
	next_path_generation = 0
	next_scan = 0
	last_progress = world.time
	wave_progress = world.time

/// Short diversions only. Rejoin the assault if the emplacement cannot be reached.
/datum/xeno_ai_brain/xeno/proc/attack_wo_turret()
	if(!turret_target && world.time < next_turret_scan)
		return FALSE
	if(!can_slash())
		next_turret_scan = world.time + 1 SECONDS
		if(turret_target)
			clear_turret_target()
		return FALSE
	if(!turret_target)
		next_turret_scan = world.time + rand(0.8 SECONDS, 1.2 SECONDS)
		var/best_gap = WO_AI_TURRET_RANGE + 1
		var/prioritize_gunner = FALSE
		for(var/obj/structure/machinery/gun in view(WO_AI_TURRET_RANGE, actor))
			if(!wo_ai_turret(gun))
				continue
			var/gap = get_dist(actor, gun)
			var/manned = !!wo_gunner(gun)
			if((manned && !prioritize_gunner) || (manned == prioritize_gunner && gap < best_gap))
				prioritize_gunner = manned
				best_gap = gap
				turret_target = gun
		if(!turret_target)
			return FALSE
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
		turret_timeout = world.time + 6 SECONDS
	if(!wo_ai_turret(turret_target) || actor.z != turret_target.z || get_dist(actor, turret_target) > WO_AI_TURRET_RANGE || world.time >= turret_timeout)
		clear_turret_target()
		next_turret_scan = world.time + 3 SECONDS
		return FALSE
	if(get_dist(actor, turret_target) <= 1)
		var/mob/living/carbon/human/gunner = wo_gunner(turret_target)
		var/list/ignore = list(actor, turret_target)
		if(gunner)
			ignore += gunner
		var/atom/barrier = LinkBlocked(actor, actor.loc, turret_target.loc, ignore)
		if(!barrier)
			turret_timeout = world.time + 6 SECONDS
			if(gunner)
				current_target = gunner
				strike(gunner)
			else
				strike(turret_target)
			return TRUE
		if(handle_obstacle(barrier))
			return TRUE
	move_to_next_turf(get_turf(turret_target))
	return TRUE

/datum/xeno_ai_brain/xeno/proc/release_lane()
	if(wave_lane)
		wave_lane.assigned--
		wave_lane = null
	wave_previous = null
	returning_to_lane = FALSE
	wave_best = INFINITY

/datum/xeno_ai_brain/xeno/proc/choose_lane()
	var/datum/wo_ai_lane/old_lane = wave_lane
	release_lane()
	var/best_priority = INFINITY
	var/best_gap = INFINITY
	var/smallest_group = INFINITY
	for(var/datum/wo_ai_lane/lane as anything in wave_mode.ai_lanes)
		if(!lane.rally || lane.rally.z != actor.z)
			continue
		var/gap = lane.distance[actor.loc]
		// Prefer a reachable lane, then the smallest group, then the shortest approach.
		var/priority = isnull(gap) ? 1 : 0
		if(lane == old_lane)
			priority += 2
		if(isnull(gap))
			gap = get_dist(actor, lane.rally)
		if(priority > best_priority)
			continue
		if(priority == best_priority && (lane.assigned > smallest_group || (lane.assigned == smallest_group && gap >= best_gap)))
			continue
		wave_lane = lane
		best_priority = priority
		smallest_group = lane.assigned
		best_gap = gap
	if(wave_lane)
		wave_lane.assigned++
	wave_progress = world.time
	wave_retry = world.time + 1 SECONDS
	current_path = null
	QDEL_NULL(search)
	next_path_generation = 0
	blocked_since = 0
	avoid = null

/// Prefer a free downhill step. A lateral step lets the next rank spread across the front.
/datum/xeno_ai_brain/xeno/proc/wave_step(turf/here, gap)
	var/turf/best
	var/best_cost = INFINITY
	for(var/direction in GLOB.cardinals)
		var/turf/tile = get_step(here, direction)
		if(!tile || tile == avoid || tile == wave_previous || tile.density || (locate(/obj/structure/blocker) in tile))
			continue
		var/remaining = wave_lane.distance[tile]
		if(isnull(remaining) || remaining > gap + 1)
			continue
		var/atom/blocker = LinkBlocked(actor, here, tile, list(actor))
		if(!wave_lane.can_breach(blocker))
			continue
		var/cost = remaining - gap
		if(cost >= 0 && world.time < wave_progress + 1 SECONDS)
			continue
		if(locate(/mob/living/carbon/xenomorph) in tile)
			cost += 5
		else if(blocker)
			cost += 1
		if(cost < best_cost || (cost == best_cost && prob(50)))
			best = tile
			best_cost = cost
	return best

/datum/xeno_ai_brain/xeno/proc/advance_wave()
	var/turf/here = get_turf(actor)
	if(istype(get_area(here), /area/whiskey_outpost/inside/bunker/pillbox) || istype(get_area(here), /area/whiskey_outpost/outside/north))
		release_lane()
		wave_mode = null
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
		next_scan = 0
		return FALSE
	wave_mode.update_lanes(actor)
	if(!wave_lane && (!wave_mode.next_lane_scan || world.time < wave_retry))
		return TRUE
	if(!wave_lane || !wave_lane.rally || wave_lane.rally.z != actor.z || world.time >= wave_progress + WO_AI_LANE_STALL)
		choose_lane()
	if(!wave_lane)
		return TRUE
	var/gap = wave_lane.distance[here]
	if(isnull(gap))
		if(!returning_to_lane)
			returning_to_lane = TRUE
			wave_best = INFINITY
			current_path = null
			QDEL_NULL(search)
			next_path_generation = 0
		var/rally_gap = get_dist(actor, wave_lane.rally)
		if(rally_gap < wave_best)
			wave_best = rally_gap
			wave_progress = world.time
		// A closed flank can leave bots beyond the junction. Walk back to the new approach.
		move_to_next_turf(wave_lane.rally)
		return TRUE
	if(returning_to_lane)
		returning_to_lane = FALSE
		wave_best = INFINITY
		wave_previous = null
	if(gap < wave_best)
		wave_best = gap
		wave_progress = world.time
	if(world.time < ai_move_delay)
		return TRUE
	var/turf/next_tile = wave_step(here, gap)
	if(!next_tile)
		wave_previous = null
		avoid = null
		return TRUE
	QDEL_NULL(search)
	current_path = list(next_tile)
	current_target_turf = next_tile
	avoid = null
	move_to_next_turf(next_tile)
	if(actor?.loc != here)
		wave_previous = here
	return TRUE

/// Nearby defenders interrupt the march. Leave long-range target selection to the breach phase.
/datum/xeno_ai_brain/xeno/proc/follow_wave_route()
	if(SSticker.mode != wave_mode || wave_mode.finished || wave_mode.round_finished)
		release_lane()
		wave_mode = null
		return FALSE
	if(world.time >= next_scan || (current_target && !valid_target(current_target)))
		var/mob/living/carbon/human/nearby = get_target(9)
		if(nearby && get_dist(actor, nearby) > 1 && !(nearby in view(9, actor)))
			nearby = null
		if(current_target != nearby)
			current_target = nearby
			current_path = null
			QDEL_NULL(search)
			next_path_generation = 0
			travelling_turf = null
			linger_until = 0
			last_progress = world.time
		next_scan = world.time + rand(0.7 SECONDS, 1.2 SECONDS)
	if(current_target && get_dist(actor, current_target) <= 9)
		if(previous_tile != actor.loc || world.time - last_progress < WO_AI_LANE_STALL || get_dist(actor, current_target) <= 1)
			wave_progress = world.time
			return FALSE
		// Give a blocked group time to move before it acquires the same defender again.
		skip_target = current_target
		next_scan = world.time + 3 SECONDS
		current_path = null
		QDEL_NULL(search)
	current_target = null
	if(plant_wave_weeds())
		return TRUE
	return advance_wave()

/datum/xeno_ai_brain/xeno/proc/plant_wave_weeds()
	if(GLOB.ai_xeno_weeding && world.time >= next_plant_search)
		next_plant_search = world.time + 5 SECONDS
		var/datum/action/xeno_action/onclick/plant_weeds/plant = locate() in actor.actions
		if(plant && plant.can_use_action() && plantable(actor.loc) && !(locate(/obj/effect/alien/weeds/node) in range(3, actor)))
			INVOKE_ASYNC(src, PROC_REF(plant_here), plant)
			return TRUE
	return FALSE
