extends Control

class_name ScreenRouter

const SCREEN_SCENES := {
	"main_menu": "res://scenes/ui/main_menu.tscn",
	"lobby": "res://scenes/ui/lobby_screen.tscn",
	"match": "res://scenes/ui/match_screen.tscn",
	"results": "res://scenes/ui/results_screen.tscn",
}

var _current_screen: Control


func _ready() -> void:
	AppState.screen_requested.connect(_show_screen)
	if AppState.session_mode == AppState.MODE_CLIENT:
		_show_screen(AppState.active_screen)
	else:
		visible = false


func _show_screen(screen_name: String) -> void:
	if AppState.session_mode != AppState.MODE_CLIENT:
		visible = false
		return

	visible = true

	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null

	var scene_path: String = String(SCREEN_SCENES.get(screen_name, SCREEN_SCENES["main_menu"]))
	var packed_scene := load(scene_path) as PackedScene
	if packed_scene == null:
		push_warning("Unable to load screen scene: %s" % scene_path)
		return

	_current_screen = packed_scene.instantiate() as Control
	if _current_screen == null:
		push_warning("Scene %s did not instantiate a Control." % scene_path)
		return

	_current_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_current_screen)
