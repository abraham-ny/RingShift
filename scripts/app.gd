extends Node
## Global app services: scene transitions, session configuration shared between
## menu -> game -> results, display/quality settings and the score backend.

const Scoring = preload("res://scripts/scoring.gd")
const UIKit = preload("res://scripts/ui_kit.gd")
const LocalScoreBackend = preload("res://scripts/local_score_backend.gd")

const RESOLUTIONS: Array = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440),
]
const SCENE_MENU := "res://scenes/main_menu.tscn"
const SCENE_GAME := "res://scenes/game.tscn"
const SCENE_RESULTS := "res://scenes/results.tscn"
const SCENE_SHOP := "res://scenes/shop.tscn"
const SCENE_SETTINGS := "res://scenes/settings.tscn"
const SCENE_SCORES := "res://scenes/high_scores.tscn"

## What the Game scene should run. Keys:
## mode ("sort"|"retro"|"practice"), level, colors, poles, rings, size_var, chaos, spawn,
## time_limit, par, board, timer_on (retro stopwatch)
var session: Dictionary = {}
## Filled by the game when a run ends; shown on the results screen.
var last_result: Dictionary = {}
var score_backend = LocalScoreBackend.new()

var _fade: ColorRect
var _busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.05, 0.1, 1.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	get_tree().root.theme = UIKit.build_theme()
	SaveManager.settings_changed.connect(apply_quality)
	apply_display(true)
	apply_quality()
	if SaveManager.load_status == "recovered":
		push_warning("RingShift: previous save was damaged and has been recovered")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if k.keycode == KEY_F11:
			SaveManager.set_setting("fullscreen", not bool(SaveManager.get_setting("fullscreen")))
			apply_display(false)


# --- Scene flow ---------------------------------------------------------------------

func goto(path: String) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	var tw: Tween = create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.16)
	await tw.finished
	var err: int = get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("RingShift: could not load scene %s" % path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2: Tween = create_tween()
	tw2.tween_property(_fade, "modulate:a", 0.0, 0.2)
	await tw2.finished
	_busy = false


func quit_game() -> void:
	SaveManager.save()
	get_tree().quit()


# --- Sessions ----------------------------------------------------------------------------

func start_sort(level_id: int) -> void:
	start_sort_session_only(level_id)
	goto(SCENE_GAME)


## Builds the Color Sort session without changing scenes (also used as a
## fallback when game.tscn is launched directly from the editor).
func start_sort_session_only(level_id: int) -> void:
	var lv: Dictionary = Scoring.get_level(level_id)
	session = {
		"mode": "sort",
		"level": level_id,
		"name": "L%d %s" % [level_id, lv["name"]],
		"colors": int(lv["colors"]),
		"poles": int(lv["colors"]),
		"rings": int(lv["rings"]),
		"size_var": float(lv["size_var"]),
		"chaos": float(lv["chaos"]),
		"spawn": int(lv["spawn"]),
		"time_limit": float(lv["time_limit"]),
		"par": float(lv["par"]),
		"board": Scoring.sort_key(level_id),
	}


func start_retro(poles: int, rings: int, timer_on: bool) -> void:
	session = {
		"mode": "retro",
		"level": 0,
		"name": "Retro - %d pole%s" % [poles, "" if poles == 1 else "s"],
		"colors": 4,
		"poles": poles,
		"rings": rings,
		"size_var": 0.15,
		"chaos": 0.5,
		"spawn": 1,
		"time_limit": 0.0,
		"par": 0.0,
		"board": Scoring.retro_key(poles, rings),
		"timer_on": timer_on,
	}
	goto(SCENE_GAME)


func start_practice(poles: int, rings: int, colors: int) -> void:
	session = {
		"mode": "practice",
		"level": 0,
		"name": "Practice",
		"colors": colors,
		"poles": poles,
		"rings": rings,
		"size_var": 0.2,
		"chaos": 0.6,
		"spawn": 1,
		"time_limit": 0.0,
		"par": 0.0,
		"board": "",
		"sort_poles": false,
	}
	goto(SCENE_GAME)


func retry() -> void:
	if session.is_empty():
		goto(SCENE_MENU)
	else:
		goto(SCENE_GAME)


# --- Display / quality ---------------------------------------------------------------------

func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func apply_display(center: bool) -> void:
	if is_headless() or OS.has_feature("web"):
		return
	var fs: bool = bool(SaveManager.get_setting("fullscreen"))
	if fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var idx: int = clampi(int(SaveManager.get_setting("resolution")), 0, RESOLUTIONS.size() - 1)
	var size: Vector2i = RESOLUTIONS[idx]
	var screen: Vector2i = DisplayServer.screen_get_size()
	if size.x > screen.x or size.y > screen.y:
		size = Vector2i(mini(size.x, screen.x - 40), mini(size.y, screen.y - 80))
	DisplayServer.window_set_size(size)
	if center:
		DisplayServer.window_set_position((screen - size) / 2)


## Resolutions that fit on the current screen (always includes the first).
func available_resolutions() -> Array:
	if is_headless() or OS.has_feature("web"):
		return [RESOLUTIONS[0]]
	var screen: Vector2i = DisplayServer.screen_get_size()
	var out: Array = []
	for r in RESOLUTIONS:
		var v: Vector2i = r
		if v.x <= screen.x and v.y <= screen.y:
			out.append(v)
	if out.is_empty():
		out.append(RESOLUTIONS[0])
	return out


func apply_quality() -> void:
	var q: int = int(SaveManager.get_setting("quality"))
	var vp: Viewport = get_tree().root
	match q:
		0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		1:
			vp.msaa_3d = Viewport.MSAA_2X
		_:
			vp.msaa_3d = Viewport.MSAA_4X
