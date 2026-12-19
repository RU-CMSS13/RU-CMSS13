SUBSYSTEM_DEF(xeno_ai)
	name = "Xeno AI"
	priority = SS_PRIORITY_XENO - 1
	flags = SS_NO_INIT
	wait = 0.1 SECONDS
	var/const/max_active_bots = 120
	var/list/current_run
	var/list/ai_mobs = list()

/datum/controller/subsystem/xeno_ai/stat_entry(msg)
	msg = "P:[length(ai_mobs)]"
	return ..()

/datum/controller/subsystem/xeno_ai/fire(resumed = FALSE)
	if(!resumed)
		current_run = ai_mobs.Copy()
	while(length(current_run))
		var/datum/xeno_ai_brain/brain = current_run[length(current_run)]
		current_run.len--
		if(!QDELETED(brain))
			if(!brain.can_control())
				qdel(brain)
			else if(isturf(brain.actor.loc) && !brain.actor.is_mob_incapacitated(TRUE))
				brain.process_ai()
		if(MC_TICK_CHECK)
			return
