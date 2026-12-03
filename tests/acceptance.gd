extends SceneTree

const Campaign = preload("res://simulation/campaign.gd")
const Narrative = preload("res://content/narrative.gd")
const Catalog = preload("res://content/catalog.gd")
const Policies = preload("res://tests/campaign_policy.gd")

var _settlement_usec: Array[int] = []
var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	_test_content_catalog()
	_test_reproducibility()
	_test_rejected_drafts()
	_test_campaign_accounting()
	_test_duplicate_promises()
	_test_refunds_settle_once()
	_test_zero_discretionary_spend()
	_test_demo()
	_test_crisis_replay()
	_test_audience_overlap()
	_test_no_overtime()
	_test_active_investigation_warning()
	_test_unsustainable_ending_titles()
	_test_save_equivalent_replay()
	if _checks < 250:
		_failures.append("Too few checks ran for a full acceptance pass.")
	for failure: String in _failures:
		printerr("FAIL: ", failure)
	if not _settlement_usec.is_empty():
		_settlement_usec.sort()
		var p95_slot := mini(_settlement_usec.size() - 1, ceili(_settlement_usec.size() * 0.95) - 1)
		print("Headless settlement p95 %.3f ms across %d sampled turns." % [
			float(_settlement_usec[p95_slot]) / 1000.0, _settlement_usec.size(),
		])
	print("Acceptance: %d checks, %d failures" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _test_content_catalog() -> void:
	var full: Array = Narrative.crisis_catalog("full")
	var demo: Array = Narrative.crisis_catalog("demo")
	_check(full.size() >= 24, "Full edition must contain at least 24 authored crisis families.")
	_check(demo.size() >= 2 and demo.size() < full.size(), "Demo must contain a distinct smaller crisis catalog.")
	_check(Narrative.validate_content("full").is_empty(), "Full edition's authored catalog must validate.")
	_check(Narrative.validate_content("demo").is_empty(), "Demo edition's authored catalog must validate.")
	_check(Catalog.CREATORS.size() >= 8 and Catalog.FACTIONS.size() >= 4, "Audience model needs at least eight creator archetypes and four community factions.")
	var ids := {}
	for crisis: Dictionary in full:
		_check(not ids.has(crisis.id), "Crisis IDs must be unique: %s." % crisis.id)
		ids[crisis.id] = true
		_check(crisis.options.size() == 3, "Crisis %s must have three choices." % crisis.id)
		var free := false
		var option_ids := {}
		for option: Dictionary in crisis.options:
			_check(not option_ids.has(option.id), "Option IDs must be unique within %s." % crisis.id)
			option_ids[option.id] = true
			free = free or int(option.cost) == 0
		_check(free, "Crisis %s needs a free choice." % crisis.id)


func _test_reproducibility() -> void:
	var first: Dictionary = Campaign.new_campaign(24681357, "engineer", "standard", "main", "none", "full", 1)
	var second: Dictionary = Campaign.new_campaign(24681357, "engineer", "standard", "main", "none", "full", 1)
	_check(first == second, "The same seed and settings must produce identical starting states.")
	var diverse := false
	for seed_value in range(3, 13):
		var alternative: Dictionary = Campaign.new_campaign(seed_value, "engineer", "standard", "main", "none", "full", 1)
		if alternative.cash != first.cash or alternative.market != first.market or alternative.staff != first.staff:
			diverse = true
			break
	_check(diverse, "Different seeds must vary starting economics, market or team.")
	var draft: Dictionary = Campaign.default_draft(first)
	var snapshot: Dictionary = first.duplicate(true)
	var draft_snapshot: Dictionary = draft.duplicate(true)
	var a: Dictionary = Campaign.preview_month(first, draft)
	var b: Dictionary = Campaign.preview_month(first, draft)
	_check(a.ok and a == b, "An unchanged draft should have a stable, valid preview.")
	_check(first == snapshot and draft == draft_snapshot, "Preview must not mutate inputs.")
	var result_one: Dictionary = Campaign.resolve_month(first, draft)
	var result_two: Dictionary = Campaign.resolve_month(second, draft)
	_check(result_one.ok and result_one == result_two, "A valid draft must settle identically on equal input.")
	_check(first == snapshot and draft == draft_snapshot, "Settlement must not mutate its inputs.")


func _test_rejected_drafts() -> void:
	var state: Dictionary = Campaign.new_campaign(32517, "engineer", "standard", "main", "none", "full", 1)
	var frozen: Dictionary = state.duplicate(true)
	var invalid := {
		"feature": "nonexistent_feature",
		"maintenance": -5,
		"marketing": "nonexistent_marketing",
		"staffing": "nonexistent_staffing",
		"release": "ship",
	}
	for field: String in invalid:
		var draft: Dictionary = Campaign.default_draft(state)
		draft[field] = invalid[field]
		var preview: Dictionary = Campaign.preview_month(state, draft)
		var result: Dictionary = Campaign.resolve_month(state, draft)
		_check(not preview.ok and not result.ok, "Invalid '%s' must be rejected by preview and settlement." % field)
		_check(state == frozen, "Rejected '%s' must leave the month and finances unchanged." % field)


func _test_campaign_accounting() -> void:
	for strategy: String in Policies.IDS:
		var state: Dictionary = Campaign.new_campaign(6423, "engineer", "standard", "main", "none", "full", 1)
		for _step in range(36):
			if not state.ending.is_empty():
				break
			var before: Dictionary = state
			var draft: Dictionary = Policies.draft_for(before, strategy)
			var started := Time.get_ticks_usec()
			var result: Dictionary = Campaign.resolve_month(before, draft)
			_settlement_usec.append(Time.get_ticks_usec() - started)
			_check(result.ok, "%s month %d must accept its legal draft: %s" % [strategy, before.month, result.error])
			if not result.ok:
				break
			state = result.state
			_check_ledger(before, state)
			_check(state.history.size() == before.history.size() + 1, "One settlement adds one history entry.")
			_check(int(state.month) == int(before.month) + 1 or not state.ending.is_empty(), "A settlement advances one month or terminates.")
			_check(int(state.debt) >= 0 and int(state.refund_due) >= 0 and int(state.backers) >= 0, "Debt, refunds and backers must not be negative.")
			for meter: String in ["hype", "credibility", "community", "morale", "exposure"]:
				_check(int(state[meter]) >= 0 and int(state[meter]) <= 100, "%s outside bounded meter range." % meter)
			_check_references(state)
		_check(not state.ending.is_empty(), "%s must end within 36 settled months." % strategy)
		if not state.ending.is_empty():
			var after_ending: Dictionary = Campaign.resolve_month(state, Campaign.default_draft(state))
			_check(not after_ending.ok, "A completed run must reject a subsequent settlement.")


func _check_ledger(before: Dictionary, after: Dictionary) -> void:
	var income := 0
	var expense := 0
	for entry: Dictionary in after.ledger.entries:
		var amount: int = int(entry.amount)
		if amount > 0:
			income += amount
		elif amount < 0:
			expense -= amount
	_check(income == int(after.ledger.income), "Income must equal signed ledger credits.")
	_check(expense == int(after.ledger.expense), "Expense must equal absolute ledger debits.")
	_check(int(before.cash) + income - expense == int(after.cash), "Cash must reconcile to prior cash and ledger entries.")
	_check(int(after.ledger.month) == int(before.month), "Ledger period must be the settled month.")


func _check_references(state: Dictionary) -> void:
	var known: Dictionary = {}
	for id: Variant in state.get("departed_ids", []):
		known[str(id)] = true
	for records: Array in [state.features, state.staff, state.creators, state.promises, state.incidents, state.feed, state.rivals, state.factions]:
		for record: Dictionary in records:
			known[str(record.id)] = true
	for records: Array in [state.feed, state.incidents]:
		for record: Dictionary in records:
			for ref: Variant in record.get("refs", []):
				var key := str(ref)
				if ref is Dictionary:
					key = str(ref.get("id", ""))
				_check(known.has(key), "Narrative record %s references missing record %s." % [record.id, key])


func _test_duplicate_promises() -> void:
	var state: Dictionary = Campaign.new_campaign(4306, "engineer", "standard", "main", "none", "full", 1)
	var first: Dictionary = Campaign.default_draft(state)
	first.promise = str(state.features[0].id)
	var result: Dictionary = Campaign.resolve_month(state, first)
	_check(result.ok and result.state.promises.size() == state.promises.size() + 1, "An initial legal promise must create one durable commitment.")
	if not result.ok or result.state.promises.is_empty():
		return
	var after: Dictionary = result.state
	var baseline: Dictionary = Campaign.default_draft(after)
	var repeated := baseline.duplicate()
	repeated.promise = first.promise
	var ordinary: Dictionary = Campaign.resolve_month(after, baseline)
	var attempted: Dictionary = Campaign.resolve_month(after, repeated)
	_check(not attempted.ok or (ordinary.ok and attempted.state.promises == ordinary.state.promises and attempted.state.cash == ordinary.state.cash), "Duplicate promises must not mint income or add a second commitment.")


func _test_refunds_settle_once() -> void:
	var start: Dictionary = Campaign.new_campaign(4306, "engineer", "standard", "main", "none", "full", 1)
	start.refund_due = 3000
	var first: Dictionary = Campaign.resolve_month(start, Campaign.default_draft(start))
	_check(first.ok, "An existing refund obligation must not prevent settlement.")
	if not first.ok:
		return
	_check(int(first.state.refund_due) == 0 and _refund_payment(first.state) == 3000, "Settlement must reduce the claim by the precise cash debit.")
	var second: Dictionary = Campaign.resolve_month(first.state, Campaign.default_draft(first.state))
	_check(second.ok and _refund_payment(second.state) == 0, "A settled refund must not be charged a second time.")


func _refund_payment(state: Dictionary) -> int:
	for entry: Dictionary in state.ledger.entries:
		if str(entry.label) == "Refunds paid":
			return -int(entry.amount)
	return 0


func _test_zero_discretionary_spend() -> void:
	var state: Dictionary = Campaign.new_campaign(90909, "engineer", "standard", "main", "none", "full", 1)
	for _step in range(int(state.max_months)):
		if not state.ending.is_empty():
			break
		var draft: Dictionary = Campaign.default_draft(state)
		draft.feature = ""
		draft.maintenance = 0
		var settled: Dictionary = Campaign.resolve_month(state, draft)
		_check(settled.ok, "A no-discretionary-spend turn must remain playable.")
		if not settled.ok:
			break
		state = settled.state
		var salaries := 0
		for entry: Dictionary in state.ledger.entries:
			if entry.label == "Payroll and operating expenses":
				salaries = -int(entry.amount)
		_check(salaries > 0, "Doing nothing must still incur operating expenses.")
	_check(not state.released and state.ending not in ["successful_release", "studio_turnaround"], "Driving no production cannot produce a sustainable release.")


func _test_demo() -> void:
	var state: Dictionary = Campaign.new_campaign(52417, "engineer", "standard", "main", "none", "demo", 1)
	var encountered_crisis := false
	_check(int(state.max_months) == 6, "Demo horizon must be six months.")
	for _step in range(6):
		if not state.ending.is_empty():
			break
		if not state.pending_crisis.is_empty():
			encountered_crisis = true
			_check(state.pending_crisis.options.size() >= 3, "Demo crises need distinct choices.")
			var has_free := false
			for option: Dictionary in state.pending_crisis.options:
				has_free = has_free or int(option.cost) == 0
			_check(has_free, "A demo crisis must offer an affordable response even at zero cash.")
		var result: Dictionary = Campaign.resolve_month(state, Policies.draft_for(state, "development"))
		_check(result.ok, "Demo settlement must accept its legal draft.")
		if not result.ok:
			break
		state = result.state
	_check(encountered_crisis, "Demo must present an actionable crisis.")
	_check(state.ending == "demo_complete" and int(state.month) == 6, "Demo must end with a distinct six-month close.")
	if not state.ending.is_empty():
		_check(not Campaign.resolve_month(state, Campaign.default_draft(state)).ok, "No turn seven can be settled in the demo.")


func _test_crisis_replay() -> void:
	var state: Dictionary = Campaign.new_campaign(52417, "engineer", "standard", "main", "none", "demo", 1)
	for _step in range(5):
		if not state.pending_crisis.is_empty():
			break
		var advanced: Dictionary = Campaign.resolve_month(state, Campaign.default_draft(state))
		if not advanced.ok:
			break
		state = advanced.state
	if state.pending_crisis.is_empty():
		_check(false, "A demo crisis must exist to test outcome divergence.")
		return
	var first: Dictionary = Campaign.default_draft(state)
	var second := first.duplicate()
	first.crisis_choice = state.pending_crisis.options[0].id
	second.crisis_choice = state.pending_crisis.options[1].id
	var a: Dictionary = Campaign.resolve_month(state, first)
	var b: Dictionary = Campaign.resolve_month(state, second)
	_check(a.ok and b.ok, "The opening reserve must permit either showcase response.")
	if not a.ok or not b.ok:
		return
	_check(a.state.credibility != b.state.credibility or a.state.hype != b.state.hype or a.state.cash != b.state.cash, "Distinct crisis responses must leave distinct future constraints.")
	_check(a.state.incidents.size() > state.incidents.size(), "A crisis response must leave a durable incident.")
	var followup: Dictionary = Campaign.default_draft(a.state)
	followup.crisis_choice = first.crisis_choice
	var stale: Dictionary = Campaign.resolve_month(a.state, followup)
	var baseline: Dictionary = Campaign.resolve_month(a.state, Campaign.default_draft(a.state))
	_check(not stale.ok or (baseline.ok and stale.state.incidents == baseline.state.incidents and stale.state.cash == baseline.state.cash), "A stale crisis response must not repeat its original consequences.")


func _test_audience_overlap() -> void:
	var state: Dictionary = Campaign.new_campaign(808601, "engineer", "standard", "main", "none", "full", 1)
	var repeated := state.duplicate(true)
	repeated.last_creator = str(state.creators[0].id)
	repeated.last_audience = str(state.creators[0].audience)
	var draft: Dictionary = Campaign.default_draft(state)
	draft.marketing = "sponsored"
	draft.creator = str(state.creators[0].id)
	var fresh: Dictionary = Campaign.resolve_month(state, draft)
	var saturated: Dictionary = Campaign.resolve_month(repeated, draft)
	_check(fresh.ok and saturated.ok, "Sponsored outreach with a known creator must be legal.")
	if fresh.ok and saturated.ok:
		_check(int(fresh.state.hype) > int(saturated.state.hype), "Repeating the same creator should return less reach than opening a new audience.")
		_check(int(fresh.state.ledger.expense) == int(saturated.state.ledger.expense), "Repeated outreach should not reduce the fee.")


func _test_no_overtime() -> void:
	var state: Dictionary = Campaign.new_campaign(93, "engineer", "standard", "main", "no_overtime", "full", 1)
	var draft: Dictionary = Campaign.default_draft(state)
	draft.staffing = "crunch"
	_check(not Campaign.preview_month(state, draft).ok, "Hours on Record must disable crunch in forecasts.")
	_check(not Campaign.resolve_month(state, draft).ok, "Hours on Record must disable crunch in settlement.")


func _test_active_investigation_warning() -> void:
	var state: Dictionary = Campaign.new_campaign(1095, "engineer", "standard", "main", "none", "full", 1)
	state.month = 4
	state.watch_since = 2
	state.exposure = 65
	var draft: Dictionary = Campaign.default_draft(state)
	draft.feature = ""
	var result: Dictionary = Campaign.resolve_month(state, draft)
	_check(result.ok, "A cooling but active review should allow a quiet month.")
	if result.ok:
		_check(int(result.state.watch_since) == 2, "A review stays open while exposure remains above its closing threshold.")
		var warned: bool = result.state.warnings.any(func (message: String) -> bool: return "Receipts Office" in message)
		_check(warned, "An active review must stay visible when exposure cools below the opening threshold.")


func _test_unsustainable_ending_titles() -> void:
	var state: Dictionary = Campaign.new_campaign(2806, "engineer", "standard", "main", "none", "full", 1)
	state.month = state.max_months
	var live := state.duplicate(true)
	live.released = true
	live.phase = "live"
	live.release_month = int(live.month) - 1
	var unpublished: Dictionary = Campaign.resolve_month(state, Campaign.default_draft(state))
	var unsustainable: Dictionary = Campaign.resolve_month(live, Campaign.default_draft(live))
	_check(unpublished.ok and unsustainable.ok, "Both end-of-horizon cases must settle.")
	if unpublished.ok and unsustainable.ok:
		_check(unpublished.state.ending == "perpetual_alpha" and unsustainable.state.ending == "perpetual_alpha", "Unpublished and unsustainable studios share the same ending category.")
		_check(unpublished.state.ending_title != unsustainable.state.ending_title, "Unpublished and unsustainable live studios need epilogues that describe their actual states.")


func _test_save_equivalent_replay() -> void:
	var state: Dictionary = Campaign.new_campaign(588358, "engineer", "standard", "main", "none", "full", 1)
	for _step in range(5):
		var result: Dictionary = Campaign.resolve_month(state, Campaign.default_draft(state))
		if result.ok:
			state = result.state
	var restored: Variant = bytes_to_var(var_to_bytes(state))
	_check(restored is Dictionary, "State must serialize through the lossless save payload codec.")
	if restored is Dictionary:
		var draft: Dictionary = Policies.draft_for(state, "balanced")
		var immediate: Dictionary = Campaign.resolve_month(state, draft)
		var reloaded: Dictionary = Campaign.resolve_month(restored, draft)
		_check(immediate.ok and reloaded.ok, "Saved/original run should accept the same next draft.")
		if immediate.ok and reloaded.ok:
			_check(immediate.state == reloaded.state, "A save-payload round trip must preserve subsequent outcomes.")
