GLOBAL_VAR_INIT(remote_fob_closed, FALSE)
// Shared across consoles and operators, independent of the dropship destination.
GLOBAL_VAR(remote_fob_landing_id)

/obj/structure/machinery/computer/remote_fob
	name = "FOB Construction Drone Control"
	desc = "Plan barricades before the first drop. They deploy at the selected landing zone when the first dropship lands. Insert metal or plasteel sheets to restock the console."
	icon = 'code_ru/icons/obj/machines/fob.dmi'
	icon_state = "fob"
	layer = ABOVE_OBJ_LAYER
	dir = WEST
	density = TRUE
	deconstructible = FALSE
	unacidable = TRUE
	explo_proof = TRUE
	req_one_access = list(ACCESS_MARINE_ENGINEERING, ACCESS_MARINE_ENGPREP, ACCESS_MARINE_LEADER)
	var/metal_remaining = REMOTE_FOB_METAL
	var/plasteel_remaining = REMOTE_FOB_PLASTEEL
	var/auto_wire = TRUE
	var/obj/effect/fob_builder/active_builder
	var/list/plans = list()
	var/list/landing_pad = list()
	var/turf/landing_center
	var/landing_id
	var/deployment_started = FALSE

/obj/structure/machinery/computer/remote_fob/Initialize(mapload)
	. = ..()
	if(GLOB.remote_fob_closed)
		metal_remaining = 0
		plasteel_remaining = 0
	else
		RegisterSignal(SSdcs, COMSIG_GLOB_REMOTE_FOB_CLOSED, PROC_REF(close_deployment))
		RegisterSignal(SSdcs, COMSIG_GLOB_MOB_LOGGED_IN, PROC_REF(show_observer_previews))

/obj/structure/machinery/computer/remote_fob/proc/show_observer_previews(datum/source, mob/viewer)
	SIGNAL_HANDLER
	if(!isobserver(viewer) || !viewer.client)
		return
	if(active_builder?.drone_image)
		viewer.client.images |= active_builder.drone_image
	for(var/atom/movable/screen/remote_fob_plan/plan as anything in plans)
		viewer.client.images |= plan.projection

/obj/structure/machinery/computer/remote_fob/Destroy()
	QDEL_NULL(active_builder)
	QDEL_LIST(plans)
	landing_pad = null
	landing_center = null
	return ..()

/obj/structure/machinery/computer/remote_fob/set_broken()
	return

/obj/structure/machinery/computer/remote_fob/update_health(damage)
	return

/obj/structure/machinery/computer/remote_fob/update_icon()
	. = ..()
	overlays.Cut()
	icon_state = (stat & BROKEN) ? "fob_broken" : "fob"
	if(!inoperable() && !GLOB.remote_fob_closed)
		overlays += image(icon, icon_state = active_builder ? "fob_emissive_transfer" : "fob_emissive")

/obj/structure/machinery/computer/remote_fob/get_examine_text(mob/user)
	. = ..()
	if(GLOB.remote_fob_closed)
		. += SPAN_WARNING("Remote construction ended with the first drop.")
	else
		if(GLOB.remote_fob_landing_id)
			. += SPAN_NOTICE("Construction locked to [GLOB.remote_fob_landing_id == DROPSHIP_LZ1 ? "LZ1" : "LZ2"].")
		. += SPAN_NOTICE("Stock: [metal_remaining] metal, [plasteel_remaining] plasteel.")

/obj/structure/machinery/computer/remote_fob/proc/close_deployment()
	SIGNAL_HANDLER
	QDEL_NULL(active_builder)
	eject_stock(use_plasteel = FALSE)
	eject_stock(use_plasteel = TRUE)
	update_icon()

/obj/structure/machinery/computer/remote_fob/proc/eject_stock(use_plasteel)
	var/amount_left = use_plasteel ? plasteel_remaining : metal_remaining
	if(!amount_left)
		return
	var/obj/item/stack/sheet/material = use_plasteel ? /obj/item/stack/sheet/plasteel : /obj/item/stack/sheet/metal
	if(use_plasteel)
		plasteel_remaining = 0
	else
		metal_remaining = 0
	flick("fob_eject", src)
	var/turf/output = get_step(src, dir)
	if(!output || output.density)
		output = get_turf(src)
	while(amount_left > 0)
		var/sheets = min(amount_left, material::max_amount)
		new material(output, sheets)
		amount_left -= sheets

/obj/structure/machinery/computer/remote_fob/proc/can_operate(mob/living/carbon/human/user)
	return ishuman(user) && user.client && isturf(user.loc) && user.Adjacent(src) && !user.is_mob_incapacitated() && !inoperable() && allowed(user) && !GLOB.remote_fob_closed

/obj/structure/machinery/computer/remote_fob/attackby(obj/item/item, mob/living/user, list/mods)
	if(!istype(item, /obj/item/stack/sheet/metal) && !istype(item, /obj/item/stack/sheet/plasteel))
		return ..()
	if(!can_operate(user) || user.get_active_hand() != item)
		return TRUE
	var/obj/item/stack/sheet/stack = item
	var/sheets = stack.amount
	var/use_plasteel = istype(stack, /obj/item/stack/sheet/plasteel)
	if(sheets > 0 && stack.use(sheets))
		if(use_plasteel)
			plasteel_remaining += sheets
		else
			metal_remaining += sheets
		flick("fob_insert", src)
		to_chat(user, SPAN_NOTICE("Stock: [metal_remaining] metal, [plasteel_remaining] plasteel."))
	return TRUE

/obj/structure/machinery/computer/remote_fob/proc/landing_zone_available(landing_id)
	if(GLOB.remote_fob_landing_id && GLOB.remote_fob_landing_id != landing_id)
		return FALSE
	return !SSticker.mode?.active_lz || SSticker.mode.active_lz.linked_lz == landing_id

/obj/structure/machinery/computer/remote_fob/attack_hand(mob/living/carbon/human/user)
	if(..())
		return
	if(GLOB.remote_fob_closed)
		to_chat(user, SPAN_WARNING("Remote construction is unavailable after launch."))
		return
	if(!can_operate(user))
		to_chat(user, SPAN_WARNING("Engineering or squad leader access required."))
		return
	if(active_builder)
		to_chat(user, SPAN_WARNING("This console is already in use."))
		return
	var/list/options = list()
	for(var/obj/docking_port/stationary/marine_dropship/dock in SSshuttle.stationary)
		if(dock.faction != FACTION_MARINE || !(dock.id in list(DROPSHIP_LZ1, DROPSHIP_LZ2)))
			continue
		if(!landing_zone_available(dock.id))
			continue
		var/label = dock.id == DROPSHIP_LZ1 ? "LZ1" : "LZ2"
		options[label] = dock
	if(!length(options))
		to_chat(user, SPAN_WARNING("No landing zone available."))
		return
	var/selection
	if(GLOB.remote_fob_landing_id)
		selection = options[1]
	else
		selection = tgui_input_list(user, "Select a landing zone. This locks all construction drones to that zone for the round.", name, options, timeout = REMOTE_FOB_MENU_TIMEOUT)
	if(!selection || QDELETED(src) || QDELETED(user) || !can_operate(user) || active_builder || user.client.get_eye() != user)
		return
	var/obj/docking_port/stationary/marine_dropship/port = options[selection]
	// A second operator may have selected a zone while this prompt was open.
	if(QDELETED(port) || !landing_zone_available(port.id))
		to_chat(user, SPAN_WARNING("That landing zone is no longer available."))
		return
	var/turf/landing = get_turf(port)
	// Older multi-Z pads place their stationary port in open space above the surface.
	var/project_below = istype(port, /obj/docking_port/stationary/marine_dropship/multiz) && istype(landing, /turf/open_space)
	if(project_below)
		landing = SSmapping.get_turf_below(landing)
	if(!istype(landing, /turf/open) || istype(landing, /turf/open/space) || !is_ground_level(landing.z))
		to_chat(user, SPAN_WARNING("No usable landing surface found."))
		return
	if(!GLOB.remote_fob_landing_id)
		GLOB.remote_fob_landing_id = port.id
	if(!landing_center)
		landing_center = landing
		landing_id = port.id
		for(var/turf/tile as anything in port.return_turfs())
			var/turf/pad = project_below ? SSmapping.get_turf_below(tile) : tile
			if(pad)
				landing_pad[pad] = TRUE
		// Either landing triggers deployment at the originally selected zone.
		for(var/obj/docking_port/stationary/marine_dropship/destination in SSshuttle.stationary)
			if(destination.faction == FACTION_MARINE && (destination.id in list(DROPSHIP_LZ1, DROPSHIP_LZ2)))
				RegisterSignal(destination, COMSIG_SHUTTLE_ARRIVAL, PROC_REF(on_dropship_arrival))
	active_builder = new /obj/effect/fob_builder(landing)
	active_builder.begin_control(user, src)
	update_icon()
