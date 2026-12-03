extends SceneTree

const Campaign = preload("res://simulation/campaign.gd")
const Studio = preload("res://simulation/studio.gd")
const Commitments = preload("res://simulation/commitments.gd")
const DepthMarket = preload("res://simulation/depth_market.gd")
const Store = preload("res://services/local_store.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_test_planning()
	_test_promises()
	_test_case_replay()
	_test_rival_releases()
	_test_product_scopes_and_retention()
	_test_horizons_and_saves()
	_test_pressure()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Depth: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _test_planning() -> void:
	var main := Campaign.new_campaign(97)
	var scenario := Campaign.new_campaign(97, "engineer", "standard", "board_review")
	check(main.get("ruleset") == 2, "New campaign should activate the deeper economy.")
	check(scenario.max_months == 12, "Board Review should run for 12 turns.")
	check(scenario.get("cohorts", []).size() == 4, "The studio should have four distinct customer cohorts.")
	var draft := Campaign.default_draft(scenario)
	check(draft.has_all(["support", "launch_scope", "remedy", "remedy_promise"]), "New decisions should be part of the public planning interface.")
	var original := scenario.duplicate(true)
	var base := Campaign.preview_month(scenario, draft)
	var support_draft := draft.duplicate()
	support_draft.support = 50
	var support := Campaign.preview_month(scenario, support_draft)
	check(base.ok and base.cash_low < base.cash_high and base.has("runway_months"), "Forecast should disclose estimated cash ranges and runway.")
	check(support.estimated_support > base.estimated_support and support.estimated_work < base.estimated_work, "Support takes real capacity from the sprint.")
	support_draft.maintenance = 75
	check(not Campaign.resolve_month(scenario, support_draft).ok and original == scenario, "Overcommitting capacity is rejected without a mutation.")


func _test_promises() -> void:
	var state := Campaign.new_campaign(97)
	var launch_draft := Campaign.default_draft(state)
	launch_draft.promise = "housing"
	var promised := settle(state, launch_draft, "targeted announcement")
	var housing := Studio.find(promised.promises, "promise-housing")
	var tagged := _ledger_amount(promised, "Feature-specific pledges")
	check(housing.principal_received == tagged and tagged > 0 and housing.backers > 0, "Assigned receipts must come from actual pledge conversions.")
	check(housing.audience == "founders" and housing.audience_name == "Founding Circle", "The promise names an affected audience.")
	check(Studio.find(promised.cohorts, "founders").prospects < Studio.find(state.cohorts, "founders").prospects, "Pledges draw down a finite group.")
	var fixed := Campaign.new_campaign(97, "producer", "standard", "board_review")
	for inherited: Dictionary in fixed.promises:
		check(inherited.backers <= Studio.find(fixed.cohorts, inherited.audience).pledgers, "An inherited commitment cannot name more backers than its cohort has.")
	fixed.cash = 140000
	fixed.month = 7
	fixed.pending_crisis = {}
	var quiet := Campaign.default_draft(fixed)
	quiet.feature = ""
	var overdue := settle(fixed, quiet, "overdue inherited pledges")
	var pledge := Studio.find(overdue.promises, "promise-housing")
	var untouched := overdue.duplicate(true)
	check(pledge.status == "late" and pledge.claim_due > 0, "A named missed commitment creates named liabilities.")
	var repay := Campaign.default_draft(overdue)
	repay.remedy = "refund"
	repay.remedy_promise = pledge.id
	var price := Commitments.remedy_cost(overdue, repay)
	var cancelled := settle(overdue, repay, "targeted refunds")
	var closed := Studio.find(cancelled.promises, pledge.id)
	var charged := 0
	for row: Dictionary in cancelled.ledger.entries:
		if pledge.id in row.get("refs", []) and row.amount == -price:
			charged += 1
	check(price > 0 and charged == 1, "The quoted refund appears once with its promise in the actual ledger.")
	check(closed.status == "refunded" and closed.claim_due == 0 and closed.refunds_paid == pledge.refunds_paid + price, "Refunding extinguishes the correct commitment, retaining payment history.")
	check(Studio.find(cancelled.cohorts, pledge.audience).withdrawn_pledges > Studio.find(overdue.cohorts, pledge.audience).withdrawn_pledges,
		"A paid cancellation removes the affected audience's unredeemed entitlements.")
	check(not Campaign.resolve_month(cancelled, repay).ok, "The same commitment cannot be refunded twice.")
	var revised_plan := Campaign.default_draft(overdue)
	revised_plan.remedy = "rescope"
	revised_plan.remedy_promise = pledge.id
	var revised := settle(overdue, revised_plan, "smaller promise")
	var reduced := Studio.find(revised.promises, pledge.id)
	check(reduced.target_work < pledge.target_work and reduced.original_due == pledge.due and reduced.due > reduced.original_due, "A smaller promise costs cash and replaces the target without rewriting the original terms.")
	check(reduced.status == "open" and reduced.history.size() > pledge.history.size() and undone_principal(reduced) > 0, "Scope changes preserve financial history and obligations.")
	check(not Campaign.resolve_month(revised, revised_plan).ok and overdue == untouched, "Revisions cannot be chained and alternative drafts preserve their common starting state.")
	var delay := Campaign.default_draft(overdue)
	delay.remedy = "recommit"
	delay.remedy_promise = pledge.id
	var delayed := settle(overdue, delay, "later date")
	var extended := Studio.find(delayed.promises, pledge.id)
	check(extended.due > reduced.due and extended.target_work == pledge.target_work and extended.original_due == pledge.original_due, "A later date buys time while keeping the original scope.")
	var help_desk := Campaign.default_draft(overdue)
	help_desk.support = 50
	var supported := settle(overdue, help_desk, "before-launch customer support")
	check(supported.refund_due < advance(overdue, "unassisted refund queue").refund_due, "Support work processes more refund claims even before launch.")
	var no_payment := overdue.duplicate(true)
	var without_principal := Studio.find(no_payment.promises, pledge.id)
	without_principal.principal_received = 0
	without_principal.claim_due = 0
	var prior_credibility: int = no_payment.credibility
	Commitments.apply_remedy(no_payment, repay)
	check(no_payment.credibility == prior_credibility and no_payment.last_remedy.cost == 0, "An unfunded cancellation grants no payment-related credibility.")
	var fully_paid := overdue.duplicate(true)
	for other_pledge: Dictionary in fully_paid.promises:
		other_pledge.claim_due = 0
	var final_pledge := Studio.find(fully_paid.promises, pledge.id)
	final_pledge.refunds_paid = final_pledge.principal_received - 300
	final_pledge.claim_due = 300
	fully_paid.refund_due = 300
	var initial_entitlements: int = Studio.find(fully_paid.cohorts, pledge.audience).withdrawn_pledges
	check(Commitments.pay_claims(fully_paid, 300) == 300, "Support can settle the last assigned claim.")
	var after_payment: int = Studio.find(fully_paid.cohorts, pledge.audience).withdrawn_pledges
	check(after_payment > initial_entitlements, "Fully repaid pledges lose unused game copy entitlements, even through scheduled payments.")
	Commitments.apply_remedy(fully_paid, repay)
	check(Studio.find(fully_paid.cohorts, pledge.audience).withdrawn_pledges == after_payment,
		"Closing an already-paid promise does not withdraw game copies again.")


func _test_case_replay() -> void:
	var second := advance(Campaign.new_campaign(97), "opening")
	check(second.pending_crisis.get("id") == "showcase", "The campaign exposes the existing showcase crisis.")
	var live := Campaign.default_draft(second)
	live.crisis_choice = "disclose"
	var preview := Campaign.preview_month(second, live)
	check(preview.ok and preview.reserved_work > 0, "The live showcase has a known staff cost.")
	var reframe := live.duplicate()
	reframe.crisis_choice = "reframe"
	var public_build := settle(second, live, "recorded live demo")
	var preview_only := settle(second, reframe, "publish a concept reel")
	check(public_build.active_case.get("work_done", 0) == preview.reserved_work and preview_only.active_case.get("work_done", -1) == 0, "The later inquiry retains what the studio actually presented.")
	public_build = _hold_feature_work(public_build, "maintain public-demo branch")
	preview_only = _hold_feature_work(preview_only, "maintain concept-reel branch")
	var dossier: Dictionary = public_build.pending_crisis
	check(dossier.id == "showcase_verification" and preview_only.pending_crisis.id == dossier.id, "Earlier responses feed into a later review of the same incident.")
	check(not Studio.find(dossier.options, "review_live").is_empty() and Studio.find(preview_only.pending_crisis.options, "review_live").is_empty(), "Real earlier work unlocks a later action unavailable in the preview-only branch.")
	check(public_build.active_case.origin in dossier.refs and "promise-world" in dossier.refs and "trace" in dossier.refs, "Dossier links refer to the earlier choice, its promise, and its reviewer.")
	var delay := Campaign.default_draft(preview_only)
	delay.crisis_choice = "defer_record"
	var deferred := settle(preview_only, delay, "defer verification")
	deferred = _hold_feature_work(deferred, "await audit")
	check(deferred.pending_crisis.get("id") == "showcase_audit" and deferred.active_case.review in deferred.pending_crisis.refs, "Deferring the review leaves a dated follow-up and cites the earlier reply.")


func _test_rival_releases() -> void:
	var state := Campaign.new_campaign(19)
	for rival: Dictionary in state.rivals:
		rival.progress = 64
	var next := advance(state, "simultaneous rival releases")
	var craft := Studio.find(next.last_cohort_changes, "craft")
	var spectators := Studio.find(next.last_cohort_changes, "spectators")
	check(craft.diverted > 0 and spectators.diverted > 0, "Two rival launches can draw prospects from different audiences in the same month.")
	var rival_headlines := 0
	for post: Dictionary in next.feed:
		if String(post.title).ends_with("posts playable milestone"):
			rival_headlines += 1
	check(rival_headlines == 2, "Both launches appear in the press record.")


func _test_product_scopes_and_retention() -> void:
	var studio := Campaign.new_campaign(97)
	for feature: Dictionary in studio.features:
		if feature.id in Studio.FOCUSED_FEATURES:
			feature.work = feature.required
	check(Studio.launch_error(studio, "focused").is_empty() and not Studio.launch_error(studio, "expansive").is_empty(), "Focused launch requires a different playable product.")
	for feature: Dictionary in studio.features:
		if feature.core:
			feature.work = feature.required
	var spec := Campaign.default_draft(studio)
	spec.release = "ship"
	spec.support = 50
	var focused := settle(studio, spec, "focused launch")
	spec.launch_scope = "expansive"
	var expansive := settle(studio, spec, "expansive launch")
	check(focused.launch_scope == "focused" and expansive.launch_scope == "expansive", "Launch choice persists and drives future operations.")
	check(DepthMarket.operations_cost(expansive) > DepthMarket.operations_cost(focused) and DepthMarket.support_required(expansive) > DepthMarket.support_required(focused), "The wider game needs substantially more upkeep and support.")
	var prior := expansive.duplicate(true)
	# More players amplify a support decision, while both drafts start with the same cohort history.
	for i in range(3):
		var supported := Campaign.default_draft(prior)
		supported.support = 75
		prior = settle(prior, supported, "active population grows")
	var supported := Campaign.default_draft(prior)
	supported.support = 75
	var ignored := supported.duplicate()
	ignored.support = 0
	var kept := settle(prior, supported, "staff the live game")
	var drained := settle(prior, ignored, "leave the support backlog")
	var kept_lost := 0
	var ignored_lost := 0
	for item: Dictionary in kept.last_cohort_changes:
		kept_lost += int(item.left)
	for item: Dictionary in drained.last_cohort_changes:
		ignored_lost += int(item.left)
	check(ignored_lost > kept_lost and drained.support_shortfall > kept.support_shortfall, "Live support materially changes retention while the player chooses how much capacity to spend.")
	check(ignored_lost > 0 and _ledger_amount(drained, "Player renewals") < _ledger_amount(kept, "Player renewals"), "Customer losses show up in actual renewal revenue.")


func _test_horizons_and_saves() -> void:
	var legacy := Campaign.new_campaign(97, "engineer", "standard", "main", "none", "full", 1)
	check(not legacy.has("ruleset") and not Campaign.default_draft(legacy).has("support"), "Existing campaign data retains its original rule shape.")
	var board := Campaign.new_campaign(97, "engineer", "standard", "board_review")
	var test_dir := "user://depth-suite-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var store := Store.new("full", test_dir)
	check(store.save_slot("slot_1", legacy, Campaign.default_draft(legacy)).ok, "Legacy save format is still accepted.")
	check(store.save_slot("slot_2", board, Campaign.default_draft(board)).ok, "The 12-month campaign can be saved separately.")
	check(int(JSON.parse_string(FileAccess.get_file_as_string(test_dir.path_join("slot_1.a"))).version) == 1, "Legacy saves retain envelope version 1.")
	check(int(JSON.parse_string(FileAccess.get_file_as_string(test_dir.path_join("slot_2.a"))).version) == 2, "New rules use a distinct envelope version to prevent silent downgrade.")
	var loaded := store.load_slot("slot_2")
	check(loaded.ok and loaded.state == board, "New campaign saves retain the exact cohorts and commitments.")
	if loaded.ok:
		check(settle(board, loaded.draft, "saved forecast") == settle(loaded.state, loaded.draft, "restored forecast"), "Save and reload cannot reroll the new economy.")
	for file in DirAccess.get_files_at(test_dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_dir.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_dir))
	var demo := Campaign.new_campaign(97, "engineer", "standard", "main", "none", "demo")
	for i in range(6):
		demo = advance(demo, "demo turn %d" % (i + 1))
	check(demo.ending == "demo_complete" and int(demo.ledger.month) == 6, "The new demo still has a complete six-month arc.")


func _test_pressure() -> void:
	var quiet := Campaign.new_campaign(97, "engineer", "standard", "board_review")
	var purposeful := quiet.duplicate(true)
	var threatened := false
	for i in range(12):
		if not quiet.ending.is_empty():
			break
		quiet = advance(quiet, "Board Review low intervention")
		threatened = threatened or quiet.cash < 22000
	for i in range(12):
		if not purposeful.ending.is_empty():
			break
		var draft := Campaign.default_draft(purposeful)
		if not purposeful.released:
			for feature_id in Studio.FOCUSED_FEATURES:
				var work := Studio.find(purposeful.features, feature_id)
				if Studio.available(purposeful.features, work):
					draft.feature = feature_id
					break
			if Studio.launch_error(purposeful, "focused").is_empty():
				draft.release = "ship"
				draft.support = 25
		elif draft.get("support", 0) < 50:
			draft.support = 50
		purposeful = settle(purposeful, draft, "purposeful Board Review")
	check(threatened or quiet.ending == "bankruptcy", "Low intervention must face an actual funding constraint.")
	check(purposeful.released and purposeful.ending == "successful_release" and purposeful.cash > quiet.cash, "The same Board Review opening has a viable focused release route.")
	print("Board Review seed 97: default %s at month %s with $%s. Focused %s at month %s with $%s." % [
		quiet.ending, quiet.ledger.month, quiet.cash, purposeful.ending, purposeful.ledger.month, purposeful.cash])


func undone_principal(promise: Dictionary) -> int:
	return int(promise.principal_received) - int(promise.refunds_paid)


func _hold_feature_work(state: Dictionary, label: String) -> Dictionary:
	var draft := Campaign.default_draft(state)
	draft.feature = ""
	return settle(state, draft, label)


func _ledger_amount(state: Dictionary, name: String) -> int:
	for entry: Dictionary in state.ledger.entries:
		if entry.label == name:
			return int(entry.amount)
	return 0


func advance(state: Dictionary, label: String) -> Dictionary:
	return settle(state, Campaign.default_draft(state), label)


func settle(state: Dictionary, draft: Dictionary, label: String) -> Dictionary:
	var settled := Campaign.resolve_month(state, draft)
	check(settled.ok, "%s could not settle: %s" % [label, settled.error])
	if settled.ok:
		var next: Dictionary = settled.state
		check(int(state.cash) + int(next.ledger.income) - int(next.ledger.expense) == int(next.cash), "%s must reconcile the ledger exactly." % label)
	return settled.state


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
