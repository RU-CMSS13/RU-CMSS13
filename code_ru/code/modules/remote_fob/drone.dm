/obj/effect/fob_builder
	name = "remote construction drone"
	desc = "A ship-controlled construction drone."
	icon = null
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_FLY_LAYER
	anchored = TRUE
	density = FALSE
	flags_atom = NO_ZFALL
	var/obj/structure/machinery/computer/remote_fob/station
	var/mob/living/carbon/human/builder_user
	var/client/preview_client
	var/image/drone_image
	var/obj/effect/overlay/busy_ring/construction_ring
	var/image/work_light
	var/atom/movable/screen/remote_fob_plan/moving_plan
	var/atom/menu_anchor
	var/list/builder_actions = list()
	var/next_step_time = 0
	var/construction_busy = FALSE
	var/atom/upgrade_target

/obj/effect/fob_builder/proc/begin_control(mob/living/carbon/human/user, obj/structure/machinery/computer/remote_fob/terminal)
	station = terminal
	builder_user = user
	preview_client = user.client
	drone_image = image(icon = 'code_ru/icons/obj/machines/fob.dmi', loc = src, icon_state = "drone", layer = ABOVE_FLY_LAYER, dir = dir)
	drone_image.plane = GAME_PLANE
	drone_image.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	preview_client.images |= drone_image
	for(var/mob/dead/observer/ghost as anything in GLOB.observer_list)
		ghost.client?.images |= drone_image

	// Illuminate the operator's view without lighting the landing zone for other players.
	work_light = image(icon = LIGHTING_ICON_BIG, loc = src, icon_state = "light_normalized", layer = LIGHTING_SECONDARY_LAYER)
	work_light.plane = LIGHTING_PLANE
	work_light.blend_mode = BLEND_ADD
	work_light.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	// Scale the four-tile light mask to six tiles and center it on the drone.
	var/matrix/light_transform = matrix()
	light_transform.Scale(1.5)
	light_transform.Translate(-112, -112)
	work_light.transform = light_transform
	preview_client.images |= work_light

	for(var/atom/movable/screen/remote_fob_plan/plan as anything in station.plans)
		preview_client.images += plan.projection
	RegisterSignal(user, COMSIG_CLIENT_MOB_MOVE, PROC_REF(drive))
	RegisterSignal(user, COMSIG_MOB_PRE_CLICK, PROC_REF(aim))
	RegisterSignal(user, list(COMSIG_MOB_DEATH, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING), PROC_REF(end_control))
	for(var/action_type in subtypesof(/datum/action/remote_fob))
		var/datum/action/remote_fob/control = new action_type()
		control.target = src
		builder_actions += control
		control.give_to(user)
	user.set_focus(src)
	to_chat(user, SPAN_NOTICE("Ctrl-click a wooden barricade or unreinforced handrail from either side to dismantle it."))
	report_stock()
	monitor_link()

/obj/effect/fob_builder/proc/end_control()
	SIGNAL_HANDLER
	qdel(src)

/obj/effect/fob_builder/setDir(newdir)
	. = ..()
	if(drone_image)
		drone_image.dir = dir
	if(moving_plan)
		moving_plan.setDir(dir)

/obj/effect/fob_builder/Destroy()
	end_construction()
	if(drone_image)
		preview_client?.images -= drone_image
		for(var/mob/dead/observer/ghost as anything in GLOB.observer_list)
			ghost.client?.images -= drone_image
		drone_image.loc = null
		drone_image = null
	if(work_light)
		preview_client?.images -= work_light
		work_light.loc = null
		work_light = null
	if(preview_client && station)
		for(var/atom/movable/screen/remote_fob_plan/plan as anything in station.plans)
			preview_client.images -= plan.projection
	preview_client = null
	cancel_plan_move()
	menu_anchor = null
	if(builder_user)
		UnregisterSignal(builder_user, list(COMSIG_CLIENT_MOB_MOVE, COMSIG_MOB_PRE_CLICK, COMSIG_MOB_DEATH, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
		if(!QDELETED(builder_user) && builder_user.focus == src)
			// Restore input without replacing a different camera that took over.
			builder_user.focus = builder_user
			if(builder_user.client?.get_eye() == src)
				builder_user.reset_view()
			to_chat(builder_user, SPAN_NOTICE("Drone control ended."))
	if(upgrade_target)
		var/datum/radial_menu/menu = GLOB.radial_menus[REF(src)]
		if(menu)
			menu.finished = TRUE
		upgrade_target = null
	QDEL_LIST(builder_actions)
	if(!QDELETED(station) && station.active_builder == src)
		station.active_builder = null
		station.update_icon()
	builder_user = null
	station = null
	return ..()

/obj/effect/fob_builder/proc/connected()
	if(QDELETED(src) || QDELETED(station) || QDELETED(builder_user) || station.active_builder != src)
		return FALSE
	if(!station.landing_zone_available(station.landing_id))
		return FALSE
	return builder_user.focus == src && station.can_operate(builder_user) && builder_user.client.get_eye() == src && z == station.landing_center.z

/obj/effect/fob_builder/proc/monitor_link()
	if(!connected())
		qdel(src)
		return
	addtimer(CALLBACK(src, PROC_REF(monitor_link)), REMOTE_FOB_LINK_INTERVAL)

/obj/effect/fob_builder/proc/report_stock()
	to_chat(builder_user, SPAN_NOTICE("Plans: [length(station.plans)] | Metal: [station.metal_remaining] | Plasteel: [station.plasteel_remaining] | Razor wire: [station.auto_wire ? "on" : "off"]"))

// The movement lock routes direction keys here instead of client.Move().
/obj/effect/fob_builder/keybind_face_direction(direction)
	if(construction_busy || !(direction in GLOB.cardinals) || dir == direction)
		return
	if(connected())
		setDir(direction)

/obj/effect/fob_builder/proc/drive(mob/user, atom/destination, direction)
	SIGNAL_HANDLER
	if(!connected())
		qdel(src)
		return COMPONENT_OVERRIDE_MOVE
	if(construction_busy || world.time < next_step_time || !direction || (direction & (UP|DOWN)))
		return COMPONENT_OVERRIDE_MOVE
	next_step_time = world.time + REMOTE_FOB_MOVE_DELAY
	var/turf/tile = get_step(src, direction)
	if(!tile)
		return COMPONENT_OVERRIDE_MOVE
	var/facing = get_cardinal_dir(src, tile)
	setDir(facing)
	if(!(direction in GLOB.cardinals))
		if(!station.reachable_tile(get_step(src, direction & (NORTH|SOUTH))) || !station.reachable_tile(get_step(src, direction & (EAST|WEST))))
			return COMPONENT_OVERRIDE_MOVE
	if(station.reachable_tile(tile))
		forceMove(tile)
	return COMPONENT_OVERRIDE_MOVE

/obj/effect/fob_builder/proc/aim(mob/user, atom/clicked_atom, list/mods)
	SIGNAL_HANDLER
	if(upgrade_target && istype(clicked_atom, /atom/movable/screen/radial))
		var/atom/movable/screen/radial/menu_button = clicked_atom
		if(menu_button.parent?.anchor == menu_anchor && menu_button.parent.current_user == user.client)
			return NONE
	if(istype(clicked_atom, /atom/movable/screen/action_button))
		var/atom/movable/screen/action_button/control = clicked_atom
		if(control.source_action in builder_actions)
			return NONE
	if(mods[ALT_CLICK])
		qdel(src)
	else if(!construction_busy && mods[LEFT_CLICK])
		if(istype(clicked_atom, /atom/movable/screen/remote_fob_plan))
			if(clicked_atom != moving_plan && (clicked_atom in station.plans))
				INVOKE_ASYNC(src, PROC_REF(choose_upgrade), clicked_atom)
			return COMPONENT_INTERRUPT_CLICK
		if(clicked_atom.z != z)
			return COMPONENT_INTERRUPT_CLICK
		if(istype(clicked_atom, /obj/structure/barricade) && get_dist(src, clicked_atom) <= 1)
			if(mods[CTRL_CLICK])
				start_dismantle(clicked_atom)
				return COMPONENT_INTERRUPT_CLICK
			INVOKE_ASYNC(src, PROC_REF(choose_upgrade), clicked_atom)
			return COMPONENT_INTERRUPT_CLICK
		var/facing = get_cardinal_dir(src, clicked_atom)
		if(facing)
			setDir(facing)
	return COMPONENT_INTERRUPT_CLICK

/obj/effect/fob_builder/proc/begin_construction()
	construction_busy = TRUE
	// Only viewers of the drone should see its progress.
	construction_ring = new(null, get_busy_icon(BUSY_ICON_BUILD), REMOTE_FOB_BUILD_TIME)
	drone_image.vis_contents += construction_ring

/obj/effect/fob_builder/proc/end_construction()
	construction_busy = FALSE
	if(construction_ring)
		drone_image.vis_contents -= construction_ring
		QDEL_NULL(construction_ring)

/obj/effect/fob_builder/proc/can_dismantle(obj/structure/barricade/obstacle)
	if(!connected() || moving_plan || QDELETED(obstacle) || !isturf(obstacle.loc))
		return FALSE
	if(istype(obstacle, /obj/structure/barricade/handrail))
		var/obj/structure/barricade/handrail/rail = obstacle
		if(rail.reinforced)
			return FALSE
	else if(!istype(obstacle, /obj/structure/barricade/wooden))
		return FALSE
	if(obstacle.unacidable || obstacle.explo_proof || !obstacle.anchored)
		return FALSE
	var/turf/site = obstacle.loc
	return (site == loc || get_step(site, obstacle.dir) == loc) && station.can_build_on(site)

/obj/effect/fob_builder/proc/start_dismantle(obj/structure/barricade/obstacle)
	if(construction_busy || !can_dismantle(obstacle))
		to_chat(builder_user, SPAN_WARNING("Move to either side of a wooden barricade or unreinforced handrail in the construction zone with no plan in tow."))
		return
	begin_construction()
	to_chat(builder_user, SPAN_NOTICE("Dismantling [obstacle]..."))
	addtimer(CALLBACK(src, PROC_REF(finish_dismantle), obstacle, obstacle.loc, obstacle.dir), REMOTE_FOB_BUILD_TIME)

/obj/effect/fob_builder/proc/finish_dismantle(obj/structure/barricade/obstacle, turf/site, facing)
	end_construction()
	if(!can_dismantle(obstacle) || obstacle.loc != site || obstacle.dir != facing)
		to_chat(builder_user, SPAN_WARNING("Dismantling cancelled."))
		return
	to_chat(builder_user, SPAN_NOTICE("You dismantle [obstacle]."))
	obstacle.deconstruct(disassembled = FALSE)

/obj/effect/fob_builder/proc/start_build(obj/structure/barricade/recipe)
	if(!connected() || construction_busy)
		return
	if(moving_plan)
		to_chat(builder_user, SPAN_WARNING("Place the carried barricade before planning another one."))
		return
	var/turf/open/site = get_turf(src)
	if(!station.can_place(site, dir) || station.plan_at(site, dir))
		to_chat(builder_user, SPAN_WARNING("Choose a clear edge inside the selected landing zone, outside the landing pad."))
		return
	if(!has_sheets(recipe))
		to_chat(builder_user, SPAN_WARNING("Insufficient sheets. Disable razor wire or reload the console."))
		return
	begin_construction()
	to_chat(builder_user, SPAN_NOTICE("Planning [recipe::name]..."))
	addtimer(CALLBACK(src, PROC_REF(finish_build), recipe, site, dir), REMOTE_FOB_BUILD_TIME)

/obj/effect/fob_builder/proc/has_sheets(obj/structure/barricade/recipe)
	var/wire_cost = station.auto_wire && recipe::can_wire ? REMOTE_FOB_WIRE_COST : 0
	if(recipe::stack_type == /obj/item/stack/sheet/plasteel)
		return station.plasteel_remaining >= recipe::stack_amount && station.metal_remaining >= wire_cost
	return station.metal_remaining >= recipe::stack_amount + wire_cost

/obj/effect/fob_builder/proc/finish_build(obj/structure/barricade/recipe, turf/open/site, facing)
	end_construction()
	if(!connected())
		return
	if(site != loc || dir != facing || !station.can_place(site, facing) || station.plan_at(site, facing) || !has_sheets(recipe))
		to_chat(builder_user, SPAN_WARNING("Construction cancelled. No materials consumed."))
		return
	var/atom/movable/screen/remote_fob_plan/plan = new
	plan.recipe = recipe
	plan.name = "Planned [recipe::name]"
	plan.planner = WEAKREF(builder_user)
	if(recipe::stack_type == /obj/item/stack/sheet/plasteel)
		plan.plasteel_cost = recipe::stack_amount
	else
		plan.metal_cost = recipe::stack_amount
	if(station.auto_wire && recipe::can_wire)
		plan.has_wire = TRUE
		plan.metal_cost += REMOTE_FOB_WIRE_COST
	station.metal_remaining -= plan.metal_cost
	station.plasteel_remaining -= plan.plasteel_cost
	plan.place_preview(site, facing)
	station.plans += plan
	preview_client.images += plan.projection
	report_stock()

/obj/effect/fob_builder/proc/cancel_plan_move()
	if(!QDELETED(moving_plan))
		moving_plan.place_preview(moving_plan.site, moving_plan.placed_dir)
	moving_plan = null

/obj/effect/fob_builder/proc/move_plan()
	if(!moving_plan)
		moving_plan = station.plan_at(get_turf(src), dir)
		if(!moving_plan)
			to_chat(builder_user, SPAN_WARNING("Face a planned barricade first."))
			return
		// Reuse the shared projection so observers see the same movement.
		moving_plan.projection.loc = src
		moving_plan.setDir(dir)
		return
	var/turf/site = get_turf(src)
	var/atom/movable/screen/remote_fob_plan/existing = station.plan_at(site, dir)
	if(existing == moving_plan)
		cancel_plan_move()
		to_chat(builder_user, SPAN_NOTICE("Move cancelled."))
		return
	if(existing || !station.can_place(site, dir))
		to_chat(builder_user, SPAN_WARNING("Choose a free edge inside the selected landing zone."))
		return
	moving_plan.place_preview(site, dir)
	moving_plan = null
	to_chat(builder_user, SPAN_NOTICE("Barricade plan moved."))

/obj/effect/fob_builder/proc/remove_plan()
	if(moving_plan)
		to_chat(builder_user, SPAN_WARNING("Place the carried barricade before removing a plan."))
		return
	var/atom/movable/screen/remote_fob_plan/plan = station.plan_at(get_turf(src), dir)
	if(!plan)
		to_chat(builder_user, SPAN_WARNING("Face a planned barricade first."))
		return
	preview_client.images -= plan.projection
	station.plans -= plan
	station.refund_plan(plan)
	qdel(plan)
	report_stock()

/obj/effect/fob_builder/proc/can_upgrade(atom/target_barricade)
	if(QDELETED(target_barricade))
		return FALSE
	if(station.metal_remaining < RUCM_BARRICADE_UPGRADE_COST)
		to_chat(builder_user, SPAN_WARNING("The console needs [RUCM_BARRICADE_UPGRADE_COST] metal sheets."))
		return FALSE
	if(istype(target_barricade, /atom/movable/screen/remote_fob_plan))
		var/atom/movable/screen/remote_fob_plan/plan = target_barricade
		if(!(plan in station.plans) || !plan.site || !ispath(plan.recipe, /obj/structure/barricade/metal) || plan.selected_upgrade)
			to_chat(builder_user, SPAN_WARNING("Select an unmodified, non-folding plan."))
			return FALSE
		if(plan.site != loc && get_step(plan.site, plan.placed_dir) != loc)
			to_chat(builder_user, SPAN_WARNING("Move to either side of the planned edge."))
			return FALSE
		return station.reachable_tile(plan.site, for_construction = TRUE)

	if(!istype(target_barricade, /obj/structure/barricade/metal))
		to_chat(builder_user, SPAN_WARNING("Select a non-folding metal or plasteel barricade."))
		return FALSE
	var/obj/structure/barricade/metal/barricade = target_barricade
	var/turf/site = get_turf(barricade)
	if(!site || barricade.loc != site || (site != loc && get_step(site, barricade.dir) != loc) || !station.reachable_tile(site, for_construction = TRUE))
		to_chat(builder_user, SPAN_WARNING("Move to either side of the barricade within the construction zone."))
		return FALSE
	if(!barricade.anchored || barricade.build_state != BARRICADE_BSTATE_SECURED || barricade.upgraded)
		to_chat(builder_user, SPAN_WARNING("The barricade must be secured and have no existing upgrade."))
		return FALSE
	for(var/obj/effect/xenomorph/acid/acid in site)
		if(acid.acid_t == barricade)
			to_chat(builder_user, SPAN_WARNING("The barricade is melting!"))
			return FALSE
	return TRUE

/obj/effect/fob_builder/proc/choose_upgrade(atom/barricade)
	if(!connected() || construction_busy)
		return
	if(!can_upgrade(barricade))
		return
	var/atom/movable/screen/remote_fob_plan/plan
	menu_anchor = barricade
	if(istype(barricade, /atom/movable/screen/remote_fob_plan))
		plan = barricade
		menu_anchor = plan.site
	var/static/list/options = list(
		BARRICADE_UPGRADE_ANTIFF = image(icon = 'icons/obj/structures/barricades.dmi', icon_state = "explosive_obj"),
		BARRICADE_UPGRADE_BRUTE = image(icon = 'icons/obj/structures/barricades.dmi', icon_state = "brute_obj"),
		BARRICADE_UPGRADE_BURN = image(icon = 'icons/obj/structures/barricades.dmi', icon_state = "burn_obj"),
	)
	construction_busy = TRUE
	upgrade_target = barricade
	// The operator stays aboard the ship, so check proximity from the drone.
	var/choice = show_radial_menu(
		builder_user,
		menu_anchor,
		options,
		uniqueid = REF(src),
		custom_check = CALLBACK(src, PROC_REF(upgrade_menu_valid), world.time + REMOTE_FOB_MENU_TIMEOUT),
		require_near = FALSE,
	)
	if(QDELETED(src))
		return
	upgrade_target = null
	menu_anchor = null
	construction_busy = FALSE
	if(!(choice in options) || !connected() || !can_upgrade(barricade))
		return

	if(plan)
		plan.selected_upgrade = choice
		plan.upgrader = WEAKREF(builder_user)
		plan.metal_cost += RUCM_BARRICADE_UPGRADE_COST
		plan.update_icon()
		to_chat(builder_user, SPAN_NOTICE("Planned [choice]."))
	else
		var/obj/structure/barricade/metal/fixed_barricade = barricade
		if(!fixed_barricade.apply_barricade_upgrade(choice, builder_user))
			return
	station.metal_remaining -= RUCM_BARRICADE_UPGRADE_COST
	report_stock()

/obj/effect/fob_builder/proc/upgrade_menu_valid(deadline)
	if(world.time >= deadline || !connected() || QDELETED(upgrade_target))
		return FALSE
	return can_upgrade(upgrade_target)
