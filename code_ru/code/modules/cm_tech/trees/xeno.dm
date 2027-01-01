/datum/techtree/xenomorph
	name = TREE_XENO
	flags = TREE_FLAG_XENO
	background_icon_locked = "xeno"
	ui_theme = "hive_status"
	var/hivenumber = XENO_HIVE_NORMAL

/datum/techtree/xenomorph/has_access(mob/user, access_required)
	if(!isxeno(user) || user.stat == DEAD)
		return FALSE
	var/mob/living/carbon/xenomorph/xeno = user
	if(xeno.hivenumber != hivenumber || !xeno.hive)
		return FALSE
	if(access_required == TREE_ACCESS_VIEW)
		return TRUE
	if(access_required == TREE_ACCESS_MODIFY)
		return xeno.hive.living_xeno_queen == xeno
	return FALSE

/datum/techtree/xenomorph/can_attack(mob/living/carbon/attacker)
	if(!isxeno(attacker))
		return TRUE
	var/mob/living/carbon/xenomorph/xeno = attacker
	return xeno.hivenumber != hivenumber

/datum/techtree/xenomorph/on_tier_change(datum/tier/oldtier)
	if(tier.tier < 2)
		return
	xeno_announcement("The hive grows stronger. Evolution tier [tier.tier] is now available.", hivenumber, "Hive evolution")

/mob/living/carbon/xenomorph/verb/enter_tree()
	set name = "Open Techweb"
	set desc = "Open the Xenomorph technology menu."
	set category = "Alien.Techtree"
	var/datum/techtree/tree = GET_TREE(TREE_XENO)
	if(!tree)
		to_chat(src, SPAN_XENOWARNING("The technology tree is unavailable."))
		return
	tree.enter_mob(src, FALSE)
