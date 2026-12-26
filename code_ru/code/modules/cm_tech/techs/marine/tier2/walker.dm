/datum/tech/repeatable/walker_points
	name = "Walker Logistics"
	icon_state = "budget_ds"
	desc = "Adds 100 walker fabricator points per purchase. The first purchase also unlocks CW13 spare parts in Requisitions under Vehicle Equipment. Send the closed crates via a supply drop."

	announce_name = "ALMAYER SPECIAL ASSETS AUTHORIZED"
	announce_message = "The walker fabricator has received 100 points. Requisitions can now order CW13 spare parts under Vehicle Equipment."

	required_points = 10
	increase_per_purchase = 1

	flags = TREE_FLAG_MARINE
	tier = /datum/tier/two

	var/points_to_give = 100

/datum/tech/repeatable/walker_points/on_unlock(mob/user)
	var/first_purchase = !unlocked
	. = ..()
	GLOB.supply_controller.mech_points += points_to_give
	if(!first_purchase)
		return

	announce_message = "The walker fabricator has received 100 more points."
	for(var/pack_type in subtypesof(/datum/supply_packs/cw13))
		var/datum/supply_packs/cw13/pack = GLOB.supply_packs_datums[pack_type]
		if(pack?.name)
			pack.buyable = TRUE

	// The supply catalog is static UI data. Refresh consoles already in use.
	for(var/obj/structure/machinery/computer/supply/terminal in GLOB.supply_controller.bound_supply_computer_list)
		terminal.update_static_data_for_all_viewers()
