/mob/living/carbon
	var/projectile_feedback_interval = 0
	var/next_projectile_pain = 0
	var/next_projectile_splatter = 0
	var/next_hit_color = 0
	var/next_hit_sound = 0
	var/next_shield_hit_sound = 0

/mob/living/carbon/human
	projectile_feedback_interval = 0.1 SECONDS

/mob/living/carbon/xenomorph
	projectile_feedback_interval = 0.2 SECONDS

/mob/living/carbon/proc/projectile_pain_flash()
	if(stat == DEAD || world.time < next_projectile_pain)
		return
	next_projectile_pain = world.time + projectile_feedback_interval
	flash_weak_pain()

/mob/living/carbon/proc/projectile_splatter(splatter_dir)
	if(world.time < next_projectile_splatter)
		return
	next_projectile_splatter = world.time + projectile_feedback_interval
	handle_blood_splatter(splatter_dir)

// Keep shield feedback independent from ordinary impacts when a shield breaks.
/mob/living/carbon/proc/allow_impact_sound(shielded)
	if(shielded)
		if(world.time < next_shield_hit_sound)
			return FALSE
		next_shield_hit_sound = world.time + projectile_feedback_interval
	else
		if(world.time < next_hit_sound)
			return FALSE
		next_hit_sound = world.time + projectile_feedback_interval
	return TRUE

/obj/projectile/proc/play_impact_effects(mob/hit_mob, impact_sound, shielded)
	var/mob/living/carbon/victim = iscarbon(hit_mob) ? hit_mob : null
	if(impact_sound && (!victim?.projectile_feedback_interval || victim.allow_impact_sound(shielded)))
		playsound(hit_mob, impact_sound, 50, TRUE)

	if(hit_mob.stat == DEAD || isnull(hit_effect_color))
		return
	if(victim?.projectile_feedback_interval)
		if(world.time < victim.next_hit_color)
			return
		victim.next_hit_color = world.time + victim.projectile_feedback_interval
	animation_flash_color(hit_mob, hit_effect_color)
