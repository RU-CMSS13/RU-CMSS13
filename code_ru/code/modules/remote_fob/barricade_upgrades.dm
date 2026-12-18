// Both construction paths validate range and materials before applying an upgrade.
/obj/structure/barricade/metal/proc/apply_barricade_upgrade(choice, mob/user, notify_user = TRUE)
	if(upgraded)
		return FALSE

	switch(choice)
		if(BARRICADE_UPGRADE_BURN)
			burn_multiplier = RUCM_BARRICADE_BIOHAZARD_MULTIPLIER
			burn_flame_multiplier = RUCM_BARRICADE_BIOHAZARD_MULTIPLIER
			if(notify_user && user)
				to_chat(user, SPAN_NOTICE("You applied a biohazardous upgrade."))
		if(BARRICADE_UPGRADE_BRUTE)
			brute_multiplier = RUCM_BARRICADE_REINFORCED_MULTIPLIER
			brute_projectile_multiplier = RUCM_BARRICADE_REINFORCED_MULTIPLIER
			if(notify_user && user)
				to_chat(user, SPAN_NOTICE("You applied a reinforced upgrade."))
		if(BARRICADE_UPGRADE_ANTIFF)
			explosive_multiplier = RUCM_BARRICADE_COMPOSITE_MULTIPLIER
			brute_projectile_multiplier = RUCM_BARRICADE_COMPOSITE_MULTIPLIER
			burn_flame_multiplier = RUCM_BARRICADE_COMPOSITE_MULTIPLIER
			if(notify_user && user)
				to_chat(user, SPAN_NOTICE("You applied a composite upgrade."))
		else
			return FALSE

	upgraded = choice
	user?.count_niche_stat(STATISTICS_NICHE_UPGRADE_CADES)
	update_icon()
	return TRUE

/obj/structure/barricade/proc/attach_razor_wire()
	maxhealth += RUCM_BARRICADE_WIRE_HEALTH
	update_health(-RUCM_BARRICADE_WIRE_HEALTH)
	can_wire = FALSE
	is_wired = TRUE
	flags_can_pass_front_temp &= ~PASS_FLAGS_UNWIRED
	flags_can_pass_behind_temp &= ~PASS_FLAGS_UNWIRED
	climbable = FALSE
	update_icon()
