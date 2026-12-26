/datum/tech/droppod/item/engi_czsp
	name = "Combat Technician Combat Zone Support Package"
	desc = "Engineers receive a deployable defense package; riflemen receive a portable barricade."
	icon_state = "engi_kit"
	droppod_name = "Engineer CZSP"
	flags = TREE_FLAG_MARINE
	required_points = 6
	tier = /datum/tier/one/additional

/datum/tech/droppod/item/engi_czsp/get_options(mob/living/carbon/human/user)
	. = ..()
	if(!user || skillcheck(user, SKILL_ENGINEER, SKILL_ENGINEER_ENGI))
		.["21S Tesla Coil"] = /obj/item/storage/box/combat_zone_engi_package/tesla
		.["UA 42-F Sentry Flamer"] = /obj/item/storage/box/combat_zone_engi_package/flamer
		.["UA 571-C Sentry Gun"] = /obj/item/storage/box/combat_zone_engi_package
	if(!user || user.job == JOB_SQUAD_MARINE)
		.["Portable Composite Barricade"] = /obj/item/stack/folding_barricade

/obj/item/storage/box/combat_zone_engi_package
	name = "engineer sentry gun CZSP"
	icon = 'icons/obj/items/storage/kits.dmi'
	icon_state = "cryo_defense_kit"
	storage_slots = 4
	var/defense_type = /obj/item/defenses/handheld/sentry

/obj/item/storage/box/combat_zone_engi_package/Initialize(mapload, ...)
	. = ..()
	new defense_type(src)
	new /obj/item/engi_upgrade_kit(src)
	new /obj/item/weapon/gun/smg/nailgun/compact(src)
	new /obj/item/ammo_magazine/smg/nailgun(src)

/obj/item/storage/box/combat_zone_engi_package/flamer
	name = "engineer sentry flamer CZSP"
	defense_type = /obj/item/defenses/handheld/sentry/flamer

/obj/item/storage/box/combat_zone_engi_package/tesla
	name = "engineer tesla CZSP"
	defense_type = /obj/item/defenses/handheld/tesla_coil

/datum/tech/droppod/item/medic_czsp
	name = "Squad Medic Combat Zone Support Package"
	desc = "Medics receive advanced medical equipment; other marines can collect basic medical supplies."
	icon_state = "medic_qol"
	droppod_name = "Medic CZSP"
	flags = TREE_FLAG_MARINE
	required_points = 6
	tier = /datum/tier/one/additional

/datum/tech/droppod/item/medic_czsp/get_options(mob/living/carbon/human/user)
	. = ..()
	if(!user || skillcheck(user, SKILL_MEDICAL, SKILL_MEDICAL_MEDIC))
		.["Medical CZSP"] = /obj/item/storage/box/combat_zone_support_package
	else
		.["Bruise Pack"] = /obj/item/stack/medical/bruise_pack
		.["Ointment"] = /obj/item/stack/medical/ointment

/obj/item/storage/box/combat_zone_support_package
	name = "medical CZSP"
	icon = 'icons/obj/items/storage/kits.dmi'
	icon_state = "medicbox"
	storage_slots = 8

/obj/item/storage/box/combat_zone_support_package/Initialize(mapload, ...)
	. = ..()
	new /obj/item/stack/medical/advanced/bruise_pack/upgraded(src)
	new /obj/item/stack/medical/advanced/bruise_pack/upgraded(src)
	new /obj/item/stack/medical/advanced/ointment/upgraded(src)
	new /obj/item/stack/medical/advanced/ointment/upgraded(src)
	new /obj/item/device/defibrillator/upgraded(src)
	new /obj/item/stack/medical/splint/nano(src)
	new /obj/item/weapon/gun/pill(src)
	new /obj/item/tool/crew_monitor(src)

/datum/tech/droppod/item/modular_armor_upgrade
	name = "Modular Armor Upgrade Kits"
	desc = "Marines gain access to protective plates for their uniforms."
	icon_state = "combat_plates"
	droppod_name = "Armor Plates"
	flags = TREE_FLAG_MARINE
	required_points = 5
	tier = /datum/tier/one/additional

/datum/tech/droppod/item/modular_armor_upgrade/get_options(mob/living/carbon/human/user)
	. = ..()
	.["Ceramic Plate"] = /obj/item/clothing/accessory/health/ceramic_plate
	.["Metal Plate"] = /obj/item/clothing/accessory/health

/datum/tech/droppod/item/enhanced_antibiologicals
	name = "Enhanced Antibiologicals"
	desc = "Marines gain access to limited-use ammunition conversion kits."
	icon_state = "ammo"
	droppod_name = "Ammo Kits"
	flags = TREE_FLAG_MARINE
	required_points = 10
	tier = /datum/tier/two/additional

/datum/tech/droppod/item/enhanced_antibiologicals/get_options(mob/living/carbon/human/user)
	. = ..()
	.["Incendiary Buckshot Kit"] = /obj/item/storage/box/shotgun/buckshot
	.["Incendiary Slug Kit"] = /obj/item/storage/box/shotgun/slug
	.["Incendiary Ammo Kit"] = /obj/item/ammo_kit/incendiary
	.["Toxin Ammo Kit"] = /obj/item/ammo_kit/toxin

/datum/tech/repeatable/tank_points
	name = "Tank Budget Increase"
	desc = "Distributes resources to the tank fabricator."
	icon_state = "budget_ds"
	announce_message = "Additional tank part fabricator points have been authorised for this operation."
	flags = TREE_FLAG_MARINE
	required_points = 15
	increase_per_purchase = 1
	tier = /datum/tier/two/additional
	var/points_to_give = 1000

/datum/tech/repeatable/tank_points/on_unlock(mob/user)
	. = ..()
	GLOB.supply_controller.tank_points += points_to_give

/datum/tech/droppod/item/combat_implants
	name = "Combat Implants"
	desc = "Marines gain access to two combat implants."
	icon_state = "implants"
	droppod_name = "Implants"
	flags = TREE_FLAG_MARINE
	required_points = 25
	tier = /datum/tier/three/additional
	options_to_give = 2

/datum/tech/droppod/item/combat_implants/get_options(mob/living/carbon/human/user)
	. = ..()
	.["Rejuvenation Implant"] = /obj/item/device/implanter/rejuv
	.["Agility Implant"] = /obj/item/device/implanter/agility
	.["Subdermal Armor"] = /obj/item/device/implanter/subdermal_armor
	.["Bone Hardening"] = /obj/item/device/implanter/bone_hardening

/obj/item/device/implanter/bone_hardening
	name = "bone hardening implant"
	desc = "An implant which reduces the chance of bone fractures."
	implant_type = /obj/item/device/internal_implant/bone_hardening
	implant_string = "a dull ache in your joints."

/obj/item/device/internal_implant/bone_hardening
	var/bone_break_mult = 0.25

/obj/item/device/internal_implant/bone_hardening/on_implanted(mob/living/user)
	. = ..()
	RegisterSignal(user, COMSIG_HUMAN_BONEBREAK_PROBABILITY, PROC_REF(handle_bonebreak))

/obj/item/device/internal_implant/bone_hardening/proc/handle_bonebreak(mob/living/user, list/bonedata)
	SIGNAL_HANDLER
	bonedata["bonebreak_probability"] *= bone_break_mult

/datum/tech/droppod/item/experimentals
	name = "Combat Experimentals"
	desc = "Marines gain access to experimental equipment and stimulants."
	icon_state = "stimulants"
	droppod_name = "Experimentals"
	flags = TREE_FLAG_MARINE
	required_points = 20
	tier = /datum/tier/three/additional
	options_to_give = 2

/datum/tech/droppod/item/experimentals/get_options(mob/living/carbon/human/user)
	. = ..()
	if(!user || skillcheck(user, SKILL_MEDICAL, SKILL_MEDICAL_MEDIC))
		.["Incision Management System"] = /obj/item/tool/surgery/scalpel/manager
	if(!user || skillcheck(user, SKILL_ENGINEER, SKILL_ENGINEER_ENGI))
		.["Breaching Hammer"] = /obj/item/weapon/twohanded/breacher
	.["Experimental Hoverpack"] = /obj/item/hoverpack
	.["Speed Stimulant"] = /obj/item/reagent_container/hypospray/autoinjector/stimulant/speed_stimulant
	.["Brain Stimulant"] = /obj/item/reagent_container/hypospray/autoinjector/stimulant/brain_stimulant

/datum/tech/droppod/item/barrel
	name = "Upgraded Barrel Charger Modification"
	desc = "Unlock an upgraded barrel charger for compatible marine weapons."
	icon_state = "weapon"
	droppod_name = "UBC Modification"
	flags = TREE_FLAG_MARINE
	required_points = 10
	tier = /datum/tier/one

/datum/tech/droppod/item/barrel/get_options(mob/living/carbon/human/user)
	. = ..()
	.["Upgraded Barrel Charger"] = /obj/item/attachable/heavy_barrel/upgraded

/obj/item/attachable/heavy_barrel/upgraded
	name = "upgraded barrel charger"
	icon = 'code_ru/icons/obj/items/weapons/guns/attachments/upgraded_barrel.dmi'
	desc = "An upgraded barrel extender that increases damage at the cost of accuracy and fire rate."

/obj/item/attachable/heavy_barrel/upgraded/New()
	. = ..()
	delay_mod = FIRE_DELAY_TIER_LMG

/obj/item/attachable/heavy_barrel/upgraded/can_be_attached_to_gun(mob/user, obj/item/weapon/gun/gun)
	if(gun.attachable_allowed && !(/obj/item/attachable/heavy_barrel in gun.attachable_allowed))
		to_chat(user, SPAN_WARNING("[src] doesn't fit on [gun]!"))
		return FALSE
	return TRUE

/obj/item/attachable/heavy_barrel/upgraded/get_barrel_damage_modifier(obj/item/weapon/gun/gun)
	return gun.gun_category == GUN_CATEGORY_SHOTGUN ? BULLET_DAMAGE_MULT_TIER_2 : BULLET_DAMAGE_MULT_TIER_8
