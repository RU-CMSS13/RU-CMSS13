GLOBAL_LIST_INIT(department_radio_keys, list(
	":i" = RADIO_CHANNEL_INTERCOM, ".i" = RADIO_CHANNEL_INTERCOM, "#i" = RADIO_CHANNEL_INTERCOM,
	":h" = RADIO_CHANNEL_DEPARTMENT, ".h" = RADIO_CHANNEL_DEPARTMENT, "#h" = RADIO_CHANNEL_DEPARTMENT,
	":w" = RADIO_MODE_WHISPER, ".w" = RADIO_MODE_WHISPER, "#w" = RADIO_MODE_WHISPER,

	":+" = RADIO_CHANNEL_SPECIAL, ".+" = RADIO_CHANNEL_SPECIAL, "#+" = RADIO_CHANNEL_SPECIAL, //activate radio-specific special functions

	":a" = SQUAD_MARINE_1, ".a" = SQUAD_MARINE_1, "#a" = RADIO_CHANNEL_CLF_MED,
	":b" = SQUAD_MARINE_2, ".b" = SQUAD_MARINE_2, "#b" = RADIO_CHANNEL_CLF_ENGI,
	":c" = SQUAD_MARINE_3, ".c" = SQUAD_MARINE_3, "#c" = RADIO_CHANNEL_CLF_CMD,
	":d" = SQUAD_MARINE_4, ".d" = SQUAD_MARINE_4, "#d" = RADIO_CHANNEL_CLF_CCT,
	":e" = SQUAD_MARINE_5, ".e" = SQUAD_MARINE_5, "#e" = RADIO_CHANNEL_PMC_ENGI,
	":f" = SQUAD_MARINE_CRYO, ".f" = SQUAD_MARINE_CRYO, "#f" = RADIO_CHANNEL_PMC_MED,
	":g" = RADIO_CHANNEL_ALMAYER, ".g" = RADIO_CHANNEL_ALMAYER, "#g" = RADIO_CHANNEL_CLF_GEN,
	":j" = RADIO_CHANNEL_JTAC, ".j" = RADIO_CHANNEL_JTAC, "#j" = RADIO_CHANNEL_UPP_CCT,
	":k" = SQUAD_SOF, ".k" = RADIO_CHANNEL_YAUTJA_SPECOPS, "#k" = RADIO_CHANNEL_WY_WO,
	"#l" = RADIO_CHANNEL_PROVOST, //l . and : reserved for Left hand
	":m" = RADIO_CHANNEL_MEDSCI, ".m" = RADIO_CHANNEL_MEDSCI, "#m" = RADIO_CHANNEL_UPP_MED,
	":n" = RADIO_CHANNEL_ENGI, ".n" = RADIO_CHANNEL_ENGI, "#n" = RADIO_CHANNEL_UPP_ENGI,
	":o" = RADIO_CHANNEL_COLONY, ".o" = RADIO_CHANNEL_COLONY, "#o" = RADIO_CHANNEL_PMC_CCT,
	":p" = RADIO_CHANNEL_MP , ".p" = RADIO_CHANNEL_MP , "#p" = RADIO_CHANNEL_PMC_GEN,
	":q" = RADIO_CHANNEL_ROYAL_MARINE, ".q" = RADIO_CHANNEL_ROYAL_MARINE,
	"#r" = RADIO_CHANNEL_YAUTJA, //r .r and :r reserved for Right hand
	":s" = SQUAD_ARMY, ".s" = SQUAD_ARMY, "#s" = RADIO_CHANNEL_YAUTJA_OVERSEER,
	":t" = RADIO_CHANNEL_INTEL, ".t" = RADIO_CHANNEL_INTEL, "#t" = RADIO_CHANNEL_UPP_KDO,
	":u" = RADIO_CHANNEL_REQ, ".u" = RADIO_CHANNEL_REQ, "#u" = RADIO_CHANNEL_UPP_GEN,
	":v" = RADIO_CHANNEL_COMMAND , ".v" = RADIO_CHANNEL_COMMAND , "#v" = RADIO_CHANNEL_UPP_CMD,
	":x" = RADIO_CHANNEL_HYPERDYNE, ".x" = RADIO_CHANNEL_HYPERDYNE, "#x" = RADIO_CHANNEL_HYPERDYNE,
	":y" = RADIO_CHANNEL_WY, ".y" = RADIO_CHANNEL_WY, "#y" = RADIO_CHANNEL_WY_SEC,
	":z" = RADIO_CHANNEL_HIGHCOM, ".z" = RADIO_CHANNEL_HIGHCOM, "#z" = RADIO_CHANNEL_PMC_CMD,

	":1" = RADIO_CHANNEL_WY_PUB, ".1" = RADIO_CHANNEL_WY_PUB, "#1" = RADIO_CHANNEL_WY_PUB,
	":2" = RADIO_CHANNEL_CIA, ".2" = RADIO_CHANNEL_CIA, "#2" = RADIO_CHANNEL_CIA,

// RUCM ADD - Cyrillic radio
	":ш" = RADIO_CHANNEL_INTERCOM, ".ш" = RADIO_CHANNEL_INTERCOM, "#ш" = RADIO_CHANNEL_INTERCOM,
	":р" = RADIO_CHANNEL_DEPARTMENT, ".р" = RADIO_CHANNEL_DEPARTMENT, "#р" = RADIO_CHANNEL_DEPARTMENT,
	":ц" = RADIO_MODE_WHISPER, ".ц" = RADIO_MODE_WHISPER, "#ц" = RADIO_MODE_WHISPER,

	":+" = RADIO_CHANNEL_SPECIAL, ".+" = RADIO_CHANNEL_SPECIAL, "#+" = RADIO_CHANNEL_SPECIAL, //activate radio-specific special functions

	":ф" = SQUAD_MARINE_1, ".ф" = SQUAD_MARINE_1, "#ф" = RADIO_CHANNEL_CLF_MED,
	":и" = SQUAD_MARINE_2, ".и" = SQUAD_MARINE_2, "#и" = RADIO_CHANNEL_CLF_ENGI,
	":с" = SQUAD_MARINE_3, ".с" = SQUAD_MARINE_3, "#с" = RADIO_CHANNEL_CLF_CMD,
	":в" = SQUAD_MARINE_4, ".в" = SQUAD_MARINE_4, "#в" = RADIO_CHANNEL_CLF_CCT,
	":у" = SQUAD_MARINE_5, ".у" = SQUAD_MARINE_5, "#у" = RADIO_CHANNEL_PMC_ENGI,
	":а" = SQUAD_MARINE_CRYO, ".а" = SQUAD_MARINE_CRYO, "#а" = RADIO_CHANNEL_PMC_MED,
	":п" = RADIO_CHANNEL_ALMAYER, ".п" = RADIO_CHANNEL_ALMAYER, "#п" = RADIO_CHANNEL_CLF_GEN,
	":о" = RADIO_CHANNEL_JTAC, ".о" = RADIO_CHANNEL_JTAC, "#о" = RADIO_CHANNEL_UPP_CCT,
	":л" = SQUAD_SOF, ".л" = SQUAD_SOF, "#л" = RADIO_CHANNEL_WY_WO,
	"#д" = RADIO_CHANNEL_PROVOST, //l . and : reserved for Left hand
	":ь" = RADIO_CHANNEL_MEDSCI, ".ь" = RADIO_CHANNEL_MEDSCI, "#ь" = RADIO_CHANNEL_UPP_MED,
	":т" = RADIO_CHANNEL_ENGI, ".т" = RADIO_CHANNEL_ENGI, "#т" = RADIO_CHANNEL_UPP_ENGI,
	":щ" = RADIO_CHANNEL_COLONY, ".щ" = RADIO_CHANNEL_COLONY, "#щ" = RADIO_CHANNEL_PMC_CCT,
	":з" = RADIO_CHANNEL_MP , ".з" = RADIO_CHANNEL_MP , "#з" = RADIO_CHANNEL_PMC_GEN,
	":й" = RADIO_CHANNEL_ROYAL_MARINE, ".й" = RADIO_CHANNEL_ROYAL_MARINE,
	"#к" = RADIO_CHANNEL_YAUTJA, //r .r and :r reserved for Right hand
	":ы" = RADIO_CHANNEL_CIA, ".ы" = RADIO_CHANNEL_CIA, "#ы" = RADIO_CHANNEL_YAUTJA_OVERSEER,
	":е" = RADIO_CHANNEL_INTEL, ".е" = RADIO_CHANNEL_INTEL, "#е" = RADIO_CHANNEL_UPP_KDO,
	":г" = RADIO_CHANNEL_REQ, ".г" = RADIO_CHANNEL_REQ, "#г" = RADIO_CHANNEL_UPP_GEN,
	":м" = RADIO_CHANNEL_COMMAND , ".м" = RADIO_CHANNEL_COMMAND , "#м" = RADIO_CHANNEL_UPP_CMD,
	":ч" = RADIO_CHANNEL_HYPERDYNE, ".ч" = RADIO_CHANNEL_HYPERDYNE, "#ч" = RADIO_CHANNEL_HYPERDYNE,
	":н" = RADIO_CHANNEL_WY, ".н" = RADIO_CHANNEL_WY, "#н" = RADIO_CHANNEL_WY,
	":я" = RADIO_CHANNEL_HIGHCOM, ".я" = RADIO_CHANNEL_HIGHCOM, "#я" = RADIO_CHANNEL_PMC_CMD,

	//1-9 available
))

/proc/channel_to_prefix(channel)
	var/channel_key
	for(var/key in GLOB.department_radio_keys)
		if(GLOB.department_radio_keys[key] == channel)
			channel_key = key
			break
	return channel_key

/proc/prefix_to_channel(prefix)
	return GLOB.department_radio_keys[lowertext(prefix)]

/proc/filter_message(client/user, message)
	if(!config.word_filter_regex)
		return TRUE

	if(config.word_filter_regex.Find(message))
		to_chat(user,
			html = "\n<font color='red' size='4'><b>-- Word Filter Message --</b></font>",
			)
		to_chat(user,
			type = MESSAGE_TYPE_ADMINPM,
			html = "\n<font color='red' size='4'><b>Your message has been automatically filtered due to its contents. Trying to circumvent this filter will get you banned.</b></font>",
			)
		SEND_SOUND(user, sound('sound/effects/adminhelp_new.ogg'))
		log_admin("[user?.ckey] triggered the chat filter with the following message: [message].")
		return FALSE

	return TRUE

///Shows custom speech bubbles for screaming, *warcry etc.
/mob/living/proc/show_speech_bubble(list/viewers, bubble_image, looping_bubble = FALSE, bubble_prefix = FALSE, animated = TRUE, image/speech_bubble)
	var/list/speech_bubble_recipients = list()
	for(var/mob/listener in viewers)
		if(listener.client)
			speech_bubble_recipients.Add(listener.client)
	if(!speech_bubble)
		if(bubble_prefix)
			speech_bubble = image('icons/mob/effects/talk.dmi', src, "[bubble_icon][bubble_image]", TYPING_LAYER)
		else
			speech_bubble = image('icons/mob/effects/talk.dmi', src, "[bubble_image]", TYPING_LAYER)

	speech_bubble.pixel_x = bubble_icon_x_offset
	speech_bubble.pixel_y = bubble_icon_y_offset
	speech_bubble.appearance_flags = RESET_TRANSFORM
	speech_bubble.plane = ABOVE_GAME_PLANE

	if(animated)
		INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(flick_overlay_to_clients), speech_bubble, speech_bubble_recipients, 3 SECONDS)
	else
		overlays += speech_bubble

	if(!looping_bubble)
		addtimer(CALLBACK(src, PROC_REF(remove_speech_bubble), speech_bubble), 3 SECONDS)

/mob/living/proc/remove_speech_bubble(mutable_appearance/speech_bubble, list_of_mobs)
	overlays -= speech_bubble

/* RUCM CHANGE
/mob/living/say(message, datum/language/speaking = null, verb="says", alt_name="", italics = FALSE, message_range = GLOB.world_view_size, sound/speech_sound, sound_vol, nolog = 0, message_mode = null, bubble_type = bubble_icon, langchat_override = null)
*/
//RUCM START
/mob/living/say(message, datum/language/speaking = null, verb="says", alt_name="", italics = FALSE, message_range = GLOB.world_view_size, sound/speech_sound, sound_vol, nolog = 0, message_mode = null, bubble_type = bubble_icon, list/tts_heard_list, langchat_override = null, tts_radio_volume = 0)
//RUCM END
	var/turf/T

	if(!filter_message(src, message))
		return

	if(SEND_SIGNAL(src, COMSIG_LIVING_SPEAK, message, speaking, verb, alt_name, italics, message_range, speech_sound, sound_vol, nolog, message_mode) & COMPONENT_OVERRIDE_SPEAK)
		return

	message = process_chat_markup(message, list("~", "_"))

//RUCM START
	if(!tts_heard_list)
		tts_heard_list = list(list(), list(), list())
	if(SStts.tts_enabled)
		INVOKE_ASYNC(SStts, TYPE_PROC_REF(/datum/controller/subsystem/tts, queue_tts_message), src, message, tts_voice, tts_heard_list, 0, tts_voice_pitch, "", speaking_noise, FALSE, tts_radio_volume, message_range)
//RUCM END

	for(var/dst=0; dst<=1; dst++) //Will run twice if src has a clone
		if(!dst && clone) //Will speak in src's location and the clone's
			T = locate(loc.x + clone.proj_x, loc.y + clone.proj_y, loc.z + clone.proj_z)
		else
			T = get_turf(src)
			dst++ //Only speak once

		//handle nonverbal and sign languages here
		if (speaking)
			if (speaking.flags & NONVERBAL)
				if (prob(30))
					manual_emote(pick(speaking.signlang_verb))

			if (speaking.flags & SIGNLANG)
				say_signlang(message, pick(speaking.signlang_verb), speaking)
				return 1

		var/list/listening = list()
		var/list/listening_obj = list()

		if(HAS_TRAIT(src, TRAIT_LISPING))
			var/old_message = message
			message = lisp_replace(message)
			if(old_message != message)
				verb = "lisps"

		if(T)
			var/list/hearturfs = list()

			for(var/I in hear(message_range, T))
				if(istype(I, /mob/))
					var/mob/M = I
					listening += M
					hearturfs += M.locs[1]
					for(var/obj/hearing_obj in M.contents)
						var/obj/item/clothing/worn_item = hearing_obj
						if((hearing_obj.flags_atom & USES_HEARING) || ((istype(worn_item) && worn_item.accessories)))
							listening_obj |= hearing_obj
							for(var/obj/item/interior_object in hearing_obj.contents)
								if(HAS_TRAIT(interior_object, TRAIT_HEARS_FROM_CONTENTS))
									listening_obj |= interior_object
				else if(istype(I, /obj/structure/surface))
					var/obj/structure/surface/table = I
					hearturfs += table.locs[1]
					for(var/obj/hearing_obj in table.contents)
						if(hearing_obj.flags_atom & USES_HEARING)
							listening_obj |= hearing_obj
				else if(istype(I, /obj/))
//RUCM START
					if(istype(I, /obj/vehicle/walker))
						var/obj/vehicle/walker/vessel = I
						if(vessel.seats[VEHICLE_DRIVER])
							listening |= vessel.seats[VEHICLE_DRIVER]
						continue
//RUCM END
					var/obj/hearing_obj = I
					hearturfs += hearing_obj.locs[1]
					if(hearing_obj.flags_atom & USES_HEARING)
						listening_obj |= hearing_obj
						for(var/obj/item/interior_object in hearing_obj.contents)
							if(HAS_TRAIT(interior_object, TRAIT_HEARS_FROM_CONTENTS))
								listening_obj |= interior_object


			for(var/mob/possible_listening_mob as anything in GLOB.player_list)
				if((possible_listening_mob.stat == DEAD || isobserver(possible_listening_mob)) && (possible_listening_mob.client?.prefs?.toggles_chat & CHAT_GHOSTEARS))
					listening |= possible_listening_mob
					continue
				if(possible_listening_mob.loc && (possible_listening_mob.locs[1] in hearturfs))
					listening |= possible_listening_mob

		var/speech_bubble_test = say_test(message)
		show_speech_bubble(listening, speech_bubble_test, bubble_prefix = TRUE)

		var/not_dead_speaker = (stat != DEAD)
		if(not_dead_speaker)
			langchat_speech(message, listening, speaking, additional_styles = langchat_override ? list(langchat_override) : list("langchat"))
		for(var/mob/possible_listening_mob as anything in listening)
/* RUCM CHANGE
			possible_listening_mob.hear_say(message, verb, speaking, alt_name, italics, src, speech_sound, sound_vol, message_mode)
*/
//RUCM START
			possible_listening_mob.hear_say(message, verb, speaking, alt_name, italics, src, speech_sound, sound_vol, tts_heard_list, message_mode)
//RUCM END

		for(var/obj/hearing_obj as anything in listening_obj)
			if(hearing_obj) //It's possible that it could be deleted in the meantime.
/* RUCM CHANGE
				hearing_obj.hear_talk(src, message, verb, speaking, italics)
*/
//RUCM START
				hearing_obj.hear_talk(src, message, verb, speaking, italics, tts_heard_list = tts_heard_list)
//RUCM END

	//used for STUI to stop logging of animal messages and radio
	//if(!nolog)
	//Rather see stuff twice then not at all.

	// Log people differently, first, check if they are human
	if(ishuman(src))
		if(message_mode) // we are talking into a radio
			if(message_mode == "headset") // default value, means general
				message_mode = "General"
			log_say("[name != "Unknown" ? name : "([real_name])"] \[[message_mode]\]: [message] (CKEY: [ckey]) (JOB: [job]) (AREA: [get_area_name(loc)])")
		else // we talk normally
			log_say("[name != "Unknown" ? name : "([real_name])"]: [message] (CKEY: [ckey]) (JOB: [job]) (AREA: [get_area_name(loc)])")
	else
		log_say("[name != "Unknown" ? name : "([real_name])"]: [message] (CKEY: [ckey]) (AREA: [get_area_name(loc)])")

	return 1

/mob/living/proc/say_signlang(message, verb="gestures", datum/language/language)
	for (var/mob/O in viewers(src, null))
		O.hear_signlang(message, verb, language, src)

/obj/effect/speech_bubble
	var/mob/parent

/mob/living/proc/GetVoice()
	return name
