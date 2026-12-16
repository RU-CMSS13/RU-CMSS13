/// Match a configured TGS DMAPI tag, never a private message channel.
/proc/tgs_channel_has_tag(datum/tgs_chat_channel/channel, tag)
	if(!channel || channel.is_private_channel || !tag || !channel.custom_tag)
		return FALSE
	for(var/channel_tag in splittext(channel.custom_tag, ","))
		if(trim(channel_tag) == tag)
			return TRUE
	return FALSE

/// Format public server information without exposing an unconfigured origin address.
/proc/tgs_round_status_text(include_links = TRUE)
	var/round_id = GLOB.round_id || "Unknown"
	var/datum/map_config/ground_map
	var/datum/map_config/ship_map
	if(length(SSmapping?.configs))
		ground_map = SSmapping.configs[GROUND_MAP]
		ship_map = SSmapping.configs[SHIP_MAP]

	var/mode_name = GLOB.master_mode || "Unknown"
	var/round_status = "Starting"
	if(SSticker)
		switch(SSticker.current_state)
			if(GAME_STATE_PREGAME)
				round_status = "Lobby"
			if(GAME_STATE_SETTING_UP)
				round_status = "Starting"
			if(GAME_STATE_PLAYING)
				round_status = "Active"
			if(GAME_STATE_FINISHED)
				round_status = "Finishing"
		if(SSticker.HasRoundStarted() && SSticker.mode)
			mode_name = SSticker.mode.name

	// As in TGMC, round time includes the lobby and is measured from world startup.
	var/hours = floor(world.time / (1 HOURS))
	var/minutes = floor(world.time / (1 MINUTES)) % 60
	var/round_time = "[hours < 10 ? "0" : ""][hours]:[minutes < 10 ? "0" : ""][minutes]"
	var/message = "Round ID: [round_id] | Round Time: [round_time] | Players: [length(GLOB.clients)]"
	message += " | Ground Map: [ground_map?.map_name || "Loading..."] | Ship Map: [ship_map?.map_name || "Loading..."]"
	message += " | Mode: [mode_name] | Round Status: [round_status]"
	if(include_links)
		message += "\nConnection links:\n[tgs_public_connection_links()]"
	return message

/// Use explicitly configured public URLs; SERVER is the fallback if configured.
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
		// Leave room for the round information and role mention in Discord messages.
		if(total_length + length_char(line) + 1 > max_length)
			continue
		lines += line
		total_length += length_char(line) + 1
	if(length(lines))
		return lines.Join("\n")

	var/server = CONFIG_GET(string/server)
	if(server)
		if(findtext(server, "byond://") != 1 && findtext(server, "https://") != 1 && findtext(server, "http://") != 1)
			server = "byond://[server]"
		if(length_char(server) <= max_length)
			return server
	return "Not configured."

/// Discord snowflakes must remain strings to avoid numeric precision loss.
/proc/tgs_valid_role_id(role_id)
	if(!istext(role_id) || length(role_id) < 17 || length(role_id) > 20)
		return FALSE
	for(var/i in 1 to length(role_id))
		var/character = text2ascii(role_id, i)
		if(character < 48 || character > 57)
			return FALSE
	return TRUE

/// Store the launch kind for this world; static state is local to the current world.
/proc/tgs_capture_launch_kind(capture = TRUE)
	var/static/round_reboot = FALSE
	if(capture && world.TgsAvailable() && fexists(RUCM_TGS_ROUND_REBOOT_MARKER))
		var/marker = trim(file2text(RUCM_TGS_ROUND_REBOOT_MARKER))
		if(!fdel(RUCM_TGS_ROUND_REBOOT_MARKER))
			log_world("TGS: Unable to consume the round reboot marker; treating this as a fresh launch.")
			return FALSE
		var/previous_time = text2num(marker)
		var/current_time = text2num(rustg_unix_timestamp())
		if(isnum(previous_time) && previous_time > 0 && isnum(current_time))
			var/age = current_time - previous_time
			round_reboot = age >= 0 && age <= RUCM_TGS_ROUND_REBOOT_MARKER_MAX_AGE
	return round_reboot

/// Write a one-shot marker only for an ordinary game-initiated round reboot.
/// Explicit TGS shutdown/restart requests must not carry a round marker forward.
/proc/tgs_prepare_round_reboot()
	if(fexists(RUCM_TGS_ROUND_REBOOT_MARKER) && !fdel(RUCM_TGS_ROUND_REBOOT_MARKER))
		log_world("TGS: Unable to clear the previous round reboot marker.")
		return
	// This build uses DMAPI v5 with TGS 6.x. Read its current reboot mode without modifying it.
	var/datum/tgs_api/v5/api = GLOB.tgs
	if(!istype(api) || api.reboot_mode != TGS_REBOOT_MODE_NORMAL)
		return
	if(!text2file(rustg_unix_timestamp(), RUCM_TGS_ROUND_REBOOT_MARKER))
		log_world("TGS: Unable to persist the round reboot marker.")

/// Announce a new round once per world, after TGS and map initialization.
/proc/tgs_announce_new_round()
	var/static/announced = FALSE
	if(announced || !world.TgsAvailable())
		return
	var/announcement_tag = CONFIG_GET(string/new_round_alert_channel)
	if(!announcement_tag)
		return
	if(announcement_tag == CONFIG_GET(string/tgs_status_channel))
		log_world("TGS: Round announcement and status channel tags must be different.")
		return

	var/list/channels = list()
	for(var/datum/tgs_chat_channel/channel in world.TgsChatChannelInfo())
		if(tgs_channel_has_tag(channel, announcement_tag))
			channels += channel
	if(!length(channels))
		log_world("TGS: No channel matches the configured round announcement tag.")
		return

	var/is_round_reboot = tgs_capture_launch_kind(FALSE)
	var/startup_role_ids = CONFIG_GET(string/server_start_alert_role_id)
	var/role_ids = CONFIG_GET(string/new_round_alert_role_id)
	// Preserve the existing behavior when no separate startup roles are configured.
	if(!is_round_reboot && startup_role_ids)
		role_ids = startup_role_ids
	var/list/mentions = list()
	if(role_ids)
		for(var/role_id in splittext(role_ids, ","))
			role_id = trim(role_id)
			if(!tgs_valid_role_id(role_id))
				log_world("TGS: Invalid round announcement role ID; skipping.")
				continue
			mentions |= "<@&[role_id]>"
	var/mention = length(mentions) ? "| [mentions.Join(" ")] |" : ""

	var/message
	if(is_round_reboot)
		message = mention ? "[mention] НОВЫЙ РАУНД" : "НОВЫЙ РАУНД"
		message += "\n\n[tgs_round_status_text(FALSE)]"
	else
		message = mention ? "[mention]\n" : ""
		message += tgs_startup_sequence_text()
		message += "\n\nЗАПУСК"

	// Keep the connection addresses inside Discord's message limit.
	message += "\n\n[tgs_public_connection_links(min(1300, 2000 - length_char(message) - 2))]"

	// Mark before sending to prevent duplicate announcements during controller recovery.
	announced = TRUE
	world.TgsChatBroadcast(new /datum/tgs_message_content(message), channels)

/// Format the fictional startup sequence as a Discord diff code block.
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
