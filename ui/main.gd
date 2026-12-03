extends Control

const Campaign = preload("res://simulation/campaign.gd")
const Narrative = preload("res://content/narrative.gd")
const Season = preload("res://simulation/season.gd")
const LocalStore = preload("res://services/local_store.gd")
const Studio = preload("res://simulation/studio.gd")
const DeskSkin = preload("res://ui/desktop_theme.gd")
const Studios = preload("res://ui/workspaces.gd")

const NAV := [
	["overview", "Monthly desk", "F1"],
	["finance", "Cash book", "F2"],
	["roadmap", "Roadmap", "F3"],
	["staff", "Staff", "F4"],
	["creators", "Creator network", "F5"],
	["crisis", "Response desk", "F6"],
	["archive", "Correspondence", "F7"],
]
const ENDINGS := {
	"successful_release": "A game exists",
	"perpetual_alpha": "The alpha that stayed",
	"acquisition": "Subject to acquisition",
	"bankruptcy": "The last payroll",
	"community_revolt": "The board is now public",
	"regulatory_intervention": "Notice of intervention",
	"studio_turnaround": "A studio worth keeping",
	"demo_complete": "End of the showcase",
}
const PHASES := {
	"crowdfunding": "Crowdfunding", "development": "In development",
	"early_access": "Early access", "live": "Live service",
}
const FOUNDER_NAMES := {"promoter": "The Promoter", "producer": "The Producer", "engineer": "The Engineer"}

var state: Dictionary = {}
var draft: Dictionary = {}
var settings: Dictionary = {}
var profile: Dictionary = {}
var edition := "full"
var page := ""
var archived_id := ""
var gallery_capture := ""
var showcase := false

var _shell: Control
var _body: VBoxContainer
var _toast_label: Label
var _forecast: Label
var _advance_button: Button
var _nav_buttons: Dictionary = {}
var _store
var _studios
var _sound: AudioStreamPlayer
var _music: AudioStreamPlayer
var _content_errors: Array[String] = []
var _quitting := false
var _toast := ""
var _toast_error := false
var _preview_details: Label
var _page_focus: Control
var planning_focus := ""
var _archive_channel := "all"

func _ready() -> void:
	edition = "demo" if OS.has_feature("demo") or (OS.is_debug_build() and "--demo" in OS.get_cmdline_user_args()) else "full"
	_store = LocalStore.new(edition)
	_studios = Studios.new(self)
	profile = _store.load_profile()
	settings = _store.load_settings()
	apply_theme()
	_store.apply_settings(settings)
	_content_errors = Narrative.validate_content(edition)
	if edition == "full":
		_content_errors.append_array(Season.validate_content())
	if not _content_errors.is_empty():
		push_error("Game content validation failed. " + " ".join(_content_errors))
		navigate("content_error")
		return
	get_tree().auto_accept_quit = false
	if DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy":
		_sound = AudioStreamPlayer.new()
		_sound.bus = &"Effects"
		add_child(_sound)
		_start_music()
	var scene := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--showcase="):
			scene = arg.trim_prefix("--showcase=")
		elif arg.begins_with("--capture="):
			gallery_capture = arg.trim_prefix("--capture=")
	if edition == "full" and _showcase(scene):
		if not gallery_capture.is_empty():
			_capture.call_deferred()
		return
	navigate("title")

func _start_music() -> void:
	var path := "res://assets/audio/after_hours.ogg"
	if ResourceLoader.exists(path):
		_music = AudioStreamPlayer.new()
		var recording := load(path) as AudioStreamOggVorbis
		recording.loop = true
		_music.stream = recording
		_music.bus = &"Music"
		add_child(_music)
		_music.play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()

func request_quit(status := 0) -> void:
	if _quitting:
		return
	_quitting = true
	_stop_audio()
	await get_tree().process_frame
	await get_tree().create_timer(0.075).timeout
	get_tree().quit(status)

func _exit_tree() -> void:
	_stop_audio()

func _stop_audio() -> void:
	for player in [_sound, _music]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func sound(clip: String) -> void:
	var path := "res://assets/audio/%s.wav" % clip
	if _sound and ResourceLoader.exists(path):
		_sound.stream = load(path)
		_sound.play()

func apply_theme() -> void:
	theme = DeskSkin.build(float(settings.get("ui_scale", 100)) / 100.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := int(event.keycode)
	if key == KEY_ESCAPE:
		if state.is_empty() or page in ["overview", "ending"]:
			navigate("title")
		else:
			navigate("overview" if state.get("ending", "") == "" else "ending")
	elif not state.is_empty() and key >= KEY_F1 and key <= KEY_F7 and state.get("ending", "") == "":
		navigate(NAV[key - KEY_F1][0])
	elif not state.is_empty() and event.ctrl_pressed and key == KEY_S:
		navigate("saves")
	elif not state.is_empty() and event.ctrl_pressed and key == KEY_ENTER and not page in ["title", "setup", "saves", "settings"]:
		advance_month()
	else:
		return
	get_viewport().set_input_as_handled()

func navigate(next: String) -> void:
	page = "content_error" if not _content_errors.is_empty() else next
	_forecast = null
	_preview_details = null
	_page_focus = null
	_advance_button = null
	_nav_buttons.clear()
	if is_instance_valid(_shell):
		remove_child(_shell)
		_shell.queue_free()
	_shell = Control.new()
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shell)
	_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := ColorRect.new()
	background.color = DeskSkin.INK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.add_child(background)
	if page == "content_error":
		_build_content_error()
		return
	if page == "title":
		_studios.title(_shell)
		_connect_tab_order(_shell)
		return
	_build_desktop()

func _build_content_error() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell.add_child(center)
	var frame := box(DeskSkin.PANEL, DeskSkin.ORANGE, 24)
	frame.custom_minimum_size.x = 540
	center.add_child(frame)
	var text := VBoxContainer.new()
	frame.add_child(text)
	text.add_child(label("Studio desktop could not open", 35, DeskSkin.PAPER, "display"))
	para(text, "The installation is missing or contains invalid game data. Extract a fresh copy of this edition.", 18)
	for detail in _content_errors.slice(0, 5):
		para(text, detail, 15, DeskSkin.ORANGE)
	focus_later(action(text, "Quit", func(): request_quit(2), true))

func focus_later(target: Control) -> void:
	var restore := func():
		if is_instance_valid(target) and target.is_inside_tree():
			target.grab_focus()
	restore.call_deferred()

func prefer_focus(target: Control) -> void:
	_page_focus = target

func _connect_tab_order(root_control: Control) -> void:
	var stops: Array[Control] = []
	_collect_tab_stops(root_control, stops)
	for i in range(stops.size()):
		var stop := stops[i]
		stop.focus_next = stop.get_path_to(stops[(i + 1) % stops.size()])
		stop.focus_previous = stop.get_path_to(stops[posmod(i - 1, stops.size())])
		stop.focus_entered.connect(_reveal_focus.bind(stop))

func _reveal_focus(target: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.has_focus():
		return
	var parent := target.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			var scroll := parent as ScrollContainer
			var frame := scroll.get_global_rect()
			var area := target.get_global_rect()
			if area.position.y < frame.position.y:
				scroll.scroll_vertical -= ceili(frame.position.y - area.position.y)
			elif area.end.y > frame.end.y:
				scroll.scroll_vertical += ceili(area.end.y - frame.end.y)
		parent = parent.get_parent()

func _collect_tab_stops(node: Node, stops: Array[Control]) -> void:
	if node is Control:
		if not node.is_visible_in_tree():
			return
		if node.focus_mode == Control.FOCUS_ALL and not (node is BaseButton and node.disabled):
			stops.append(node)
	for child in node.get_children():
		_collect_tab_stops(child, stops)

func _build_desktop() -> void:
	var desktop := VBoxContainer.new()
	desktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desktop.add_theme_constant_override("separation", 0)
	_shell.add_child(desktop)
	var masthead := box(DeskSkin.PANEL, DeskSkin.RULE, 14)
	desktop.add_child(masthead)
	var mast := HBoxContainer.new()
	masthead.add_child(mast)
	var badge := texture_rect("res://assets/brand/icon.png", Vector2(29, 29))
	if badge:
		mast.add_child(badge)
	mast.add_child(label("MMO SCAM SIMULATOR", 25, DeskSkin.PAPER, "display"))
	mast.add_child(label(" / ", 19, DeskSkin.MUTED, "mono"))
	mast.add_child(label("MINUTEHAND INTERACTIVE", 13, DeskSkin.MUTED, "mono"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mast.add_child(gap)
	if not state.is_empty() and page != "setup":
		mast.add_child(label("MONTH %02d / %02d" % [state.get("month", 1), state.get("max_months", 36)], 14, DeskSkin.LIME, "mono"))
	else:
		mast.add_child(label("OFFLINE  /  " + edition.to_upper() + " EDITION", 12, DeskSkin.LIME, "mono"))

	var stage := HBoxContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 0)
	desktop.add_child(stage)
	var rail := box(DeskSkin.SIDEBAR, DeskSkin.RULE, 12)
	rail.custom_minimum_size.x = 205 + (settings.get("ui_scale", 100) - 100) * 1.8
	stage.add_child(rail)
	var rail_scroll := ScrollContainer.new()
	rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.add_child(rail_scroll)
	var menus := VBoxContainer.new()
	menus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menus.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menus.add_theme_constant_override("separation", 4)
	rail_scroll.add_child(menus)
	if not state.is_empty() and page != "setup":
		var phase := str(PHASES.get(state.get("phase", ""), "Campaign"))
		menus.add_child(label(phase.to_upper(), 12, DeskSkin.MUTED, "mono"))
		menus.add_child(label(money(state.get("cash", 0)), 31, DeskSkin.LIME, "display"))
		menus.add_child(label("CASH ON HAND", 11, DeskSkin.MUTED, "mono"))
		var divider := HSeparator.new()
		menus.add_child(divider)
		if state.get("ending", "") == "":
			for row in NAV:
				var caption: String = row[1]
				if row[0] == "crisis" and not state.get("pending_crisis", {}).is_empty():
					caption = "Response desk  !"
				var button := nav_button(menus, row[0], caption)
				button.tooltip_text = "%s · %s" % [row[1], row[2]]
		else:
			nav_button(menus, "ending", "Closing report")
			nav_button(menus, "archive", "Correspondence")
		nav_button(menus, "saves", "Save / load")
	else:
		nav_button(menus, "setup", "Open a studio")
		nav_button(menus, "saves", "Load a campaign")
	nav_button(menus, "profile", "Career record")
	nav_button(menus, "manual", "Field guide")
	nav_button(menus, "settings", "Settings")
	var spring := Control.new()
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menus.add_child(spring)
	nav_button(menus, "title", "Main menu")
	rail.custom_minimum_size.x = maxf(rail.custom_minimum_size.x, menus.get_combined_minimum_size().x + 36)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(scroll)
	var margins := MarginContainer.new()
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 26)
	scroll.add_child(margins)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 14)
	margins.add_child(_body)

	_build_footer(desktop)
	_studios.render(page, _body)
	planning_focus = ""
	_connect_tab_order(_shell)
	if not bool(settings.get("reduced_motion", false)):
		_body.modulate.a = 0.0
		create_tween().tween_property(_body, "modulate:a", 1.0, 0.16)
	if is_instance_valid(_forecast):
		update_forecast()
	if not showcase:
		if is_instance_valid(_page_focus):
			focus_later(_page_focus)
		elif _nav_buttons.has(page):
			focus_later(_nav_buttons[page])

func _build_footer(desktop: VBoxContainer) -> void:
	var footer := box(DeskSkin.SIDEBAR, DeskSkin.RULE, 11)
	desktop.add_child(footer)
	var row := HBoxContainer.new()
	footer.add_child(row)
	var group := VBoxContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", 2)
	row.add_child(group)
	_toast_label = label(_toast, 14, DeskSkin.ORANGE if _toast_error else DeskSkin.MUTED)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.visible = not _toast.is_empty()
	group.add_child(_toast_label)
	if not state.is_empty() and state.get("ending", "") == "" and page in [
		"overview", "finance", "roadmap", "staff", "creators", "crisis", "archive"
	]:
		_forecast = label("", 13, DeskSkin.LIME, "mono")
		_forecast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		group.add_child(_forecast)
		_advance_button = action(row, "Close month  →", advance_month, true)
		_advance_button.tooltip_text = "Settle this plan and advance one month. Ctrl+Enter."
	else:
		group.add_child(label("STUDIO OPERATIONS", 12, DeskSkin.MUTED, "mono"))

func nav_button(parent: Container, key: String, caption: String) -> Button:
	var active := page == key
	var button := action(parent, ("›  " if active else "    ") + caption, func(): navigate(key), active)
	button.accessibility_name = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for slot in ["normal", "hover", "pressed"]:
		var style := (button.get_theme_stylebox(slot) as StyleBoxFlat).duplicate() as StyleBoxFlat
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		if not active and slot == "normal":
			style.bg_color = DeskSkin.SIDEBAR
			style.border_color = DeskSkin.SIDEBAR
			style.border_width_bottom = 1
		button.add_theme_stylebox_override(slot, style)
	_nav_buttons[key] = button
	return button

func box(fill := DeskSkin.PANEL, border := DeskSkin.RULE, padding := 14, accent := false) -> PanelContainer:
	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel", DeskSkin.panel(fill, border, padding, accent))
	return surface

func texture_rect(path: String, minimum: Vector2) -> TextureRect:
	if not ResourceLoader.exists(path):
		return null
	var texture := TextureRect.new()
	texture.texture = load(path)
	texture.custom_minimum_size = minimum
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return texture

func label(value: String, px: int = 16, tint := DeskSkin.WHITE, style := "") -> Label:
	var text := Label.new()
	text.text = value
	text.add_theme_font_size_override("font_size", roundi(px * float(settings.get("ui_scale", 100)) / 100.0))
	text.add_theme_color_override("font_color", tint)
	if style == "display":
		text.add_theme_font_override("font", DeskSkin.font("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"))
	elif style == "mono":
		text.add_theme_font_override("font", DeskSkin.font("res://assets/fonts/JetBrainsMono-Regular.otf"))
	return text

func para(parent: Container, value: String, px: int = 16, tint := DeskSkin.WHITE) -> Label:
	var text := label(value, px, tint)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(text)
	return text

func action(parent: Container, caption: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = caption
	if primary:
		button.add_theme_color_override("font_color", DeskSkin.INK)
		button.add_theme_color_override("font_hover_color", DeskSkin.INK)
		button.add_theme_color_override("font_focus_color", DeskSkin.INK)
		button.add_theme_color_override("font_pressed_color", DeskSkin.INK)
		button.add_theme_stylebox_override("normal", DeskSkin.panel(DeskSkin.LIME, DeskSkin.LIME, 9))
		button.add_theme_stylebox_override("hover", DeskSkin.panel(DeskSkin.PAPER, DeskSkin.LIME, 9))
		button.add_theme_stylebox_override("pressed", DeskSkin.panel(Color("#bbcc70"), DeskSkin.LIME, 9))
		button.add_theme_stylebox_override("focus", DeskSkin.panel(Color.TRANSPARENT, DeskSkin.WHITE, 0, true))
		(button.get_theme_stylebox("focus") as StyleBoxFlat).draw_center = false
	button.pressed.connect(func():
		sound("click")
		callback.call()
	)
	parent.add_child(button)
	return button

func select(parent: Container, choices: Array, current, setter: Callable) -> OptionButton:
	var control := OptionButton.new()
	var active := 0
	for index in range(choices.size()):
		var row: Array = choices[index]
		control.add_item(row[1])
		control.set_item_metadata(index, row[0])
		if row[0] == current:
			active = index
		if row.size() > 2:
			control.get_popup().set_item_tooltip(index, row[2])
		if row.size() > 3:
			control.set_item_disabled(index, bool(row[3]))
	if not choices.is_empty():
		control.select(active)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.fit_to_longest_item = false
	control.item_selected.connect(func(index: int):
		sound("click")
		setter.call(control.get_item_metadata(index))
	)
	parent.add_child(control)
	return control

static func money(value: int) -> String:
	var digits := str(absi(value))
	var i := digits.length() - 3
	while i > 0:
		digits = digits.insert(i, ",")
		i -= 3
	return ("−$" if value < 0 else "$") + digits

func start_campaign(setup: Dictionary) -> void:
	var seed_text := str(setup.get("seed", "")).strip_edges()
	var seed_value: int
	if seed_text.is_empty():
		seed_value = randi()
	elif seed_text.is_valid_int():
		seed_value = seed_text.to_int()
	else:
		seed_value = seed_text.hash()
	state = Campaign.new_campaign(
		seed_value, setup["founder"], setup["difficulty"], setup["scenario"], setup["modifier"], edition
	)
	_store.identify_run(state)
	draft = blank_draft()
	archived_id = ""
	_archive_channel = "all"
	notice("Studio opened. Review the opening month and your funding commitments.")
	_autosave()
	navigate("overview")

func blank_draft() -> Dictionary:
	var plan: Dictionary = Campaign.default_draft(state)
	plan["crisis_choice"] = ""
	return plan

func set_forecast_details(target: Label) -> void:
	_preview_details = target

func preview_plan(plan: Dictionary) -> Dictionary:
	return Campaign.preview_month(state, plan)

func change(key: String, value) -> void:
	change_plan({key: value})

func change_plan(values: Dictionary, focus_key := "") -> void:
	draft.merge(values, true)
	update_forecast()
	if not focus_key.is_empty():
		planning_focus = focus_key
		navigate(page)

func update_forecast() -> void:
	if not is_instance_valid(_forecast):
		return
	var forecast := preview_plan(draft)
	if forecast.get("ok", false):
		_forecast.add_theme_color_override("font_color", DeskSkin.LIME)
		if forecast.has("cash_low") and forecast.has("cash_high"):
			_forecast.text = "FORECAST CASH  %s to %s  ·  %d feature work" % [
				money(forecast["cash_low"]), money(forecast["cash_high"]), forecast.get("estimated_work", 0),
			]
		else:
			_forecast.text = "FORECAST  %s cash  ·  %d development work" % [
				money(forecast.get("estimated_cash", 0)), forecast.get("estimated_work", 0),
			]
		var notes: Array = forecast.get("notes", [])
		_forecast.tooltip_text = "\n".join(PackedStringArray(notes))
		if is_instance_valid(_preview_details):
			var summary := "Estimated outflow %s." % money(forecast.get("estimated_cost", 0))
			if forecast.has("capacity"):
				summary = "%d work available. %d for the feature, %d for maintenance, %d for support." % [
					forecast.get("capacity", 0), forecast.get("estimated_work", 0),
					forecast.get("estimated_maintenance", 0), forecast.get("estimated_support", 0),
				] + "\n" + summary
				if int(forecast.get("reserved_work", 0)) > 0:
					summary += " %d work is reserved for the public demonstration." % forecast["reserved_work"]
				if int(forecast.get("support_required", 0)) > 0:
					summary += " Expected support demand is %d work." % forecast["support_required"]
			_preview_details.text = summary + "\n" + _forecast.tooltip_text
	else:
		_forecast.add_theme_color_override("font_color", DeskSkin.ORANGE)
		_forecast.text = str(forecast.get("error", "Review this plan before closing the month."))
		_forecast.tooltip_text = _forecast.text
		if is_instance_valid(_preview_details):
			_preview_details.text = _forecast.text

func advance_month() -> void:
	if state.is_empty() or state.get("ending", "") != "":
		return
	if not state.get("pending_crisis", {}).is_empty() and str(draft.get("crisis_choice", "")).is_empty():
		notice("Choose a response before closing the month.", true)
		navigate("crisis")
		return
	var result: Dictionary = Campaign.resolve_month(state, draft)
	if not result.get("ok", false):
		notice(str(result.get("error", "This plan could not be settled.")), true)
		return
	state = result["state"]
	draft = blank_draft()
	var ledger: Dictionary = state.get("ledger", {})
	var net: int = int(ledger.get("income", 0)) - int(ledger.get("expense", 0))
	var sign_prefix := "+" if net >= 0 else ""
	notice("Month %02d settled  ·  %s%s net cash." % [ledger.get("month", 0), sign_prefix, money(net)])
	if not showcase:
		var profile_result: Dictionary = _store.record_campaign(state)
		if not profile_result.get("ok", false):
			notice("Career record could not be saved. " + str(profile_result.get("error", "")), true)
		profile = _store.load_profile()
		_autosave()
	if state.get("ending", "") != "":
		sound("notice")
		navigate("ending")
	else:
		sound("advance" if state.get("pending_crisis", {}).is_empty() else "crisis")
		navigate("overview")

func notice(message: String, error := false) -> void:
	_toast = message
	_toast_error = error
	if is_instance_valid(_toast_label):
		_toast_label.visible = not message.is_empty()
		_toast_label.text = message
		_toast_label.add_theme_color_override("font_color", DeskSkin.ORANGE if error else DeskSkin.MUTED)
		if not bool(settings.get("reduced_motion", false)):
			_toast_label.modulate.a = 0.2
			create_tween().tween_property(_toast_label, "modulate:a", 1.0, 0.24)

func save_to(id: String) -> void:
	if state.is_empty():
		return
	var result: Dictionary = _store.save_slot(id, state, draft)
	if result.get("ok", false):
		notice("Campaign saved.")
		navigate("saves")
	else:
		notice("Save failed. " + str(result.get("error", "")), true)

func load_from(id: String) -> void:
	var result: Dictionary = _store.load_slot(id)
	if not result.get("ok", false):
		notice("Could not load campaign. " + str(result.get("error", "")), true)
		return
	state = result["state"]
	draft = blank_draft().merged(result.get("draft", {}), true)
	_archive_channel = "all"
	archived_id = ""
	showcase = false
	if result.get("recovered", false):
		notice("Recovered the previous valid save.")
	else:
		notice("Campaign loaded.")
	var profile_result: Dictionary = _store.record_campaign(state)
	if not profile_result.get("ok", false):
		notice("Career record could not be saved. " + str(profile_result.get("error", "")), true)
	profile = _store.load_profile()
	navigate("overview" if state.get("ending", "") == "" else "ending")

func _autosave() -> void:
	var result: Dictionary = _store.save_slot("autosave", state, draft)
	if not result.get("ok", false):
		notice("Autosave failed. " + str(result.get("error", "")), true)

func slots() -> Array[Dictionary]:
	return _store.list_slots()

func set_setting(key: String, value, redraw: bool = false) -> void:
	settings[key] = value
	_store.apply_settings(settings)
	var result: Dictionary = _store.save_settings(settings)
	if not result.get("ok", false):
		notice("Setting changed for this session. " + str(result.get("error", "")), true)
	if redraw:
		apply_theme()
		navigate("settings")

func archive_filter(channel: String) -> void:
	_archive_channel = channel
	archived_id = ""
	navigate("archive")

func archive_channel() -> String:
	return _archive_channel

func show_reference(id: String) -> void:
	if id.is_empty():
		return
	archived_id = id
	_archive_channel = "all"
	navigate("archive")

func _showcase(scene: String) -> bool:
	var scenes := {
		"overview": "overview", "books": "finance", "roadmap": "roadmap", "staff": "staff",
		"creators": "creators", "dossier": "crisis", "crisis": "crisis",
		"internet": "archive", "archive": "archive", "reckoning": "ending", "board-review": "overview",
	}
	if not scenes.has(scene):
		return false
	showcase = true
	if scene == "board-review":
		state = Campaign.new_campaign(83103, "producer", "standard", "board_review", "none", "full")
		draft = blank_draft()
		navigate("overview")
		return true
	var horizon: int = {"dossier": 1, "crisis": 1, "books": 11, "reckoning": 36}.get(scene, 7)
	state = Campaign.new_campaign(83103, "promoter", "standard", "main", "none", "full", 1)
	for i in range(horizon):
		if state.get("ending", "") != "":
			break
		var sample: Dictionary = Campaign.default_draft(state)
		if scene in ["books", "roadmap", "internet", "archive"] and i == 0:
			sample["promise"] = "ecology"
			sample["marketing"] = "update"
		if scene == "books" and i >= 2 and int(state.cash) > 35000:
			sample["marketing"] = "spectacle"
			sample["staffing"] = "hire" if i == 3 else "retain"
		if scene in ["roadmap", "internet", "archive"] and i in [3, 4, 5, 6]:
			sample["feature"] = ""
			if i >= 5:
				sample["marketing"] = "update"
				sample["creator"] = "trace"
		if scene == "reckoning" and state.phase not in ["early_access", "live"] and Studio.core_progress(state.features) >= 20:
			sample["release"] = "alpha"
		var result: Dictionary = Campaign.resolve_month(state, sample)
		if not result.get("ok", false):
			push_error("Showcase fixture could not settle month %d: %s" % [state.month, result["error"]])
			break
		state = result["state"]
		if scene == "books" and i >= 5 and state.ledger.expense > state.ledger.income:
			break
	draft = blank_draft()
	if scene == "internet":
		archived_id = "promise-ecology"
	navigate(scenes[scene])
	return true

func _capture() -> void:
	if not gallery_capture.is_absolute_path() or not gallery_capture.ends_with(".png"):
		push_error("Capture path must be an absolute .png path.")
		get_tree().quit(2)
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.25).timeout
	var image := get_viewport().get_texture().get_image()
	var status := image.save_png(gallery_capture)
	if status != OK:
		push_error("Could not save screenshot (%s)." % error_string(status))
	request_quit(0 if status == OK else 2)
