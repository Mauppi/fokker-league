extends Control

@onready var _shell_panel: PanelContainer = %ShellPanel
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _options_grid: GridContainer = %OptionsGrid
@onready var _button_row: HBoxContainer = %ButtonRow
@onready var _player_name_edit: LineEdit = %PlayerNameEdit
@onready var _server_name_edit: LineEdit = %ServerNameEdit
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _port_edit: LineEdit = %PortEdit
@onready var _game_mode_option: OptionButton = %GameModeOption
@onready var _language_option: OptionButton = %LanguageOption
@onready var _vocabulary_option: OptionButton = %VocabularyOption
@onready var _duplicate_policy_option: OptionButton = %DuplicatePolicyOption
@onready var _max_players_edit: LineEdit = %MaxPlayersEdit
@onready var _rounds_edit: LineEdit = %RoundsEdit
@onready var _round_time_edit: LineEdit = %RoundTimeEdit
@onready var _results_delay_edit: LineEdit = %ResultsDelayEdit
@onready var _letters_edit: LineEdit = %LettersEdit
@onready var _vowels_edit: LineEdit = %VowelsEdit
@onready var _min_word_length_edit: LineEdit = %MinWordLengthEdit
@onready var _max_words_edit: LineEdit = %MaxWordsEdit
@onready var _mode_description_label: Label = %ModeDescriptionLabel
@onready var _status_label: Label = %StatusLabel

var _game_mode_keys: Array[String] = []
var _language_keys: Array[String] = []
var _vocabulary_keys: Array[String] = []
var _duplicate_policy_keys: Array[String] = []


func _ready() -> void:
	_apply_visual_styles()
	%HostButton.pressed.connect(_on_host_pressed)
	%JoinButton.pressed.connect(_on_join_pressed)
	_game_mode_option.item_selected.connect(_on_game_mode_selected)
	_language_option.item_selected.connect(_on_language_selected)
	AppState.connection_state_changed.connect(_refresh_status)
	AppState.status_message_emitted.connect(_set_status_message)

	_populate_option_button(_game_mode_option, ConfigService.get_game_modes(), _game_mode_keys)
	_populate_option_button(_language_option, ConfigService.get_languages(), _language_keys)
	_populate_option_button(_duplicate_policy_option, ConfigService.get_duplicate_policy_options(), _duplicate_policy_keys)

	var default_config: Dictionary = ConfigService.build_match_config()
	_player_name_edit.text = String(AppState.player_profile.get("display_name", "Player"))
	_server_name_edit.text = String(default_config.get("server_name", "Fokker League"))
	_address_edit.text = String(ConfigService.get_cli_options().get("connect", "127.0.0.1"))
	_port_edit.text = str(default_config.get("port", 7000))
	_select_key(_game_mode_option, _game_mode_keys, String(default_config.get("game_mode", "classic")))
	_select_key(_language_option, _language_keys, String(default_config.get("language", "english")))
	_populate_vocabulary_options(String(default_config.get("language", "english")), String(default_config.get("vocabulary", "basic")))
	_apply_config_to_host_fields(default_config)
	_refresh_status(AppState.connection_state)
	_update_responsive_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_responsive_layout()


func _on_host_pressed() -> void:
	var player_name := _player_name_edit.text.strip_edges()
	AppState.set_player_name(player_name)

	var config: Dictionary = ConfigService.build_match_config({
		"server_name": _server_name_edit.text.strip_edges(),
		"port": _parse_positive_int(_port_edit.text, 7000),
		"game_mode": _selected_key(_game_mode_option, _game_mode_keys, "classic"),
		"language": _selected_key(_language_option, _language_keys, "english"),
		"vocabulary": _selected_key(_vocabulary_option, _vocabulary_keys, "basic"),
		"duplicate_policy": _selected_key(_duplicate_policy_option, _duplicate_policy_keys, "zero_out_duplicates"),
		"max_players": _parse_positive_int(_max_players_edit.text, 8),
		"round_count": _parse_positive_int(_rounds_edit.text, 5),
		"round_time_seconds": _parse_positive_int(_round_time_edit.text, 60),
		"results_delay_seconds": _parse_positive_int(_results_delay_edit.text, 5),
		"letters_per_round": _parse_positive_int(_letters_edit.text, 9),
		"vowels_per_round": _parse_positive_int(_vowels_edit.text, 3),
		"min_word_length": _parse_positive_int(_min_word_length_edit.text, 3),
		"max_words_per_submission": _parse_positive_int(_max_words_edit.text, 5),
	})
	var result: int = NetworkManager.host_session(config, player_name, false)
	if result == OK:
		AppState.push_status_message(
			"Hosted %s on port %d (%s, %s/%s)." % [
				config.get("server_name", "Fokker League"),
				config.get("port", 7000),
				String(config.get("game_mode", "classic")).capitalize(),
				String(config.get("language", "english")).capitalize(),
				String(config.get("vocabulary", "basic")).capitalize(),
			]
		)


func _on_join_pressed() -> void:
	var player_name := _player_name_edit.text.strip_edges()
	AppState.set_player_name(player_name)
	var result: int = NetworkManager.join_session(
		_address_edit.text.strip_edges(),
		_parse_positive_int(_port_edit.text, 7000),
		player_name
	)
	if result == OK:
		_set_status_message("Joining %s..." % _address_edit.text.strip_edges())


func _refresh_status(connection_state: Dictionary) -> void:
	var status: String = String(connection_state.get("status", "offline"))
	var details: Dictionary = connection_state.get("details", {})
	var message: String = String(details.get("message", ""))
	if message.is_empty():
		match status:
			"hosting":
				message = "Hosting on port %d." % int(details.get("port", 7000))
			"connecting":
				message = "Connecting to %s:%d..." % [details.get("address", "127.0.0.1"), int(details.get("port", 7000))]
			"connected":
				message = "Connected to server."
			_:
				message = "Ready."
	_status_label.text = message


func _set_status_message(message: String) -> void:
	_status_label.text = message


func _on_game_mode_selected(_index: int) -> void:
	_update_host_fields_from_selected_options()


func _on_language_selected(_index: int) -> void:
	var selected_language := _selected_key(_language_option, _language_keys, "english")
	_populate_vocabulary_options(selected_language, ConfigService.get_default_vocabulary(selected_language))
	_update_host_fields_from_selected_options()


func _populate_option_button(button: OptionButton, options: Array, storage: Array[String]) -> void:
	button.clear()
	storage.clear()
	for option in options:
		storage.append(String(option.get("key", "")))
		button.add_item(String(option.get("label", option.get("key", ""))))


func _populate_vocabulary_options(language: String, selected_key: String) -> void:
	_populate_option_button(_vocabulary_option, ConfigService.get_vocabularies(language), _vocabulary_keys)
	_select_key(_vocabulary_option, _vocabulary_keys, selected_key)


func _apply_config_to_host_fields(config: Dictionary) -> void:
	_select_key(_duplicate_policy_option, _duplicate_policy_keys, String(config.get("duplicate_policy", "zero_out_duplicates")))
	_max_players_edit.text = str(config.get("max_players", 8))
	_rounds_edit.text = str(config.get("round_count", 5))
	_round_time_edit.text = str(config.get("round_time_seconds", 60))
	_results_delay_edit.text = str(config.get("results_delay_seconds", 5))
	_letters_edit.text = str(config.get("letters_per_round", 9))
	_vowels_edit.text = str(config.get("vowels_per_round", 3))
	_min_word_length_edit.text = str(config.get("min_word_length", 3))
	_max_words_edit.text = str(config.get("max_words_per_submission", 5))
	_mode_description_label.text = String(ConfigService.get_mode_defaults(String(config.get("game_mode", "classic"))).get("description", ""))


func _update_host_fields_from_selected_options() -> void:
	var language := _selected_key(_language_option, _language_keys, "english")
	var vocabulary := _selected_key(_vocabulary_option, _vocabulary_keys, ConfigService.get_default_vocabulary(language))
	var mode_name := _selected_key(_game_mode_option, _game_mode_keys, "classic")
	var config: Dictionary = ConfigService.build_match_config({
		"game_mode": mode_name,
		"language": language,
		"vocabulary": vocabulary,
	})
	_apply_config_to_host_fields(config)


func _select_key(button: OptionButton, keys: Array[String], wanted_key: String) -> void:
	var index := keys.find(wanted_key)
	if index == -1:
		index = 0
	button.select(index)


func _selected_key(button: OptionButton, keys: Array[String], fallback: String) -> String:
	var index := button.selected
	if index < 0 or index >= keys.size():
		return fallback
	return keys[index]


func _parse_positive_int(value: String, fallback: int) -> int:
	var parsed := value.to_int()
	if parsed <= 0:
		return fallback
	return parsed


func _apply_visual_styles() -> void:
	UiStyle.style_panel(_shell_panel, UiStyle.BG_PANEL, UiStyle.BG_ACCENT, 2, 24)
	UiStyle.style_label(_title_label, UiStyle.TEXT_PRIMARY, 28)
	UiStyle.style_label(_subtitle_label, UiStyle.TEXT_MUTED, 16)
	UiStyle.style_label(_mode_description_label, UiStyle.TEXT_MUTED, 15)
	UiStyle.style_label(_status_label, UiStyle.TEXT_ACCENT, 15)
	UiStyle.style_button(%HostButton, UiStyle.BG_ACCENT)
	UiStyle.style_button(%JoinButton, UiStyle.BG_SUCCESS)

	for input in [
		_player_name_edit,
		_server_name_edit,
		_address_edit,
		_port_edit,
		_game_mode_option,
		_language_option,
		_vocabulary_option,
		_duplicate_policy_option,
		_max_players_edit,
		_rounds_edit,
		_round_time_edit,
		_results_delay_edit,
		_letters_edit,
		_vowels_edit,
		_min_word_length_edit,
		_max_words_edit,
	]:
		UiStyle.style_input(input)


func _update_responsive_layout() -> void:
	if _options_grid == null or _shell_panel == null or _button_row == null:
		return

	if size.x < 920.0:
		_options_grid.columns = 1
		_shell_panel.custom_minimum_size = Vector2(520, 520)
		_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		_options_grid.columns = 2
		_shell_panel.custom_minimum_size = Vector2(1280, 720)
		_button_row.alignment = BoxContainer.ALIGNMENT_BEGIN
