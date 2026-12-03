extends SceneTree

const Campaign = preload("res://simulation/campaign.gd")
const Studio = preload("res://simulation/studio.gd")
const Market = preload("res://simulation/depth_market.gd")
const Store = preload("res://services/local_store.gd")
const Season = preload("res://simulation/season.gd")
const CHALLENGES := ["launch_weekend", "independent_audit", "retention_bet"]
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	var main := Campaign.new_campaign(97)
	check(main.get("content_pack", 0) == 1 and main.max_months == 36, "The full campaign has authored acts within its original horizon.")
	for id: String in CHALLENGES:
		var trial := Campaign.new_campaign(97, "engineer", "standard", id)
		check(trial.scenario == id and trial.max_months == 12, "The scenario %s has its own 12-month setup." % id)
		check(not trial.get("season", {}).get("objectives", []).is_empty(), "The scenario %s presents measurable objectives." % id)
	var demo := Campaign.new_campaign(97, "engineer", "standard", "main", "none", "demo")
	check(demo.max_months == 6 and not demo.has("content_pack"), "The demo retains its separate opening content.")
	var board := Campaign.new_campaign(97, "engineer", "standard", "board_review")
	check(board.max_months == 12 and not board.has("content_pack"), "Existing Board Review keeps its original pacing.")
	if failures.is_empty():
		_test_catalog_and_campaigns()
		_test_challenge_wins()
		_test_operating_profit()
		_test_delayed_branch()
		_test_stored_results()
	finish()


func _test_catalog_and_campaigns() -> void:
	var catalog: Array = _catalog()
	check(catalog.size() == 12, "There are 12 authored two-stage cases.")
	check(Season.validate_content().is_empty(), "The authored scenes satisfy the engine schema.")
	var observed := {}
	var complete_campaigns := 0
	var full_paths := 0
	var late_paths := 0
	for sample in range(16):
		var final := _play(Campaign.new_campaign(99017 + sample * 1201))
		if int(final.ledger.month) == 36:
			complete_campaigns += 1
		var opened := 0
		var completed := 0
		var late := 0
		for incident: Dictionary in final.incidents:
			var id := String(incident.crisis)
			if id.begins_with("arc_") and id.ends_with("_opening"):
				opened += 1
				observed[id] = true
				late += int(incident.month >= 25)
			if id.begins_with("arc_") and id.ends_with("_followup"):
				completed += 1
		if opened >= 6 and completed >= 6:
			full_paths += 1
		if late >= 2:
			late_paths += 1
	check(complete_campaigns >= 12, "A guided playstyle can reach the full campaign horizon across most sampled seeds.")
	check(full_paths >= 12, "Most sampled campaigns encounter all six two-stage case sequences.")
	check(late_paths >= 12, "Most sampled campaigns still have two new storylines in the final act.")
	for entry: Dictionary in catalog:
		if entry.scenario == "main":
			check(observed.has("arc_%s_opening" % entry.id), "The main pool can surface %s in seeded play." % entry.id)
	print("Main sample: %d/16 reached month 36, %d completed six case files, %d saw two final-act openings." % [complete_campaigns, full_paths, late_paths])
	var phases: Array[String] = []
	for id: String in CHALLENGES:
		var trial := Campaign.new_campaign(97, "engineer", "standard", id)
		phases.append(String(trial.phase))
		var final := _play(trial)
		var opens: Array = final.incidents.filter(func(incident: Dictionary) -> bool: return String(incident.crisis).begins_with("arc_") and String(incident.crisis).ends_with("_opening"))
		var followups: Array = final.incidents.filter(func(incident: Dictionary) -> bool: return String(incident.crisis).begins_with("arc_") and String(incident.crisis).ends_with("_followup"))
		check(opens.size() == 1 and followups.size() == 1, "%s exposes its own opening and follow-up in ordinary play." % id)
		check(not String(final.season.challenge_result).is_empty(), "%s reports its result at campaign close." % id)
		print("%s ended after %d months, %s." % [id, final.ledger.month, final.season.challenge_result])
	check(phases == ["early_access", "development", "live"], "Each challenge starts at a distinct stage of the business.")


func _test_challenge_wins() -> void:
	for id: String in CHALLENGES:
		var wins := 0
		for seed in [97, 1201, 4129, 99017, 100079, 320413, 417771, 940391]:
			var initial := Campaign.new_campaign(seed, "engineer", "standard", id)
			var final := _play(initial, _challenge_policy)
			if final.ledger.month == 12 and final.season.challenge_result == "Objectives met":
				wins += 1
		check(wins == 8, "%s can satisfy every objective in eight seeded runs using ordinary decisions." % id)
		print("%s objectives met in %d/8 targeted runs." % [id, wins])


func _test_operating_profit() -> void:
	var state := Campaign.new_campaign(97, "engineer", "standard", "retention_bet")
	var operating := _step(state, Campaign.default_draft(state))
	check(operating.live_profit_months == 1 and not operating.bridge_used, "A profitable live month counts toward the challenge.")
	state.cash = 0
	state.active_players = 0
	for cohort: Dictionary in state.cohorts:
		cohort.active = 0
		cohort.prospects = 0
		cohort.pledgers = 0
	var borrowed := _step(state, Campaign.default_draft(state))
	check(borrowed.bridge_used and borrowed.ledger.entries.any(
		func(line: Dictionary) -> bool: return line.label == "Emergency bridge financing"
	), "Emergency financing appears in the cash ledger.")
	check(borrowed.live_profit_months == 0, "Emergency financing cannot satisfy the operating profit objective.")


func _test_delayed_branch() -> void:
	var selected := Campaign.new_campaign(97, "engineer", "standard", "launch_weekend")
	selected = _step(selected, _policy(selected))
	if not check_value(String(selected.pending_crisis.get("id", "")).ends_with("_opening"), "A challenge presents a fresh case at month 2."):
		return
	var entry: Dictionary = {}
	for candidate: Dictionary in _catalog():
		if candidate.scenario == "launch_weekend":
			entry = candidate
	var gate: Dictionary = {}
	for option: Dictionary in entry.followup.options:
		if not String(option.get("requires", "")).is_empty():
			gate = option
			break
	if not check_value(not gate.is_empty(), "The later case rewards a particular earlier action."):
		return
	var stored := selected.duplicate(true)
	var required := _policy(selected)
	required.support = 25
	required.crisis_choice = gate.requires
	var alternative := required.duplicate()
	for option: Dictionary in selected.pending_crisis.options:
		if option.id != required.crisis_choice and int(option.cost) == 0:
			alternative.crisis_choice = option.id
			break
	var through := _step(selected, required)
	var other := _step(selected, alternative)
	for _month in range(4):
		if not String(through.pending_crisis.get("id", "")).ends_with("_followup"):
			through = _step(through, _policy(through))
		if not String(other.pending_crisis.get("id", "")).ends_with("_followup"):
			other = _step(other, _policy(other))
	check(selected == stored, "Replaying a case never mutates the starting state.")
	check(through.pending_crisis.get("id", "") == other.pending_crisis.get("id", ""), "Both openings return to the same named case.")
	check(not Studio.find(through.pending_crisis.get("options", []), gate.id).is_empty(), "The matching opening unlocks the later option.")
	check(Studio.find(other.pending_crisis.get("options", []), gate.id).is_empty(), "The other opening does not unlock the option.")
	var first_incident := String(through.incidents[0].id)
	check(first_incident in through.pending_crisis.get("refs", []), "The follow-up links to the decision that started it.")


func _test_stored_results() -> void:
	var folder := "user://campaign-content-test-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var store := Store.new("full", folder)
	var old := Campaign.new_campaign(299, "engineer", "standard", "board_review")
	var challenge := Campaign.new_campaign(97, "engineer", "standard", "retention_bet")
	check(store.record_campaign(challenge).ok and store.load_profile().challenge_results.is_empty(), "An active challenge can be recorded without adding a Career result.")
	check(store.save_slot("slot_1", old).ok and store.load_slot("slot_1").state == old, "Existing 12-month saves still round-trip.")
	check(store.save_slot("slot_2", challenge).ok and store.load_slot("slot_2").state == challenge, "A new challenge save preserves its complete objective state.")
	var archive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("slot_2.a")))
	check(int(archive.version) == 3, "Campaign-content saves are marked to prevent a silent downgrade.")
	var malformed := challenge.duplicate(true)
	malformed.season = {}
	check(not store.save_slot("slot_2", malformed).ok, "A campaign with missing season data cannot replace a valid save.")
	var broken_payload := Marshalls.raw_to_base64(var_to_bytes({"state": malformed, "draft": {}}))
	var broken := {"version": 3, "edition": "full", "generation": 8, "payload": broken_payload,
		"digest": ("full|slot_2|8|" + broken_payload).sha256_text()}
	var file := FileAccess.open(folder.path_join("slot_2.b"), FileAccess.WRITE)
	file.store_string(JSON.stringify(broken))
	file.close()
	var fallback := store.load_slot("slot_2")
	check(fallback.ok and fallback.recovered and fallback.state == challenge, "An invalid challenge generation recovers the last usable save.")
	var legacy_main := Campaign.new_campaign(97)
	legacy_main.erase("content_pack")
	legacy_main.erase("season")
	check(store.save_slot("slot_3", legacy_main).ok and store.load_slot("slot_3").state == legacy_main, "An existing ruleset 2 full save preserves its original format.")
	var prior_result := _play(store.load_slot("slot_3").state)
	check(not prior_result.has("season") and prior_result.ledger.month == 36, "A ruleset 2 full save reaches its original ending without new case scheduling.")
	var final := _play(challenge, _challenge_policy)
	check(store.record_campaign(final).ok and store.record_campaign(final).ok, "Closing a challenge can be recorded safely twice.")
	var profile := store.load_profile()
	var result: Dictionary = profile.challenge_results.get("retention_bet", {})
	check(profile.runs_completed == 1 and result.get("completed", false) and int(result.get("total", 0)) == final.season.objectives.size(), "Career records store one challenge win with its objective count.")
	var recovered := store.load_slot("slot_2").state as Dictionary
	var missed := _play(recovered)
	check(missed.season.challenge_result != "Objectives met", "Replaying the same save can produce a lower result.")
	check(store.record_campaign(missed).ok and store.load_profile().challenge_results == profile.challenge_results, "A replay cannot replace a recorded win with a lower result.")
	for filename in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(filename)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))


func _catalog() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://content/campaign_arcs.json"))


func _play(initial: Dictionary, policy: Callable = _policy) -> Dictionary:
	var state := initial
	for _month in range(int(state.max_months)):
		if not String(state.ending).is_empty():
			break
		var prior: int = state.month
		state = _step(state, policy.call(state))
		if int(state.month) == prior and String(state.ending).is_empty():
			break
	return state


func _policy(state: Dictionary) -> Dictionary:
	var draft := Campaign.default_draft(state)
	for feature_id in Studio.FOCUSED_FEATURES:
		var feature := Studio.find(state.features, feature_id)
		if Studio.available(state.features, feature):
			draft.feature = feature_id
			break
	if Studio.launch_error(state, "focused").is_empty() and state.cash >= 15000:
		draft.release = "ship"
		draft.support = 50
	elif state.phase in ["live", "early_access"]:
		draft.support = 75
	elif state.cash >= 10000:
		draft.marketing = "update"
	return draft


func _challenge_policy(state: Dictionary) -> Dictionary:
	var draft := _policy(state)
	var audit: bool = state.scenario == "independent_audit"
	draft.maintenance = 25 if state.scenario == "launch_weekend" else 0
	draft.marketing = "update" if audit else "sponsored"
	draft.support = 25
	if audit and state.month == 1:
		draft.remedy = "refund"
		draft.remedy_promise = "promise-housing"
		draft.release = "alpha"
	if Studio.launch_error(state, "focused").is_empty():
		draft.release = "ship"
	if state.released:
		for percent in [25, 50, 75, 100]:
			draft.support = mini(percent, 100 - int(draft.maintenance))
			if Studio.planned_capacity(state, draft).support >= Market.support_required(state) + 1:
				break
	if String(state.pending_crisis.get("id", "")).begins_with("arc_"):
		var options: Array = state.pending_crisis.options
		draft.crisis_choice = options[0].id if state.month == 2 else options.back().id
	return draft


func _step(state: Dictionary, draft: Dictionary) -> Dictionary:
	var result := Campaign.resolve_month(state, draft)
	if not result.ok:
		failures.append("Month %d in %s did not settle: %s" % [state.month, state.scenario, result.error])
	return result.state


func check_value(condition: bool, message: String) -> bool:
	check(condition, message)
	return condition


func finish() -> void:
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Campaign content: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
