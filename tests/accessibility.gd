extends SceneTree

const Desktop = preload("res://ui/main.tscn")
const WORKSPACES := [
	[KEY_F1, "overview"], [KEY_F2, "finance"], [KEY_F3, "roadmap"],
	[KEY_F4, "staff"], [KEY_F5, "creators"], [KEY_F6, "crisis"], [KEY_F7, "archive"],
]

var _desk: Control
var _failures: Array[String] = []
var _focus_stops := 0


func _initialize() -> void:
	create_timer(60.0).timeout.connect(_timed_out)
	_run.call_deferred()


func _timed_out() -> void:
	printerr("Rendered accessibility suite exceeded 60 seconds.")
	quit(2)


func _run() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("XDG_DATA_HOME").is_empty():
		printerr("Needs a graphical display and an isolated XDG_DATA_HOME.")
		quit(2)
		return
	_desk = Desktop.instantiate()
	if not _desk.has_method("start_campaign"):
		printerr("Desktop script did not initialize.")
		_desk.free()
		quit(1)
		return
	root.add_child(_desk)
	await _frame()
	if _desk.page != "title":
		printerr("Desktop did not open its title screen.")
		quit(1)
		return
	_check_type_weight(_desk.theme.default_font, 450, "Body text")
	_check_type_weight(_desk.theme.get_font("font", "Button"), 550, "Button labels")
	_check_type_weight(_desk.theme.get_font("font", "OptionButton"), 550, "Dropdown labels")
	_desk.start_campaign({
		"seed": "83103", "founder": "engineer", "difficulty": "standard",
		"scenario": "main", "modifier": "none",
	})
	_desk.set_setting("reduced_motion", true)
	_desk.set_setting("master", 0)
	# Month two provides the opening showcase dossier.
	_desk.advance_month()
	await _frame()
	var options := _parse_args()
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		if int(options.get("height", resolution.y)) != resolution.y:
			continue
		root.size = resolution
		await _frame()
		_check(root.size == resolution, "Window should run at requested %s (got %s)." % [resolution, root.size])
		for scale: int in [100, 150]:
			if int(options.get("scale", scale)) != scale:
				continue
			_desk.set_setting("ui_scale", scale, true)
			await _frame()
			var before := _focus_stops
			for workspace: Array in WORKSPACES:
				if str(options.get("page", workspace[1])) != workspace[1]:
					continue
				await _key(workspace[0])
				var context := "%s, %d%%, %s" % [resolution, scale, workspace[1]]
				_check(_desk.page == workspace[1], "%s: function key must open its workspace." % context)
				await _check_focus_chain(context)
			for page: String in ["settings", "saves", "profile", "manual", "setup"]:
				if str(options.get("page", page)) != page:
					continue
				_desk.navigate(page)
				await _frame()
				await _check_focus_chain("%s, %d%%, %s" % [resolution, scale, page])
			print("Accessibility layout %s at %d%%: %d keyboard stops" % [root.size, scale, _focus_stops - before])
	_desk.queue_free()
	await _frame()
	_check(_focus_stops > 0, "No keyboard focus stops were examined.")
	for failure: String in _failures:
		printerr("FAIL: ", failure)
	print("Accessibility: %d keyboard stops, %d failures" % [_focus_stops, _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _check_focus_chain(context: String) -> void:
	var rectangles := _clipped_labels(_desk)
	_check(rectangles.is_empty(), "%s: labels clipped horizontally %s." % [context, rectangles.slice(0, 6)])
	var first: Control = root.gui_get_focus_owner()
	_check(first != null, "%s: initial focus must be restored." % context)
	if first == null:
		return
	var visited := {}
	var expected := _keyboard_controls(_desk)
	for _step in range(expected.size() + 2):
		var current: Control = root.gui_get_focus_owner()
		if current == null or visited.has(current.get_instance_id()):
			break
		visited[current.get_instance_id()] = true
		_focus_stops += 1
		_check(_focused_in_bounds(current), "%s: focused %s at %s exceeds clipping bounds %s." % [
			context, _describe(current), current.get_global_rect(), _clip_rect(current),
		])
		await _key(KEY_TAB)
	var missing: Array[String] = []
	for control: Control in expected:
		if not visited.has(control.get_instance_id()):
			missing.append(_describe(control))
	_check(missing.is_empty(), "%s: Tab cannot reach %s." % [context, missing.slice(0, 8)])
	await _key(KEY_TAB, true)
	var previous: Control = root.gui_get_focus_owner()
	_check(previous != null and (expected.size() <= 1 or previous != first), "%s: Shift+Tab should move backwards." % context)


func _clipped_labels(node: Node) -> Array[String]:
	var failures: Array[String] = []
	if node is Label and node.is_visible_in_tree():
		var rectangle: Rect2 = node.get_global_rect()
		var clips: Rect2 = _clip_rect(node)
		if rectangle.position.x < clips.position.x - 2.0 or rectangle.end.x > clips.end.x + 2.0:
			failures.append(str(node.text).left(48))
	for child: Node in node.get_children():
		failures.append_array(_clipped_labels(child))
	return failures


func _keyboard_controls(node: Node) -> Array[Control]:
	var targets: Array[Control] = []
	if node is Control and node.is_visible_in_tree() and node.focus_mode == Control.FOCUS_ALL:
		if not (node is BaseButton and node.disabled):
			targets.append(node)
	for child: Node in node.get_children():
		targets.append_array(_keyboard_controls(child))
	return targets


func _focused_in_bounds(target: Control) -> bool:
	var clips := _clip_rect(target)
	var control_bounds := target.get_global_rect()
	return (
		control_bounds.position.x >= clips.position.x - 2.0
		and control_bounds.end.x <= clips.end.x + 2.0
		and clips.has_point(control_bounds.get_center())
	)


func _clip_rect(target: Control) -> Rect2:
	var clipping := _desk.get_global_rect()
	var node: Node = target.get_parent()
	while node != null and node != _desk:
		if node is Control and node.clip_contents:
			clipping = clipping.intersection(node.get_global_rect())
		node = node.get_parent()
	return clipping


func _describe(node: Control) -> String:
	if node is BaseButton:
		return str(node.get("text")).strip_edges().left(50)
	return node.get_class()


func _check(condition: bool, diagnosis: String) -> void:
	if not condition:
		_failures.append(diagnosis)


func _check_type_weight(font: Font, minimum: int, description: String) -> void:
	font.get_string_size("Read the whole report", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
	var text_server := TextServerManager.get_primary_interface()
	var tag := text_server.name_to_tag("wght")
	var axes := text_server.font_get_variation_coordinates(font.get_rids()[0])
	var rendered_weight := int(axes.get(tag, font.get_font_weight()))
	_check(rendered_weight >= minimum, "%s rendered too light (%d < %d)." % [description, rendered_weight, minimum])


func _key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shift
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await _frame()


func _frame() -> void:
	await process_frame
	await process_frame


func _parse_args() -> Dictionary:
	var options := {}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--"):
			var fields := argument.substr(2).split("=", true, 1)
			options[fields[0]] = fields[1] if fields.size() > 1 else true
	return options
