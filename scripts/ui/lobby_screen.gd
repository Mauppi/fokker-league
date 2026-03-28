extends Control

@onready var _server_label: Label = %ServerLabel
@onready var _lobby_hint_label: Label = %LobbyHintLabel
@onready var _body_row: HBoxContainer = %BodyRow
@onready var _players_panel: PanelContainer = %PlayersPanel
@onready var _events_panel: PanelContainer = %EventsPanel
@onready var _button_row: HBoxContainer = %ButtonRow
@onready var _players_list: VBoxContainer = %PlayersList
@onready var _messages_label: Label = %MessagesLabel
@onready var _ready_button: Button = %ReadyButton
@onready var _start_button: Button = %StartButton


func _ready() -> void:
	_apply_visual_styles()
	AppState.lobby_state_changed.connect(_refresh)
	AppState.match_state_changed.connect(_refresh)
	_ready_button.pressed.connect(_on_ready_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	%LeaveButton.pressed.connect(_on_leave_pressed)
	_refresh(AppState.current_match)
	_update_responsive_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_responsive_layout()


func _refresh(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		snapshot = AppState.current_lobby
	if snapshot.is_empty():
		return

	var players: Array = snapshot.get("players", [])
	var host_peer_id: int = int(snapshot.get("host_peer_id", 1))
	var local_peer_id: int = NetworkManager.get_local_peer_id()
	var local_player_ready := false
	var all_ready := true
	var config: Dictionary = snapshot.get("config", {})

	UiStyle.clear_children(_players_list)
	for player in players:
		var peer_id: int = int(player.get("peer_id", -1))
		var status := "waiting"
		if bool(player.get("ready", false)):
			status = "ready"
		if not bool(player.get("connected", true)) and not bool(player.get("is_bot", false)):
			status = "offline"
		_players_list.add_child(_build_player_card(player, peer_id == host_peer_id, status, peer_id == local_peer_id))
		if peer_id == local_peer_id:
			local_player_ready = bool(player.get("ready", false))
		if bool(player.get("connected", true)) and not bool(player.get("ready", false)):
			all_ready = false

	_server_label.text = "Lobby: %s | %s | %s/%s" % [
		snapshot.get("server_name", "Fokker League"),
		String(config.get("game_mode", "classic")).capitalize(),
		String(config.get("language", "english")).capitalize(),
		String(config.get("vocabulary", "basic")).capitalize(),
	]
	_lobby_hint_label.text = "Players ready: %d / %d | Round time: %ds | Rack size: %d" % [
		_count_ready_players(players),
		_count_connected_players(players),
		int(config.get("round_time_seconds", 60)),
		int(config.get("letters_per_round", 9)),
	]
	_messages_label.text = _format_messages(snapshot.get("messages", []))
	_ready_button.text = "Set Not Ready" if local_player_ready else "Set Ready"
	_start_button.visible = local_peer_id == host_peer_id
	_start_button.disabled = not all_ready


func _on_ready_pressed() -> void:
	var players: Array = AppState.current_match.get("players", [])
	var local_peer_id: int = NetworkManager.get_local_peer_id()
	for player in players:
		if int(player.get("peer_id", -1)) == local_peer_id:
			NetworkManager.request_player_ready(not bool(player.get("ready", false)))
			return


func _on_start_pressed() -> void:
	NetworkManager.request_match_start()


func _on_leave_pressed() -> void:
	NetworkManager.stop_session()


func _format_messages(messages: Array) -> String:
	if messages.is_empty():
		return "No lobby events yet."
	var lines: Array = []
	for message in messages:
		lines.append("%s" % message.get("text", ""))
	return "\n".join(lines)


func _apply_visual_styles() -> void:
	UiStyle.style_label(_server_label, UiStyle.TEXT_PRIMARY, 24)
	UiStyle.style_label(_lobby_hint_label, UiStyle.TEXT_MUTED, 15)
	UiStyle.style_label(_messages_label, UiStyle.TEXT_MUTED, 15)
	UiStyle.style_panel(%ServerPanel, UiStyle.BG_PANEL, UiStyle.BG_ACCENT)
	UiStyle.style_panel(%PlayersPanel, UiStyle.BG_PANEL_ALT, UiStyle.BG_MUTED)
	UiStyle.style_panel(%EventsPanel, UiStyle.BG_PANEL, UiStyle.BG_MUTED)
	UiStyle.style_button(_ready_button, UiStyle.BG_SUCCESS)
	UiStyle.style_button(_start_button, UiStyle.BG_ACCENT)
	UiStyle.style_button(%LeaveButton, UiStyle.BG_WARNING)


func _build_player_card(player: Dictionary, is_host: bool, status: String, is_local: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	var border_color := UiStyle.BG_ACCENT if is_local else UiStyle.BG_MUTED
	UiStyle.style_panel(panel, UiStyle.BG_PANEL, border_color, 1, 16)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var badge_label := Label.new()
	var badge_parts: Array[String] = []
	if is_host:
		badge_parts.append("HOST")
	if bool(player.get("is_bot", false)):
		badge_parts.append("BOT")
	if is_local:
		badge_parts.append("YOU")
	badge_label.text = " ".join(badge_parts)
	UiStyle.style_label(badge_label, UiStyle.TEXT_ACCENT, 14)
	row.add_child(badge_label)

	var name_label := Label.new()
	name_label.text = String(player.get("display_name", "Player"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_label(name_label, UiStyle.TEXT_PRIMARY, 16)
	row.add_child(name_label)

	var status_label := Label.new()
	status_label.text = status.capitalize()
	var status_color := UiStyle.TEXT_MUTED
	if status == "ready":
		status_color = Color("7ef0ba")
	elif status == "offline":
		status_color = Color("ff9f9f")
	UiStyle.style_label(status_label, status_color, 14)
	row.add_child(status_label)

	return panel


func _count_ready_players(players: Array) -> int:
	var ready_count := 0
	for player in players:
		if bool(player.get("connected", true)) and bool(player.get("ready", false)):
			ready_count += 1
	return ready_count


func _count_connected_players(players: Array) -> int:
	var connected_count := 0
	for player in players:
		if bool(player.get("connected", true)):
			connected_count += 1
	return connected_count


func _update_responsive_layout() -> void:
	if _body_row == null or _players_panel == null or _events_panel == null or _button_row == null:
		return

	if size.x < 980.0:
		_body_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_players_panel.custom_minimum_size = Vector2(240, 0)
		_events_panel.custom_minimum_size = Vector2(240, 0)
	else:
		_body_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_button_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_players_panel.custom_minimum_size = Vector2(300, 0)
		_events_panel.custom_minimum_size = Vector2(280, 0)
