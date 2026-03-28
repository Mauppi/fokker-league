extends RefCounted

class_name UiStyle

const BG_PRIMARY := Color("14182b")
const BG_PANEL := Color("1d2440")
const BG_PANEL_ALT := Color("253057")
const BG_ACCENT := Color("3d6cff")
const BG_SUCCESS := Color("1f8f62")
const BG_WARNING := Color("c17818")
const BG_MUTED := Color("2d375d")
const TEXT_PRIMARY := Color("f4f7ff")
const TEXT_MUTED := Color("b7c3e0")
const TEXT_ACCENT := Color("8fb1ff")


static func make_panel_style(background: Color, border: Color, border_width: int = 2, corner_radius: int = 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


static func style_panel(panel: Control, background: Color, border: Color = BG_ACCENT, border_width: int = 2, corner_radius: int = 18) -> void:
	panel.add_theme_stylebox_override("panel", make_panel_style(background, border, border_width, corner_radius))


static func style_button(button: Button, background: Color, text_color: Color = TEXT_PRIMARY) -> void:
	var normal := make_panel_style(background, background.lightened(0.12), 2, 14)
	var hover := make_panel_style(background.lightened(0.08), background.lightened(0.25), 2, 14)
	var pressed := make_panel_style(background.darkened(0.12), background.lightened(0.08), 2, 14)
	var disabled := make_panel_style(background.darkened(0.35), BG_MUTED, 1, 14)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_disabled_color", TEXT_MUTED)


static func style_input(control: Control) -> void:
	var normal := make_panel_style(BG_PANEL, BG_MUTED, 1, 14)
	var focus := make_panel_style(BG_PANEL_ALT, BG_ACCENT, 2, 14)
	control.add_theme_stylebox_override("normal", normal)
	control.add_theme_stylebox_override("focus", focus)
	if control.has_theme_stylebox("read_only"):
		control.add_theme_stylebox_override("read_only", normal)
	control.add_theme_color_override("font_color", TEXT_PRIMARY)
	control.add_theme_color_override("font_placeholder_color", TEXT_MUTED)
	control.add_theme_color_override("caret_color", TEXT_PRIMARY)


static func style_label(label: Label, color: Color = TEXT_PRIMARY, font_size: int = 16) -> void:
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)


static func clear_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()
