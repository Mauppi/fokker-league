extends SceneTree

const RULES_ENGINE := preload("res://scripts/gameplay/rules_engine.gd")


class MockDictionary:
	extends RefCounted

	var words := {
		"APPLE": true,
		"PEAR": true,
		"STONE": true,
		"YÖ": true,
		"SÄVEL": true,
	}

	func is_valid_word(word: String) -> bool:
		return words.has(word)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var rules_engine := RULES_ENGINE.new()
	var match_state := {
		"config": {
			"game_mode": "duel",
			"min_word_length": 3,
			"duplicate_policy": "zero_out_duplicates",
			"longest_word_bonus": 4,
			"scoring": {
				"4": 2,
				"5": 4,
			},
		},
		"letters": ["A", "P", "P", "L", "E", "S", "T", "O", "R"],
		"players": [
			{"peer_id": 1, "display_name": "Host"},
			{"peer_id": 2, "display_name": "Guest"},
		],
	}
	var submissions := {
		1: ["APPLE", "PEAR"],
		2: ["APPLE", "STONE"],
	}
	var result := rules_engine.evaluate_round(match_state, submissions, MockDictionary.new())

	_assert(result.get("duplicate_words", []).has("APPLE"), "Expected APPLE to be flagged as a duplicate.")
	_assert(int(result["player_results"][1]["score_delta"]) == 2, "Expected Host to score only for PEAR.")
	_assert(int(result["player_results"][2]["score_delta"]) == 8, "Expected Guest to score for STONE plus the longest-word bonus.")
	_assert(rules_engine.can_build_word_from_letters("APPLE", match_state["letters"]), "APPLE should fit the letter set.")
	_assert(not rules_engine.can_build_word_from_letters("BANANA", match_state["letters"]), "BANANA should fail the letter check.")
	_assert(rules_engine.can_build_word_from_letters("YÖ", ["Y", "Ö", "A"]), "Finnish accented letters should be supported by the letter counter.")
	_assert(rules_engine.normalize_word("sävel") == "SÄVEL", "Finnish words should normalize to uppercase correctly.")

	print("rules_engine_test: PASS")
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
