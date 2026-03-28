extends Node

class_name ConfigServiceNode

const DEFAULT_PRESET_PATH := "res://data/presets/default_league.json"
const GAME_MODE_DEFAULTS := {
	"classic": {
		"label": "Classic",
		"description": "Balanced async league with duplicate zero-out scoring.",
		"round_count": 5,
		"round_time_seconds": 60,
		"results_delay_seconds": 5,
		"letters_per_round": 9,
		"vowels_per_round": 3,
		"max_words_per_submission": 5,
		"duplicate_policy": "zero_out_duplicates",
		"per_scored_word_bonus": 0,
		"longest_word_bonus": 0,
		"bingo_bonus": 0,
	},
	"sprint": {
		"label": "Sprint",
		"description": "Faster rounds with small bonuses for every valid word.",
		"round_count": 7,
		"round_time_seconds": 35,
		"results_delay_seconds": 3,
		"letters_per_round": 8,
		"vowels_per_round": 3,
		"max_words_per_submission": 6,
		"duplicate_policy": "zero_out_duplicates",
		"per_scored_word_bonus": 1,
		"longest_word_bonus": 0,
		"bingo_bonus": 0,
	},
	"duel": {
		"label": "Duel",
		"description": "Tighter two-player battles with a longest-word bonus.",
		"max_players": 2,
		"round_count": 5,
		"round_time_seconds": 45,
		"results_delay_seconds": 4,
		"letters_per_round": 8,
		"vowels_per_round": 3,
		"max_words_per_submission": 3,
		"duplicate_policy": "allow_shared_words",
		"per_scored_word_bonus": 0,
		"longest_word_bonus": 4,
		"bingo_bonus": 0,
	},
	"marathon": {
		"label": "Marathon",
		"description": "Longer leagues with more letters, more words, and bingo bonuses.",
		"round_count": 10,
		"round_time_seconds": 75,
		"results_delay_seconds": 5,
		"letters_per_round": 10,
		"vowels_per_round": 4,
		"max_words_per_submission": 7,
		"duplicate_policy": "zero_out_duplicates",
		"per_scored_word_bonus": 0,
		"longest_word_bonus": 0,
		"bingo_bonus": 6,
	},
}
const LANGUAGE_SETTINGS := {
	"english": {
		"label": "English",
		"default_vocabulary": "basic",
		"vowels": ["A", "E", "I", "O", "U"],
		"consonants": ["B", "C", "D", "F", "G", "H", "J", "K", "L", "M", "N", "P", "R", "S", "T", "V", "W", "Y"],
	},
	"finnish": {
		"label": "Finnish",
		"default_vocabulary": "common",
		"vowels": ["A", "E", "I", "O", "U", "Y", "Ä", "Ö"],
		"consonants": ["H", "J", "K", "L", "M", "N", "P", "R", "S", "T", "V"],
	},
}
const VOCABULARY_CATALOG := {
	"english": {
		"basic": {
			"label": "Basic English",
			"dictionary_path": "res://data/dictionaries/basic_words.txt",
		},
		"extended": {
			"label": "Extended English",
			"dictionary_path": "res://data/dictionaries/extended_words.txt",
		},
	},
	"finnish": {
		"common": {
			"label": "Common Finnish",
			"dictionary_path": "res://data/dictionaries/finnish_common_words.txt",
		},
	},
}
const DUPLICATE_POLICIES := {
	"zero_out_duplicates": "Zero out duplicates",
	"allow_shared_words": "Allow shared words",
	"penalize_duplicates": "Penalize duplicates",
}

var _cli_options: Dictionary = {}
var _default_preset: Dictionary = {}


func _ready() -> void:
	_cli_options = _parse_cli_args()
	_default_preset = load_preset(String(_cli_options.get("preset", DEFAULT_PRESET_PATH)))


func get_cli_options() -> Dictionary:
	return _cli_options.duplicate(true)


func get_default_preset() -> Dictionary:
	return _default_preset.duplicate(true)


func get_game_modes() -> Array:
	var modes: Array = []
	for mode_key in ["classic", "sprint", "duel", "marathon"]:
		var mode_config: Dictionary = GAME_MODE_DEFAULTS.get(mode_key, {})
		modes.append({
			"key": mode_key,
			"label": String(mode_config.get("label", mode_key.capitalize())),
			"description": String(mode_config.get("description", "")),
		})
	return modes


func get_languages() -> Array:
	var languages: Array = []
	for language_key in ["english", "finnish"]:
		var language_config: Dictionary = LANGUAGE_SETTINGS.get(language_key, {})
		languages.append({
			"key": language_key,
			"label": String(language_config.get("label", language_key.capitalize())),
		})
	return languages


func get_vocabularies(language: String) -> Array:
	var resolved_language := language
	if not VOCABULARY_CATALOG.has(resolved_language):
		resolved_language = "english"

	var vocabularies: Array = []
	var language_vocabularies: Dictionary = VOCABULARY_CATALOG.get(resolved_language, {})
	for vocabulary_key in language_vocabularies.keys():
		vocabularies.append({
			"key": vocabulary_key,
			"label": String(language_vocabularies[vocabulary_key].get("label", vocabulary_key.capitalize())),
		})
	vocabularies.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return String(left.get("label", "")) < String(right.get("label", ""))
	)
	return vocabularies


func get_duplicate_policy_options() -> Array:
	var policies: Array = []
	for policy_key in ["zero_out_duplicates", "allow_shared_words", "penalize_duplicates"]:
		policies.append({
			"key": policy_key,
			"label": String(DUPLICATE_POLICIES.get(policy_key, policy_key)),
		})
	return policies


func get_runtime_preset(overrides: Dictionary = {}) -> Dictionary:
	var runtime_config := build_match_config(overrides)
	if _cli_options.has("round_count"):
		runtime_config["round_count"] = int(_cli_options["round_count"])
	if _cli_options.has("round_time_seconds"):
		runtime_config["round_time_seconds"] = int(_cli_options["round_time_seconds"])
	if _cli_options.has("server_name"):
		runtime_config["server_name"] = String(_cli_options["server_name"])
	if _cli_options.has("port"):
		runtime_config["port"] = int(_cli_options["port"])
	if _cli_options.has("game_mode"):
		runtime_config["game_mode"] = String(_cli_options["game_mode"])
	if _cli_options.has("language"):
		runtime_config["language"] = String(_cli_options["language"])
	if _cli_options.has("vocabulary"):
		runtime_config["vocabulary"] = String(_cli_options["vocabulary"])
	if _cli_options.has("max_players"):
		runtime_config["max_players"] = int(_cli_options["max_players"])
	if _cli_options.has("letters_per_round"):
		runtime_config["letters_per_round"] = int(_cli_options["letters_per_round"])
	if _cli_options.has("vowels_per_round"):
		runtime_config["vowels_per_round"] = int(_cli_options["vowels_per_round"])
	if _cli_options.has("min_word_length"):
		runtime_config["min_word_length"] = int(_cli_options["min_word_length"])
	if _cli_options.has("max_words_per_submission"):
		runtime_config["max_words_per_submission"] = int(_cli_options["max_words_per_submission"])
	if _cli_options.has("duplicate_policy"):
		runtime_config["duplicate_policy"] = String(_cli_options["duplicate_policy"])
	runtime_config = build_match_config(runtime_config)
	return runtime_config


func build_match_config(overrides: Dictionary = {}) -> Dictionary:
	var merged := _default_preset.duplicate(true)
	var selected_mode: String = String(overrides.get("game_mode", merged.get("game_mode", "classic")))
	merged = _merge_dictionaries(merged, get_mode_defaults(selected_mode))
	merged["game_mode"] = selected_mode

	var selected_language: String = String(overrides.get("language", merged.get("language", "english")))
	merged["language"] = selected_language
	var selected_vocabulary: String = String(overrides.get("vocabulary", merged.get("vocabulary", get_default_vocabulary(selected_language))))
	merged["vocabulary"] = selected_vocabulary

	var language_settings := get_language_settings(selected_language)
	merged["vowel_pool"] = language_settings.get("vowels", []).duplicate()
	merged["consonant_pool"] = language_settings.get("consonants", []).duplicate()
	merged["dictionary_path"] = resolve_dictionary_path(selected_language, selected_vocabulary, String(merged.get("dictionary_path", "")))

	for key in overrides.keys():
		merged[key] = overrides[key]
	return merged


func load_preset(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Failed to open preset at %s" % path)
		return _fallback_preset()

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Preset at %s is not a dictionary." % path)
		return _fallback_preset()

	return parsed


func _parse_cli_args() -> Dictionary:
	var options := {}
	var args := PackedStringArray()
	args.append_array(OS.get_cmdline_args())
	args.append_array(OS.get_cmdline_user_args())

	for argument in args:
		if argument == "--server":
			options["mode"] = AppState.MODE_HEADLESS_SERVER
		elif argument == "--headless-client":
			options["mode"] = AppState.MODE_HEADLESS_CLIENT
		elif argument == "--auto-start":
			options["auto_start"] = true
		elif argument.begins_with("--player-name="):
			options["player_name"] = argument.trim_prefix("--player-name=")
		elif argument.begins_with("--server-name="):
			options["server_name"] = argument.trim_prefix("--server-name=")
		elif argument.begins_with("--connect="):
			options["connect"] = argument.trim_prefix("--connect=")
		elif argument.begins_with("--port="):
			options["port"] = int(argument.trim_prefix("--port="))
		elif argument.begins_with("--preset="):
			options["preset"] = argument.trim_prefix("--preset=")
		elif argument.begins_with("--bot-count="):
			options["bot_count"] = int(argument.trim_prefix("--bot-count="))
		elif argument.begins_with("--rounds="):
			options["round_count"] = int(argument.trim_prefix("--rounds="))
		elif argument.begins_with("--round-time="):
			options["round_time_seconds"] = int(argument.trim_prefix("--round-time="))
		elif argument.begins_with("--game-mode="):
			options["game_mode"] = argument.trim_prefix("--game-mode=")
		elif argument.begins_with("--language="):
			options["language"] = argument.trim_prefix("--language=")
		elif argument.begins_with("--vocabulary="):
			options["vocabulary"] = argument.trim_prefix("--vocabulary=")
		elif argument.begins_with("--max-players="):
			options["max_players"] = int(argument.trim_prefix("--max-players="))
		elif argument.begins_with("--letters="):
			options["letters_per_round"] = int(argument.trim_prefix("--letters="))
		elif argument.begins_with("--vowels="):
			options["vowels_per_round"] = int(argument.trim_prefix("--vowels="))
		elif argument.begins_with("--min-word-length="):
			options["min_word_length"] = int(argument.trim_prefix("--min-word-length="))
		elif argument.begins_with("--max-words="):
			options["max_words_per_submission"] = int(argument.trim_prefix("--max-words="))
		elif argument.begins_with("--duplicate-policy="):
			options["duplicate_policy"] = argument.trim_prefix("--duplicate-policy=")

	if not options.has("port"):
		options["port"] = 7000
	if not options.has("connect"):
		options["connect"] = "127.0.0.1"
	if not options.has("player_name"):
		options["player_name"] = "Player"
	return options


func _fallback_preset() -> Dictionary:
	return {
		"server_name": "Fokker League",
		"game_mode": "classic",
		"language": "english",
		"vocabulary": "basic",
		"port": 7000,
		"max_players": 8,
		"round_count": 5,
		"round_time_seconds": 60,
		"results_delay_seconds": 5,
		"min_word_length": 3,
		"max_words_per_submission": 5,
		"letters_per_round": 9,
		"vowels_per_round": 3,
		"duplicate_policy": "zero_out_duplicates",
		"per_scored_word_bonus": 0,
		"longest_word_bonus": 0,
		"bingo_bonus": 0,
		"dictionary_path": "res://data/dictionaries/basic_words.txt",
		"vowel_pool": ["A", "E", "I", "O", "U"],
		"consonant_pool": ["B", "C", "D", "F", "G", "H", "J", "K", "L", "M", "N", "P", "R", "S", "T", "V", "W", "Y"],
		"scoring": {
			"3": 1,
			"4": 2,
			"5": 4,
			"6": 7,
			"7": 10,
			"8": 14,
			"9": 18,
		},
	}


func get_mode_defaults(mode_name: String) -> Dictionary:
	var resolved_mode := mode_name
	if not GAME_MODE_DEFAULTS.has(resolved_mode):
		resolved_mode = "classic"
	return GAME_MODE_DEFAULTS.get(resolved_mode, {}).duplicate(true)


func get_language_settings(language: String) -> Dictionary:
	var resolved_language := language
	if not LANGUAGE_SETTINGS.has(resolved_language):
		resolved_language = "english"
	return LANGUAGE_SETTINGS.get(resolved_language, {}).duplicate(true)


func get_default_vocabulary(language: String) -> String:
	return String(get_language_settings(language).get("default_vocabulary", "basic"))


func resolve_dictionary_path(language: String, vocabulary: String, fallback_path: String = "") -> String:
	var resolved_language := language
	if not VOCABULARY_CATALOG.has(resolved_language):
		resolved_language = "english"

	var language_vocabularies: Dictionary = VOCABULARY_CATALOG.get(resolved_language, {})
	if language_vocabularies.has(vocabulary):
		return String(language_vocabularies[vocabulary].get("dictionary_path", fallback_path))

	var default_vocabulary := get_default_vocabulary(resolved_language)
	if language_vocabularies.has(default_vocabulary):
		return String(language_vocabularies[default_vocabulary].get("dictionary_path", fallback_path))
	return fallback_path


func _merge_dictionaries(base: Dictionary, additions: Dictionary) -> Dictionary:
	var merged := base.duplicate(true)
	for key in additions.keys():
		if merged.has(key) and typeof(merged[key]) == TYPE_DICTIONARY and typeof(additions[key]) == TYPE_DICTIONARY:
			merged[key] = _merge_dictionaries(merged[key], additions[key])
		else:
			merged[key] = additions[key]
	return merged
