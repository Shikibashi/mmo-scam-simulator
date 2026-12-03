extends RefCounted
## Audience segments are finite. A pledge and an active player are different obligations.

const Studio = preload("res://simulation/studio.gd")
const Commitments = preload("res://simulation/commitments.gd")
const PROSPECTS_PER_SHARE := 310
const PLEDGE_PRICE := 40


static func setup(state: Dictionary) -> void:
	state["cohorts"] = []
	state["last_cohort_changes"] = []
	var total_backers := int(state.backers)
	var assigned := 0
	for index in range(state.factions.size()):
		var faction: Dictionary = state.factions[index]
		var pledgers := total_backers - assigned if index == state.factions.size() - 1 else Studio.share(total_backers, int(faction.size))
		assigned += pledgers
		state.cohorts.append({
			"id": faction.id, "name": faction.name, "trust": faction.trust, "pledgers": pledgers,
			"prospects": maxi(0, int(faction.size) * PROSPECTS_PER_SHARE - pledgers),
			"activated_pledgers": 0, "withdrawn_pledges": 0, "active": 0, "churned": 0,
			"returned": 0, "lost_to_rivals": 0,
			"headline": "The founding audience is taking shape."
		})


static func revenue(state: Dictionary, draft: Dictionary, signals: Dictionary) -> Array:
	var public_test: bool = state.phase == "early_access"
	var live: bool = state.phase == "live"
	var public: bool = public_test or live
	var wide: bool = live and state.get("launch_scope", "") == "expansive"
	var promise: Dictionary = signals.get("new_promise", {})
	var creator: Dictionary = signals.get("creator", Studio.find(state.get("creators", []), String(draft.get("creator", ""))))
	var targeted: String = String(promise.get("audience", creator.get("audience", "founders")))
	var remedy: Dictionary = signals.get("remedy", {})
	var refund_cohort := ""
	if remedy.get("action") == "refund" and int(remedy.get("cost", 0)) > 0:
		var refunded := Studio.find(state.promises, String(remedy.get("promise", "")))
		refund_cohort = String(remedy.get("audience", refunded.get("audience", "")))
	var capacity := int(signals.get("support_work", 0)) + Studio.mean(int(state.get("release_quality", 0)), 24)
	var deficit := maxi(0, support_required(state) - capacity) if public else 0
	var now_active := 0
	var normal_pledges := 0
	var promised_pledges := 0
	var sales := 0
	var renewals := 0
	var rivals: Array = signals.get("rivals", [signals.get("rival", {})])
	state.last_cohort_changes = []
	for cohort: Dictionary in state.cohorts:
		var new_pledges := 0
		var tagged_pledges := 0
		var joined := 0
		var left := 0
		var returned := 0
		var reason := ""
		var diverted := 0
		for rival: Dictionary in rivals:
			diverted += _divert_prospects(state, cohort, rival)
		var withdrawn := int(remedy.get("withdrawn", 0)) if refund_cohort == cohort.id else 0
		var outstanding := _late_promises(state.promises, String(cohort.id))
		var value := _appeal(state, cohort, outstanding, public)
		var promotion := _promotion_rate(draft, state, cohort, creator)
		if public:
			var rate := 24 + value + Studio.mean(promotion, 2)
			if wide:
				rate += 58 if cohort.id in ["founders", "spectators"] else 9
			elif live and cohort.id in ["craft", "accountability"]:
				rate += 34
			if bool(signals.get("launched", false)) and live:
				rate += 180 if wide else 145
			if live and not promise.is_empty() and cohort.id == targeted:
				rate += 40
			var buyers := _conversion(int(cohort.prospects), _difficulty_rate(state, rate))
			var activation := 10 + Studio.mean(value, 4) if bool(signals.get("launched", false)) else 1 + Studio.mean(value, 16)
			var redeemed := Studio.share(_available_pledges(cohort), activation)
			var prior_active := int(cohort.active)
			var churn := _churn_rate(cohort, value, deficit, outstanding)
			left = Studio.share(prior_active, churn)
			# First-time customers pay admission. Returning players only renew in later months.
			returned = _returning_players(cohort, value, deficit, outstanding)
			joined = buyers + redeemed
			cohort.prospects -= buyers
			cohort.activated_pledgers += redeemed
			cohort.active = prior_active - left + joined + returned
			cohort.churned += left
			cohort.returned = int(cohort.get("returned", 0)) + returned
			sales += buyers * (42 if wide else (31 if live else 26))
			renewals += (prior_active - left) * (15 if wide else (13 if live else 11))
			now_active += int(cohort.active)
			reason = "%d joined, %d left. %s" % [joined, left, _audience_note(String(cohort.id), deficit, outstanding)]
			if returned > 0:
				reason += " %d former players returned while support was up to date." % returned
		else:
			var opening := maxi(0, 140 - (int(state.month) - 1) * 45)
			var decay := maxi(12, 100 - maxi(0, int(state.month) - 3) * 12)
			var rate := Studio.share(value * 2, decay) + opening + promotion
			new_pledges = _conversion(int(cohort.prospects), _difficulty_rate(state, rate))
			cohort.prospects -= new_pledges
			reason = "%d pledged. %s" % [new_pledges, _audience_note(String(cohort.id), 0, outstanding)]
		if not live and not promise.is_empty() and cohort.id == targeted:
			# Count only the conversions attributable to this feature, once, against the same prospect pool.
			var promise_rate := 86 + Studio.mean(value, 2) if not public_test else 68 + Studio.mean(value, 3)
			tagged_pledges = _conversion(int(cohort.prospects), _difficulty_rate(state, promise_rate))
			cohort.prospects -= tagged_pledges
			promise["backers"] = int(promise.get("backers", 0)) + tagged_pledges
			promise["principal_received"] = int(promise.get("principal_received", 0)) + tagged_pledges * PLEDGE_PRICE
			reason += " %d additional backers funded the new commitment." % tagged_pledges
		if diverted > 0:
			reason += " Rival releases attracted %d prospects." % diverted
		if refund_cohort == cohort.id:
			reason += " The studio returned pledged receipts to this group."
			if withdrawn > 0:
				reason += " %d unused game-copy pledges were withdrawn." % withdrawn
		cohort.pledgers += new_pledges + tagged_pledges
		cohort.trust = _cohort_trust(state, cohort, outstanding, deficit, refund_cohort == cohort.id)
		cohort.headline = reason
		normal_pledges += new_pledges
		promised_pledges += tagged_pledges
		state.last_cohort_changes.append({
			"id": cohort.id, "name": cohort.name, "joined": joined, "left": left,
			"pledged": new_pledges + tagged_pledges, "active": cohort.active, "returned": returned,
			"diverted": diverted, "withdrawn": withdrawn, "reason": reason
		})
	state["active_players"] = now_active
	state["support_shortfall"] = deficit
	state.backers += normal_pledges + promised_pledges
	state.funds_raised += (normal_pledges + promised_pledges) * PLEDGE_PRICE
	_record_funding_milestones(state)
	var entries: Array = []
	if public:
		entries.append({"label": "Game sales" if live else "Early-access admissions", "amount": sales, "cause": "New customers from remaining audiences"})
		entries.append({"label": "Player renewals", "amount": renewals, "cause": "Paying players retained after monthly support and quality checks"})
	else:
		entries.append({"label": "General crowdfunding", "amount": normal_pledges * PLEDGE_PRICE, "cause": "Opening interest and remaining backers"})
	if promised_pledges > 0:
		entries.append({"label": "Feature-specific pledges", "amount": promised_pledges * PLEDGE_PRICE,
			"cause": "New support committed to %s" % promise.get("feature_name", "this feature"), "refs": [promise.id]})
	return entries


static func forecast_revenue(state: Dictionary, draft: Dictionary) -> int:
	var preview := state.duplicate()
	preview.cohorts = state.cohorts.duplicate(true)
	preview.promises = state.promises.duplicate(true)
	var fresh_launch: bool = draft.release in ["alpha", "ship"]
	if draft.release == "alpha":
		preview.phase = "early_access"
	elif draft.release == "ship":
		preview.phase = "live"
		preview.launch_scope = draft.get("launch_scope", "focused")
		preview.release_quality = Studio.meter(76 + Studio.mean(int(state.get("morale", 0)), 4) - Studio.mean(int(state.debt), 2))
	var support_rate := int(draft.get("support", 0))
	var work := Studio.share(Studio.throughput(state, draft), support_rate) if support_rate > 0 else 0
	var signals := {"support_work": work, "launched": fresh_launch, "new_promise": {}}
	if draft.promise != "":
		var feature_id := String(draft.promise)
		signals.new_promise = {"id": "promise-" + feature_id, "audience": Commitments.audience_for(feature_id)}
	var amount := 0
	for line: Dictionary in revenue(preview, draft, signals):
		amount += int(line.amount)
	return amount


static func support_required(state: Dictionary) -> int:
	var audience := int(state.get("active_players", 0))
	if state.phase == "early_access":
		return 5 + Studio.mean(audience, 310)
	if state.phase == "live":
		var wide: bool = state.get("launch_scope", "") == "expansive"
		return (15 if wide else 8) + Studio.mean(audience, 250 if wide else 340)
	return 0


static func operations_cost(state: Dictionary) -> int:
	var active := int(state.get("active_players", 0))
	if state.phase == "early_access":
		return 1800 + active
	if state.phase == "live":
		return 4600 + active * 2 if state.get("launch_scope", "") == "expansive" else 1800 + active
	return 0


static func _appeal(state: Dictionary, cohort: Dictionary, outstanding: int, public: bool) -> int:
	var trust := int(cohort.trust)
	var hype := int(state.hype)
	var credibility := int(state.credibility)
	var quality := int(state.get("release_quality", 0)) if state.phase == "live" else 68 - int(state.debt)
	var value := trust
	match String(cohort.id):
		"founders":
			value = Studio.mean(trust * 2 + hype, 3) - outstanding * 9
		"craft":
			value = Studio.mean(trust + (quality * 2 if public else credibility), 3 if public else 2)
		"spectators":
			value = Studio.mean(hype * 2 + trust, 3)
		"accountability":
			value = Studio.mean(trust + credibility * 2, 3) - outstanding * 13 - Studio.mean(int(state.get("exposure", 0)), 5)
	return Studio.meter(value + Studio.mean(int(state.get("market", 55)) - 55, 3))


static func _promotion_rate(draft: Dictionary, state: Dictionary, cohort: Dictionary, creator: Dictionary) -> int:
	var rate := 0
	match String(draft.marketing):
		"update":
			rate = 40 if cohort.id in ["craft", "accountability"] else 25
		"sponsored":
			rate = 110 if cohort.id in ["founders", "spectators"] else 64
		"spectacle":
			rate = maxi(46, 200 - int(state.get("spectacle_streak", 0)) * 32)
			if cohort.id == "spectators":
				rate += 47
			elif cohort.id == "accountability":
				rate = Studio.share(rate, 25)
	if (not creator.is_empty() and cohort.id == creator.get("audience")
			and draft.marketing != "quiet"):
		rate += Studio.mean(int(creator.reach) + int(creator.trust), 3)
	return rate


static func _difficulty_rate(state: Dictionary, value: int) -> int:
	return Studio.share(value, {"forgiving": 112, "standard": 100, "brutal": 87}.get(state.difficulty, 100))


static func _conversion(prospects: int, rate: int) -> int:
	return mini(prospects, Studio.mean(prospects * clampi(rate, 0, 10000), 10000))


static func _available_pledges(cohort: Dictionary) -> int:
	return maxi(0, int(cohort.pledgers) - int(cohort.activated_pledgers) - int(cohort.get("withdrawn_pledges", 0)))


static func _churn_rate(cohort: Dictionary, appeal: int, deficit: int, outstanding: int) -> int:
	var sensitivity := 3 if cohort.id in ["craft", "accountability"] else 2
	var novelty := Studio.mean(100 - appeal, 4) if cohort.id == "spectators" else Studio.mean(100 - appeal, 9)
	return clampi(3 + sensitivity * deficit + novelty + (outstanding * 4 if cohort.id != "spectators" else 0), 2, 85)


static func _returning_players(cohort: Dictionary, appeal: int, deficit: int, outstanding: int) -> int:
	if deficit != 0 or outstanding != 0 or appeal < 55 or int(cohort.trust) < 55:
		return 0
	var lapsed := maxi(0, int(cohort.churned) - int(cohort.get("returned", 0)))
	return Studio.share(lapsed, 2 + Studio.mean(appeal + int(cohort.trust), 35))


static func _late_promises(promises: Array, id: String) -> int:
	var count := 0
	for promise: Dictionary in promises:
		if promise.get("audience", "founders") == id and promise.status == "late":
			count += 1
	return count


static func _divert_prospects(state: Dictionary, cohort: Dictionary, rival: Dictionary) -> int:
	if rival.is_empty():
		return 0
	var feature: String = String(rival.get("feature", ""))
	var audience := {"housing": ["founders", "craft"], "weather": ["spectators", "founders"]}
	if cohort.id not in audience.get(feature, []):
		return 0
	var rate := 3 if Studio.is_complete(Studio.find(state.features, feature)) else 8
	var diverted := Studio.share(int(cohort.prospects), rate)
	cohort.prospects -= diverted
	cohort.lost_to_rivals = int(cohort.get("lost_to_rivals", 0)) + diverted
	return diverted


static func _cohort_trust(state: Dictionary, cohort: Dictionary, outstanding: int, deficit: int, refunded: bool) -> int:
	var faction := Studio.find(state.factions, String(cohort.id))
	var change := int(faction.get("trust", cohort.trust)) - int(cohort.trust)
	var trend := Studio.mean(change, 4)
	if refunded:
		trend += clampi(change - trend, -4, 4)
	if state.phase in ["early_access", "live"] and deficit == 0 and outstanding == 0 and change > 0:
		trend = maxi(1, trend)
	var support_penalty := Studio.mean(deficit, 3) if cohort.id in ["craft", "accountability"] else Studio.mean(deficit, 6)
	return Studio.meter(int(cohort.trust) + trend - outstanding * 3 - support_penalty)


static func _audience_note(id: String, deficit: int, outstanding: int) -> String:
	if outstanding > 0 and id != "spectators":
		return "Still waiting on an overdue commitment."
	if deficit > 0 and id in ["craft", "accountability"]:
		return "Unanswered support tickets made it harder to keep players."
	return {
		"founders": "They are here for the original pitch.",
		"craft": "They look for a build that plays well.",
		"accountability": "They pay attention to promises and follow-through.",
		"spectators": "They follow the studio while it makes news."
	}.get(id, "They are watching the studio.")


static func _record_funding_milestones(state: Dictionary) -> void:
	if state.phase == "live":
		return
	for promise: Dictionary in state.promises:
		if promise.status in ["open", "late"] and not bool(promise.get("funded", false)) and int(promise.get("funding_goal", 0)) <= int(state.funds_raised):
			promise.funded = true
			promise["funded_month"] = state.month
			state.hype = Studio.meter(int(state.hype) + 3)
