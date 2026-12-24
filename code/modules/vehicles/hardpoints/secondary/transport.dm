/obj/item/hardpoint/secondary/blackfoot_transport
	name = "Blackfoot transport module"
	desc = "Adds a firing bar at each side door. Drag yourself onto a bar to fire your weapon outside. Resist to release it."
	icon = 'icons/obj/vehicles/hardpoints/blackfoot.dmi'
	icon_state = "transport-module"
	health = 500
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
	desc = "Drag yourself onto this safety bar to look and fire outside with your own weapon. Resist to let go."
	icon = 'icons/obj/vehicles/interiors/blackfoot.dmi'
	icon_state = "bars"
	anchored = TRUE
	density = FALSE
	layer = INTERIOR_DOOR_LAYER + 0.1
	var/obj/item/hardpoint/secondary/blackfoot_transport/module
	var/side
	var/mob/living/carbon/human/operator

/obj/structure/blackfoot_bar/Initialize(mapload, obj/item/hardpoint/secondary/blackfoot_transport/transport, entrance)
	. = ..()
	module = transport
	side = entrance
	setDir(side == "right" ? WEST : EAST)
	// Align the grip with the side door frame.
	pixel_x = side == "right" ? -9 : 9
	pixel_y = 8

/obj/structure/blackfoot_bar/Destroy()
	operator?.unset_interaction()
	module = null
	return ..()

/obj/structure/blackfoot_bar/MouseDrop_T(atom/dropping, mob/user)
	if(dropping == user)
		attack_hand(user)

/obj/structure/blackfoot_bar/attack_hand(mob/user)
	if(operator == user)
		user.unset_interaction()
		return
	if(operator || !ishuman(user) || !user.client || user.buckled || user.interactee || user.is_mob_incapacitated() || !Adjacent(user))
		return
	if(!module?.owner || module.health <= 0)
		return
	user.set_interaction(src)

/obj/structure/blackfoot_bar/on_set_interaction(mob/user)
	. = ..()
	operator = user
	ADD_TRAIT(user, TRAIT_IMMOBILIZED, INTERACTION_TRAIT)
	RegisterSignal(user, list(COMSIG_MOB_RESISTED, COMSIG_MOB_DEATH, COMSIG_LIVING_SET_BODY_POSITION, COMSIG_MOVABLE_MOVED, COMSIG_MOB_LOGOUT), PROC_REF(release_bar))
	user.reset_view(module.owner)
	to_chat(user, SPAN_NOTICE("You grip the firing bar. Fire out of your side of the aircraft. Resist to let go."))

/obj/structure/blackfoot_bar/proc/release_bar(mob/user)
	SIGNAL_HANDLER
	user.unset_interaction()

/obj/structure/blackfoot_bar/on_unset_interaction(mob/user)
	. = ..()
	UnregisterSignal(user, list(COMSIG_MOB_RESISTED, COMSIG_MOB_DEATH, COMSIG_LIVING_SET_BODY_POSITION, COMSIG_MOVABLE_MOVED, COMSIG_MOB_LOGOUT))
	REMOVE_TRAIT(user, TRAIT_IMMOBILIZED, INTERACTION_TRAIT)
	var/obj/item/weapon/gun/gun = user.get_active_hand()
	if(istype(gun))
		SEND_SIGNAL(gun, COMSIG_GUN_INTERRUPT_FIRE)
	user.reset_view()
	operator = null

/obj/structure/blackfoot_bar/proc/get_muzzle(mob/user, atom/target)
	var/obj/vehicle/multitile/blackfoot/aircraft = module?.owner
	if(!target || user != operator || !aircraft || module.health <= 0 || !aircraft.entrances)
		return
	var/list/offset = aircraft.entrances[side]
	var/turf/muzzle = get_offset_target_turf(get_turf(aircraft), offset[1], offset[2])
	var/turf/aim = get_turf(target)
	if(!muzzle || !aim)
		return
	// Reject shots across the cabin. The hull center is one tile north of its origin.
	if((aim.x - muzzle.x) * offset[1] + (aim.y - muzzle.y) * (offset[2] - 1) < 0)
		return
	return muzzle
