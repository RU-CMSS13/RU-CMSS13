GLOBAL_DATUM_INIT(xeno_spawn_state, /datum/ui_state/xeno_spawn, new)

/datum/ui_state/xeno_spawn/can_use_topic(src_object, mob/user)
	if(check_client_rights(user.client, XENO_AI_PANEL_RIGHTS, FALSE) && user.client.xeno_ai_panel == src_object)
		return UI_INTERACTIVE
	return UI_CLOSE

/client/var/datum/xeno_ai_spawner_menu/xeno_ai_panel

/client/proc/open_xeno_ai_spawner_panel()
	set name = "Xeno AI Spawner"
	set category = "Admin.Panels"
	if(!check_client_rights(src, XENO_AI_PANEL_RIGHTS))
		return
	if(!xeno_ai_panel)
		xeno_ai_panel = new
	xeno_ai_panel.tgui_interact(mob)

/datum/xeno_ai_spawner_menu
	/// Associated list organized by category = list of caste names
	var/static/list/castes_by_category

	/// Associated list organized by caste name = category
	var/static/list/category_by_caste

	/// List of assoc lists that hold "id", "name" and "color" of every hive
	var/static/list/hive_ui_data

	/// Orders accepted by the server.
	var/static/list/behavior_types

	/// Holds what type of click intercept we are using
	var/current_click_intercept_action

	/// The category of castes shown in the spawn section
	var/category = XENO_SPAWNER_CATEGORY_XENOMORPH

	/// If a click spawns the selected xeno or the whole squad
	var/mode = XENO_SPAWNER_MODE_SINGLE

	/// The hive selected to be spawned for each category, organized as category = hive
	var/list/selected_hives

	/// If the spawned xeno is an AI
	var/spawn_ai = TRUE

	/// The xeno selected to be spawned in single mode
	var/selected_caste = XENO_CASTE_DRONE

	/// The amount of xenos to spawn in single mode
	var/spawn_count = 1

	/// The xenos to spawn in squad mode, organized as caste name = amount
	var/list/squad

	/// How far from the clicked turf the squad is spread
	var/squad_radius = XENO_SPAWNER_DEFAULT_SQUAD_RADIUS

	var/next_click_time = 0

	/// The current behavior to add when clicking with the behavior click intercept on
	var/selected_behavior = XENO_SPAWNER_DEFAULT_BEHAVIOR

/datum/xeno_ai_spawner_menu/New()
	. = ..()

	squad = list()
	selected_hives = XENO_SPAWNER_DEFAULT_HIVES
	if(castes_by_category)
		return

	castes_by_category = XENO_SPAWNER_CASTES
	behavior_types = XENO_SPAWNER_BEHAVIORS

	category_by_caste = list()
	for(var/caste_category in castes_by_category)
		for(var/caste in castes_by_category[caste_category])
			category_by_caste[caste] = caste_category

	hive_ui_data = list()
	for(var/hivenumber in ALL_XENO_HIVES)
		var/datum/hive_status/hive = GLOB.hive_datum[hivenumber]
		if(!hive)
			continue
		hive_ui_data += list(list(
			"id" = hivenumber,
			"name" = hive.name,
			"color" = hive.ui_color,
		))

/datum/xeno_ai_spawner_menu/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "XenoAISpawner", "Xeno Spawner")
		ui.open()

	var/client/user_client = user?.client
	if(!user_client)
		return

	GLOB.pve_xeno_viewers |= user_client
	for(var/datum/pve_xeno_order/order as anything in GLOB.pve_xeno_orders)
		user_client.images |= order.marker

/datum/xeno_ai_spawner_menu/ui_state(mob/user)
	return GLOB.xeno_spawn_state

/datum/xeno_ai_spawner_menu/ui_close(mob/user)
	. = ..()
	release_click_intercept(user)
	if(user?.client)
		GLOB.pve_xeno_viewers -= user.client
		for(var/datum/pve_xeno_order/order as anything in GLOB.pve_xeno_orders)
			user.client.images -= order.marker

/datum/xeno_ai_spawner_menu/ui_static_data(mob/user)
	var/list/data = list()

	data["categories"] = list()
	for(var/caste_category in castes_by_category)
		data["categories"] += list(list(
			"name" = caste_category,
			"castes" = castes_by_category[caste_category],
		))

	data["hives"] = hive_ui_data
	data["behaviors"] = list()
	for(var/behavior in behavior_types)
		data["behaviors"] += behavior
	data["max_active_bots"] = SSxeno_ai.max_active_bots
	data["max_count"] = XENO_SPAWNER_MAX_COUNT
	data["max_squad_size"] = XENO_SPAWNER_MAX_SQUAD_SIZE
	data["max_squad_radius"] = XENO_SPAWNER_MAX_SQUAD_RADIUS

	return data

/datum/xeno_ai_spawner_menu/ui_data(mob/user)
	var/list/data = list()

	// Another panel can take the click intercept away from us at any time
	var/intercepting = user.client?.click_intercept == src

	data["weeding"] = GLOB.ai_xeno_weeding
	data["active_ai"] = length(SSxeno_ai.ai_mobs)
	data["category"] = category
	data["mode"] = mode
	data["selected_hive"] = selected_hives[category]
	data["spawn_ai"] = spawn_ai
	data["selected_caste"] = selected_caste
	data["spawn_count"] = spawn_count
	data["squad"] = get_squad_ui_data()
	data["squad_radius"] = squad_radius
	data["spawn_click_intercept"] = intercepting && current_click_intercept_action == SPAWN_CLICK_INTERCEPT_ACTION

	data["selected_behavior"] = selected_behavior
	data["behavior_click_intercept"] = intercepting && current_click_intercept_action == BEHAVIOR_CLICK_INTERCEPT_ACTION

	return data

/// Returns the squad as a list of assoc lists that hold "caste", "category" and "count"
/datum/xeno_ai_spawner_menu/proc/get_squad_ui_data()
	var/list/squad_data = list()
	for(var/caste in squad)
		squad_data += list(list(
			"caste" = caste,
			"category" = category_by_caste[caste],
			"count" = squad[caste],
		))

	return squad_data

/datum/xeno_ai_spawner_menu/proc/get_squad_size()
	var/total = 0
	for(var/caste in squad)
		total += squad[caste]
	return total

/datum/xeno_ai_spawner_menu/proc/parse_spawn_number(value)
	if(isnum(value))
		return value
	if(istext(value))
		return text2num(value)
	return null

/datum/xeno_ai_spawner_menu/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return .

	if(!ui.user?.client || !check_client_rights(ui.user.client, XENO_AI_PANEL_RIGHTS) || ui.user.client.xeno_ai_panel != src)
		return FALSE
	switch(action)
		if("toggle_weeding")
			GLOB.ai_xeno_weeding = !GLOB.ai_xeno_weeding
			message_admins("[key_name_admin(ui.user)] changed AI xeno weeding to [GLOB.ai_xeno_weeding].")
			return TRUE

		// Spawn controls
		if("set_category")
			var/new_category = params["category"]
			if(!istext(new_category) || !castes_by_category[new_category])
				return

			category = new_category
			if(category_by_caste[selected_caste] != category)
				selected_caste = castes_by_category[category][1]
			return TRUE

		if("set_mode")
			var/new_mode = params["mode"]
			if(new_mode != XENO_SPAWNER_MODE_SINGLE && new_mode != XENO_SPAWNER_MODE_SQUAD)
				return

			mode = new_mode
			return TRUE

		if("set_selected_hive")
			var/new_hive = params["hive"]
			if(!(new_hive in ALL_XENO_HIVES) || !GLOB.hive_datum[new_hive])
				return

			selected_hives[category] = new_hive
			return TRUE

		if("toggle_spawn_ai")
			spawn_ai = !spawn_ai
			return TRUE

		if("set_selected_caste")
			var/new_caste = params["caste"]
			if(!istext(new_caste) || !category_by_caste[new_caste])
				return

			selected_caste = new_caste
			return TRUE

		if("set_spawn_count")
			var/new_count = parse_spawn_number(params["count"])
			if(!isnum(new_count))
				return

			spawn_count = clamp(round(new_count), 1, XENO_SPAWNER_MAX_COUNT)
			return TRUE

		if("set_squad_count")
			var/caste = params["caste"]
			if(!istext(caste) || !category_by_caste[caste])
				return

			var/new_count = parse_spawn_number(params["count"])
			if(!isnum(new_count))
				return

			var/free_slots = XENO_SPAWNER_MAX_SQUAD_SIZE - get_squad_size() + squad[caste]
			new_count = clamp(round(new_count), 0, min(XENO_SPAWNER_MAX_COUNT, free_slots))
			if(new_count)
				squad[caste] = new_count
			else
				squad -= caste
			return TRUE

		if("clear_squad")
			squad = list()
			return TRUE

		if("set_squad_radius")
			var/new_radius = parse_spawn_number(params["radius"])
			if(!isnum(new_radius))
				return

			squad_radius = clamp(round(new_radius), 0, XENO_SPAWNER_MAX_SQUAD_RADIUS)
			return TRUE

		if("toggle_click_spawn")
			toggle_click_intercept(ui.user, SPAWN_CLICK_INTERCEPT_ACTION)
			return TRUE

		if("delete_all_xenos", "delete_xenos_in_view")
			var/mob/user = ui.user
			var/local_only = action == "delete_xenos_in_view"
			var/prompt = local_only ? "Delete visible AI xenos?" : "Delete all AI xenos on the server, including active wave bots?"
			if(tgui_alert(user, prompt, "Confirmation", list("Yes", "No")) != "Yes")
				return FALSE
			if(!user?.client || !check_client_rights(user.client, XENO_AI_PANEL_RIGHTS) || user.client.xeno_ai_panel != src)
				return FALSE
			var/list/visible_bots = local_only ? view(user.client.view, get_turf(user.client.get_eye())) : null
			var/removed = 0
			for(var/datum/xeno_ai_brain/brain as anything in SSxeno_ai.ai_mobs.Copy())
				if(brain.can_control() && (!local_only || (brain.actor in visible_bots)))
					qdel(brain.actor)
					removed++
			message_admins("[key_name_admin(user)] removed [removed] AI xenos.")
			return TRUE

		// Order controls
		if("set_selected_behavior")
			var/new_behavior = params["behavior"]
			if(!(new_behavior in behavior_types))
				return

			selected_behavior = new_behavior
			return TRUE

		if("toggle_click_behavior")
			toggle_click_intercept(ui.user, BEHAVIOR_CLICK_INTERCEPT_ACTION)
			return TRUE

/// Turns the given click intercept on, or off if it is the one already in use
/datum/xeno_ai_spawner_menu/proc/toggle_click_intercept(mob/user, intercept_action)
	var/client/user_client = user?.client
	if(!user_client)
		return

	if(current_click_intercept_action == intercept_action && user_client.click_intercept == src)
		current_click_intercept_action = null
		release_click_intercept(user)
		return

	current_click_intercept_action = intercept_action
	user_client.click_intercept = src

/// Stops intercepting clicks when this menu owns the tool.
/datum/xeno_ai_spawner_menu/proc/release_click_intercept(mob/user)
	var/client/user_client = user?.client
	if(user_client?.click_intercept != src)
		return

	user_client.click_intercept = null
	current_click_intercept_action = null

/datum/xeno_ai_spawner_menu/proc/InterceptClickOn(mob/user, params, atom/object)
	if(!user?.client || !check_client_rights(user.client, XENO_AI_PANEL_RIGHTS, FALSE) || user.client.xeno_ai_panel != src || user.client.click_intercept != src)
		release_click_intercept(user)
		return TRUE
	var/list/mods = params2list(params)
	if(mods[RIGHT_CLICK])
		release_click_intercept(user)
		return TRUE
	if(!SSticker.IsRoundInProgress() || istype(object, /atom/movable/screen))
		return TRUE
	var/turf/center = get_turf(object)
	if(!center)
		return TRUE
	var/hive_id = selected_hives[category]
	if(current_click_intercept_action == BEHAVIOR_CLICK_INTERCEPT_ACTION)
		edit_pve_order(user, object, selected_behavior, hive_id, mods[MIDDLE_CLICK])
		return TRUE
	if(current_click_intercept_action != SPAWN_CLICK_INTERCEPT_ACTION)
		return TRUE
	if(mods[MIDDLE_CLICK])
		var/mob/living/carbon/xenomorph/alien = object
		if(istype(alien) && alien.server_xeno_ai?.can_control())
			message_admins("[key_name_admin(user)] removed AI [alien] at [COORD(center)].")
			qdel(alien)
		return TRUE
	if(world.time < next_click_time || istype(center, /turf/open/space) || center.density)
		return TRUE
	next_click_time = world.time + 0.3 SECONDS
	var/list/composition = squad.Copy()
	var/list/sites = list(center)
	if(mode == XENO_SPAWNER_MODE_SINGLE)
		composition = list()
		composition[selected_caste] = spawn_count
	else
		sites = shuffle(get_squad_turfs(center))
	var/created = 0
	var/expected = 0
	for(var/caste in composition)
		expected += composition[caste]
		for(var/i in 1 to composition[caste])
			if(!length(sites))
				break
			var/turf/spot = sites[(created % length(sites)) + 1]
			if(spawn_ai_xeno(spot, caste, hive_id, with_ai = spawn_ai, allow_stack = TRUE))
				created++
	if(created != expected || !expected)
		to_chat(user, SPAN_WARNING("Spawned [created]/[expected]. Check squad, turf or AI cap."))
	if(created)
		message_admins("[key_name_admin(user)] spawned [created] xenos at [COORD(center)] (AI [spawn_ai], [hive_id]).")
	return TRUE

/// Returns the turfs within squad_radius of center that can be walked to from it, so nothing ends up behind a wall
/datum/xeno_ai_spawner_menu/proc/get_squad_turfs(turf/center)
	var/list/turf/reachable_turfs = list(center)

	var/checked = 0
	while(checked < length(reachable_turfs))
		checked++
		var/turf/current_turf = reachable_turfs[checked]
		for(var/direction in GLOB.cardinals)
			var/turf/neighbor = get_step(current_turf, direction)
			if(!neighbor || get_dist(center, neighbor) > squad_radius)
				continue
			if((neighbor in reachable_turfs) || istype(neighbor, /turf/open/space) || is_blocked_turf(neighbor))
				continue
			reachable_turfs += neighbor

	return reachable_turfs
