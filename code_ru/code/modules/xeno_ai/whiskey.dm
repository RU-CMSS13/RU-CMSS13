/datum/game_mode/whiskey_outpost
	var/list/wo_dead_players = list()
	var/wo_next_wave = 0
	var/wo_wave_total = 0
	var/list/wo_wave_members = list()
	var/list/wo_blocked = list()
	var/list/wo_losses = list()
	var/list/wo_role_counts = list(0, 0, 0, 0)
	var/wo_main_lane = 2

/// Record the account even if the marine disconnected or ghosted before death.
/datum/game_mode/whiskey_outpost/proc/wo_record_death(datum/source, mob/living/carbon/human/marine, gibbed)
	SIGNAL_HANDLER
	var/turf/location = get_turf(marine)
	if(SSticker.mode != src || !ishuman(marine) || !location || !is_ground_level(location.z))
		return
	var/account = marine.persistent_ckey || marine.ckey
	if(account)
		wo_dead_players[account] = TRUE

/datum/game_mode/whiskey_outpost/proc/wo_can_latejoin(mob/new_player/player)
	return !finished && !round_finished && world.time < lobby_time + WO_AI_DURATION && player?.ckey && !wo_dead_players[player.ckey]

/// Interpolate between the 3, 15 and 30 marine presets. The guns remain even on an empty front.
/datum/game_mode/whiskey_outpost/proc/wo_wave_size(wave, marines)
	var/static/list/small = list(10, 13, 16, 19, 22, 24, 8, 26, 26, 26, 28, 28, 28, 34, 32)
	var/static/list/medium = list(13, 17, 21, 25, 29, 33, 12, 36, 36, 36, 40, 40, 40, 50, 48)
	var/static/list/large = list(16, 21, 26, 31, 36, 41, 16, 46, 46, 46, 52, 52, 52, 65, 62)
	marines = clamp(marines, 3, 30)
	var/size
	if(marines <= 15)
		size = round(small[wave] + (medium[wave] - small[wave]) * (marines - 3) / 12, 1)
	else
		size = round(medium[wave] + (large[wave] - medium[wave]) * (marines - 15) / 15, 1)

	// A few stragglers never delay the next assault. Count pending spawns as well.
	var/pressure = count_xenos()
	for(var/list/group as anything in wo_ai_groups)
		pressure += group[WO_AI_GROUP_LEFT]
	var/reinforcements = clamp(ceil(size * 1.5) - pressure, ceil(size / 3), size)
	return clamp(SSxeno_ai.max_active_bots - pressure, 0, reinforcements)

/datum/game_mode/whiskey_outpost/proc/wo_wave_interval(wave)
	switch(wave)
		if(4 to 6)
			return 105 SECONDS
		if(7)
			return 3 MINUTES
		if(14 to 15)
			return 75 SECONDS
	return 90 SECONDS

/datum/game_mode/whiskey_outpost/proc/wo_wave_due()
	if(!wo_next_wave || world.time >= lobby_time + WO_AI_DURATION)
		return FALSE
	if(world.time >= wo_next_wave)
		return TRUE
	// Never shorten preparation, the reinforcement break, or a wave still deploying.
	if(!wo_wave_total || xeno_wave == 8 || length(wo_ai_groups) || world.time + WO_AI_EARLY_DELAY >= wo_next_wave)
		return FALSE
	var/remaining = 0
	for(var/mob/living/carbon/xenomorph/alien as anything in wo_wave_members)
		if(!QDELETED(alien) && alien.stat != DEAD)
			remaining++
			if(remaining >= wo_wave_total * WO_AI_REMAINING_FRACTION)
				return FALSE
	if(count_xenos() >= wo_wave_total * WO_AI_REMAINING_FRACTION)
		return FALSE
	wo_next_wave = world.time + WO_AI_EARLY_DELAY
	return FALSE

/// Spend the five squad slots in a 2:1:1:1 ratio, giving each caste its preferred job first.
/datum/game_mode/whiskey_outpost/proc/wo_role(mob/living/carbon/xenomorph/alien)
	var/static/list/slots = list(2, 1, 1, 1)
	var/role = WO_AI_MAIN
	if(istype(alien, /mob/living/carbon/xenomorph/runner) || istype(alien, /mob/living/carbon/xenomorph/lurker))
		role = wo_role_counts[WO_AI_LEFT] <= wo_role_counts[WO_AI_RIGHT] ? WO_AI_LEFT : WO_AI_RIGHT
	else if(istype(alien, /mob/living/carbon/xenomorph/spitter) || istype(alien, /mob/living/carbon/xenomorph/sentinel) || istype(alien, /mob/living/carbon/xenomorph/boiler))
		role = WO_AI_SUPPORT
	if(wo_role_counts[role] >= slots[role])
		for(var/index in 1 to length(slots))
			if(wo_role_counts[index] < slots[index])
				role = index
				break
	wo_role_counts[role]++
	if(wo_role_counts[1] + wo_role_counts[2] + wo_role_counts[3] + wo_role_counts[4] == 5)
		wo_role_counts = list(0, 0, 0, 0)
	return role

/datum/wo_ai_lane
	var/breached_until = 0
	var/suppressed_until = 0

/datum/xeno_ai_brain/xeno
	var/wave_role = 0
	var/turf/wave_step_goal
	var/wave_repath = FALSE
	var/ignore_distractions_until = 0
	var/next_breach_scan = 0
	var/best_combat_gap = INFINITY

/// Remember recent kills by emplacement tile, without keeping destroyed guns alive.
/datum/xeno_ai_brain/xeno/proc/record_wave_loss()
	var/obj/structure/machinery/gun = actor.last_damage_data?.resolve_cause()
	if(!istype(gun, /obj/structure/machinery/defenses/sentry))
		var/mob/living/carbon/human/shooter = actor.last_damage_data?.resolve_mob()
		if(!ishuman(shooter) || !istype(shooter.interactee, /obj/structure/machinery/m56d_hmg/mg_turret/whiskey))
			return
		gun = shooter.interactee
	var/turf/site = get_turf(gun)
	if(!site)
		return
	var/list/loss = wave_mode.wo_losses[site]
	if(!loss || loss[2] <= world.time)
		loss = list(0, 0)
		wave_mode.wo_losses[site] = loss
	loss[1]++
	loss[2] = world.time + WO_AI_FIRE_MEMORY
	if(wave_lane && loss[1] >= 3)
		wave_lane.suppressed_until = loss[2]

/datum/xeno_ai_brain/xeno/proc/wave_made_progress()
	wave_progress = world.time
	wave_repath = FALSE
	last_progress = world.time
	if(turret_target)
		turret_timeout = world.time + WO_AI_LANE_STALL

/// Track improvement, not just walking back and forth or repeatedly selecting the same gun.
/datum/xeno_ai_brain/xeno/proc/check_wave_stall()
	if(!wave_lane)
		return
	var/atom/goal = turret_target ? turret_target : current_target
	if(goal && goal.z == actor.z)
		var/gap = get_dist(actor, goal)
		if(gap < best_combat_gap)
			best_combat_gap = gap
			wave_made_progress()
	var/elapsed = world.time - wave_progress
	if(elapsed < WO_AI_SIDESTEP)
		return
	if(wave_step_goal && get_dist(actor, wave_step_goal) == 1)
		wave_mode.wo_blocked[wave_step_goal] = world.time + WO_AI_BLOCK_TIMEOUT
		avoid = wave_step_goal
		wave_step_goal = null
	if(elapsed < WO_AI_REPATH)
		return
	if(!wave_repath)
		wave_repath = TRUE
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
		wave_previous = null
		current_target = null
		turret_target = null
		linger_until = 0
		ignore_distractions_until = world.time + 3 SECONDS
		wave_mode.next_lane_scan = min(wave_mode.next_lane_scan, world.time)
	if(elapsed >= WO_AI_LANE_STALL)
		choose_lane()
		ignore_distractions_until = world.time + 3 SECONDS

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
	if(!istype(tile, /turf/open) || tile.density || istype(tile, /turf/open/space))
		return FALSE
	if(locate(/obj/structure/blocker) in tile)
		return FALSE
	var/area/zone = get_area(tile)
	var/in_lane = istype(zone, south_area) || istype(zone, north_area)
	if(istype(tile, /turf/open/jungle/impenetrable))
		// A single strip of indestructible foliage crosses the western approach.
		// Keep the map perimeter off limits. Both links still pass through LinkBlocked.
		if(!in_lane)
			return FALSE
		var/turf/north = get_step(tile, NORTH)
		var/turf/south = get_step(tile, SOUTH)
		return istype(north, /turf/open) && istype(south, /turf/open) && get_area(north) == zone && get_area(south) == zone && !istype(north, /turf/open/jungle/impenetrable) && !istype(south, /turf/open/jungle/impenetrable)
	return in_lane || istype(zone, /area/whiskey_outpost/outside/south) || istype(zone, /area/whiskey_outpost/outside/river) || istype(zone, /area/whiskey_outpost/inside/caves)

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
	for(var/turf/tile as anything in wo_blocked.Copy())
		if(wo_blocked[tile] <= world.time)
			wo_blocked -= tile
	for(var/turf/site as anything in wo_losses.Copy())
		var/list/loss = wo_losses[site]
		if(loss[2] <= world.time)
			wo_losses -= site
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

/// Short diversions only. Rejoin the assault if the emplacement cannot be reached.
/datum/xeno_ai_brain/xeno/proc/attack_wo_turret()
	if(world.time < ignore_distractions_until || (!turret_target && world.time < next_turret_scan))
		return FALSE
	if(!can_slash())
		next_turret_scan = world.time + 1 SECONDS
		if(turret_target)
			clear_turret_target()
		return FALSE
	if(!turret_target)
		next_turret_scan = world.time + rand(0.8 SECONDS, 1.2 SECONDS)
		var/best_gap = INFINITY
		var/prioritize_gunner = FALSE
		for(var/obj/structure/machinery/gun in view(WO_AI_TURRET_RANGE, actor))
			if(!wo_ai_turret(gun))
				continue
			var/gap = get_dist(actor, gun)
			if(wave_mode)
				var/list/loss = wave_mode.wo_losses[get_turf(gun)]
				if(loss && loss[2] > world.time)
					gap -= min(loss[1], 5)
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
	var/best_score = INFINITY
	for(var/index in 1 to length(wave_mode.ai_lanes))
		var/datum/wo_ai_lane/lane = wave_mode.ai_lanes[index]
		if(!lane.rally || lane.rally.z != actor.z)
			continue
		var/gap = lane.distance[actor.loc]
		var/score = lane.assigned * 2
		if(isnull(gap))
			score += 500
			gap = get_dist(actor, lane.rally)
		score += gap * 0.15
		if(lane == old_lane)
			score += 100
		if(index == wave_mode.wo_main_lane && (istype(actor, /mob/living/carbon/xenomorph/defender) || istype(actor, /mob/living/carbon/xenomorph/praetorian)))
			score -= 8
		if(lane.suppressed_until > world.time && wave_role != WO_AI_SUPPORT)
			score += 14
		if(lane.breached_until > world.time)
			score -= 10
		switch(wave_role)
			if(WO_AI_LEFT)
				score += (index - 1) * 8
			if(WO_AI_RIGHT)
				score += (4 - index) * 8
			if(WO_AI_MAIN)
				if(index != wave_mode.wo_main_lane)
					score += 12
			if(WO_AI_SUPPORT)
				if(index == wave_mode.wo_main_lane || lane.suppressed_until > world.time)
					score -= 6
		if(score < best_score)
			best_score = score
			wave_lane = lane
	if(wave_lane)
		wave_lane.assigned++
	best_combat_gap = INFINITY
	wave_made_progress()
	wave_step_goal = null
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
		if(!tile || (tile == wave_previous && world.time < wave_progress + WO_AI_SIDESTEP) || tile.density || (locate(/obj/structure/blocker) in tile))
			continue
		var/remaining = wave_lane.distance[tile]
		if(isnull(remaining) || remaining > gap + (wave_repath ? 4 : 1))
			continue
		var/atom/blocker = LinkBlocked(actor, here, tile, list(actor))
		if(!wave_lane.can_breach(blocker))
			continue
		var/cost = remaining - gap
		if(cost >= 0 && world.time < wave_progress + WO_AI_SIDESTEP)
			continue
		if(tile == avoid || wave_mode.wo_blocked[tile] > world.time)
			cost += 16
		if(locate(/mob/living/carbon/xenomorph) in tile)
			cost += 9
		else if(istype(blocker, /obj/structure/barricade))
			// Keep breach specialists on the barricade, leaving the open flanks to runners.
			if(istype(actor, /mob/living/carbon/xenomorph/warrior) || istype(actor, /mob/living/carbon/xenomorph/ravager) || istype(actor, /mob/living/carbon/xenomorph/crusher))
				cost -= 2
			else
				cost += 2
		else if(blocker)
			cost += 1
		if(cost < best_cost || (cost == best_cost && prob(50)))
			best = tile
			best_cost = cost
	return best

/datum/xeno_ai_brain/xeno/proc/advance_wave()
	var/turf/here = get_turf(actor)
	if(istype(get_area(here), /area/whiskey_outpost/inside/bunker/pillbox) || istype(get_area(here), /area/whiskey_outpost/outside/north))
		if(wave_lane)
			wave_lane.breached_until = world.time + 45 SECONDS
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
	if(!wave_lane || !wave_lane.rally || wave_lane.rally.z != actor.z)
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
			wave_made_progress()
		// A closed flank can leave bots beyond the junction. Walk back to the new approach.
		move_to_next_turf(wave_lane.rally)
		return TRUE
	if(returning_to_lane)
		returning_to_lane = FALSE
		wave_best = INFINITY
		wave_previous = null
	if(gap < wave_best)
		wave_best = gap
		wave_made_progress()
	if(world.time < ai_move_delay)
		return TRUE
	var/turf/next_tile = wave_step(here, gap)
	if(!next_tile)
		wave_previous = null
		avoid = null
		return TRUE
	QDEL_NULL(search)
	wave_step_goal = next_tile
	current_path = list(next_tile)
	current_target_turf = next_tile
	avoid = null
	move_to_next_turf(next_tile)
	if(actor?.loc != here)
		wave_previous = here
		wave_step_goal = null
	return TRUE

/// Nearby defenders interrupt the march. Leave long-range target selection to the breach phase.
/datum/xeno_ai_brain/xeno/proc/follow_wave_route()
	if(SSticker.mode != wave_mode || wave_mode.finished || wave_mode.round_finished)
		release_lane()
		wave_mode = null
		return FALSE
	if(world.time < ignore_distractions_until)
		return advance_wave()
	if(world.time >= next_scan || (current_target && !valid_target(current_target)))
		var/mob/living/carbon/human/nearby = wave_defender()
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

/// Choose an exposed isolated marine for flankers, a cluster for bombardment.
/datum/xeno_ai_brain/xeno/proc/wave_defender()
	var/flanking = istype(actor, /mob/living/carbon/xenomorph/runner) || istype(actor, /mob/living/carbon/xenomorph/lurker)
	var/bombarding = istype(actor, /mob/living/carbon/xenomorph/boiler)
	var/mob/living/carbon/human/best
	var/best_score = INFINITY
	var/list/visible = list()
	for(var/mob/living/carbon/human/candidate in view(9, actor))
		if(candidate != skip_target && valid_target(candidate))
			visible += candidate
	skip_target = null
	for(var/mob/living/carbon/human/candidate as anything in visible)
		var/score = get_dist(actor, candidate)
		if(score <= 1)
			return candidate
		if(flanking || bombarding)
			for(var/mob/living/carbon/human/other as anything in visible)
				if(other != candidate && get_dist(candidate, other) <= 2)
					score += bombarding ? -3 : 3
		if(score < best_score)
			best_score = score
			best = candidate
	return best

/// Use actual caste actions. The ability owns its costs, windup and collision checks.
/datum/xeno_ai_brain/xeno/proc/try_wave_breach()
	set waitfor = FALSE
	if(world.time < next_breach_scan || world.time < next_ability || world.time < actor.next_move || !can_slash())
		return
	next_breach_scan = world.time + 1 SECONDS
	var/datum/action/xeno_action/activable/skill
	var/reach = 0
	if(istype(actor, /mob/living/carbon/xenomorph/crusher))
		var/datum/action/xeno_action/activable/pounce/crusher_charge/charge = locate() in actor.actions
		if(!charge)
			return
		skill = charge
		reach = min(7, charge.distance)
	else if(istype(actor, /mob/living/carbon/xenomorph/spitter))
		skill = locate(/datum/action/xeno_action/activable/xeno_spit) in actor.actions
		if(!actor.ammo || actor.plasma_stored < actor.ammo.spit_cost)
			return
		reach = min(7, actor.ammo.max_range)
	else if(istype(actor, /mob/living/carbon/xenomorph/sentinel))
		// Neurotoxin is for the gunner. It cannot melt machinery.
		skill = locate(/datum/action/xeno_action/activable/slowing_spit) in actor.actions
		reach = 6
	else
		return
	if(!skill || skill.hidden || skill.owner != actor || actor.plasma_stored < skill.plasma_cost || !skill.action_cooldown_check() || !skill.can_use_action())
		return
	var/atom/target
	var/best_score = INFINITY
	for(var/obj/structure/obstacle in view(reach, actor))
		var/score = get_dist(actor, obstacle)
		if(score <= 1)
			continue
		var/atom/aim = obstacle
		if(istype(obstacle, /obj/structure/machinery) && wo_ai_turret(obstacle))
			var/mob/living/carbon/human/gunner = wo_gunner(obstacle)
			if(istype(actor, /mob/living/carbon/xenomorph/sentinel))
				if(!gunner)
					continue
				aim = gunner
			score -= 6
			var/list/loss = wave_mode.wo_losses[obstacle.loc]
			if(loss && loss[2] > world.time)
				score -= min(loss[1], 5)
		else if(!istype(obstacle, /obj/structure/barricade) || !obstacle.density || obstacle.unslashable || istype(actor, /mob/living/carbon/xenomorph/sentinel))
			continue
		if(score < best_score)
			best_score = score
			target = aim
	if(!target)
		return
	actor.face_atom(target)
	using_ability = TRUE
	var/used = skill.use_ability_wrapper(target)
	using_ability = FALSE
	if(QDELETED(src) || !can_control() || QDELETED(skill))
		return
	if(used || !skill.action_cooldown_check())
		next_ability = world.time + 2 SECONDS
		next_strike = max(next_strike, world.time + 0.3 SECONDS)
