/proc/tgs_channel_has_tag(datum/tgs_chat_channel/channel, tag)
	if(!channel || channel.is_private_channel || !tag || !channel.custom_tag)
		return FALSE
	for(var/channel_tag in splittext(channel.custom_tag, ","))
		if(trim(channel_tag) == tag)
			return TRUE
	return FALSE

/proc/tgs_round_status_text(include_links = TRUE)
	if(!SSmapping?.configs || !SSticker)
		return "Server initializing."
	var/datum/world_topic/status/query = new
	query.Run(list())
	var/list/info = query.data
	if(query.statuscode != 200 || !islist(info))
		return "Status unavailable."

	var/round_status = "Starting"
	switch(info["gamestate"])
		if(GAME_STATE_PREGAME)
			round_status = "Lobby"
		if(GAME_STATE_PLAYING)
			round_status = "Active"
		if(GAME_STATE_FINISHED)
			round_status = "Finishing"

	var/duration = max(0, info["round_duration"])
	var/hours = floor(duration / (1 HOURS))
	var/minutes = floor(duration / (1 MINUTES)) % 60
	var/round_time = "[hours < 10 ? "0" : ""][hours]:[minutes < 10 ? "0" : ""][minutes]"
	var/datum/map_config/ship_map = SSmapping.configs[SHIP_MAP]
	var/message = "Round ID: [info["round_id"] || "Unknown"] | Round Time: [round_time] | Players: [info["players"]]"
	message += " | Ground Map: [info["map_name"]] | Ship Map: [ship_map?.map_name || "Loading..."]"
	message += " | Mode: [info["mode"] || "Unknown"] | Round Status: [round_status]"
	if(include_links)
		message += "\nConnection links:\n[tgs_public_connection_links()]"
	return message

/proc/tgs_public_connection_links(max_length = 1300)
	var/list/addresses = CONFIG_GET(keyed_list/public_address)
	var/list/lines = list()
	var/total_length = 0
	for(var/label in addresses)
		var/address = trim(addresses[label])
		if(!address)
			continue
		if(findtext(address, "byond://") != 1 && findtext(address, "https://") != 1 && findtext(address, "http://") != 1)
			address = "byond://[address]"
		var/line = address
		if(total_length + length_char(line) + 1 > max_length)
			continue
		lines += line
		total_length += length_char(line) + 1
	if(length(lines))
		return lines.Join("\n")

	var/server = CONFIG_GET(string/server)
	if(server && !findtext(server, "@"))
		if(findtext(server, "byond://") != 1 && findtext(server, "https://") != 1 && findtext(server, "http://") != 1)
			server = "byond://[server]"
		if(length_char(server) <= max_length)
			return server
	return "Not configured."

/proc/tgs_valid_role_id(role_id)
	if(!istext(role_id) || length(role_id) < 17 || length(role_id) > 20)
		return FALSE
	for(var/i in 1 to length(role_id))
		var/character = text2ascii(role_id, i)
		if(character < 48 || character > 57)
			return FALSE
	return TRUE

/proc/tgs_announce_new_round()
	var/static/requested = FALSE
	if(requested || !world.TgsAvailable() || !CONFIG_GET(string/new_round_alert_channel))
		return
	requested = TRUE
	var/round_id = text2num("[GLOB.round_id]")
	if(!SSentity_manager?.ready || !round_id || round_id < 1)
		tgs_send_round_alert(null)
		return
	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(tgs_send_round_alert), null), RUCM_TGS_LOOKUP_TIMEOUT)
	DB_FILTER(/datum/entity/statistic/round, DB_COMP("round_id", DB_EQUALS, round_id - 1), CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(tgs_send_round_alert)))

/proc/tgs_send_round_alert(list/rounds)
	var/static/announced = FALSE
	if(announced || !world.TgsAvailable())
		return
	var/announcement_tag = CONFIG_GET(string/new_round_alert_channel)
	var/status_tag = CONFIG_GET(string/tgs_status_channel)
	if(!announcement_tag || announcement_tag == status_tag)
		return

	var/list/channels = list()
	for(var/datum/tgs_chat_channel/channel in world.TgsChatChannelInfo())
		if(tgs_channel_has_tag(channel, announcement_tag) && !tgs_channel_has_tag(channel, status_tag))
			channels += channel
	if(!length(channels))
		log_world("TGS: No channel matches the configured round announcement tag.")
		return

	var/is_round_reboot = FALSE
	if(length(rounds))
		var/datum/entity/statistic/round/previous = rounds[1]
		var/ended_at = previous.real_time_end
		if(istext(ended_at))
			ended_at = text2num(ended_at)
		if(isnum(ended_at) && ended_at > 0)
			var/age = world.realtime - ended_at
			is_round_reboot = age >= 0 && age <= RUCM_TGS_ROUND_WINDOW

	var/role_ids
	if(islist(rounds))
		role_ids = CONFIG_GET(string/new_round_alert_role_id)
		if(!is_round_reboot && CONFIG_GET(string/server_start_alert_role_id))
			role_ids = CONFIG_GET(string/server_start_alert_role_id)
	var/list/mentions = list()
	if(role_ids)
		for(var/role_id in splittext(role_ids, ","))
			if(length(mentions) >= 10)
				break
			role_id = trim(role_id)
			if(!tgs_valid_role_id(role_id))
				log_world("TGS: Invalid round announcement role ID; skipping.")
				continue
			mentions |= "<@&[role_id]>"
	var/mention = length(mentions) ? "| [mentions.Join(" ")] |" : ""

	var/message
	if(isnull(rounds))
		message = tgs_round_status_text(FALSE)
	else if(is_round_reboot)
		message = mention ? "[mention] НОВЫЙ РАУНД" : "НОВЫЙ РАУНД"
		message += "\n\n[tgs_round_status_text(FALSE)]"
	else
		message = mention ? "[mention]\n" : ""
		message += tgs_startup_sequence_text()
		message += "\n\nЗАПУСК"

	message += "\n\n[tgs_public_connection_links(min(1300, 2000 - length_char(message) - 2))]"

	announced = TRUE
	world.TgsChatBroadcast(new /datum/tgs_message_content(message), channels)

/proc/tgs_startup_sequence_text()
	var/list/lines = list(
		"```diff",
		"+ ....INITIALIZATION COMPLETE.........................................",
		"+ .........LIFE SYSTEMS ACTIVE........................................",
		"+ ............AI ACTIVE...............................................",
		"+ ................ELECTRIC NETWORK HAS BEEN RESTORED..................",
		"+ ..................STARTING OPERATION PROTOCOL COMPLETED ON....50%...",
		"+ ........80%.........................................................",
		"+ ...........100%.....................................................",
		"",
		"\[Operation starting at UNKNOWN\]",
		"```"
	)
	return lines.Join("\n")
