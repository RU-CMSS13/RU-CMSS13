/datum/supply_packs/nvg
	name = "Night Vision helmet lense Crate (x3)"
	contains = list(
		/obj/item/device/helmet_visor/night_vision,
		/obj/item/device/helmet_visor/night_vision,
		/obj/item/device/helmet_visor/night_vision,
	)
	cost = 60
	containertype = /obj/structure/closet/crate/supply
	containername = "Night Vision helmet lense Crate"
	group = "Gear"

// Walker Logistics makes these packs available to Requisitions on first purchase.
/datum/supply_packs/cw13
	buyable = FALSE
	group = "Vehicle Equipment"
	containertype = /obj/structure/closet/crate/supply

/datum/supply_packs/cw13/left_arm
	name = "CW13 left arm"
	contains = list(/obj/item/hardpoint/walker/hand/left)
	cost = 10
	containername = "CW13 left arm crate"

/datum/supply_packs/cw13/right_arm
	name = "CW13 right arm"
	contains = list(/obj/item/hardpoint/walker/hand/right)
	cost = 10
	containername = "CW13 right arm crate"

/datum/supply_packs/cw13/left_leg
	name = "CW13 left leg"
	contains = list(/obj/item/hardpoint/walker/leg/left)
	cost = 10
	containername = "CW13 left leg crate"

/datum/supply_packs/cw13/right_leg
	name = "CW13 right leg"
	contains = list(/obj/item/hardpoint/walker/leg/right)
	cost = 10
	containername = "CW13 right leg crate"

/datum/supply_packs/cw13/cockpit_glass
	name = "CW13 cockpit glass"
	contains = list(/obj/item/hardpoint/walker/head)
	cost = 8
	containername = "CW13 cockpit glass crate"

/datum/supply_packs/cw13/reactor
	name = "CW13 standard reactor"
	contains = list(/obj/item/hardpoint/walker/reactor)
	cost = 20
	containername = "CW13 standard reactor crate"

/datum/supply_packs/cw13/paladin_armor
	name = "CW13 Paladin armor"
	contains = list(/obj/item/hardpoint/walker/armor/paladin)
	cost = 25
	containername = "CW13 Paladin armor crate"

/datum/supply_packs/cw13/concussive_armor
	name = "CW13 Concussive armor"
	contains = list(/obj/item/hardpoint/walker/armor/concussive)
	cost = 25
	containername = "CW13 Concussive armor crate"

/datum/supply_packs/cw13/caustic_armor
	name = "CW13 Caustic armor"
	contains = list(/obj/item/hardpoint/walker/armor/caustic)
	cost = 25
	containername = "CW13 Caustic armor crate"

/datum/supply_packs/cw13/fire_armor
	name = "CW13 Fire Fighter armor"
	contains = list(/obj/item/hardpoint/walker/armor/fire)
	cost = 25
	containername = "CW13 Fire Fighter armor crate"

/datum/supply_packs/cw13/ballistic_armor
	name = "CW13 Ballistic armor"
	contains = list(/obj/item/hardpoint/walker/armor/ballistic)
	cost = 25
	containername = "CW13 Ballistic armor crate"

/datum/supply_packs/cw13/field_kit
	name = "CW13 field repair kit (2 arms, 2 legs, cockpit glass)"
	contains = list(
		/obj/item/hardpoint/walker/hand/left,
		/obj/item/hardpoint/walker/hand/right,
		/obj/item/hardpoint/walker/leg/left,
		/obj/item/hardpoint/walker/leg/right,
		/obj/item/hardpoint/walker/head,
	)
	cost = 40
	containername = "CW13 field repair crate"

// Supply pack datums are shared between factions. Walker Logistics is USCM-only.
/obj/structure/machinery/computer/supply/upp/is_buyable(datum/supply_packs/supply_pack)
	if(istype(supply_pack, /datum/supply_packs/cw13))
		return FALSE
	return ..()

/obj/structure/machinery/computer/supply/asrs/upp/is_buyable(datum/supply_packs/supply_pack)
	if(istype(supply_pack, /datum/supply_packs/cw13))
		return FALSE
	return ..()
