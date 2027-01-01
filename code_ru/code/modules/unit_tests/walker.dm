/datum/unit_test/walker_leg_damage/Run()
	var/obj/vehicle/walker/mech = allocate(/obj/vehicle/walker)
	var/obj/item/hardpoint/walker/leg/left/left_leg = allocate(/obj/item/hardpoint/walker/leg/left)
	var/obj/item/hardpoint/walker/leg/right/right_leg = allocate(/obj/item/hardpoint/walker/leg/right)
	mech.add_hardpoint(left_leg)
	mech.add_hardpoint(right_leg)
	TEST_ASSERT_EQUAL(mech.move_delay, 0.95, "Two half-weight legs should reduce step delay by 5%")

	var/list/damage = list(0, 10)
	mech.handle_modules_take_damage(damage, "slash", null, "r_leg")
	TEST_ASSERT(!damage["module_broken"], "Nonlethal slash triggered the break sound flag")
	TEST_ASSERT(right_leg.health < right_leg.max_health, "Slash missed the targeted leg")

	right_leg.health = 1
	mech.take_damage_type(30, "slash", null, "r_leg")
	var/break_sounds = 0
	for(var/datum/sound_template/effect in SSsound.template_queue)
		if(effect.atom != mech || effect.file != 'code_ru/sound/vehicle/walker/cw13_module_break.ogg')
			continue
		break_sounds++
		TEST_ASSERT_EQUAL(effect.volume, 55, "Incorrect module break volume")
		TEST_ASSERT_EQUAL(effect.range, 13, "Incorrect module break range")
	TEST_ASSERT_EQUAL(break_sounds, 1, "Expected one positional break sound from the walker")
	TEST_ASSERT_NULL(mech.hardpoints_by_slot[WALKER_HARDPOIN_RIGHT_LEG], "Broken leg still attached")
	TEST_ASSERT_EQUAL(mech.move_delay, 2.25, "Single-leg movement penalty changed")
	mech.remove_hardpoint(left_leg)
	TEST_ASSERT_EQUAL(mech.next_move, INFINITY, "Legless walker can still move")
