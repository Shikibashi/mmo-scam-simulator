extends RefCounted

const Studio = preload("res://simulation/studio.gd")


static func apply_promotion(state: Dictionary, draft: Dictionary) -> void:
	state.hype = Studio.meter(state.hype - 2 - Studio.mean(state.hype, 30))
	match String(draft.marketing):
		"quiet":
			state.exposure = Studio.meter(state.exposure - 3)
		"update":
			state.hype = Studio.meter(state.hype + 5)
			state.exposure = Studio.meter(state.exposure - 2)
			if state.debt < 38:
				state.credibility = Studio.meter(state.credibility + 2)
		"sponsored":
			state.hype = Studio.meter(state.hype + 11)
			state.exposure = Studio.meter(state.exposure + 1)
		"spectacle":
			state.hype = Studio.meter(state.hype + 22)
			var trend: int = 4 + mini(5, int(state.spectacle_streak) * 2)
			state.exposure = Studio.meter(state.exposure + trend)
			state.credibility = Studio.meter(state.credibility - 2)
	state.spectacle_streak = state.spectacle_streak + 1 if draft.marketing == "spectacle" else 0
	if draft.creator != "":
		var creator := Studio.find(state.creators, draft.creator)
		creator.trust = Studio.meter(creator.trust + (5 if draft.marketing in ["sponsored", "spectacle"] else 2))
		var boost := mini(13, Studio.mean(int(creator.reach) + int(creator.trust), 13))
		if draft.creator == state.last_creator:
			boost = Studio.mean(boost, 2)
		elif String(creator.audience) == String(state.last_audience):
			boost = Studio.share(boost, 65)
		state.hype = Studio.meter(state.hype + boost)
		var faction := Studio.find(state.factions, creator.audience)
		if not faction.is_empty():
			faction.trust = Studio.meter(faction.trust + (3 if creator.trust >= 55 else -2))
		state.last_audience = creator.audience
	state.last_creator = draft.creator


static func update_promises(state: Dictionary, feature_id: String) -> Dictionary:
	var done: Array = []
	var late: Array = []
	var new_promise := {}
	var new_claims := 0
	if feature_id != "":
		var feature := Studio.find(state.features, feature_id)
		var due: int = state.month + (4 if feature.core else 5)
		new_promise = {
			"id": "promise-" + feature_id, "feature": feature_id, "feature_name": feature.name,
			"announced": state.month, "due": due, "status": "open", "backers": 0,
			"funding_goal": feature.funding_goal, "funded": int(feature.funding_goal) <= int(state.funds_raised)
		}
		state.promises.append(new_promise)
		state.hype = Studio.meter(state.hype + (7 if feature.core else 14))
	for promise: Dictionary in state.promises:
		if promise.status == "fulfilled":
			continue
		if Studio.is_complete(Studio.find(state.features, promise.feature)):
			promise.status = "fulfilled"
			promise["fulfilled"] = state.month
			done.append(promise.duplicate(true))
			state.credibility = Studio.meter(state.credibility + 7)
			state.community = Studio.meter(state.community + 6)
			state.exposure = Studio.meter(state.exposure - 4)
			continue
		if promise.due <= state.month and promise.status == "open":
			promise.status = "late"
			late.append(promise.duplicate(true))
			new_claims += 1400 + int(promise.backers) * 9
			state.credibility = Studio.meter(state.credibility - 8)
			state.community = Studio.meter(state.community - 11)
			state.exposure = Studio.meter(state.exposure + 9)
		elif promise.status == "late":
			new_claims += 140 + int(promise.backers)
			if (int(state.month) - int(promise.due)) % 3 == 0:
				state.community = Studio.meter(state.community - 2)
				state.exposure = Studio.meter(state.exposure + 2)
	state.refund_due += new_claims
	return {"late": late, "kept": done, "new_promise": new_promise, "claims": new_claims}


static func react(state: Dictionary, draft: Dictionary, signals: Dictionary) -> void:
	var shock := Studio.roll(state, "market") % 13 - 6
	var anchor := 70 if state.modifier == "hot_market" else 54
	state.market = Studio.meter(state.market + shock + Studio.mean(anchor - int(state.market), 5))
	var rising_rival := {}
	var rival_releases: Array[Dictionary] = []
	for rival: Dictionary in state.rivals:
		var old := int(rival.progress)
		rival.progress = mini(100, old + int(rival.get("pace", 4)) - 2 + Studio.roll(state, "rival/" + String(rival.id)) % 5)
		if old < 65 and rival.progress >= 65:
			rising_rival = rival.duplicate(true)
			rival_releases.append(rising_rival)
			state.market = Studio.meter(state.market - 7)
			state.hype = Studio.meter(state.hype - 5)
			var competing_promise := Studio.find(state.promises, "promise-" + String(rival.feature))
			if not competing_promise.is_empty() and competing_promise.status != "fulfilled":
				state.credibility = Studio.meter(state.credibility - 4)
	signals["rival"] = rising_rival
	if int(state.get("ruleset", 1)) >= 2:
		signals["rivals"] = rival_releases
	var average := 0
	for faction: Dictionary in state.factions:
		var trust := int(faction.get("trust", 54))
		var tilt := Studio.mean(int(state.community) - trust, 6)
		if not signals.completed.is_empty():
			tilt += 2
		if not signals.late.is_empty():
			tilt -= 3
		if bool(signals.launched):
			tilt += 5
		if faction.id == "founders" and draft.marketing == "spectacle":
			tilt += 4
		if faction.id in ["accountability", "craft"] and draft.marketing == "spectacle":
			tilt -= 3
		faction.trust = Studio.meter(trust + tilt)
		faction.sentiment = faction.trust
		average += int(faction.trust) * int(faction.size)
	var faction_trust := Studio.mean(average, 100)
	var social_drift := Studio.mean(faction_trust - int(state.community), 5)
	social_drift += (1 if draft.marketing == "update" else 0)
	social_drift += (2 if not signals.completed.is_empty() else 0)
	social_drift -= (2 if draft.marketing == "spectacle" and state.credibility < 45 else 0)
	state.community = Studio.meter(state.community + social_drift)
	signals["creator_turn"] = {}
	for creator: Dictionary in state.creators:
		var old_stance := String(creator.allegiance)
		var pressure: int = (1 if state.credibility >= 52 else -2) + (2 if not signals.completed.is_empty() else 0)
		if not signals.late.is_empty():
			pressure -= 3 + Studio.mean(int(creator.credibility), 28)
		if not signals.departing.is_empty():
			pressure -= 2
		if creator.id == draft.creator:
			pressure += 1
		elif creator.get("rival", "") == draft.creator and draft.creator != "":
			pressure += 1 if draft.marketing == "update" else -3
		creator.trust = Studio.meter(creator.trust + pressure)
		creator.reach = Studio.meter(creator.reach + Studio.roll(state, "reach/" + String(creator.id)) % 7 - 3)
		creator.allegiance = "loyal" if creator.trust >= 66 else ("critical" if creator.trust < 34 else "neutral")
		if old_stance != creator.allegiance and signals.creator_turn.is_empty():
			signals.creator_turn = creator.duplicate(true)


static func revenue(state: Dictionary, draft: Dictionary, signals: Dictionary) -> Array:
	var result: Array = []
	var demand: int = 5500 + int(state.hype) * 112 + int(state.credibility) * 115 + int(state.market) * 85 + int(state.community) * 32
	demand += (Studio.roll(state, "sales") % 2401) - 1200
	if state.month <= 3:
		demand += 12500 - (int(state.month) - 1) * 4100
	elif state.month > 10:
		demand -= mini(4200, (int(state.month) - 10) * 200)
	demand -= mini(7800, Studio.mean(int(state.backers), 4))
	if state.difficulty == "forgiving":
		demand = Studio.share(demand, 113)
	elif state.difficulty == "brutal":
		demand = Studio.share(demand, 88)
	if not signals.new_promise.is_empty():
		demand += 4900
	var money := maxi(1500, demand)
	if draft.marketing == "spectacle":
		money += maxi(1400, 15300 - 3100 * int(state.spectacle_streak))
	elif draft.marketing == "sponsored":
		money += 5200
	var count := Studio.mean(money, 45)
	state.backers += count
	if not signals.new_promise.is_empty():
		signals.new_promise.backers = Studio.mean(count, 2)
	if not state.released:
		state.funds_raised += money
		for promise: Dictionary in state.promises:
			if not promise.funded and int(promise.funding_goal) <= int(state.funds_raised):
				promise.funded = true
				promise["funded_month"] = state.month
				state.hype = Studio.meter(state.hype + 3)
	if state.released:
		result.append({"label": "Game sales and renewals", "amount": money + 4000 + int(state.release_quality) * 170})
	elif state.phase == "early_access":
		result.append({"label": "Early-access memberships", "amount": money + 4800 + int(state.hype) * 95})
	else:
		result.append({"label": "Crowdfunding pledges", "amount": money})
	return result
