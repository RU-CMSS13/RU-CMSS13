/datum/tgs_chat_command/tgscheck
	name = "check"
	help_text = "Shows the current round, maps, player count and connection links."
	admin_only = FALSE
	var/next_check_at = 0

/datum/tgs_chat_command/tgscheck/Run(datum/tgs_chat_user/sender, params)
	var/status_tag = CONFIG_GET(string/tgs_status_channel)
	if(!status_tag || !tgs_channel_has_tag(sender?.channel, status_tag))
		return
	if(world.time < next_check_at)
		return
	next_check_at = world.time + TGS_STATUS_THROTTLE
	return new /datum/tgs_message_content(tgs_round_status_text())
