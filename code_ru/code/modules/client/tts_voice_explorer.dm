/datum/preferences
	var/datum/tts_voice_explorer/tts_explorer
	/// English menu labels mapped to the Russian lines spoken by NTTS.
	var/static/list/tts_preview_phrases = list(
		"This is what my voice sounds like." = "Так звучит мой голос.",
		"This is how I sound." = "Так я звучу.",
		"Me." = "Я.",
		"Please sign here." = "Поставьте свою подпись.",
		"Time to get to work." = "Пора за работу.",
		"Job done." = "Дело сделано.",
		"Nanotrasen Station." = "Станция Нанотрейзен.",
		"Security Officer." = "Офицер СБ.",
		"Captain." = "Капитан.",
		"Vulpkanin." = "Вульпканин.",
		"Have some more of these soft French rolls and a cup of tea." = "Съешь же ещё этих мягких французских булок, да выпей чаю.",
		"Clown, stop throwing banana peels under the officers' feet!" = "Клоун, прекрати разбрасывать банановые кожурки офицерам под ноги!",
		"Captain, are you sure you want to appoint the clown as Head of Personnel?" = "Капитан, вы уверены что хотите назначить клоуна на должность главы персонала?",
	)

/datum/preferences/proc/get_tts_voices(profile)
	switch(profile)
		if("human")
			return GLOB.tts_voices_human
		if("synth")
			return GLOB.tts_voices_synth
		if("xeno")
			return GLOB.tts_voices_xeno

/datum/preferences/proc/get_tts_voice(profile)
	var/voice
	switch(profile)
		if("human")
			voice = human_voice
		if("synth")
			voice = synth_voice
		if("xeno")
			voice = xeno_voice
	return (voice in get_tts_voices(profile)) ? voice : "Random"

/datum/preferences/proc/preview_tts_voice(profile, voice, phrase)
	if(!SStts.tts_enabled || !COOLDOWN_FINISHED(src, tts_test_cooldown))
		return
	if(!istext(voice) || !(voice in get_tts_voices(profile)))
		return
	if(!istext(phrase) || !(phrase in tts_preview_phrases))
		return
	var/pitch
	switch(profile)
		if("human")
			pitch = human_voice_pitch
		if("synth")
			pitch = synth_pitch
		if("xeno")
			pitch = xeno_pitch
	COOLDOWN_START(src, tts_test_cooldown, 0.5 SECONDS)
	INVOKE_ASYNC(SStts, TYPE_PROC_REF(/datum/controller/subsystem/tts, queue_tts_message), owner, tts_preview_phrases[phrase], voice, null, 0, pitch, "", null, TRUE)

/datum/preferences/proc/open_tts_explorer(mob/user, profile)
	if(!SStts.tts_enabled || user.client != owner || !islist(get_tts_voices(profile)))
		return
	if(!tts_explorer)
		tts_explorer = new
	else
		SStgui.close_uis(tts_explorer)
	tts_explorer.profile = profile
	tts_explorer.slot = default_slot
	tts_explorer.tgui_interact(user)

/datum/tts_voice_explorer
	var/profile
	var/slot

/datum/tts_voice_explorer/ui_state(mob/user)
	return GLOB.always_state

/datum/tts_voice_explorer/ui_status(mob/user, datum/ui_state/state)
	var/datum/preferences/prefs = user.client?.prefs
	if(!SStts.tts_enabled || prefs?.tts_explorer != src)
		return UI_CLOSE
	if(profile == "human" && prefs.default_slot != slot)
		return UI_CLOSE
	return ..()

/datum/tts_voice_explorer/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "TtsVoiceExplorer", "TTS Voice Explorer - [capitalize(profile)]")
		ui.set_autoupdate(FALSE)
		ui.open()

/datum/tts_voice_explorer/ui_static_data(mob/user)
	var/datum/preferences/prefs = user.client.prefs
	var/list/voices = list()
	for(var/id in prefs.get_tts_voices(profile))
		voices += list(SStts.voice_metadata[id])
	var/list/labels = list()
	for(var/label in prefs.tts_preview_phrases)
		labels += label
	return list(
		"voices" = voices,
		"phrases" = labels,
	)

/datum/tts_voice_explorer/ui_data(mob/user)
	return list("selected" = user.client.prefs.get_tts_voice(profile))

/datum/tts_voice_explorer/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || ui_status(ui.user, state) != UI_INTERACTIVE)
		return
	var/datum/preferences/prefs = ui.user.client.prefs
	var/voice = params["id"]
	switch(action)
		if("preview")
			prefs.preview_tts_voice(profile, voice, params["phrase"])
		if("select")
			if(!istext(voice) || !(voice in prefs.get_tts_voices(profile)))
				return
			switch(profile)
				if("human")
					prefs.human_voice = voice
				if("synth")
					prefs.synth_voice = voice
				if("xeno")
					prefs.xeno_voice = voice
			if(prefs.current_menu == MENU_TTS)
				prefs.ShowChoices(ui.user)
			return TRUE
