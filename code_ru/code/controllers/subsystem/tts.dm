/datum/config_entry/string/tts_http_url
	protection = CONFIG_ENTRY_LOCKED

/datum/config_entry/string/tts_http_token
	protection = CONFIG_ENTRY_LOCKED|CONFIG_ENTRY_HIDDEN

/datum/config_entry/number/tts_max_concurrent_requests
	config_entry_value = 4
	min_val = 1

/datum/config_entry/number/tts_max_rps
	config_entry_value = 8
	min_val = 1

/datum/config_entry/str_list/tts_voice_men_whitelist
GLOBAL_LIST_EMPTY(tts_voices_men)

/datum/config_entry/str_list/tts_voice_woman_whitelist
GLOBAL_LIST_EMPTY(tts_voices_woman)
GLOBAL_LIST_EMPTY(tts_voices_human)

/datum/config_entry/str_list/tts_voice_synth_whitelist
GLOBAL_LIST_EMPTY(tts_voices_synth)

/datum/config_entry/str_list/tts_voice_xeno_whitelist
GLOBAL_LIST_EMPTY(tts_voices_xeno)

/datum/config_entry/string/tts_announce_voice
/datum/config_entry/string/tts_mech_voice

SUBSYSTEM_DEF(tts)
	name = "Text To Speech"
	wait = 0.05 SECONDS
	init_order = 84
	priority = 153
	runlevels = RUNLEVEL_LOBBY | RUNLEVEL_SETUP | RUNLEVEL_GAME | RUNLEVEL_POSTGAME

	/// Synthesis is shared, but delivery and timing are per utterance.
	var/datum/tts_queue/synthesis

	/// Speakers mapped to their ordered lists of /datum/tts_request.
	var/list/queued_tts_messages = list()

	/// TTS audio files that are being processed on when to be played.
	var/list/current_processing_tts_messages = list()

	/// HTTP requests that are being processed to see if they've been finished
	var/list/current_processing_http_messages = list()

	/// A list of available speakers, which are string identifiers of the TTS voices that can be used to generate TTS messages.
	var/list/available_speakers = list()
	/// Public catalog fields for the voice picker, indexed by speaker ID.
	var/list/voice_metadata = list()
	var/list/pronunciations = list()

	/// Whether TTS is enabled or not
	var/tts_enabled = FALSE
	/// Whether the TTS engine supports pitch adjustment or not.
	var/pitch_enabled = FALSE

	/// TTS messages won't play if requests took longer than this duration of time.
	var/message_timeout = 7 SECONDS

	/// Average time from enqueue to HTTP completion, in deciseconds.
	var/average_tts_messages_time = 0

/datum/controller/subsystem/tts/vv_edit_var(var_name, var_value)
	// tts being enabled depends on whether it actually exists
	if(NAMEOF(src, tts_enabled) == var_name)
		return FALSE
	return ..()

/datum/controller/subsystem/tts/stat_entry(msg)
	if(synthesis)
		msg = "Active:[length(synthesis.active)]|Standby:[length(synthesis.waiting.L)]|Avg:[average_tts_messages_time]|Hits:[synthesis.cache_hits]|Joined:[synthesis.joined]|429:[synthesis.rate_limited]"
	return ..()

/datum/controller/subsystem/tts/Shutdown()
	tts_enabled = FALSE
	for(var/datum/tts_audio/audio in synthesis?.active)
		UNTIL(audio.request.is_complete())
	if(fexists("tmp/tts/"))
		fdel("tmp/tts/")

/// Establishes (or re-establishes) a connection to the TTS server and updates the list of available speakers.
/// This is blocking, so be careful when calling.
/datum/controller/subsystem/tts/proc/establish_connection_to_tts()
	var/datum/http_request/request = new()
	request.prepare(RUSTG_HTTP_METHOD_GET, "[CONFIG_GET(string/tts_http_url)]/speakers", "")
	request.begin_async()
	UNTIL(request.is_complete())
	var/datum/http_response/response = request.into_response()
	if(response.errored || response.status_code != 200)
		stack_trace(response.error)
		return FALSE
	var/list/temp_speakers = json_decode(response.body)?["voices"]
	available_speakers = list()
	voice_metadata = list()
	for(var/list/speaker as anything in temp_speakers)
		var/list/ids = speaker["speakers"]
		if(!islist(ids) || !length(ids))
			continue
		var/id = ids[1]
		if(!istext(id) || !length(id) || voice_metadata[id])
			continue
		available_speakers += id
		voice_metadata[id] = list(
			"id" = id,
			"category" = speaker["source"] || "Other",
			"gender" = speaker["gender"] || "unknown",
		)

	tts_enabled = TRUE
	var/list/men = CONFIG_GET(str_list/tts_voice_men_whitelist)
	var/list/women = CONFIG_GET(str_list/tts_voice_woman_whitelist)
	// A missing second whitelist must not unlock the entire catalog.
	if(length(men) || length(women))
		GLOB.tts_voices_men = available_speakers & (men || list())
		GLOB.tts_voices_woman = available_speakers & (women || list())
		GLOB.tts_voices_human = GLOB.tts_voices_men | GLOB.tts_voices_woman
	else
		GLOB.tts_voices_men = available_speakers
		GLOB.tts_voices_woman = available_speakers
		GLOB.tts_voices_human = available_speakers
	if(length(CONFIG_GET(str_list/tts_voice_synth_whitelist)))
		GLOB.tts_voices_synth = available_speakers & CONFIG_GET(str_list/tts_voice_synth_whitelist)
	else
		GLOB.tts_voices_synth = available_speakers
	if(length(CONFIG_GET(str_list/tts_voice_xeno_whitelist)))
		GLOB.tts_voices_xeno = available_speakers & CONFIG_GET(str_list/tts_voice_xeno_whitelist)
	else
		GLOB.tts_voices_xeno = available_speakers

/* No pitch in our tts
	var/datum/http_request/request_pitch = new()
	request_pitch.prepare(RUSTG_HTTP_METHOD_GET, "[CONFIG_GET(string/tts_http_url)]/pitch-available", "")
	request_pitch.begin_async()
	UNTIL(request_pitch.is_complete())
	var/datum/http_response/response_pitch = request_pitch.into_response()
	if(response_pitch.errored || response_pitch.status_code != 200)
		if(response_pitch.errored)
			stack_trace(response.error)
		pitch_enabled = FALSE
*/
	rustg_file_write(json_encode(available_speakers), "data/cached_tts_voices.json")
	rustg_file_write("rustg HTTP requests can't write to folders that don't exist, so we need to make it exist.", "tmp/tts/init.txt")
	return TRUE

/datum/controller/subsystem/tts/Initialize()
	if(!CONFIG_GET(string/tts_http_url))
		return SS_INIT_NO_NEED

	synthesis = new(CONFIG_GET(number/tts_max_concurrent_requests), CONFIG_GET(number/tts_max_rps))
	load_pronunciations()
	if(!establish_connection_to_tts())
		return SS_INIT_FAILURE
	return SS_INIT_SUCCESS

/datum/controller/subsystem/tts/proc/load_pronunciations()
	var/path = "[global.config.directory]/tts_replacements.json"
	if(!fexists(path))
		path = "config/example/tts_replacements.json"
	if(!fexists(path))
		return
	var/list/groups
	try
		groups = json_decode(file2text(path))
	catch(var/exception/error)
		log_config("Could not read TTS dictionary [path]: [error]")
		return
	if(!islist(groups))
		return
	for(var/group in groups)
		if(!istext(group) || !islist(groups[group]))
			continue
		var/list/entries = groups[group]
		for(var/word in entries)
			if(istext(word) && istext(entries[word]) && length(entries[word]))
				pronunciations[lowertext(word)] = entries[word]

/proc/tts_pronounce_word(word)
	var/key = lowertext(word)
	// These abbreviations also occur as common Russian words.
	if((key == "об" || key == "со" || key == "ко" || key == "хо") && word != uppertext(word))
		return word
	return SStts.pronunciations[key] || word

/// Only random assignment depends on the character's gender.
/datum/controller/subsystem/tts/proc/resolve_human_voice(preferred, character_gender)
	if(preferred in GLOB.tts_voices_human)
		return preferred
	var/list/random_pool = character_gender == MALE ? GLOB.tts_voices_men : GLOB.tts_voices_woman
	return resolve_voice(null, length(random_pool) ? random_pool : GLOB.tts_voices_human)

/// Resolve the voice on the mob. Never write a temporary fallback into preferences.
/datum/controller/subsystem/tts/proc/resolve_voice(preferred, list/voices, current_voice = null)
	if(!length(voices))
		return null
	if(preferred in voices)
		return preferred
	// Updating a xeno designation should not reroll its fallback voice.
	if(current_voice in voices)
		return current_voice
	return pick(voices)

/datum/controller/subsystem/tts/proc/play_tts(target, list/listeners, sound/audio, volume, channel, datum/tts_request/speech)
	if(!length(listeners))
		return
	for(var/mob/receiver in listeners)
		var/datum/preferences/prefs = receiver.client?.prefs
		if(!prefs || prefs.tts_mode != TTS_SOUND_ENABLED || !prefs.volume_preferences[VOLUME_TTS])
			continue
		var/gain = prefs.tts_volumes[channel]
		if(!gain)
			continue
		if(channel == TTS_RADIO)
			if(prefs.tts_radio_mode == TTS_RADIO_OFF)
				continue
			if(prefs.tts_radio_mode == TTS_RADIO_COMMAND && listeners[receiver] < RADIO_VOLUME_IMPORTANT)
				continue
		if(channel == TTS_HIVEMIND && !(prefs.tts_hive_roles & speech.hive_role))
			continue
		// Global ghost chat is not permission to hear remote speech.
		if(isobserver(receiver) || receiver.stat == DEAD)
			if(channel == TTS_HIVEMIND)
				if(!(prefs.toggles_chat & CHAT_GHOSTHIVEMIND))
					continue
			else if(channel == TTS_ANNOUNCEMENTS)
				if(!(prefs.toggles_sound & SOUND_OBSERVER_ANNOUNCEMENTS))
					continue
			else if(!speech || !speech.can_ghost_hear(receiver, get_turf(target), channel == TTS_RADIO))
				continue
		// soundOutput applies the master TTS volume once.
		playsound_client(receiver.client, audio, channel == TTS_LOCAL ? target : null, volume * gain, vol_cat = VOLUME_TTS)

/datum/controller/subsystem/tts/proc/dequeue_speech(datum/target, list/messages)
	var/datum/tts_request/speech = popleft(messages)
	if(speech.audio)
		speech.audio.pending_playbacks--
	if(!length(messages))
		queued_tts_messages -= target

/datum/controller/subsystem/tts/fire(resumed)
	if(!tts_enabled)
		flags |= SS_NO_FIRE
		return

	if(!resumed)
		if(length(synthesis.cleaned_text) && world.time >= synthesis.clear_text_at)
			synthesis.cleaned_text.Cut()
		if(!length(synthesis.active) && !length(synthesis.waiting.L) && !length(queued_tts_messages))
			return
		current_processing_http_messages = synthesis.active.Copy()
		current_processing_tts_messages = queued_tts_messages.Copy()

	var/list/processing_messages = current_processing_http_messages
	while(processing_messages.len)
		var/datum/tts_audio/audio = processing_messages[processing_messages.len]
		processing_messages.len--
		if(!audio.request.is_complete())
			continue

		average_tts_messages_time = MC_AVERAGE(average_tts_messages_time, world.time - audio.start_time)
		synthesis.finish(audio, audio.request.into_response())
		if(MC_TICK_CHECK)
			return

	while(length(synthesis.waiting.L))
		var/datum/tts_audio/next_audio = synthesis.take_next(REALTIMEOFDAY, message_timeout)
		if(!next_audio)
			break
		next_audio.start()
		if(MC_TICK_CHECK)
			return

	var/list/processing_tts_messages = current_processing_tts_messages
	while(processing_tts_messages.len)
		if(MC_TICK_CHECK)
			return

		var/datum/tts_target = processing_tts_messages[processing_tts_messages.len]
		var/list/data = processing_tts_messages[tts_target]
		processing_tts_messages.len--
		if(QDELETED(tts_target))
			for(var/datum/tts_request/speech as anything in data)
				if(speech.audio)
					speech.audio.pending_playbacks--
			queued_tts_messages -= tts_target
			continue

		var/datum/tts_request/current_target = data[1]
		var/datum/tts_audio/clip = current_target.audio
		// An empty entry reserves the speaker until the previous line finishes.
		if(current_target.when_to_play > world.time)
			continue
		if(!clip)
			dequeue_speech(tts_target, data)
			continue

		// Time waiting for a previous line to finish does not count towards the timeout.
		var/timeout_start = current_target.when_to_play || current_target.start_time
		if(clip.failed || timeout_start + message_timeout < world.time)
			dequeue_speech(tts_target, data)
			continue
		if(!clip.audio_file)
			continue

		var/sound/audio_file = new(clip.audio_file)
		if(current_target.local)
			var/client/previewer = current_target.target
			if(previewer.prefs?.volume_preferences[VOLUME_TTS])
				playsound_client(previewer, audio_file, null, 60, vol_cat = VOLUME_TTS)
		else
			if(current_target.announcement)
				play_tts(null, current_target.listeners[1], audio_file, 100, TTS_ANNOUNCEMENTS)
			else
				if(current_target.start_noise)
					playsound(tts_target, current_target.start_noise, 5, TRUE)
				var/turf/turf_source = get_turf(tts_target)
				if(turf_source)
					play_tts(turf_source, current_target.listeners[1], audio_file, current_target.volume_offset + 60, TTS_LOCAL, current_target)
					play_tts(tts_target, current_target.listeners[2], audio_file, current_target.volume_offset + 30, TTS_RADIO, current_target)
					play_tts(tts_target, current_target.listeners[3], audio_file, current_target.volume_offset + 30, TTS_HIVEMIND, current_target)
			if(length(data) == 1)
				data += new /datum/tts_request()
			var/datum/tts_request/next_target = data[2]
			next_target.when_to_play = world.time + clip.audio_length
		dequeue_speech(tts_target, data)

/datum/controller/subsystem/tts/proc/queue_tts_message(datum/target, message, speaker, list/listeners, volume_offset = 0, pitch = 0, special_filters = "", start_noise = null, local = FALSE, speech_range = GLOB.world_view_size, hive_role = 0)
	if(!tts_enabled || !message || QDELETED(target) || !(speaker in available_speakers))
		return

	var/datum/tts_audio/audio = synthesis.get_audio(message, speaker, pitch, special_filters)
	if(!audio)
		return

	var/datum/tts_request/current_request = new(audio, target, listeners, volume_offset, start_noise, local, special_filters == "announce")
	current_request.hive_role = hive_role

	if(!local && isatom(target))
		current_request.speech_origin = get_turf(target)
		current_request.speech_range = speech_range

	var/list/player_queued_tts_messages = queued_tts_messages[target]
	if(!player_queued_tts_messages)
		player_queued_tts_messages = list()
		queued_tts_messages[target] = player_queued_tts_messages
	if(length(player_queued_tts_messages) == 1)
		var/datum/tts_request/previous = player_queued_tts_messages[1]
		if(!previous.audio)
			current_request.when_to_play = max(world.time, previous.when_to_play)
			player_queued_tts_messages[1] = current_request
			return
	player_queued_tts_messages += current_request

/// Per-utterance delivery state, never shared with another speaker.
/datum/tts_request
	var/datum/tts_audio/audio
	var/datum/target
	/// The people who are going to hear this TTS message
	/// Does nothing if local is set to TRUE
	var/list/listeners
	/// The volume offset to play this TTS at.
	var/volume_offset = 0
	/// Whether this TTS message should be sent to the target only or not.
	var/local = FALSE
	var/announcement = FALSE
	var/hive_role = 0
	/// Where the line was spoken, before asynchronous synthesis.
	var/turf/speech_origin
	var/speech_range
	/// The time at which this request was started
	var/start_time

	/// When the audio file should play at the minimum
	var/when_to_play = 0
	/// Sfx to play when the voice is ready to play.
	var/start_noise

BSQL_PROTECT_DATUM(/datum/tts_request)

/datum/tts_request/New(datum/tts_audio/audio, target, list/listeners, volume_offset = 0, start_noise = null, local = FALSE, announcement = FALSE)
	. = ..()
	src.audio = audio
	if(audio)
		audio.pending_playbacks++
	src.target = target
	src.listeners = listeners
	src.volume_offset = volume_offset
	src.start_noise = start_noise
	src.local = local
	src.announcement = announcement
	start_time = world.time

/// The speaker or observer can change decks while the audio is pending.
/datum/tts_request/proc/can_ghost_hear(mob/receiver, turf/current_source, via_radio)
	var/turf/listener = get_turf(receiver)
	if(!listener || !speech_origin || !current_source)
		return FALSE
	if(listener.z != speech_origin.z || listener.z != current_source.z)
		return FALSE
	if(via_radio)
		return TRUE
	return get_dist(listener, speech_origin) <= speech_range && get_dist(listener, current_source) <= speech_range

#define TTS_CACHE_LIFETIME (30 SECONDS)

/// One synthesis job per distinct API query. Never retain speakers or listeners here.
/datum/tts_audio
	var/key
	var/query
	var/message_length
	var/start_time
	var/last_requested
	var/datum/http_request/request
	var/audio_file
	var/audio_length = 0
	var/failed = FALSE
	var/pending_playbacks = 0

BSQL_PROTECT_DATUM(/datum/tts_audio)

/datum/tts_audio/proc/start()
	// TGS may have removed the temporary directory since initialization.
	if(!fexists("tmp/tts/init.txt"))
		rustg_file_write("", "tmp/tts/init.txt")
	var/list/headers = list(
		"Content-Type" = "application/json",
		"Authorization" = "Bearer [CONFIG_GET(string/tts_http_token)]",
	)
	request = new()
	request.prepare(RUSTG_HTTP_METHOD_GET, "[CONFIG_GET(string/tts_http_url)]?[query]", null, headers, "tmp/tts/[key].ogg")
	query = null
	request.begin_async()

/proc/cmp_word_length_asc(datum/tts_audio/a, datum/tts_audio/b)
	return b.message_length - a.message_length

/datum/tts_queue
	var/datum/heap/waiting
	var/list/active = list()
	/// Includes waiting, in-flight and completed audio, but never failed requests.
	var/list/by_key = list()
	/// Reuse normalized input across voices during bursts, then discard the text.
	var/list/cleaned_text = list()
	var/clear_text_at = 0
	var/max_concurrent_requests
	var/max_rps
	var/list/request_starts = list()
	var/cache_hits = 0
	var/joined = 0
	var/rate_limited = 0

BSQL_PROTECT_DATUM(/datum/tts_queue)

/datum/tts_queue/New(max_concurrent_requests, max_rps)
	. = ..()
	src.max_concurrent_requests = max_concurrent_requests
	src.max_rps = max_rps
	waiting = new /datum/heap(GLOBAL_PROC_REF(cmp_word_length_asc))

/datum/tts_queue/proc/get_audio(message, speaker, pitch, special_filters)
	var/static/regex/ignored = regex(@{"[+=~&*%:;_/.,!?—'`"\n(){}<>\[\]\t$#@^№|�\\-]"}, "g")
	var/input_text = copytext_char(message, 1, 501)
	message = cleaned_text[input_text]
	if(isnull(message))
		var/static/regex/words = regex(@{"[a-zA-Zа-яА-ЯёЁ0-9]+(?:-[a-zA-Zа-яА-ЯёЁ0-9]+)*"}, "g")
		message = input_text
		if(length(SStts.pronunciations))
			message = replacetext_char(message, words, GLOBAL_PROC_REF(tts_pronounce_word))
		message = copytext_char(trim(ignored.Replace(message, " ")), 1, 501)
		if(!length(cleaned_text))
			clear_text_at = world.time + 1 SECONDS
		cleaned_text[input_text] = message
	if(!length(message))
		return null

	var/query = "speaker=[url_encode(speaker)]&effect=[url_encode(special_filters)]&pitch=[pitch]&ext=ogg&text=[url_encode(message)]"
	var/key = sha1(query)
	var/datum/tts_audio/audio = by_key[key]
	if(audio)
		if(!audio.audio_file)
			audio.last_requested = world.time
			joined++
			return audio
		if(fexists(audio.audio_file))
			cache_hits++
			return audio
		// A TGS update removed the cached file.
		audio.failed = TRUE

	audio = new()
	audio.key = key
	audio.query = query
	audio.message_length = length(message)
	audio.start_time = world.time
	audio.last_requested = world.time
	by_key[key] = audio
	waiting.insert(audio)
	return audio

/// Reserve a slot only when a new HTTP request is about to start.
/datum/tts_queue/proc/take_next(now, message_timeout)
	while(length(waiting.L))
		var/datum/tts_audio/audio = waiting.L[1]
		if(!audio.pending_playbacks || audio.last_requested + message_timeout < world.time)
			waiting.pop()
			audio.failed = TRUE
			by_key -= audio.key
			continue
		if(length(active) >= max_concurrent_requests)
			return null
		while(length(request_starts) && request_starts[1] + 1 SECONDS <= now)
			popleft(request_starts)
		if(length(request_starts) >= max_rps)
			return null
		request_starts += now
		waiting.pop()
		active += audio
		return audio
	return null

/datum/tts_queue/proc/finish(datum/tts_audio/audio, datum/http_response/response)
	active -= audio
	var/path = audio.request.output_file
	audio.request = null
	if(response.errored || response.status_code != 200 || !fexists(path))
		if(response.status_code == 429)
			rate_limited++
		audio.failed = TRUE
		by_key -= audio.key
		if(fexists(path))
			fdel(path)
		return

	audio.audio_file = path
	audio.audio_length = text2num(response.headers?["audio-length"] || "0") * 10
	addtimer(CALLBACK(src, PROC_REF(expire), audio), TTS_CACHE_LIFETIME)

/datum/tts_queue/proc/expire(datum/tts_audio/audio)
	if(by_key[audio.key] != audio)
		return
	// A long line ahead of this one may still be playing.
	if(audio.pending_playbacks)
		addtimer(CALLBACK(src, PROC_REF(expire), audio), TTS_CACHE_LIFETIME)
		return
	by_key -= audio.key
	if(fexists(audio.audio_file))
		fdel(audio.audio_file)

#undef TTS_CACHE_LIFETIME

//////////////////////
//datum/heap object
//////////////////////

/datum/heap
	var/list/L
	var/cmp

/datum/heap/New(compare)
	L = new()
	cmp = compare

/datum/heap/Destroy(force, ...)
	for(var/i in L) // because this is before the list helpers are loaded
		qdel(i)
	L = null
	return ..()

/datum/heap/proc/is_empty()
	return !length(L)

//insert and place at its position a new node in the heap
/datum/heap/proc/insert(A)

	L.Add(A)
	swim(length(L))

//removes and returns the first element of the heap
//(i.e the max or the min dependant on the comparison function)
/datum/heap/proc/pop()
	if(!length(L))
		return 0
	. = L[1]

	L[1] = L[length(L)]
	L.Cut(length(L))
	if(length(L))
		sink(1)

//Get a node up to its right position in the heap
/datum/heap/proc/swim(index)
	var/parent = round(index * 0.5)

	while(parent > 0 && (call(cmp)(L[index],L[parent]) > 0))
		L.Swap(index,parent)
		index = parent
		parent = round(index * 0.5)

//Get a node down to its right position in the heap
/datum/heap/proc/sink(index)
	var/g_child = get_greater_child(index)

	while(g_child > 0 && (call(cmp)(L[index],L[g_child]) < 0))
		L.Swap(index,g_child)
		index = g_child
		g_child = get_greater_child(index)

//Returns the greater (relative to the comparison proc) of a node children
//or 0 if there's no child
/datum/heap/proc/get_greater_child(index)
	if(index * 2 > length(L))
		return 0

	if(index * 2 + 1 > length(L))
		return index * 2

	if(call(cmp)(L[index * 2],L[index * 2 + 1]) < 0)
		return index * 2 + 1
	else
		return index * 2

//Replaces a given node so it verify the heap condition
/datum/heap/proc/resort(A)
	var/index = L.Find(A)

	swim(index)
	sink(index)

/datum/heap/proc/List()
	. = L.Copy()

/mob
	/// Text to speech voice. Set to null if no voice.
	var/tts_voice
	/// Text to speech pitch. Used to determine the pitch of the voice.
	var/tts_voice_pitch = 0

	var/speaking_noise
	var/has_tts_voice = TRUE

/datum/preferences
	var/human_voice = "Random"
	var/human_voice_pitch = 0
	var/xeno_voice = "Random"
	var/xeno_pitch = 0
	var/synth_voice = "Random"
	var/synth_pitch = 0
	var/tts_mode = TTS_SOUND_ENABLED
	COOLDOWN_DECLARE(tts_test_cooldown)

/datum/species
	/// Whether they have a TTS voice or not.
	var/has_tts_voice = TRUE

/datum/species/synthetic/gen_two/gen_one/working_joe
	has_tts_voice = FALSE

/datum/species/yautja
	has_tts_voice = FALSE

/mob/living/carbon/xenomorph
	speaking_noise = "alien_talk"
