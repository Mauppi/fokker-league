extends Node

class_name HeadlessClientRunner

var _submitted_round_index: int = -1


func _ready() -> void:
	AppState.match_state_changed.connect(_on_match_state_changed)
	AppState.lobby_state_changed.connect(_on_lobby_state_changed)

	var options: Dictionary = ConfigService.get_cli_options()
	var address: String = String(options.get("connect", "127.0.0.1"))
	var port: int = int(options.get("port", 7000))
	var player_name: String = String(options.get("player_name", "BotClient"))
	var join_result: int = NetworkManager.join_session(address, port, player_name)
	if join_result != OK:
		AppState.push_status_message("Headless client failed to connect.")


func _on_lobby_state_changed(lobby_state: Dictionary) -> void:
	if AppState.session_mode != AppState.MODE_HEADLESS_CLIENT:
		return

	var local_peer_id: int = NetworkManager.get_local_peer_id()
	for player in lobby_state.get("players", []):
		if int(player.get("peer_id", -1)) != local_peer_id:
			continue
		if not bool(player.get("ready", false)):
			NetworkManager.request_player_ready(true)
		return


func _on_match_state_changed(match_state: Dictionary) -> void:
	if AppState.session_mode != AppState.MODE_HEADLESS_CLIENT:
		return

	var phase: String = String(match_state.get("phase", ""))
	if phase != "round_active":
		return

	var round_index: int = int(match_state.get("round_index", -1))
	if round_index == _submitted_round_index:
		return

	_submitted_round_index = round_index
	var config: Dictionary = match_state.get("config", {})
	var letters: Array = match_state.get("letters", [])
	var max_words: int = int(config.get("max_words_per_submission", 5))
	var min_word_length: int = int(config.get("min_word_length", 3))
	var best_words: Array = DictionaryService.get_best_words_for_letters(letters, max_words, min_word_length)
	if best_words.is_empty():
		best_words = ["PASS"]
	NetworkManager.request_submit_words(best_words)
