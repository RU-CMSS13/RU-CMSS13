// Preserve shading on dark panels while tinting the private and public projections alike.
/proc/remote_fob_projection_color()
	var/static/list/projection_color = list(
		0.25, 0, 0, 0,
		0, 0.7, 0, 0,
		0, 0, 0.8, 0,
		0, 0, 0, 1,
		0.04, 0.38, 0.56, 0,
	)
	return projection_color

// A plan lives in nullspace. The operator and observers share its image.
/atom/movable/screen/remote_fob_plan
	name = "planned barricade"
	icon = 'icons/obj/structures/barricades.dmi'
	alpha = REMOTE_FOB_PLAN_ALPHA
	mouse_opacity = MOUSE_OPACITY_ICON
	var/obj/structure/barricade/recipe
	var/datum/weakref/planner
	var/datum/weakref/upgrader
	var/turf/site
	/// The reserved edge stays fixed while the projection follows the drone.
	var/placed_dir
	var/image/projection
	var/has_wire = FALSE
	var/selected_upgrade
	var/metal_cost = 0
	var/plasteel_cost = 0

/atom/movable/screen/remote_fob_plan/Destroy()
	if(projection)
		for(var/mob/dead/observer/ghost as anything in GLOB.observer_list)
			ghost.client?.images -= projection
		projection.vis_contents -= src
		projection = null
	site = null
	return ..()

/atom/movable/screen/remote_fob_plan/proc/place_preview(turf/new_site, facing)
	site = new_site
	placed_dir = facing
	setDir(facing)
	if(!projection)
		projection = image(icon = 'icons/effects/effects.dmi', loc = site, icon_state = "nothing", layer = ABOVE_FLY_LAYER)
		projection.plane = GAME_PLANE
		projection.appearance_flags |= KEEP_APART
		color = remote_fob_projection_color()
		projection.vis_contents += src
		for(var/mob/dead/observer/ghost as anything in GLOB.observer_list)
			ghost.client?.images |= projection
	else
		projection.loc = site
	update_icon()

/atom/movable/screen/remote_fob_plan/update_icon()
	. = ..()
	if(!recipe)
		return
	overlays.Cut()
	icon_state = "[recipe::barricade_type]_0"
	switch(selected_upgrade)
		if(BARRICADE_UPGRADE_BURN)
			overlays += image(icon, icon_state = "+burn_upgrade_0")
		if(BARRICADE_UPGRADE_BRUTE)
			overlays += image(icon, icon_state = "+brute_upgrade_0")
		if(BARRICADE_UPGRADE_ANTIFF)
			overlays += image(icon, icon_state = "+explosive_upgrade_0")
	if(has_wire)
		overlays += image(recipe::wire_icon, icon_state = "[recipe::barricade_type]_wire")

/obj/structure/machinery/computer/remote_fob/proc/plan_at(turf/tile, facing)
	var/turf/neighbor = get_step(tile, facing)
	for(var/atom/movable/screen/remote_fob_plan/plan as anything in plans)
		if(plan.site == tile && plan.placed_dir == facing)
			return plan
		if(plan.site == neighbor && plan.placed_dir == reverse_direction(facing))
			return plan

/obj/structure/machinery/computer/remote_fob/proc/refund_plan(atom/movable/screen/remote_fob_plan/plan)
	metal_remaining += plan.metal_cost
	plasteel_remaining += plan.plasteel_cost

/obj/structure/machinery/computer/remote_fob/proc/on_dropship_arrival(obj/docking_port/stationary/port, obj/docking_port/mobile/arriving_shuttle)
	SIGNAL_HANDLER
	if(!GLOB.remote_fob_closed || deployment_started || !length(plans))
		return
	if(!istype(arriving_shuttle, /obj/docking_port/mobile/marine_dropship) || !is_ground_level(port.z))
		return
	var/obj/docking_port/mobile/marine_dropship/dropship = arriving_shuttle
	if(dropship.faction != FACTION_MARINE || dropship.in_flyby)
		return
	deployment_started = TRUE
	// Let landing cleanup and sentry placement finish before checking the original sites.
	addtimer(CALLBACK(src, PROC_REF(deploy_plans)), 1 DECISECONDS)

/obj/structure/machinery/computer/remote_fob/proc/deploy_plans()
	for(var/atom/movable/screen/remote_fob_plan/plan as anything in plans)
		if(!deploy_plan(plan))
			refund_plan(plan)
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOB_LOGGED_IN)
	QDEL_LIST(plans)
	eject_stock(use_plasteel = FALSE)
	eject_stock(use_plasteel = TRUE)

/obj/structure/machinery/computer/remote_fob/proc/deploy_plan(atom/movable/screen/remote_fob_plan/plan)
	if(!can_place(plan.site, plan.placed_dir))
		return FALSE

	var/obj/structure/barricade/recipe = plan.recipe
	var/obj/structure/barricade/barricade = new recipe(plan.site, plan.planner?.resolve())
	if(QDELETED(barricade))
		return FALSE
	barricade.setDir(plan.placed_dir)
	if(istype(barricade, /obj/structure/barricade/plasteel))
		var/obj/structure/barricade/plasteel/folding_barricade = barricade
		folding_barricade.open()
	if(plan.has_wire)
		barricade.attach_razor_wire()
	if(plan.selected_upgrade && istype(barricade, /obj/structure/barricade/metal))
		var/obj/structure/barricade/metal/fixed_barricade = barricade
		fixed_barricade.apply_barricade_upgrade(plan.selected_upgrade, plan.upgrader?.resolve(), notify_user = FALSE)
	barricade.update_icon()
	barricade.animate_fob_deployment(landing_center)
	return TRUE

// Only the appearance is staggered. Collision and damage are active on landing.
/obj/structure/barricade/proc/animate_fob_deployment(turf/center)
	var/static/list/pulse_color = list(
		0.55, 0, 0, 0,
		0, 0.85, 0, 0,
		0, 0, 1, 0,
		0, 0, 0, 1,
		0.30, 0.55, 0.62, 0,
	)
	var/original_color = color
	var/original_alpha = alpha
	var/wave_delay = (1 + floor(get_dist(src, center) / REMOTE_FOB_WAVE_STEP)) * REMOTE_FOB_WAVE_INTERVAL
	color = remote_fob_projection_color()
	alpha = REMOTE_FOB_PLAN_ALPHA
	animate(src, alpha = REMOTE_FOB_PLAN_ALPHA, time = wave_delay)
	animate(color = pulse_color, alpha = REMOTE_FOB_PULSE_ALPHA, time = REMOTE_FOB_PULSE_TIME, easing = SINE_EASING|EASE_IN)
	animate(color = original_color, alpha = original_alpha, time = REMOTE_FOB_RESOLVE_TIME, easing = SINE_EASING|EASE_OUT)

/obj/structure/machinery/computer/remote_fob/proc/reachable_tile(turf/tile, for_construction = FALSE)
	if(!istype(tile, /turf/open) || istype(tile, /turf/open/space) || tile.density || tile.z != landing_center.z)
		return FALSE
	if(get_dist(tile, landing_center) > REMOTE_FOB_RANGE)
		return FALSE
	var/area/zone = get_area(tile)
	// Unassigned tiles can be crossed but cannot be fortified.
	if(for_construction && (!zone.linked_lz || landing_pad[tile] || landing_id != GLOB.remote_fob_landing_id))
		return FALSE
	if(zone.linked_lz && !landing_pad[tile])
		if(islist(zone.linked_lz))
			if(!(landing_id in zone.linked_lz))
				return FALSE
		else if(zone.linked_lz != landing_id)
			return FALSE
	for(var/obj/obstacle in tile)
		if(istype(obstacle, /obj/structure/window) || (obstacle.density && istype(obstacle, /obj/structure/machinery/door)))
			return FALSE
	return TRUE

/obj/structure/machinery/computer/remote_fob/proc/can_build_on(turf/open/site)
	if(!reachable_tile(site, for_construction = TRUE) || !site.allow_construction)
		return FALSE
	var/area/zone = get_area(site)
	return zone.allow_construction && !(zone.flags_area & AREA_NOSECURECADES)

/obj/structure/machinery/computer/remote_fob/proc/can_place(turf/open/site, facing)
	if(!can_build_on(site) || !(facing in GLOB.cardinals))
		return FALSE
	for(var/obj/obstacle in site)
		if(istype(obstacle, /obj/structure/blocker/anti_cade) || istype(obstacle, /obj/structure/tunnel) || istype(obstacle, /obj/structure/machinery/door))
			return FALSE
		if(obstacle.flags_atom & ON_BORDER)
			if(obstacle.dir == facing)
				return FALSE
		else if(obstacle.density)
			return FALSE
	var/turf/neighbor = get_step(site, facing)
	if(!neighbor || landing_pad[neighbor])
		return FALSE
	for(var/obj/border in neighbor)
		if((border.flags_atom & ON_BORDER) && border.dir == reverse_direction(facing))
			return FALSE
	return TRUE
