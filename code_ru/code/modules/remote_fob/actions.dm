/datum/action/remote_fob
	icon_file = 'icons/obj/structures/barricades.dmi'
	var/obj/structure/barricade/recipe

/datum/action/remote_fob/New(Target, override_icon_state)
	if(type == /datum/action/remote_fob/upgrade)
		name = "[name] ([RUCM_BARRICADE_UPGRADE_COST] metal)"
	else if(type == /datum/action/remote_fob/wire)
		name = "[name] (+[REMOTE_FOB_WIRE_COST] metal)"
	..()

/datum/action/remote_fob/action_activate()
	. = ..()
	var/obj/effect/fob_builder/drone = target
	if(!istype(drone) || owner != drone.builder_user || !drone.connected())
		return
	if(istype(src, /datum/action/remote_fob/disconnect))
		qdel(drone)
		return
	if(drone.construction_busy)
		return
	if(recipe)
		drone.start_build(recipe)
		return
	switch(type)
		if(/datum/action/remote_fob/move_plan)
			drone.move_plan()
			return
		if(/datum/action/remote_fob/remove_plan)
			drone.remove_plan()
			return
		if(/datum/action/remote_fob/upgrade)
			INVOKE_ASYNC(drone, TYPE_PROC_REF(/obj/effect/fob_builder, choose_upgrade))
			return
		if(/datum/action/remote_fob/wire)
			drone.station.auto_wire = !drone.station.auto_wire
		if(/datum/action/remote_fob/eject_metal)
			drone.station.eject_stock(use_plasteel = FALSE)
		if(/datum/action/remote_fob/eject_plasteel)
			drone.station.eject_stock(use_plasteel = TRUE)
	drone.report_stock()

/datum/action/remote_fob/metal
	name = "Plan metal barricade (4 metal)"
	action_icon_state = "metal_0"
	recipe = /obj/structure/barricade/metal

/datum/action/remote_fob/folding_metal
	name = "Plan folding metal barricade (6 metal)"
	action_icon_state = "folding_metal_0"
	recipe = /obj/structure/barricade/plasteel/metal

/datum/action/remote_fob/plasteel
	name = "Plan plasteel barricade (6 plasteel)"
	action_icon_state = "new_plasteel_0"
	recipe = /obj/structure/barricade/metal/plasteel

/datum/action/remote_fob/folding_plasteel
	name = "Plan folding plasteel barricade (8 plasteel)"
	action_icon_state = "plasteel_0"
	recipe = /obj/structure/barricade/plasteel

/datum/action/remote_fob/upgrade
	name = "Upgrade facing barricade"
	action_icon_state = "brute_obj"

/datum/action/remote_fob/wire
	name = "Toggle automatic razor wire"
	icon_file = 'icons/obj/items/marine-items.dmi'
	action_icon_state = "barbed_wire"

/datum/action/remote_fob/eject_metal
	name = "Eject remaining metal at console"
	icon_file = 'icons/obj/items/stacks.dmi'
	action_icon_state = "sheet-metal"

/datum/action/remote_fob/eject_plasteel
	name = "Eject remaining plasteel at console"
	icon_file = 'icons/obj/items/stacks.dmi'
	action_icon_state = "sheet-plasteel"

/datum/action/remote_fob/move_plan
	name = "Move facing plan (press again to place)"
	icon_file = 'icons/mob/hud/actions.dmi'
	action_icon_state = "order_move"

/datum/action/remote_fob/remove_plan
	name = "Remove facing plan and refund materials"
	icon_file = 'icons/mob/hud/actions.dmi'
	action_icon_state = "cancel_view"

/datum/action/remote_fob/disconnect
	name = "Disconnect construction drone"
	icon_file = 'icons/mob/hud/actions.dmi'
	action_icon_state = "hologram_exit"
