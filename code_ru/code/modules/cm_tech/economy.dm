#define TECH_PASSIVE_POINTS_PER_HOUR 16
#define TECH_COMMS_POINTS_PER_INTERVAL 0.15
#define TECH_COMMS_INCOME_INTERVAL (30 SECONDS)
#define TECH_LARVA_COST 1
#define TECH_LARVA_PLASMA_COST 100
#define TECH_LARVA_POINTS 8
#define TECH_LARVA_DURATION (6 MINUTES)

/datum/controller/subsystem/techtree
	/// Last economy update in world deciseconds.
	var/last_tech_income_time

/datum/controller/subsystem/techtree/fire(resumed = FALSE)
	if(!SSticker.IsRoundInProgress() || MODE_HAS_FLAG(MODE_SURVIVE) || (GLOB.perf_flags & PERF_TOGGLE_TECHWEBS))
		last_tech_income_time = null
		return

	var/elapsed = isnull(last_tech_income_time) ? wait : max(world.time - last_tech_income_time, 0)
	last_tech_income_time = world.time
	var/passive_income = TECH_PASSIVE_POINTS_PER_HOUR * elapsed / (60 MINUTES)
	for(var/tree_name in trees)
		var/datum/techtree/tree = trees[tree_name]
		tree.add_points(passive_income)
		if(istype(tree, /datum/techtree/xenomorph))
			var/datum/techtree/xenomorph/xeno_tree = tree
			xeno_tree.process_larva_income(elapsed)

	if(ROUND_TIME < XENO_COMM_ACQUISITION_TIME)
		return

	var/comms_income = TECH_COMMS_POINTS_PER_INTERVAL * elapsed / TECH_COMMS_INCOME_INTERVAL
	for(var/obj/structure/machinery/telecomms/relay/preset/tower/mapcomms/tower in GLOB.all_static_telecomms_towers)
		if(!is_ground_level(tower.z))
			continue
		var/datum/techtree/tree
		var/turf/tower_location = get_turf(tower)
		if(tower.corrupted)
			if(tower_location?.weeds?.hivenumber == XENO_HIVE_NORMAL)
				tree = GET_TREE(TREE_XENO)
		else if(tower.on && tower.operable())
			tree = GET_TREE(TREE_MARINE)
		tree?.add_points(comms_income)

/datum/techtree/xenomorph
	/// Unpaid points from the latest larva sacrifice; belongs to the hive rather than a Queen action.
	var/larva_points_remaining = 0

/datum/techtree/xenomorph/proc/process_larva_income(elapsed)
	if(larva_points_remaining <= 0)
		return
	var/income = min(larva_points_remaining, TECH_LARVA_POINTS * elapsed / TECH_LARVA_DURATION)
	larva_points_remaining = max(larva_points_remaining - income, 0)
	add_points(income)

/datum/action/xeno_action/onclick/give_tech_points
	name = "Trade Larva for Tech Points (100)"
	ability_description = "Sacrifice a burrowed larva to earn tech points over time."
	action_icon_state = "queen_give_evo_points"
	plasma_cost = TECH_LARVA_PLASMA_COST
	xeno_cooldown = 60 SECONDS

/datum/action/xeno_action/onclick/give_tech_points/proc/can_trade_larva(mob/living/carbon/xenomorph/queen/queen, datum/techtree/xenomorph/tree)
	if(!tree || QDELETED(queen) || queen != owner || !queen.ovipositor || !tree.has_access(queen, TREE_ACCESS_MODIFY))
		return FALSE
	if(!SSticker.IsRoundInProgress() || MODE_HAS_FLAG(MODE_SURVIVE) || ROUND_TIME < SHUTTLE_TIME_LOCK)
		to_chat(queen, SPAN_XENOWARNING("We cannot sacrifice larvae at this stage of the operation."))
		return FALSE
	if(tree.larva_points_remaining > 0)
		to_chat(queen, SPAN_XENOWARNING("The hive is still gaining points from the previous sacrifice."))
		return FALSE
	if(queen.hive.stored_larva < TECH_LARVA_COST)
		to_chat(queen, SPAN_XENOWARNING("There are not enough burrowed larvae."))
		return FALSE
	return queen.check_state() && action_cooldown_check() && check_plasma_owner(plasma_cost)

/datum/action/xeno_action/onclick/give_tech_points/use_ability(atom/target)
	var/mob/living/carbon/xenomorph/queen/queen = owner
	var/datum/techtree/xenomorph/tree = GET_TREE(TREE_XENO)
	if(!can_trade_larva(queen, tree))
		return FALSE
	if(tgui_alert(queen, "Sacrifice one burrowed larva for [TECH_LARVA_POINTS] tech points over [TECH_LARVA_DURATION / (1 MINUTES)] minutes?", "Sacrifice larva", list("Yes", "No")) != "Yes")
		return FALSE
	if(!can_trade_larva(queen, tree) || !check_and_use_plasma_owner(plasma_cost))
		return FALSE
	queen.hive.stored_larva -= TECH_LARVA_COST
	queen.hive.hive_ui.update_burrowed_larva()
	tree.larva_points_remaining = TECH_LARVA_POINTS
	apply_cooldown()
	xeno_message(SPAN_XENOANNOUNCE("The hive sacrifices a larva for technology points."), hivenumber = queen.hivenumber)
	return ..()

#undef TECH_PASSIVE_POINTS_PER_HOUR
#undef TECH_COMMS_POINTS_PER_INTERVAL
#undef TECH_COMMS_INCOME_INTERVAL
#undef TECH_LARVA_COST
#undef TECH_LARVA_PLASMA_COST
#undef TECH_LARVA_POINTS
#undef TECH_LARVA_DURATION
