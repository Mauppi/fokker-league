extends Node

class_name DictionaryServiceNode

var _words := {}
var _word_list: Array = []
var _current_dictionary_path: String = ""
var _current_language: String = "english"
var _current_vocabulary: String = "basic"


func _ready() -> void:
	configure_for_match(ConfigService.get_default_preset())


func configure_for_match(config: Dictionary) -> void:
	var language: String = String(config.get("language", "english"))
	var vocabulary: String = String(config.get("vocabulary", ConfigService.get_default_vocabulary(language)))
	var dictionary_path: String = String(config.get("dictionary_path", ConfigService.resolve_dictionary_path(language, vocabulary, "res://data/dictionaries/basic_words.txt")))

	if dictionary_path == _current_dictionary_path and language == _current_language and vocabulary == _current_vocabulary and not _word_list.is_empty():
		return

	_current_dictionary_path = dictionary_path
	_current_language = language
	_current_vocabulary = vocabulary
	_reload_from_path(dictionary_path)


func get_dictionary_summary() -> String:
	return "%s / %s" % [_current_language.capitalize(), _current_vocabulary.capitalize()]


func _reload_from_path(dictionary_path: String) -> void:
	_words.clear()
	_word_list.clear()
	var file := FileAccess.open(dictionary_path, FileAccess.READ)
	if file == null:
		push_warning("Dictionary could not be loaded from %s" % dictionary_path)
		return

	while not file.eof_reached():
		var word := file.get_line().strip_edges().to_upper()
		if word.is_empty():
			continue
		_words[word] = true
		_word_list.append(word)


func is_valid_word(word: String) -> bool:
	return _words.has(word.strip_edges().to_upper())


func get_best_words_for_letters(letters: Array, max_results: int, min_word_length: int = 3) -> Array:
	var matches: Array = []
	var rules_engine := RulesEngine.new()
	for word in _word_list:
		if word.length() < min_word_length:
			continue
		if rules_engine.can_build_word_from_letters(word, letters):
			matches.append(word)

	matches.sort_custom(func(left: String, right: String) -> bool:
		if left.length() == right.length():
			return left < right
		return left.length() > right.length()
	)
	return matches.slice(0, min(max_results, matches.size()))
