extends RefCounted

const INK := Color("#101317")
const SIDEBAR := Color("#191d23")
const PANEL := Color("#22282e")
const RULE := Color("#444b53")
const WHITE := Color("#f7f3e8")
const MUTED := Color("#c2cbd0")
const DISABLED_TEXT := Color("#9da7b0")
const LIME := Color("#deed91")
const PAPER := Color("#e7dfca")
const PAPER_RULE := Color("#aba58f")
const PAPER_MUTED := Color("#414739")
const ORANGE := Color("#ff977e")
const DARK_RED := Color("#8e352e")

static func font(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	return ThemeDB.fallback_font

static func text_face(base_font: Font, weight: int) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = base_font
	# Godot applies the variation to the renderer using the numeric OpenType tag.
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	face.variation_opentype = {tag: weight}
	return face

static func panel(fill: Color, border: Color, pad: int = 0, accent: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.border_width_left = 3 if accent else 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad
	style.content_margin_bottom = pad
	return style

static func focus() -> StyleBoxFlat:
	var style := panel(Color.TRANSPARENT, LIME)
	style.draw_center = false
	style.set_border_width_all(2)
	return style

static func build(scale: float) -> Theme:
	var result := Theme.new()
	var source := font("res://assets/fonts/SourceSans3.ttf")
	var controls := text_face(source, 600)
	result.default_font = text_face(source, 500)
	result.default_font_size = roundi(16 * scale)
	result.set_constant("separation", "VBoxContainer", roundi(8 * scale))
	result.set_constant("separation", "HBoxContainer", roundi(10 * scale))
	result.set_color("font_color", "Label", WHITE)
	for kind in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		result.set_font("font", kind, controls)
		result.set_color("font_color", kind, WHITE)
		result.set_color("font_hover_color", kind, WHITE)
		result.set_color("font_pressed_color", kind, LIME)
		result.set_color("font_focus_color", kind, WHITE)
		result.set_color("font_disabled_color", kind, DISABLED_TEXT)
		result.set_stylebox("normal", kind, panel(PANEL, RULE, 9))
		result.set_stylebox("hover", kind, panel(Color("#303940"), PAPER_RULE, 9))
		result.set_stylebox("pressed", kind, panel(SIDEBAR, LIME, 9))
		result.set_stylebox("disabled", kind, panel(INK, RULE, 9))
		result.set_stylebox("focus", kind, focus())
	result.set_color("font_color", "LineEdit", WHITE)
	result.set_color("font_placeholder_color", "LineEdit", MUTED)
	result.set_stylebox("normal", "LineEdit", panel(INK, RULE, 9))
	result.set_stylebox("focus", "LineEdit", focus())
	result.set_stylebox("panel", "PopupMenu", panel(SIDEBAR, RULE, 5))
	result.set_stylebox("hover", "PopupMenu", panel(PANEL, LIME, 5))
	result.set_font("font", "PopupMenu", controls)
	result.set_color("font_color", "PopupMenu", WHITE)
	result.set_color("font_hover_color", "PopupMenu", LIME)
	result.set_color("font_disabled_color", "PopupMenu", DISABLED_TEXT)
	result.set_constant("v_separation", "PopupMenu", 9)
	result.set_stylebox("panel", "TooltipPanel", panel(SIDEBAR, PAPER_RULE, 9))
	result.set_color("font_color", "TooltipLabel", WHITE)
	result.set_stylebox("background", "ProgressBar", panel(INK, RULE))
	result.set_stylebox("fill", "ProgressBar", panel(LIME, LIME))
	result.set_stylebox("scroll", "VScrollBar", panel(INK, RULE))
	result.set_stylebox("grabber", "VScrollBar", panel(RULE, RULE))
	result.set_stylebox("grabber_highlight", "VScrollBar", panel(PAPER_RULE, PAPER_RULE))
	result.set_stylebox("grabber_pressed", "VScrollBar", panel(LIME, LIME))
	result.set_stylebox("panel", "PopupPanel", panel(PANEL, RULE, 14))
	return result
