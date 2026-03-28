extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var config: Dictionary = ConfigService.build_match_config({
		"game_mode": "sprint",
		"language": "finnish",
		"vocabulary": "common",
		"round_count": 1,
		"round_time_seconds": 30,
		"results_delay_seconds": 30,
	})

	MatchService.reset_state()
	MatchService.create_hosted_lobby("Host", config)
	MatchService.register_or_restore_player(2, "Guest")
	MatchService.set_player_ready(1, true)
	MatchService.set_player_ready(2, true)
	MatchService.request_match_start(1)

	var active_snapshot: Dictionary = MatchService.get_local_snapshot()
	_assert(String(active_snapshot.get("phase", "")) == "round_active", "Match should enter round_active.")
	_assert(active_snapshot.get("letters", []).size() == int(config.get("letters_per_round", 9)), "Round should generate the configured number of letters.")
	_assert(String(active_snapshot.get("config", {}).get("language", "")) == "finnish", "Config should preserve the selected language.")
	_assert(String(active_snapshot.get("config", {}).get("game_mode", "")) == "sprint", "Config should preserve the selected game mode.")

	MatchService.submit_words(1, [])
	MatchService.submit_words(2, [])

	var resolved_snapshot: Dictionary = MatchService.get_local_snapshot()
	_assert(String(resolved_snapshot.get("phase", "")) == "round_results", "Submitting for all players should resolve the round.")
	_assert(resolved_snapshot.get("round_history", []).size() == 1, "Round history should capture the completed round.")

	print("match_flow_test: PASS")
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
