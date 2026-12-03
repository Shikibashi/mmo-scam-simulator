extends SceneTree

const Campaign = preload("res://simulation/campaign.gd")
const Policies = preload("res://tests/campaign_policy.gd")

const MAIN := "main"
const FIXTURES := [
	["successful_release", "development", 100_079, "engineer", "standard", MAIN],
	["perpetual_alpha", "partial_alpha", 100_079, "promoter", "standard", MAIN],
	["acquisition", "sell", 100_079, "producer", "standard", MAIN],
	["bankruptcy", "expand", 100_079, "promoter", "brutal", "credit_crunch"],
	["community_revolt", "provoke", 97, "engineer", "standard", MAIN],
	["regulatory_intervention", "escalate", 100_079, "promoter", "forgiving", MAIN],
	["studio_turnaround", "development", 100_079, "engineer", "standard", "after_the_leak"],
]


func _initialize() -> void:
	var options := _parse_args()
	var failures := 0
	var runs := 0
	for fixture: Array in FIXTURES:
		var expected: String = str(fixture[0])
		if str(options.get("ending", expected)) != expected:
			continue
		runs += 1
		var policy: String = str(options.get("policy", fixture[1]))
		var seed_value: int = int(options.get("seed", fixture[2]))
		var founder: String = str(options.get("founder", fixture[3]))
		var difficulty: String = str(options.get("difficulty", fixture[4]))
		var scenario: String = str(options.get("scenario", fixture[5]))
		var state: Dictionary = Campaign.new_campaign(seed_value, founder, difficulty, scenario, "none", "full", 1)
		var warned_regulatory := false
		var warned_revolt := false
		for _step in range(int(state.max_months)):
			if not state.ending.is_empty():
				break
			var before: Dictionary = state
			var draft := _choose(before, policy)
			var result: Dictionary = Campaign.resolve_month(before, draft)
			if not result.ok:
				printerr("FAIL: ", expected, " rejected draft at month ", before.month, ": ", result.error)
				break
			state = result.state
			if state.ending.is_empty():
				warned_regulatory = warned_regulatory or int(state.get("watch_since", 0)) > 0
				warned_revolt = warned_revolt or int(state.get("unrest", 0)) > 0
			if options.has("trace"):
				print("month %d: %s cash=%d cred=%d hype=%d community=%d exposure=%d refunds=%d (%s)" % [
					before.month, draft, state.cash, state.credibility, state.hype,
					state.community, state.exposure, state.refund_due, state.ending,
				])
		print("%s -> %s in month %s (seed %d, policy %s, %s / %s / %s)" % [
			expected, state.ending, state.month, seed_value, policy, founder, difficulty, scenario,
		])
		if state.ending != expected:
			failures += 1
			continue
		if expected == "perpetual_alpha":
			var missing_core: bool = state.features.any(func (feature: Dictionary) -> bool: return bool(feature.core) and int(feature.work) < int(feature.required))
			if not missing_core or "alpha_open" not in state.achievements:
				printerr("FAIL: The perpetual alpha fixture must sell early access with unfinished core work.")
				failures += 1
				continue
		if not str(state.get("ending_summary", "")).is_empty() and expected in state.achievements:
			if expected == "regulatory_intervention" and not warned_regulatory:
				printerr("FAIL: Intervention requires an earlier warning.")
				failures += 1
			if expected == "community_revolt" and not warned_revolt:
				printerr("FAIL: Revolt requires earlier signs of unrest.")
				failures += 1
		else:
			printerr("FAIL: ", expected, " did not unlock with an epilogue.")
			failures += 1
	if runs == 0:
		printerr("No ending fixture matched the request.")
		quit(2)
		return
	print("Endings: %d of %d routes verified" % [runs - failures, runs])
	quit(0 if failures == 0 else 1)


func _choose(state: Dictionary, policy: String) -> Dictionary:
	if policy in Policies.IDS:
		return Policies.draft_for(state, policy)
	if policy == "partial_alpha":
		var alpha: Dictionary = Policies.draft_for(state, "promotion")
		if state.phase == "early_access":
			alpha.feature = ""
			alpha.promise = ""
			alpha.staffing = "steady"
		return alpha
	if policy == "sell":
		var sale: Dictionary = Policies.draft_for(state, "balanced")
		sale.acquisition = state.acquisition_offer
		return sale
	var draft: Dictionary = Campaign.default_draft(state)
	draft.maintenance = 0
	if policy == "expand":
		draft.staffing = "hire"
		draft.marketing = "spectacle"
	elif policy in ["provoke", "escalate"]:
		draft.feature = ""
		if policy == "escalate" and int(state.month) <= 2:
			draft.feature = Campaign.default_draft(state).feature
		draft.marketing = "spectacle" if policy == "escalate" or int(state.month) <= 2 else "quiet"
		var promises := ["weather", "ecology", "housing", "caravans", "combat"]
		for feature_id: String in promises:
			var used := false
			for promise: Dictionary in state.promises:
				used = used or promise.feature == feature_id
			if not used:
				draft.promise = feature_id
				break
		if policy == "escalate":
			if not bool(state.released) and state.phase != "early_access":
				_try_choice(state, draft, "release", "alpha")
			draft.crisis_choice = _worst_response(state, policy)
	if not Campaign.preview_month(state, draft).ok:
		draft.marketing = "quiet"
	if not Campaign.preview_month(state, draft).ok:
		draft.staffing = "steady"
	if not Campaign.preview_month(state, draft).ok:
		draft.crisis_choice = Campaign.default_draft(state).crisis_choice
	if not Campaign.preview_month(state, draft).ok:
		draft = Campaign.default_draft(state)
	return draft


func _try_choice(state: Dictionary, draft: Dictionary, field: String, value: Variant) -> void:
	var previous: Variant = draft[field]
	draft[field] = value
	if not Campaign.preview_month(state, draft).ok:
		draft[field] = previous


func _worst_response(state: Dictionary, policy: String) -> String:
	var winner: String = str(Campaign.default_draft(state).crisis_choice)
	var best := -10_000
	for option: Dictionary in state.pending_crisis.get("options", []):
		if int(option.cost) > maxi(0, int(state.cash)):
			continue
		var effect: Dictionary = option.get("effects", {})
		var exposure: int = int(effect.get("exposure", 0))
		var unrest: int = -int(effect.get("community", 0))
		var score: int = 4 * exposure + unrest if policy == "escalate" else 4 * unrest - exposure
		if score > best:
			winner = str(option.id)
			best = score
	return winner


func _parse_args() -> Dictionary:
	var options := {}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--"):
			var fields := argument.substr(2).split("=", true, 1)
			options[fields[0]] = fields[1] if fields.size() > 1 else true
	return options
