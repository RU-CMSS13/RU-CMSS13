GLOBAL_LIST_EMPTY_TYPED(unlocked_droppod_techs, /datum/tech/droppod)

/datum/tech/droppod
	name = "Droppod Tech"
	var/droppod_name = "Tech"
	/// Each eligible marine can collect this technology once, from a vendor or a pod.
	var/list/already_accessed = list()

/datum/tech/droppod/on_unlock(mob/user)
	. = ..()
	if(!.)
		return FALSE
	GLOB.unlocked_droppod_techs += src
	for(var/atom/radio_pack in GLOB.radio_packs)
		playsound(get_turf(radio_pack), 'sound/effects/tech_notification.ogg', 75, TRUE, sound_range = 1)

/datum/tech/droppod/ui_static_data(mob/user)
	. = ..()
	.["stats"] += list(list(
		"content" = "Available from techpod vendors and field droppods",
		"color" = "grey",
		"icon" = "shipping-fast"
	))

/datum/tech/droppod/proc/can_access(mob/living/carbon/human/user, atom/source)
	if(QDELETED(user) || !ishuman(user) || user.is_mob_incapacitated() || user.faction != FACTION_MARINE)
		return FALSE
	if(!unlocked || !(src in GLOB.unlocked_droppod_techs) || (user in already_accessed))
		return FALSE
	if(!source)
		return TRUE
	if(QDELETED(source) || !user.Adjacent(source))
		return FALSE
	if(istype(source, /obj/structure/droppod/tech))
		var/obj/structure/droppod/tech/pod = source
		return pod.attached_tech == src && (pod.droppod_flags & DROPPOD_OPEN)
	if(istype(source, /obj/structure/techpod_vendor))
		var/obj/structure/techpod_vendor/vendor = source
		var/area/vendor_area = get_area(vendor)
		return vendor.get_access_permission(user) && vendor_area && (!vendor_area.requires_power || vendor_area.unlimited_power || vendor_area.power_equip)
	return FALSE

/datum/tech/droppod/proc/mark_accessed(mob/living/carbon/human/user)
	already_accessed += user
	RegisterSignal(user, COMSIG_PARENT_QDELETING, PROC_REF(cleanup_mob))

/datum/tech/droppod/proc/cleanup_mob(mob/living/carbon/human/user)
	SIGNAL_HANDLER
	already_accessed -= user

/datum/tech/droppod/proc/on_pod_access(mob/living/carbon/human/user, atom/source)
	return FALSE

/datum/tech/droppod/item
	var/droppod_input_message = "Choose an item to retrieve."
	var/options_to_give = 1

/datum/tech/droppod/item/proc/get_options(mob/living/carbon/human/user)
	return list()

/datum/tech/droppod/item/ui_static_data(mob/user)
	. = ..()
	var/list/options = get_options()
	for(var/option in options)
		.["stats"] += list(list(
			"content" = "Item: [option]",
			"color" = "green",
			"icon" = "arrow-alt-circle-right"
		))

/datum/tech/droppod/item/on_pod_access(mob/living/carbon/human/user, atom/source)
	if(!can_access(user, source))
		return FALSE
	var/list/options = get_options(user)
	if(!length(options))
		return FALSE
	var/list/selected_items = list()
	for(var/index in 1 to min(length(options), options_to_give))
		var/selection = options[1]
		if(length(options) > 1)
			selection = tgui_input_list(user, droppod_input_message, name, options)
		if(!selection || !(selection in options) || !can_access(user, source))
			return FALSE
		selected_items += options[selection]
		options -= selection
	if(!can_access(user, source))
		return FALSE
	var/list/current_options = get_options(user)
	for(var/item_type in selected_items)
		var/allowed = FALSE
		for(var/option in current_options)
			if(current_options[option] == item_type)
				allowed = TRUE
				break
		if(!allowed)
			return FALSE
	mark_accessed(user)
	for(var/item_type in selected_items)
		var/obj/item/reward = new item_type(get_turf(user))
		user.put_in_any_hand_if_possible(reward)
	return TRUE
