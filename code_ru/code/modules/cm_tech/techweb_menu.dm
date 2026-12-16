/datum/techtree
	/// Cached sprites sent only with the static part of the technology menu.
	var/list/techweb_icons

/datum/techtree/proc/can_view_techweb(mob/user)
	if(!user?.client || (GLOB.perf_flags & PERF_TOGGLE_TECHWEBS))
		return FALSE
	if(isobserver(user) || check_rights_for(user.client, R_DEBUG))
		return TRUE
	return user.mind && user.stat != DEAD && has_access(user, TREE_ACCESS_VIEW)

/datum/techtree/proc/can_modify_techweb(mob/user)
	return can_view_techweb(user) && isliving(user) && user.mind && user.stat == CONSCIOUS && user.shared_ui_interaction(src) == UI_INTERACTIVE && SSticker.IsRoundInProgress() && has_access(user, TREE_ACCESS_MODIFY)

/datum/techtree/tgui_interact(mob/user, datum/tgui/ui)
	if(!can_view_techweb(user))
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Techweb", name)
		ui.open()
		ui.set_autoupdate(TRUE)

/datum/techtree/ui_static_data(mob/user)
	if(!can_view_techweb(user))
		return list()
	if(!techweb_icons)
		techweb_icons = list()
		for(var/tech_type in techs_by_type)
			var/datum/tech/technology = techs_by_type[tech_type]
			if(icon_exists(technology.icon, technology.icon_state, FALSE))
				techweb_icons[REF(technology)] = icon2base64(icon(technology.icon, technology.icon_state, frame = 1))
			else
				techweb_icons[REF(technology)] = icon2base64(icon('icons/effects/techtree/tech.dmi', "unknown", frame = 1))
	return list("icons" = techweb_icons)

/datum/techtree/ui_data(mob/user)
	if(!can_view_techweb(user))
		return list()
	var/list/technologies = list()
	for(var/tech_type in techs_by_type)
		var/datum/tech/technology = techs_by_type[tech_type]
		var/list/entry = technology.ui_data(user)
		var/list/details = technology.ui_static_data(user)
		// Keep metadata and state in one entry so a partial update cannot hide a node.
		entry -= "total_points"
		entry["id"] = REF(technology)
		entry["name"] = technology.name
		entry["desc"] = technology.desc
		entry["stats"] = details["stats"]
		entry["tier"] = technology.tier.tier
		entry["repeatable"] = !!(technology.tech_flags & TECH_FLAG_MULTIUSE)
		entry["transition"] = technology.is_tier_changer
		entry["cooldown"] = 0
		entry["active_remaining"] = 0
		if(istype(technology, /datum/tech/transitory))
			var/datum/tech/transitory/transition = technology
			var/datum/tier/next_tier = tree_tiers[transition.next]
			entry["tier"] = next_tier.tier
		else if(istype(technology, /datum/tech/repeatable))
			var/datum/tech/repeatable/repeatable = technology
			entry["cooldown"] = max(0, CEILING((repeatable.next_purchase - world.time) / (1 SECONDS), 1))
		else if(istype(technology, /datum/tech/xeno/powerup))
			var/datum/tech/xeno/powerup/powerup = technology
			entry["cooldown"] = max(0, CEILING((powerup.next_purchase - world.time) / (1 SECONDS), 1))
			if(powerup.active_until)
				// Keep the action blocked until the effect-ending callback actually runs.
				entry["active_remaining"] = max(1, CEILING((powerup.active_until - world.time) / (1 SECONDS), 1))
		technologies += list(entry)
	return list(
		"is_xeno" = !!(flags & TREE_FLAG_XENO),
		"points" = points,
		"total_points" = total_points,
		"current_tier" = tier.tier,
		"can_modify" = can_modify_techweb(user),
		"technologies" = technologies,
	)

/datum/techtree/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(ui.user != usr || !can_modify_techweb(usr) || !islist(params) || !istext(params["id"]))
		return FALSE
	// Resolve only a technology belonging to this tree. Never trust a client-provided typepath.
	var/datum/tech/technology
	for(var/tech_type in techs_by_type)
		var/datum/tech/candidate = techs_by_type[tech_type]
		if(REF(candidate) == params["id"])
			technology = candidate
			break
	if(!technology || technology.holder != src)
		return FALSE
	switch(action)
		if("purchase")
			// A repeatable technology may have changed price since confirmation.
			if(!isnum(params["cost"]) || params["cost"] != technology.required_points)
				to_chat(usr, SPAN_WARNING("The technology price has changed. Please confirm the new price."))
				return TRUE
			purchase_node(usr, technology)
			return TRUE
		if("toggle_weeds", "set_weed_reduction")
			if(istype(technology, /datum/tech/xeno/weed_damage_reduction) && technology.unlocked)
				return technology.ui_act(action, params, ui, state)
	return FALSE
