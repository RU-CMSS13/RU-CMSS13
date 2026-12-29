/obj/vehicle/walker
	var/atom/movable/vis_obj/walker_mob_adder/mob_overplay


/atom/movable/vis_obj/walker_mob_adder
	pixel_x = 16
	pixel_y = 25

	var/pixel_x_side_offset = 6
	var/pixel_x_offset = 16
	var/last_mask_key

	vis_flags = VIS_INHERIT_DIR|VIS_INHERIT_PLANE|VIS_INHERIT_LAYER|VIS_INHERIT_ID
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

	var/atom/movable/vis_obj/walker_mob_cutter/mob_overplay_cutter

/atom/movable/vis_obj/walker_mob_adder/Initialize(mapload, ...)
	. = ..()

	mob_overplay_cutter = new
	vis_contents += mob_overplay_cutter

/atom/movable/vis_obj/walker_mob_adder/proc/sync_cockpit(obj/vehicle/walker/vessel)
	var/new_dir = vessel.dir
	pixel_x = pixel_x_offset
	switch(new_dir)
		if(WEST)
			pixel_x -= pixel_x_side_offset
		if(EAST)
			pixel_x += pixel_x_side_offset
	mob_overplay_cutter.dir = new_dir

	// Only the near gun can obscure the pilot. The far gun is behind the seat.
	var/obj/item/hardpoint/walker/hand/near_arm
	var/side
	switch(new_dir)
		if(EAST)
			near_arm = vessel.hardpoints_by_slot[WALKER_HARDPOIN_RIGHT_HAND]
			side = "_r_hand"
		if(WEST)
			near_arm = vessel.hardpoints_by_slot[WALKER_HARDPOIN_LEFT_HAND]
			side = "_l_hand"

	var/mob/pilot = vessel.seats[VEHICLE_DRIVER]
	var/weapon_state = near_arm?.mounted_gun?.item_state
	var/mask_key = "[new_dir]|[weapon_state]"
	if(mask_key == last_mask_key)
		return
	last_mask_key = mask_key
	pilot.remove_filter("walker_weapon_mask")
	if(!weapon_state)
		return

	var/static/list/weapon_masks = list()
	var/icon/mask = weapon_masks[mask_key]
	if(!mask)
		mask = icon('code_ru/icons/obj/vehicles/mech.dmi', "[weapon_state][side]", new_dir, 1)
		mask.Crop(pixel_x + 1, pixel_y + 1, pixel_x + 32, pixel_y + 32)
		weapon_masks[mask_key] = mask
	pilot.add_filter("walker_weapon_mask", 2, alpha_mask_filter(icon = mask, flags = MASK_INVERSE))

/atom/movable/vis_obj/walker_mob_adder/proc/add_mob_vis(mob/affected_mob)
	affected_mob.add_filter("walker_mob_render", 1, alpha_mask_filter(render_source = mob_overplay_cutter.render_target))
	affected_mob.vis_flags |= VIS_INHERIT_DIR|VIS_INHERIT_LAYER|VIS_INHERIT_ID
	vis_contents += affected_mob

/atom/movable/vis_obj/walker_mob_adder/proc/remove_mob_vis(mob/affected_mob)
	vis_contents -= affected_mob
	affected_mob.vis_flags &= ~(VIS_INHERIT_DIR|VIS_INHERIT_LAYER|VIS_INHERIT_ID)
	affected_mob.remove_filter("walker_mob_render")
	affected_mob.remove_filter("walker_weapon_mask")
	last_mask_key = null


/atom/movable/vis_obj/walker_mob_cutter
	icon = 'code_ru/icons/obj/vehicles/overlay_cutter.dmi'
	icon_state = "icon_cutter"

/atom/movable/vis_obj/walker_mob_cutter/Initialize(mapload, ...)
	. = ..()

	render_target = "*[ref(src)]"
