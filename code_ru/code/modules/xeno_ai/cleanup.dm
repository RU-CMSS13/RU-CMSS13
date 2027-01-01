/datum/pve_xeno_order
	var/list/cleanup_claims

/datum/xeno_ai_brain/xeno
	var/obj/cleanup_target
	var/datum/pve_xeno_order/cleanup_home
	var/list/cleanup_route
	var/cleanup_deadline = 0
	var/site_scan_complete = FALSE
	var/list/cleanup_queue
	var/list/cleanup_previous
	var/list/cleanup_candidates
	var/list/cleanup_skips
	var/turf/cleanup_center
	var/cleanup_index = 1

/datum/xeno_ai_brain/xeno/proc/cleanup_tile(turf/tile, turf/center)
	if(!tile || !center || tile.z != center.z || get_dist(tile, center) > XENO_AI_HIVE_RADIUS)
		return FALSE
	return !tile.weeds || tile.weeds.hivenumber == actor.hivenumber

/datum/xeno_ai_brain/xeno/proc/cleanup_allowed(obj/piece, turf/center)
	if(QDELETED(piece) || !isturf(piece.loc) || (locate(/mob/living) in piece))
		return FALSE
	var/turf/tile = piece.loc
	if(!cleanup_tile(tile, center) || tile.weeds?.secreting || (locate(/obj/effect/alien/resin/building_node) in tile))
		return FALSE
	for(var/mob/living/occupant in tile)
		if(occupant != actor)
			return FALSE
	return ai_removable_debris(piece)

/proc/ai_removable_debris(obj/piece)
	if(istype(piece, /obj/item/storage/box))
		var/obj/item/storage/box/carton = piece
		return carton.foldable && !carton.unacidable && !carton.anchored
	var/obj/structure/structure = piece
	if(!istype(structure) || structure.unslashable)
		return FALSE
	if(istype(piece, /obj/structure/closet/crate))
		var/obj/structure/closet/crate/crate = piece
		if(istype(crate, /obj/structure/closet/crate/secure) || istype(crate, /obj/structure/closet/crate/foodcart) || istype(crate, /obj/structure/closet/crate/miningcar) || istype(crate, /obj/structure/closet/crate/trashcart))
			return FALSE
		return !crate.unacidable && crate.health > 0
	if(istype(piece, /obj/structure/largecrate) || istype(piece, /obj/structure/ore_box))
		return !piece.unacidable
	if(istype(piece, /obj/structure/barricade))
		var/obj/structure/barricade/cade = piece
		return cade.health > 0 && cade.brute_multiplier > 0
	if(istype(piece, /obj/structure/machinery/light))
		var/obj/structure/machinery/light/lamp = piece
		return !lamp.is_broken() && lamp.status != LIGHT_EMPTY
	if(istype(piece, /obj/structure/machinery/colony_floodlight))
		var/obj/structure/machinery/colony_floodlight/flood = piece
		return flood.is_on && !flood.damaged
	if(istype(piece, /obj/structure/surface/table))
		return structure.breakable
	if(istype(piece, /obj/structure/bed/chair))
		var/obj/structure/bed/chair/seat = piece
		return !seat.buckled_mob && !seat.stacked_size && (seat.type == /obj/structure/bed/chair || istype(seat, /obj/structure/bed/chair/wood) || istype(seat, /obj/structure/bed/chair/office))
	return FALSE

/datum/xeno_ai_brain/xeno/proc/cleanup_step(turf/here, turf/there, turf/center)
	if(!cleanup_tile(there, center) || !ai_resin_floor(there) || there.weeds?.secreting || (locate(/mob/living) in there))
		return FALSE
	var/obj/structure/mineral_door/resin/gate = locate() in there
	var/obj/structure/mineral_door/resin/from_gate = locate() in here
	var/list/ignore = list(actor)
	if(gate)
		if(gate.hivenumber != actor.hivenumber || actor.handcuffed)
			return FALSE
		ignore += gate
	if(from_gate && from_gate.hivenumber == actor.hivenumber)
		ignore += from_gate
	for(var/obj/blocker in there)
		if(blocker != gate && (blocker.density || istype(blocker, /obj/effect/alien/resin/building_node)))
			return FALSE
	return !LinkBlocked(actor, here, there, ignore) && !LinkBlocked(actor, there, here, ignore)

/datum/xeno_ai_brain/xeno/proc/reset_cleanup_search()
	cleanup_queue = null
	cleanup_previous = null
	cleanup_candidates = null
	cleanup_index = 1

/datum/xeno_ai_brain/xeno/proc/stop_cleanup()
	if(cleanup_home?.cleanup_claims && cleanup_target && cleanup_home.cleanup_claims[cleanup_target] == src)
		cleanup_home.cleanup_claims -= cleanup_target
	cleanup_target = null
	cleanup_route = null
	reset_cleanup_search()

// A target can share a tile with a lamp or a second barricade.
/datum/xeno_ai_brain/xeno/proc/find_cleanup_route(turf/center, datum/pve_xeno_order/home)
	if(cleanup_queue && cleanup_queue[1] != actor.loc)
		reset_cleanup_search()
	if(!cleanup_queue)
		for(var/obj/skipped as anything in cleanup_skips.Copy())
			if(QDELETED(skipped) || cleanup_skips[skipped] <= world.time)
				cleanup_skips -= skipped
		cleanup_candidates = list()
		for(var/obj/piece in range(XENO_AI_SITE_RADIUS, hive_site))
			if(home.cleanup_claims[piece] || cleanup_skips[piece] > world.time || !cleanup_allowed(piece, center))
				continue
			var/list/on_tile = cleanup_candidates[piece.loc]
			if(!on_tile)
				on_tile = list()
				cleanup_candidates[piece.loc] = on_tile
			on_tile += piece
		if(!length(cleanup_candidates))
			reset_cleanup_search()
			return FALSE
		cleanup_queue = list(actor.loc)
		cleanup_previous = list()
		cleanup_previous[actor.loc] = actor.loc
	var/budget = XENO_AI_SEARCH_BATCH
	while(cleanup_index <= length(cleanup_queue) && budget-- > 0)
		var/turf/here = cleanup_queue[cleanup_index++]
		for(var/direction in GLOB.cardinals)
			var/turf/there = get_step(here, direction)
			if(!there)
				continue
			var/list/targets = cleanup_candidates[there]
			for(var/obj/goal_piece as anything in targets)
				if(QDELETED(goal_piece) || home.cleanup_claims[goal_piece] || goal_piece.loc != there || !cleanup_allowed(goal_piece, center))
					continue
				var/list/ignore = list(actor, goal_piece)
				var/obj/structure/mineral_door/resin/gate = locate() in here
				if(gate && gate.hivenumber == actor.hivenumber)
					ignore += gate
				var/atom/barrier = LinkBlocked(actor, here, there, ignore)
				if(barrier && barrier != there && !istype(goal_piece, /obj/structure/machinery/light))
					continue
				cleanup_target = goal_piece
				home.cleanup_claims[goal_piece] = src
				cleanup_route = list()
				while(here != actor.loc)
					cleanup_route += here
					here = cleanup_previous[here]
				reset_cleanup_search()
				return TRUE
			if(!cleanup_previous[there] && cleanup_step(here, there, center))
				cleanup_previous[there] = here
				cleanup_queue += there
	if(cleanup_index > length(cleanup_queue))
		reset_cleanup_search()
	return FALSE

/datum/xeno_ai_brain/xeno/proc/site_has_debris(turf/site, turf/center)
	for(var/obj/piece in site)
		if(cleanup_allowed(piece, center))
			return TRUE
	return FALSE

// Closed crates use the normal opening roll. An open crate must still lose its casing.
/datum/xeno_ai_brain/xeno/proc/strike_cleanup_target(obj/target, turf/center)
	if(!can_slash() || actor.action_busy || actor.launch_metadata || world.time < max(actor.next_move, next_strike) || !cleanup_allowed(target, center) || get_dist(actor, target) != 1)
		return
	var/obj/structure/closet/crate/crate = target
	var/obj/item/storage/box/carton = target
	if(!istype(carton) && (!istype(crate) || !crate.opened))
		strike(target)
		return
	next_strike = world.time + 0.5 SECONDS
	actor.face_atom(target)
	actor.animation_attack_on(target)
	if(istype(carton))
		var/turf/floor_tile = get_turf(carton)
		for(var/obj/item/item in carton.contents.Copy())
			carton.remove_from_storage(item, floor_tile, null)
		if(!length(carton.contents))
			qdel(carton)
		return
	playsound(crate, 'sound/effects/metalhit.ogg', 25, 1)
	crate.take_damage(rand(actor.melee_damage_lower, actor.melee_damage_upper))

// The job stays reserved while its builder clears the tile and its immediate surroundings.
/datum/xeno_ai_brain/xeno/proc/clear_build_site(datum/pve_xeno_order/home)
	var/turf/center = get_turf(home.goal)
	if(!hive_site || !cleanup_tile(actor.loc, center) || actor.a_intent != INTENT_HARM || !can_slash())
		stop_cleanup()
		return FALSE
	if(cleanup_home != home || cleanup_center != center)
		stop_cleanup()
		cleanup_home = home
		cleanup_center = center
	if(cleanup_target && (!cleanup_allowed(cleanup_target, center) || get_dist(hive_site, cleanup_target) > XENO_AI_SITE_RADIUS))
		stop_cleanup()
	if(!cleanup_target)
		if(world.time >= stand_until)
			return FALSE
		if(site_scan_complete && get_dist(actor, hive_site) > XENO_AI_SITE_RADIUS && !site_has_debris(hive_site, center))
			return FALSE
		if(!find_cleanup_route(center, home))
			if(cleanup_queue)
				return TRUE
			site_scan_complete = TRUE
			return FALSE
		cleanup_deadline = world.time + XENO_AI_SITE_TIMEOUT
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
	stand_until = world.time + XENO_AI_SITE_TIMEOUT
	if(world.time >= cleanup_deadline)
		cleanup_skips[cleanup_target] = world.time + 20 SECONDS
		stop_cleanup()
		return FALSE
	if(!length(cleanup_route))
		if(get_dist(actor, cleanup_target) != 1 || !(get_dir(actor, cleanup_target) in GLOB.cardinals) || cleanup_target.handle_barriers(actor, list(), PASS_MOB_THRU_XENO|PASS_TYPE_CRAWLER) != cleanup_target)
			cleanup_skips[cleanup_target] = world.time + 5 SECONDS
			stop_cleanup()
			return TRUE
		strike_cleanup_target(cleanup_target, center)
		if(QDELETED(cleanup_target) || !cleanup_allowed(cleanup_target, center))
			stop_cleanup()
		return TRUE
	if(world.time < ai_move_delay)
		return TRUE
	var/turf/step_tile = cleanup_route[length(cleanup_route)]
	if(!(actor.mobility_flags & MOBILITY_MOVE) || get_dist(actor, step_tile) != 1 || !(get_dir(actor, step_tile) in GLOB.cardinals) || !cleanup_step(actor.loc, step_tile, center))
		stop_cleanup()
		return TRUE
	var/obj/structure/mineral_door/resin/gate = locate() in step_tile
	if(gate?.density)
		if(!gate.isSwitchingStates && !gate.open)
			gate.open()
		return TRUE
	ai_move_delay = world.time + max(0.1 SECONDS, actor.recalculate_move_delay ? actor.movement_delay() : actor.move_delay)
	if(actor.next_move_slowdown)
		ai_move_delay += actor.next_move_slowdown
		actor.next_move_slowdown = 0
	cleanup_route.len--
	if(actor.Move(step_tile, get_dir(actor, step_tile)))
		cleanup_deadline = world.time + XENO_AI_SITE_TIMEOUT
	else
		cleanup_skips[cleanup_target] = world.time + 3 SECONDS
		stop_cleanup()
	return TRUE
