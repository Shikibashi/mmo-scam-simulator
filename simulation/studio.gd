extends RefCounted

const STAFF_COST := {"steady": 0, "hire": 6200, "retain": 3400, "crunch": 1100}
const MARKETING_COST := {"quiet": 0, "update": 900, "sponsored": 5900, "spectacle": 10500}
const RELEASE_COST := {"hold": 0, "alpha": 3200, "ship": 7500}
const FOCUSED_FEATURES := ["netcode", "world", "combat", "tooling"]


static func find(records: Array, id: String) -> Dictionary:
	for item: Dictionary in records:
		if item.id == id:
			return item
	return {}


static func meter(value: int) -> int:
	return clampi(value, 0, 100)


static func roll(state: Dictionary, domain: String) -> int:
	var key := "%d/%d/%s" % [int(state.seed), int(state.month), domain]
	return key.sha256_text().substr(0, 7).hex_to_int()


static func share(value: int, percent: int) -> int:
	@warning_ignore("integer_division")
	return value * percent / 100


static func mean(total: int, count: int) -> int:
	@warning_ignore("integer_division")
	return total / maxi(1, count)


static func is_complete(feature: Dictionary) -> bool:
	return not feature.is_empty() and feature.work >= feature.required


static func available(features: Array, feature: Dictionary) -> bool:
	if is_complete(feature):
		return false
	for dependency: String in feature.get("prerequisites", []):
		if not is_complete(find(features, dependency)):
			return false
	return true


static func core_progress(features: Array) -> int:
	var complete := 0
	var total := 0
	for feature: Dictionary in features:
		if feature.core:
			complete += int(feature.work)
			total += int(feature.required)
	return mean(100 * complete, total)


static func payroll(staff: Array, released: bool) -> int:
	var cost := 4100 if released else 2700
	for member: Dictionary in staff:
		cost += 2050 + 95 * int(member.skill)
	return cost


static func launch_error(state: Dictionary, scope: String) -> String:
	if int(state.get("ruleset", 1)) == 1:
		if state.released or core_progress(state.features) < 100 or state.debt > 55:
			return "Shipping requires all core work, manageable debt, and an unreleased game."
		return ""
	if state.released:
		return "Parish of Stars has already shipped."
	if scope not in ["focused", "expansive"]:
		return "Choose a focused or expansive launch."
	var missing := PackedStringArray()
	for feature: Dictionary in state.features:
		if feature.core and (scope == "expansive" or feature.id in FOCUSED_FEATURES) and not is_complete(feature):
			missing.append(feature.name)
	if not missing.is_empty():
		return "Required for this launch: %s." % ", ".join(missing)
	var limit := 55 if scope == "focused" else 45
	return "Reduce technical debt to %d or below for this launch." % limit if state.debt > limit else ""


static func release_cost(state: Dictionary, draft: Dictionary) -> int:
	if int(state.get("ruleset", 1)) >= 2 and draft.release == "ship" and draft.get("launch_scope") == "expansive":
		return 12500
	return int(RELEASE_COST[draft.release])


static func throughput(state: Dictionary, draft: Dictionary) -> int:
	var skill := 0
	for member: Dictionary in state.staff:
		skill += int(member.skill)
	if draft.staffing == "hire":
		skill += 7
	var culture: int = 70 + mean(int(state.morale), 3) - mean(int(state.debt), 2) - mean(int(state.culture.conflict), 6)
	if draft.feature in ["netcode", "tooling", "economy"]:
		for member: Dictionary in state.staff:
			if String(member.role).contains("engineer"):
				skill += 2
	elif draft.feature in ["world", "quests", "weather", "ecology"]:
		for member: Dictionary in state.staff:
			if member.role in ["Producer", "World designer"]:
				skill += 3
	var capacity := share(skill, culture)
	return capacity + 14 if draft.staffing == "crunch" else capacity


static func planned_capacity(state: Dictionary, draft: Dictionary, reserved_work: int = 0) -> Dictionary:
	var work := throughput(state, draft)
	var maintenance := share(work, int(draft.maintenance))
	var support := share(work, int(draft.get("support", 0))) if int(state.get("ruleset", 1)) >= 2 else 0
	return {"capacity": work, "maintenance": maintenance, "support": support,
		"feature": maxi(0, work - maintenance - support - reserved_work)}


static func produce(state: Dictionary, draft: Dictionary, roster: Array, reserved_work: int = 0) -> Dictionary:
	var joined := {}
	var departed := {}
	var available_work := planned_capacity(state, draft, reserved_work)
	var morale_change := 0
	match String(draft.staffing):
		"hire":
			for candidate: Dictionary in roster:
				if find(state.staff, candidate.id).is_empty() and candidate.id not in state.departed_ids:
					joined = candidate.duplicate(true)
					joined["morale"] = state.morale
					state.staff.append(joined)
					break
		"retain":
			morale_change += 8
		"crunch":
			morale_change -= 11
			state.debt = meter(state.debt + 6)
		_:
			morale_change += 1
	var maintenance: int = available_work.maintenance
	state.debt = meter(int(state.debt) - mean(maintenance, 3))
	var feature := find(state.features, draft.feature)
	var completed: Array = []
	var actual_work := 0
	if not feature.is_empty():
		var before := int(feature.work)
		feature.work = mini(feature.required, before + int(available_work.feature))
		actual_work = int(feature.work) - before
		if is_complete(feature) and actual_work > 0:
			completed.append(feature.duplicate(true))
			morale_change += 3
			state.credibility = meter(state.credibility + (3 if feature.core else 2))
	if int(draft.maintenance) < 25 and actual_work > 0:
		state.debt = meter(state.debt + 2)
	if int(state.cash) < payroll(state.staff, state.released):
		morale_change -= 3
	if state.credibility <= 25:
		morale_change -= 2
	if state.culture.conflict >= 40:
		morale_change -= 2
	for member: Dictionary in state.staff:
		var variation := roll(state, "morale/" + String(member.id)) % 3 - 1
		member.morale = meter(member.morale + morale_change + variation)
		if member.morale < 31 and (member.morale <= 12 or roll(state, "turnover/" + String(member.id)) % 100 < 34):
			if departed.is_empty():
				departed = member.duplicate(true)
	if not departed.is_empty():
		state.staff.erase(find(state.staff, departed.id))
		state.departed_ids.append(departed.id)
		state.hype = meter(state.hype - 3)
		state.exposure = meter(state.exposure + 5)
	var morale_total := 0
	for member: Dictionary in state.staff:
		morale_total += int(member.morale)
	state.morale = mean(morale_total, state.staff.size())
	return {"work": actual_work, "completed": completed, "hiring": joined, "departing": departed,
		"support_work": available_work.support, "case_work": reserved_work}


static func update_culture(state: Dictionary, draft: Dictionary) -> void:
	var alignment: Dictionary = state.culture
	var engineering := 3 if draft.maintenance >= 25 else -1
	var commercial := 1 if draft.marketing == "update" else -1
	if draft.marketing in ["sponsored", "spectacle"]:
		commercial += 5
		engineering -= 4
	if draft.staffing == "crunch":
		engineering -= 9
		commercial += 3
	if draft.staffing == "retain":
		engineering += 6
		commercial += 5
	if state.exposure >= 50:
		commercial -= 3
	alignment.engineering = meter(int(alignment.engineering) + engineering)
	alignment.commercial = meter(int(alignment.commercial) + commercial)
	var split := absi(int(alignment.engineering) - int(alignment.commercial))
	alignment.conflict = meter(int(alignment.conflict) + (5 if split > 24 else -5))


static func training_notes(state: Dictionary) -> Array:
	var notes: Array = []
	if state.debt >= 35:
		notes.append("Technical debt is consuming delivery capacity. Assign engineers to maintenance.")
	if state.morale <= 38:
		notes.append("Staff morale is low. Another month of crunch may cost you a developer.")
	if state.culture.conflict >= 25:
		notes.append("Engineering and commercial leads disagree on priorities. Their disputes are costing production time.")
	return notes
