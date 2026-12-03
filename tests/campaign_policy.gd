extends RefCounted

const Campaign = preload("res://simulation/campaign.gd")
const IDS: Array[String] = ["development", "promotion", "balanced", "recovery"]


static func draft_for(state: Dictionary, strategy: String) -> Dictionary:
	var draft: Dictionary = Campaign.default_draft(state)
	var month: int = int(state.month)
	var active := _next_feature(state)
	var core_ready := _core_ready(state)
	var cash: int = int(state.cash)
	var phase: String = str(state.phase)
	var debt: int = int(state.debt)
	var exposure: int = int(state.exposure)
	draft.feature = active
	draft.crisis_choice = _choose_response(state, strategy)
	draft.acquisition = false
	match strategy:
		"development":
			draft.maintenance = 25 if debt >= 12 else 0
			draft.marketing = "update"
			draft.staffing = "retain" if int(state.morale) < 52 and cash > 35_000 else "steady"
			if month <= 5 and not active.is_empty():
				draft.promise = _near_delivery(state, active)
			if core_ready:
				draft.release = "ship"
		"promotion":
			draft.maintenance = 25 if debt > 45 else 0
			draft.marketing = "spectacle" if month <= 2 or (month % 4 == 0 and exposure < 38 and cash > 30_000) else "update"
			draft.staffing = "crunch" if month % 6 == 0 and int(state.morale) > 55 else "steady"
			if month <= 4 or (month % 5 == 0 and exposure < 40):
				draft.promise = _unpromised(state, false)
			if month >= 4 and phase != "early_access":
				draft.release = "alpha"
		"balanced":
			draft.maintenance = 25 if debt >= 20 else 0
			draft.marketing = "sponsored" if month % 4 == 0 and cash >= 45_000 else "update"
			if draft.marketing == "sponsored":
				draft.creator = _preferred_creator(state)
			draft.staffing = "hire" if month <= 10 and state.staff.size() < 5 and cash > 80_000 else "steady"
			if month <= 12 and month % 2 == 0:
				draft.promise = _near_delivery(state, active)
			if core_ready and int(state.credibility) > 55:
				draft.release = "ship"
			elif month >= 9 and phase != "early_access":
				draft.release = "alpha"
			draft.acquisition = cash < 65_000 and not state.released
		"recovery":
			draft.maintenance = 50 if debt > 30 else 25 if debt > 12 else 0
			draft.marketing = "update"
			draft.staffing = "retain" if int(state.morale) < 64 and cash > 30_000 else "steady"
			if month <= 4:
				draft.marketing = "spectacle" if month % 2 == 1 else "update"
				draft.promise = _unpromised(state, false)
			elif core_ready:
				draft.release = "ship"
	if state.released:
		draft.release = "hold"
		draft.promise = ""
	return _validated_draft(state, draft)


static func _validated_draft(state: Dictionary, draft: Dictionary) -> Dictionary:
	if Campaign.preview_month(state, draft).ok:
		return draft
	for field: String in ["acquisition", "promise", "release", "staffing", "marketing"]:
		match field:
			"acquisition": draft.acquisition = false
			"promise": draft.promise = ""
			"release": draft.release = "hold"
			"staffing": draft.staffing = "steady"
			"marketing":
				draft.marketing = "quiet"
				draft.creator = ""
		if Campaign.preview_month(state, draft).ok:
			return draft
	var fallback: Dictionary = Campaign.default_draft(state)
	if not state.pending_crisis.is_empty() and fallback.get("crisis_choice", "").is_empty():
		fallback.crisis_choice = _choose_response(state, "recovery")
	return fallback


static func _core_ready(state: Dictionary) -> bool:
	var found := false
	for feature: Dictionary in state.features:
		if feature.core:
			found = true
			if int(feature.work) < int(feature.required):
				return false
	return found


static func _next_feature(state: Dictionary) -> String:
	var winner := ""
	var best := -1_000_000
	for feature: Dictionary in state.features:
		if not _is_available(state, feature):
			continue
		var priority := (500 if feature.core else 0) - (int(feature.required) - int(feature.work))
		for promise: Dictionary in state.promises:
			if promise.feature == feature.id and str(promise.status) in ["active", "due", "late", "overdue", "pending", "open", "promised"]:
				priority += 260 - 3 * (int(promise.due) - int(state.month))
		if priority > best:
			winner = str(feature.id)
			best = priority
	return winner


static func _is_available(state: Dictionary, feature: Dictionary) -> bool:
	if int(feature.work) >= int(feature.required):
		return false
	for prerequisite: String in feature.get("prerequisites", []):
		for candidate: Dictionary in state.features:
			if candidate.id == prerequisite and int(candidate.work) < int(candidate.required):
				return false
	return true


static func _near_delivery(state: Dictionary, feature_id: String) -> String:
	for promise: Dictionary in state.promises:
		if promise.feature == feature_id:
			return ""
	for feature: Dictionary in state.features:
		if feature.id == feature_id:
			var remaining: int = int(feature.required) - int(feature.work)
			if remaining > 0 and (remaining <= 30 or remaining * 2 <= int(feature.required)):
				return feature_id
	return ""


static func _unpromised(state: Dictionary, core_only: bool) -> String:
	for feature: Dictionary in state.features:
		if (core_only and not feature.core) or int(feature.work) >= int(feature.required):
			continue
		var prior := false
		for promise: Dictionary in state.promises:
			if promise.feature == feature.id:
				prior = true
				break
		if not prior:
			return str(feature.id)
	return ""


static func _preferred_creator(state: Dictionary) -> String:
	var best := -1
	var winner := ""
	for creator: Dictionary in state.creators:
		var suitability: int = int(creator.trust) * 2 + int(creator.credibility) + mini(50, int(creator.reach))
		if suitability > best:
			winner = str(creator.id)
			best = suitability
	return winner


static func _choose_response(state: Dictionary, strategy: String) -> String:
	var crisis: Dictionary = state.pending_crisis
	if crisis.is_empty():
		return ""
	var best := -10_000
	var winner := ""
	for index in range(crisis.options.size()):
		var option: Dictionary = crisis.options[index]
		var cost: int = int(option.get("cost", 0))
		if cost > int(state.cash):
			continue
		var label := (str(option.label) + " " + str(option.id)).to_lower()
		@warning_ignore("integer_division")
		var score: int = -index * 2 - cost / 1000
		if strategy == "promotion" and int(state.exposure) < 38:
			score += _keyword_weight(label, ["promote", "hype", "momentum", "boost", "double", "defer"], 12)
		else:
			score += _keyword_weight(label, ["audit", "admit", "publish", "fix", "refund", "verify", "cut", "disclose", "document", "evidence"], 12)
			score -= _keyword_weight(label, ["silence", "deny", "double", "deflect", "delay"], 7)
		if score > best:
			best = score
			winner = str(option.id)
	return winner


static func _keyword_weight(label: String, words: Array[String], weight: int) -> int:
	for word: String in words:
		if word in label:
			return weight
	return 0
