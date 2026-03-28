extends Node

class_name AppStateNode

signal session_mode_changed(mode)
signal player_profile_changed(profile)
signal connection_state_changed(state)
signal lobby_state_changed(lobby_state)
signal match_state_changed(match_state)
signal screen_requested(screen_name)
signal status_message_emitted(message)

const MODE_CLIENT := "client"
const MODE_HEADLESS_SERVER := "headless_server"
const MODE_HEADLESS_CLIENT := "headless_client"

var session_mode: String = MODE_CLIENT
var player_profile := {
	"display_name": "Player",
	"is_bot": false,
}
var connection_state := {
	"status": "offline",
	"details": {},
}
var current_lobby: Dictionary = {}
var current_match: Dictionary = {}
var last_results: Dictionary = {}
var launch_options: Dictionary = {}
var active_screen: String = "main_menu"


func configure_mode(mode_name: String, options: Dictionary = {}) -> void:
	session_mode = mode_name
	launch_options = options.duplicate(true)
	session_mode_changed.emit(session_mode)


func set_player_name(display_name: String) -> void:
	var cleaned_name := display_name.strip_edges()
	if cleaned_name.is_empty():
		cleaned_name = "Player"
	player_profile["display_name"] = cleaned_name
	player_profile_changed.emit(player_profile.duplicate(true))


func set_connection_state(status: String, details: Dictionary = {}) -> void:
	connection_state = {
		"status": status,
		"details": details.duplicate(true),
	}
	connection_state_changed.emit(connection_state.duplicate(true))


func set_lobby_state(lobby_state: Dictionary) -> void:
	current_lobby = lobby_state.duplicate(true)
	lobby_state_changed.emit(current_lobby.duplicate(true))
	if session_mode == MODE_CLIENT and not current_lobby.is_empty():
		request_screen("lobby")


func set_match_state(match_state: Dictionary) -> void:
	current_match = match_state.duplicate(true)
	var phase := String(current_match.get("phase", "menu"))
	if phase == "finished":
		last_results = current_match.duplicate(true)
	match_state_changed.emit(current_match.duplicate(true))
	_route_screen_from_phase(phase)


func request_screen(screen_name: String) -> void:
	active_screen = screen_name
	screen_requested.emit(screen_name)


func reset_session_state() -> void:
	current_lobby = {}
	current_match = {}
	last_results = {}
	set_connection_state("offline")
	request_screen("main_menu")


func push_status_message(message: String) -> void:
	status_message_emitted.emit(message)
	print("[FokkerLeague] %s" % message)


func _route_screen_from_phase(phase: String) -> void:
	if session_mode != MODE_CLIENT:
		return

	match phase:
		"lobby":
			request_screen("lobby")
		"round_active", "round_results":
			request_screen("match")
		"finished":
			request_screen("results")
		_:
			request_screen("main_menu")
