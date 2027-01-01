/datum/config_entry/flag/xeno_disable_hit_flash
	config_entry_value = TRUE

/datum/config_entry/flag/xeno_disable_color_flash

/datum/config_entry/flag/xeno_disable_blood_splatter

/datum/config_entry/flag/xeno_disable_pain_overlay

/datum/config_entry/flag/xeno_disable_wound_overlay

/mob/living/carbon/xenomorph/flash_weak_pain()
	if(CONFIG_GET(flag/xeno_disable_hit_flash))
		return
	return ..()

/mob/living/carbon/xenomorph/overlay_fullscreen(category, type, severity)
	if(category == "xeno_pain" && CONFIG_GET(flag/xeno_disable_pain_overlay))
		if(fullscreens[category])
			clear_fullscreen(category, FALSE)
		return
	return ..()
