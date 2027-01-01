GLOBAL_VAR_INIT(ai_xeno_weeding, TRUE)
GLOBAL_LIST_EMPTY(pve_xeno_orders)
GLOBAL_LIST_EMPTY(xeno_build_claims)
GLOBAL_LIST_EMPTY(pve_xeno_viewers)

/datum/xeno_ai_brain/xeno
	var/turf/plant_site
	var/turf/failed_site
	var/site_deadline = 0
	var/next_plant_search = 0
	var/next_order_action = 0
	var/datum/pve_xeno_order/assignment

/datum/xeno_ai_brain/xeno/proc/local_resin_action()
	var/datum/action/xeno_action/activable/secrete_resin/build = locate() in actor.actions
	if(!build || build.hidden || build.owner != actor || istype(build, /datum/action/xeno_action/activable/secrete_resin/remote))
		return null
	return build

/datum/xeno_ai_brain/xeno/proc/plantable(turf/site)
	if(!istype(site, /turf/open) || site.density || site.is_weedable < FULLY_WEEDABLE || site.weeds)
		return FALSE
	var/area/zone = get_area(site)
	if(!zone?.is_resin_allowed || (zone.flags_area & AREA_UNWEEDABLE))
		return FALSE
	for(var/datum/pve_xeno_order/home as anything in GLOB.pve_xeno_orders)
		if(home.hive_id == actor.hivenumber && home.fort_sites && home.fort_sites[site])
			return FALSE
	if(locate(/obj/effect/alien/resin/trap) in site)
		return FALSE
	for(var/atom/movable/item in site)
		if(item != actor && item.density)
			return FALSE
	return TRUE

/datum/xeno_ai_brain/xeno/proc/plant_here(datum/action/xeno_action/onclick/plant_weeds/plant)
	if(!GLOB.ai_xeno_weeding || QDELETED(plant) || !can_control() || plant.owner != actor || plant.hidden || !plantable(actor.loc) || !plant.can_use_action() || !plant.action_cooldown_check())
		return
	using_ability = TRUE
	plant.use_ability_wrapper()
	using_ability = FALSE

/datum/xeno_ai_brain/xeno/proc/expand_weeds()
	if(!GLOB.ai_xeno_weeding)
		plant_site = null
		return FALSE
	if(!plant_site && world.time < next_plant_search)
		return FALSE
	var/datum/action/xeno_action/onclick/plant_weeds/plant = locate() in actor.actions
	if(!plant || plant.hidden || plant.owner != actor || !plant.can_use_action() || !plant.action_cooldown_check())
		plant_site = null
		next_plant_search = world.time + 2 SECONDS
		return FALSE
	if(plant_site && (world.time >= site_deadline || actor.z != plant_site.z || !plantable(plant_site)))
		failed_site = plant_site
		plant_site = null
		current_path = null
		QDEL_NULL(search)
	if(!plant_site)
		next_plant_search = world.time + rand(3.5 SECONDS, 5.5 SECONDS)
		var/turf/origin = actor.loc
		// Search near to far and avoid overlapping nodes, even when expansion is pending.
		var/list/nodes = list()
		var/list/own_nodes = list()
		var/lesser = islesserdrone(actor)
		for(var/obj/effect/alien/weeds/node/node in range(19, origin))
			nodes += get_turf(node)
			if(node.hivenumber == actor.hivenumber)
				own_nodes += get_turf(node)
		var/best_gap = 16
		for(var/turf/open/site in RANGE_TURFS(15, origin))
			var/gap = get_dist(origin, site)
			if(gap >= best_gap || site == failed_site || (lesser && !length(own_nodes)) || !plantable(site))
				continue
			var/near_node = FALSE
			for(var/turf/root as anything in nodes)
				if(get_dist(root, site) <= 3)
					near_node = TRUE
					break
			if(near_node)
				continue
			if(lesser)
				var/linked = FALSE
				for(var/turf/mother as anything in own_nodes)
					if(get_dist(site, mother) <= 4)
						linked = TRUE
						break
				if(!linked)
					continue
			plant_site = site
			best_gap = gap
			if(!gap)
				break
		failed_site = null
		if(!plant_site)
			return FALSE
		site_deadline = world.time + 10 SECONDS
		current_path = null
		QDEL_NULL(search)
		next_path_generation = 0
	if(actor.loc == plant_site)
		failed_site = plant_site
		plant_site = null
		next_plant_search = world.time + 5 SECONDS
		if(!(locate(/obj/effect/alien/weeds/node) in range(3, actor)))
			INVOKE_ASYNC(src, PROC_REF(plant_here), plant)
	else
		move_to_next_turf(plant_site)
	return TRUE

/datum/pve_xeno_order
	var/atom/goal
	var/kind
	var/hive_id
	var/image/marker
	var/list/assigned

/datum/pve_xeno_order/New(atom/goal, kind, hive_id)
	. = ..()
	src.goal = goal
	src.kind = kind
	src.hive_id = hive_id
	assigned = list()
	if(kind == XENO_AI_ORDER_HIVE)
		cleanup_claims = list()
		sector_turns = list(0, 0, 0, 0)
		sector_load = list(0, 0, 0, 0)
		completed_sites = list()
	var/static/list/states = list(XENO_AI_ORDER_ATTACK = "attack_order", XENO_AI_ORDER_BUILD = "priority_move_order", XENO_AI_ORDER_HIVE = "core", XENO_AI_ORDER_CAPTURE = "capture_order")
	marker = image('icons/effects/game_master_xeno_behaviors.dmi', goal, states[kind], ABOVE_FLY_LAYER)
	GLOB.pve_xeno_orders += src
	for(var/client/viewer as anything in GLOB.pve_xeno_viewers)
		viewer.images |= marker
	RegisterSignal(goal, COMSIG_PARENT_QDELETING, PROC_REF(clear_order))

/datum/pve_xeno_order/proc/clear_order()
	SIGNAL_HANDLER
	qdel(src)

/datum/pve_xeno_order/Destroy()
	GLOB.pve_xeno_orders -= src
	if(kind == XENO_AI_ORDER_HIVE)
		release_hive_plan()
	for(var/client/viewer as anything in GLOB.pve_xeno_viewers)
		viewer.images -= marker
	for(var/datum/xeno_ai_brain/xeno/unit as anything in assigned.Copy())
		unit.leave_order()
	goal = null
	marker = null
	return ..()

/datum/xeno_ai_spawner_menu/proc/edit_pve_order(mob/user, atom/target, behavior, hive_number, remove)
	var/turf/site = get_turf(target)
	for(var/datum/pve_xeno_order/order as anything in GLOB.pve_xeno_orders.Copy())
		if(order.kind == behavior && order.hive_id == hive_number && get_turf(order.goal) == site)
			if(remove)
				qdel(order)
			return
	if(remove)
		return
	if(behavior == XENO_AI_ORDER_BUILD)
		if(ai_resin_access(site) || (locate(/obj/effect/alien/weeds/node) in site))
			to_chat(user, SPAN_WARNING("Keep entrances and weed nodes clear."))
			return
		for(var/direction in GLOB.cardinals)
			var/turf/side = get_step(site, direction)
			var/obj/structure/mineral_door/resin/gate = locate() in side
			if(gate && gate.hivenumber == hive_number)
				continue
			if(ai_resin_access(side))
				to_chat(user, SPAN_WARNING("Keep the approach to the entrance clear."))
				return
	if(behavior == XENO_AI_ORDER_HIVE || behavior == XENO_AI_ORDER_BUILD)
		var/area/zone = get_area(site)
		if(behavior == XENO_AI_ORDER_BUILD && !zone?.resin_construction_allowed)
			to_chat(user, SPAN_WARNING("This area does not allow resin construction."))
			return
		if(!istype(site, /turf/open) || site.density || !zone?.is_resin_allowed || site.is_weedable < FULLY_WEEDABLE || (site.weeds && site.weeds.hivenumber != hive_number))
			to_chat(user, SPAN_WARNING("Select a weedable, open tile for this hive."))
			return
		target = site
		if(behavior == XENO_AI_ORDER_HIVE && !site.weeds)
			new /obj/effect/alien/weeds/node(site, null, null, GLOB.hive_datum[hive_number])
	if(behavior == XENO_AI_ORDER_CAPTURE && !ishuman(target))
		target = locate(/mob/living/carbon/human) in site
		if(!target)
			to_chat(user, SPAN_WARNING("Select a human to capture."))
			return
	if(behavior == XENO_AI_ORDER_ATTACK && !ishuman(target) && !xeno_ai_breakable(target))
		target = site
	new /datum/pve_xeno_order(target, behavior, hive_number)
	message_admins("[key_name_admin(user)] placed [behavior] at [COORD(site)] for [hive_number].")

/datum/xeno_ai_brain/xeno/proc/leave_order()
	if(assignment)
		assignment.assigned -= src
		if(assignment.kind == XENO_AI_ORDER_CAPTURE && actor && !actor.client && actor.pulling == assignment.goal)
			actor.stop_pulling()
	assignment = null
	next_scan = 0
	current_path = null
	QDEL_NULL(search)
	next_path_generation = 0

/datum/xeno_ai_brain/xeno/proc/nearest_hive_marker()
	var/datum/pve_xeno_order/home = nearest_cleanup_order()
	return home ? get_turf(home.goal) : null

/datum/xeno_ai_brain/xeno/proc/nearest_cleanup_order()
	var/datum/pve_xeno_order/best
	for(var/datum/pve_xeno_order/order as anything in GLOB.pve_xeno_orders)
		if(order.kind != XENO_AI_ORDER_HIVE || order.hive_id != actor.hivenumber || order.goal?.z != actor.z)
			continue
		if(!best || get_dist(actor, order.goal) < get_dist(actor, best.goal))
			best = order
	return best

/datum/xeno_ai_brain/xeno/proc/can_follow(datum/pve_xeno_order/order)
	if(islarva(actor) || QDELETED(order) || QDELETED(order.goal) || order.goal.z != actor.z || order.hive_id != actor.hivenumber || order.kind == XENO_AI_ORDER_HIVE)
		return FALSE
	if(isfacehugger(actor))
		return FALSE
	if(order != assignment && length(order.assigned) >= (order.kind == XENO_AI_ORDER_ATTACK ? XENO_AI_ATTACKERS_PER_ORDER : 1))
		return FALSE
	if(get_dist(actor, order.goal) > 10)
		return FALSE
	switch(order.kind)
		if(XENO_AI_ORDER_CAPTURE)
			var/mob/living/carbon/human/victim = order.goal
			return istype(victim) && victim.stat == UNCONSCIOUS && !HAS_TRAIT(victim, TRAIT_NESTED) && !victim.hivenumber && !actor.hive?.is_ally(victim) && !isfacehugger(actor) && (!victim.pulledby || victim.pulledby == actor) && nearest_hive_marker()
		if(XENO_AI_ORDER_BUILD)
			if(world.time < ignore_build_until || (assignment == order && world.time > build_deadline))
				if(assignment == order)
					ignore_build_until = world.time + 10 SECONDS
				return FALSE
			var/turf/build_site = get_turf(order.goal)
			if(!build_site || (locate(/obj/effect/alien/weeds/node) in build_site) || ai_resin_access(build_site) || build_site.density || (!build_site.weeds && !GLOB.ai_xeno_weeding) || (build_site.weeds && build_site.weeds.hivenumber != actor.hivenumber))
				return FALSE
			if(actor.get_plasma_percentage() < XENO_AI_LOW_PLASMA)
				return FALSE
			var/datum/action/xeno_action/activable/secrete_resin/build = local_resin_action()
			if(!build)
				return FALSE
			return !!build_site.weeds || (locate(/datum/action/xeno_action/onclick/plant_weeds) in actor.actions)
		if(XENO_AI_ORDER_ATTACK)
			if(ishuman(order.goal))
				return valid_target(order.goal)
			if(istype(order.goal, /obj/structure/mineral_door/resin))
				var/obj/structure/mineral_door/resin/door = order.goal
				if(door.hivenumber == actor.hivenumber)
					return FALSE
			return isturf(order.goal) || (can_slash() && xeno_ai_breakable(order.goal))
	return FALSE

/datum/xeno_ai_brain/xeno/proc/follow_pve_order()
	if(islarva(actor) || isfacehugger(actor))
		return FALSE
	if(assignment && !can_follow(assignment))
		leave_order()
	if(!assignment)
		for(var/datum/pve_xeno_order/order as anything in GLOB.pve_xeno_orders)
			if(!can_follow(order))
				continue
			assignment = order
			build_deadline = world.time + 20 SECONDS
			order.assigned |= src
			current_path = null
			QDEL_NULL(search)
			next_path_generation = 0
			break
	if(!assignment)
		return FALSE
	var/atom/goal = assignment.goal
	var/turf/site = get_turf(goal)
	var/gap = get_dist(actor, site)
	switch(assignment.kind)
		if(XENO_AI_ORDER_ATTACK)
			if(ishuman(goal))
				current_target = goal
				next_scan = world.time + 1 SECONDS
				return FALSE
			if(gap <= 1 && !isturf(goal))
				strike(goal)
			else if(gap)
				move_to_next_turf(site)
			else
				qdel(assignment)
		if(XENO_AI_ORDER_CAPTURE)
			if(actor.pulling == goal)
				var/turf/home = nearest_hive_marker()
				if(get_dist(actor, home) <= 1)
					for(var/direction in GLOB.cardinals)
						var/turf/wall = get_step(site, direction)
						if(wall?.density && wall.weeds?.hivenumber == actor.hivenumber && wall.weeds.weed_strength >= WEED_LEVEL_HIVE)
							var/mob/living/carbon/human/host = goal
							actor.do_nesting_host(host, wall)
							break
					if(assignment)
						qdel(assignment)
				else
					move_to_next_turf(home)
			else if(gap <= 1 && world.time >= next_order_action)
				next_order_action = world.time + 1 SECONDS
				INVOKE_ASYNC(actor, TYPE_PROC_REF(/mob, start_pulling), goal)
			else if(gap > 1)
				move_to_next_turf(site)
		if(XENO_AI_ORDER_BUILD)
			if(site.density || (locate(/obj/structure/mineral_door/resin) in site))
				qdel(assignment)
				return TRUE
			if(gap > 1)
				move_to_next_turf(site)
			else if(world.time >= next_order_action)
				next_order_action = world.time + 2 SECONDS
				INVOKE_ASYNC(src, PROC_REF(build_order), site)
	return TRUE
