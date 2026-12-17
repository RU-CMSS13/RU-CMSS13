/datum/action/xeno_action/activable/xeno_spit/spitter/suppressor/proc/update_resin()
	var/mob/living/carbon/xenomorph/xeno = owner
	if(healing_resin)
		xeno.ammo = GLOB.ammo_list[resin_charged ? /datum/ammo/xeno/sticky/heal/strong : /datum/ammo/xeno/sticky/heal]
	else
		xeno.ammo = GLOB.ammo_list[resin_charged ? /datum/ammo/xeno/sticky/strong : /datum/ammo/xeno/sticky]

	plasma_cost = xeno.ammo.spit_cost
	display_buffed = resin_charged
	update_button_icon()

/datum/action/xeno_action/onclick/toggle_resin_spit/use_ability(atom/target_atom)
	var/mob/living/carbon/xenomorph/xeno = owner
	XENO_ACTION_CHECK(xeno)

	var/datum/action/xeno_action/activable/xeno_spit/spitter/suppressor/spit = get_action(xeno, /datum/action/xeno_action/activable/xeno_spit/spitter/suppressor)
	if(!spit)
		return FALSE

	spit.healing_resin = !spit.healing_resin
	spit.update_resin()
	to_chat(xeno, SPAN_NOTICE("We will now spit [xeno.ammo.name] ([xeno.ammo.spit_cost] plasma)."))
	apply_cooldown()
	return ..()

/datum/action/xeno_action/onclick/charge_spit/suppressor/use_ability(atom/target_atom)
	var/datum/action/xeno_action/activable/xeno_spit/spitter/suppressor/spit = get_action(owner, /datum/action/xeno_action/activable/xeno_spit/spitter/suppressor)
	if(!spit || !..())
		return FALSE

	// The base charge also primes an Acid Spray combo that this strain lacks.
	spit.better_spit = FALSE
	spit.resin_charged = TRUE
	spit.update_resin()
	return TRUE

/datum/action/xeno_action/onclick/charge_spit/suppressor/disable_spatter()
	SIGNAL_HANDLER
	if(!owner)
		return
	..()
	var/datum/action/xeno_action/activable/xeno_spit/spitter/suppressor/spit = get_action(owner, /datum/action/xeno_action/activable/xeno_spit/spitter/suppressor)
	if(spit?.resin_charged)
		spit.resin_charged = FALSE
		spit.update_resin()
