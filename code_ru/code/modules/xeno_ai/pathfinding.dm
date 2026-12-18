// Search work is sliced per brain so a group spawn cannot monopolize the master controller.
/mob/living/carbon/xenomorph/var/datum/xeno_ai_brain/server_xeno_ai

/datum/xeno_ai_brain
	var/path_budget = XENO_AI_PATH_LIMIT
	var/mob/living/carbon/xenomorph/actor
	var/list/registry
	var/datum/xeno_ai_path/search
	var/list/current_path
	var/turf/current_target_turf
	var/next_path_generation = 0
	var/ai_move_delay = 0
	var/blocked_since = 0
	var/turf/avoid
	var/next_scan = 0
	var/active = TRUE
	var/was_immune_to_ssd
	var/previous_slots
	var/previous_roundend

/datum/xeno_ai_brain/New(mob/living/carbon/xenomorph/actor, list/registry)
	. = ..()
	src.actor = actor
	actor.server_xeno_ai = src
	was_immune_to_ssd = actor.immune_to_ssd
	actor.immune_to_ssd = TRUE
	previous_slots = actor.counts_for_slots
	previous_roundend = actor.counts_for_roundend
	actor.counts_for_slots = FALSE
	actor.counts_for_roundend = FALSE
	if(!actor.mind)
		actor.mind_initialize()
	src.registry = registry
	src.registry += src
	RegisterSignal(actor, list(COMSIG_MOB_LOGIN, COMSIG_MOB_DEATH, COMSIG_PARENT_QDELETING), PROC_REF(release_control))

/datum/xeno_ai_brain/proc/release_control()
	SIGNAL_HANDLER
	active = FALSE
	qdel(src)

/datum/xeno_ai_brain/Destroy()
	active = FALSE
	if(actor)
		actor.server_xeno_ai = null
		actor.immune_to_ssd = was_immune_to_ssd
		actor.counts_for_slots = previous_slots
		actor.counts_for_roundend = previous_roundend
	registry -= src
	registry = null
	QDEL_NULL(search)
	current_path = null
	actor = null
	return ..()

/datum/xeno_ai_brain/proc/can_control()
	return active && !QDELETED(actor) && !actor.client && !actor.key && actor.stat != DEAD

/datum/xeno_ai_brain/proc/process_ai()
	return

/datum/xeno_ai_brain/proc/handle_obstacle(atom/blocker)
	return FALSE

/datum/xeno_ai_brain/proc/move_to_next_turf(turf/destination, peaceful = FALSE)
	if(!can_control() || !destination || destination.z != actor.z || destination == actor.loc || actor.anchored)
		return
	if(!(actor.mobility_flags & MOBILITY_MOVE) || world.time < ai_move_delay)
		return
	if(search && (search.start != actor.loc || !search.finish || search.finish.z != actor.z))
		QDEL_NULL(search)
	if(!search && world.time >= next_path_generation && (!length(current_path) || get_dist(current_target_turf, destination) > 2))
		search = new(actor, destination, avoid)
		search.node_limit = path_budget
		if(peaceful)
			search.can_break = FALSE
			search.node_limit = max(path_budget, XENO_AI_PEACEFUL_PATH_LIMIT)
		avoid = null
		current_target_turf = destination
		current_path = null
	if(search)
		if(!search.advance())
			return
		current_path = search.route()
		QDEL_NULL(search)
		next_path_generation = world.time + (length(current_path) ? 0.5 SECONDS : 2 SECONDS)
	if(!length(current_path))
		return
	var/turf/next_turf = current_path[length(current_path)]
	if(!next_turf || get_dist(actor, next_turf) != 1)
		current_path = null
		return
	ai_move_delay = world.time + max(0.1 SECONDS, actor.recalculate_move_delay ? actor.movement_delay() : actor.move_delay)
	if(actor.next_move_slowdown)
		ai_move_delay += actor.next_move_slowdown
		actor.next_move_slowdown = 0
	var/obj/structure/mineral_door/resin/gate = locate() in next_turf
	if(gate?.density && (gate.hivenumber == actor.hivenumber || actor.ally_of_hivenumber(gate.hivenumber)))
		if(!gate.isSwitchingStates && !gate.open && !actor.handcuffed && !LinkBlocked(actor, actor.loc, next_turf, list(actor, gate)))
			gate.open()
		if(gate.isSwitchingStates)
			return
	var/atom/blocker = LinkBlocked(actor, actor.loc, next_turf, list(actor))
	if(blocker && peaceful)
		if(!blocked_since)
			blocked_since = world.time
		else if(world.time >= blocked_since + 0.8 SECONDS)
			avoid = next_turf
			current_path = null
			next_path_generation = 0
			blocked_since = 0
		return
	if(blocker && handle_obstacle(blocker))
		return
	if(actor.Move(next_turf, get_dir(actor, next_turf)))
		if(!can_control() || !length(current_path))
			return
		blocked_since = 0
		current_path.len--
		return
	if(!blocked_since)
		blocked_since = world.time
	else if(world.time >= blocked_since + 0.8 SECONDS)
		avoid = next_turf
		blocked_since = 0
		current_path = null
		next_path_generation = 0

/datum/xeno_ai_path
	var/turf/start
	var/turf/finish
	var/turf/avoid
	var/mob/living/carbon/xenomorph/agent
	var/list/visited_nodes
	var/list/distances
	var/list/f_distances
	var/list/predecessors
	var/turf/reached
	var/expanded = 0
	var/node_limit = XENO_AI_PATH_LIMIT
	var/can_break = FALSE

/datum/xeno_ai_path/New(mob/living/carbon/xenomorph/agent, turf/finish, turf/avoid)
	. = ..()
	src.agent = agent
	src.finish = finish
	src.avoid = avoid
	start = get_turf(agent)
	can_break = !islarva(agent) && !isfacehugger(agent) && !HAS_TRAIT(agent, TRAIT_XENO_CANNOT_SLASH) && agent.melee_damage_upper > 0
	visited_nodes = list(start)
	distances = list()
	distances[start] = 0
	f_distances = list()
	predecessors = list()

/datum/xeno_ai_path/Destroy()
	agent = null
	visited_nodes = null
	distances = null
	f_distances = null
	predecessors = null
	return ..()

/proc/xeno_ai_breakable(atom/obstacle)
	if(istype(obstacle, /obj/structure/machinery) && istype(SSticker.mode, /datum/game_mode/whiskey_outpost) && wo_ai_turret(obstacle))
		return TRUE
	return istype(obstacle, /obj/structure/mineral_door/resin) || istype(obstacle, /obj/structure/fence) || istype(obstacle, /obj/structure/barricade) || istype(obstacle, /obj/structure/machinery/door) || istype(obstacle, /obj/structure/window) || istype(obstacle, /obj/structure/surface/table)

/datum/xeno_ai_path/proc/advance()
	var/budget = XENO_AI_PATH_BATCH
	while(length(visited_nodes) && budget-- > 0 && expanded++ < node_limit)
		var/turf/current_node = visited_nodes[length(visited_nodes)]
		visited_nodes.len--
		if(current_node == finish)
			reached = current_node
			return TRUE
		for(var/direction in GLOB.cardinals)
			var/turf/neighbor = get_step(current_node, direction)
			if(!neighbor || istype(neighbor, /turf/open/jungle/impenetrable) || neighbor.density || istype(neighbor, /turf/open/space))
				continue
			var/distance_between = distances[current_node] + 1
			if(!isnull(distances[neighbor]) && distances[neighbor] <= distance_between)
				continue
			var/atom/obstacle = LinkBlocked(agent, current_node, neighbor, list(agent))
			if(ismob(obstacle))
				distance_between += 2
			else if(istype(obstacle, /obj/structure/mineral_door/resin))
				var/obj/structure/mineral_door/resin/gate = obstacle
				if(gate.hivenumber == agent.hivenumber || agent.ally_of_hivenumber(gate.hivenumber))
					distance_between += 1
				else if(can_break)
					distance_between += XENO_AI_BREAK_COST
				else
					continue
			else if(obstacle)
				if(!xeno_ai_breakable(obstacle) || !can_break)
					continue
				distance_between += XENO_AI_BREAK_COST
			if(neighbor == avoid)
				distance_between += XENO_AI_AVOID_COST
			if(!isnull(distances[neighbor]) && distances[neighbor] <= distance_between)
				continue
			distances[neighbor] = distance_between
			var/f_distance = distance_between + 1.3 * (abs(neighbor.x - finish.x) + abs(neighbor.y - finish.y))
			f_distances[neighbor] = f_distance
			predecessors[neighbor] = current_node
			if(neighbor in visited_nodes)
				visited_nodes -= neighbor
			var/low = 1
			var/high = length(visited_nodes) + 1
			while(low < high)
				var/middle = round((low + high) * 0.5)
				if(f_distances[visited_nodes[middle]] > f_distance)
					low = middle + 1
				else
					high = middle
			visited_nodes.Insert(low, neighbor)
	return !length(visited_nodes) || expanded >= node_limit

/datum/xeno_ai_path/proc/route()
	if(!reached)
		return
	var/list/path = list()
	var/turf/current_node = reached
	while(current_node && current_node != start)
		path += current_node
		current_node = predecessors[current_node]
	return path
