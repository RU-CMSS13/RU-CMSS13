/obj/item/hardpoint/walker/leg
	name = "Mecha Leg"
	desc = "Allows mecha to move around."

	hdpt_layer = HDPT_LAYER_SUPPORT

	move_delay = 2
	move_max_momentum = 4
	move_turn_momentum_loss_factor = 0.5
	move_momentum_build_factor = 0.5

/obj/item/hardpoint/walker/leg/deactivate(obj/vehicle/walker/vessel)
	. = ..()
	if(health > 0 || !vessel || owner != vessel)
		return
	vessel.visible_message(SPAN_DANGER("[src] tears free from [vessel]!"))
	vessel.remove_hardpoint(src)

/obj/item/hardpoint/walker/leg/repaired()
	// A loose leg has no vehicle to receive its buff until it is reinstalled.
	var/obj/vehicle/walker/vessel = owner
	if(!istype(vessel))
		return
	. = ..()
	vessel.recalculate_hardpoints()


/obj/item/hardpoint/walker/leg/left
	name = "Left Mecha Leg"
	icon_state = "leg_l"

	disp_icon_state = "mech_part_l_leg"
	slot = WALKER_HARDPOIN_LEFT_LEG

/obj/item/hardpoint/walker/leg/right
	name = "Right Mecha Leg"
	icon_state = "leg_r"

	disp_icon_state = "mech_part_r_leg"
	slot = WALKER_HARDPOIN_RIGHT_LEG
