/obj/item/hardpoint/secondary/blackfoot_transport
	name = "Blackfoot transport module"
	desc = "Adds a firing bar at each side door. Drag yourself onto a bar to buckle in and fire outside. Resist to unbuckle."
	icon = 'icons/obj/vehicles/hardpoints/blackfoot.dmi'
	icon_state = "transport-module"
	health = 500
	firing_arc = 120
	activatable = FALSE
	var/list/fittings = list()

/obj/item/hardpoint/secondary/blackfoot_transport/get_hardpoint_image()
	return null

/obj/item/hardpoint/secondary/blackfoot_transport/on_install(obj/vehicle/multitile/blackfoot/aircraft)
	. = ..()
	var/turf/left = get_step(aircraft.back_door, SOUTHWEST)
	var/turf/right = get_step(aircraft.back_door, SOUTHEAST)
	// Side doors are named from the pilot's perspective, facing south.
	fittings += new /obj/structure/blackfoot_bar(left, src, "right")
	fittings += new /obj/structure/blackfoot_bar(right, src, "left")

/obj/item/hardpoint/secondary/blackfoot_transport/can_be_removed(mob/remover)
	var/obj/vehicle/multitile/blackfoot/aircraft = owner
	if(aircraft.interior.get_passengers())
		to_chat(remover, SPAN_WARNING("Empty the cabin before removing the transport module."))
		return FALSE
	return ..()

/obj/item/hardpoint/secondary/blackfoot_transport/on_uninstall(obj/vehicle/multitile/blackfoot/aircraft)
	. = ..()
	QDEL_LIST(fittings)

/obj/structure/blackfoot_bar
	name = "Blackfoot firing bar"
	desc = "Drag yourself onto this safety bar to buckle in and fire your weapon outside. Resist to unbuckle."
	icon = 'icons/obj/vehicles/interiors/blackfoot.dmi'
	icon_state = "bars"
	anchored = TRUE
	density = FALSE
	can_buckle = TRUE
	layer = INTERIOR_DOOR_LAYER + 0.1
	var/obj/item/hardpoint/secondary/blackfoot_transport/module
	var/side

/obj/structure/blackfoot_bar/Initialize(mapload, obj/item/hardpoint/secondary/blackfoot_transport/transport, entrance)
	. = ..()
	module = transport
	side = entrance
	setDir(side == "right" ? WEST : EAST)
	// Align the grip with the side door frame.
	pixel_x = side == "right" ? -9 : 9
	pixel_y = 12

/obj/structure/blackfoot_bar/Destroy()
	module = null
	return ..()

/obj/structure/blackfoot_bar/MouseDrop_T(atom/dropping, mob/user)
	if(dropping == user)
		attack_hand(user)

/obj/structure/blackfoot_bar/attack_hand(mob/user)
	if(buckled_mob == user)
		manual_unbuckle(user)
		return
	buckle_mob(user, user)

/obj/structure/blackfoot_bar/buckle_mob(mob/target, mob/user)
	if(target != user || buckled_mob || !ishuman(user) || !user.client || user.buckled || user.interactee || user.is_mob_incapacitated() || !Adjacent(user) || !isturf(user.loc))
		return
	if(!module?.owner || module.health <= 0)
		return

	// The side door tiles are blocked to normal movement.
	var/turf/origin = user.loc
	user.forceMove(loc)
	. = ..()
	if(user.loc == loc && !user.buckled)
		user.forceMove(origin)

/obj/structure/blackfoot_bar/afterbuckle(mob/user)
	. = ..()
	if(buckled_mob == user)
		user.set_interaction(src)
		return
	if(user.interactee == src)
		user.unset_interaction()
	if(user.loc == loc && !QDELETED(user))
		user.forceMove(get_step(src, REVERSE_DIR(dir)))

/obj/structure/blackfoot_bar/on_set_interaction(mob/user)
	. = ..()
	RegisterSignal(user, list(COMSIG_MOB_DEATH, COMSIG_LIVING_SET_BODY_POSITION, COMSIG_MOVABLE_MOVED, COMSIG_MOB_LOGOUT), TYPE_PROC_REF(/atom/movable, unbuckle))
	user.reset_view(module.owner)
	to_chat(user, SPAN_NOTICE("You can fire through a [module.firing_arc]° arc on your side of the aircraft. Resist to unbuckle."))

/obj/structure/blackfoot_bar/on_unset_interaction(mob/user)
	. = ..()
	UnregisterSignal(user, list(COMSIG_MOB_DEATH, COMSIG_LIVING_SET_BODY_POSITION, COMSIG_MOVABLE_MOVED, COMSIG_MOB_LOGOUT))
	if(user.buckled == src)
		unbuckle()
	var/obj/item/weapon/gun/gun = user.get_active_hand()
	if(istype(gun))
		SEND_SIGNAL(gun, COMSIG_GUN_INTERRUPT_FIRE)
	user.reset_view()

/obj/structure/blackfoot_bar/proc/get_muzzle(mob/user, atom/target)
	var/obj/vehicle/multitile/blackfoot/aircraft = module?.owner
	if(!target || user != buckled_mob || !aircraft || module.health <= 0 || !aircraft.entrances)
		return
	var/list/offset = aircraft.entrances[side]
	var/turf/muzzle = get_offset_target_turf(get_turf(aircraft), offset[1], offset[2])
	if(!muzzle || !get_turf(target))
		return
	var/facing = turn(aircraft.dir, side == "right" ? -90 : 90)
	if(!module.in_firing_arc(target, muzzle, facing))
		to_chat(user, SPAN_WARNING("The target is not within your firing arc!"))
		return
	return muzzle
