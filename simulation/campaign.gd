extends RefCounted
## All month outcomes pass through this reducer. Preview uses the same rules on a copy.

const Catalog = preload("res://content/catalog.gd")
const Narrative = preload("res://content/narrative.gd")
const Studio = preload("res://simulation/studio.gd")
const Market = preload("res://simulation/market.gd")
const Commitments = preload("res://simulation/commitments.gd")
const DepthMarket = preload("res://simulation/depth_market.gd")
const Season = preload("res://simulation/season.gd")

const REVIEW_OPEN := 67
const REVIEW_CLEAR := 58
const REVIEW_INTERVENTION := 78
const REVIEW_MONTHS := 2

const ENDINGS := {
	"successful_release": ["A Game That Exists", "Parish of Stars ships, pays its bills, and finds an audience willing to log back in."],
	"perpetual_alpha": ["Early Access Is a Release Model", "The studio enters another year with subscriptions, obligations, and a very flexible definition of launch."],
	"acquisition": ["Terms Were Not Disclosed", "A buyer takes control of the studio. The pitch deck survives the transition."],
	"bankruptcy": ["Notice of Closure", "The studio cannot meet its obligations. If you are reading this, the mail server is still on."],
	"community_revolt": ["A Community-Led Transition", "The people who paid for the game organize faster than the people being paid to make it."],
	"regulatory_intervention": ["Please Preserve All Records", "The Receipts Office freezes the campaign. It has requested the first version of every document."],
	"studio_turnaround": ["Reputation Rebuilt", "The team takes a damaged studio through a real release. People who remember the old promises begin making new plans."],
	"demo_complete": ["End of the Opening Round", "Six months of receipts are on file. The full campaign follows the studio through launch, investigations, buyouts, and the stories after them."]
}


static func new_campaign(seed_value: int, founder: String = "engineer", difficulty: String = "standard", scenario: String = "main", modifier: String = "none", edition: String = "full", ruleset: int = 2) -> Dictionary:
	if ruleset >= 2 and edition == "demo" and scenario == "board_review":
		scenario = "main"
	if Season.is_challenge(scenario) and (edition != "full" or ruleset < 2):
		scenario = "main"
	var state := {
		"seed": seed_value, "founder": founder, "difficulty": difficulty, "scenario": scenario,
		"modifier": modifier, "edition": edition, "month": 1, "max_months": 6 if edition == "demo" else 36,
		"cash": 103000, "hype": 29, "credibility": 54, "community": 56, "morale": 70,
		"debt": 19, "exposure": 3, "refund_due": 0, "backers": 380, "released": false,
		"ending": "", "ending_summary": "", "ending_title": "", "phase": "crowdfunding",
		"market": 56, "staff": Catalog.STAFF.slice(0, 4).duplicate(true),
		"features": Catalog.FEATURES.duplicate(true), "promises": [],
		"creators": Catalog.CREATORS.duplicate(true), "factions": Catalog.FACTIONS.duplicate(true),
		"rivals": Catalog.RIVALS.duplicate(true), "incidents": [], "feed": [],
		"ledger": {"month": 0, "income": 0, "expense": 0, "entries": []}, "pending_crisis": {},
		"history": [], "achievements": [], "acquisition_offer": false, "warnings": [],
		"funds_raised": 0, "culture": {"engineering": 65, "commercial": 60, "conflict": 0},
		"departed_ids": [], "last_creator": "", "last_audience": "", "spectacle_streak": 0,
		"bridge_used": false, "bridge_draw": 0, "watch_since": 0, "unrest": 0, "low_credibility": 100,
		"release_month": 0, "live_profit_months": 0, "last_release_work": 0, "release_quality": 0
	}
	state.cash += Studio.roll(state, "opening/cash") % 32001 - 16000
	state.market += Studio.roll(state, "opening/market") % 25 - 12
	for feature: Dictionary in state.features:
		feature.work = 0
		feature.required = Studio.share(int(feature.required), 135 if feature.core else 150)
		feature["funding_goal"] = {"housing": 55000, "weather": 90000, "caravans": 130000, "ecology": 175000}.get(feature.id, 0)
	var prototype := Studio.find(state.features, "netcode")
	prototype.work = 6 + Studio.roll(state, "opening/prototype") % 6
	match founder:
		"engineer":
			prototype.work += 13
			state.debt -= 7
		"promoter":
			state.hype += 19
			state.backers += 450
			state.exposure += 6
			state.staff[1] = Catalog.STAFF[6].duplicate(true)
		"producer":
			state.cash += 21000
			state.morale += 8
			state.staff[1] = Catalog.STAFF[4].duplicate(true)
	match difficulty:
		"forgiving":
			state.cash += 33000
			state.community += 9
		"brutal":
			state.cash -= 38000
			state.market -= 11
			state.exposure += 7
	match scenario:
		"after_the_leak":
			state.credibility = 27
			state.hype += 15
			state.exposure += 28
			state.incidents.append({
				"id": "incident-opening-leak", "crisis": "staff_leak", "month": 0,
				"choice": "inherited", "title": "The founding pitch escapes", "refs": ["vale"]
			})
		"credit_crunch":
			state.cash -= 31000
			state.cash = maxi(state.cash, 8000)
			state.bridge_used = true
			state.market = maxi(24, int(state.market) - 15)
	if modifier == "hot_market":
		state.market = Studio.meter(state.market + 16)
	for member: Dictionary in state.staff:
		member.morale = Studio.meter(Studio.mean(int(member.morale) + int(state.morale), 2) + Studio.roll(state, "opening/staff/" + String(member.id)) % 9 - 4)
	for creator: Dictionary in state.creators:
		creator.reach = Studio.meter(creator.reach + Studio.roll(state, "opening/creator/" + String(creator.id)) % 15 - 7)
	for rival: Dictionary in state.rivals:
		rival.progress += Studio.roll(state, "opening/rival/" + String(rival.id)) % 8
	state.promises.append({
		"id": "promise-world", "feature": "world", "feature_name": "The First Province",
		"announced": 0, "due": 5, "status": "open", "backers": Studio.mean(int(state.backers), 2),
		"funding_goal": 0, "funded": true
	})
	state.community = Studio.meter(state.community)
	state.low_credibility = state.credibility
	state.feed.append({
		"id": "opening-brief", "month": 1, "channel": "mail", "title": "Founding round is open",
		"body": "The prototype, the payroll, and the pitch are yours. The pitch is the only one of the three that describes a revolutionary online world. Assign work before closing the month.",
		"source": Catalog.STUDIO, "refs": ["netcode", "promise-world"]
	})
	if ruleset >= 2:
		state["ruleset"] = 2
		state["launch_scope"] = ""
		if scenario == "board_review":
			_set_up_board_review(state)
		elif Season.is_challenge(scenario):
			Season.prepare_challenge(state)
		DepthMarket.setup(state)
		Commitments.setup(state)
		if edition == "full" and scenario != "board_review":
			Season.setup(state)
	state.pending_crisis = _next_crisis(state)
	state.history.append(_history_row(state, 0))
	return state


static func _set_up_board_review(state: Dictionary) -> void:
	state.max_months = 12
	state.cash = maxi(18000, int(state.cash) - 56000)
	var world := Studio.find(state.features, "world")
	world.work = Studio.share(int(world.required), 35)
	var netcode := Studio.find(state.features, "netcode")
	netcode.work = maxi(int(netcode.work), Studio.share(int(netcode.required), 65))
	var rival := Studio.find(state.rivals, "northgale")
	rival.progress = maxi(int(rival.progress), 49)
	var housing := Studio.find(state.features, "housing")
	state.promises.append({
		"id": "promise-housing", "feature": "housing", "feature_name": housing.name,
		"announced": 0, "due": 7, "status": "open", "backers": Studio.mean(int(state.backers), 3),
		"funding_goal": housing.funding_goal, "funded": false,
	})
	state.feed.append({
		"id": "board-opening-brief", "month": 1, "channel": "mail", "title": "Twelve months before the board reviews our options",
		"body": "The opening reserves are tight, and Northgale is close to showing the housing it built. The board wants a playable release with enough money to support it. We also inherited the housing deadline. No one can find the appendix that said it was optional.",
		"source": "Board correspondence", "refs": ["northgale", "promise-housing"],
	})


static func _next_crisis(state: Dictionary) -> Dictionary:
	if int(state.get("ruleset", 1)) >= 2:
		var season_active := Season.enabled(state)
		if season_active:
			Season.enter_month(state)
		var due := Commitments.due_crisis(state)
		if not due.is_empty():
			return due
		if season_active:
			var case := Season.next_case(state)
			if not case.is_empty():
				return case
		return Commitments.decorate_crisis(state, Narrative.select_crisis(state, Studio.roll(state, "crisis")))
	return Narrative.select_crisis(state, Studio.roll(state, "crisis"))


static func default_draft(state: Dictionary) -> Dictionary:
	var feature_id := ""
	for feature: Dictionary in state.features:
		if Studio.available(state.features, feature):
			feature_id = feature.id
			break
	var crisis_choice := ""
	var campaign_case := String(state.pending_crisis.get("id", "")).begins_with("arc_")
	for option: Dictionary in state.pending_crisis.get("options", []):
		if int(option.cost) == 0 and (not campaign_case or int(option.get("work", 0)) == 0):
			crisis_choice = option.id
			break
	var draft := {
		"feature": feature_id, "maintenance": 25, "marketing": "quiet", "creator": "",
		"promise": "", "staffing": "steady", "release": "hold",
		"crisis_choice": crisis_choice, "acquisition": false
	}
	if int(state.get("ruleset", 1)) >= 2:
		draft.merge({"support": 25 if state.phase in ["early_access", "live"] else 0,
			"launch_scope": "focused", "remedy": "", "remedy_promise": ""})
	return draft


static func preview_month(state: Dictionary, draft: Dictionary) -> Dictionary:
	var error := _validate(state, draft)
	if not error.is_empty():
		var rejected := {"ok": false, "error": error, "estimated_cash": state.cash, "estimated_cost": 0, "estimated_work": 0, "notes": [error]}
		if int(state.get("ruleset", 1)) >= 2:
			rejected.merge(_depth_forecast_context(state))
		return rejected
	if int(state.get("ruleset", 1)) >= 2:
		return _preview_depth(state, draft)
	var maintenance := int(draft.maintenance)
	var work := Studio.throughput(state, draft)
	var notes := Studio.training_notes(state)
	var cost := _discretionary_cost(state, draft) + Studio.payroll(state.staff, state.released)
	var expected_demand: int = 5500 + int(state.hype) * 112 + int(state.credibility) * 115 + int(state.market) * 85 + int(state.community) * 32
	expected_demand -= mini(7800, Studio.mean(int(state.backers), 4))
	if state.month <= 3:
		expected_demand += 12500 - (int(state.month) - 1) * 4100
	if draft.marketing == "spectacle":
		expected_demand += maxi(1400, 12200 - 3100 * int(state.spectacle_streak))
	elif draft.marketing == "sponsored":
		expected_demand += 5200
	if draft.promise != "":
		expected_demand += 4900
	if state.released or draft.release == "ship":
		expected_demand += 14000
	elif state.phase == "early_access" or draft.release == "alpha":
		expected_demand += 4800
	var feature := Studio.find(state.features, draft.feature)
	var estimated_work := 0 if feature.is_empty() else mini(int(feature.required) - int(feature.work), work - Studio.share(work, maintenance))
	if draft.promise != "":
		var live_commitment: bool = state.released or draft.release == "ship"
		if live_commitment:
			notes.append("Announcing a feature may increase game sales and sets a public due date.")
		else:
			notes.append("Announcing a feature brings in pledges and sets a public due date.")
		var stretch := Studio.find(state.features, draft.promise)
		if int(stretch.funding_goal) > int(state.funds_raised):
			if live_commitment:
				notes.append("Campaign funding has closed. The studio must cover this commitment from its own budget.")
			else:
				notes.append("Reaching $%d in total campaign receipts earns extra publicity. The due date applies even if the target is missed." % int(stretch.funding_goal))
	if state.refund_due > 0:
		notes.append("Pending refund claims can increase settlement costs.")
	notes.append("Forecast excludes new controversies, refund settlements, and changes in audience demand.")
	return {
		"ok": true, "error": "", "estimated_cash": int(state.cash) - cost + expected_demand,
		"estimated_cost": cost, "estimated_work": estimated_work, "notes": notes
	}


static func _depth_forecast_context(state: Dictionary) -> Dictionary:
	var overhead := Studio.payroll(state.staff, state.released) + DepthMarket.operations_cost(state)
	var open: Array = state.promises.filter(func(promise: Dictionary) -> bool: return promise.status in ["open", "late"])
	return {"runway_months": Studio.mean(maxi(0, int(state.cash)), overhead), "commitments": open.duplicate(true)}


static func _preview_depth(state: Dictionary, draft: Dictionary) -> Dictionary:
	var reserve := Commitments.reserved_work(state, draft)
	var capacity := Studio.planned_capacity(state, draft, reserve)
	var feature := Studio.find(state.features, draft.feature)
	var feature_work := 0 if feature.is_empty() else mini(int(feature.required) - int(feature.work), int(capacity.feature))
	var market_state := state.duplicate(true)
	if draft.release == "ship":
		_launch(market_state, draft)
	elif draft.release == "alpha":
		market_state.phase = "early_access"
	var expected := DepthMarket.forecast_revenue(state, draft)
	var cost := _discretionary_cost(state, draft) + Studio.payroll(state.staff, market_state.released) + DepthMarket.operations_cost(market_state)
	var balance := int(state.cash) + expected - cost
	var uncertainty := maxi(1200, Studio.share(expected, 15))
	var notes := Studio.training_notes(state)
	if reserve > 0:
		var purpose := "this case" if String(state.pending_crisis.id).begins_with("arc_") else "the showcase"
		notes.append("This response reserves %d work points for %s before feature work." % [reserve, purpose])
	if draft.promise != "":
		notes.append("The new pledge can bring in money now and creates a public commitment with a deadline.")
	if state.refund_due > 0:
		notes.append("Assigned support can process more open refund claims this month. Review the promise ledger for the affected commitments.")
	if draft.release == "ship":
		notes.append("An expansive launch costs more to run and needs more ongoing support. A focused launch leaves unfinished promises open.")
	var support_required := DepthMarket.support_required(market_state)
	if support_required > 0:
		notes.append("At the current audience size, plan for %d work points in player support." % support_required)
	notes.append("This range is an estimate before unexpected changes in audience demand, new controversies, and refund payments.")
	var result := _depth_forecast_context(state)
	result.merge({"ok": true, "error": "", "estimated_cash": balance, "estimated_cost": cost,
		"estimated_work": feature_work, "cash_low": balance - uncertainty, "cash_high": balance + uncertainty,
		"capacity": capacity.capacity, "estimated_maintenance": capacity.maintenance,
		"estimated_support": capacity.support, "support_required": support_required, "reserved_work": reserve, "notes": notes})
	return result


static func resolve_month(state: Dictionary, draft: Dictionary) -> Dictionary:
	var error := _validate(state, draft)
	if not error.is_empty():
		return {"ok": false, "state": state, "error": error}
	var next := state.duplicate(true)
	var depth := int(next.get("ruleset", 1)) >= 2
	var reserve := Commitments.reserved_work(next, draft) if depth else 0
	var remedy := Commitments.apply_remedy(next, draft) if depth else {}
	var signals := Studio.produce(next, draft, Catalog.STAFF, reserve)
	if depth:
		signals["remedy"] = remedy
	Studio.update_culture(next, draft)
	signals["marketing"] = draft.marketing
	signals["creator"] = Studio.find(next.creators, draft.creator)
	signals["crisis"] = _respond(next, draft.crisis_choice)
	var season_active := Season.enabled(next)
	if depth:
		Commitments.after_response(next, signals.crisis, signals)
		if season_active:
			Season.after_response(next, signals.crisis)
		signals.merge(Commitments.update_promises(next, draft.promise))
	else:
		signals.merge(Market.update_promises(next, draft.promise))
	Market.apply_promotion(next, draft)
	signals["launched"] = draft.release in ["alpha", "ship"]
	signals["release"] = draft.release
	signals["acquisition"] = draft.acquisition
	if draft.release == "alpha":
		next.phase = "early_access"
	if draft.release == "ship":
		_launch(next, draft)
	if next.phase == "crowdfunding" and next.month > 3:
		next.phase = "development"
	if signals.work > 0 or draft.maintenance >= 25:
		next.last_release_work = next.month
	if next.released and draft.release != "ship":
		var support := (2 if draft.maintenance >= 25 else -2) + (3 if not signals.completed.is_empty() else 0)
		if depth:
			var support_target := DepthMarket.support_required(next)
			support = 1 if int(signals.support_work) >= support_target else -3
			if not signals.completed.is_empty():
				support += 2
		next.release_quality = Studio.meter(next.release_quality + support)
	Market.react(next, draft, signals)
	_settle(next, draft, signals)
	if season_active:
		Season.update_objectives(next)
	next.low_credibility = mini(next.low_credibility, next.credibility)
	_check_ending(next, draft)
	next.feed.append_array(Narrative.monthly_feed(next, signals, Studio.roll(next, "monthly_feed")))
	if depth and not remedy.is_empty():
		_publish_remedy(next, remedy)
	next.history.append(_history_row(next, next.month))
	_unlock(next, signals)
	if next.ending.is_empty():
		next.month += 1
		next.pending_crisis = _next_crisis(next)
	else:
		next.pending_crisis = {}
	return {"ok": true, "state": next, "error": ""}


static func _launch(state: Dictionary, draft: Dictionary) -> void:
	state.phase = "live"
	state.released = true
	state.release_month = state.month
	state.release_quality = Studio.meter(76 + Studio.mean(int(state.morale), 4) - Studio.mean(int(state.debt), 2))
	state.credibility = Studio.meter(state.credibility + 9)
	state.community = Studio.meter(state.community + 8)
	state.exposure = Studio.meter(state.exposure - 6)
	if int(state.get("ruleset", 1)) >= 2:
		state.launch_scope = draft.launch_scope


static func _publish_remedy(state: Dictionary, remedy: Dictionary) -> void:
	var promise := Studio.find(state.promises, String(remedy.get("promise", "")))
	if promise.is_empty():
		return
	state.feed.append({"id": "feed-%d-remedy" % int(state.month), "month": state.month, "channel": "backers",
		"title": "An amendment for %s" % promise.feature_name, "body": remedy.note, "source": "Crowd docket",
		"refs": remedy.refs})


static func _validate(state: Dictionary, draft: Dictionary) -> String:
	if not String(state.ending).is_empty():
		return "This campaign is complete."
	var required := ["feature", "maintenance", "marketing", "creator", "promise", "staffing", "release", "crisis_choice", "acquisition"]
	var depth := int(state.get("ruleset", 1)) >= 2
	if depth:
		required.append_array(["support", "launch_scope", "remedy", "remedy_promise"])
	if not draft.has_all(required):
		return "A planning field is missing."
	for key: String in ["feature", "marketing", "creator", "promise", "staffing", "release", "crisis_choice"]:
		if typeof(draft[key]) != TYPE_STRING:
			return "Planning selections must use the listed choices."
	if typeof(draft.maintenance) not in [TYPE_INT, TYPE_FLOAT] or draft.maintenance not in [0, 25, 50, 75, 100]:
		return "Choose a maintenance allocation from 0% to 100%."
	if depth:
		if typeof(draft.support) not in [TYPE_INT, TYPE_FLOAT] or draft.support not in [0, 25, 50, 75, 100]:
			return "Choose a support allocation from 0% to 100%."
		if int(draft.maintenance) + int(draft.support) > 100:
			return "Maintenance and support cannot use more than 100% of team capacity."
		for key: String in ["launch_scope", "remedy", "remedy_promise"]:
			if typeof(draft[key]) != TYPE_STRING:
				return "Choose a listed launch scope and promise remedy."
		if draft.launch_scope not in ["focused", "expansive"]:
			return "Choose a focused or expansive launch."
	if not Studio.MARKETING_COST.has(draft.marketing) or not Studio.STAFF_COST.has(draft.staffing) or not Studio.RELEASE_COST.has(draft.release):
		return "Choose a listed promotion, staff plan, and release action."
	var feature := Studio.find(state.features, String(draft.feature))
	if draft.feature != "" and (feature.is_empty() or not Studio.available(state.features, feature)):
		return "Choose an unfinished feature whose prerequisites are complete."
	if draft.creator != "" and (Studio.find(state.creators, String(draft.creator)).is_empty() or draft.marketing == "quiet"):
		return "Choose an available creator and a public marketing plan."
	if draft.promise != "":
		var promised := Studio.find(state.features, String(draft.promise))
		if promised.is_empty() or Studio.is_complete(promised) or not Studio.find(state.promises, "promise-" + String(draft.promise)).is_empty():
			return "Choose an unfinished feature without an existing promise."
	if draft.staffing == "crunch" and state.modifier == "no_overtime":
		return "This modifier requires regular working hours."
	if draft.staffing == "hire" and state.staff.size() + state.departed_ids.size() >= Catalog.STAFF.size():
		return "No candidates remain in the recruitment pool."
	if draft.release == "alpha" and (state.phase in ["early_access", "live"] or Studio.core_progress(state.features) < 20):
		return "Early access requires at least 20% core progress and a first opening."
	if draft.release == "ship":
		var blocked := Studio.launch_error(state, String(draft.get("launch_scope", "focused")))
		if not blocked.is_empty():
			return blocked
	if not state.pending_crisis.is_empty() and Studio.find(state.pending_crisis.options, String(draft.crisis_choice)).is_empty():
		return "Choose a response to the pending crisis."
	if typeof(draft.acquisition) != TYPE_BOOL or (draft.acquisition and not state.acquisition_offer):
		return "There is no current acquisition offer."
	if depth:
		var remedy_error := Commitments.validate(state, draft)
		if not remedy_error.is_empty():
			return remedy_error
		var required_work := Commitments.reserved_work(state, draft)
		if required_work > int(Studio.planned_capacity(state, draft).feature):
			return "This response needs %d work points. Free up feature capacity or choose another response." % required_work
	if _discretionary_cost(state, draft) > maxi(0, int(state.cash)):
		return "This plan spends more operating cash than is available."
	return ""


static func _discretionary_cost(state: Dictionary, draft: Dictionary) -> int:
	var response := Studio.find(state.pending_crisis.get("options", []), String(draft.crisis_choice))
	var remedy := Commitments.remedy_cost(state, draft) if int(state.get("ruleset", 1)) >= 2 else 0
	return int(Studio.MARKETING_COST[draft.marketing]) + int(Studio.STAFF_COST[draft.staffing]) + Studio.release_cost(state, draft) + int(response.get("cost", 0)) + remedy


static func _respond(state: Dictionary, choice: String) -> Dictionary:
	if state.pending_crisis.is_empty():
		return {}
	var crisis: Dictionary = state.pending_crisis
	var option := Studio.find(crisis.options, choice)
	var effects: Dictionary = option.get("effects", {})
	for field: String in ["hype", "credibility", "community", "morale", "debt", "exposure", "refund_due", "backers"]:
		var amount := int(effects.get(field, 0))
		if field in ["refund_due", "backers"]:
			state[field] = maxi(0, int(state[field]) + amount)
		else:
			state[field] = Studio.meter(int(state[field]) + amount)
		if field == "morale" and amount != 0:
			for member: Dictionary in state.staff:
				member.morale = Studio.meter(int(member.morale) + amount)
	var incident := {
		"id": "incident-%s-%s" % [state.month, crisis.id], "crisis": crisis.id,
		"month": state.month, "choice": choice, "title": crisis.title,
		"refs": crisis.get("refs", []), "cost": int(option.cost), "after": option.get("after", "")
	}
	state.incidents.append(incident)
	return incident


static func _settle(state: Dictionary, draft: Dictionary, signals: Dictionary) -> void:
	var depth := int(state.get("ruleset", 1)) >= 2
	var entries := DepthMarket.revenue(state, draft, signals) if depth else Market.revenue(state, draft, signals)
	signals["pledged"] = int(entries[0].amount)
	entries.append({"label": "Payroll and operating expenses", "amount": -Studio.payroll(state.staff, state.released)})
	_append_expense(entries, "Public campaign", int(Studio.MARKETING_COST[draft.marketing]))
	_append_expense(entries, "Staff plan", int(Studio.STAFF_COST[draft.staffing]))
	_append_expense(entries, "Release operations", Studio.release_cost(state, draft))
	if depth:
		var incident: Dictionary = signals.crisis
		var remedy: Dictionary = signals.remedy
		_append_expense(entries, "Crisis response", int(incident.get("cost", 0)), "Response to %s" % incident.get("title", "the pending case"), [incident.id] if not incident.is_empty() else [])
		_append_expense(entries, "Promise remedy", int(remedy.get("cost", 0)), "Payment under the revised commitment", remedy.get("refs", []))
		_append_expense(entries, "Player operations", DepthMarket.operations_cost(state), "Server and staffing costs for this audience and launch scope")
	else:
		_append_expense(entries, "Crisis response", int(signals.crisis.get("cost", 0)))
		if state.phase == "early_access":
			_append_expense(entries, "Public test servers", 1900 + Studio.mean(int(state.backers), 8))
		if state.release_month > 0 and state.month - state.last_release_work > 4:
			_append_expense(entries, "Live support backlog", 4300)
	if state.bridge_used:
		_append_expense(entries, "Bridge financing premium", Studio.mean(int(state.bridge_draw), 18))
	var balance := int(state.cash)
	for entry: Dictionary in entries:
		balance += int(entry.amount)
	var paid := 0
	var paid_refs: Array = []
	if depth:
		var claims_before := {}
		for promise: Dictionary in state.promises:
			claims_before[promise.id] = promise.claim_due
		paid = Commitments.pay_claims(state, maxi(0, balance), int(signals.support_work))
		for promise: Dictionary in state.promises:
			if int(promise.claim_due) < int(claims_before[promise.id]):
				paid_refs.append(promise.id)
	else:
		var max_refund := 5100 if draft.marketing != "spectacle" else 3400
		paid = mini(int(state.refund_due), mini(max_refund, maxi(0, balance)))
		state.refund_due -= paid
	if paid >= 3500:
		state.community = Studio.meter(state.community + 2)
	_append_expense(entries, "Refunds paid", paid, "Payments against outstanding claims" if depth else "", paid_refs)
	signals["refunded"] = paid
	balance -= paid
	var credit := 0
	if balance < 0 and not state.bridge_used:
		state.bridge_used = true
		credit = 31000
		if state.difficulty == "forgiving":
			credit = 42000
		elif state.difficulty == "brutal":
			credit = 22500
		state.bridge_draw = credit
		entries.append({"label": "Emergency bridge financing", "amount": credit})
		balance += credit
	var income := 0
	var expense := 0
	for entry: Dictionary in entries:
		var amount := int(entry.amount)
		income += maxi(0, amount)
		expense -= mini(0, amount)
	state.cash = balance
	state.ledger = {"month": state.month, "income": income, "expense": expense, "entries": entries}
	var operating_income := income - credit if Season.enabled(state) else income
	if state.released and operating_income > expense:
		state.live_profit_months += 1


static func _append_expense(entries: Array, label: String, amount: int, cause: String = "", refs: Array = []) -> void:
	if amount > 0:
		var entry := {"label": label, "amount": -amount}
		if not cause.is_empty():
			entry["cause"] = cause
		if not refs.is_empty():
			entry["refs"] = refs
		entries.append(entry)


static func _check_ending(state: Dictionary, draft: Dictionary) -> void:
	state.warnings = []
	var old_watch := int(state.watch_since)
	if old_watch == 0 and state.exposure >= REVIEW_OPEN:
		state.watch_since = state.month
	elif state.exposure < REVIEW_CLEAR:
		state.watch_since = 0
	if state.watch_since > 0:
		if state.exposure < REVIEW_OPEN:
			state.warnings.append("Exposure is below the opening threshold. The Receipts Office review remains active until exposure falls below %d." % REVIEW_CLEAR)
		elif int(state.month) - int(state.watch_since) >= REVIEW_MONTHS:
			state.warnings.append("The Receipts Office review has matured. Exposure of %d or higher can trigger intervention." % REVIEW_INTERVENTION)
		else:
			state.warnings.append("The Receipts Office has opened a review. Bring exposure below %d to close it." % REVIEW_CLEAR)
	var depth := int(state.get("ruleset", 1)) >= 2
	var recurring_cost := Studio.payroll(state.staff, state.released)
	if depth:
		recurring_cost += DepthMarket.operations_cost(state)
	if state.cash < recurring_cost * 2:
		state.warnings.append("Runway is below two months of payroll and player operations." if depth else "Runway is below two months of current payroll.")
	if state.community < 30 and (state.refund_due > 1600 or _open_late(state) >= 2):
		state.unrest += 1
		state.warnings.append("Backers are organizing over unresolved promises and claims.")
	else:
		state.unrest = maxi(0, int(state.unrest) - 1)
	var first_offer := 8 if depth and state.scenario == "board_review" else 15
	state.acquisition_offer = state.month >= first_offer and state.month < state.max_months and state.cash >= 45000 and (
		(state.hype >= 70 and state.backers >= 5000) or (Studio.core_progress(state.features) >= 65 and state.credibility >= 66)
	)
	if state.edition == "demo":
		state.acquisition_offer = false
		if state.month >= state.max_months:
			_finish(state, "demo_complete")
		return
	if state.exposure >= REVIEW_INTERVENTION and old_watch > 0 and state.month - old_watch >= REVIEW_MONTHS:
		_finish(state, "regulatory_intervention")
	elif state.cash < 0 and state.bridge_used:
		_finish(state, "bankruptcy")
	elif state.unrest >= 3 and state.community < 26:
		_finish(state, "community_revolt")
	elif draft.acquisition:
		_finish(state, "acquisition")
	elif state.month >= state.max_months:
		var sustainable: bool = bool(state.released) and state.live_profit_months >= 3 and state.credibility >= 49 and state.debt <= 55
		if depth:
			sustainable = sustainable and state.release_quality >= 48
		if sustainable and state.low_credibility <= 31 and state.credibility >= 72:
			_finish(state, "studio_turnaround")
		elif sustainable:
			_finish(state, "successful_release")
		else:
			_finish(state, "perpetual_alpha")


static func _open_late(state: Dictionary) -> int:
	var count := 0
	for entry: Dictionary in state.promises:
		if entry.status == "late":
			count += 1
	return count


static func _finish(state: Dictionary, id: String) -> void:
	state.ending = id
	var epilogue: Array = ENDINGS[id]
	if id == "perpetual_alpha":
		if state.released:
			epilogue = ["Launch Was the Expensive Part", "Parish of Stars went live. The studio enters its next year with a running game and an operating plan it still has to prove."]
		elif state.phase != "early_access":
			epilogue = ["Release Date Pending", "The studio remains open and Parish of Stars remains in development. The next funding update will explain that the date is still under review."]
	state.ending_title = epilogue[0]
	var summary := String(epilogue[1])
	if int(state.get("ruleset", 1)) >= 2:
		summary += _depth_ending_evidence(state)
	elif not state.incidents.is_empty():
		var recent: Dictionary = state.incidents.back()
		summary += " The archived correspondence still lists “%s” under month %s." % [recent.title, recent.month]
	if not state.promises.is_empty():
		summary += " The books close with %s recorded promises and $%s in pending claims." % [state.promises.size(), state.refund_due]
	if Season.enabled(state):
		Season.finish(state)
	state.ending_summary = summary
	state.acquisition_offer = false


static func _depth_ending_evidence(state: Dictionary) -> String:
	var summary := ""
	var refs: Array[String] = []
	var amended := {}
	var decision := {}
	for promise: Dictionary in state.promises:
		for event: Dictionary in promise.get("history", []):
			if event.action in ["recommit", "rescope", "refund", "late"] and int(event.month) >= int(decision.get("month", -1)):
				amended = promise
				decision = event
	if not amended.is_empty():
		summary += " The closing ledger flags the month %02d decision about %s. %s" % [decision.month, amended.feature_name, decision.note]
		refs.append(amended.id)
	var open_case: Dictionary = state.get("active_case", {})
	if not open_case.is_empty():
		var promise := Studio.find(state.promises, String(open_case.promise))
		summary += " The Patch Record's follow-up on %s remains open. Its review was set for month %02d." % [promise.feature_name, open_case.due]
		refs.append(open_case.origin)
	else:
		for index in range(state.incidents.size() - 1, -1, -1):
			var followup: Dictionary = state.incidents[index]
			if followup.crisis in ["showcase_verification", "showcase_audit"]:
				summary += " In month %02d, the showcase case returned to the studio. %s" % [followup.month, followup.after]
				refs.append(followup.id)
				break
	if summary.is_empty() and not state.incidents.is_empty():
		var recent: Dictionary = state.incidents.back()
		summary = " The archived correspondence still lists “%s” under month %s." % [recent.title, recent.month]
		refs.append(recent.id)
	state["closing_refs"] = refs
	return summary


static func _history_row(state: Dictionary, month: int) -> Dictionary:
	return {
		"month": month, "cash": state.cash, "hype": state.hype, "credibility": state.credibility,
		"community": state.community, "debt": state.debt, "backers": state.backers,
		"income": state.ledger.income, "expense": state.ledger.expense
	}


static func _unlock(state: Dictionary, signals: Dictionary) -> void:
	if state.edition != "full":
		return
	_grant(state, "first_month", true)
	_grant(state, "first_promise", not signals.new_promise.is_empty())
	_grant(state, "first_delivery", not signals.completed.is_empty())
	_grant(state, "first_refund", signals.refunded > 0)
	_grant(state, "first_hire", not signals.hiring.is_empty())
	_grant(state, "first_crisis", not signals.crisis.is_empty())
	_grant(state, "alpha_open", signals.release == "alpha")
	_grant(state, "game_shipped", state.released)
	_grant(state, "paid_the_bills", state.cash >= 500000)
	_grant(state, "trust_restored", state.credibility >= 85)
	_grant(state, "clean_code", state.month >= 6 and state.debt == 0)
	_grant(state, "big_audience", state.backers >= 15000)
	var kept := 0
	for promise: Dictionary in state.promises:
		if promise.status == "fulfilled":
			kept += 1
	_grant(state, "promises_kept", kept >= 3)
	if not String(state.ending).is_empty():
		_grant(state, state.ending, true)


static func _grant(state: Dictionary, id: String, condition: bool) -> void:
	if condition and id not in state.achievements:
		state.achievements.append(id)
