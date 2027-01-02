/datum/config_entry/flag/xeno_disable_hit_flash

/datum/config_entry/flag/xeno_disable_color_flash

/datum/config_entry/flag/xeno_disable_blood_splatter

/datum/config_entry/flag/xeno_disable_pain_overlay

/datum/config_entry/flag/xeno_disable_wound_overlay

/datum/config_entry/number/xeno_hit_effect_interval
	config_entry_value = 2
	min_val = 0
	max_val = 10

/datum/config_entry/number/human_hit_effect_interval
	min_val = 0
	max_val = 10

/mob/living/carbon/proc/hit_effect_interval()
	return 0

/mob/living/carbon/xenomorph/hit_effect_interval()
	return CONFIG_GET(number/xeno_hit_effect_interval)

/mob/living/carbon/human/hit_effect_interval()
	return CONFIG_GET(number/human_hit_effect_interval)

/mob/living/carbon
	var/next_projectile_pain = 0
	var/next_projectile_splatter = 0
	var/next_hit_color = 0
	var/next_hit_sound = 0
	var/next_shield_hit_sound = 0

/mob/living/carbon/proc/projectile_pain_flash()
	var/interval = hit_effect_interval()
	if(interval)
		if(world.time < next_projectile_pain)
			return
		next_projectile_pain = world.time + interval
	flash_weak_pain()

/mob/living/carbon/proc/projectile_splatter(splatter_dir)
	var/interval = hit_effect_interval()
	if(interval)
		if(world.time < next_projectile_splatter)
			return
		next_projectile_splatter = world.time + interval
	handle_blood_splatter(splatter_dir)

// Keep shield feedback independent from ordinary impacts when a shield breaks.
/mob/living/carbon/proc/allow_impact_sound(shielded, interval)
	if(shielded)
		if(world.time < next_shield_hit_sound)
			return FALSE
		next_shield_hit_sound = world.time + interval
	else
		if(world.time < next_hit_sound)
			return FALSE
		next_hit_sound = world.time + interval
	return TRUE

/obj/projectile/proc/play_impact_effects(mob/hit_mob, impact_sound, shielded)
	var/mob/living/carbon/victim = iscarbon(hit_mob) ? hit_mob : null
	var/interval = victim?.hit_effect_interval()
	if(impact_sound && (!interval || victim.allow_impact_sound(shielded, interval)))
		playsound(hit_mob, impact_sound, 50, TRUE)

	if(hit_mob.stat == DEAD || isnull(hit_effect_color))
		return
	if(isxeno(hit_mob) && CONFIG_GET(flag/xeno_disable_color_flash))
		return
	if(interval)
		if(world.time < victim.next_hit_color)
			return
		victim.next_hit_color = world.time + interval
	animation_flash_color(hit_mob, hit_effect_color)

/mob/living/carbon/xenomorph/flash_weak_pain()
	if(stat == DEAD || CONFIG_GET(flag/xeno_disable_hit_flash))
		return

	// Keep the overlay registered during the fade so subsequent hits reuse it.
	var/atom/movable/screen/fullscreen/flash = overlay_fullscreen("xeno_hit_flash", /atom/movable/screen/fullscreen/pain, 1)
	animate(flash)
	flash.alpha = initial(flash.alpha)
	animate(flash, alpha = 0, time = 1 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(clear_fullscreen), "xeno_hit_flash", FALSE), 1 SECONDS, TIMER_CLIENT_TIME|TIMER_UNIQUE|TIMER_OVERRIDE)

/mob/living/carbon/xenomorph/overlay_fullscreen(category, type, severity)
	if(category == "xeno_pain" && CONFIG_GET(flag/xeno_disable_pain_overlay))
		if(fullscreens[category])
			clear_fullscreen(category, FALSE)
		return
	return ..()
