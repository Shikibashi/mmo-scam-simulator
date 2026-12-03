extends RefCounted
## Local saves alternate between two self-contained generations. The committed
## generation remains readable while its replacement is being written.

const FORMAT_VERSION := 3
const Season = preload("res://simulation/season.gd")
const MAX_FILE_SIZE := 16 * 1024 * 1024
const SLOT_IDS := ["autosave", "slot_1", "slot_2", "slot_3"]
const SETTINGS := {"ui_scale": 100, "reduced_motion": false, "master": 80, "music": 55, "effects": 75, "fullscreen": false}

var _edition: String
var _root: String

func _init(edition: String, storage_root: String = "") -> void:
	_edition = "demo" if edition == "demo" else "full"
	_root = "user://" + _edition if storage_root.is_empty() else storage_root

func identify_run(state: Dictionary) -> void:
	if String(state.get("run_id", "")).is_empty():
		state["run_id"] = Crypto.new().generate_random_bytes(16).hex_encode()

func list_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in SLOT_IDS.size():
		var id: String = SLOT_IDS[index]
		var entry := load_slot(id)
		var state: Dictionary = entry.get("state", {})
		result.append({
			"id": id, "label": "Autosave" if index == 0 else "Slot %d" % index,
			"valid": entry.ok, "month": state.get("month", 0), "founder": state.get("founder", ""),
			"ending": state.get("ending", ""), "recovered": entry.get("recovered", false), "error": entry.error,
		})
	return result

func load_slot(id: String) -> Dictionary:
	if id not in SLOT_IDS:
		return _failure("Unknown save slot.")
	var result := _read_pair(id)
	if not result.ok:
		return result
	var payload: Dictionary = result.payload
	return {"ok": true, "error": "", "state": payload.state, "draft": payload.draft, "recovered": result.recovered}

func save_slot(id: String, state: Dictionary, draft: Dictionary = {}) -> Dictionary:
	if id not in SLOT_IDS:
		return _failure("Unknown save slot.")
	identify_run(state)
	return _write(id, {"state": state, "draft": draft})

func load_settings() -> Dictionary:
	var saved := _read_pair("settings")
	return _normalize_settings(saved.get("payload", {}))

func save_settings(settings: Dictionary) -> Dictionary:
	return _write("settings", _normalize_settings(settings))

func apply_settings(settings: Dictionary) -> void:
	var values := _normalize_settings(settings)
	var bus_keys := {"Master": "master", "Music": "music", "Effects": "effects"}
	for bus in bus_keys:
		var bus_index := AudioServer.get_bus_index(bus)
		if bus_index < 0:
			continue
		var volume: int = values[bus_keys[bus]]
		AudioServer.set_bus_mute(bus_index, volume == 0)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(0.001, volume / 100.0)))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)

func load_profile() -> Dictionary:
	var saved := _read_pair("profile")
	return _profile_for_ui(saved.get("payload", _empty_profile()))

func record_campaign(state: Dictionary) -> Dictionary:
	if state.get("edition") != _edition:
		return _failure("This campaign belongs to the other edition.")
	if _edition == "demo":
		return _success()
	identify_run(state)
	var saved := _read_pair("profile")
	if not saved.ok and saved.get("exists", false):
		return saved
	var profile: Dictionary = saved.get("payload", _empty_profile())
	var changed := false
	for id in state.get("achievements", []):
		if id is String and id not in profile.achievements:
			profile.achievements.append(id)
			changed = true
	var ending: String = state.get("ending", "")
	if not ending.is_empty():
		var cash := int(state.get("cash", 0))
		if not profile.runs.has(state.run_id):
			profile.runs[state.run_id] = {"ending": ending, "endings": [ending], "months": int(state.get("month", 1)), "cash": cash}
			changed = true
		else:
			var run: Dictionary = profile.runs[state.run_id]
			var endings: Array = run.get("endings", [run.ending])
			if ending not in endings:
				endings.append(ending)
				run.endings = endings
				changed = true
			if cash > int(run.cash):
				run.cash = cash
				changed = true
		var challenge := _challenge_progress(state)
		if not challenge.is_empty():
			var run: Dictionary = profile.runs[state.run_id]
			if _better_challenge(challenge, run.get("challenge", {})):
				run["challenge"] = challenge
				changed = true
	return _write("profile", profile) if changed else _success()

func _challenge_progress(state: Dictionary) -> Dictionary:
	var scenario := String(state.get("scenario", ""))
	if not Season.is_challenge(scenario):
		return {}
	var season: Dictionary = state.get("season", {})
	var objectives: Array = season.get("objectives", [])
	if objectives.is_empty():
		return {}
	var met := 0
	for objective: Dictionary in objectives:
		met += int(bool(objective.get("complete", false)))
	return {"scenario": scenario, "completed": season.get("challenge_result") == "Objectives met",
		"met": met, "total": objectives.size(), "ending": state.ending}

func _better_challenge(next: Dictionary, previous: Dictionary) -> bool:
	if previous.is_empty():
		return true
	if next.completed != previous.completed:
		return next.completed
	return int(next.met) > int(previous.met)

func _profile_for_ui(profile: Dictionary) -> Dictionary:
	var endings: Array = []
	var challenge_results := {}
	var months := 0
	var best_cash := 0
	var has_record := false
	for run: Dictionary in profile.runs.values():
		for ending in run.get("endings", [run.ending]):
			if ending not in endings:
				endings.append(ending)
		months += int(run.months)
		best_cash = maxi(best_cash, int(run.cash)) if has_record else int(run.cash)
		has_record = true
		var challenge: Dictionary = run.get("challenge", {})
		if not challenge.is_empty() and _better_challenge(challenge, challenge_results.get(challenge.scenario, {})):
			challenge_results[challenge.scenario] = challenge
	var scenarios := ["main"]
	var modifiers := ["none"]
	if not profile.runs.is_empty():
		scenarios.append("after_the_leak")
		modifiers.append("hot_market")
	if endings.size() >= 2:
		scenarios.append("credit_crunch")
		modifiers.append("no_overtime")
	return {"achievements": profile.achievements, "endings": endings, "runs_completed": profile.runs.size(),
		"months_played": months, "best_closing_cash": best_cash, "scenarios": scenarios, "modifiers": modifiers,
		"challenge_results": challenge_results}

func _empty_profile() -> Dictionary:
	return {"achievements": [], "runs": {}}

func _normalize_settings(values: Dictionary) -> Dictionary:
	var clean := SETTINGS.duplicate()
	for key in ["master", "music", "effects", "ui_scale"]:
		var value: Variant = values.get(key)
		if value is int or value is float:
			clean[key] = clampi(int(value), 100 if key == "ui_scale" else 0, 150 if key == "ui_scale" else 100)
	for key in ["reduced_motion", "fullscreen"]:
		if values.get(key) is bool:
			clean[key] = values[key]
	return clean

func _read_pair(id: String) -> Dictionary:
	var first := _read_generation(id, "a")
	var second := _read_generation(id, "b")
	if first.get("future", false) or second.get("future", false):
		return {"ok": false, "error": "Created by a newer version of the game.", "exists": true, "future": true}
	if not first.ok and not second.ok:
		var exists: bool = first.exists or second.exists
		return {"ok": false, "exists": exists, "error": "Neither save generation could be read." if exists else ""}
	var latest := first if first.ok and (not second.ok or first.generation >= second.generation) else second
	latest["recovered"] = (first.exists and not first.ok) or (second.exists and not second.ok)
	return latest

func _read_generation(id: String, side: String) -> Dictionary:
	var path := _root.path_join(id + "." + side)
	var exists := FileAccess.file_exists(path)
	var invalid := {"ok": false, "exists": exists}
	if not exists:
		return invalid
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null or source.get_length() > MAX_FILE_SIZE:
		return invalid
	var parser := JSON.new()
	var status := parser.parse(source.get_as_text())
	source.close()
	var document: Variant = parser.data
	if status != OK or not document is Dictionary or (document.has("edition") and document.edition != _edition):
		return invalid
	var version: Variant = document.get("version")
	if version is float or version is int:
		if version > FORMAT_VERSION:
			invalid["future"] = true
	if (version != 1 and version != 2 and version != FORMAT_VERSION) or document.get("edition") != _edition:
		return invalid
	var generation: Variant = document.get("generation")
	var encoded: Variant = document.get("payload")
	if not (generation is float or generation is int) or generation < 1 or generation > 9007199254740991 or floor(generation) != generation:
		return invalid
	if not encoded is String or encoded.is_empty():
		return invalid
	if _digest(id, int(generation), encoded) != document.get("digest"):
		return invalid
	var data: Variant = bytes_to_var(Marshalls.base64_to_raw(encoded))
	if not data is Dictionary or not _valid_payload(id, data) or int(version) != _payload_version(data):
		return invalid
	return {"ok": true, "exists": true, "side": side, "generation": int(generation), "payload": data, "error": ""}

func _valid_payload(id: String, payload: Dictionary) -> bool:
	if id == "settings":
		return true
	if id == "profile":
		if not payload.get("achievements") is Array or not payload.get("runs") is Dictionary:
			return false
		for run: Variant in payload.runs.values():
			if not run is Dictionary or not run.get("ending") is String or not run.get("months") is int or not run.get("cash") is int:
				return false
			if run.has("endings") and not run.endings is Array:
				return false
			if run.has("challenge"):
				var trial: Variant = run.challenge
				if not trial is Dictionary or not trial.get("scenario") is String or not Season.is_challenge(trial.scenario):
					return false
				if not trial.get("completed") is bool or not trial.get("ending") is String or not trial.get("met") is int or not trial.get("total") is int:
					return false
				if trial.total < 1 or trial.met < 0 or trial.met > trial.total:
					return false
		return true
	var state: Variant = payload.get("state")
	if not state is Dictionary or not payload.get("draft") is Dictionary or state.get("edition") != _edition:
		return false
	var ruleset: Variant = state.get("ruleset", 1)
	if ruleset not in [1, 2]:
		return false
	var scenario: String = String(state.get("scenario", "main"))
	var challenge := Season.is_challenge(scenario)
	var content_pack: Variant = state.get("content_pack", 0)
	if content_pack not in [0, 1]:
		return false
	if content_pack == 1 and (ruleset != 2 or _edition != "full" or not Season.valid_state(state)):
		return false
	if challenge and content_pack != 1:
		return false
	var short_campaign: bool = (scenario == "board_review" and ruleset == 2) or challenge
	var horizon := 6 if _edition == "demo" else (12 if short_campaign else 36)
	if scenario == "board_review" and (ruleset != 2 or _edition != "full"):
		return false
	if state.get("max_months") != horizon or not state.get("month") is int or state.month < 1 or state.month > horizon + 1:
		return false
	if not state.get("seed") is int or not state.get("cash") is int or not state.get("run_id") is String or state.run_id.is_empty():
		return false
	for key in ["staff", "features", "promises", "history", "feed"]:
		if not state.get(key) is Array:
			return false
	if ruleset == 2 and (not state.get("cohorts") is Array or not state.get("active_case") is Dictionary):
		return false
	return state.get("pending_crisis") is Dictionary

func _payload_version(payload: Dictionary) -> int:
	var campaign: Dictionary = payload.get("state", {})
	if campaign.get("content_pack", 0) == 1:
		return FORMAT_VERSION
	return 2 if campaign.get("ruleset", 1) == 2 else 1

func _write(id: String, payload: Dictionary) -> Dictionary:
	if not _valid_payload(id, payload):
		return _failure("Campaign or local data could not be saved in this edition.")
	var latest := _read_pair(id)
	if latest.get("future", false):
		return latest
	var directory := ProjectSettings.globalize_path(_root)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return _failure("Could not create the local save directory.")
	var side := "b" if latest.get("side", "") == "a" else "a"
	var generation := int(latest.get("generation", 0)) + 1
	var encoded := Marshalls.raw_to_base64(var_to_bytes(payload))
	var json := JSON.stringify({"version": _payload_version(payload), "edition": _edition, "generation": generation,
		"payload": encoded, "digest": _digest(id, generation, encoded)})
	if json.length() > MAX_FILE_SIZE:
		return _failure("Local data exceeds the save size limit.")
	var temporary := directory.path_join(id + ".tmp-" + Crypto.new().generate_random_bytes(8).hex_encode())
	var target := directory.path_join(id + "." + side)
	var output := FileAccess.open(temporary, FileAccess.WRITE)
	if output == null:
		return _failure("Could not open a temporary save file.")
	output.store_string(json)
	output.flush()
	var write_failed := output.get_error() != OK
	output.close()
	if write_failed or FileAccess.get_file_as_string(temporary) != json or DirAccess.rename_absolute(temporary, target) != OK:
		DirAccess.remove_absolute(temporary)
		return _failure("Could not commit the save. The prior generation is retained.")
	return _success()

func _digest(id: String, generation: int, payload: String) -> String:
	return ("%s|%s|%s|%s" % [_edition, id, generation, payload]).sha256_text()

func _success() -> Dictionary:
	return {"ok": true, "error": ""}

func _failure(message: String) -> Dictionary:
	return {"ok": false, "error": message}
