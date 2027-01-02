/obj/item/hardpoint/walker/hand
	name = "Mecha Hand"
	desc = "Allows mecha to hold weapons. You can use a screwdriver to remove any equipment installed in this slot."

	disp_icon_state = "mech_part"
	hdpt_layer = HDPT_LAYER_SUPPORT
	firing_arc = 120

	mount_class = GUN_MOUNT_MECHA

/obj/item/hardpoint/walker/hand/insert_gun(obj/item/weapon/gun/target)
	. = ..()
	RegisterSignal(target, COMSIG_PARENT_QDELETING, PROC_REF(on_mounted_gun_destroyed))

/obj/item/hardpoint/walker/hand/remove_gun(mob/user, delete = FALSE)
	// Normal servicing and arm-first destruction must not trigger a second break.
	UnregisterSignal(mounted_gun, COMSIG_PARENT_QDELETING)
	return ..()

/obj/item/hardpoint/walker/hand/proc/on_mounted_gun_destroyed(obj/item/weapon/gun/source)
	SIGNAL_HANDLER
	if(source != mounted_gun || QDELETED(src))
		return
	// The gun is already being deleted. Do not delete it again in Destroy().
	mounted_gun = null
	var/obj/vehicle/walker/vessel = owner
	if(QDELETED(vessel) || vessel.chassis_destroyed || vessel.hardpoints_by_slot[slot] != src || health <= 0)
		return
	health = 0
	spawn_walker_scrap(source)
	on_destroy()

/obj/item/hardpoint/walker/hand/deactivate(obj/vehicle/walker/vessel)
	. = ..()
	if(health > 0 || !vessel || owner != vessel)
		return
	vessel.visible_message(SPAN_DANGER("[src] tears free from [vessel]!"))
	vessel.remove_hardpoint(src)

/obj/item/hardpoint/walker/hand/get_icon_image(x_offset, y_offset, new_dir, type_slot)
	type_slot = slot == WALKER_HARDPOIN_LEFT_HAND ? "_l_hand" : "_r_hand"

	. = ..(x_offset, y_offset, new_dir, type_slot)

	if(mounted_gun)
		var/image/gun = image(icon = disp_icon, icon_state = "[mounted_gun.item_state + type_slot]", pixel_x = x_offset, pixel_y = y_offset, dir = new_dir)
		var/image/self = .[1]
		gun.color = self.color
		. += gun

/obj/item/hardpoint/walker/hand/tgui_additional_data()
	. = ..()

	if(!mounted_gun)
		return

	var/list/data = list()
	.["hardpoint_data_additional"] += list(data)
	data["value_name"] = "Ammo"
	if(mounted_gun.has_cylinder)
		var/obj/item/weapon/gun/launcher/mounted_cylinder_gun = mounted_gun
		data["current_value"] = length(mounted_cylinder_gun.cylinder.contents)
		data["max_value"] = mounted_cylinder_gun.internal_slots
	else if(mounted_gun.current_mag)
		data["current_value"] = mounted_gun.current_mag.reagents?.total_volume || mounted_gun.current_mag.current_rounds
		data["max_value"] = mounted_gun.current_mag.max_rounds
	else
		data["current_value"] = 0
		data["max_value"] = 0

/obj/item/hardpoint/walker/hand/check_modifiers(modifiers, button = FALSE)
	if(slot == WALKER_HARDPOIN_LEFT_HAND ? !modifiers[LEFT_CLICK] : !modifiers[MIDDLE_CLICK])
		return FALSE

	if(button && (slot == WALKER_HARDPOIN_LEFT_HAND ? modifiers[BUTTON] != LEFT_CLICK : modifiers[BUTTON] != MIDDLE_CLICK))
		return FALSE
	return TRUE


/obj/item/hardpoint/walker/hand/left
	name = "Left Mecha Hand"
	desc = "Allows mecha to hold weapons."
	icon_state = "arm_l"

	slot = WALKER_HARDPOIN_LEFT_HAND

/obj/item/hardpoint/walker/hand/right
	name = "Right Mecha Hand"
	desc = "Allows mecha to hold weapons."
	icon_state = "arm_r"

	slot = WALKER_HARDPOIN_RIGHT_HAND
