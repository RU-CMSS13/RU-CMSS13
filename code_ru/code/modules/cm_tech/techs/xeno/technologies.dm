#define TECH_OVERSHIELD_SOURCE 13

/datum/tech/xeno/powerup/queen_charge/blockade
	name = "Blockade"
	desc = "The Queen gains a charge to raise a temporary resin blockade."
	icon_state = "weed_reinforcement"
	flags = TREE_FLAG_XENO
	required_points = 2
	action_type = /datum/action/xeno_action/activable/blockade

/datum/tech/xeno/hive_upgrade/build_distribution
	name = "Build Distribution"
	desc = "Distribute the ability to build to all mature xenomorphs."
	icon_state = "build_distro"
	flags = TREE_FLAG_XENO
	required_points = 6
	tier = /datum/tier/one/additional

/datum/tech/xeno/hive_upgrade/build_distribution/apply_upgrade(mob/living/carbon/xenomorph/xeno)
	if(xeno.tier <= 0)
		return
	if(!get_action(xeno, /datum/action/xeno_action/onclick/choose_resin))
		var/datum/action/xeno_action/choice = give_action(xeno, /datum/action/xeno_action/onclick/choose_resin)
		choice.plasma_cost = 0
		choice.ability_primacy = XENO_NOT_PRIMARY_ACTION
	if(!get_action(xeno, /datum/action/xeno_action/activable/secrete_resin))
		var/datum/action/xeno_action/build = give_action(xeno, /datum/action/xeno_action/activable/secrete_resin)
		build.plasma_cost = 0
		build.ability_primacy = XENO_TECH_SECRETE_RESIN

/datum/tech/xeno/powerup/disruption
	name = "Telecommunication Disruption"
	desc = "Temporarily disrupt telecommunications on the Queen's level for ten minutes."
	icon_state = "beacon"
	flags = TREE_FLAG_XENO
	required_points = 5
	increase_per_purchase = 1
	tier = /datum/tier/one/additional
	xenos_required = FALSE
	var/duration = 10 MINUTES
	var/active = FALSE

/datum/tech/xeno/powerup/disruption/can_unlock(mob/user)
	return !active && hive.living_xeno_queen && ..()

/datum/tech/xeno/powerup/disruption/on_unlock(mob/user)
	if(!can_unlock(user))
		return FALSE
	..()
	active = TRUE
	active_until = world.time + duration
	SSradio.update_cache()
	addtimer(CALLBACK(src, PROC_REF(end_disruption)), duration)
	return FALSE

/datum/tech/xeno/powerup/disruption/proc/end_disruption()
	active = FALSE
	active_until = 0
	SSradio.update_cache()

/datum/tech/xeno/powerup/evo_boost
	name = "Evolution Boost"
	desc = "Temporarily increases the hive's evolution rate for five minutes."
	icon_state = "frenzy"
	flags = TREE_FLAG_XENO
	required_points = 5
	increase_per_purchase = 1
	tier = /datum/tier/two
	xenos_required = FALSE
	var/evo_rate = 5
	var/duration = 5 MINUTES
	var/active = FALSE

/datum/tech/xeno/powerup/evo_boost/can_unlock(mob/user)
	return !active && ..()

/datum/tech/xeno/powerup/evo_boost/on_unlock(mob/user)
	if(!can_unlock(user))
		return FALSE
	..()
	active = TRUE
	active_until = world.time + duration
	hive.evolution_bonus += evo_rate
	addtimer(CALLBACK(src, PROC_REF(end_boost)), duration)
	return FALSE

/datum/tech/xeno/powerup/evo_boost/proc/end_boost()
	active = FALSE
	active_until = 0
	hive.evolution_bonus -= evo_rate

/datum/tech/xeno/fireres
	name = "Fire Resistance"
	desc = "Reduces the time spent knocked down when extinguishing flames."
	icon_state = "endurance"
	flags = TREE_FLAG_XENO
	required_points = 10
	tier = /datum/tier/two
	var/resist_weaken_time = 2

/datum/tech/xeno/powerup/overshield
	name = "Temporary Overshield"
	desc = "Give the living hive temporary overshields for protection."
	icon_state = "overshield"
	flags = TREE_FLAG_XENO
	required_points = 4
	tier = /datum/tier/two/additional
	var/shield_amount = 200

/datum/tech/xeno/powerup/overshield/get_applicable_xenos(mob/user)
	var/list/targets = list()
	for(var/mob/living/carbon/xenomorph/xeno as anything in hive.totalXenos)
		if(xeno.stat != DEAD && xeno.hivenumber == hivenumber)
			targets += xeno
	return targets

/datum/tech/xeno/powerup/overshield/apply_powerup(mob/living/carbon/xenomorph/target)
	target.add_xeno_shield(shield_amount, TECH_OVERSHIELD_SOURCE)

/datum/tech/xeno/hive_upgrade/shielding_slash
	name = "Shielding Slash Evolution"
	desc = "Successive slashes grant a protective shield."
	icon_state = "overshield"
	flags = TREE_FLAG_XENO
	required_points = 10
	tier = /datum/tier/two/additional
	var/max_shield = 120
	var/shield_per_slash = 20

/datum/tech/xeno/hive_upgrade/shielding_slash/apply_upgrade(mob/living/carbon/xenomorph/xeno)
	xeno.AddComponent(/datum/component/shield_slash, max_shield, shield_per_slash, "Shielding Slash Shield")

/datum/tech/xeno/hive_upgrade/acidic_blood
	name = "Acidic Blood Evolution"
	desc = "Increases acidic blood damage."
	icon_state = "acid_blood"
	flags = TREE_FLAG_XENO
	required_points = 6
	tier = /datum/tier/three/additional
	var/acid_damage_mult = 3

/datum/tech/xeno/hive_upgrade/acidic_blood/apply_upgrade(mob/living/carbon/xenomorph/xeno)
	RegisterSignal(xeno, COMSIG_XENO_DEAL_ACID_DAMAGE, PROC_REF(handle_acid_blood))

/datum/tech/xeno/hive_upgrade/acidic_blood/proc/handle_acid_blood(mob/living/carbon/xenomorph/xeno, mob/target, list/damage)
	SIGNAL_HANDLER
	if(xeno.hivenumber == hivenumber)
		damage["damage"] *= acid_damage_mult

/datum/tech/xeno/hive_upgrade/endurance
	name = "Endurance"
	desc = "Xenomorphs become faster off weeds and slowly heal brute damage."
	icon_state = "endurance"
	flags = TREE_FLAG_XENO
	required_points = 10
	tier = /datum/tier/three
	var/offweed_speed_mult = 0.95
	var/heal_per_second = 50 / 15

/datum/tech/xeno/hive_upgrade/endurance/on_unlock(mob/user)
	. = ..()
	if(.)
		START_PROCESSING(SSprocessing, src)

/datum/tech/xeno/hive_upgrade/endurance/process(delta_time)
	for(var/mob/living/carbon/xenomorph/xeno as anything in hive.totalXenos)
		// Avoid damage signals and health updates when there is nothing to heal.
		if(xeno.stat == DEAD || xeno.hivenumber != hivenumber || xeno.getBruteLoss() <= 0)
			continue
		var/turf/location = get_turf(xeno)
		if(!location || location.weeds)
			continue
		// Healing must not update last_hit_time or trigger damage signals.
		xeno.adjustBruteLoss(-heal_per_second * delta_time)
		xeno.updatehealth()

/datum/tech/xeno/hive_upgrade/endurance/apply_upgrade(mob/living/carbon/xenomorph/xeno)
	RegisterSignal(xeno, COMSIG_XENO_MOVEMENT_DELAY, PROC_REF(handle_speed))

/datum/tech/xeno/hive_upgrade/endurance/proc/handle_speed(mob/living/carbon/xenomorph/xeno, list/speeds)
	SIGNAL_HANDLER
	var/turf/location = get_turf(xeno)
	if(location && !location.weeds && xeno.hivenumber == hivenumber && speeds["speed"] > 0)
		speeds["speed"] *= offweed_speed_mult

/datum/tech/xeno/powerup/revive
	name = "Revival Jelly"
	desc = "The Queen dispenses revival jelly while on her ovipositor."
	icon_state = "jelly"
	flags = TREE_FLAG_XENO
	required_points = 10
	increase_per_purchase = 5
	tier = /datum/tier/three
	var/amount_to_give = 6

/datum/tech/xeno/powerup/revive/can_unlock(mob/user)
	if(!..())
		return FALSE
	if(!hive.living_xeno_queen?.ovipositor)
		to_chat(user, SPAN_WARNING("The Queen must be on her ovipositor."))
		return FALSE
	return TRUE

/datum/tech/xeno/powerup/revive/get_applicable_xenos(mob/user)
	return list(hive.living_xeno_queen)

/datum/tech/xeno/powerup/revive/apply_powerup(mob/living/carbon/xenomorph/target)
	new /obj/item/stack/revival_jelly(get_turf(target), amount_to_give)
	playsound(get_turf(target), "alien_resin_build", 50)

/datum/tech/xeno/powerup/health_up
	name = "Health Up"
	desc = "Increase the hive's maximum health by ten percent of base health."
	icon_state = "overshield"
	flags = TREE_FLAG_XENO
	required_points = 5
	increase_per_purchase = 1
	xenos_required = FALSE
	tier = /datum/tier/four
	var/health_increase = 0.1

/datum/tech/xeno/powerup/health_up/on_unlock(mob/user)
	if(!can_unlock(user))
		return FALSE
	..()
	hive.hive_stat_modifier_multiplier["health"] += health_increase
	for(var/mob/living/carbon/xenomorph/xeno as anything in hive.totalXenos)
		if(xeno.stat != DEAD && xeno.hivenumber == hivenumber)
			xeno.recalculate_health()
	return FALSE

#undef TECH_OVERSHIELD_SOURCE

/datum/tech/xeno/powerup/queen_charge/queen_beacon
	name = "Queen Beacon"
	desc = "Rally the living hive on the Queen's level to friendly weeds."
	icon_state = "beacon"
	flags = TREE_FLAG_XENO
	required_points = 5
	increase_per_purchase = 5
	tier = /datum/tier/two
	action_type = /datum/action/xeno_action/activable/place_queen_beacon

/datum/tech/xeno/powerup/queen_charge/artillery_blob
	name = "Artillery Blob"
	desc = "The Queen gains a charge to launch a gas glob."
	icon_state = "boiler_glob"
	flags = TREE_FLAG_XENO
	required_points = 2
	tier = /datum/tier/three
	action_type = /datum/action/xeno_action/activable/tech_artillery_blob

/datum/tech/xeno/weed_damage_reduction
	name = "Fortifying Weeds"
	desc = "Friendly weeds reduce incoming damage while active. Maintaining the effect consumes tech points."
	icon_state = "weed_reinforcement"
	flags = TREE_FLAG_XENO
	required_points = 15
	tier = /datum/tier/one
	var/damage_mult = 0.75
	var/min_damage_mult = 0.5
	var/max_damage_mult = 0.95
	var/point_drain_per_second = 0.5 / 60
	var/point_drain_scale = 3.5
	var/enabled = FALSE
	var/next_toggle = 0
	var/toggle_cooldown = 5 MINUTES
	var/list/affected_xenos = list()

/datum/tech/xeno/weed_damage_reduction/proc/get_drain()
	return point_drain_per_second * point_drain_scale * (max_damage_mult - damage_mult) / (max_damage_mult - min_damage_mult)

/datum/tech/xeno/weed_damage_reduction/ui_data(mob/user)
	. = ..()
	.["weed_settings"] = unlocked && holder.has_access(user, TREE_ACCESS_MODIFY)
	.["weed_enabled"] = enabled
	// Disabling is always allowed; the cooldown only prevents enabling.
	.["weed_cooldown"] = enabled ? 0 : max(0, CEILING((next_toggle - world.time) / (1 SECONDS), 1))
	.["weed_can_enable"] = holder.can_use_points(get_drain())
	.["weed_reduction"] = round((1 - damage_mult) * 100)
	.["weed_drain"] = round(get_drain() * 60, 0.01)

/datum/tech/xeno/weed_damage_reduction/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!unlocked || !holder.has_access(usr, TREE_ACCESS_MODIFY))
		return FALSE
	switch(action)
		if("toggle_weeds")
			if(enabled)
				disable()
			else
				if(world.time < next_toggle || !holder.can_use_points(get_drain()))
					return FALSE
				enable()
			next_toggle = world.time + toggle_cooldown
			return TRUE
		if("set_weed_reduction")
			if(enabled)
				return FALSE
			var/reduction = tgui_input_number(usr, "Damage reduction (5-50%)", name, round((1 - damage_mult) * 100), 50, 5)
			if(isnull(reduction) || enabled || !holder.can_modify_techweb(usr))
				return FALSE
			damage_mult = clamp(1 - reduction / 100, min_damage_mult, max_damage_mult)
			return TRUE

/datum/tech/xeno/weed_damage_reduction/proc/enable()
	enabled = TRUE
	RegisterSignal(SSdcs, COMSIG_GLOB_XENO_SPAWN, PROC_REF(register_xeno))
	for(var/mob/living/carbon/xenomorph/xeno as anything in hive.totalXenos)
		register_xeno(src, xeno)
	START_PROCESSING(SSprocessing, src)

/datum/tech/xeno/weed_damage_reduction/proc/disable()
	enabled = FALSE
	UnregisterSignal(SSdcs, COMSIG_GLOB_XENO_SPAWN)
	for(var/mob/living/carbon/xenomorph/xeno as anything in affected_xenos)
		UnregisterSignal(xeno, list(COMSIG_MOB_TAKE_DAMAGE, COMSIG_PARENT_QDELETING))
	affected_xenos.Cut()
	STOP_PROCESSING(SSprocessing, src)

/datum/tech/xeno/weed_damage_reduction/process(delta_time)
	if(!holder.check_and_use_points(get_drain() * delta_time))
		disable()
		return PROCESS_KILL

/datum/tech/xeno/weed_damage_reduction/proc/register_xeno(datum/source, mob/living/carbon/xenomorph/xeno)
	SIGNAL_HANDLER
	if(QDELETED(xeno) || xeno.stat == DEAD || xeno.hivenumber != hivenumber || (xeno in affected_xenos))
		return
	affected_xenos += xeno
	RegisterSignal(xeno, COMSIG_MOB_TAKE_DAMAGE, PROC_REF(reduce_damage))
	RegisterSignal(xeno, COMSIG_PARENT_QDELETING, PROC_REF(remove_xeno))

/datum/tech/xeno/weed_damage_reduction/proc/remove_xeno(mob/living/carbon/xenomorph/xeno)
	SIGNAL_HANDLER
	affected_xenos -= xeno

/datum/tech/xeno/weed_damage_reduction/proc/reduce_damage(mob/living/carbon/xenomorph/xeno, list/damages)
	SIGNAL_HANDLER
	var/turf/location = get_turf(xeno)
	if(enabled && xeno.hivenumber == hivenumber && location?.weeds?.hivenumber == hivenumber && damages["damage"] > 0)
		damages["damage"] *= damage_mult

/datum/tech/xeno/expanded_glands
	name = "Expanded Acidic Glands Evolution"
	desc = "Acid spits gain 25% damage, 5 armor penetration and 1 projectile speed at twice the plasma cost."
	icon_state = "acid_blood"
	flags = TREE_FLAG_XENO
	required_points = 8
	tier = /datum/tier/three/additional
	var/acid_damage_mult = 1.25
	var/acid_penetration = 5
	var/acid_speed_bonus = 1
	var/plasma_cost_increase_mult = 2

/mob/living/carbon/xenomorph/proc/get_expanded_glands()
	RETURN_TYPE(/datum/tech/xeno/expanded_glands)
	var/datum/techtree/tree = GET_TREE(TREE_XENO)
	var/datum/tech/xeno/expanded_glands/glands = tree?.get_unlocked_node(/datum/tech/xeno/expanded_glands)
	if(glands && glands.hivenumber == hivenumber && istype(ammo, /datum/ammo/xeno/acid))
		return glands
	return null

/obj/projectile
	/// Per-projectile tech penetration bonus; ammo datums are shared and must not be mutated.
	var/tech_penetration_bonus = 0
