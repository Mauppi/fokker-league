extends Control

@onready var _body_row: HBoxContainer = %BodyRow
@onready var _scoreboard_panel: PanelContainer = %ScoreboardPanel
@onready var _history_panel: PanelContainer = %HistoryPanel
@onready var _winner_label: Label = %WinnerLabel
@onready var _scoreboard_list: VBoxContainer = %ScoreboardList
@onready var _history_list: VBoxContainer = %HistoryList


func _ready() -> void:
	_apply_visual_styles()
	AppState.match_state_changed.connect(_refresh)
	%ReturnButton.pressed.connect(_on_return_pressed)
	_refresh(AppState.current_match)
	_update_responsive_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_responsive_layout()


func _refresh(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return

	var scoreboard: Array = snapshot.get("scoreboard", MatchStateStore.get_sorted_scoreboard(snapshot.get("players", [])))
	var winner_lines: Array = []
	for player in scoreboard:
		if snapshot.get("winner_ids", []).has(int(player.get("peer_id", -1))):
			winner_lines.append(String(player.get("display_name", "Player")))
	_winner_label.text = "Winner: %s" % ", ".join(winner_lines)

	UiStyle.clear_children(_scoreboard_list)
	for index in range(scoreboard.size()):
		_scoreboard_list.add_child(_build_scoreboard_card(scoreboard[index], index, snapshot.get("winner_ids", [])))

	UiStyle.clear_children(_history_list)
	for entry in snapshot.get("round_history", []):
		_history_list.add_child(_build_history_card(entry))


func _on_return_pressed() -> void:
	NetworkManager.stop_session()


func _apply_visual_styles() -> void:
	UiStyle.style_label(_winner_label, UiStyle.TEXT_PRIMARY, 28)
	UiStyle.style_panel(%WinnerPanel, UiStyle.BG_PANEL, UiStyle.BG_SUCCESS)
	UiStyle.style_panel(%ScoreboardPanel, UiStyle.BG_PANEL_ALT, UiStyle.BG_MUTED)
	UiStyle.style_panel(%HistoryPanel, UiStyle.BG_PANEL, UiStyle.BG_MUTED)
	UiStyle.style_button(%ReturnButton, UiStyle.BG_ACCENT)


func _build_scoreboard_card(player: Dictionary, index: int, winner_ids: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	var is_winner := winner_ids.has(int(player.get("peer_id", -1)))
	var border_color := UiStyle.BG_SUCCESS if is_winner else UiStyle.BG_MUTED
	UiStyle.style_panel(panel, UiStyle.BG_PANEL, border_color, 1, 16)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var rank_label := Label.new()
	rank_label.text = "#%d" % (index + 1)
	UiStyle.style_label(rank_label, UiStyle.TEXT_ACCENT, 16)
	row.add_child(rank_label)

	var name_label := Label.new()
	name_label.text = String(player.get("display_name", "Player"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_label(name_label, UiStyle.TEXT_PRIMARY, 16)
	row.add_child(name_label)

	var score_label := Label.new()
	score_label.text = "%d pts" % int(player.get("score", 0))
	UiStyle.style_label(score_label, UiStyle.TEXT_MUTED, 15)
	row.add_child(score_label)

	return panel


func _build_history_card(entry: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	UiStyle.style_panel(panel, UiStyle.BG_PANEL_ALT, UiStyle.BG_MUTED, 1, 16)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var title_label := Label.new()
	title_label.text = "Round %d | %s" % [int(entry.get("round_number", 1)), "".join(entry.get("letters", []))]
	UiStyle.style_label(title_label, UiStyle.TEXT_PRIMARY, 15)
	box.add_child(title_label)

	var duplicate_words: String = ", ".join(entry.get("duplicate_words", []))
	if duplicate_words.is_empty():
		duplicate_words = "No duplicate words."
	var duplicate_label := Label.new()
	duplicate_label.text = duplicate_words
	duplicate_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style_label(duplicate_label, UiStyle.TEXT_MUTED, 14)
	box.add_child(duplicate_label)

	return panel


func _update_responsive_layout() -> void:
	if _body_row == null or _scoreboard_panel == null or _history_panel == null:
		return

	if size.x < 980.0:
		_body_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_scoreboard_panel.custom_minimum_size = Vector2(240, 0)
		_history_panel.custom_minimum_size = Vector2(240, 0)
	else:
		_body_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_scoreboard_panel.custom_minimum_size = Vector2(300, 0)
		_history_panel.custom_minimum_size = Vector2(280, 0)
