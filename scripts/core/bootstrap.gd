extends Control

@onready var _screen_router: ScreenRouter = $ScreenRouter
@onready var _overlay_panel: PanelContainer = %OverlayPanel
@onready var _app_title_label: Label = %AppTitleLabel
@onready var _app_subtitle_label: Label = %AppSubtitleLabel
@onready var _session_status_label: Label = %SessionStatusLabel

var _headless_client_runner: Node


func _ready() -> void:
	_apply_overlay_styles()
	AppState.session_mode_changed.connect(_update_overlay_status)
	AppState.connection_state_changed.connect(_update_overlay_status_from_connection)
	var options: Dictionary = ConfigService.get_cli_options()
	var requested_mode: String = String(options.get("mode", ""))
	var is_headless_runtime := DisplayServer.get_name() == "headless"

	if requested_mode == AppState.MODE_HEADLESS_CLIENT:
		_start_headless_client(options)
		return

	if requested_mode == AppState.MODE_HEADLESS_SERVER or is_headless_runtime:
		_start_headless_server(options)
		return

	AppState.configure_mode(AppState.MODE_CLIENT, options)
	AppState.set_player_name(String(options.get("player_name", "Player")))
	AppState.request_screen("main_menu")
	_update_overlay_status(AppState.session_mode)


func _start_headless_server(options: Dictionary) -> void:
	AppState.configure_mode(AppState.MODE_HEADLESS_SERVER, options)
	var host_name: String = String(options.get("player_name", "ServerHost"))
	AppState.set_player_name(host_name)
	var runtime_config: Dictionary = ConfigService.get_runtime_preset()
	var error: int = NetworkManager.host_session(runtime_config, host_name, true)
	if error != OK:
		AppState.push_status_message("Dedicated server failed to start.")
		return

	var bot_count: int = int(options.get("bot_count", 0))
	if bot_count > 0:
		MatchService.add_local_bot_players(bot_count)

	if bool(options.get("auto_start", false)):
		MatchService.set_player_ready(1, true)
		MatchService.request_match_start(1)


func _start_headless_client(options: Dictionary) -> void:
	AppState.configure_mode(AppState.MODE_HEADLESS_CLIENT, options)
	AppState.set_player_name(String(options.get("player_name", "BotClient")))
	_headless_client_runner = load("res://scripts/services/headless_client_runner.gd").new()
	add_child(_headless_client_runner)


func _apply_overlay_styles() -> void:
	_overlay_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style_panel(_overlay_panel, UiStyle.BG_PANEL, UiStyle.BG_ACCENT, 2, 18)
	UiStyle.style_label(_app_title_label, UiStyle.TEXT_PRIMARY, 24)
	UiStyle.style_label(_app_subtitle_label, UiStyle.TEXT_MUTED, 14)
	UiStyle.style_label(_session_status_label, UiStyle.TEXT_ACCENT, 15)


func _update_overlay_status(mode_name: String) -> void:
	match mode_name:
		AppState.MODE_HEADLESS_SERVER:
			_session_status_label.text = "Dedicated server mode"
		AppState.MODE_HEADLESS_CLIENT:
			_session_status_label.text = "Headless client mode"
		_:
			_session_status_label.text = "Client mode"


func _update_overlay_status_from_connection(connection_state: Dictionary) -> void:
	var details: Dictionary = connection_state.get("details", {})
	var status_text := String(connection_state.get("status", "offline")).capitalize()
	var detail_text := String(details.get("message", ""))
	if not detail_text.is_empty():
		_session_status_label.text = "%s | %s" % [status_text, detail_text]
		return
	if details.has("port"):
		_session_status_label.text = "%s | Port %d" % [status_text, int(details.get("port", 7000))]
