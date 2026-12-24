// The rear bay takes one cabin module or one door gun.
/obj/item/hardpoint/secondary/blackfoot_pararescue
	name = "Blackfoot pararescue module"
	desc = "Fits the cabin with four center seats, two medical cots and two wall-mounted NanoMeds. Open the rear door in hover mode, then click the cabin hatch to deploy or retract the rappel line."
	icon = 'icons/obj/vehicles/hardpoints/blackfoot.dmi'
	icon_state = "pararescue-module"
	health = 500
	activatable = FALSE
	/// Preserve seat damage and camera links when returning to the standard cabin.
	var/list/stowed_fittings = list()
	var/list/cots = list()
	var/obj/structure/machinery/cm_vending/sorted/medical/wall_med/vehicle/blackfoot/left/left_vendor
	var/obj/structure/machinery/cm_vending/sorted/medical/wall_med/vehicle/blackfoot/right/right_vendor

/obj/item/hardpoint/secondary/blackfoot_pararescue/get_hardpoint_image()
	return null

/obj/item/hardpoint/secondary/blackfoot_pararescue/on_install(obj/vehicle/multitile/blackfoot/aircraft)
	. = ..()
	var/turf/aft_left = get_step(aircraft.back_door, WEST)
	var/turf/aft_right = get_step(aircraft.back_door, EAST)
	var/turf/forward_left = get_step(get_step(aft_left, SOUTH), SOUTH)
	var/turf/forward_right = get_step(get_step(aft_right, SOUTH), SOUTH)
	for(var/turf/aft in list(aft_left, aft_right))
		for(var/obj/structure/bed/chair/vehicle/blackfoot/seat in aft)
			stowed_fittings[seat] = aft
			seat.forceMove(src)
	// Keep the four forward seats at their original spacing around the center aisle.
	for(var/turf/forward in list(forward_left, forward_right))
		for(var/obj/structure/interior_viewport/camera in forward)
			stowed_fittings[camera] = forward
			camera.forceMove(src)

	cots += new /obj/structure/bed/blackfoot/left(aft_left)
	cots += new /obj/structure/bed/blackfoot/right(aft_right)
	if(QDELETED(left_vendor))
		left_vendor = new(forward_left)
	else
		left_vendor.forceMove(forward_left)
	if(QDELETED(right_vendor))
		right_vendor = new(forward_right)
	else
		right_vendor.forceMove(forward_right)
	aircraft.winch = new(get_turf(aircraft.back_door), src)

/obj/item/hardpoint/secondary/blackfoot_pararescue/can_be_removed(mob/remover)
	var/obj/vehicle/multitile/blackfoot/aircraft = owner
	if(aircraft.interior.get_passengers())
		to_chat(remover, SPAN_WARNING("Empty the cabin before removing the pararescue module."))
		return FALSE
	return ..()

/obj/item/hardpoint/secondary/blackfoot_pararescue/on_uninstall(obj/vehicle/multitile/blackfoot/aircraft)
	QDEL_NULL(aircraft.winch)
	QDEL_LIST(cots)
	// Reinstalling the module must not refill either NanoMed.
	if(!QDELETED(left_vendor))
		left_vendor.forceMove(src)
	if(!QDELETED(right_vendor))
		right_vendor.forceMove(src)
	if(aircraft.interior?.ready)
		for(var/obj/structure/fitting in stowed_fittings)
			fitting.forceMove(stowed_fittings[fitting])
	stowed_fittings.Cut()
	return ..()

/obj/item/hardpoint/secondary/blackfoot_pararescue/on_destroy()
	var/obj/vehicle/multitile/blackfoot/aircraft = owner
	aircraft?.winch?.retract()
	return ..()

/obj/structure/bed/blackfoot
	name = "Blackfoot medical cot"
	desc = "A padded evacuation cot. Drag a patient onto it to secure them for transport."
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "medevac-cot-left"
	pixel_y = -29
	buckling_y = -13
	// Keep the patient prone with their head at the north end of the cot.
	buckle_lying = 360
	buildstacktype = null
	unacidable = TRUE
	unslashable = TRUE
	surgery_duration_multiplier = SURGERY_SURFACE_MULT_ADEQUATE

/obj/structure/bed/blackfoot/left
	pixel_x = -8
	buckling_x = 8
	dir = EAST

/obj/structure/bed/blackfoot/right
	icon_state = "medevac-cot-right"
	pixel_x = -24
	buckling_x = -8
	dir = WEST

// Like the original seats, the cots are mounted on dense tiles beside the aisle.
/obj/structure/bed/blackfoot/buckle_mob(mob/patient, mob/user)
	if(!ishuman(patient) || !isturf(patient.loc) || patient.buckled || buckled_mob || !Adjacent(patient) || !Adjacent(user) || user.is_mob_incapacitated())
		return
	var/turf/origin = patient.loc
	patient.forceMove(loc)
	. = ..()
	if(patient.loc == loc && !patient.buckled)
		patient.forceMove(origin)

/obj/structure/bed/blackfoot/attackby(obj/item/item, mob/user)
	if(istype(item, /obj/item/grab))
		var/obj/item/grab/grab = item
		buckle_mob(grab.grabbed_thing, user)
		return TRUE
	return ..()

/obj/structure/bed/blackfoot/afterbuckle(mob/patient)
	. = ..()
	if(!buckled_mob && patient.loc == loc)
		patient.forceMove(get_step(src, dir))

/obj/structure/machinery/cm_vending/sorted/medical/wall_med/vehicle/blackfoot
	name = "Blackfoot NanoMed"
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "medevac-IV-system-left"
	layer = INTERIOR_DOOR_LAYER
	pixel_y = -2
	vend_delay = 0 // The wall units have no vend or deny animation.

/obj/structure/machinery/cm_vending/sorted/medical/wall_med/vehicle/blackfoot/left
	pixel_x = -23
	vend_x_offset = 1

/obj/structure/machinery/cm_vending/sorted/medical/wall_med/vehicle/blackfoot/right
	icon_state = "medevac-IC-system-right"
	pixel_x = -9
	vend_x_offset = -1

// Keep the line down between passengers. The standard CAS rope retracts on a timer.
/obj/effect/rappel_rope/blackfoot/handle_animation()
	flick("rope_deploy", src)

/obj/structure/blackfoot_winch
	name = "Blackfoot pararescue hatch"
	desc = "Click to deploy or retract the line while hovering with the rear door open. Drag yourself onto the deployed hatch or click the rear door to rappel."
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "rappel_hatch_closed"
	anchored = TRUE
	density = FALSE
	layer = BELOW_MOB_LAYER
	pixel_x = -16
	pixel_y = -26
	unacidable = TRUE
	unslashable = TRUE
	explo_proof = TRUE
	var/obj/item/hardpoint/secondary/blackfoot_pararescue/module
	/// The ground rope exists only while the hatch is deployed.
	var/obj/effect/rappel_rope/blackfoot/rope
	var/turf/pending_landing
	var/operating = FALSE

/obj/structure/blackfoot_winch/Initialize(mapload, obj/item/hardpoint/secondary/blackfoot_pararescue/winch_module)
	. = ..()
	module = winch_module

/obj/structure/blackfoot_winch/Destroy()
	retract()
	module = null
	return ..()

/obj/structure/blackfoot_winch/proc/retract()
	// Also cancel a deployment in progress, even if the pilot returns to this spot.
	pending_landing = null
	if(!rope)
		return
	rope.handle_animation_end()
	rope = null
	overlays.Cut()
	icon_state = "rappel_hatch_closed"
	flick("rappel_hatch_closing", src)

/obj/structure/blackfoot_winch/proc/get_landing()
	var/obj/vehicle/multitile/blackfoot/aircraft = module?.owner
	if(!aircraft || module.health <= 0 || !aircraft.can_rappel())
		return
	var/turf/landing = aircraft.surface_below(get_turf(aircraft))
	if(istype(landing, /turf/open) && !landing.density)
		return landing

/obj/structure/blackfoot_winch/attack_hand(mob/user)
	if(operating || !ishuman(user) || user.buckled || user.is_mob_incapacitated() || !Adjacent(user))
		return
	var/retracting = !!rope
	if(!retracting)
		pending_landing = get_landing()
		if(!pending_landing)
			to_chat(user, SPAN_WARNING("Deployment requires a working winch, an open rear door and a steady hover over a clear landing."))
			return

	operating = TRUE
	to_chat(user, SPAN_NOTICE("You begin [retracting ? "retracting" : "deploying"] the rappel line."))
	var/completed = do_after(user, 3 SECONDS, INTERRUPT_ALL, BUSY_ICON_BUILD)
	if(QDELETED(src))
		return
	operating = FALSE
	var/turf/landing = pending_landing
	pending_landing = null
	if(!completed || QDELETED(user) || user.buckled || !Adjacent(user))
		return
	if(retracting)
		retract()
		to_chat(user, SPAN_NOTICE("The rappel line is stowed."))
		return
	if(!landing || landing != get_landing())
		to_chat(user, SPAN_WARNING("Deployment was interrupted."))
		return

	rope = new(landing)
	icon_state = "rappel_hatch_open"
	flick("rappel_hatch_opening", src)
	overlays += image(icon, "hatch_rope")
	to_chat(user, SPAN_NOTICE("Line deployed. Drag yourself onto the hatch or click the rear door to rappel."))

/obj/structure/blackfoot_winch/MouseDrop_T(atom/dropping, mob/user)
	if(dropping == user)
		rappel(user)

/obj/structure/interior_exit/vehicle/blackfoot/back/attack_hand(mob/user)
	var/obj/vehicle/multitile/blackfoot/aircraft = interior.exterior
	if(!aircraft.winch || !aircraft.shadow_holder)
		return ..()
	aircraft.winch.rappel(user)

/obj/structure/blackfoot_winch/proc/rappel(mob/user)
	if(!ishuman(user) || user.buckled || user.is_mob_incapacitated() || !Adjacent(user))
		return
	if(operating)
		to_chat(user, SPAN_WARNING("The winch is in use."))
		return
	var/turf/landing = get_landing()
	if(!landing || QDELETED(rope) || rope.loc != landing)
		retract()
		to_chat(user, SPAN_WARNING("Deploy the line at the pararescue hatch first."))
		return

	operating = TRUE
	flick("rope_inuse", rope)
	playsound(landing, 'sound/items/rappel.ogg', 50, TRUE)
	to_chat(user, SPAN_NOTICE("You clip onto the line and start your descent."))
	var/completed = do_after(user, 2 SECONDS, INTERRUPT_NO_NEEDHAND, BUSY_ICON_GENERIC)
	if(QDELETED(src))
		return
	operating = FALSE
	if(!completed || QDELETED(user) || user.buckled || !Adjacent(user))
		return
	if(QDELETED(rope) || rope.loc != landing || landing != get_landing())
		retract()
		to_chat(user, SPAN_WARNING("The descent was interrupted."))
		return
	var/obj/vehicle/multitile/blackfoot/aircraft = module.owner
	if(aircraft.interior.exit(user, landing))
		user.visible_message(SPAN_NOTICE("[user] rappels down from the Blackfoot."))
