/datum/preferences
	var/datum/tts_volume_mixer/tts_mixer
	var/tts_radio_mode = TTS_RADIO_COMMAND
	var/tts_hive_roles = TTS_HIVE_BOTH
	/// Per-channel gain relative to volume_preferences[VOLUME_TTS].
	var/list/tts_volumes = list(TTS_LOCAL = 1, TTS_RADIO = 1, TTS_ANNOUNCEMENTS = 1, TTS_HIVEMIND = 1)

/datum/preferences/proc/hears_hive_tts(role)
	return (tts_hive_roles & role) && tts_mode == TTS_SOUND_ENABLED && volume_preferences[VOLUME_TTS] && tts_volumes[TTS_HIVEMIND]

/datum/preferences/proc/load_tts_volumes()
	var/list/saved = savefile.tree["tts_volumes"]
	for(var/channel in tts_volumes)
		tts_volumes[channel] = islist(saved) ? sanitize_float(saved[channel], 0, 1, 1) : 1
	tts_radio_mode = sanitize_integer(savefile.tree["tts_radio_mode"], TTS_RADIO_OFF, TTS_RADIO_ALL, TTS_RADIO_COMMAND)
	// Legacy values 2 (queen and leaders) and 3 (everyone) both include both roles.
	var/roles = savefile.tree["tts_hive_roles"]
	if(isnull(roles))
		roles = savefile.tree["tts_hivemind_mode"]
		if(roles == 2)
			roles = TTS_HIVE_BOTH
	tts_hive_roles = sanitize_integer(roles, 0, TTS_HIVE_BOTH, TTS_HIVE_BOTH)

/// Changing mixer levels must not commit unrelated character edits.
/datum/preferences/proc/save_tts_audio(write = TRUE)
	if(!savefile)
		return
	if(write && !savefile.tree["version"])
		save_preferences()
		return
	savefile.tree["tts_mode"] = tts_mode
	savefile.tree["tts_volumes"] = tts_volumes.Copy()
	savefile.tree["tts_radio_mode"] = tts_radio_mode
	savefile.tree["tts_hive_roles"] = tts_hive_roles
	if(write)
		savefile.tree["volume_preferences"] = volume_preferences.Copy()
		savefile.save()

/client/verb/adjust_volume_tts()
	set name = "Adjust Volume TTS"
	set category = "Preferences.Sound"
	if(!prefs || !mob)
		return
	if(!prefs.tts_mixer)
		prefs.tts_mixer = new
	prefs.tts_mixer.tgui_interact(mob)

/datum/tts_volume_mixer
	/// Last slider change or reset applied to this player's levels.
	var/level_revision = 0

/datum/tts_volume_mixer/ui_state(mob/user)
	return GLOB.always_state

/datum/tts_volume_mixer/ui_status(mob/user, datum/ui_state/state)
	if(user.client?.prefs?.tts_mixer != src)
		return UI_CLOSE
	return ..()

/datum/tts_volume_mixer/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "TtsVolumeMixer", "TTS Volume Mixer")
		ui.set_autoupdate(FALSE)
		ui.open()

/datum/tts_volume_mixer/ui_data(mob/user)
	var/datum/preferences/prefs = user.client.prefs
	var/list/levels = list("master" = round(prefs.volume_preferences[VOLUME_TTS] * 100))
	for(var/channel in prefs.tts_volumes)
		levels[channel] = round(prefs.tts_volumes[channel] * 100)
	return list(
		"levels" = levels,
		"revision" = level_revision,
		"enabled" = prefs.tts_mode == TTS_SOUND_ENABLED,
		"radio" = prefs.tts_radio_mode,
		"hive" = prefs.tts_hive_roles,
	)

/datum/tts_volume_mixer/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || ui.user.client?.prefs?.tts_mixer != src)
		return
	var/datum/preferences/prefs = ui.user.client.prefs
	if(action == "set_volume" || action == "reset")
		var/revision = params["revision"]
		if(!isnum(revision) || revision <= level_revision || revision != round(revision))
			return
	switch(action)
		if("radio")
			if(!(params["mode"] in list(TTS_RADIO_OFF, TTS_RADIO_COMMAND, TTS_RADIO_ALL)))
				return
			prefs.tts_radio_mode = params["mode"]
		if("hive")
			switch(params["role"])
				if("queen")
					prefs.tts_hive_roles ^= TTS_HIVE_QUEEN
				if("leaders")
					prefs.tts_hive_roles ^= TTS_HIVE_LEADERS
				if("off")
					prefs.tts_hive_roles = 0
				else
					return
		if("set_volume")
			var/channel = params["channel"]
			var/value = params["value"]
			if(!istext(channel) || !isnum(value))
				return
			var/gain = clamp(round(value), 0, 100) / 100
			if(channel == "master")
				prefs.volume_preferences[VOLUME_TTS] = gain
			else if(channel in prefs.tts_volumes)
				prefs.tts_volumes[channel] = gain
			else
				return
		if("reset")
			prefs.volume_preferences[VOLUME_TTS] = 1
			for(var/channel in prefs.tts_volumes)
				prefs.tts_volumes[channel] = 1
		else
			return
	if(action == "set_volume" || action == "reset")
		level_revision = params["revision"]
	prefs.save_tts_audio()
	return TRUE
