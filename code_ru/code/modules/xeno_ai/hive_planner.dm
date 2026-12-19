// Measure the room before placing resin so completed walls never shrink the next layout.
/datum/pve_xeno_order
	var/list/fort_floor
	var/list/fort_gates
	var/list/fort_groups
	var/list/sector_load
	var/list/sector_cursors
	var/list/sector_retry
	var/list/completed_sites
	var/list/fort_priority
	var/plan_changed = FALSE
	var/list/sector_turns
	var/assignment_number = 0
	var/list/corridor_doors
	var/list/fort_blocks
	var/list/fort_links
	var/list/fort_sites
	var/list/fort_plots
	var/fort_updating = FALSE
	var/layout_batches = 0
	var/fort_refresh = 0

/datum/pve_xeno_order/proc/release_hive_plan()
	for(var/turf/tile as anything in GLOB.xeno_build_claims.Copy())
		var/datum/xeno_ai_brain/xeno/worker = GLOB.xeno_build_claims[tile]
		if(worker && worker.hive_anchor == src)
			worker.drop_hive_job()
	cleanup_claims = null
	fort_floor = null
	fort_gates = null
	fort_groups = null
	fort_priority = null
	sector_load = null
	sector_turns = null
	sector_cursors = null
	sector_retry = null
	completed_sites = null
	corridor_doors = null
	fort_links = null
	fort_sites = null
	fort_blocks = null
	fort_plots = null

/datum/pve_xeno_order/proc/record_structure(turf/site)
	completed_sites[site] = TRUE
	plan_changed = TRUE
	fort_refresh = min(fort_refresh, world.time + 4 SECONDS)

/proc/ai_hive_ground(turf/tile, hive_number)
	if(!tile)
		return FALSE
	if(istype(tile, /turf/closed/wall/resin))
		var/turf/closed/wall/resin/wall = tile
		return wall.hivenumber == hive_number
	if(!ai_resin_floor(tile))
		return FALSE
	var/obj/structure/mineral_door/resin/gate = locate() in tile
	if(gate)
		return gate.hivenumber == hive_number
	if(ai_resin_access(tile))
		return FALSE
	for(var/obj/structure/obstacle in tile)
		if(obstacle.density && obstacle.anchored && !(obstacle.flags_atom & ON_BORDER) && !istype(obstacle, /obj/structure/surface/table) && !ai_removable_debris(obstacle))
			return FALSE
	return TRUE

// A gate needs open approaches on both sides. Keep an existing leaf when widening it.
/datum/pve_xeno_order/proc/plan_hive_span(list/span, face, list/gates)
	var/width = length(span)
	if(!width)
		return
	var/best_pair = INFINITY
	var/best_single = INFINITY
	var/turf/first
	var/turf/second
	var/turf/single
	var/turf/previous
	var/previous_door = FALSE
	var/existing = 0
	for(var/i in 1 to width)
		var/turf/tile = span[i]
		var/obj/structure/mineral_door/resin/gate = locate() in tile
		var/has_door = gate && gate.hivenumber == hive_id
		if(has_door)
			gates[tile] = TRUE
			existing++
		var/turf/inside = get_step(tile, turn(face, 180))
		var/turf/outside = get_step(tile, face)
		if(tile.density || (!has_door && (!tile.weeds || tile.weeds.hivenumber != hive_id)) || (locate(/obj/effect/alien/weeds/node) in tile) || !ai_resin_floor(inside) || !ai_resin_floor(outside) || !ai_hive_ground(inside, hive_id) || !ai_hive_ground(outside, hive_id))
			previous = null
			continue
		var/score = abs(2 * i - width - 1)
		if(score < best_single)
			best_single = score
			single = tile
		if(previous)
			var/pair_score = abs(2 * i - width - 2)
			if(previous_door || has_door)
				pair_score -= 2 * width
			if(pair_score < best_pair)
				best_pair = pair_score
				first = previous
				second = tile
		previous = tile
		previous_door = has_door
	if(existing >= 2)
		return
	if(first && (!existing || gates[first] || gates[second]))
		gates[first] = TRUE
		gates[second] = TRUE
	else if(!existing && single)
		gates[single] = TRUE

/proc/hive_ring_tile(turf/center, radius, face, offset)
	var/horizontal_offset = (face == EAST) ? radius : ((face == WEST) ? -radius : offset)
	var/vertical_offset = (face == NORTH) ? radius : ((face == SOUTH) ? -radius : offset)
	return locate(center.x + horizontal_offset, center.y + vertical_offset, center.z)

/proc/xeno_ai_sector(turf/center, turf/site)
	var/horizontal = site.x - center.x
	var/vertical = site.y - center.y
	var/static/list/sector_order = list(WEST, EAST, NORTH, SOUTH)
	if(abs(horizontal) >= abs(vertical))
		return sector_order.Find(horizontal < 0 ? WEST : EAST)
	return sector_order.Find(vertical < 0 ? SOUTH : NORTH)

// Only map walls count as corridor boundaries. A finished block must not create a new choke.
/proc/xeno_ai_corridor_wall(turf/tile)
	return tile && tile.density && !istype(tile, /turf/closed/wall/resin)

// A corridor wall is legal only while its own hive's door exists.
/datum/pve_xeno_order/proc/corridor_ready(turf/site)
	var/turf/doorway = corridor_doors[site]
	if(!doorway || doorway == site)
		return TRUE
	var/obj/structure/mineral_door/resin/gate = locate() in doorway
	return !QDELETED(gate) && gate.hivenumber == hive_id

/datum/pve_xeno_order/proc/plan_corridor(turf/start, across, list/floors, list/clearance, list/layers, list/gates, list/doors)
	var/forward = turn(across, 90)
	var/turf/tile = start
	var/list/span = list()
	var/turf/door
	while(length(span) < XENO_AI_CORRIDOR_WIDTH)
		if(!tile || !floors[tile] || clearance[tile] || get_dist(tile, goal) < 2 || (fort_blocks && fort_blocks[tile] && !corridor_doors[tile]))
			return
		var/area/zone = get_area(tile)
		if(!zone?.is_resin_allowed || !zone.resin_construction_allowed || (tile.weeds && tile.weeds.hivenumber != hive_id))
			return
		if(!tile.density)
			if(tile.is_weedable < FULLY_WEEDABLE || (locate(/obj/effect/alien/weeds/node) in tile) || (locate(/obj/effect/alien/egg) in tile))
				return
			var/obj/structure/mineral_door/resin/existing = locate() in tile
			if(existing)
				if(door)
					return
				door = tile
			for(var/direction in list(forward, turn(forward, 180)))
				var/turf/approach = get_step(tile, direction)
				if(!approach || !floors[approach] || approach.density || ai_resin_access(approach) || (fort_blocks && fort_blocks[approach]))
					return
		span += tile
		tile = get_step(tile, across)
		if(xeno_ai_corridor_wall(tile))
			break
	if(!xeno_ai_corridor_wall(tile))
		return
	// The end tile touches a permanent wall and can support a door immediately.
	if(!door)
		for(var/turf/candidate as anything in span)
			if(!candidate.density)
				door = candidate
				break
	if(!door)
		return
	var/list/group = list()
	for(var/turf/site as anything in span)
		group[site] = forward
		doors[site] = door
		layers[site] = site == door ? XENO_AI_BLOCK_GATE : 1
		for(var/direction in list(forward, turn(forward, 180)))
			var/turf/lane = site
			for(var/step_index in 1 to XENO_AI_CORRIDOR_SPACING)
				if(!lane || !floors[lane])
					break
				clearance[lane] = TRUE
				lane = get_step(lane, direction)
	gates[door] = forward
	return group

// The two middle rows and columns stay open except at their outer ends.
// Store the outward normal for each door and the build layer for each wall.
/datum/pve_xeno_order/proc/plan_square(turf/origin, block_size, list/floors, list/layers, list/gates, list/clearance, partial_face = 0)
	var/list/sites = list()
	var/list/wall_layers = list()
	var/outer = block_size + 1
	var/middle = round((block_size + 1) * 0.5)
	for(var/horizontal in -block_size to outer)
		for(var/vertical in -block_size to outer)
			if((partial_face == EAST && horizontal < 2) || (partial_face == WEST && horizontal >= 0))
				continue
			if((partial_face == NORTH && vertical < 2) || (partial_face == SOUTH && vertical >= 0))
				continue
			var/turf/site = locate(origin.x + horizontal, origin.y + vertical, origin.z)
			if(!site || !floors[site] || clearance[site])
				return
			var/column_lane = horizontal == 0 || horizontal == 1
			var/row_lane = vertical == 0 || vertical == 1
			var/face = 0
			if(column_lane && (vertical == -block_size || vertical == outer))
				face = vertical == outer ? NORTH : SOUTH
			else if(row_lane && (horizontal == -block_size || horizontal == outer))
				face = horizontal == outer ? EAST : WEST
			var/obj/structure/mineral_door/resin/gate = locate() in site
			if(!face && (column_lane || row_lane))
				if(site.density || gate)
					return
				continue
			if(face)
				var/turf/approach = get_step(site, face)
				var/turf/inside = get_step(site, turn(face, 180))
				if(!inside || !floors[inside] || inside.density || ai_resin_access(inside))
					return
				if(site.density || !approach || !floors[approach] || approach.density || ai_resin_access(approach))
					return
			else if(gate)
				return
			if(!site.density && !gate)
				for(var/direction in GLOB.cardinals)
					var/turf/side = get_step(site, direction)
					if(ai_resin_access(side) && !(locate(/obj/structure/mineral_door/resin) in side))
						return
				var/area/zone = get_area(site)
				if(!zone?.is_resin_allowed || !zone.resin_construction_allowed || site.is_weedable < FULLY_WEEDABLE || (site.weeds && site.weeds.hivenumber != hive_id))
					return
				if((locate(/obj/effect/alien/weeds/node) in site) || (locate(/obj/effect/alien/egg) in site) || ((locate(/obj/structure/bed) in site) && !(locate(/obj/structure/bed/chair) in site)))
					return
			if(face)
				sites[site] = face
				wall_layers[site] = XENO_AI_BLOCK_GATE
				continue
			// Start in the middle of a thick block so its last tile is never enclosed.
			var/local_x = horizontal < 0 ? -horizontal : horizontal - 1
			var/local_y = vertical < 0 ? -vertical : vertical - 1
			wall_layers[site] = 1 + abs(local_x - middle) + abs(local_y - middle)
			sites[site] = 0
	for(var/turf/site as anything in sites)
		layers[site] = wall_layers[site]
		if(sites[site])
			gates[site] = sites[site]
	return sites

// Keep each plot fixed once selected. New weeds must not move a half-built doorway.
/datum/pve_xeno_order/proc/plan_plot(turf/anchor, list/floors, list/layers, list/gates, list/clearance)
	if(fort_plots && fort_plots[anchor])
		var/list/previous = fort_plots[anchor]
		var/started = FALSE
		for(var/turf/site as anything in previous)
			if(owns_resin_wall(site) || GLOB.xeno_build_claims[site] || completed_sites[site])
				started = TRUE
				break
		if(started)
			for(var/turf/site as anything in previous)
				layers[site] = fort_blocks[site]
				if(previous[site])
					gates[site] = previous[site]
			return previous
	for(var/block_size in list(XENO_AI_LARGE_BLOCK, XENO_AI_SMALL_BLOCK))
		var/list/shifts = block_size == XENO_AI_LARGE_BLOCK ? list(0, -1) : list(0, -1, 1, -2)
		for(var/shift_x in shifts)
			for(var/shift_y in shifts)
				var/turf/origin = locate(anchor.x + shift_x, anchor.y + shift_y, anchor.z)
				if(!origin || !floors[origin])
					continue
				var/list/sites = plan_square(origin, block_size, floors, layers, gates, clearance)
				if(sites)
					return sites

	// A blocked grid center may still have room for two blocks and a double gate.
	if(anchor == goal)
		return
	for(var/face in GLOB.cardinals)
		for(var/offset in list(0, -1, 1, -2))
			var/turf/origin = locate(anchor.x + offset, anchor.y + offset, anchor.z)
			if(!origin)
				continue
			var/list/partial = plan_square(origin, XENO_AI_SMALL_BLOCK, floors, layers, gates, clearance, partial_face = face)
			if(partial)
				return partial

/datum/pve_xeno_order/proc/owns_resin_wall(turf/tile)
	var/turf/closed/wall/resin/wall = tile
	return istype(wall) && wall.hivenumber == hive_id

// Extend from the two existing walls. Losing an endpoint cancels unfinished work.
/datum/pve_xeno_order/proc/link_ready(turf/site)
	var/list/link = fort_links[site]
	if(!link)
		return TRUE
	var/face = link[site]
	var/across = turn(face, -90)
	var/back = turn(across, 180)
	if(!owns_resin_wall(get_step(link[1], back)) || !owns_resin_wall(get_step(link[length(link)], across)))
		return FALSE
	for(var/direction in list(across, back))
		var/turf/side = get_step(site, direction)
		if(owns_resin_wall(side))
			return TRUE
		if(fort_gates[site] && fort_gates[side])
			var/obj/structure/mineral_door/resin/gate = locate() in side
			if(gate && gate.hivenumber == hive_id)
				return TRUE
	return FALSE

// Trace to the first distinct structure. Never bridge the inside of a single room.
/datum/pve_xeno_order/proc/trace_link(turf/start, across, list/owners, list/floors, list/clearance, list/gates)
	var/list/span = list()
	var/turf/tile = start
	for(var/distance in 1 to (XENO_AI_LINK_LIMIT + 1))
		tile = get_step(tile, across)
		if(!tile || !floors[tile])
			return
		if(owners[tile])
			if(!length(span) || owners[tile] == owners[start] || gates[tile] || !owns_resin_wall(tile))
				return
			return span
		if(clearance[tile] || get_dist(tile, goal) < 2 || (tile.weeds && tile.weeds.hivenumber != hive_id))
			return
		if(!owns_resin_wall(tile))
			var/area/zone = get_area(tile)
			if(!ai_resin_floor(tile) || !zone?.is_resin_allowed || !zone.resin_construction_allowed || tile.is_weedable < FULLY_WEEDABLE)
				return
			if((locate(/obj/effect/alien/weeds/node) in tile) || (locate(/obj/effect/alien/egg) in tile) || (locate(/obj/effect/alien/resin/building_node) in tile))
				return
			if(ai_resin_access(tile) && !(fort_links && fort_links[tile] && fort_gates[tile]))
				return
		else if(!fort_links || !fort_links[tile])
			return
		span += tile

// Reserve a central opening before any wall can be selected. Keep both approaches clear.
/datum/pve_xeno_order/proc/plan_link(list/span, across, list/owners, list/floors, list/clearance, list/layers, list/gates, list/links)
	var/width = length(span)
	var/door_count = (width == 2 || width >= XENO_AI_LINK_DOUBLE_WIDTH) ? 2 : 1
	var/first_door = round((width - door_count) * 0.5) + 1
	var/face = turn(across, 90)
	var/list/group = list()
	for(var/index in 1 to width)
		var/turf/site = span[index]
		var/is_door = index >= first_door && index < first_door + door_count
		if(is_door && site.density)
			return
		if(!is_door && ai_resin_access(site))
			return
		for(var/direction in GLOB.cardinals)
			var/turf/side = get_step(site, direction)
			if(!side)
				return
			if(side in span)
				continue
			if(gates[side] || ai_resin_access(side))
				return
			if(is_door && (direction == face || direction == turn(face, 180)))
				if(!floors[side] || owners[side] || clearance[side] || !ai_resin_floor(side) || (locate(/obj/effect/alien/resin/building_node) in side))
					return
		group[site] = face
	for(var/index in 1 to width)
		var/turf/site = span[index]
		links[site] = group
		if(index >= first_door && index < first_door + door_count)
			gates[site] = face
			layers[site] = XENO_AI_BLOCK_GATE
		else
			layers[site] = 1
		clearance[site] = TRUE
		for(var/direction in list(face, turn(face, 180)))
			var/turf/lane = site
			for(var/offset in 1 to (XENO_AI_LINK_SPACING - 1))
				lane = get_step(lane, direction)
				if(!lane)
					break
				clearance[lane] = TRUE
	return group

// Check the tick budget between batches, even when the server is otherwise idle.
/datum/pve_xeno_order/proc/yield_layout()
	var/const/tick_limit = 65
	var/const/batch_limit = 6
	layout_batches++
	if(layout_batches < batch_limit && world.tick_usage < tick_limit)
		return
	layout_batches = 0
	sleep(world.tick_lag)

// Use the same terrain snapshot for both searches. Allied doors remain traversable.
/datum/pve_xeno_order/proc/flood_hive(turf/center, list/walkable, list/walls)
	var/list/previous = list()
	var/list/frontier = list(center)
	previous[center] = center
	var/index = 1
	while(index <= length(frontier))
		if(index > 1 && (index - 1) % XENO_AI_LAYOUT_BATCH == 0)
			yield_layout()
			if(QDELETED(src) || QDELETED(goal))
				return
		var/turf/current = frontier[index++]
		for(var/direction in GLOB.cardinals)
			var/turf/neighbor = get_step(current, direction)
			if(!neighbor || previous[neighbor] || !walkable[neighbor] || (walls && walls[neighbor]))
				continue
			previous[neighbor] = current
			frontier += neighbor
	return previous

// Protect passages that disappear only when several planned walls are combined.
/datum/pve_xeno_order/proc/protect_routes(turf/center, list/ground, list/groups, list/gates)
	var/list/walkable = list()
	var/list/walls = list()
	var/list/open_routes = list()
	var/scanned = 0
	for(var/turf/tile as anything in ground)
		scanned++
		if(scanned % XENO_AI_LAYOUT_BATCH == 0)
			yield_layout()
			if(QDELETED(src) || QDELETED(goal))
				return
		if(!tile || tile.density)
			continue
		for(var/direction in GLOB.cardinals)
			var/turf/neighbor = get_step(tile, direction)
			if(ai_resin_access(neighbor) && !(locate(/obj/structure/mineral_door/resin) in neighbor))
				open_routes[tile] = TRUE
				break
		var/blocked = FALSE
		for(var/obj/obstacle in tile)
			if(!obstacle.density)
				continue
			var/obj/structure/mineral_door/resin/gate = obstacle
			if(istype(gate) && gate.hivenumber == hive_id)
				continue
			blocked = TRUE
			break
		if(!blocked)
			walkable[tile] = TRUE
	for(var/list/group as anything in groups)
		for(var/turf/site as anything in group)
			if(!site || site.density)
				continue
			if(gates[site])
				var/face = group[site]
				if(face)
					var/turf/inside = get_step(site, turn(face, 180))
					var/turf/outside = get_step(site, face)
					if(inside && !gates[inside])
						open_routes[inside] = TRUE
					if(outside && !gates[outside])
						open_routes[outside] = TRUE
				continue
			walls[site] = TRUE
	for(var/turf/approach as anything in open_routes)
		walls -= approach
	var/list/before = flood_hive(center, walkable, null)
	if(!before || QDELETED(src))
		return
	var/list/after = flood_hive(center, walkable, walls)
	if(!after || QDELETED(src))
		return
	scanned = 0
	for(var/turf/tile as anything in before)
		scanned++
		if(scanned % XENO_AI_LAYOUT_BATCH == 0)
			yield_layout()
			if(QDELETED(src) || QDELETED(goal))
				return
		if(after[tile] || walls[tile])
			continue
		var/turf/cursor = tile
		while(cursor && !after[cursor])
			after[cursor] = TRUE
			if(walls[cursor])
				open_routes[cursor] = TRUE
			cursor = before[cursor]
	return open_routes

/datum/pve_xeno_order/proc/refresh_hive_layout()
	set waitfor = FALSE
	if(fort_updating || world.time < fort_refresh)
		return
	fort_updating = TRUE
	plan_changed = FALSE
	var/list/next_floor = list()
	var/list/next_gates = list()
	var/turf/center = get_turf(goal)
	var/list/queue = list(center)
	next_floor[center] = TRUE
	var/index = 1
	var/inner_space = 0
	var/const/core_radius = 3
	while(index <= length(queue))
		if(index > 1 && (index - 1) % XENO_AI_LAYOUT_BATCH == 0)
			yield_layout()
			if(QDELETED(src) || QDELETED(goal))
				return
		var/turf/here = queue[index++]
		for(var/direction in GLOB.cardinals)
			var/turf/there = get_step(here, direction)
			if(!there || !isnull(next_floor[there]) || get_dist(center, there) > XENO_AI_HIVE_RADIUS)
				continue
			next_floor[there] = ai_hive_ground(there, hive_id)
			if(!next_floor[there])
				continue
			queue += there
			if(get_dist(center, there) <= core_radius)
				inner_space++
	var/list/next_blocks = list()
	var/list/next_plots = list()
	var/list/plot_groups = list()
	var/list/groups = list()
	var/list/clearance = list()
	var/list/doors = list()
	var/list/corridors = list()
	var/scanned = 0
	for(var/turf/start as anything in queue)
		scanned++
		if(scanned % XENO_AI_LAYOUT_BATCH == 0)
			yield_layout()
			if(QDELETED(src) || QDELETED(goal))
				return
		if(clearance[start] || start.density)
			continue
		for(var/across in list(EAST, NORTH))
			if(!xeno_ai_corridor_wall(get_step(start, turn(across, 180))))
				continue
			var/list/corridor = plan_corridor(start, across, next_floor, clearance, next_blocks, next_gates, doors)
			if(corridor)
				corridors += list(corridor)
				break
	// Leave two tiles between neighboring 8x8 footprints.
	var/plot_range = round((XENO_AI_HIVE_RADIUS - XENO_AI_LARGE_BLOCK - 1) / XENO_AI_PLOT_STEP)
	for(var/band in 0 to plot_range)
		for(var/column in -band to band)
			for(var/row in -band to band)
				if(max(abs(column), abs(row)) != band)
					continue
				var/turf/anchor = locate(center.x + column * XENO_AI_PLOT_STEP, center.y + row * XENO_AI_PLOT_STEP, center.z)
				if(!anchor)
					continue
				if(band)
					yield_layout()
					if(QDELETED(src) || QDELETED(goal))
						return
				var/list/plot = plan_plot(anchor, next_floor, next_blocks, next_gates, clearance)
				if(plot)
					next_plots[anchor] = plot
					plot_groups += list(plot)
	if(!next_plots[center])
		// Leave the outer perimeter to existing plots and corridors.
		var/const/open_core_tiles = 42
		var/compact = inner_space < open_core_tiles
		var/list/radii = compact ? list(2, 5, 8) : list(3, 6, 9)
		var/ring_spacing = radii[2] - radii[1]
		var/outer_start = (length(radii) + 1) * ring_spacing
		if(length(next_plots) || length(corridors))
			radii.Cut(compact ? 3 : 2)
		else
			for(var/outer in outer_start to XENO_AI_HIVE_RADIUS step ring_spacing)
				radii += outer
		for(var/radius in radii)
			if(radius >= outer_start)
				yield_layout()
				if(QDELETED(src) || QDELETED(goal))
					return
			var/list/ring = list()
			for(var/face in GLOB.cardinals)
				for(var/offset in -radius to radius)
					var/turf/tile = hive_ring_tile(center, radius, face, offset)
					if(tile && next_floor[tile] && !clearance[tile] && !ring[tile])
						ring[tile] = face
			groups += list(ring)
			for(var/face in GLOB.cardinals)
				var/list/span = list()
				for(var/offset in (1 - radius) to (radius - 1))
					var/turf/site = hive_ring_tile(center, radius, face, offset)
					if(site && ring[site])
						span += site
					if(!site || !ring[site] || length(span) >= XENO_AI_GATE_SPAN)
						plan_hive_span(span, face, next_gates)
						span = list()
				plan_hive_span(span, face, next_gates)
	if(next_plots[center])
		groups += list(next_plots[center])
		plot_groups.Cut(1, 2)
	var/list/core_groups = groups.Copy()
	groups += corridors
	groups += plot_groups
	var/list/owners = list()
	var/list/anchors = list()
	var/static/list/link_directions = list(EAST, NORTH)
	var/list/links = list()
	var/list/link_groups = list()
	var/group_number = 0
	for(var/list/structure as anything in groups)
		group_number++
		for(var/turf/site as anything in structure)
			owners[site] = group_number
			if(!next_gates[site] && owns_resin_wall(site))
				anchors += site
	// Revalidate partially built connections before allocating neighboring rows.
	for(var/pass_index in 1 to 2)
		var/checked = 0
		for(var/turf/start as anything in anchors)
			checked += length(link_directions)
			if(checked >= XENO_AI_LAYOUT_BATCH)
				checked = 0
				yield_layout()
				if(QDELETED(src) || QDELETED(goal))
					return
			if(!owns_resin_wall(start))
				continue
			for(var/across in link_directions)
				var/turf/first = get_step(start, across)
				if(!first || owners[first] || clearance[first])
					continue
				var/was_link = fort_links && fort_links[first]
				if((pass_index == 1) != !!was_link)
					continue
				var/list/span = trace_link(start, across, owners, next_floor, clearance, next_gates)
				if(!length(span))
					continue
				var/list/link = plan_link(span, across, owners, next_floor, clearance, next_blocks, next_gates, links)
				if(link)
					link_groups += list(link)
	// The initial group order also defines which sites belong to the inner perimeter.
	groups = corridors + core_groups + link_groups + plot_groups
	var/list/open_routes = protect_routes(center, queue, groups, next_gates)
	if(QDELETED(src) || QDELETED(goal))
		return
	if(isnull(open_routes))
		fort_updating = FALSE
		return
	var/list/next_jobs = list(list(), list(), list(), list())
	var/list/next_sites = list()
	var/list/priorities = list()
	var/list/repairs = list(list(), list(), list(), list())
	var/list/next_completed = list()
	var/const/corridor_priority = 1
	var/const/core_priority = 2
	var/const/link_priority = 3
	var/const/open_priority = 4
	var/const/repair_priority = 5
	var/group_index = 0
	var/checked_sites = 0
	for(var/list/group as anything in groups)
		group_index++
		var/priority = open_priority
		if(group_index <= length(corridors))
			priority = corridor_priority
		else if(group_index <= length(corridors) + length(core_groups))
			priority = core_priority
		else if(group_index <= length(groups) - length(plot_groups))
			priority = link_priority
		var/list/parts = list(list(), list(), list(), list())
		var/list/damaged = list(list(), list(), list(), list())
		for(var/turf/site as anything in group)
			checked_sites++
			if(checked_sites % XENO_AI_LAYOUT_BATCH == 0)
				yield_layout()
				if(QDELETED(src) || QDELETED(goal))
					return
			if(!site || open_routes[site] || next_sites[site] || !next_floor[site])
				continue
			var/sector = xeno_ai_sector(center, site)
			next_sites[site] = sector
			var/obj/structure/mineral_door/resin/gate = locate() in site
			if(owns_resin_wall(site) || (gate && gate.hivenumber == hive_id))
				next_completed[site] = TRUE
				continue
			// A missing corridor gate blocks its flanks and keeps its original priority.
			var/repair = completed_sites[site] && !doors[site] && !next_gates[site]
			var/list/part = repair ? damaged[sector] : parts[sector]
			if(repair)
				next_completed[site] = TRUE
			priorities[site] = repair ? repair_priority : priority
			part[site] = group[site]
		for(var/sector in 1 to length(parts))
			var/list/jobs = next_jobs[sector]
			var/list/pending_repairs = repairs[sector]
			if(length(parts[sector]))
				jobs += list(parts[sector])
			if(length(damaged[sector]))
				pending_repairs += list(damaged[sector])
	for(var/sector in 1 to length(next_jobs))
		var/list/jobs = next_jobs[sector]
		jobs += repairs[sector]
	// Publish a complete plan only after both searches and all queues are ready.
	fort_links = links
	fort_floor = next_floor
	fort_gates = next_gates
	corridor_doors = doors
	fort_groups = next_jobs
	fort_sites = next_sites
	fort_priority = priorities
	completed_sites = next_completed
	sector_cursors = list(1, 1, 1, 1)
	sector_retry = list(0, 0, 0, 0)
	fort_blocks = next_blocks
	fort_plots = next_plots
	fort_refresh = world.time + (plan_changed ? 4 SECONDS : 20 SECONDS)
	fort_updating = FALSE

/datum/pve_xeno_order/proc/next_build_sector()
	var/selected
	var/best_load = INFINITY
	var/best_priority = INFINITY
	for(var/sector in 1 to length(fort_groups))
		var/list/jobs = fort_groups[sector]
		if(!length(jobs) || sector_retry[sector] > world.time)
			continue
		var/list/part = jobs[sector_cursors[sector]]
		var/priority = fort_priority[part[1]]
		var/worker_count = sector_load[sector]
		if(worker_count > best_load || (worker_count == best_load && priority > best_priority))
			continue
		if(selected && worker_count == best_load && priority == best_priority && sector_turns[sector] >= sector_turns[selected])
			continue
		selected = sector
		best_load = worker_count
		best_priority = priority
	return selected
