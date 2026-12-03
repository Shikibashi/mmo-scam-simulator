extends SceneTree

const LocalStore = preload("res://services/local_store.gd")
var failures: Array[String] = []

func _initialize() -> void:
	var test_dir := "user://persistence-test-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var store := LocalStore.new("full", test_dir)
	var state := {
		"edition": "full", "month": 1, "max_months": 36, "seed": 700000001,
		"cash": 101000, "founder": "engineer", "difficulty": "standard", "scenario": "main",
		"ending": "", "achievements": ["ACH_FIRST"], "staff": [], "features": [],
		"promises": [], "history": [], "feed": [], "pending_crisis": {},
	}
	store.identify_run(state)
	var run_id: String = state.run_id
	store.identify_run(state)
	check(state.run_id == run_id, "run identity is stable")
	check(store.save_slot("slot_1", state, {"choice": "keep"}).ok, "write first generation")
	check(store.save_slot("slot_2", state).ok, "independent slot")
	state.month = 2
	check(store.save_slot("slot_1", state, {"choice": "new"}).ok, "write second generation")
	var loaded := store.load_slot("slot_1")
	check(loaded.ok and loaded.state == state and loaded.draft == {"choice": "new"}, "round-trip state and draft")
	write_text(test_dir.path_join("slot_1.b"), "torn")
	loaded = store.load_slot("slot_1")
	check(loaded.ok and loaded.recovered and loaded.state.month == 1, "fall back to prior valid generation")
	write_text(test_dir.path_join("slot_1.b"), '{"version":999,"edition":"demo"}')
	check(store.load_slot("slot_1").ok, "foreign edition header cannot hide a valid full save")
	write_text(test_dir.path_join("slot_1.b"), '{"version":999}')
	check(not store.load_slot("slot_1").ok, "future saves are not downgraded")
	check(not store.save_slot("slot_1", state).ok, "future saves are not overwritten")
	check(store.load_slot("slot_2").ok and store.load_slot("slot_2").state.month == 1, "fallback leaves other slots intact")
	check(not store.save_slot("../../unexpected", state).ok, "unrecognized slots rejected")
	var demo := LocalStore.new("demo", test_dir.path_join("demo"))
	check(not demo.save_slot("slot_1", state).ok, "demo rejects full state")
	check(not demo.load_slot("slot_2").ok, "editions isolate slots")
	var writable_path := test_dir.path_join("file_in_place_of_folder")
	write_text(writable_path, "existing file")
	var unwritable := LocalStore.new("full", writable_path.path_join("nested"))
	check(not unwritable.save_slot("slot_1", state).ok, "unwritable storage reports failure")
	check(store.save_settings({"ui_scale": 200, "music": -10}).ok, "save sanitized settings")
	check(store.load_settings().ui_scale == 150 and store.load_settings().music == 0, "settings clamped")
	check(store.record_campaign(state).ok and store.load_profile().runs_completed == 0, "midgame achievements don't count as a completion")
	state.ending = "successful_release"
	state.cash = -500
	check(store.record_campaign(state).ok and store.record_campaign(state).ok, "record ending idempotently")
	var profile := store.load_profile()
	check(profile.runs_completed == 1 and profile.endings.size() == 1 and profile.achievements.size() == 1, "ending and achievement counted once")
	check(profile.best_closing_cash == -500, "best closing cash can be negative")
	state.cash = 25000
	check(store.record_campaign(state).ok, "a different closing balance can be recorded on the same ending")
	profile = store.load_profile()
	check(profile.best_closing_cash == 25000 and profile.runs_completed == 1, "a better branch ending balance updates the record without counting a new campaign")
	state.ending = "perpetual_alpha"
	check(store.record_campaign(state).ok, "a different ending can be recorded after replaying a manual save")
	profile = store.load_profile()
	check(profile.runs_completed == 1 and profile.endings.size() == 2 and profile.scenarios.has("credit_crunch"), "alternate endings unlock scenarios without crediting a new campaign")
	remove_test_folder(test_dir)
	for failure in failures:
		printerr(failure)
	print("Persistence: %d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func write_text(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(value)
	file.close()

func remove_test_folder(path: String) -> void:
	for folder in DirAccess.get_directories_at(path):
		remove_test_folder(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
