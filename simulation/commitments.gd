extends RefCounted
## A promise retains its own backers, original terms, receipts, and unpaid claims.

const Studio = preload("res://simulation/studio.gd")
const SHOWCASE_WORK := 8
const REVIEWER := "trace"


static func setup(state: Dictionary) -> void:
	state["active_case"] = {}
	state["last_remedy"] = {}
	var unassigned := {}
	for cohort: Dictionary in state.cohorts:
		unassigned[cohort.id] = int(cohort.pledgers)
	for promise: Dictionary in state.promises:
		var feature := Studio.find(state.features, promise.feature)
		var audience := String(promise.get("audience", "craft" if promise.feature == "housing" else "founders"))
		promise.backers = mini(int(promise.backers), int(unassigned.get(audience, 0)))
		unassigned[audience] = int(unassigned.get(audience, 0)) - int(promise.backers)
		_initialize_promise(state, promise, feature, audience, int(promise.backers) * 18)
		_record(promise, int(promise.announced), "announced", "The original campaign listed month %02d." % int(promise.due))


static func _initialize_promise(state: Dictionary, promise: Dictionary, feature: Dictionary, audience: String, principal: int) -> void:
	promise["audience"] = audience
	promise["audience_name"] = Studio.find(state.factions, audience).get("name", "Backers")
	promise["original_due"] = int(promise.due)
	promise["target_work"] = int(feature.required)
	promise["principal_received"] = principal
	promise["claim_due"] = 0
	promise["refunds_paid"] = 0
	promise["revisions"] = 0
	promise["history"] = []


static func remedy_options(state: Dictionary, promise_id: String) -> Array[Dictionary]:
	var promise := Studio.find(state.promises, promise_id)
	if promise.get("status") not in ["open", "late"]:
		return []
	var options: Array[Dictionary] = []
	if int(promise.revisions) == 0:
		options.append({"id": "recommit", "label": "Agree a later delivery date", "cost": 0,
			"description": "Add two months to the delivery window. The affected backers remember the original date and open refund claims remain due."})
		options.append({"id": "rescope", "label": "Offer a smaller version", "cost": 750,
			"description": "Offer a smaller delivery with its own acceptance target and one extra month. Players who funded the original scope lose trust."})
	options.append({"id": "refund", "label": "Cancel and refund", "cost": _unpaid(promise),
		"description": "Return the remaining receipts assigned to this promise and close its claims. The cancellation stays in the public record."})
	return options


static func validate(state: Dictionary, draft: Dictionary) -> String:
	if not draft.get("remedy", "") is String or not draft.get("remedy_promise", "") is String:
		return "Choose a listed commitment response."
	if String(draft.get("remedy", "")).is_empty():
		return "" if String(draft.get("remedy_promise", "")).is_empty() else "Choose a response for that promise."
	if _remedy(state, draft).is_empty():
		return "That response is unavailable for this commitment."
	return ""


static func remedy_cost(state: Dictionary, draft: Dictionary) -> int:
	return int(_remedy(state, draft).get("cost", 0))


static func _remedy(state: Dictionary, draft: Dictionary) -> Dictionary:
	return Studio.find(remedy_options(state, String(draft.get("remedy_promise", ""))), String(draft.get("remedy", "")))


static func apply_remedy(state: Dictionary, draft: Dictionary) -> Dictionary:
	state.last_remedy = {}
	var option := _remedy(state, draft)
	if option.is_empty():
		return {}
	var promise := Studio.find(state.promises, draft.remedy_promise)
	var note := ""
	var withdrawn := 0
	match String(option.id):
		"recommit":
			promise.due = maxi(int(promise.due), int(state.month)) + 2
			promise.status = "open"
			promise.revisions += 1
			state.exposure = Studio.meter(state.exposure + 4)
			_audience_change(state, promise, -7)
			note = "A revised date was published for month %02d. The original date remains on record." % int(promise.due)
		"rescope":
			promise.due = maxi(int(promise.due), int(state.month)) + 1
			promise.target_work = maxi(1, Studio.share(int(promise.target_work), 65))
			promise.status = "open"
			promise.revisions += 1
			state.credibility = Studio.meter(state.credibility + 2)
			_audience_change(state, promise, -10 if promise.audience == "founders" else -4)
			note = "The commitment was reduced to %d work for month %02d." % [promise.target_work, promise.due]
		"refund":
			state.refund_due = maxi(0, int(state.refund_due) - int(promise.claim_due))
			promise.claim_due = 0
			promise.refunds_paid += int(option.cost)
			promise.status = "refunded"
			withdrawn = _withdraw_entitlements(state, promise)
			if int(option.cost) > 0:
				state.credibility = Studio.meter(state.credibility + 4)
				state.exposure = Studio.meter(state.exposure - 5)
				_audience_change(state, promise, -5 if promise.audience == "founders" else 3)
				note = "The studio cancelled the commitment and returned $%d to the affected backers." % int(option.cost)
			else:
				note = "The studio cancelled the commitment. No assigned pledge balance remained."
	_record(promise, int(state.month), String(option.id), note)
	var outcome := {"id": promise.id, "promise": promise.id, "action": option.id, "cost": int(option.cost),
		"audience": promise.audience, "withdrawn": withdrawn, "refs": [promise.id, promise.feature], "title": option.label, "note": note}
	state.last_remedy = outcome
	return outcome


static func update_promises(state: Dictionary, feature_id: String) -> Dictionary:
	var completed: Array[Dictionary] = []
	var late: Array[Dictionary] = []
	var new_promise := {}
	var claims := 0
	if not feature_id.is_empty():
		var feature := Studio.find(state.features, feature_id)
		var due := int(state.month) + (4 if feature.core else 5)
		var audience := audience_for(feature_id)
		new_promise = {"id": "promise-" + feature_id, "feature": feature_id, "feature_name": feature.name,
			"announced": int(state.month), "due": due, "status": "open", "backers": 0,
			"funding_goal": int(feature.funding_goal), "funded": int(feature.funding_goal) <= int(state.funds_raised)}
		_initialize_promise(state, new_promise, feature, audience, 0)
		_record(new_promise, int(state.month), "announced", "The public due date was set for month %02d." % due)
		state.promises.append(new_promise)
		state.hype = Studio.meter(state.hype + (6 if feature.core else 12))
	for promise: Dictionary in state.promises:
		if promise.status not in ["open", "late"]:
			continue
		var feature := Studio.find(state.features, String(promise.feature))
		if int(feature.work) >= int(promise.target_work):
			promise.status = "fulfilled"
			promise["fulfilled"] = int(state.month)
			_record(promise, int(state.month), "fulfilled", "The build met the recorded commitment.")
			completed.append(promise.duplicate(true))
			state.credibility = Studio.meter(state.credibility + (7 if int(promise.revisions) == 0 else 4))
			state.community = Studio.meter(state.community + 4)
			_audience_change(state, promise, 8)
		elif promise.status == "open" and int(promise.due) <= int(state.month):
			promise.status = "late"
			var owed := _add_claim(promise, Studio.share(_unpaid(promise), 55))
			claims += owed
			_record(promise, int(state.month), "late", "The delivery date passed. Backers lodged $%d in claims." % owed)
			late.append(promise.duplicate(true))
			state.credibility = Studio.meter(state.credibility - 7)
			state.community = Studio.meter(state.community - 8)
			state.exposure = Studio.meter(state.exposure + 8)
			_audience_change(state, promise, -13)
		elif promise.status == "late":
			claims += _add_claim(promise, Studio.share(_unpaid(promise), 13))
			if (int(state.month) - int(promise.due)) % 3 == 0:
				state.community = Studio.meter(state.community - 2)
				state.exposure = Studio.meter(state.exposure + 2)
				_audience_change(state, promise, -4)
	state.refund_due += claims
	return {"late": late, "kept": completed, "new_promise": new_promise, "claims": claims}


static func audience_for(feature_id: String) -> String:
	if feature_id in ["world", "housing", "quests", "caravans"]:
		return "founders"
	if feature_id in ["weather", "ecology"]:
		return "spectators"
	return "craft"


static func pay_claims(state: Dictionary, available_cash: int, support_work: int = 0) -> int:
	var assigned := 0
	for promise: Dictionary in state.promises:
		assigned += int(promise.claim_due)
	# Old generic crises may add claims. A broad concession cannot erase pledge-level debt.
	state.refund_due = maxi(assigned, int(state.refund_due))
	var processing_capacity := 650 + maxi(0, support_work) * 120
	var cash := mini(processing_capacity, mini(maxi(0, available_cash), int(state.refund_due)))
	var left := cash
	for promise: Dictionary in state.promises:
		var payment := mini(left, int(promise.claim_due))
		promise.claim_due -= payment
		promise.refunds_paid += payment
		left -= payment
		if payment > 0:
			var withdrawn := _withdraw_entitlements(state, promise)
			if withdrawn > 0:
				var audience := Studio.find(state.get("last_cohort_changes", []), String(promise.audience))
				if not audience.is_empty():
					audience.withdrawn += withdrawn
					audience.reason += " %d unused game-copy pledges were withdrawn after refund payment." % withdrawn
	state.refund_due -= cash
	return cash


static func _unpaid(promise: Dictionary) -> int:
	return maxi(int(promise.claim_due), int(promise.principal_received) - int(promise.refunds_paid))


static func _withdraw_entitlements(state: Dictionary, promise: Dictionary) -> int:
	if bool(promise.get("withdrawal_recorded", false)) or int(promise.principal_received) == 0 or _unpaid(promise) > 0:
		return 0
	var cohort := Studio.find(state.cohorts, String(promise.audience))
	if cohort.is_empty():
		return 0
	var unused := maxi(0, int(cohort.pledgers) - int(cohort.activated_pledgers) - int(cohort.withdrawn_pledges))
	var withdrawn := mini(unused, int(promise.backers))
	cohort.withdrawn_pledges += withdrawn
	promise["withdrawal_recorded"] = true
	return withdrawn


static func _add_claim(promise: Dictionary, amount: int) -> int:
	var increase := mini(maxi(0, _unpaid(promise) - int(promise.claim_due)), amount)
	promise.claim_due += increase
	return increase


static func _audience_change(state: Dictionary, promise: Dictionary, change: int) -> void:
	var faction := Studio.find(state.factions, String(promise.audience))
	if not faction.is_empty():
		faction.trust = Studio.meter(int(faction.trust) + change)
		faction.sentiment = faction.trust


static func _record(promise: Dictionary, month: int, action: String, note: String) -> void:
	promise.history.append({"month": month, "action": action, "note": note})


static func decorate_crisis(state: Dictionary, crisis: Dictionary) -> Dictionary:
	if crisis.get("id") != "showcase":
		return crisis
	var response := Studio.find(crisis.options, "disclose")
	if not response.is_empty():
		response["work"] = SHOWCASE_WORK
		response.description += " This uses %d work this month and gives Nessa Trace a build she can ask to verify later." % SHOWCASE_WORK
	var cancel := Studio.find(crisis.options, "cancel")
	if not cancel.is_empty():
		cancel.description += " A playable-build review is due after two months. Work on the recorded feature before then."
	if not Studio.find(state.promises, _case_promise(state)).is_empty():
		var refs: Array = crisis.get("refs", [])
		refs.append(_case_promise(state))
		crisis["refs"] = refs
	return crisis


static func reserved_work(state: Dictionary, draft: Dictionary) -> int:
	var option := Studio.find(state.pending_crisis.get("options", []), String(draft.get("crisis_choice", "")))
	return int(option.get("work", 0))


static func after_response(state: Dictionary, incident: Dictionary, signals: Dictionary) -> void:
	match String(incident.get("crisis", "")):
		"showcase":
			var promise_id := _case_promise(state)
			var target := Studio.find(state.promises, promise_id)
			if target.is_empty():
				return
			var feature := Studio.find(state.features, target.feature)
			state.active_case = {"id": "showcase-review", "promise": promise_id, "creator": REVIEWER,
				"stage": "verification", "due": int(state.month) + 2, "origin": incident.id,
				"choice": incident.choice, "work_done": int(signals.get("case_work", 0)),
				"opening_work": int(feature.work)}
		"showcase_verification":
			if incident.choice == "defer_record":
				state.active_case.stage = "audit"
				state.active_case.due = int(state.month) + 2
				state.active_case["review"] = incident.id
			else:
				state.active_case = {}
		"showcase_audit":
			state.active_case = {}


static func _case_promise(state: Dictionary) -> String:
	return "promise-housing" if state.scenario == "board_review" else "promise-world"


static func due_crisis(state: Dictionary) -> Dictionary:
	var open_case: Dictionary = state.get("active_case", {})
	if open_case.is_empty() or int(open_case.due) > int(state.month):
		return {}
	var promise := Studio.find(state.promises, String(open_case.promise))
	var feature := Studio.find(state.features, String(promise.feature))
	var refs := [open_case.origin, open_case.promise, open_case.creator]
	var usable_build: bool = int(open_case.work_done) >= SHOWCASE_WORK or (
		int(feature.work) >= int(open_case.opening_work) + 12
	) or promise.status == "fulfilled"
	var disputed: bool = promise.status == "late" or int(promise.claim_due) > 0
	var proof := "A playable recording or new build work is available to check." if usable_build else "There is no playable evidence for this commitment on file."
	if open_case.stage == "audit":
		refs.append(open_case.review)
		var options := [_option("close_file", "Put the original commitment on the record",
			"Publish the current state of delivery and all revised dates.", 0,
			{"credibility": 5, "exposure": -4} if not disputed else {"credibility": 1, "exposure": 5},
			"The index now includes a column for dates printed in the past tense.")]
		if usable_build:
			options.append(_option("verify_patch", "Open the current build for review", "Let the reporting team test the evidence directly.",
				600, {"credibility": 10, "exposure": -8, "morale": -2}, "The review included a build number and an apology for the previous review."))
		return {"id": "showcase_audit", "title": "The dates go into the record", "source": "The Patch Record • Follow-up",
			"body": "Nessa Trace returns to %s after the studio deferred its reply. %s" % [promise.feature_name, proof],
			"options": options, "refs": refs}
	var options := [
		_option("defer_record", "Defer the interview", "Keep this month's capacity. The reporter files a follow-up in two months.",
			0, {"credibility": -4, "exposure": 6}, "The paper published the empty reply field in full."),
		_option("publish_limits", "Publish a status report", "Print the recorded scope and current date. This closes the request for an interview.",
			350, {"credibility": 5, "hype": -5, "exposure": -4}, "The studio used the word ‘planned’ only once, in a quotation from its own website.")]
	if usable_build:
		options.append(_option("review_live", "Invite Trace into the build", "Your earlier production work makes a live review possible.", 500,
			{"credibility": 9, "community": 4, "exposure": -7}, "The review said it ran. The commercial team asked if that could be enlarged."))
	return {"id": "showcase_verification", "title": "The Patch Record asks to see the build", "source": "Nessa Trace • Verification request",
		"body": "The request names %s and links to the studio's showcase response. %s" % [promise.feature_name, proof],
		"options": options, "refs": refs}


static func _option(id: String, label: String, description: String, cost: int, effects: Dictionary, after: String) -> Dictionary:
	return {"id": id, "label": label, "description": description, "cost": cost, "effects": effects, "after": after}
