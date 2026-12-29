/obj/item/hardpoint/walker/reactor
	name = "Shielded Mecha Reactor"
	desc = "Reinforced core. Standard fuel use, low fault risk and a 30-second restart. Safe 60-second reserve."
	icon_state = "reactor"

	slot = WALKER_HARDPOIN_INTERNAL
	hdpt_layer = HDPT_LAYER_SUPPORT

	health = 180
	max_health = 180
	damage_multiplier = 0.30
	material_per_repair = 4

	weight = 2

	verbs_list = list(/obj/vehicle/walker/proc/reactor)
	actions_list = list(/datum/action/walker/reactor)

	var/turned_on = TRUE
	var/rebooting = FALSE

	var/reboot_time = 30 SECONDS
	var/reboot_timer_id
	var/reserve_time = 60 SECONDS
	var/leak_per_second = 0
	var/rupture_chance = 0
	var/failed = FALSE
	var/next_fault_check = 0
	var/reserve_timer = null

	var/reactor_state = VEHICLE_REACTOR_FINE
	var/chance_of_malf = 5

	var/list/reactor_sounds = list('code_ru/sound/effects/switch.ogg', 'code_ru/sound/effects/switch2.ogg', 'code_ru/sound/effects/switch3.ogg')
	var/obj/item/fuel_cell/walker_reactor/fuel
	var/conversion_rate = 1

/obj/item/hardpoint/walker/reactor/Initialize()
	. = ..()

	fuel = new(src)

/obj/item/hardpoint/walker/reactor/Destroy()
	cancel_restart()
	cancel_reserve()
	QDEL_NULL(fuel)

	. = ..()

/obj/item/hardpoint/walker/reactor/proc/cancel_reserve()
	if(reserve_timer)
		deltimer(reserve_timer)
		reserve_timer = null

/obj/item/hardpoint/walker/reactor/proc/fuel_cost(amount)
	var/consumption = amount * conversion_rate
	if(health <= max_health * 0.50)
		return consumption * 1.30
	if(health <= max_health * 0.75)
		return consumption * 1.15
	return consumption

/obj/item/hardpoint/walker/reactor/proc/refresh_panel()
	var/mob/pilot = owner?.seats[VEHICLE_DRIVER]
	if(pilot)
		var/datum/action/walker/reactor/control = get_action(pilot, /datum/action/walker/reactor)
		control?.update_button_icon()

/obj/item/hardpoint/walker/reactor/repaired()
	if(failed || !health)
		return
	cancel_reserve()
	reactor_state = health > max_health * 0.75 ? VEHICLE_REACTOR_FINE : VEHICLE_REACTOR_DAMAGE
	next_fault_check = world.time + 6 SECONDS
	. = ..()
	refresh_panel()

/obj/item/hardpoint/walker/reactor/deactivate(obj/vehicle/walker/vessel)
	. = ..()
	if(health <= 0)
		fail_core()

/obj/item/hardpoint/walker/reactor/proc/start_emergency()
	if(reserve_timer || failed || !owner || !health)
		return
	var/obj/vehicle/walker/vessel = owner
	reactor_state = VEHICLE_REACTOR_CRITICAL
	// A temporary short must not strand the pilot. Respect a manual shutdown.
	if(rebooting)
		turned_on = TRUE
	cancel_restart()
	reserve_timer = addtimer(CALLBACK(src, PROC_REF(expire_reserve)), reserve_time, TIMER_STOPPABLE|TIMER_DELETE_ME)
	remove_buff(vessel)
	refresh_panel()
	vessel.visible_message(SPAN_HIGHDANGER("[vessel] vents smoke and sparks! Stabilize its reactor with a lit blowtorch within [reserve_time / 10] seconds!"))
	if(vessel.seats[VEHICLE_DRIVER])
		to_chat(vessel.seats[VEHICLE_DRIVER], SPAN_DANGER("REACTOR ALARM! [reserve_time / 10] seconds of reserve power. Back module and plasma offline. Shutdown will not stop the timer."))
	if(rupture_chance)
		vessel.visible_message(SPAN_HIGHDANGER("[src] is overheating! Risk of internal rupture on failure!"))
	if(leak_per_second)
		vessel.visible_message(SPAN_WARNING("[src] is leaking fuel!"))
	vessel.stop_spinal_systems()

/obj/item/hardpoint/walker/reactor/proc/expire_reserve()
	if(!reserve_timer)
		return
	reserve_timer = null
	fail_core()

/obj/item/hardpoint/walker/reactor/proc/fail_core()
	if(failed)
		return
	failed = TRUE
	cancel_restart()
	cancel_reserve()
	turned_on = FALSE
	health = 0
	reactor_state = VEHICLE_REACTOR_CRITICAL
	var/obj/vehicle/walker/vessel = owner
	if(QDELETED(vessel))
		return
	remove_buff(vessel)
	vessel.cancel_pivot()
	if(vessel.light_state)
		vessel.switch_light_state(FALSE, TRUE)
	refresh_panel()
	vessel.visible_message(SPAN_HIGHDANGER("[vessel] loses power. The reactor must be replaced!"))
	if(vessel.seats[VEHICLE_DRIVER])
		to_chat(vessel.seats[VEHICLE_DRIVER], SPAN_DANGER("Reactor destroyed. Exit the cockpit for replacement."))
	vessel.stop_spinal_systems()
	if(QDELETED(vessel))
		return
	vessel.update_icon()
	// Finish the incoming hit before secondary damage may detach other parts.
	if(rupture_chance && prob(rupture_chance))
		addtimer(CALLBACK(vessel, TYPE_PROC_REF(/obj/vehicle/walker, internal_rupture)), 1, TIMER_DELETE_ME)

/// Stabilization is only possible while the damaged core still has reserve time.
/obj/item/hardpoint/walker/reactor/proc/stabilize_core(obj/item/tool/weldingtool/tool, mob/user)
	var/obj/vehicle/walker/vessel = owner
	if(!vessel || failed || !health || !reserve_timer || being_repaired || user.action_busy || !vessel.Adjacent(user) || user.loc == vessel)
		return
	if(!HAS_TRAIT(tool, TRAIT_TOOL_BLOWTORCH) || !tool.isOn() || tool.get_fuel() < 8)
		to_chat(user, SPAN_WARNING("You need a lit blowtorch with at least 8 units of fuel."))
		return
	being_repaired = TRUE
	vessel.visible_message(SPAN_WARNING("[user] starts stabilizing the reactor in [vessel]!"))
	var/completed = do_after(user, 8 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_BUILD, vessel, INTERRUPT_MOVED)
	if(QDELETED(src))
		return
	being_repaired = FALSE
	if(!completed || failed || !health || QDELETED(vessel) || owner != vessel || !reserve_timer || QDELETED(tool) || tool.loc != user || !vessel.Adjacent(user))
		return
	if(!tool.isOn() || tool.get_fuel() < 8)
		return
	tool.remove_fuel(8, user)
	health = max(health, max_health * 0.30)
	repaired()
	vessel.update_icon()
	vessel.visible_message(SPAN_NOTICE("Reactor stabilized. Countdown cancelled. Further repairs required."))

/obj/item/hardpoint/walker/reactor/material_use(obj/item/tool/weldingtool/welder, mob/user, modificator = 4)
	if(reactor_state)
		modificator *= reactor_state / 2

	. = ..(welder, user, modificator)

/obj/item/hardpoint/walker/reactor/tgui_additional_data()
	. = ..()

	var/list/data
	if(fuel)
		data = list()
		.["hardpoint_data_additional"] += list(data)
		data["value_name"] = "Fuel"
		data["current_value"] = fuel.fuel_amount
		data["max_value"] = fuel.max_fuel_amount

	if(reserve_timer)
		data = list()
		.["hardpoint_data_additional"] += list(data)
		data["value_name"] = "Reserve (s)"
		data["current_value"] = timeleft(reserve_timer) / 10
		data["max_value"] = reserve_time / 10

/obj/item/hardpoint/walker/reactor/on_source_process(delta_time)
	. = ..()
	if(!. || !owner || failed)
		return
	if(reserve_timer)
		if(leak_per_second && fuel)
			fuel.fuel_amount = max(0, fuel.fuel_amount - leak_per_second * delta_time)
		playsound(owner, 'sound/vox/vox/bizwarn.ogg', 35 + 50 * (1 - timeleft(reserve_timer) / reserve_time))
		var/datum/effect_system/spark_spread/sparks = new
		sparks.set_up(2, 0, owner)
		sparks.start()
		return
	if(turned_on && health <= max_health * 0.50 && world.time >= next_fault_check)
		next_fault_check = world.time + 6 SECONDS
		if(prob(chance_of_malf * 2))
			short_circuit_reactor()

/obj/item/hardpoint/walker/reactor/take_damage_type(list/damages_applied, type, atom/attacker, damage_to_apply, real_damage)
	var/previous_health = health
	. = ..()
	check_core_damage(previous_health)

/obj/item/hardpoint/walker/reactor/take_damage(damage)
	var/previous_health = health
	. = ..()
	check_core_damage(previous_health)

/obj/item/hardpoint/walker/reactor/proc/check_core_damage(previous_health)
	if(QDELETED(src) || !owner || health <= 0 || health >= previous_health || reserve_timer)
		return
	var/integrity = health / max_health
	if(integrity > 0.75)
		reactor_state = VEHICLE_REACTOR_FINE
		return
	reactor_state = VEHICLE_REACTOR_DAMAGE
	if(integrity <= 0.25)
		start_emergency()
	else if(integrity <= 0.50 && previous_health > max_health * 0.50)
		next_fault_check = world.time + 6 SECONDS

/obj/item/hardpoint/walker/reactor/proc/switch_reactor_state(mob/user)
	if(failed || !health)
		to_chat(user, SPAN_DANGER("Reactor destroyed. Install a replacement."))
		return
	if(rebooting)
		to_chat(user, SPAN_DANGER("Reactor already rebooting!"))
		return

	var/was_on = turned_on
	if(tgui_alert(user, "Are you sure about turning it [turned_on ? "Off" : "On"]?", "Reactor Control", list("Yes", "No")) != "Yes")
		return

	if(QDELETED(src) || failed || !health || !owner || owner.seats[VEHICLE_DRIVER] != user || rebooting || turned_on != was_on)
		return
	if(turned_on)
		if(owner.light_state)
			owner.switch_light_state(FALSE, TRUE)
		if(reserve_timer)
			to_chat(user, SPAN_DANGER("Power off. The emergency countdown is still running!"))
		else
			to_chat(user, SPAN_WARNING("Reactor off. Restart takes [reboot_time / 10] seconds."))
		playsound(get_turf(src), pick(reactor_sounds), 25, 1)
		turned_on = FALSE
		var/obj/vehicle/walker/vessel = owner
		vessel.cancel_pivot()
		vessel.stop_spinal_systems()
		return

	if(reserve_timer)
		turned_on = TRUE
		to_chat(user, SPAN_WARNING("Reserve power restored. [ceil(timeleft(reserve_timer) / 10)] seconds remaining."))
		refresh_panel()
		return

	reboot_reactor(reboot_time)

	playsound(get_turf(src), pick(reactor_sounds), 25, 1)
	to_chat(user, SPAN_WARNING("Booting up reactor, it might take you to [reboot_time / 10] seconds."))

/obj/item/hardpoint/walker/reactor/proc/reboot_reactor(time_for_reboot)
	if(rebooting || !health || reserve_timer)
		return
	rebooting = TRUE
	reboot_timer_id = addtimer(CALLBACK(src, PROC_REF(finish_restart)), time_for_reboot, TIMER_STOPPABLE|TIMER_DELETE_ME)

/obj/item/hardpoint/walker/reactor/proc/cancel_restart()
	if(reboot_timer_id)
		deltimer(reboot_timer_id)
	reboot_timer_id = null
	rebooting = FALSE

/obj/item/hardpoint/walker/reactor/proc/finish_restart()
	reboot_timer_id = null
	rebooting = FALSE
	if(owner && health > 0 && !reserve_timer)
		turned_on = TRUE

/obj/item/hardpoint/walker/reactor/can_be_removed(mob/user)
	if(reserve_timer)
		to_chat(user, SPAN_WARNING("Stabilize the reactor before removing it!"))
		return FALSE
	return ..()

/obj/item/hardpoint/walker/reactor/on_install(obj/vehicle/walker/vessel)
	. = ..()
	if(health > 0 && health <= max_health * 0.25)
		start_emergency()

/obj/item/hardpoint/walker/reactor/on_uninstall(obj/vehicle/walker/vessel)
	cancel_restart()
	vessel.cancel_pivot()
	if(vessel.light_state)
		vessel.switch_light_state(FALSE, TRUE)
	vessel.stop_spinal_systems()
	return ..()

/obj/item/hardpoint/walker/reactor/proc/replace_fuel(obj/new_fuel, mob/user)
	if(failed || reserve_timer)
		to_chat(user, SPAN_WARNING("Repair or replace the reactor first."))
		return FALSE
	if(user.skills.get_skill_level(SKILL_POWERLOADER) < SKILL_POWERLOADER_MASTER)
		to_chat(user, "You dont know how to operate it.")
		return

	var/obj/vehicle/walker/vessel = owner
	if(!vessel || !do_after(user, 10 SECONDS, INTERRUPT_ALL|BEHAVIOR_IMMOBILE, BUSY_ICON_GENERIC, vessel, INTERRUPT_MOVED))
		return FALSE
	if(QDELETED(src) || failed || reserve_timer || QDELETED(vessel) || owner != vessel || QDELETED(new_fuel) || new_fuel.loc != user || !vessel.Adjacent(user))
		return FALSE

	playsound(get_turf(src), pick(reactor_sounds), 25, 1)
	if(fuel)
		fuel.forceMove(get_turf(src))
	user.drop_inv_item_to_loc(new_fuel, src)
	fuel = new_fuel
	return TRUE

/obj/item/hardpoint/walker/reactor/proc/short_circuit_reactor()
	turned_on = FALSE
	var/obj/vehicle/walker/vessel = owner
	vessel.cancel_pivot()
	SEND_SIGNAL(vessel, COMSIG_GUN_INTERRUPT_FIRE)
	var/time_till_reboot = rand(10, 20)
	reboot_reactor(time_till_reboot)

	owner.visible_message(SPAN_WARNING("[src] shorts out! [owner] temporarily loses power."))
	if(owner.seats[VEHICLE_DRIVER])
		to_chat(owner.seats[VEHICLE_DRIVER], SPAN_DANGER("Reactor short circuit! Power returns in [time_till_reboot / 10] seconds."))


/obj/item/hardpoint/walker/reactor/enhanced
	name = "Enhanced Mecha Reactor"
	desc = "Efficient core. Uses 65% fuel, boosts jetpack and shield recharge by 50%. Restarts in 45 seconds. Leaks 100 fuel/s on 40-second reserve."
	icon_state = "reactor_enhanced"
	health = 120
	max_health = 120
	damage_multiplier = 0.35
	weight = 3
	chance_of_malf = 10
	conversion_rate = 0.65
	reboot_time = 45 SECONDS
	reserve_time = 40 SECONDS
	leak_per_second = 100

/obj/item/hardpoint/walker/reactor/enhanced/apply_buff(obj/vehicle/walker/vessel)
	if(!health || reserve_timer || buff_applied)
		return
	vessel.misc_multipliers["reactor_buff"] += 0.5
	buff_applied = TRUE

/obj/item/hardpoint/walker/reactor/enhanced/remove_buff(obj/vehicle/walker/vessel)
	if(!buff_applied)
		return
	vessel.misc_multipliers["reactor_buff"] -= 0.5
	buff_applied = FALSE

/obj/item/hardpoint/walker/reactor/overclocked
	name = "Overclocked Mecha Reactor"
	desc = "High-output core. Reduces scatter and firing delay, removes the matching gun penalty. Uses 150% fuel. 60-second restart. 25-second reserve, 30% rupture risk on failure."
	icon_state = "reactor_overclocked"
	reserve_time = 25 SECONDS
	rupture_chance = 30
	health = 100
	max_health = 100
	damage_multiplier = 0.40
	weight = 3
	chance_of_malf = 15
	conversion_rate = 1.5
	reboot_time = 60 SECONDS

/obj/item/hardpoint/walker/reactor/overclocked/apply_buff(obj/vehicle/walker/vessel)
	if(!health || reserve_timer || buff_applied)
		return
	vessel.misc_multipliers["scatter"] -= 0.2
	vessel.misc_multipliers["fire_delay"] -= 0.2
	vessel.misc_multipliers["same_guns_debuff"] -= 1
	buff_applied = TRUE
	SEND_SIGNAL(vessel, COMSIG_GUN_RECALCULATE_ATTACHMENT_BONUSES)

/obj/item/hardpoint/walker/reactor/overclocked/remove_buff(obj/vehicle/walker/vessel)
	if(!buff_applied)
		return
	vessel.misc_multipliers["scatter"] += 0.2
	vessel.misc_multipliers["fire_delay"] += 0.2
	vessel.misc_multipliers["same_guns_debuff"] += 1
	buff_applied = FALSE
	SEND_SIGNAL(vessel, COMSIG_GUN_RECALCULATE_ATTACHMENT_BONUSES)


//////////////////////////////////////////////////////////////


/obj/item/fuel_cell/walker_reactor
	name = "Enriched Uranium Rod"
	desc = "On this rod writen something like \"If you read this, DROP AND RUN\", seems like joke, unga never drop their toy! It's also rechargeable."

	icon = 'code_ru/icons/obj/items/fuel_rod.dmi'
	icon_state = "rod"

	w_class = SIZE_HUGE

	// ~30 minutes of work time under load
	fuel_amount = 24000
	max_fuel_amount = 24000

/obj/item/fuel_cell/walker_reactor/update_icon()
	return

/obj/item/fuel_cell/walker_reactor/high_capacity
	name = "High Quaility Enriched Uranium Rod"

	fuel_amount = 64000
	max_fuel_amount = 64000

/datum/supply_packs/walker_reactor_fuel
	name = "Enriched Uranium Fuel (x2)"
	contains = list(
		/obj/item/fuel_cell/walker_reactor,
		/obj/item/fuel_cell/walker_reactor,
	)
	cost = 20
	containertype = /obj/structure/closet/crate/ammo
	containername = "Enriched Uranium Fuel crate"
	group = "Vehicle Ammo"


//////////////////////////////////////////////////////////////
