extends PanelContainer

class_name DraggableLetterTile

var letter: String = ""
var rack_index: int = -1
var board_index: int = -1
var source_kind: String = "rack"
var background_color: Color = UiStyle.BG_PANEL
var border_color: Color = UiStyle.BG_ACCENT


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func configure(tile_letter: String, tile_rack_index: int, tile_board_index: int, tile_source_kind: String, background: Color, border: Color) -> void:
	letter = tile_letter
	rack_index = tile_rack_index
	board_index = tile_board_index
	source_kind = tile_source_kind
	background_color = background
	border_color = border

	UiStyle.style_panel(self, background_color, border_color, 2, 16)
	custom_minimum_size = Vector2(58, 72)

	UiStyle.clear_children(self)
	var label := Label.new()
	label.text = letter
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiStyle.style_label(label, UiStyle.TEXT_PRIMARY, 28)
	add_child(label)


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := PanelContainer.new()
	UiStyle.style_panel(preview, background_color, border_color, 2, 16)
	preview.custom_minimum_size = custom_minimum_size

	var label := Label.new()
	label.text = letter
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiStyle.style_label(label, UiStyle.TEXT_PRIMARY, 28)
	preview.add_child(label)

	set_drag_preview(preview)
	return {
		"letter": letter,
		"rack_index": rack_index,
		"board_index": board_index,
		"source_kind": source_kind,
	}
