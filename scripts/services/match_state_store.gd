extends RefCounted

class_name MatchStateStore


static func create_player(peer_id: int, display_name: String, is_host: bool = false, is_bot: bool = false) -> Dictionary:
	return {
		"peer_id": peer_id,
		"display_name": display_name,
		"is_host": is_host,
		"is_bot": is_bot,
		"connected": true,
		"ready": is_bot,
		"score": 0,
		"last_submission": [],
		"last_valid_words": [],
		"last_rejected_words": [],
		"last_score_delta": 0,
	}


static func create_match_state(config: Dictionary, host_player: Dictionary) -> Dictionary:
	return {
		"server_name": String(config.get("server_name", "Fokker League")),
		"config": config.duplicate(true),
		"phase": "lobby",
		"host_peer_id": int(host_player.get("peer_id", 1)),
		"players": [host_player.duplicate(true)],
		"round_index": -1,
		"letters": [],
		"submissions": {},
		"round_started_at": 0,
		"round_ends_at": 0,
		"round_history": [],
		"messages": [],
		"winner_ids": [],
	}


static func duplicate_state(state: Dictionary) -> Dictionary:
	return state.duplicate(true)


static func find_player_index_by_peer(players: Array, peer_id: int) -> int:
	for index in range(players.size()):
		if int(players[index].get("peer_id", -1)) == peer_id:
			return index
	return -1


static func find_player_index_by_name(players: Array, display_name: String) -> int:
	for index in range(players.size()):
		if String(players[index].get("display_name", "")).to_lower() == display_name.to_lower():
			return index
	return -1


static func get_sorted_scoreboard(players: Array) -> Array:
	var scoreboard := []
	for player in players:
		scoreboard.append(player.duplicate(true))

	scoreboard.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		if int(left.get("score", 0)) == int(right.get("score", 0)):
			return String(left.get("display_name", "")) < String(right.get("display_name", ""))
		return int(left.get("score", 0)) > int(right.get("score", 0))
	)
	return scoreboard
