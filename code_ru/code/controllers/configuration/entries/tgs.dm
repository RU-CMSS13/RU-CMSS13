/// DMAPI channel tag for public status commands.
/datum/config_entry/string/tgs_status_channel
	config_entry_value = "server-status"

/// Discord role IDs for a fresh server launch (comma-separated).
/datum/config_entry/string/server_start_alert_role_id

/// Public connection addresses, keyed by display name.
/datum/config_entry/keyed_list/public_address
	splitter = "|"
	key_mode = KEY_MODE_TEXT_UNALTERED
	value_mode = VALUE_MODE_TEXT

/datum/config_entry/keyed_list/public_address/ValidateListEntry(key_name, key_value)
	if(!length(trim(key_name)) || !length(trim(key_value)))
		return FALSE
	// Do not accept private mentions or whitespace inside a connection URL.
	if(findtext(key_name, "@") || findtext(key_value, "@") || findtext(trim(key_value), " ") || findtext(key_value, "\t"))
		return FALSE
	return ..()
