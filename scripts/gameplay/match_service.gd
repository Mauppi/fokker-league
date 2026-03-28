extends Node

class_name MatchServiceNode

signal state_changed(snapshot)

var _rules_engine := RulesEngine.new()
var _authoritative_state: Dictionary = {}
var _round_timeout_token: int = 0
var _post_round_token: int = 0
var _next_bot_peer_id: int = -1


func reset_state() -> void:
	_authoritative_state = {}
	_round_timeout_token += 1
	_post_round_token += 1
	_next_bot_peer_id = -1


func create_hosted_lobby(host_name: String, config: Dictionary) -> void:
	reset_state()
	DictionaryService.configure_for_match(config)
	var host_player := MatchStateStore.create_player(1, host_name, true, false)
	_authoritative_state = MatchStateStore.create_match_state(config, host_player)
	_add_message(
		"%s opened %s (%s, %s/%s)." % [
			host_name,
			_authoritative_state.get("server_name", "Fokker League"),
			String(config.get("game_mode", "classic")).capitalize(),
			String(config.get("language", "english")).capitalize(),
			String(config.get("vocabulary", "basic")).capitalize(),
		]
	)
	_sync_local_and_remote_state()


func create_snapshot() -> Dictionary:
	return MatchStateStore.duplicate_state(_authoritative_state)


func apply_remote_snapshot(snapshot: Dictionary) -> void:
	_authoritative_state = snapshot.duplicate(true)
	DictionaryService.configure_for_match(_authoritative_state.get("config", {}))
	_publish_state_to_app()


func register_or_restore_player(peer_id: int, player_name: String) -> void:
	if _authoritative_state.is_empty():
		return

	var players: Array = _authoritative_state.get("players", [])
	var player_index := MatchStateStore.find_player_index_by_name(players, player_name)
	if player_index >= 0 and not bool(players[player_index].get("connected", true)):
		players[player_index]["peer_id"] = peer_id
		players[player_index]["connected"] = true
		players[player_index]["ready"] = false
		_add_message("%s rejoined the league." % player_name)
	elif MatchStateStore.find_player_index_by_peer(players, peer_id) == -1:
		if players.size() >= int(_authoritative_state.get("config", {}).get("max_players", 8)):
			NetworkManager.send_server_message_to_peer(peer_id, "Server is full.")
			return
		var player := MatchStateStore.create_player(peer_id, player_name)
		players.append(player)
		_add_message("%s joined the league." % player_name)

	_authoritative_state["players"] = players
	_sync_local_and_remote_state()


func add_local_bot_players(bot_count: int) -> void:
	if _authoritative_state.is_empty():
		return

	var players: Array = _authoritative_state.get("players", [])
	for _i in range(bot_count):
		var bot_name := "Bot %d" % abs(_next_bot_peer_id)
		var bot_player := MatchStateStore.create_player(_next_bot_peer_id, bot_name, false, true)
		players.append(bot_player)
		_next_bot_peer_id -= 1
		_add_message("%s was added as a local simulation bot." % bot_name)

	_authoritative_state["players"] = players
	_sync_local_and_remote_state()


func handle_peer_disconnected(peer_id: int) -> void:
	if _authoritative_state.is_empty():
		return

	var players: Array = _authoritative_state.get("players", [])
	var player_index := MatchStateStore.find_player_index_by_peer(players, peer_id)
	if player_index == -1:
		return

	players[player_index]["connected"] = false
	players[player_index]["ready"] = false
	_add_message("%s disconnected." % players[player_index].get("display_name", "Player"))
	_authoritative_state["players"] = players
	_sync_local_and_remote_state()

	if String(_authoritative_state.get("phase", "")) == "round_active" and _all_required_submissions_received():
		_resolve_round()


func set_player_ready(peer_id: int, ready: bool) -> void:
	if String(_authoritative_state.get("phase", "lobby")) != "lobby":
		return

	var players: Array = _authoritative_state.get("players", [])
	var player_index := MatchStateStore.find_player_index_by_peer(players, peer_id)
	if player_index == -1:
		return

	players[player_index]["ready"] = ready
	_authoritative_state["players"] = players
	_sync_local_and_remote_state()


func request_match_start(requester_peer_id: int) -> void:
	if _authoritative_state.is_empty():
		return
	if requester_peer_id != int(_authoritative_state.get("host_peer_id", 1)):
		return
	if String(_authoritative_state.get("phase", "lobby")) != "lobby":
		return
	if not _all_ready_to_start():
		_add_message("Cannot start until every connected player is ready.")
		_sync_local_and_remote_state()
		return

	_begin_round()


func submit_words(peer_id: int, raw_words: Array) -> void:
	if String(_authoritative_state.get("phase", "")) != "round_active":
		return

	var players: Array = _authoritative_state.get("players", [])
	var player_index := MatchStateStore.find_player_index_by_peer(players, peer_id)
	if player_index == -1:
		return

	var max_words: int = int(_authoritative_state.get("config", {}).get("max_words_per_submission", 5))
	var cleaned_words: Array = []
	for raw_word in raw_words:
		var normalized := _rules_engine.normalize_word(String(raw_word))
		if normalized.is_empty():
			continue
		if cleaned_words.has(normalized):
			continue
		cleaned_words.append(normalized)
		if cleaned_words.size() >= max_words:
			break

	var submissions: Dictionary = _authoritative_state.get("submissions", {})
	submissions[peer_id] = cleaned_words
	_authoritative_state["submissions"] = submissions
	players[player_index]["last_submission"] = cleaned_words
	_authoritative_state["players"] = players
	_sync_local_and_remote_state()

	if _all_required_submissions_received():
		_resolve_round()


func get_local_snapshot() -> Dictionary:
	return _authoritative_state.duplicate(true)


func _begin_round() -> void:
	_round_timeout_token += 1
	_post_round_token += 1

	var round_index: int = int(_authoritative_state.get("round_index", -1)) + 1
	var config: Dictionary = _authoritative_state.get("config", {})
	var players: Array = _authoritative_state.get("players", [])
	var letters := _rules_engine.create_round_letters(config, round_index)
	var started_at := Time.get_unix_time_from_system()
	var round_duration: int = int(config.get("round_time_seconds", 60))

	for player in players:
		player["last_submission"] = []
		player["last_valid_words"] = []
		player["last_rejected_words"] = []
		player["last_score_delta"] = 0

	_authoritative_state["players"] = players
	_authoritative_state["round_index"] = round_index
	_authoritative_state["letters"] = letters
	_authoritative_state["submissions"] = {}
	_authoritative_state["phase"] = "round_active"
	_authoritative_state["round_started_at"] = started_at
	_authoritative_state["round_ends_at"] = started_at + round_duration
	_add_message("Round %d started with letters %s." % [round_index + 1, "".join(letters)])
	_sync_local_and_remote_state()
	_schedule_round_timeout(round_duration)
	_schedule_bot_submissions()


func _resolve_round() -> void:
	if String(_authoritative_state.get("phase", "")) != "round_active":
		return

	_round_timeout_token += 1
	var evaluation: Dictionary = _rules_engine.evaluate_round(_authoritative_state, _authoritative_state.get("submissions", {}), DictionaryService)
	var players: Array = _authoritative_state.get("players", [])

	for player in players:
		var peer_id: int = int(player.get("peer_id", -1))
		var player_result: Dictionary = evaluation.get("player_results", {}).get(peer_id, {})
		player["last_valid_words"] = player_result.get("valid_words", [])
		player["last_rejected_words"] = player_result.get("rejected_words", [])
		player["last_score_delta"] = int(player_result.get("score_delta", 0))
		player["score"] = int(player.get("score", 0)) + int(player_result.get("score_delta", 0))

	_authoritative_state["players"] = players
	_authoritative_state["phase"] = "round_results"

	var summary := {
		"round_number": int(_authoritative_state.get("round_index", -1)) + 1,
		"letters": _authoritative_state.get("letters", []).duplicate(),
		"submissions": _authoritative_state.get("submissions", {}).duplicate(true),
		"duplicate_words": evaluation.get("duplicate_words", []).duplicate(),
		"player_results": evaluation.get("player_results", {}).duplicate(true),
		"ended_at": Time.get_unix_time_from_system(),
	}
	var history: Array = _authoritative_state.get("round_history", [])
	history.append(summary)
	_authoritative_state["round_history"] = history
	_authoritative_state["last_round_summary"] = summary
	_add_message("Round %d resolved." % summary.get("round_number", 1))
	_sync_local_and_remote_state()
	_schedule_post_round_transition()


func _finish_match() -> void:
	var scoreboard: Array = MatchStateStore.get_sorted_scoreboard(_authoritative_state.get("players", []))
	var winner_score := 0
	if not scoreboard.is_empty():
		winner_score = int(scoreboard[0].get("score", 0))

	var winner_ids: Array = []
	for player in scoreboard:
		if int(player.get("score", 0)) == winner_score:
			winner_ids.append(int(player.get("peer_id", -1)))

	_authoritative_state["phase"] = "finished"
	_authoritative_state["winner_ids"] = winner_ids
	_authoritative_state["scoreboard"] = scoreboard
	_add_message("League finished.")
	_sync_local_and_remote_state()


func _schedule_round_timeout(round_duration: int) -> void:
	var current_token := _round_timeout_token
	var timer := get_tree().create_timer(max(1.0, float(round_duration)))
	timer.timeout.connect(func() -> void:
		if current_token != _round_timeout_token:
			return
		_resolve_round()
	)


func _schedule_post_round_transition() -> void:
	_post_round_token += 1
	var current_token := _post_round_token
	var delay_seconds: float = max(1.0, float(_authoritative_state.get("config", {}).get("results_delay_seconds", 5)))
	var total_rounds: int = int(_authoritative_state.get("config", {}).get("round_count", 5))
	var timer := get_tree().create_timer(delay_seconds)
	timer.timeout.connect(func() -> void:
		if current_token != _post_round_token:
			return
		if int(_authoritative_state.get("round_index", -1)) + 1 >= total_rounds:
			_finish_match()
		else:
			_begin_round()
	)


func _schedule_bot_submissions() -> void:
	var players: Array = _authoritative_state.get("players", [])
	var max_words: int = int(_authoritative_state.get("config", {}).get("max_words_per_submission", 5))
	var min_word_length: int = int(_authoritative_state.get("config", {}).get("min_word_length", 3))
	var letters: Array = _authoritative_state.get("letters", [])

	for player in players:
		if not bool(player.get("is_bot", false)):
			continue
		var peer_id: int = int(player.get("peer_id", -1))
		var best_words: Array = DictionaryService.get_best_words_for_letters(letters, max_words, min_word_length)
		if best_words.is_empty():
			best_words = ["PASS"]
		submit_words(peer_id, best_words)


func _all_required_submissions_received() -> bool:
	var submissions: Dictionary = _authoritative_state.get("submissions", {})
	for player in _authoritative_state.get("players", []):
		var peer_id: int = int(player.get("peer_id", -1))
		var is_connected: bool = bool(player.get("connected", true))
		var is_bot: bool = bool(player.get("is_bot", false))
		if not is_connected and not is_bot:
			continue
		if not submissions.has(peer_id):
			return false
	return true


func _all_ready_to_start() -> bool:
	for player in _authoritative_state.get("players", []):
		var is_connected: bool = bool(player.get("connected", true))
		if not is_connected:
			continue
		if not bool(player.get("ready", false)):
			return false
	return true


func _publish_state_to_app() -> void:
	if _authoritative_state.is_empty():
		return

	AppState.set_lobby_state(_authoritative_state)
	AppState.set_match_state(_authoritative_state)
	state_changed.emit(_authoritative_state.duplicate(true))


func _sync_local_and_remote_state() -> void:
	if NetworkManager.is_network_active():
		NetworkManager.broadcast_match_snapshot(_authoritative_state)
	else:
		_publish_state_to_app()


func _add_message(message: String) -> void:
	if _authoritative_state.is_empty():
		return

	var messages: Array = _authoritative_state.get("messages", [])
	messages.append({
		"timestamp": Time.get_datetime_string_from_system(),
		"text": message,
	})
	while messages.size() > 24:
		messages.remove_at(0)
	_authoritative_state["messages"] = messages
