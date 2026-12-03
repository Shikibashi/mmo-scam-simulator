extends SceneTree

const Desktop = preload("res://ui/main.tscn")
const LocalStore = preload("res://services/local_store.gd")
var failures: Array[String] = []
var desk: Control

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	desk = Desktop.instantiate()
	root.add_child(desk)
	await tick()
	check(desk.page == "title", "desktop opens at title")
	var first: Control = root.gui_get_focus_owner()
	check(first is Button and ("Open a studio" in first.text or "Play the demo" in first.text), "title opens with keyboard focus")
	await key(KEY_ENTER)
	check(desk.page == "setup", "keyboard opens setup")
	var start := find_button(desk, "Begin month one")
	check(is_instance_valid(start), "setup exposes its start button")
	if not is_instance_valid(start):
		finish()
		return
	var seed_entry := find_line_edit(desk)
	if is_instance_valid(seed_entry):
		seed_entry.text = "97"
		seed_entry.text_changed.emit(seed_entry.text)
	start.grab_focus()
	await key(KEY_SPACE)
	check(desk.page == "overview" and desk.state.get("month") == 1, "keyboard starts campaign")
	var initial: Dictionary = desk.state.duplicate(true)
	for hotkey in [KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F1]:
		await key(hotkey)
		check(root.gui_get_focus_owner() != null, "workspace change restores focus for %s" % hotkey)
	check(desk.page == "overview" and desk.state == initial, "workspace navigation leaves simulation intact")
	var started_at := Time.get_ticks_usec()
	var closing_times: Array[int] = []
	var pending_count := 0
	var edition: String = desk.edition
	var horizon := int(desk.state.get("max_months", 0))
	while desk.state.get("ending", "") == "" and closing_times.size() < horizon:
		var before: int = desk.state.month
		var dossier: Dictionary = desk.state.get("pending_crisis", {})
		if not dossier.is_empty():
			pending_count += 1
			await key(KEY_F6)
			check(desk.page == "crisis", "keyboard opens dossier")
			if desk.draft.get("crisis_choice", "") == "":
				await key(KEY_ENTER, true)
				check(desk.state.month == before, "a dossier blocks settlement until a response is chosen")
			var response := find_free_response(desk)
			check(is_instance_valid(response), "dossier exposes the free response")
			if not is_instance_valid(response):
				break
			response.grab_focus()
			await key(KEY_SPACE)
			check(desk.draft.get("crisis_choice", "") != "", "keyboard selects the crisis response")
		if edition == "full" and not desk.state.released:
			var ready := true
			for feature: Dictionary in desk.state.features:
				if feature.core and int(feature.work) < int(feature.required):
					ready = false
					break
			if ready and int(desk.state.debt) <= 55:
				desk.change("release", "ship")
		var close_started := Time.get_ticks_usec()
		await key(KEY_ENTER, true)
		closing_times.append(Time.get_ticks_usec() - close_started)
		if desk.state.month == before and desk.state.ending == "":
			check(false, "month %d could not close (%s)" % [before, desk.page])
			break
	check(pending_count > 0, "normal play surfaced at least one readable crisis")
	check(desk.page == "ending" and not String(desk.state.get("ending", "")).is_empty(), "closing report is reachable")
	if edition == "demo":
		check(closing_times.size() == 6 and desk.state.ending == "demo_complete", "demo settles exactly six months")
	var final_state: Dictionary = desk.state.duplicate(true)
	desk.save_to("slot_1")
	await tick()
	check(desk.page == "saves", "manual slot returns the save page")
	var local := LocalStore.new(edition)
	check(local.load_slot("slot_1").ok and local.load_slot("autosave").ok, "manual and autosave persist independently")
	desk.load_from("slot_1")
	await tick()
	check(desk.state == final_state and desk.page == "ending", "reloading returns to the same closing report")
	desk.navigate("settings")
	desk.set_setting("ui_scale", 150, true)
	desk.set_setting("reduced_motion", true)
	desk.set_setting("master", 0)
	await tick()
	check(local.load_settings().ui_scale == 150 and local.load_settings().reduced_motion, "accessibility settings persist")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "master mute takes effect")
	closing_times.sort()
	var p95_ms := closing_times[clampi(ceili(closing_times.size() * 0.95) - 1, 0, closing_times.size() - 1)] / 1000.0 if not closing_times.is_empty() else 0.0
	print("UI edition=%s size=%s settled=%d dossiers=%d ending=%s keyboard-frame-p95=%.2fms elapsed=%.2fs" % [
		edition, root.size, closing_times.size(), pending_count, desk.state.get("ending", ""), p95_ms,
		(Time.get_ticks_usec() - started_at) / 1000000.0,
	])
	desk.queue_free()
	await tick()
	finish()

func tick() -> void:
	await process_frame
	await process_frame

func key(code: Key, control := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = control
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await tick()

func find_button(node: Node, fragment: String) -> Button:
	if node is Button and fragment in node.text:
		return node
	for child in node.get_children():
		var match_button := find_button(child, fragment)
		if match_button != null:
			return match_button
	return null

func find_line_edit(node: Node) -> LineEdit:
	if node is LineEdit:
		return node
	for child in node.get_children():
		var field := find_line_edit(child)
		if field != null:
			return field
	return null

func find_free_response(node: Node) -> Button:
	if node is Label and "NO IMMEDIATE COST" in node.text:
		return find_button(node.get_parent(), "Select response")
	for child in node.get_children():
		var response := find_free_response(child)
		if response != null:
			return response
	return null

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func finish() -> void:
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Game desktop: %d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)
