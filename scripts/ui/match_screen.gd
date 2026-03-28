extends Control

const DraggableLetterTileScene := preload("res://scripts/ui/draggable_letter_tile.gd")
const LetterBoardSlotScene := preload("res://scripts/ui/letter_board_slot.gd")

@onready var _title_label: Label = %TitleLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _status_label: Label = %StatusLabel
@onready var _summary_label: Label = %SummaryLabel
@onready var _letters_flow: HFlowContainer = %LettersFlow
@onready var _body_grid: GridContainer = %BodyGrid
@onready var _board_grid: GridContainer = %BoardGrid
@onready var _board_words_label: Label = %BoardWordsLabel
@onready var _board_hint_label: Label = %BoardHintLabel
@onready var _apply_board_button: Button = %ApplyBoardButton
@onready var _clear_board_button: Button = %ClearBoardButton
@onready var _standings_list: VBoxContainer = %StandingsList
@onready var _summary_list: VBoxContainer = %SummaryList
@onready var _submission_hint_label: Label = %SubmissionHintLabel
@onready var _submission_edit: TextEdit = %SubmissionEdit
@onready var _submit_button: Button = %SubmitButton

var _board_slot_count: int = 15
var _board_columns: int = 5
var _board_assignments: Array = []
var _current_letters: Array = []
var _last_round_signature: String = ""


func _ready() -> void:
	_reset_board_state()
	_apply_visual_styles()
	AppState.match_state_changed.connect(_refresh)
	_submit_button.pressed.connect(_on_submit_pressed)
	_apply_board_button.pressed.connect(_on_apply_board_pressed)
	_clear_board_button.pressed.connect(_on_clear_board_pressed)
	set_process(true)
	_refresh(AppState.current_match)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_responsive_layout()


func _process(_delta: float) -> void:
	if AppState.current_match.is_empty():
		return
	if String(AppState.current_match.get("phase", "")) != "round_active":
		return

	var seconds_left: int = int(AppState.current_match.get("round_ends_at", 0)) - int(Time.get_unix_time_from_system())
	_timer_label.text = "Clock: %02d" % max(seconds_left, 0)


func _refresh(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return

	var phase: String = String(snapshot.get("phase", ""))
	var round_number: int = int(snapshot.get("round_index", -1)) + 1
	var total_rounds: int = int(snapshot.get("config", {}).get("round_count", 5))
	var game_mode: String = String(snapshot.get("config", {}).get("game_mode", "classic")).capitalize()
	var language: String = String(snapshot.get("config", {}).get("language", "english")).capitalize()
	var local_peer_id: int = NetworkManager.get_local_peer_id()
	var already_submitted: bool = snapshot.get("submissions", {}).has(local_peer_id)
	var local_words: Array = snapshot.get("submissions", {}).get(local_peer_id, [])
	var letters: Array = snapshot.get("letters", [])
	var round_signature := "%s|%s" % [snapshot.get("round_index", -1), "".join(letters)]

	if round_signature != _last_round_signature:
		_last_round_signature = round_signature
		_current_letters = letters.duplicate()
		_reset_board_state()
	_rebuild_board_grid()
	_update_responsive_layout()

	_title_label.text = "%s League | %s | Round %d / %d" % [game_mode, language, max(round_number, 1), total_rounds]
	_status_label.text = _build_phase_status(phase, already_submitted, local_words)
	_summary_label.text = _build_summary(snapshot)
	_submission_hint_label.text = _build_submission_hint(snapshot, already_submitted, local_words)
	_board_hint_label.text = _build_board_hint(phase, already_submitted)
	_rebuild_letter_rack(letters, phase)
	_rebuild_standings(snapshot)
	_rebuild_summary_cards(snapshot)
	_update_board_words_label()

	if phase == "round_active":
		var seconds_left: int = int(snapshot.get("round_ends_at", 0)) - int(Time.get_unix_time_from_system())
		_timer_label.text = "Clock: %02d" % max(seconds_left, 0)
	else:
		_timer_label.text = "Clock: Results"

	_submission_edit.editable = phase == "round_active" and not already_submitted
	_submit_button.disabled = phase != "round_active" or already_submitted
	_apply_board_button.disabled = phase != "round_active" or _extract_board_words().is_empty()
	_clear_board_button.disabled = _is_board_empty()
	if already_submitted and phase == "round_active":
		_submit_button.text = "Submission Locked"
	else:
		_submit_button.text = "Lock In Submission"


func _on_submit_pressed() -> void:
	var raw_text := _submission_edit.text.replace(",", " ").replace("\n", " ")
	var parts := raw_text.split(" ", false)
	if parts.is_empty():
		return
	NetworkManager.request_submit_words(parts)


func _on_apply_board_pressed() -> void:
	var board_words := _extract_board_words()
	if board_words.is_empty():
		return
	_submission_edit.text = "\n".join(board_words)
	_submission_hint_label.text = "Copied board words into the submission box."


func _on_clear_board_pressed() -> void:
	_reset_board_state()
	_rebuild_board_grid()
	_rebuild_letter_rack(_current_letters, String(AppState.current_match.get("phase", "")))
	_update_board_words_label()


func _build_summary(snapshot: Dictionary) -> String:
	var phase: String = String(snapshot.get("phase", ""))
	if phase == "round_active":
		var local_peer_id: int = NetworkManager.get_local_peer_id()
		var my_words: Array = snapshot.get("submissions", {}).get(local_peer_id, [])
		if my_words.is_empty():
			return "Draft up to %d words from the active rack." % int(snapshot.get("config", {}).get("max_words_per_submission", 5))
		return "Your submitted words: %s" % ", ".join(my_words)

	var last_round: Dictionary = snapshot.get("last_round_summary", {})
	if last_round.is_empty():
		return "Waiting for round summary..."

	var summary_lines: Array = []
	var duplicate_words: String = ", ".join(last_round.get("duplicate_words", []))
	if duplicate_words.is_empty():
		duplicate_words = "-"
	summary_lines.append("Duplicate words: %s" % duplicate_words)
	for player in snapshot.get("players", []):
		var valid_words: String = ", ".join(player.get("last_valid_words", []))
		if valid_words.is_empty():
			valid_words = "-"
		summary_lines.append("%s scored %s with %s" % [player.get("display_name", "Player"), _format_signed_value(int(player.get("last_score_delta", 0))), valid_words])
	return "\n".join(summary_lines)


func _format_signed_value(value: int) -> String:
	if value > 0:
		return "+%d" % value
	return str(value)


func _apply_visual_styles() -> void:
	UiStyle.style_label(_title_label, UiStyle.TEXT_PRIMARY, 24)
	UiStyle.style_label(_timer_label, UiStyle.TEXT_ACCENT, 18)
	UiStyle.style_label(_status_label, UiStyle.TEXT_MUTED, 16)
	UiStyle.style_label(_summary_label, UiStyle.TEXT_MUTED, 15)
	UiStyle.style_label(_submission_hint_label, UiStyle.TEXT_MUTED, 15)
	UiStyle.style_label(_board_hint_label, UiStyle.TEXT_MUTED, 15)
	UiStyle.style_label(_board_words_label, UiStyle.TEXT_ACCENT, 15)

	UiStyle.style_panel(%HeaderPanel, UiStyle.BG_PANEL, UiStyle.BG_ACCENT)
	UiStyle.style_panel(%RackPanel, UiStyle.BG_PANEL_ALT, UiStyle.BG_ACCENT)
	UiStyle.style_panel(%StandingsPanel, UiStyle.BG_PANEL, UiStyle.BG_MUTED)
	UiStyle.style_panel(%BoardPanel, UiStyle.BG_PANEL_ALT, UiStyle.BG_ACCENT)
	UiStyle.style_panel(%SubmissionPanel, UiStyle.BG_PANEL_ALT, UiStyle.BG_ACCENT)
	UiStyle.style_panel(%SummaryPanel, UiStyle.BG_PANEL, UiStyle.BG_MUTED)
	UiStyle.style_button(_submit_button, UiStyle.BG_ACCENT)
	UiStyle.style_button(_apply_board_button, UiStyle.BG_SUCCESS)
	UiStyle.style_button(_clear_board_button, UiStyle.BG_WARNING)
	UiStyle.style_input(_submission_edit)


func _build_phase_status(phase: String, already_submitted: bool, local_words: Array) -> String:
	match phase:
		"round_active":
			if already_submitted:
				return "Submission received: %s" % ", ".join(local_words)
			return "Active round. Build words from the rack before the timer expires."
		"round_results":
			return "Round resolved. Review scoring, duplicates, and the updated table."
		"finished":
			return "League complete. Final standings are ready."
		_:
			return "Waiting for the next round."


func _build_submission_hint(snapshot: Dictionary, already_submitted: bool, local_words: Array) -> String:
	var max_words: int = int(snapshot.get("config", {}).get("max_words_per_submission", 5))
	if already_submitted:
		return "Locked submission: %s" % ", ".join(local_words)
	return "Enter up to %d words. Separate entries with spaces, commas, or new lines." % max_words


func _build_board_hint(phase: String, already_submitted: bool) -> String:
	if phase != "round_active":
		return "The build board resets each round and is only active during live play."
	if already_submitted:
		return "Your submission is locked, but you can still inspect the board layout."
	return "Drag letters from the bank to the board. Build row words, then copy them into the entry box."


func _rebuild_letter_rack(letters: Array, phase: String) -> void:
	UiStyle.clear_children(_letters_flow)
	if letters.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Letters appear here when the round begins."
		UiStyle.style_label(empty_label, UiStyle.TEXT_MUTED, 16)
		_letters_flow.add_child(empty_label)
		return

	for index in range(letters.size()):
		if _board_assignments.has(index):
			continue
		var border_color := UiStyle.BG_ACCENT if phase == "round_active" else UiStyle.BG_MUTED
		var tile := DraggableLetterTileScene.new()
		tile.configure(String(letters[index]), index, -1, "rack", UiStyle.BG_PANEL, border_color)
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		_letters_flow.add_child(tile)


func _rebuild_standings(snapshot: Dictionary) -> void:
	UiStyle.clear_children(_standings_list)
	var scoreboard: Array = MatchStateStore.get_sorted_scoreboard(snapshot.get("players", []))
	for index in range(scoreboard.size()):
		var player: Dictionary = scoreboard[index]
		var panel := PanelContainer.new()
		UiStyle.style_panel(panel, UiStyle.BG_PANEL_ALT, UiStyle.BG_MUTED, 1, 16)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		panel.add_child(row)

		var rank_label := Label.new()
		rank_label.text = "#%d" % (index + 1)
		UiStyle.style_label(rank_label, UiStyle.TEXT_ACCENT, 16)
		row.add_child(rank_label)

		var name_label := Label.new()
		var badges := ""
		if bool(player.get("is_host", false)):
			badges += " [host]"
		if bool(player.get("is_bot", false)):
			badges += " [bot]"
		name_label.text = "%s%s" % [player.get("display_name", "Player"), badges]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_label(name_label, UiStyle.TEXT_PRIMARY, 16)
		row.add_child(name_label)

		var score_label := Label.new()
		score_label.text = "%d pts  %s" % [int(player.get("score", 0)), _format_signed_value(int(player.get("last_score_delta", 0)))]
		UiStyle.style_label(score_label, UiStyle.TEXT_MUTED, 15)
		row.add_child(score_label)

		_standings_list.add_child(panel)


func _rebuild_summary_cards(snapshot: Dictionary) -> void:
	UiStyle.clear_children(_summary_list)
	var phase: String = String(snapshot.get("phase", ""))
	if phase == "round_active":
		_add_info_card(_summary_list, "Live Round", "No scores yet. Use the rack to assemble your best entry set.", UiStyle.BG_PANEL_ALT)
		return

	var last_round: Dictionary = snapshot.get("last_round_summary", {})
	if last_round.is_empty():
		_add_info_card(_summary_list, "Waiting", "Round results will appear here after scoring resolves.", UiStyle.BG_PANEL_ALT)
		return

	var duplicate_words_text: String = ", ".join(last_round.get("duplicate_words", []))
	if duplicate_words_text.is_empty():
		duplicate_words_text = "No duplicate clashes."
	_add_info_card(_summary_list, "Duplicate Check", duplicate_words_text, UiStyle.BG_PANEL_ALT)

	for player in snapshot.get("players", []):
		var valid_words_text: String = ", ".join(player.get("last_valid_words", []))
		if valid_words_text.is_empty():
			valid_words_text = "No scoring words."
		var rejected_entries: Array = player.get("last_rejected_words", [])
		var rejected_count: int = rejected_entries.size()
		var body := "%s\nScore change: %s" % [valid_words_text, _format_signed_value(int(player.get("last_score_delta", 0)))]
		if rejected_count > 0:
			body += "\nRejected: %d" % rejected_count
		_add_info_card(_summary_list, String(player.get("display_name", "Player")), body, UiStyle.BG_PANEL_ALT)


func _add_info_card(container: VBoxContainer, title: String, body: String, background: Color) -> void:
	var panel := PanelContainer.new()
	UiStyle.style_panel(panel, background, UiStyle.BG_MUTED, 1, 16)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var title_label := Label.new()
	title_label.text = title
	UiStyle.style_label(title_label, UiStyle.TEXT_PRIMARY, 16)
	box.add_child(title_label)

	var body_label := Label.new()
	body_label.text = body
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style_label(body_label, UiStyle.TEXT_MUTED, 14)
	box.add_child(body_label)

	container.add_child(panel)


func _rebuild_board_grid() -> void:
	UiStyle.clear_children(_board_grid)
	_board_grid.columns = _board_columns
	for slot_index in range(_board_slot_count):
		var slot := LetterBoardSlotScene.new()
		slot.custom_minimum_size = Vector2(72, 72)
		slot.configure(slot_index, self, str(slot_index + 1))
		if int(_board_assignments[slot_index]) != -1 and int(_board_assignments[slot_index]) < _current_letters.size():
			var rack_index := int(_board_assignments[slot_index])
			var tile := DraggableLetterTileScene.new()
			tile.configure(String(_current_letters[rack_index]), rack_index, slot_index, "board", UiStyle.BG_PANEL_ALT, UiStyle.BG_ACCENT)
			slot.set_filled(tile)
		_board_grid.add_child(slot)


func _reset_board_state() -> void:
	_board_assignments.clear()
	for _i in range(_board_slot_count):
		_board_assignments.append(-1)


func _update_board_words_label() -> void:
	var words := _extract_board_words()
	if words.is_empty():
		_board_words_label.text = "Board words: -"
	else:
		_board_words_label.text = "Board words: %s" % " | ".join(words)


func _extract_board_words() -> Array:
	var words: Array = []
	var rows := int(ceil(float(_board_slot_count) / float(_board_columns)))
	for row in range(rows):
		var current_word := ""
		for column in range(_board_columns):
			var slot_index := (row * _board_columns) + column
			if slot_index >= _board_assignments.size():
				continue
			var rack_index := int(_board_assignments[slot_index])
			if rack_index == -1:
				if current_word.length() >= 2:
					words.append(current_word)
				current_word = ""
				continue
			current_word += String(_current_letters[rack_index])
		if current_word.length() >= 2:
			words.append(current_word)
	return words


func _is_board_empty() -> bool:
	for assignment in _board_assignments:
		if int(assignment) != -1:
			return false
	return true


func can_drop_letter_to_slot(slot_index: int, data: Variant) -> bool:
	if String(AppState.current_match.get("phase", "")) != "round_active":
		return false
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if slot_index < 0 or slot_index >= _board_assignments.size():
		return false
	var source_board_index := int(data.get("board_index", -1))
	if source_board_index == slot_index:
		return true
	return int(_board_assignments[slot_index]) == -1


func handle_letter_drop_to_slot(slot_index: int, data: Variant) -> void:
	if not can_drop_letter_to_slot(slot_index, data):
		return

	var source_kind := String(data.get("source_kind", "rack"))
	var rack_index := int(data.get("rack_index", -1))
	var source_board_index := int(data.get("board_index", -1))
	if rack_index < 0 or rack_index >= _current_letters.size():
		return

	if source_kind == "board" and source_board_index >= 0 and source_board_index < _board_assignments.size():
		_board_assignments[source_board_index] = -1

	_board_assignments[slot_index] = rack_index
	_rebuild_board_grid()
	_rebuild_letter_rack(_current_letters, String(AppState.current_match.get("phase", "")))
	_update_board_words_label()
	_apply_board_button.disabled = _extract_board_words().is_empty()
	_clear_board_button.disabled = _is_board_empty()


func _update_responsive_layout() -> void:
	if _body_grid == null or _board_grid == null:
		return

	var width := size.x
	if width < 900.0:
		_body_grid.columns = 1
		_board_columns = 3
	elif width < 1320.0:
		_body_grid.columns = 2
		_board_columns = 4
	else:
		_body_grid.columns = 3
		_board_columns = 5
	_board_grid.columns = _board_columns
	%StandingsPanel.custom_minimum_size = Vector2(240, 0) if _body_grid.columns == 1 else Vector2(280, 0)
	%SummaryPanel.custom_minimum_size = Vector2(240, 0) if _body_grid.columns == 1 else Vector2(280, 0)
