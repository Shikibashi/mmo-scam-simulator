extends Control

signal point_selected(index: int)

const DeskSkin = preload("res://ui/desktop_theme.gd")

var points: Array = []
var selected := 0:
	set(value):
		selected = clampi(value, 0, maxi(0, points.size() - 1))
		queue_redraw()

func _ready() -> void:
	custom_minimum_size.y = 170
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	accessibility_name = "Cash history chart"
	accessibility_description = "Use the Left and Right keys to inspect monthly results."
	tooltip_text = "Select a month with the pointer or the Left and Right keys."

func _plot_rect() -> Rect2:
	return Rect2(64, 12, size.x - 82, size.y - 43)

func _gui_input(event: InputEvent) -> void:
	if points.is_empty():
		return
	var plot := _plot_rect()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if plot.size.x > 0:
			var fraction: float = (event.position.x - plot.position.x) / plot.size.x
			selected = roundi(fraction * (points.size() - 1))
			point_selected.emit(selected)
			grab_focus()
			accept_event()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END]:
		match event.keycode:
			KEY_LEFT: selected -= 1
			KEY_RIGHT: selected += 1
			KEY_HOME: selected = 0
			KEY_END: selected = points.size() - 1
		point_selected.emit(selected)
		accept_event()

func _draw() -> void:
	var plot := _plot_rect()
	if plot.size.x <= 0 or plot.size.y <= 0:
		return
	var cash: Array[int] = []
	for item in points:
		cash.append(int(item.get("cash", 0)))
	if cash.is_empty():
		return
	var low := mini(0, int(cash.min()))
	var high := maxi(5000, int(cash.max()))
	var step := float(high - low) / 4.0
	var chart_font := DeskSkin.font("res://assets/fonts/JetBrainsMono-Regular.otf")
	for tick in range(5):
		var y := plot.end.y - plot.size.y * tick / 4.0
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), DeskSkin.RULE, 1.0)
		var label := "$%.1fk" % ((low + tick * step) / 1000.0)
		draw_string(chart_font, Vector2(5, y + 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DeskSkin.MUTED)
	var line := PackedVector2Array()
	for i in range(cash.size()):
		var fraction := float(i) / maxf(1.0, cash.size() - 1.0)
		line.append(Vector2(
			plot.position.x + plot.size.x * fraction,
			plot.end.y - (cash[i] - low) * plot.size.y / float(high - low)
		))
	if line.size() > 1:
		for i in range(line.size() - 1):
			var left := line[i]
			var right := line[i + 1]
			if left.y < plot.end.y or right.y < plot.end.y:
				var fill := PackedVector2Array([left, right])
				if right.y < plot.end.y:
					fill.append(Vector2(right.x, plot.end.y))
				if left.y < plot.end.y:
					fill.append(Vector2(left.x, plot.end.y))
				draw_colored_polygon(fill, Color(DeskSkin.LIME, 0.12))
		draw_polyline(line, DeskSkin.LIME, 2.0, true)
	var highlight := line[selected]
	draw_line(Vector2(highlight.x, plot.position.y), Vector2(highlight.x, plot.end.y), DeskSkin.PAPER_RULE, 1.0)
	draw_circle(highlight, 5.0, DeskSkin.LIME)
	if has_focus():
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), DeskSkin.LIME, false, 2.0)
	var first := "M%02d" % int(points[0].get("month", 0))
	var last := "M%02d" % int(points[-1].get("month", 0))
	draw_string(chart_font, Vector2(plot.position.x, plot.end.y + 19), first, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DeskSkin.MUTED)
	if first != last:
		draw_string(chart_font, Vector2(plot.end.x - 28, plot.end.y + 19), last, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DeskSkin.MUTED)
