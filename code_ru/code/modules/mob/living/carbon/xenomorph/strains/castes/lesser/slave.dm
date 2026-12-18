/datum/xeno_strain/slave
	name = "Slave"
	description = "You lose your ability to slash and you gain damage off weeds, and gain more plasma in your pool and your build fast such a drone. Your buildings be more fragile."
	flavor_description = "Okay, okay i will work!"
	icon_state_prefix = "Slave"
	speed_mod = XENO_SPEED_SLOWMOD_TIER_4
	damage_mod = XENO_DAMAGE_MOD_LARGE


	actions_to_remove = list(
		/datum/action/xeno_action/activable/secrete_resin,
		/datum/action/xeno_action/activable/corrosive_acid/weak,
		/datum/action/xeno_action/activable/tail_stab,
	)
	actions_to_add = list(/datum/action/xeno_action/activable/secrete_resin)

	behavior_delegate_type = /datum/behavior_delegate/lesser_slave

/datum/behavior_delegate/lesser_base/on_life()
	return

//  Смерть вне травы
/datum/behavior_delegate/lesser_slave/on_life()
	var/turf/own_turf = get_turf(bound_xeno)
	if(bound_xeno.body_position == STANDING_UP && !(own_turf.weeds && own_turf.weeds.linked_hive.hivenumber == bound_xeno.hivenumber))
		bound_xeno.adjustBruteLoss(20)

//	Способности
/datum/resin_construction/resin_turf/wall/lesser_slave
	name = "Lesser resin wall"
	desc = "Lesser resin wall."
	cost = 60
	build_path = /turf/closed/wall/resin/lesser_slave
	build_animation_effect = /obj/effect/resin_construct/weak

/turf/closed/wall/resin/lesser_slave
	name = "Lesser resin wall"
	desc = "Weird slime solidified into a wall."
	damage_cap = 600
	color = LESSER_BUILD_COLOR

/datum/resin_construction/resin_turf/membrane/lesser_slave
	name = "Lesser resin membrane"
	desc = "Resin membrane that can be seen through."
	cost = 50
	build_path = /turf/closed/wall/resin/membrane/lesser_slave
	build_animation_effect = /obj/effect/resin_construct/transparent/weak

/turf/closed/wall/resin/membrane/lesser_slave
	name = "Lesser resin membrane"
	desc = "Weird slime translucent enough to let light pass through."
	damage_cap = 200
	color = LESSER_BUILD_COLOR

/datum/resin_construction/resin_obj/door/lesser_slave
	name = "Lesser resin door"
	desc = "A resin door that only sisters may pass."
	cost = 60
	build_path = /obj/structure/mineral_door/resin/lesser_slave
	build_animation_effect = /obj/effect/resin_construct/door

/obj/structure/mineral_door/resin/lesser_slave
	name = "Lesser resin door"
	hardness = 1
	health = 300
	color = LESSER_BUILD_COLOR
