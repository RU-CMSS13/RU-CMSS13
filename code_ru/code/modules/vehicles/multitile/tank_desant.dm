// Exterior riders for the M34A2. Based on BugWasabi's rideable tank
// (cmss13-devs/cmss13#10580, RU-CMSS13#570 and #588).
// Keep riders in the world, separate from the vehicle's interior and seats.

#define HULL_ITEM_LAYER (ABOVE_MOB_LAYER + HDPT_LAYER_MAX * 0.1 + 0.005)
#define HULL_PRONE_LAYER (HULL_ITEM_LAYER + 0.004)
#define HULL_RIDER_LAYER (HULL_ITEM_LAYER + 0.005)
#define HULL_RIDER_OFFSET 12

/atom/movable/var/tmp/obj/vehicle/multitile/tank/tank_on_top_of

/atom/movable/proc/is_on_tank_hull()
	return tank_on_top_of && !QDELETED(tank_on_top_of) && isturf(loc) && (loc in tank_on_top_of.locs)

/obj/vehicle/multitile/tank
	/// Movable => pixel_y before boarding. Never collect arbitrary atoms under the hull.
	var/list/hull_riders = list()
	/// Only for the duration of a checked Move(), never held across do_after().
	var/list/hull_steps = list()
	var/hull_motion_until = 0

/obj/vehicle/multitile/tank/Collided(atom/movable/collider, push_direction)
	. = ..()
	if(!ishuman(collider) && !isxeno(collider))
		return
	var/mob/living/user = collider
	if(QDELETED(user) || hull_steps[user] || user.tank_on_top_of || user.action_busy || !isturf(user.loc))
		return
	var/approach = push_direction ? push_direction : user.dir
	var/turf/destination = get_step(user, approach)
	if(!(destination in locs))
		// Some Collide overrides omit the movement direction.
		destination = get_step(user, get_dir(user, src))
	change_hull_level(user, destination, TRUE)

/obj/vehicle/multitile/tank/proc/can_change_hull_level(mob/living/user, turf/destination, boarding)
	if(QDELETED(user) || !isturf(user.loc) || !isturf(destination) || destination.density)
		return FALSE
	if(user.z != z || destination.z != z || get_dist(user, destination) != 1)
		return FALSE
	if(user.buckled || user.anchored || user.pulledby || user.is_mob_incapacitated() || HAS_TRAIT(user, TRAIT_LAUNCHED))
		return FALSE
	if(boarding)
		if(user.pulling || user.tank_on_top_of || (user.loc in locs) || !(destination in locs))
			return FALSE
		if(user.body_position != STANDING_UP || user.layer == XENO_HIDING_LAYER || HAS_TRAIT(user, TRAIT_ABILITY_BURROWED))
			return FALSE
	else if(user.tank_on_top_of != src || !user.is_on_tank_hull() || (destination in locs))
		return FALSE
	return TRUE

/obj/vehicle/multitile/tank/proc/change_hull_level(mob/living/user, turf/destination, boarding)
	set waitfor = FALSE
	if(user.action_busy || !can_change_hull_level(user, destination, boarding))
		return
	var/turf/start = user.loc
	var/speed_fraction = world.time < hull_motion_until ? min(1, abs(move_momentum) / max(1, move_max_momentum)) : 0
	var/duration = 2
	if(boarding && health > 0)
		duration = isxeno(user) ? max(8, 20 * speed_fraction) : max(3, 12 * speed_fraction)
	else if(!boarding && ishuman(user))
		duration = max(3, 9 * speed_fraction)
	if(!do_after(user, duration, INTERRUPT_ALL, BUSY_ICON_CLIMBING, numticks = ceil(duration)))
		return
	if(QDELETED(src) || QDELETED(user) || user.loc != start || !can_change_hull_level(user, destination, boarding))
		return
	// Normal movement still checks walls, windows, other mobs and diagonal passages.
	hull_steps[user] = destination
	// Register first so Entered/Crossed see a rider, even on the first tile.
	if(boarding)
		add_hull_rider(user)
		if(user.tank_on_top_of != src)
			hull_steps -= user
			return
	user.Move(destination, get_dir(start, destination))
	hull_steps -= user
	if(QDELETED(user))
		return
	if(user.tank_on_top_of == src && !user.is_on_tank_hull())
		remove_hull_rider(user)
	if(user.loc != destination)
		return
	if(boarding)
		if(user.tank_on_top_of == src)
			user.visible_message(SPAN_NOTICE("[user] climbs onto [src]."))
	else
		user.visible_message(SPAN_NOTICE("[user] climbs down from [src]."))

/obj/vehicle/multitile/tank/BlockedPassDirs(atom/movable/mover, target_dir)
	if(!mover)
		return ..()
	if(mover.tank_on_top_of == src || hull_steps[mover])
		return NO_BLOCKED_MOVEMENT
	if((isxeno(mover) || isitem(mover)) && HAS_TRAIT(mover, TRAIT_LAUNCHED))
		var/atom/target = mover.launch_metadata?.target
		if(target == src || (target in hull_riders) || (target in locs))
			return NO_BLOCKED_MOVEMENT
	return ..()

/obj/vehicle/multitile/tank/proc/before_hull_step(mob/living/user, atom/destination)
	SIGNAL_HANDLER
	if(!user.is_on_tank_hull() || !isturf(destination) || (destination in locs) || hull_steps[user] == destination)
		return
	if(user.pulledby || HAS_TRAIT(user, TRAIT_LAUNCHED) || user.stat == DEAD)
		return
	change_hull_level(user, destination, FALSE)
	return COMPONENT_CANCEL_MOVE

/obj/vehicle/multitile/tank/proc/add_hull_rider(atom/movable/rider)
	if(QDELETED(rider) || rider.tank_on_top_of || rider.anchored)
		return
	if(!(rider.loc in locs) && !hull_steps[rider])
		return
	if(!isliving(rider) && !isitem(rider))
		return
	if(isliving(rider))
		var/mob/living/user = rider
		if(user.buckled)
			return
		if(isxeno(user) && user.layer == XENO_HIDING_LAYER)
			var/datum/action/xeno_action/onclick/xenohide/hide = get_action(user, /datum/action/xeno_action/onclick/xenohide)
			hide?.post_attack()
		RegisterSignal(user, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(before_hull_step))
		RegisterSignal(user, COMSIG_MOB_ITEM_DROPPED, PROC_REF(on_hull_drop))
		RegisterSignal(user, list(COMSIG_LIVING_LAYER_UPDATED, COMSIG_LIVING_SET_BODY_POSITION), PROC_REF(update_hull_layer))
		update_hull_layer(user)
	else
		rider.layer = HULL_ITEM_LAYER
	hull_riders[rider] = rider.pixel_y
	rider.tank_on_top_of = src
	rider.pixel_y += HULL_RIDER_OFFSET
	RegisterSignal(rider, COMSIG_MOVABLE_MOVED, PROC_REF(on_hull_move))
	RegisterSignal(rider, COMSIG_PARENT_QDELETING, PROC_REF(remove_hull_rider))

/obj/vehicle/multitile/tank/proc/update_hull_layer(mob/living/user)
	SIGNAL_HANDLER
	user.layer = user.body_position == LYING_DOWN ? HULL_PRONE_LAYER : HULL_RIDER_LAYER

/obj/vehicle/multitile/tank/proc/on_hull_drop(mob/living/user, obj/item/dropped)
	SIGNAL_HANDLER
	if(!QDELETED(dropped) && user.loc == dropped.loc && !HAS_TRAIT(dropped, TRAIT_LAUNCHED))
		add_hull_rider(dropped)

/obj/vehicle/multitile/tank/proc/on_hull_move(atom/movable/rider)
	SIGNAL_HANDLER
	if(!rider.is_on_tank_hull())
		remove_hull_rider(rider)

/obj/vehicle/multitile/tank/proc/remove_hull_rider(atom/movable/rider)
	SIGNAL_HANDLER
	if(rider.tank_on_top_of != src)
		return
	UnregisterSignal(rider, list(COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
	if(isliving(rider))
		UnregisterSignal(rider, list(COMSIG_MOVABLE_PRE_MOVE, COMSIG_MOB_ITEM_DROPPED, COMSIG_LIVING_LAYER_UPDATED, COMSIG_LIVING_SET_BODY_POSITION))
	var/previous_y = hull_riders[rider]
	hull_riders -= rider
	rider.tank_on_top_of = null
	if(QDELETED(rider))
		return
	if(rider.pixel_y == previous_y + HULL_RIDER_OFFSET)
		rider.pixel_y = previous_y
	if(rider.layer == HULL_ITEM_LAYER || rider.layer == HULL_PRONE_LAYER || rider.layer == HULL_RIDER_LAYER)
		rider.layer = initial(rider.layer)
	if(isliving(rider))
		var/mob/living/user = rider
		user.update_layer()

/obj/vehicle/multitile/tank/Destroy()
	for(var/atom/movable/rider as anything in hull_riders.Copy())
		remove_hull_rider(rider)
	return ..()

// Use the chassis movement paths. Rotating a gun or changing the driver's
// facing without rotating the chassis must not move any riders.
/obj/vehicle/multitile/tank/Moved(atom/oldloc, direction, Forced = FALSE)
	. = ..()
	if(oldloc == loc)
		return
	if(isturf(oldloc) && isturf(loc))
		move_hull_riders(oldloc, 0)
		return
	for(var/atom/movable/rider as anything in hull_riders.Copy())
		remove_hull_rider(rider)

/obj/vehicle/multitile/tank/try_rotate(deg)
	var/old_dir = dir
	. = ..()
	if(. && dir != old_dir)
		move_hull_riders(get_turf(src), deg)

/obj/vehicle/multitile/tank/proc/move_hull_riders(turf/old_center, degrees)
	hull_motion_until = max(next_move, world.time + 1)
	if(!length(hull_riders))
		return
	for(var/atom/movable/rider as anything in hull_riders.Copy())
		if(QDELETED(rider) || rider.tank_on_top_of != src)
			continue
		if(rider.anchored || !isturf(rider.loc))
			remove_hull_rider(rider)
			continue
		if(rider.z != old_center.z || get_dist(old_center, rider) > 1)
			// A shuttle may already have transported this rider.
			if(!rider.is_on_tank_hull())
				remove_hull_rider(rider)
			continue
		if(isliving(rider))
			var/mob/living/user = rider
			if(user.buckled)
				remove_hull_rider(user)
				continue

		// The M34A2 has a centred 3x3 bound. Use BYOND's own direction
		// rotation for all eight offsets; the centre stays in the centre.
		var/turf/destination = get_turf(src)
		if(rider.loc != old_center)
			destination = get_step(destination, turn(get_dir(old_center, rider.loc), degrees))
		if(!destination || destination.density || !(destination in locs))
			remove_hull_rider(rider)
			continue
		if(rider.loc != destination)
			rider.forceMove(destination)
		if(QDELETED(rider) || rider.tank_on_top_of != src)
			continue
		if(!rider.is_on_tank_hull())
			remove_hull_rider(rider)
		else if(degrees && isliving(rider))
			rider.setDir(turn(rider.dir, degrees))

/obj/vehicle/multitile/tank/can_move(direction, turf/new_loc, obj/structure/stairs/multiz/ramp)
	var/speed = abs(move_momentum)
	. = ..()
	if(!. && speed >= 1.6 && length(hull_riders))
		for(var/mob/living/rider in hull_riders.Copy())
			if(!rider.is_on_tank_hull() || rider.buckled || rider.anchored)
				continue
			// A crash can knock someone off an exposed edge, never through a wall.
			var/turf/edge = get_step(rider, direction)
			if(edge && !(edge in locs))
				hull_steps[rider] = edge
				rider.Move(edge, direction)
				hull_steps -= rider
			if(!QDELETED(rider))
				rider.KnockDown(2)

/obj/vehicle/multitile/tank/get_projectile_hit_boolean(obj/projectile/bullet)
	// Don't let the hull intercept a rider's own shot, or a shot aimed
	// at a rider. All other vehicles, cover and hit rolls are unchanged.
	if(bullet.original != src && ((bullet.firer in hull_riders) || (isliving(bullet.original) && (bullet.original in hull_riders))))
		return FALSE
	return ..()

#undef HULL_RIDER_OFFSET
#undef HULL_RIDER_LAYER
#undef HULL_PRONE_LAYER
#undef HULL_ITEM_LAYER
