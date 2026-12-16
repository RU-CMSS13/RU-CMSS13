/datum/xeno_ai_brain/xeno/proc/build_order(turf/site)
	if(!can_control() || assignment?.goal != site || !site || get_dist(actor, site) > 1 || site.z != actor.z)
		return
	if(actor.loc == site)
		for(var/direction in GLOB.cardinals)
			var/turf/free_tile = get_step(site, direction)
			if(resin_step(site, free_tile) && !is_blocked_turf(free_tile))
				current_path = null
				QDEL_NULL(search)
				next_path_generation = 0
				move_to_next_turf(free_tile)
				return
		return
	// Manual orders only clear the marked tile.
	var/turf/center = nearest_hive_marker()
	for(var/obj/piece in site)
		if(center && cleanup_tile(actor.loc, center) && cleanup_allowed(piece, center) && actor.a_intent == INTENT_HARM && can_slash() && piece.handle_barriers(actor, list(), PASS_MOB_THRU_XENO|PASS_TYPE_CRAWLER) == piece)
			strike_cleanup_target(piece, center)
			next_order_action = world.time + 0.5 SECONDS
			return
		if(!istype(piece, /obj/structure) || (!piece.density && !istype(piece, /obj/structure/bed)))
			continue
		ignore_build_until = world.time + 5 SECONDS
		leave_order()
		return
	if(!site.weeds)
		// Seed beside the future structure. A node directly on it must stay intact.
		if(!GLOB.ai_xeno_weeding)
			return
		var/datum/action/xeno_action/onclick/plant_weeds/plant = locate() in actor.actions
		if(plantable(actor.loc))
			plant_here(plant)
			return
		var/turf/standing = actor.loc
		if(!standing.weeds)
			for(var/direction in GLOB.cardinals)
				var/turf/seed = get_step(site, direction)
				if(plantable(seed) && !is_blocked_turf(seed))
					move_to_next_turf(seed)
					break
		return
	var/choice = resin_plan(site)
	if(choice)
		start_resin(site, choice, assignment)
	else
		// Do not camp at an unsafe marker or keep replanning into another builder.
		ignore_build_until = world.time + 10 SECONDS
		leave_order()

// Resin construction for server-controlled xenos. Both Build and idle Hive work
// go through the same planning and completion checks.
/datum/xeno_ai_brain/xeno
	var/turf/resin_site
	var/resin_choice
	var/datum/pve_xeno_order/resin_order
	var/next_hive_build = 0
	var/turf/hive_stand
	var/stand_until = 0
	var/turf/hive_site
	var/datum/pve_xeno_order/hive_anchor
	var/list/hive_skips
	var/work_sector
	var/next_skip_check = 0
	var/turf/hive_progress
	var/build_deadline = 0
	var/ignore_build_until = 0

/proc/ai_resin_access(turf/tile)
	if(!tile)
		return FALSE
	return (locate(/obj/structure/mineral_door) in tile) || (locate(/obj/structure/machinery/door) in tile) || (locate(/obj/structure/tunnel) in tile) || (locate(/obj/structure/ladder) in tile)

/proc/ai_resin_floor(turf/tile)
	if(!istype(tile, /turf/open) || tile.density || istype(tile, /turf/open/space) || istype(tile, /turf/open/jungle/impenetrable) || istype(tile, /turf/open_space))
		return FALSE
	return TRUE

// Only count unobstructed steps that work in both directions.
/datum/xeno_ai_brain/xeno/proc/resin_step(turf/from_tile, turf/to_tile)
	if(!ai_resin_floor(to_tile) || ai_resin_access(to_tile) || to_tile.weeds?.secreting)
		return FALSE
	for(var/obj/obstacle in to_tile)
		if(obstacle.density || istype(obstacle, /obj/structure/barricade) || istype(obstacle, /obj/effect/alien/resin/building_node))
			return FALSE
	var/list/ignore = list(actor)
	return !LinkBlocked(actor, from_tile, to_tile, ignore) && !LinkBlocked(actor, to_tile, from_tile, ignore)

// A friendly resin gate can be opened from either side. Other doors are not exits.
/datum/xeno_ai_brain/xeno/proc/resin_bypass_step(turf/here, turf/there)
	if(!there)
		return FALSE
	var/obj/structure/mineral_door/resin/gate = locate() in there
	var/obj/structure/mineral_door/resin/from_gate = locate() in here
	if(!gate && !from_gate)
		return resin_step(here, there)
	if(!ai_resin_floor(there) || there.weeds?.secreting || (gate && gate.hivenumber != actor.hivenumber) || (from_gate && from_gate.hivenumber != actor.hivenumber))
		return FALSE
	if(!gate && ai_resin_access(there))
		return FALSE
	for(var/obj/blocker in there)
		if(blocker != gate && (blocker.density || istype(blocker, /obj/structure/barricade) || istype(blocker, /obj/effect/alien/resin/building_node)))
			return FALSE
	var/list/ignore = list(actor)
	if(gate)
		ignore += gate
	if(from_gate)
		ignore += from_gate
	return !LinkBlocked(actor, here, there, ignore) && !LinkBlocked(actor, there, here, ignore)

// Removing one vertex preserves the walking graph if every former neighbor
// can still reach every other neighbor. Search only a 7x7 box; fail closed.
/datum/xeno_ai_brain/xeno/proc/resin_bypass(turf/site, list/exits)
	if(length(exits) < 2)
		return FALSE
	var/list/queue = list(exits[1])
	var/list/visited = list()
	visited[site] = TRUE
	visited[exits[1]] = TRUE
	var/remaining = length(exits) - 1
	var/index = 1
	while(index <= length(queue))
		var/turf/here = queue[index++]
		for(var/direction in GLOB.cardinals)
			var/turf/there = get_step(here, direction)
			if(!there || visited[there] || get_dist(site, there) > 3 || !resin_bypass_step(here, there))
				continue
			visited[there] = TRUE
			queue += there
			if(there in exits)
				remaining--
				if(!remaining)
					return TRUE
	return FALSE

/datum/xeno_ai_brain/xeno/proc/resin_plan(turf/site, turf/center = null, planned_type = null)
	if(!can_control() || !ai_resin_floor(site) || actor.z != site.z || site == actor.loc || get_dist(actor, site) != 1)
		return
	if(site.is_weedable < FULLY_WEEDABLE || !site.weeds || site.weeds.hivenumber != actor.hivenumber || site.weeds.secreting)
		return
	var/area/zone = get_area(site)
	if(!zone?.is_resin_allowed || !zone.resin_construction_allowed || ai_resin_access(site))
		return
	if((locate(/mob/living) in site) || (locate(/obj/effect/alien/weeds/node) in site) || (locate(/obj/effect/alien/resin) in site) || (locate(/obj/effect/alien/egg) in site))
		return
	if(is_blocked_turf(site) || LinkBlocked(actor, actor.loc, site, list(actor)))
		return
	var/layer
	if(center && !QDELETED(hive_anchor) && hive_anchor.fort_blocks)
		layer = hive_anchor.fort_blocks[site]
	var/list/exits = list()
	var/support = FALSE
	var/opposite_wall = FALSE
	var/entrance_lane = FALSE
	var/beside_gate = FALSE
	for(var/direction in GLOB.cardinals)
		var/turf/side = get_step(site, direction)
		if(!side)
			return
		var/obj/structure/mineral_door/resin/gate = locate() in side
		if(gate && gate.hivenumber == actor.hivenumber && (!center || (layer && hive_anchor.fort_gates[side]) || get_dist(side, center) == get_dist(site, center)))
			// Only close the flank of a gate if both approaches remain open.
			var/turf/left_side = get_step(side, turn(direction, 90))
			var/turf/right_side = get_step(side, turn(direction, -90))
			if(!resin_bypass_step(side, left_side) || !resin_bypass_step(side, right_side))
				return
			support = TRUE
			beside_gate = TRUE
			exits += side
			continue
		if(ai_resin_access(side) || side.weeds?.secreting || (locate(/obj/effect/alien/resin/building_node) in side))
			return
		if(side.density)
			support = TRUE
			// Check the three directions opposite each supporting wall.
			for(var/opposite_dir in reverse_nearby_direction(direction))
				var/turf/opposite = get_step(site, opposite_dir)
				if(opposite && (opposite.density || opposite.weeds?.secreting))
					opposite_wall = TRUE
					break
			continue
		if(!ai_resin_floor(side))
			continue
		var/turf/beyond = get_step(side, direction)
		if(ai_resin_access(beyond))
			var/obj/structure/mineral_door/resin/far_gate = locate() in beyond
			if(!far_gate && !center)
				return
			if(center && (!far_gate || get_dist(beyond, center) != get_dist(site, center)))
				entrance_lane = TRUE
		if(!resin_step(site, side))
			// A fixed machine occupies space but cannot be used as a door support.
			if(center && !ai_hive_ground(side, actor.hivenumber))
				continue
			return
		exits += side
	if(!length(exits) || (length(exits) < 2 && !layer))
		return
	var/straight = ((get_step(site, NORTH) in exits) && (get_step(site, SOUTH) in exits)) || ((get_step(site, EAST) in exits) && (get_step(site, WEST) in exits))
	var/need_door = !layer && (entrance_lane || !resin_bypass(site, exits))
	if(center)
		if(QDELETED(hive_anchor) || !hive_anchor.fort_sites[site] || !hive_anchor.corridor_ready(site) || !hive_anchor.link_ready(site) || (!layer && get_dist(center, site) < 2) || site_has_debris(site, center))
			return
		if(layer == XENO_AI_BLOCK_GATE)
			var/face = hive_anchor.fort_gates[site]
			if(!(get_step(site, face) in exits) || !(get_step(site, turn(face, 180)) in exits))
				return
			need_door = TRUE
		else if(layer)
			if(length(exits) > 1 && !resin_bypass(site, exits))
				return
			need_door = FALSE
		else if(hive_anchor.fort_gates[site] || (length(exits) == 2 && straight && opposite_wall) || ispath(planned_type, /datum/resin_construction/resin_obj/door))
			need_door = TRUE
	else if(length(exits) == 2 && straight)
		need_door = TRUE
	if(need_door && (!straight || !support))
		return
	// A manual order can widen an existing doorway or fill a supported opening.
	if(!center && straight && support && (beside_gate || opposite_wall))
		need_door = TRUE
	var/base_type = need_door ? /datum/resin_construction/resin_obj/door : /datum/resin_construction/resin_turf/wall
	for(var/build_type in actor.resin_build_order)
		if(!ispath(build_type, base_type))
			continue
		var/datum/resin_construction/recipe = GLOB.resin_constructions_list[build_type]
		if(recipe && recipe.can_build_here(site, actor) == ALLOWED_TURF)
			return build_type

/datum/xeno_ai_brain/xeno/proc/resin_commit_ok(turf/site, build_type)
	if(!can_control() || recovering || low_health() || !resin_order || QDELETED(resin_order) || resin_site != site || resin_choice != build_type)
		return FALSE
	if(resin_order.kind == XENO_AI_ORDER_BUILD && (assignment != resin_order || resin_order.goal != site))
		return FALSE
	var/turf/center
	if(resin_order.kind == XENO_AI_ORDER_HIVE)
		center = get_turf(resin_order.goal)
		if(!center || GLOB.xeno_build_claims[site] != src || center.z != site.z || get_dist(center, site) > XENO_AI_HIVE_RADIUS || hive_site != site || hive_anchor != resin_order)
			return FALSE
	return resin_order.hive_id == actor.hivenumber && resin_plan(site, center, build_type) == build_type

/datum/xeno_ai_brain/xeno/proc/start_resin(turf/site, choice, datum/pve_xeno_order/order)
	set waitfor = FALSE
	if(!can_control() || using_ability || actor.action_busy || !choice || QDELETED(order) || !actor.caste || (actor.extra_build_dist != IGNORE_BUILD_DISTANCE && get_dist(actor, site) > actor.caste.max_build_dist + actor.extra_build_dist))
		return
	var/datum/action/xeno_action/activable/secrete_resin/build = local_resin_action()
	if(!build || !build.action_cooldown_check())
		return
	var/old_selection = actor.selected_resin
	resin_site = site
	resin_choice = choice
	resin_order = order
	using_ability = TRUE
	actor.selected_resin = choice
	build.use_ability_wrapper(site)
	if(!QDELETED(src))
		if(can_control() && actor.selected_resin == choice)
			actor.selected_resin = old_selection
		if(hive_site)
			var/complete = site && (site.density || (locate(/obj/structure/mineral_door/resin) in site))
			if(complete && !QDELETED(hive_anchor))
				hive_anchor.record_structure(site)
				if(hive_anchor.fort_gates[site])
					hive_anchor.sector_cursors = list(1, 1, 1, 1)
					hive_anchor.sector_retry = list(0, 0, 0, 0)
			drop_hive_job(failed = !complete)
			next_hive_build = world.time + (complete ? 0.4 SECONDS : 1 SECONDS)
		resin_site = null
		resin_order = null
		resin_choice = null
		using_ability = FALSE
		if(!QDELETED(order) && order.kind == XENO_AI_ORDER_BUILD && (site?.density || (site && (locate(/obj/structure/mineral_door/resin) in site))))
			qdel(order)

/datum/xeno_ai_brain/xeno/proc/drop_hive_job(failed = FALSE)
	stop_cleanup()
	site_scan_complete = FALSE
	cleanup_home = null
	cleanup_center = null
	if(hive_site && GLOB.xeno_build_claims[hive_site] == src)
		GLOB.xeno_build_claims -= hive_site
	if(hive_stand && GLOB.xeno_build_claims[hive_stand] == src)
		GLOB.xeno_build_claims -= hive_stand
	if(work_sector && hive_anchor?.sector_load)
		hive_anchor.sector_load[work_sector] = max(0, hive_anchor.sector_load[work_sector] - 1)
		if(hive_site && !failed && !hive_site.density && !ai_resin_access(hive_site))
			hive_anchor.sector_retry[work_sector] = 0
			hive_anchor.sector_cursors[work_sector] = 1
	work_sector = null
	if(hive_site && failed)
		hive_skips[hive_site] = world.time + 10 SECONDS
	if(hive_site || hive_stand)
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
	hive_site = null
	hive_stand = null
	hive_progress = null
	hive_anchor = null

// Reserve a work site and a standing tile. A builder cannot reserve another builder's exit.
/datum/xeno_ai_brain/xeno/proc/pick_hive_job(datum/pve_xeno_order/home)
	var/turf/center = get_turf(home.goal)
	home.refresh_hive_layout()
	if(!length(home.fort_groups))
		next_hive_build = world.time + 0.5 SECONDS
		return FALSE
	if(world.time >= next_skip_check)
		for(var/turf/site as anything in hive_skips.Copy())
			if(!site || hive_skips[site] <= world.time)
				hive_skips -= site
		next_skip_check = world.time + 10 SECONDS
	var/list/busy = GLOB.xeno_build_claims
	var/best_score = INFINITY
	var/turf/best_site
	var/turf/best_stand
	var/const/job_batch = 2
	var/const/block_layer_cost = 64
	var/const/gate_priority = 12
	var/const/gate_side_priority = 6
	var/const/support_priority = 4
	// One queue cursor per sector. A busy side yields to an equally urgent free one.
	for(var/attempt in 1 to job_batch)
		var/sector = home.next_build_sector()
		if(!sector)
			return FALSE
		var/list/jobs = home.fort_groups[sector]
		var/list/group = jobs[home.sector_cursors[sector]]
		for(var/turf/site as anything in group)
			if(!site || busy[site] || !home.corridor_ready(site) || !home.link_ready(site))
				continue
			var/face = group[site]
			var/layer = home.fort_blocks[site]
			if(!home.fort_floor[site] || hive_skips[site] > world.time || !ai_resin_floor(site) || site.weeds?.secreting || ai_resin_access(site))
				continue
			var/score = get_dist(actor, site)
			if(layer && layer != XENO_AI_BLOCK_GATE)
				score += (layer - 1) * block_layer_cost
			else if(home.fort_gates[site])
				score -= gate_priority
			else if(home.fort_gates[get_step(site, turn(face, 90))] || home.fort_gates[get_step(site, turn(face, -90))])
				score -= gate_side_priority
			if(score - (gate_priority + support_priority) >= best_score || (site != actor.loc && (locate(/mob/living) in site)))
				continue
			if((locate(/obj/effect/alien/weeds/node) in site) || (locate(/obj/effect/alien/resin) in site) || (locate(/obj/effect/alien/egg) in site))
				continue
			var/area/zone = get_area(site)
			if(!zone?.is_resin_allowed || !zone.resin_construction_allowed || site.is_weedable < FULLY_WEEDABLE)
				continue
			var/needs_clearing = site_has_debris(site, center)
			if(!needs_clearing && ((site != actor.loc && is_blocked_turf(site)) || (locate(/obj/structure/bed) in site)))
				continue
			if((site.weeds && site.weeds.hivenumber != actor.hivenumber) || (!site.weeds && (!needs_clearing || !GLOB.ai_xeno_weeding)))
				continue
			var/supported = FALSE
			var/blocked_approach = FALSE
			var/turf/stand
			var/stand_score = INFINITY
			for(var/direction in GLOB.cardinals)
				var/turf/side = get_step(site, direction)
				if(!side)
					continue
				if(ai_resin_access(side) && !(locate(/obj/structure/mineral_door/resin) in side))
					blocked_approach = TRUE
					break
				if(side.density || (locate(/obj/structure/mineral_door/resin) in side))
					if(!supported)
						score -= support_priority
					if(home.fort_gates[site] && (locate(/obj/structure/mineral_door/resin) in side))
						score -= gate_priority
					supported = TRUE
					continue
				if(layer == XENO_AI_BLOCK_GATE && direction != face && direction != turn(face, 180))
					continue
				if(!home.fort_floor[side] || busy[side] || hive_skips[side] > world.time || !ai_resin_floor(side))
					continue
				if(!site.weeds && (!side.weeds || side.weeds.hivenumber != actor.hivenumber))
					continue
				var/blocked_side = side != actor.loc && is_blocked_turf(side)
				if(blocked_side && !site_has_debris(side, center))
					continue
				if(!blocked_side && !needs_clearing && !resin_step(site, side) && !site_has_debris(side, center))
					continue
				// Work from the approach instead of standing in the second doorway.
				var/distance = get_dist(actor, side)
				if(home.fort_sites[side])
					distance += support_priority
				if(blocked_side)
					distance += block_layer_cost
				if(distance < stand_score)
					stand_score = distance
					stand = side
			if(score >= best_score || blocked_approach || !stand || (home.fort_gates[site] && !supported))
				continue
			best_score = score
			best_site = site
			best_stand = stand
		if(best_site)
			home.assignment_number++
			home.sector_turns[sector] = home.assignment_number
			break
		home.sector_cursors[sector]++
		if(home.sector_cursors[sector] > length(jobs))
			home.sector_cursors[sector] = 1
			home.sector_retry[sector] = world.time + 2 SECONDS
	if(!best_site)
		next_hive_build = world.time + 0.3 SECONDS
		return FALSE
	hive_site = best_site
	hive_stand = best_stand
	hive_anchor = home
	work_sector = home.fort_sites[best_site]
	home.sector_load[work_sector]++
	busy[best_site] = src
	busy[best_stand] = src
	hive_progress = actor.loc
	stand_until = world.time + XENO_AI_SITE_TIMEOUT
	current_path = null
	QDEL_NULL(search)
	next_path_generation = 0
	return TRUE

/datum/xeno_ai_brain/xeno/proc/fortify_hive()
	if(!length(GLOB.pve_xeno_orders))
		if(hive_site)
			drop_hive_job()
		return FALSE
	if(!hive_site && world.time < next_hive_build)
		return FALSE
	if(!hive_site)
		next_hive_build = world.time + rand(2 SECONDS, 3.5 SECONDS)
	var/datum/action/xeno_action/activable/secrete_resin/build = local_resin_action()
	if(!build || actor.pulling || actor.anchored)
		drop_hive_job()
		return FALSE
	var/datum/pve_xeno_order/home = hive_site ? hive_anchor : nearest_cleanup_order()
	if(QDELETED(home) || QDELETED(home.goal) || home.goal.z != actor.z || home.hive_id != actor.hivenumber || get_dist(actor, home.goal) > XENO_AI_HIVE_RADIUS)
		drop_hive_job()
		return FALSE
	if(!build.action_cooldown_check() || actor.get_plasma_percentage() < XENO_AI_LOW_PLASMA || actor.plasma_stored < XENO_RESIN_BASE_COST + XENO_RESIN_WALL_COST)
		drop_hive_job()
		return FALSE
	if(!hive_site && !pick_hive_job(home))
		return FALSE
	if(hive_progress != actor.loc)
		hive_progress = actor.loc
		stand_until = world.time + XENO_AI_SITE_TIMEOUT
	if(!hive_stand || !hive_site || GLOB.xeno_build_claims[hive_site] != src || GLOB.xeno_build_claims[hive_stand] != src)
		drop_hive_job()
		return FALSE
	if(!home.fort_sites[hive_site] || !home.corridor_ready(hive_site) || !home.link_ready(hive_site) || hive_site.density || hive_site.weeds?.secreting || ai_resin_access(hive_site))
		drop_hive_job(failed = TRUE)
		return FALSE
	if(clear_build_site(home))
		return TRUE
	if(world.time >= stand_until)
		drop_hive_job(failed = TRUE)
		return FALSE
	if(actor.loc != hive_stand)
		move_to_next_turf(hive_stand, peaceful = TRUE)
		if(!search && !length(current_path) && actor.loc != hive_stand && world.time < next_path_generation)
			hive_skips[hive_stand] = world.time + 5 SECONDS
			drop_hive_job()
			next_hive_build = world.time + 0.3 SECONDS
		return TRUE
	// A cleared tile may need a moment for adjacent weeds to grow back.
	if(!hive_site.weeds)
		if(GLOB.ai_xeno_weeding && plantable(actor.loc))
			var/datum/action/xeno_action/onclick/plant_weeds/plant = locate() in actor.actions
			if(plant && plant.action_cooldown_check())
				INVOKE_ASYNC(src, PROC_REF(plant_here), plant)
		return TRUE
	var/choice = resin_plan(hive_site, get_turf(home.goal))
	if(!choice)
		drop_hive_job(failed = TRUE)
		next_hive_build = world.time + 0.2 SECONDS
		return TRUE
	var/datum/resin_construction/recipe = GLOB.resin_constructions_list[choice]
	if(actor.plasma_stored < XENO_RESIN_BASE_COST + recipe.cost)
		drop_hive_job()
		return FALSE
	start_resin(hive_site, choice, home)
	return TRUE
