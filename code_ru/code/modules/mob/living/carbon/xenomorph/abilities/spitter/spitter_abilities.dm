/datum/action/xeno_action/activable/xeno_spit/spitter/suppressor
	name = "Xeno Spit"
	ability_description = "Spit resin at the target tile to slow enemies or heal allies."
	ability_stats_type = null
	var/healing_resin = FALSE
	var/resin_charged = FALSE

/datum/action/xeno_action/onclick/toggle_resin_spit
	name = "Toggle Spit Type"
	ability_description = "Switch between sticky and living resin without losing a pending charge."
	action_icon_state = "prae_aid"
	macro_path = /datum/action/xeno_action/verb/verb_toggle_spit_type
	ability_primacy = XENO_PRIMARY_ACTION_3
	xeno_cooldown = 1 SECONDS
