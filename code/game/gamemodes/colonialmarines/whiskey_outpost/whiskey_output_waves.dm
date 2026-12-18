/* RUCM CHANGE
#define WO_SPAWN_MULTIPLIER 0.9
*/
#define WO_SCALED_WAVE 1
#define WO_STATIC_WAVE 2

//SPAWN XENOS
/datum/game_mode/whiskey_outpost/proc/spawn_whiskey_outpost_xenos(datum/whiskey_outpost_wave/wave_data)
	if(!istype(wave_data))
		return

	var/datum/hive_status/hive = GLOB.hive_datum[XENO_HIVE_NORMAL]
	hive.hive_flags |= XENO_SLASH_ALLOW_ALL //Allows harm intent for aliens
	var/xenos_to_spawn
/* RUCM CHANGE
	if(wave_data.wave_type == WO_SCALED_WAVE)
		xenos_to_spawn = max(count_marines(SSmapping.levels_by_trait(ZTRAIT_GROUND)),5) * wave_data.scaling_factor * WO_SPAWN_MULTIPLIER
	else
		xenos_to_spawn = wave_data.number_of_xenos * WO_SPAWN_MULTIPLIER
*/
//RUCM START
	// Keep the opening wave small, then scale small squads as ten defenders.
	var/min_defenders = xeno_wave == 1 ? 5 : 10
	var/defenders = max(count_marines(SSmapping.levels_by_trait(ZTRAIT_GROUND)), min_defenders)
	if(wave_data.wave_type == WO_SCALED_WAVE)
		xenos_to_spawn = ceil(defenders * wave_data.scaling_factor) + 1
	else if(wave_data.wave_number == 7)
		// Keep the reinforcement wave short for small squads.
		xenos_to_spawn = min(wave_data.number_of_xenos, ceil(defenders / 4) + 1)
	else
		// Scale the final waves together to preserve the relative size of each variant.
		xenos_to_spawn = ceil(wave_data.number_of_xenos * min(defenders + 2, 30) / 30)
	xenos_to_spawn++
	if(xeno_wave > 1)
		xenos_to_spawn = round(xenos_to_spawn * WO_AI_WAVE_MULTIPLIER)
//RUCM END

	spawn_next_wave = wave_data.wave_delay

	if(wave_data.wave_number == 1)
/* RUCM CHANGE
		call(/datum/game_mode/whiskey_outpost/proc/disablejoining)()

	while(xenos_to_spawn-- > 0)
		xeno_pool += pick(wave_data.wave_castes) // Adds the wave's xenos to the current pool
*/
//RUCM START
		disablejoining()

	if(!length(xeno_spawns) || !length(wave_data.wave_castes))
		message_admins("Whiskey Outpost wave [xeno_wave] has no spawn points or castes.")
		return
	if(xenos_to_spawn <= 0)
		return
	hive.hive_flags |= XENO_CONSTRUCTION_QUEEN
	hive.hive_flags &= ~(XENO_CONSTRUCTION_NORMAL|XENO_CONSTRUCTION_LEADERS)
	wo_ai_groups += list(list(xeno_wave, wave_data.wave_castes, xenos_to_spawn, FALSE))
	if(!wo_ai_running)
		wo_ai_running = TRUE
		deploy_wo_bots()
//RUCM END

//RUCM START
/datum/game_mode/whiskey_outpost/proc/deploy_wo_bots()
	if(SSticker.mode != src || finished || round_finished || !SSticker.IsRoundInProgress())
		wo_ai_groups.Cut()
		wo_ai_running = FALSE
		return

	// Four per half-second. Occupied tiles and a full AI registry do not consume spawns.
	var/list/points = xeno_spawns.Copy()
	var/budget = WO_AI_BATCH_SIZE
	while(length(wo_ai_groups) && length(points) && budget > 0 && length(SSxeno_ai.ai_mobs) < SSxeno_ai.max_active_bots)
		var/turf/spot = pick_n_take(points)
		if(!spot || is_blocked_turf(spot) || istype(spot, /turf/open/space))
			continue
		var/list/group = wo_ai_groups[1]
		var/wave_id = group[WO_AI_GROUP_WAVE]
		var/caste_name = pick(group[WO_AI_GROUP_CASTES])
		budget--
		var/mob/living/carbon/xenomorph/alien = spawn_ai_xeno(spot, caste_name)
		if(!alien)
			continue
		alien.nocrit(wave_id)
		var/datum/xeno_ai_brain/xeno/brain = alien.server_xeno_ai
		// Only wave bots seek distant defenders from the southern edge of the map.
		brain.ai_range = max(world.maxx, world.maxy)
		brain.path_budget = WO_AI_PATH_LIMIT
		brain.wave_mode = src
		if(!group[WO_AI_GROUP_ANNOUNCED])
			group[WO_AI_GROUP_ANNOUNCED] = TRUE
			announce_dchat("Whiskey Outpost wave [wave_id] has arrived. Use Join as Xeno to take control of a living AI xenomorph.")
		group[WO_AI_GROUP_LEFT]--
		if(group[WO_AI_GROUP_LEFT] <= 0)
			wo_ai_groups.Cut(1, 2)

	wo_ai_running = length(wo_ai_groups) > 0
	if(wo_ai_running)
		addtimer(CALLBACK(src, PROC_REF(deploy_wo_bots)), 0.5 SECONDS)

/datum/game_mode/whiskey_outpost/proc/wo_available_xeno(mob/living/carbon/xenomorph/alien)
	if(QDELETED(alien) || isfacehugger(alien) || islesserdrone(alien) || alien.client || alien.stat == DEAD || alien.aghosted || (alien in wo_transfers))
		return FALSE
	if(!(alien in GLOB.living_xeno_list) || finished || SSticker.mode != src || !SSticker.IsRoundInProgress())
		return FALSE
	var/area/location_area = get_area(alien)
	if(should_block_game_interaction(alien) && (!location_area || !(location_area.flags_area & AREA_ALLOW_XENO_JOIN)))
		return FALSE
	if(alien.server_xeno_ai)
		return alien.server_xeno_ai.can_control()
	// Disconnected players retain the original grace period.
	return alien.away_timer >= (islarva(alien) ? XENO_LEAVE_TIMER_LARVA : XENO_LEAVE_TIMER)
//RUCM END

/* RUCM CHANGE
/datum/game_mode/whiskey_outpost/attempt_to_join_as_xeno(mob/xeno_candidate, instant_join = 0)
	var/list/available_xenos = list()
	var/list/unique_xenos = list()

	for(var/mob/living/carbon/xenomorph/X as anything in GLOB.living_xeno_list)
		var/area/A = get_area(X)
		if(should_block_game_interaction(X) && (!A || !(A.flags_area & AREA_ALLOW_XENO_JOIN)) || X.aghosted)
			continue //xenos on admin z level and aghosted ones don't count
		if(istype(X) && !X.client)
			if((X.away_timer >= XENO_LEAVE_TIMER) || (islarva(X) && X.away_timer >= XENO_LEAVE_TIMER_LARVA))
				available_xenos += X

	for(var/name in xeno_pool)
		if(!(name in unique_xenos))
			unique_xenos += name

	available_xenos += unique_xenos

	if(!length(available_xenos))
		to_chat(xeno_candidate, SPAN_WARNING("There aren't any available xenomorphs."))
		return FALSE

	var/userInput = tgui_input_list(usr, "Available Xenomorphs", "Join as Xeno", available_xenos, theme="hive_status")

	if(!xeno_candidate)
		return FALSE

	if(GLOB.RoleAuthority.castes_by_name[userInput])
		if(!(userInput in xeno_pool))
			to_chat(xeno_candidate, SPAN_WARNING("The caste type you chose was occupied by someone else."))
			return FALSE
		var/spawn_loc = pick(xeno_spawns)
		var/xeno_type = GLOB.RoleAuthority.get_caste_by_text(userInput)
		var/mob/living/carbon/xenomorph/new_xeno = new xeno_type(spawn_loc)
		new_xeno.hive.hive_flags |= XENO_CONSTRUCTION_QUEEN
		new_xeno.hive.hive_flags &= ~(XENO_CONSTRUCTION_NORMAL|XENO_CONSTRUCTION_LEADERS)
		new_xeno.nocrit(xeno_wave)
		xeno_pool -= userInput
		if(isnewplayer(xeno_candidate))
			var/mob/new_player/new_player_mob = xeno_candidate
			new_player_mob.close_spawn_windows()
			new_player_mob.spawning = TRUE
		if(transfer_xeno(xeno_candidate, new_xeno))
			return TRUE
	else
		if(!isxeno(userInput))
			return FALSE

		var/mob/living/carbon/xenomorph/new_xeno = userInput
		if(!(new_xeno in GLOB.living_xeno_list) || new_xeno.stat == DEAD)
			to_chat(xeno_candidate, SPAN_WARNING("You cannot join if the xenomorph is dead."))
			return FALSE

		if(new_xeno.client)
			to_chat(xeno_candidate, SPAN_WARNING("That xenomorph has been occupied."))
			return FALSE

		if(!xeno_bypass_timer)
			if((!islarva(new_xeno) && new_xeno.away_timer < XENO_LEAVE_TIMER) || (islarva(new_xeno) && new_xeno.away_timer < XENO_LEAVE_TIMER_LARVA))
				var/to_wait = XENO_LEAVE_TIMER - new_xeno.away_timer
				if(islarva(new_xeno))
					to_wait = XENO_LEAVE_TIMER_LARVA - new_xeno.away_timer
				to_chat(xeno_candidate, SPAN_WARNING("That player hasn't been away long enough. Please wait [to_wait] second\s longer."))
				return FALSE

		if(alert(xeno_candidate, "Everything checks out. Are you sure you want to transfer yourself into [new_xeno]?", "Confirm Transfer", "Yes", "No") == "Yes")
			if(new_xeno.client || !(new_xeno in GLOB.living_xeno_list) || new_xeno.stat == DEAD || !xeno_candidate) // Do it again, just in case
				to_chat(xeno_candidate, SPAN_WARNING("That xenomorph can no longer be controlled. Please try another."))
				return FALSE
		else
			return FALSE

		if(istype(new_xeno) && xeno_candidate && xeno_candidate.client)
			if(isnewplayer(xeno_candidate))
				var/mob/new_player/new_player_mob = xeno_candidate
				new_player_mob.close_spawn_windows()
				new_player_mob.spawning = TRUE
			if(transfer_xeno(xeno_candidate, new_xeno))
				return TRUE
	to_chat(xeno_candidate, "JAS01: Something went wrong, tell a coder.")
*/
//RUCM START
/datum/game_mode/whiskey_outpost/attempt_to_join_as_xeno(mob/xeno_candidate, instant_join = 0)
	if(!xeno_candidate?.client || !check_xeno_late_join(xeno_candidate))
		return FALSE
	var/client/requester = xeno_candidate.client
	var/list/available_xenos = list()
	for(var/mob/living/carbon/xenomorph/alien as anything in GLOB.living_xeno_list)
		if(wo_available_xeno(alien))
			available_xenos += alien
	if(!length(available_xenos))
		to_chat(xeno_candidate, SPAN_WARNING("There aren't any available xenomorphs."))
		return FALSE

	var/mob/living/carbon/xenomorph/chosen = tgui_input_list(xeno_candidate, "Choose a living xenomorph to control", "Join as Xeno", available_xenos, theme = "hive_status")
	if(!chosen || !(chosen in available_xenos) || !requester || requester.mob != xeno_candidate)
		return FALSE
	if(!wo_available_xeno(chosen))
		to_chat(xeno_candidate, SPAN_WARNING("That xenomorph is no longer available."))
		return FALSE
	if(tgui_alert(xeno_candidate, "Take control of [chosen] at its current location?", "Join as Xeno", list("Yes", "No")) != "Yes")
		return FALSE
	if(!requester || !xeno_candidate || requester.mob != xeno_candidate || !check_xeno_late_join(xeno_candidate))
		return FALSE
	if(!wo_available_xeno(chosen))
		to_chat(xeno_candidate, SPAN_WARNING("That xenomorph is no longer available."))
		return FALSE

	// Reserve only after confirmation. COMSIG_MOB_LOGIN releases the AI on successful entry.
	wo_transfers |= chosen
	if(isnewplayer(xeno_candidate))
		var/mob/new_player/lobby_player = xeno_candidate
		lobby_player.close_spawn_windows()
		lobby_player.spawning = TRUE
	var/transferred = transfer_xeno(xeno_candidate, chosen)
	wo_transfers -= chosen
	return transferred
//RUCM END

/datum/whiskey_outpost_wave
	var/wave_number = 1
	var/list/wave_castes = list()
	var/wave_type = WO_SCALED_WAVE
	var/scaling_factor = 1
	var/number_of_xenos = 0 // not used for scaled waves
	var/wave_delay = 200 SECONDS
	var/list/sound_effect = list('sound/voice/alien_distantroar_3.ogg','sound/voice/xenos_roaring.ogg', 'sound/voice/4_xeno_roars.ogg')
	var/list/command_announcement = list()

/datum/whiskey_outpost_wave/wave1
	wave_number = 1
	wave_castes = list(XENO_CASTE_RUNNER, XENO_CASTE_DRONE)
	sound_effect = list('sound/effects/siren.ogg')
	command_announcement = list(
		"We're tracking the creatures that wiped out our patrols. They're heading towards your outpost, multiple small life-signs detected. We're attempting to establish a signal with the USS Alistoun, stand by.",
		"Captain Naiche, 3rd Battalion Command, LV-624 Garrison",
		)
	scaling_factor = 0.3
	wave_delay = 1 MINUTES //Early, quick waves

/datum/whiskey_outpost_wave/wave2
	wave_number = 2
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_DRONE,
	)
	scaling_factor = 0.4
	wave_delay = 1 MINUTES //Early, quick waves

/datum/whiskey_outpost_wave/wave3 //Tier II versions added, but rare
	wave_number = 3
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
	)
	scaling_factor = 0.6
	wave_delay = 1 MINUTES //Early, quick waves

/datum/whiskey_outpost_wave/wave4 //Tier II more common
	wave_number = 4
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
	)
	scaling_factor = 0.7

/datum/whiskey_outpost_wave/wave5 //Reset the spawns so we don't drown in xenos again.
	wave_number = 5
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
	)
	scaling_factor = 0.8

/datum/whiskey_outpost_wave/wave6 //Tier II more common
	wave_number = 6
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_WARRIOR,
	)
	scaling_factor = 0.9

/datum/whiskey_outpost_wave/wave7
	wave_number = 7
	wave_castes = list(XENO_CASTE_BURROWER)
	wave_type = WO_STATIC_WAVE
/* RUCM CHANGE
	number_of_xenos = 4
*/
//RUCM START
	number_of_xenos = 5
//RUCM END
	command_announcement = list(
		"This is First Lieutenant Ike Saker, Executive Officer of Captain Naiche. The Captain is still trying to get off world contact. An engineer platoon managed to destroy the main entrance into this valley; this should give you a short break while the aliens find another way in. We are receiving reports of seismic waves occurring nearby, there might be creatures burrowing underground. Keep an eye on your defenses. I have also received word that marines evacuating from an overrun outpost are coming to reinforce you. I used to be stationed with them, those troops are top notch.",
		"First Lieutenant Ike Saker, 3rd Battalion Command, LV-624 Garrison",
		)

/datum/whiskey_outpost_wave/wave8
	wave_number = 8
	wave_castes = list(
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_HIVELORD,
	)
	sound_effect = list()
	command_announcement = list(
		"Captain Naiche speaking, we've been unsuccessful in establishing offworld communication so far. We're prepping our M402 mortars to destroy the inbound forces on the main road. Stand by for fire support.",
		"Captain Naiche, 3rd Battalion Command, LV-624 Garrison",
		)

/datum/whiskey_outpost_wave/wave9 // Tier II more common, Tier I less common, Early Ravs and Early Boiler (Ideal only 1 boiler)
	wave_number = 9
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_HIVELORD,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_BOILER,
		XENO_CASTE_DESPOILER,
	)
	sound_effect = list('sound/voice/alien_queen_command.ogg')
	command_announcement = list(
		"Our garrison forces are reaching seventy percent casualties. We're losing our grip here. It appears that the vanguard of the hostile force is still approaching, and most of the other Dust Raider platoons have been shattered. We need you to hold.",
		"Captain Naiche, 3rd Battalion Command, LV-624 Garrison",
		)

/datum/whiskey_outpost_wave/wave10
	wave_number = 10
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_HIVELORD,
		XENO_CASTE_WARRIOR,
	)

/datum/whiskey_outpost_wave/wave11
	wave_number = 11
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_HIVELORD,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_WARRIOR,
	)

/datum/whiskey_outpost_wave/wave12
	wave_number = 12
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SENTINEL,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_HIVELORD,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_DESPOILER,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_PRAETORIAN,
		XENO_CASTE_PRAETORIAN,
	)
	command_announcement = list(
		"This is Captain Naiche. Large signatures inbound. We'll try to buy you some time.",
		"Captain Naiche, 3rd Battalion Command, LV-624",
		)

/datum/whiskey_outpost_wave/wave13
	wave_number = 13
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_PRAETORIAN,
		XENO_CASTE_PRAETORIAN,
		XENO_CASTE_CRUSHER,
		XENO_CASTE_CRUSHER,
		XENO_CASTE_DESPOILER,
		XENO_CASTE_DESPOILER,
		XENO_CASTE_HIVELORD,
	)

/datum/whiskey_outpost_wave/wave14
	wave_number = 14
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_LURKER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DRONE,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_WARRIOR,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_RAVAGER,
		XENO_CASTE_PRAETORIAN,
		XENO_CASTE_PRAETORIAN,
		XENO_CASTE_BOILER,
		XENO_CASTE_BOILER,
		XENO_CASTE_DESPOILER,
		XENO_CASTE_DESPOILER,
		XENO_CASTE_CRUSHER,
		XENO_CASTE_CRUSHER,
		XENO_CASTE_HIVELORD,
		XENO_CASTE_BURROWER,
	)
	wave_type = WO_STATIC_WAVE
	number_of_xenos = 50
	command_announcement = list(
		"This is Captain Naiche, we've just succeeded in establishing off-world contact. We're transmitting our coordinates, but it'll take time. Hold for just a little bit longer!",
		"Captain Naiche, 3rd Battalion Command, LV-624 Garrison",
		)

/datum/whiskey_outpost_wave/random
	wave_type = WO_STATIC_WAVE
	wave_number = 15
	number_of_xenos = 50

/datum/whiskey_outpost_wave/random/wave1 //Runner madness
	wave_castes = list(
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RUNNER,
		XENO_CASTE_RAVAGER,
	)

/datum/whiskey_outpost_wave/random/wave2 //Spitter madness
	wave_castes = list(
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_SPITTER,
		XENO_CASTE_PRAETORIAN,
	)
	number_of_xenos = 45

/datum/whiskey_outpost_wave/random/wave3 //Defender madness
	wave_castes = list(
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_DEFENDER,
		XENO_CASTE_CRUSHER,
	)
	number_of_xenos = 30

/datum/whiskey_outpost_wave/random/wave4 //Burrower apocalypse
	wave_castes = list(
		XENO_CASTE_BURROWER,
		XENO_CASTE_BURROWER,
		XENO_CASTE_BURROWER,
		XENO_CASTE_BURROWER,
		XENO_CASTE_BURROWER,
		XENO_CASTE_BURROWER,
		XENO_CASTE_BURROWER,
	)
	number_of_xenos = 20

