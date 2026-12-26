/obj/item/storage/belt/tank/walker
	name = "M103 EXT Pattern Vehicle Ammo Rig"
	desc = "The M103 EXT is limited-edition modernized product , made specially for mech pilots to carry their walker's ammunition."

	storage_slots = 8
	max_w_class = SIZE_LARGE
	max_storage_space = 8
	can_hold = list(/obj/item/ammo_magazine/walker, /obj/item/ammo_magazine/flamer_tank/walker, /obj/item/ammo_magazine/rocket/walker, /obj/item/storage/box/nade_box, /obj/item/fuel_cell/walker_reactor)

// XM52 Belt
/obj/item/storage/belt/gun/magnetic/xm52
	name = "M276 Pattern XM52 Holster Rig"
	desc = "The M276 is the standard load-bearing equipment of the USCM. It consists of a modular belt with various clips. This version is for the XM52 breaching scattergun, allowing easier storage of the weapon. It features pouches for storing two magazines along with extra shells."
	icon = 'code_ru/icons/obj/items/clothing/belts.dmi'
	item_icons = list(
		WEAR_WAIST = 'code_ru/icons/mob/humans/onmob/clothing/belts/belts_by_map/jungle.dmi'
	)
	icon_state = "xm52_holster"
	gun_slot_icon = 'code_ru/icons/obj/items/clothing/belts/holstered_guns.dmi'
	flags_atom = FPRINT
	storage_slots = 8
	max_w_class = 6
	can_hold = list(/obj/item/weapon/gun/rifle/xm52, /obj/item/ammo_magazine/rifle/xm52, /obj/item/ammo_magazine/handful)
	holster_slots = list(
		"1" = list(
			"icon_x" = 10,
			"icon_y" = -1))

	//Keep a track of how many magazines are inside the belt.
	var/magazines = 0
	var/maxmag = 2
	var/obj/item/weapon/gun/rifle/xm52/magneted_xm
	var/magnetic_range = 2

/obj/item/storage/belt/gun/magnetic/xm52/select_gamemode_skin(expected_type, list/override_icon_state, list/override_protection)
	. = ..()
	switch(SSmapping.configs[GROUND_MAP].camouflage_type)
		if("jungle")
			icon = 'code_ru/icons/obj/items/clothing/belts/belts_by_map/jungle.dmi'
			item_icons[WEAR_WAIST] = 'code_ru/icons/mob/humans/onmob/clothing/belts/belts_by_map/jungle.dmi'
		if("classic")
			icon = 'code_ru/icons/obj/items/clothing/belts/belts_by_map/classic.dmi'
			item_icons[WEAR_WAIST] = 'code_ru/icons/mob/humans/onmob/clothing/belts/belts_by_map/classic.dmi'
		if("desert")
			icon = 'code_ru/icons/obj/items/clothing/belts/belts_by_map/desert.dmi'
			item_icons[WEAR_WAIST] = 'code_ru/icons/mob/humans/onmob/clothing/belts/belts_by_map/desert.dmi'
		if("snow")
			icon = 'code_ru/icons/obj/items/clothing/belts/belts_by_map/snow.dmi'
			item_icons[WEAR_WAIST] = 'code_ru/icons/mob/humans/onmob/clothing/belts/belts_by_map/snow.dmi'
		if("urban")
			icon = 'code_ru/icons/obj/items/clothing/belts/belts_by_map/urban.dmi'
			item_icons[WEAR_WAIST] = 'code_ru/icons/mob/humans/onmob/clothing/belts/belts_by_map/urban.dmi'

/obj/item/storage/belt/gun/magnetic/xm52/dump_ammo_to(obj/item/ammo_magazine/ammo_dumping, mob/user, amount_to_dump)
	if(user.action_busy)
		return

	if(ammo_dumping.flags_magazine & AMMUNITION_CANNOT_REMOVE_BULLETS)
		to_chat(user, SPAN_WARNING("You can't remove ammo from \the [ammo_dumping]!"))
		return

	if(ammo_dumping.flags_magazine & AMMUNITION_HANDFUL_BOX)
		var/handfuls = round(ammo_dumping.current_rounds / amount_to_dump, 1) //The number of handfuls, we round up because we still want the last one that isn't full
		if(ammo_dumping.current_rounds != 0)
			if(length(contents) < storage_slots - 1) //this is because it's a gunbelt and the final slot is reserved for the gun
				to_chat(user, SPAN_NOTICE("You start refilling [src] with [ammo_dumping]."))
				if(!do_after(user, 1.5 SECONDS, INTERRUPT_ALL, BUSY_ICON_GENERIC)) return
				for(var/i = 1 to handfuls)
					if(length(contents) < storage_slots - 1)
						var/obj/item/ammo_magazine/handful/new_handful = new /obj/item/ammo_magazine/handful
						var/transferred_handfuls = min(ammo_dumping.current_rounds, amount_to_dump)
						new_handful.generate_handful(ammo_dumping.default_ammo, ammo_dumping.caliber, amount_to_dump, transferred_handfuls, ammo_dumping.gun_type)
						new_handful.icon = 'code_ru/icons/obj/items/weapons/guns/handful.dmi'
						ammo_dumping.current_rounds -= transferred_handfuls
						handle_item_insertion(new_handful, TRUE,user)
						update_icon(-transferred_handfuls)
					else
						break
				playsound(user.loc, "rustle", 15, TRUE, 6)
				ammo_dumping.update_icon()
			else
				to_chat(user, SPAN_WARNING("[src] is full."))

	gun_slot_icon = 'code_ru/icons/obj/items/clothing/belts/holstered_guns.dmi'

/obj/item/storage/belt/gun/magnetic/xm52/can_be_inserted(obj/item/item, mob/user, stop_messages = FALSE)
	. = ..()
	if(magazines >= maxmag && istype(item, /obj/item/ammo_magazine/rifle/xm52))
		if(!stop_messages)
			to_chat(usr, SPAN_WARNING("[src] can't hold any more magazines."))
		return FALSE

/obj/item/storage/belt/gun/magnetic/xm52/handle_item_insertion(obj/item/item, prevent_warning = FALSE, mob/user)
	. = ..()
	if(istype(item, /obj/item/ammo_magazine/rifle/xm52))
		magazines++

/obj/item/storage/belt/gun/magnetic/xm52/remove_from_storage(obj/item/item as obj, atom/new_location)
	. = ..()
	if(istype(item, /obj/item/ammo_magazine/rifle/xm52))
		magazines--

//If a magazine disintegrates due to acid or something else while in the belt, remove it from the count.
/obj/item/storage/belt/gun/magnetic/xm52/on_stored_atom_del(atom/movable/item)
	if(istype(item, /obj/item/ammo_magazine/rifle/xm52))
		magazines--

/obj/item/storage/belt/gun/magnetic/xm52/get_examine_text(mob/user)
	. = ..()
	if(slung_item)
		. += SPAN_HELPFUL("\The [slung_item] is attached to the [retrieval_name].")
	if(slung_item?.loc != src)
		. += SPAN_NOTICE("You can use the [name] in-hand to safely detach [slung_item].")

	else if(!slung_item)
		. += SPAN_HELPFUL("You can insert an item into the [name] to use its [retrieval_name].")

/obj/item/storage/belt/gun/magnetic/xm52/_item_insertion(obj/item/object, prevent_warning = FALSE, mob/user)
	if(!slung_item)
		slung_item = object
		slung_item.AddElement(/datum/element/drop_retrieval/pouch_sling, src)
		if(!prevent_warning && user)
			to_chat(user, SPAN_HELPFUL("You attach the [object] to the [retrieval_name]."))
	..()

/obj/item/storage/belt/gun/magnetic/xm52/attack_self(mob/user)
	if(slung_item)
		to_chat(user, SPAN_NOTICE("You retract the [retrieval_name] from [slung_item]."))
		unsling()
		return
	return ..()

/obj/item/storage/belt/gun/magnetic/xm52/unsling(forced = FALSE, cut = FALSE)
	if(!slung_item)
		return


