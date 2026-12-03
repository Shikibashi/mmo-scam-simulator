extends RefCounted
## Full-campaign case schedules and challenge objectives. All progress lives in the save.

const Studio = preload("res://simulation/studio.gd")
const CASES_PATH := "res://content/campaign_arcs.json"
const CONTENT_PACK := 1
const MAIN_DATES := [[7, 10], [15, 20], [26, 31]]
const CHALLENGES := {
	"launch_weekend": "Launch Weekend",
	"independent_audit": "Independent Audit",
	"retention_bet": "The Retention Bet",
}
const EFFECT_FIELDS := ["hype", "credibility", "community", "morale", "debt", "exposure", "refund_due", "backers"]

static var _catalog: Array = []


static func challenge_title(id: String) -> String:
	return String(CHALLENGES.get(id, ""))


static func is_challenge(id: String) -> bool:
	return CHALLENGES.has(id)


static func enabled(state: Dictionary) -> bool:
	return state.get("content_pack", 0) == CONTENT_PACK


static func valid_state(state: Dictionary) -> bool:
	var season: Variant = state.get("season")
	if not season is Dictionary or not season.has_all(["act", "case_title", "next_milestone", "objectives",
		"challenge_result", "completed_cases", "seen", "schedule", "active", "closed"]):
		return false
	if not season.act is int or season.act not in [1, 2, 3] or not season.next_milestone is int:
		return false
	if not season.case_title is String or season.challenge_result not in ["", "Objectives met", "Objectives missed"]:
		return false
	if not season.seen is Array or not season.schedule is Array or not season.active is Dictionary or not season.closed is Array:
		return false
	if not season.completed_cases is int or season.completed_cases != season.closed.size() or not season.objectives is Array:
		return false
	for record: Variant in season.schedule:
		if not record is Dictionary or not record.get("id") is String or not record.get("month") is int:
			return false
	for record: Variant in season.closed:
		if not record is Dictionary or not record.get("opening") is String or not record.get("followup") is String:
			return false
	var active: Dictionary = season.active
	if not active.is_empty():
		if not active.get("id") is String or not active.get("due") is int:
			return false
		if active.has("choice") or active.has("incident"):
			if not active.get("choice") is String or not active.get("incident") is String:
				return false
	for goal: Variant in season.objectives:
		if not goal is Dictionary or not goal.get("id") is String or not goal.get("label") is String:
			return false
		if not goal.get("current") is int or not goal.get("target") is int or not goal.get("complete") is bool:
			return false
	return true


static func prepare_challenge(state: Dictionary) -> void:
	state.max_months = 12
	match String(state.scenario):
		"launch_weekend":
			state.cash = maxi(25000, int(state.cash) - 32000)
			state.phase = "early_access"
			state.release_quality = 54
			state.hype = maxi(43, int(state.hype))
			_set_feature_work(state, Studio.FOCUSED_FEATURES, 100)
			_set_feature_work(state, ["tooling"], 65)
			_rewrite_brief(state, "The launch invite has gone out",
				"The public alpha is already open. Finish the support tools, pick a release scope, and prove the launch can pay for itself.",
				["tooling", "promise-world"])
		"independent_audit":
			state.cash = maxi(29000, int(state.cash) - 19000)
			state.phase = "development"
			state.exposure = 69
			state.credibility = 36
			state.watch_since = 1
			state.promises[0].due = 2
			_set_feature_work(state, ["netcode", "world", "combat"], 70)
			var housing := Studio.find(state.features, "housing")
			state.promises.append({"id": "promise-housing", "feature": "housing", "feature_name": housing.name,
				"announced": 0, "due": 1, "status": "open", "backers": Studio.mean(int(state.backers), 3),
				"funding_goal": housing.funding_goal, "funded": false})
			_rewrite_brief(state, "The Receipts Office has opened a review",
				"The audit starts with two promises and a queue of inherited refund claims. The public test is ready to open and could fund the work of clearing those claims.",
				["promise-world", "promise-housing", "trace"])
		"retention_bet":
			state.cash = maxi(36000, int(state.cash) - 12000)
			state.phase = "live"
			state.released = true
			state.release_month = 1
			state.launch_scope = "focused"
			state.release_quality = 61
			state.credibility = maxi(55, int(state.credibility))
			_set_feature_work(state, Studio.FOCUSED_FEATURES, 100)
			_rewrite_brief(state, "The launch numbers have stopped arriving",
				"Parish of Stars is already live. Keep enough of its original audience, bring others back, and show that support pays for itself.",
				["tooling", "promise-world"])


static func _set_feature_work(state: Dictionary, ids: Array, percent: int) -> void:
	for feature: Dictionary in state.features:
		if feature.id in ids:
			feature.work = Studio.share(int(feature.required), percent)


static func _rewrite_brief(state: Dictionary, title: String, body: String, refs: Array) -> void:
	var briefing: Dictionary = state.feed[0]
	briefing.title = title
	briefing.body = body
	briefing.refs = refs


static func setup(state: Dictionary) -> void:
	state["content_pack"] = CONTENT_PACK
	state["season"] = {"act": 1, "case_title": "", "next_milestone": 0, "objectives": [],
		"challenge_result": "", "completed_cases": 0, "seen": [], "schedule": _schedule(state), "active": {}, "closed": []}
	match String(state.scenario):
		"launch_weekend":
			_seed_active(state, 880)
		"retention_bet":
			_seed_active(state, 2300)
		"independent_audit":
			state.refund_due = 5400
			var housing := Studio.find(state.promises, "promise-housing")
			housing.claim_due = mini(int(housing.principal_received), 3200)
	enter_month(state)
	update_objectives(state)


static func _seed_active(state: Dictionary, audience: int) -> void:
	var assigned := 0
	for index in range(state.cohorts.size()):
		var cohort: Dictionary = state.cohorts[index]
		var desired := audience - assigned if index == state.cohorts.size() - 1 else Studio.share(audience, int(state.factions[index].size))
		var active := mini(desired, int(cohort.prospects))
		cohort.active = active
		cohort.prospects -= active
		cohort.headline = "%d players are already on the service." % active
		assigned += active
	state["active_players"] = assigned


static func _schedule(state: Dictionary) -> Array[Dictionary]:
	var agenda: Array[Dictionary] = []
	if is_challenge(String(state.scenario)):
		for arc: Dictionary in _arcs():
			if arc.scenario == state.scenario:
				agenda.append({"id": arc.id, "month": 2})
		return agenda
	for index in range(MAIN_DATES.size()):
		var act := index + 1
		var pool := _arcs().filter(func(arc: Dictionary) -> bool: return arc.scenario == "main" and int(arc.act) == act)
		for month: int in MAIN_DATES[index]:
			if pool.is_empty():
				break
			var slot := posmod(Studio.roll(state, "season/%d/%d" % [act, month]), pool.size())
			var selected: Dictionary = pool.pop_at(slot)
			agenda.append({"id": selected.id, "month": month})
	return agenda


static func enter_month(state: Dictionary) -> void:
	var season: Dictionary = state.season
	season.act = mini(3, int((int(state.month) - 1) / 12.0) + 1)
	season.next_milestone = 0
	var active: Dictionary = season.active
	if not active.is_empty():
		season.next_milestone = maxi(int(state.month), int(active.get("due", state.month)))
	elif not season.schedule.is_empty():
		season.next_milestone = maxi(int(state.month), int(season.schedule[0].month))


static func next_case(state: Dictionary) -> Dictionary:
	var season: Dictionary = state.season
	var active: Dictionary = season.active
	if not active.is_empty():
		if int(active.due) <= int(state.month):
			var arc := Studio.find(_arcs(), String(active.id))
			return _event(arc, "followup", active) if not arc.is_empty() else {}
		return {}
	if season.schedule.is_empty() or int(season.schedule[0].month) > int(state.month):
		return {}
	var appointment: Dictionary = season.schedule.pop_front()
	var arc := Studio.find(_arcs(), String(appointment.id))
	if arc.is_empty() or int(state.month) + int(arc.delay) > int(state.max_months):
		enter_month(state)
		return {}
	season.seen.append(arc.id)
	season.active = {"id": arc.id, "due": state.month}
	season.case_title = arc.opening.title
	enter_month(state)
	return _event(arc, "opening", {})


static func _event(arc: Dictionary, stage: String, prior: Dictionary) -> Dictionary:
	var scene: Dictionary = arc[stage].duplicate(true)
	scene["id"] = "arc_%s_%s" % [arc.id, stage]
	scene["refs"] = []
	if stage == "followup":
		scene.refs.append(prior.incident)
		scene.options = scene.options.filter(
			func(option: Dictionary) -> bool: return option.get("requires", prior.choice) == prior.choice
		)
	return scene


static func after_response(state: Dictionary, incident: Dictionary) -> void:
	var season: Dictionary = state.season
	var active: Dictionary = season.active
	if incident.is_empty() or active.is_empty():
		return
	var prefix := "arc_%s_" % active.id
	if incident.crisis == prefix + "opening":
		var arc := Studio.find(_arcs(), String(active.id))
		if arc.is_empty():
			return
		active.choice = incident.choice
		active.incident = incident.id
		active.due = int(state.month) + int(arc.delay)
	elif incident.crisis == prefix + "followup":
		season.closed.append({"opening": active.incident, "followup": incident.id})
		season.completed_cases += 1
		season.active = {}
		season.case_title = ""


static func update_objectives(state: Dictionary) -> void:
	var objectives: Array = []
	match String(state.scenario):
		"launch_weekend":
			objectives.assign([
				_objective("ship", "Ship Parish of Stars", int(state.released), 1, "at_least", "boolean"),
				_objective("profitable", "Profitable live months", int(state.live_profit_months), 4),
				_objective("quality", "Release quality", int(state.release_quality), 65),
			])
		"independent_audit":
			objectives.assign([
				_objective("exposure", "Public exposure", int(state.exposure), 35, "at_most"),
				_objective("refunds", "Outstanding refunds", int(state.refund_due), 800, "at_most", "currency"),
				_objective("credibility", "Studio credibility", int(state.credibility), 59),
			])
		"retention_bet":
			objectives.assign([
				_objective("audience", "Active players", int(state.get("active_players", 0)), 4000),
				_objective("profitable", "Profitable live months", int(state.live_profit_months), 6),
				_objective("quality", "Release quality", int(state.release_quality), 70),
			])
	state.season.objectives = objectives


static func _objective(id: String, label: String, value: int, target: int, comparison: String = "at_least", unit: String = "") -> Dictionary:
	var complete := value <= target if comparison == "at_most" else value >= target
	return {"id": id, "label": label, "current": value, "target": target, "complete": complete,
		"comparison": comparison, "unit": unit}


static func finish(state: Dictionary) -> void:
	var season: Dictionary = state.season
	season.next_milestone = 0
	var objectives: Array = season.objectives
	if not objectives.is_empty():
		var success: bool = state.ending not in ["bankruptcy", "community_revolt", "regulatory_intervention"]
		for goal: Dictionary in objectives:
			success = success and bool(goal.complete)
		season.challenge_result = "Objectives met" if success else "Objectives missed"
	var refs: Array = state.get("closing_refs", [])
	if not season.closed.is_empty():
		var last_case: Dictionary = season.closed.back()
		for key in ["opening", "followup"]:
			if last_case[key] not in refs:
				refs.append(last_case[key])
		state["closing_refs"] = refs


static func validate_content() -> Array[String]:
	var errors: Array[String] = []
	var catalog := _arcs()
	if catalog.size() != 12:
		errors.append("Expected 12 campaign case files.")
	var seen := {}
	var main_counts := [0, 0, 0]
	var challenge_counts := {}
	for row: Variant in catalog:
		if not row is Dictionary or not row.has_all(["id", "act", "scenario", "opening", "followup", "delay"]):
			errors.append("Incomplete campaign case file.")
			continue
		var id := String(row.id)
		if not row.id is String or not id.is_valid_identifier() or seen.has(id):
			errors.append("Duplicate or invalid case ID: " + id)
		seen[id] = true
		if not _integer_in_range(row.act, 1, 3) or not _integer_in_range(row.delay, 1, 3):
			errors.append("Invalid case act or follow-up delay: " + id)
		elif row.scenario == "main":
			main_counts[int(row.act) - 1] += 1
		elif is_challenge(String(row.scenario)):
			challenge_counts[row.scenario] = int(challenge_counts.get(row.scenario, 0)) + 1
		else:
			errors.append("Invalid campaign case scenario: " + id)
		var opening_ids := _validate_scene(row.opening, id + "/opening", {}, false, errors)
		_validate_scene(row.followup, id + "/followup", opening_ids, true, errors)
	if main_counts != [3, 3, 3]:
		errors.append("Each campaign act needs three distinct case files.")
	for challenge: String in CHALLENGES:
		if int(challenge_counts.get(challenge, 0)) != 1:
			errors.append("Expected one case file for " + challenge + ".")
	return errors


static func _validate_scene(scene: Variant, label: String, opening_ids: Dictionary, followup: bool, errors: Array[String]) -> Dictionary:
	var ids := {}
	if not scene is Dictionary or not scene.has_all(["title", "source", "body", "options"]):
		errors.append("Incomplete case scene: " + label)
		return ids
	for field in ["title", "source", "body"]:
		if not scene[field] is String or String(scene[field]).strip_edges().is_empty():
			errors.append("Missing case scene text: " + label + "/" + field)
	if not scene.options is Array or scene.options.size() < 3:
		errors.append("Expected at least three case responses: " + label)
		return ids
	var free_response := false
	var gated := false
	var unconditionals := 0
	for choice: Variant in scene.options:
		if not choice is Dictionary or not choice.has_all(["id", "label", "description", "cost", "effects", "after"]):
			errors.append("Incomplete case response: " + label)
			continue
		var id := String(choice.id)
		if not choice.id is String or not id.is_valid_identifier() or ids.has(id) or not _valid_response(choice):
			errors.append("Invalid case response: " + label + "/" + id)
		ids[id] = true
		if choice.has("requires"):
			gated = true
			if not followup or not opening_ids.has(choice.requires):
				errors.append("Response references an unknown opening choice: " + label + "/" + id)
		else:
			unconditionals += 1
			free_response = free_response or (int(choice.cost) == 0 and int(choice.get("work", 0)) == 0)
	if not free_response or unconditionals < 3 or (followup and not gated):
		errors.append("Case scene lacks usable unconditional or evidence-based responses: " + label)
	return ids


static func _valid_response(choice: Dictionary) -> bool:
	for field in ["label", "description", "after"]:
		if not choice[field] is String or String(choice[field]).strip_edges().is_empty():
			return false
	var work: Variant = choice.get("work", 0)
	if not _integer_in_range(choice.cost, 0, 100000) or not _integer_in_range(work, 0, 12):
		return false
	if not choice.effects is Dictionary or choice.effects.is_empty():
		return false
	for field: String in choice.effects:
		if field not in EFFECT_FIELDS or not _integer_in_range(choice.effects[field], -100000, 100000):
			return false
	return true


static func _integer_in_range(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return float(value) >= low and float(value) <= high and float(value) == floorf(float(value))


static func _arcs() -> Array:
	if _catalog.is_empty() and FileAccess.file_exists(CASES_PATH):
		var contents: Variant = JSON.parse_string(FileAccess.get_file_as_string(CASES_PATH))
		if contents is Array:
			_catalog = contents
	return _catalog
