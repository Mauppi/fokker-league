extends PanelContainer

class_name LetterBoardSlot

var slot_index: int = -1
var owner_screen: Control
var placeholder_text: String = ""


func configure(board_slot_index: int, screen: Control, placeholder: String) -> void:
	slot_index = board_slot_index
	owner_screen = screen
	placeholder_text = placeholder
	mouse_default_cursor_shape = Control.CURSOR_CAN_DROP
	_refresh_empty_visual()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if owner_screen == null:
		return false
	return owner_screen.call("can_drop_letter_to_slot", slot_index, data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if owner_screen == null:
		return
	owner_screen.call("handle_letter_drop_to_slot", slot_index, data)


func set_filled(tile: Control) -> void:
	UiStyle.clear_children(self)
	UiStyle.style_panel(self, UiStyle.BG_PANEL_ALT, UiStyle.BG_ACCENT, 2, 16)
	add_child(tile)


func _refresh_empty_visual() -> void:
	UiStyle.clear_children(self)
	UiStyle.style_panel(self, UiStyle.BG_PANEL, UiStyle.BG_MUTED, 1, 16)
	var label := Label.new()
	label.text = placeholder_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiStyle.style_label(label, UiStyle.TEXT_MUTED, 18)
	add_child(label)
