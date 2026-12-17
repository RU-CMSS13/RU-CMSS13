/obj/effect/fob_builder
	name = "remote construction drone"
	desc = "A ship-controlled construction drone."
	icon = 'code_ru/icons/obj/machines/fob.dmi'
	icon_state = "drone"
	layer = ABOVE_FLY_LAYER
	anchored = TRUE
	density = FALSE
	flags_atom = NO_ZFALL
	light_system = MOVABLE_LIGHT
	light_range = 6
	light_power = 4
	light_on = TRUE
	var/obj/structure/machinery/computer/remote_fob/station
	var/mob/living/carbon/human/builder_user
	var/turf/landing_center
	var/landing_id
	var/list/landing_pad = list()
	var/list/builder_actions = list()
	var/next_step_time = 0
	var/construction_busy = FALSE
	var/obj/structure/barricade/metal/upgrade_target

/obj/effect/fob_builder/proc/begin_control(mob/living/carbon/human/user, obj/structure/machinery/computer/remote_fob/terminal, obj/docking_port/stationary/marine_dropship/port)
	station = terminal
	builder_user = user
	landing_center = get_turf(src)
	landing_id = port.id
	// The upper docking port and the buildable surface can be on different levels.
	for(var/turf/tile as anything in port.return_turfs())
		var/turf/pad = port.multiz_ship ? SSmapping.get_turf_below(tile) : tile
		if(pad)
			landing_pad[pad] = TRUE
	RegisterSignal(user, COMSIG_CLIENT_MOB_MOVE, PROC_REF(drive))
	RegisterSignal(user, COMSIG_MOB_PRE_CLICK, PROC_REF(aim))
	RegisterSignal(user, list(COMSIG_MOB_DEATH, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING), PROC_REF(end_control))
	for(var/action_type in subtypesof(/datum/action/remote_fob))
		var/datum/action/remote_fob/control = new action_type()
		control.target = src
		builder_actions += control
		control.give_to(user)
	user.set_focus(src)
	to_chat(user, SPAN_NOTICE("Move with movement keys. Hold Ctrl to turn in place. Click a tile to face it. Build on your current tile using the action buttons. Click a nearby barricade to upgrade it. Alt-click to exit."))
	report_stock()
	monitor_link()

/obj/effect/fob_builder/proc/end_control()
	SIGNAL_HANDLER
	qdel(src)

/obj/effect/fob_builder/Destroy()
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
	landing_center = null
	landing_pad = null
	return ..()

/obj/effect/fob_builder/proc/connected()
	if(QDELETED(src) || QDELETED(station) || QDELETED(builder_user) || station.active_builder != src)
		return FALSE
	if(!station.landing_zone_available(landing_id))
		return FALSE
	return builder_user.focus == src && station.can_operate(builder_user) && builder_user.client.get_eye() == src && z == landing_center.z

/obj/effect/fob_builder/proc/monitor_link()
	if(!connected())
		qdel(src)
		return
	addtimer(CALLBACK(src, PROC_REF(monitor_link)), REMOTE_FOB_LINK_INTERVAL)

/obj/effect/fob_builder/proc/report_stock()
	to_chat(builder_user, SPAN_NOTICE("Metal: [station.metal_remaining] | Plasteel: [station.plasteel_remaining] | Razor wire: [station.auto_wire ? "on" : "off"]"))

/obj/effect/fob_builder/proc/reachable_tile(turf/tile, for_construction = FALSE)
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
		if(!reachable_tile(get_step(src, direction & (NORTH|SOUTH))) || !reachable_tile(get_step(src, direction & (EAST|WEST))))
			return COMPONENT_OVERRIDE_MOVE
	if(reachable_tile(tile))
		forceMove(tile)
	return COMPONENT_OVERRIDE_MOVE

/obj/effect/fob_builder/proc/aim(mob/user, atom/clicked_atom, list/mods)
	SIGNAL_HANDLER
	if(upgrade_target && istype(clicked_atom, /atom/movable/screen/radial))
		var/atom/movable/screen/radial/menu_button = clicked_atom
		if(menu_button.parent?.anchor == upgrade_target && menu_button.parent.current_user == user.client)
			return NONE
	if(istype(clicked_atom, /atom/movable/screen/action_button))
		var/atom/movable/screen/action_button/control = clicked_atom
		if(control.source_action in builder_actions)
			return NONE
	if(mods[ALT_CLICK])
		qdel(src)
	else if(!construction_busy && clicked_atom.z == z && mods[LEFT_CLICK])
		if(istype(clicked_atom, /obj/structure/barricade) && get_dist(src, clicked_atom) <= 1)
			INVOKE_ASYNC(src, PROC_REF(choose_upgrade), clicked_atom)
			return COMPONENT_INTERRUPT_CLICK
		var/facing = get_cardinal_dir(src, clicked_atom)
		if(facing)
			setDir(facing)
	return COMPONENT_INTERRUPT_CLICK

/obj/effect/fob_builder/proc/can_place(turf/open/site, facing)
	if(!reachable_tile(site, for_construction = TRUE) || !site.allow_construction || !(facing in GLOB.cardinals))
		return FALSE
	var/area/zone = get_area(site)
	if(!zone.allow_construction || (zone.flags_area & AREA_NOSECURECADES))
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

/obj/effect/fob_builder/proc/start_build(obj/structure/barricade/recipe)
	if(!connected() || construction_busy)
		return
	var/turf/open/site = get_turf(src)
	if(!can_place(site, dir))
		to_chat(builder_user, SPAN_WARNING("Choose a clear edge inside the selected landing zone, outside the landing pad."))
		return
	if(!has_sheets(recipe))
		to_chat(builder_user, SPAN_WARNING("Insufficient sheets. Disable razor wire or reload the console."))
		return
	construction_busy = TRUE
	to_chat(builder_user, SPAN_NOTICE("Building [recipe::name]..."))
	addtimer(CALLBACK(src, PROC_REF(finish_build), recipe, site, dir), REMOTE_FOB_BUILD_TIME)

/obj/effect/fob_builder/proc/has_sheets(obj/structure/barricade/recipe)
	var/wire_cost = station.auto_wire && recipe::can_wire ? REMOTE_FOB_WIRE_COST : 0
	if(recipe::stack_type == /obj/item/stack/sheet/plasteel)
		return station.plasteel_remaining >= recipe::stack_amount && station.metal_remaining >= wire_cost
	return station.metal_remaining >= recipe::stack_amount + wire_cost

/obj/effect/fob_builder/proc/finish_build(obj/structure/barricade/recipe, turf/open/site, facing)
	construction_busy = FALSE
	if(!connected())
		return
	if(site != loc || dir != facing || !can_place(site, facing) || !has_sheets(recipe))
		to_chat(builder_user, SPAN_WARNING("Construction cancelled. No materials consumed."))
		return
	var/obj/structure/barricade/barricade = new recipe(site, builder_user)
	if(QDELETED(barricade))
		return
	if(recipe::stack_type == /obj/item/stack/sheet/plasteel)
		station.plasteel_remaining -= recipe::stack_amount
	else
		station.metal_remaining -= recipe::stack_amount
	barricade.setDir(facing)
	if(istype(barricade, /obj/structure/barricade/plasteel))
		var/obj/structure/barricade/plasteel/folding_barricade = barricade
		folding_barricade.open()
	if(station.auto_wire && barricade.can_wire)
		station.metal_remaining -= REMOTE_FOB_WIRE_COST
		barricade.attach_razor_wire()
	else
		barricade.update_icon()
	report_stock()

// A border may belong to either of the two tiles it separates.
/obj/effect/fob_builder/proc/facing_barricade()
	for(var/obj/structure/barricade/barricade in loc)
		if(barricade.dir == dir)
			return barricade
	var/turf/front = get_step(src, dir)
	if(front)
		for(var/obj/structure/barricade/barricade in front)
			if(barricade.dir == reverse_direction(dir))
				return barricade

/obj/effect/fob_builder/proc/can_upgrade(obj/structure/barricade/metal/barricade)
	if(QDELETED(barricade) || !istype(barricade, /obj/structure/barricade/metal))
		to_chat(builder_user, SPAN_WARNING("Select a non-folding metal or plasteel barricade."))
		return FALSE
	var/turf/site = get_turf(barricade)
	if(!site || barricade.loc != site || (site != loc && get_step(site, barricade.dir) != loc) || !reachable_tile(site, for_construction = TRUE))
		to_chat(builder_user, SPAN_WARNING("Move to either side of the barricade within the construction zone."))
		return FALSE
	if(!barricade.anchored || barricade.build_state != BARRICADE_BSTATE_SECURED || barricade.upgraded)
		to_chat(builder_user, SPAN_WARNING("The barricade must be secured and have no existing upgrade."))
		return FALSE
	for(var/obj/effect/xenomorph/acid/acid in site)
		if(acid.acid_t == barricade)
			to_chat(builder_user, SPAN_WARNING("The barricade is melting!"))
			return FALSE
	if(station.metal_remaining < RUCM_BARRICADE_UPGRADE_COST)
		to_chat(builder_user, SPAN_WARNING("The console needs [RUCM_BARRICADE_UPGRADE_COST] metal sheets."))
		return FALSE
	return TRUE

/obj/effect/fob_builder/proc/choose_upgrade(obj/structure/barricade/metal/barricade)
	if(!connected() || construction_busy)
		return
	if(!barricade)
		barricade = facing_barricade()
	if(!can_upgrade(barricade))
		return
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
		barricade,
		options,
		uniqueid = REF(src),
		custom_check = CALLBACK(src, PROC_REF(upgrade_menu_valid), world.time + REMOTE_FOB_MENU_TIMEOUT),
		require_near = FALSE,
	)
	if(QDELETED(src))
		return
	upgrade_target = null
	construction_busy = FALSE
	if(!(choice in options) || !connected() || !can_upgrade(barricade))
		return

	if(!barricade.apply_barricade_upgrade(choice, builder_user))
		return
	station.metal_remaining -= RUCM_BARRICADE_UPGRADE_COST
	report_stock()

/obj/effect/fob_builder/proc/upgrade_menu_valid(deadline)
	if(world.time >= deadline || !connected() || QDELETED(upgrade_target))
		return FALSE
	return can_upgrade(upgrade_target)
