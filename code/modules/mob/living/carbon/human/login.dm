/mob/living/carbon/human/Login()
	..()
	if(selected_ability)
		set_selected_ability(null) // This has winsets that can sleep, so all variables must be set prior in the event Logout occurs during sleep

//RUCM START
	if(!tts_voice && SStts.tts_enabled && has_tts_voice && species?.has_tts_voice)
		var/datum/preferences/voice_prefs = client?.prefs
		if(issynth(src))
			tts_voice = SStts.resolve_voice(voice_prefs?.synth_voice, GLOB.tts_voices_synth)
			tts_voice_pitch = voice_prefs?.synth_pitch || 0
		else
			var/list/voices = gender == MALE ? GLOB.tts_voices_men : GLOB.tts_voices_woman
			tts_voice = SStts.resolve_voice(voice_prefs?.human_voice, voices)
			tts_voice_pitch = voice_prefs?.human_voice_pitch || 0
//RUCM END

/mob/living/carbon/human/proc/add_fax_responder()
	if(SSticker.mode)
		SSticker.mode.fax_responders += src
		return TRUE
	return FALSE

/mob/living/carbon/human/proc/despawn_fax_responder()
	if(SSticker.mode)
		SSticker.mode.fax_responders -= src
		return TRUE
	return FALSE
