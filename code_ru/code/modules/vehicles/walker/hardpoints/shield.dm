/obj/item/hardpoint/walker/spinal/shield
	icon_state = "shield"
	disp_icon_state = "shield"

	name = "F35 Resonation Projecting System"
	desc = "This modification grants you unvulnereability, as long as you have unlimited source of energy."

	weight = 2.5

	var/damage_capacity = 250
	var/max_damage_capacity = 250
	var/capacity_recover_rate = 2
	var/obj/effect/walker_shield_field/field
	var/next_field_flash = 0

	var/last_cooldown_time = 0
	/// Stays with this projector even if it is removed during recharge.
	var/recharge_at = 0
	var/delay_between_hits = 30 SECONDS

// One client-animated field per installed projector. No light source or processing object.
/obj/effect/walker_shield_field
	icon = 'code_ru/icons/obj/vehicles/mech_shield.dmi'
	icon_state = "off"
	// The ring shares the chassis origin but stays below marines and action indicators.
	plane = GAME_PLANE
	layer = BELOW_MOB_LAYER
	appearance_flags = TILE_BOUND
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	vis_flags = VIS_INHERIT_DIR

/obj/item/hardpoint/walker/spinal/shield/Destroy()
	QDEL_NULL(field)
	return ..()

/obj/item/hardpoint/walker/spinal/shield/deactivate(obj/vehicle/walker/vessel)
	. = ..()
	damage_capacity = 0
	QDEL_NULL(field)

/obj/item/hardpoint/walker/spinal/shield/on_install(obj/vehicle/walker/vessel)
	. = ..()
	sync_field()

/obj/item/hardpoint/walker/spinal/shield/on_uninstall(obj/vehicle/walker/vessel)
	QDEL_NULL(field)
	return ..()

/obj/item/hardpoint/walker/spinal/shield/proc/sync_field(flash = FALSE)
	var/obj/vehicle/walker/vessel = owner
	if(!istype(vessel) || !health || QDELETED(vessel))
		return
	var/active = damage_capacity > 0 && vessel.can_consume_energy(1)
	if(!field)
		if(!active && !flash)
			return
		field = new
	if(!(field in vessel.vis_contents))
		vessel.vis_contents += field
	var/next_state = "off"
	if(active)
		next_state = damage_capacity <= max_damage_capacity * 0.25 ? "low" : "online"
	if(field.icon_state != next_state)
		field.icon_state = next_state
	// Avoid restarting the flash for every pellet. Always show the final impact.
	if(flash && (!damage_capacity || world.time >= next_field_flash))
		next_field_flash = world.time + 0.3 SECONDS
		flick("impact", field)

/obj/item/hardpoint/walker/spinal/shield/tgui_additional_data()
	. = ..()

	var/list/data = list()
	.["hardpoint_data_additional"] += list(data)
	data["value_name"] = "Shield"
	data["current_value"] = damage_capacity
	data["max_value"] = max_damage_capacity

	if(recharge_at > world.time)
		data = list()
		.["hardpoint_data_additional"] += list(data)
		data["value_name"] = "Cooldown"
		data["current_value"] = (recharge_at - world.time) / 10
		data["max_value"] = last_cooldown_time / 10

/obj/item/hardpoint/walker/spinal/shield/on_source_process(delta_time)
	. = ..()
	if(!.)
		return

	var/obj/vehicle/walker/vessel = owner
	sync_field()
	if(damage_capacity == max_damage_capacity)
		return

	if(damage_capacity)
		var/energy_required = ceil(damage_capacity / (capacity_recover_rate * 10)) * delta_time
		if(!vessel.can_consume_energy(energy_required))
			damage_capacity = max(damage_capacity - capacity_recover_rate, 0)
			sync_field()
			return
		vessel.consume_energy(energy_required)

	if(recharge_at > world.time)
		return
	if(recharge_at)
		// Pay the original restart cost once, even after a refit or power loss.
		var/restart_cost = capacity_recover_rate * 4
		if(!vessel.can_consume_energy(restart_cost))
			return
		recharge_at = 0
		vessel.consume_energy(restart_cost)

	var/damage_to_recover = min(capacity_recover_rate * delta_time, max_damage_capacity - damage_capacity)
	if(!vessel.can_consume_energy(damage_to_recover * 2))
		return
	vessel.consume_energy(damage_to_recover * 2)

	damage_capacity = min(damage_capacity + damage_to_recover * vessel.misc_multipliers["reactor_buff"], max_damage_capacity)
	sync_field()

/// Return TRUE only when the field absorbed the entire hit.
/// The caller applies vehicle resistances once to the remaining raw damage.
/obj/item/hardpoint/walker/spinal/shield/proc/take_hits(list/damages_applied)
	var/incoming = damages_applied[WALKER_DAMAGE_REMAINING]
	if(damage_capacity <= 0 || incoming <= 0)
		return FALSE

	var/absorbed = min(incoming, damage_capacity)
	var/obj/vehicle/walker/vessel = owner
	if(!vessel.can_consume_energy(absorbed))
		return FALSE

	vessel.consume_energy(absorbed)
	damage_capacity -= absorbed
	damages_applied[WALKER_DAMAGE_REMAINING] = incoming - absorbed
	if(!damage_capacity)
		stop_recovering(delay_between_hits * 4)

		vessel.visible_message(SPAN_WARNING("Arc of sparks coming out from [src] installed on [vessel]. Seems it got disabled for sufficient time!"))
		if(vessel.seats[VEHICLE_DRIVER])
			to_chat(vessel.seats[VEHICLE_DRIVER], SPAN_DANGER("SHIELD DISABLED, main system frame overloded. Rebooting, ETA: [last_cooldown_time / 10] seconds"))
	else
		stop_recovering(delay_between_hits)
		vessel.visible_message(SPAN_WARNING("Arc of sparks coming out from aura around [vessel], seems like reflecting an attack."))
	sync_field(TRUE)
	return absorbed == incoming

/obj/item/hardpoint/walker/spinal/shield/proc/stop_recovering(time_to_resume)
	last_cooldown_time = time_to_resume
	recharge_at = world.time + time_to_resume
