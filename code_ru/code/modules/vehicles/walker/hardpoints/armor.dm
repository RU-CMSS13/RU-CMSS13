/obj/item/hardpoint/walker/armor
	name = "Armor Hardpoint"
	desc = "Primary armor source."

	icon = 'code_ru/icons/obj/vehicles/mech_armor.dmi'

	slot = WALKER_HARDPOIN_ARMOR
	hdpt_layer = HDPT_LAYER_ARMOR

	damage_multiplier = 0.85

	health = 450
	max_health = 450

	weight = 2.5

/obj/item/hardpoint/walker/armor/paladin
	name = "Paladin Armor"
	desc = "Protects the vehicle from large incoming explosive projectiles."

	icon_state = "paladin_armor"
	disp_icon_state = "paladin_armor"

	type_multipliers = list(
		"all" = 0.8,
		"explosive" = 0.6,
	)

/obj/item/hardpoint/walker/armor/concussive
	name = "Concussive Armor"
	desc = "Protects the vehicle from high-impact weapons."

	icon_state = "concussive_armor"
	disp_icon_state = "concussive_armor"

	type_multipliers = list(
		"all" = 0.8,
		"blunt" = 0.6,
	)

/obj/item/hardpoint/walker/armor/caustic
	name = "Caustic Armor"
	desc = "Protects vehicles from most types of acid."

	icon_state = "caustic_armor"
	disp_icon_state = "caustic_armor"

	type_multipliers = list(
		"all" = 0.8,
		"acid" = 0.6,
	)

/obj/item/hardpoint/walker/armor/fire
	name = "Fire Fighter Armor"
	desc = "Protects vehicles from fire."

	icon_state = "fire_armor"
	disp_icon_state = "fire_armor"

	type_multipliers = list(
		"all" = 0.8,
	)

	// The shared buff code divides by each multiplier on removal.
	var/previous_fire_multiplier

/obj/item/hardpoint/walker/armor/fire/apply_buff(obj/vehicle/walker/vessel)
	if(!health || buff_applied)
		return
	previous_fire_multiplier = vessel.dmg_multipliers["fire"]
	vessel.dmg_multipliers["fire"] = 0
	return ..()

/obj/item/hardpoint/walker/armor/fire/remove_buff(obj/vehicle/walker/vessel)
	if(!buff_applied)
		return
	vessel.dmg_multipliers["fire"] = previous_fire_multiplier
	return ..()

/obj/item/hardpoint/walker/armor/ballistic
	name = "Ballistic Armor"
	desc = "Protects the vehicle from high-penetration weapons."

	icon_state = "ballistic_armor"
	disp_icon_state = "ballistic_armor"

	type_multipliers = list(
		"all" = 0.8,
		"bullet" = 0.6,
		"slash" = 0.65,
	)
