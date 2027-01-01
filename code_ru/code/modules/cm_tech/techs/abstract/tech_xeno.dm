/datum/tech/xeno
	name = "Xeno Tech"
	tech_flags = TECH_FLAG_NO_ANNOUNCE
	var/hivenumber = XENO_HIVE_NORMAL
	var/datum/hive_status/hive

/datum/tech/xeno/on_tree_insertion(datum/techtree/xenomorph/tree)
	. = ..()
	hivenumber = tree.hivenumber
	hive = GLOB.hive_datum[hivenumber]

/datum/tech/xeno/can_unlock(mob/user)
	if(!hive)
		return FALSE
	return ..()

/datum/tech/xeno/on_unlock(mob/user)
	. = ..()
	if(!.)
		return FALSE
	xeno_message("The hive has unlocked the '[name]' evolution.", hivenumber = hivenumber)

/datum/tech/xeno/powerup
	name = "Xeno Powerup Tech"
	tech_flags = TECH_FLAG_MULTIUSE|TECH_FLAG_NO_ANNOUNCE
	var/purchase_cooldown = 10 SECONDS
	var/next_purchase = 0
	/// End time of a timed hive effect; zero when the effect is inactive.
	var/active_until = 0
	var/increase_per_purchase = 0
	var/xenos_required = TRUE

/datum/tech/xeno/powerup/ui_static_data(mob/user)
	. = ..()
	if(increase_per_purchase)
		.["stats"] += list(list(
			"content" = "Incremental price: +[increase_per_purchase] per purchase",
			"color" = "orange",
			"icon" = "dollar-sign"
		))

/datum/tech/xeno/powerup/can_unlock(mob/user)
	if(!..())
		return FALSE
	if(next_purchase > world.time)
		to_chat(user, SPAN_WARNING("You recently purchased this powerup!"))
		return FALSE
	return TRUE

/datum/tech/xeno/powerup/on_unlock(mob/user)
	var/list/applicable_xenos = get_applicable_xenos(user)
	if(xenos_required && !length(applicable_xenos))
		to_chat(user, SPAN_WARNING("No applicable xenomorphs found."))
		return FALSE
	if(!..())
		return FALSE
	for(var/mob/living/carbon/xenomorph/target as anything in applicable_xenos)
		apply_powerup(target)
	next_purchase = world.time + purchase_cooldown
	required_points += increase_per_purchase
	return FALSE

/datum/tech/xeno/powerup/proc/get_applicable_xenos(mob/user)
	return list()

/datum/tech/xeno/powerup/proc/apply_powerup(mob/living/carbon/xenomorph/target)
	return

/datum/tech/xeno/powerup/queen_charge
	var/action_type
	var/charges_to_give = 1

/datum/tech/xeno/powerup/queen_charge/get_applicable_xenos(mob/user)
	if(hive.living_xeno_queen?.stat == CONSCIOUS)
		return list(hive.living_xeno_queen)
	return list()

/datum/tech/xeno/powerup/queen_charge/apply_powerup(mob/living/carbon/xenomorph/target)
	var/datum/action/xeno_action/ability = get_action(target, action_type)
	if(!ability)
		ability = give_action(target, action_type)
	ability.charges += charges_to_give
	ability.update_button_icon()

/datum/tech/xeno/hive_upgrade
	/// Apply persistent upgrades to the existing hive and subsequent spawns.
	var/list/applied_xenos = list()

/datum/tech/xeno/hive_upgrade/on_unlock(mob/user)
	. = ..()
	if(!.)
		return FALSE
	RegisterSignal(SSdcs, COMSIG_GLOB_XENO_SPAWN, PROC_REF(handle_spawn))
	for(var/mob/living/carbon/xenomorph/xeno as anything in hive.totalXenos)
		handle_spawn(src, xeno)

/datum/tech/xeno/hive_upgrade/proc/handle_spawn(datum/source, mob/living/carbon/xenomorph/xeno)
	SIGNAL_HANDLER
	if(QDELETED(xeno) || xeno.stat == DEAD || xeno.hivenumber != hivenumber || (xeno in applied_xenos))
		return
	applied_xenos += xeno
	RegisterSignal(xeno, COMSIG_PARENT_QDELETING, PROC_REF(remove_xeno))
	apply_upgrade(xeno)

/datum/tech/xeno/hive_upgrade/proc/remove_xeno(mob/living/carbon/xenomorph/xeno)
	SIGNAL_HANDLER
	applied_xenos -= xeno

/datum/tech/xeno/hive_upgrade/proc/apply_upgrade(mob/living/carbon/xenomorph/xeno)
	return
