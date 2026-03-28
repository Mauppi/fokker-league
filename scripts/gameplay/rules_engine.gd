extends RefCounted

class_name RulesEngine

const DEFAULT_VOWELS := ["A", "E", "I", "O", "U"]
const DEFAULT_CONSONANTS := ["B", "C", "D", "F", "G", "H", "J", "K", "L", "M", "N", "P", "R", "S", "T", "V", "W", "Y"]


func create_round_letters(config: Dictionary, round_index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) + (round_index * 7919)

	var letters_per_round: int = int(config.get("letters_per_round", 9))
	var vowels_per_round: int = clampi(int(config.get("vowels_per_round", 3)), 1, letters_per_round - 1)
	var vowel_pool: Array = config.get("vowel_pool", DEFAULT_VOWELS)
	var consonant_pool: Array = config.get("consonant_pool", DEFAULT_CONSONANTS)
	var letters: Array = []

	for _i in range(vowels_per_round):
		letters.append(vowel_pool[rng.randi_range(0, vowel_pool.size() - 1)])
	for _i in range(letters_per_round - vowels_per_round):
		letters.append(consonant_pool[rng.randi_range(0, consonant_pool.size() - 1)])

	letters.shuffle()
	return letters


func evaluate_round(match_state: Dictionary, submissions: Dictionary, dictionary_service: Object) -> Dictionary:
	var config: Dictionary = match_state.get("config", {})
	var letters: Array = match_state.get("letters", [])
	var min_word_length: int = int(config.get("min_word_length", 3))
	var duplicate_policy: String = String(config.get("duplicate_policy", "zero_out_duplicates"))
	var players: Array = match_state.get("players", [])
	var word_counts := {}
	var player_results := {}
	var scored_word_lengths := {}

	for player in players:
		var peer_id: int = int(player.get("peer_id", -1))
		var submitted_words: Array = submissions.get(peer_id, []).duplicate()
		var normalized_words: Array = []
		var rejected_words: Array = []

		for word in submitted_words:
			var normalized := normalize_word(String(word))
			if normalized.is_empty():
				continue
			if normalized.length() < min_word_length:
				rejected_words.append({"word": normalized, "reason": "too_short"})
				continue
			if not can_build_word_from_letters(normalized, letters):
				rejected_words.append({"word": normalized, "reason": "letters"})
				continue
			if not dictionary_service.is_valid_word(normalized):
				rejected_words.append({"word": normalized, "reason": "dictionary"})
				continue
			if normalized_words.has(normalized):
				rejected_words.append({"word": normalized, "reason": "duplicate_self"})
				continue

			normalized_words.append(normalized)
			word_counts[normalized] = int(word_counts.get(normalized, 0)) + 1

		player_results[peer_id] = {
			"submitted_words": submitted_words,
			"valid_words": normalized_words,
			"rejected_words": rejected_words,
			"score_delta": 0,
			"scored_words": [],
		}

	var duplicate_words: Array = []
	for word_key in word_counts.keys():
		if int(word_counts[word_key]) > 1:
			duplicate_words.append(String(word_key))

	for player in players:
		var peer_id: int = int(player.get("peer_id", -1))
		var result: Dictionary = player_results.get(peer_id, {})
		var score_delta := 0
		var scored_words: Array = []
		for valid_word in result.get("valid_words", []):
			var is_duplicate := duplicate_words.has(valid_word)
			if is_duplicate and duplicate_policy == "zero_out_duplicates":
				continue
			if is_duplicate and duplicate_policy == "penalize_duplicates":
				score_delta -= int(config.get("duplicate_penalty", 1))
				continue
			score_delta += score_word(valid_word, config.get("scoring", {}))
			scored_words.append(valid_word)

		if not scored_words.is_empty():
			scored_word_lengths[peer_id] = _longest_word_length(scored_words)

		var per_scored_word_bonus: int = int(config.get("per_scored_word_bonus", 0))
		if per_scored_word_bonus > 0:
			score_delta += per_scored_word_bonus * scored_words.size()

		var bingo_bonus: int = int(config.get("bingo_bonus", 0))
		if bingo_bonus > 0:
			for scored_word in scored_words:
				if scored_word.length() >= int(match_state.get("letters", []).size()):
					score_delta += bingo_bonus
					break

		result["score_delta"] = score_delta
		result["scored_words"] = scored_words
		player_results[peer_id] = result

	var longest_word_bonus: int = int(config.get("longest_word_bonus", 0))
	if longest_word_bonus > 0 and not scored_word_lengths.is_empty():
		var top_length := 0
		for peer_id in scored_word_lengths.keys():
			top_length = max(top_length, int(scored_word_lengths[peer_id]))
		for peer_id in scored_word_lengths.keys():
			if int(scored_word_lengths[peer_id]) == top_length:
				var bonus_result: Dictionary = player_results.get(peer_id, {})
				bonus_result["score_delta"] = int(bonus_result.get("score_delta", 0)) + longest_word_bonus
				player_results[peer_id] = bonus_result

	return {
		"duplicate_words": duplicate_words,
		"player_results": player_results,
	}


func score_word(word: String, scoring_config: Dictionary) -> int:
	var length_key := str(word.length())
	if scoring_config.has(length_key):
		return int(scoring_config[length_key])
	if word.length() <= 2:
		return 0
	return word.length()


func can_build_word_from_letters(word: String, letters: Array) -> bool:
	var available := _count_letters(letters)
	for character in word.to_upper():
		var current := int(available.get(character, 0))
		if current <= 0:
			return false
		available[character] = current - 1
	return true


func normalize_word(word: String) -> String:
	return word.strip_edges().to_upper()


func _count_letters(letters: Array) -> Dictionary:
	var counts := {}
	for letter in letters:
		var upper_letter := String(letter).to_upper()
		counts[upper_letter] = int(counts.get(upper_letter, 0)) + 1
	return counts


func _longest_word_length(words: Array) -> int:
	var longest_length := 0
	for word in words:
		longest_length = max(longest_length, String(word).length())
	return longest_length
