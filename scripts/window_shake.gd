class_name WindowShake
extends Node
## Detects the user physically dragging the OS window by polling
## DisplayServer.window_get_position(). In-game mouse movement is never used.
##
## Pipeline: position delta -> velocity (px/s, smoothed) -> acceleration,
## direction reversals -> intensity 0..1 -> `shaken` signal (rate limited).
## Disabled automatically on web, headless, fullscreen/maximized windows and
## whenever the window is resized (resizing from the left/top edge moves the
## origin and must not count as shaking).

signal shaken(direction: Vector2, intensity: float)

const SPEED_FULL := 3200.0        # px/s that maps to intensity 1.0 at sensitivity 1
const DEADZONE := 140.0           # px/s below which movement is ignored
const MIN_INTERVAL := 0.07        # cooldown between impulses (seconds)
const REVERSAL_WINDOW := 0.7

var enabled: bool = true
var sensitivity: float = 1.0
var max_intensity: float = 1.0

## False on web/headless: the feature is then fully inert.
var supported: bool = false
var smoothed_velocity: Vector2 = Vector2.ZERO
var smoothed_accel: Vector2 = Vector2.ZERO
var current_intensity: float = 0.0

var _last_pos: Vector2i = Vector2i.ZERO
var _last_size: Vector2i = Vector2i.ZERO
var _have_last: bool = false
var _cooldown: float = 0.0
var _reversals: Array = []          # timestamps of recent direction reversals
var _clock: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _moved_total: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	supported = detect_support()
	reload_settings()
	SaveManager.settings_changed.connect(reload_settings)
	set_process(supported)


static func detect_support() -> bool:
	if OS.has_feature("web"):
		return false
	var name_str: String = DisplayServer.get_name()
	if name_str == "headless":
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS) and not OS.has_feature("windows") and not OS.has_feature("macos") and not OS.has_feature("linuxbsd"):
		return false
	return true


func reload_settings() -> void:
	enabled = bool(SaveManager.get_setting("window_shake"))
	sensitivity = float(SaveManager.get_setting("shake_sensitivity"))
	max_intensity = float(SaveManager.get_setting("shake_max"))


func reset_tracking() -> void:
	_have_last = false
	smoothed_velocity = Vector2.ZERO
	smoothed_accel = Vector2.ZERO
	_prev_vel = Vector2.ZERO
	_reversals.clear()


func _process(delta: float) -> void:
	if not supported:
		return
	var win: int = DisplayServer.MAIN_WINDOW_ID
	var mode: int = DisplayServer.window_get_mode(win)
	var pos: Vector2i = DisplayServer.window_get_position(win)
	var size: Vector2i = DisplayServer.window_get_size(win)
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_MINIMIZED:
		reset_tracking()
		return
	var resized: bool = _have_last and size != _last_size
	_last_size = size
	if resized:
		# Origin may have moved because of a resize; resynchronize silently.
		_last_pos = pos
		return
	process_position(pos, delta)


## Feed one position sample. Public so tests / simulations can drive it.
func process_position(pos: Vector2i, delta: float) -> void:
	_clock += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if not _have_last or delta <= 0.0 or delta > 0.25:
		_last_pos = pos
		_have_last = true
		return
	var d: Vector2 = Vector2(pos - _last_pos)
	_last_pos = pos
	# Window y grows downward; physics uses y up.
	d.y = -d.y
	var vel: Vector2 = d / delta
	var blend: float = 1.0 - exp(-delta * 18.0)
	_prev_vel = smoothed_velocity
	smoothed_velocity = smoothed_velocity.lerp(vel, blend)
	smoothed_accel = smoothed_accel.lerp((smoothed_velocity - _prev_vel) / delta, 1.0 - exp(-delta * 12.0))
	var speed: float = smoothed_velocity.length()
	var dead: float = DEADZONE / maxf(sensitivity, 0.1)
	# Direction reversal while moving: back-and-forth shaking.
	if speed > dead * 2.0 and _prev_vel.length() > dead * 2.0 and smoothed_velocity.dot(_prev_vel) < 0.0:
		_reversals.append(_clock)
	while not _reversals.is_empty() and _clock - float(_reversals[0]) > REVERSAL_WINDOW:
		_reversals.pop_front()
	if not enabled:
		current_intensity = 0.0
		return
	if speed < dead:
		current_intensity = move_toward(current_intensity, 0.0, delta * 3.0)
		return
	var base: float = clampf((speed - dead) * sensitivity / SPEED_FULL, 0.0, 1.0)
	var reversal_boost: float = clampf(float(_reversals.size()) * 0.18, 0.0, 0.6)
	var accel_boost: float = clampf(smoothed_accel.length() * sensitivity / 90000.0, 0.0, 0.4)
	var target: float = clampf(base + reversal_boost + accel_boost * base, 0.0, 1.0) * max_intensity
	current_intensity = lerpf(current_intensity, target, 1.0 - exp(-delta * 10.0))
	if _cooldown > 0.0:
		return
	# Gentle drags fire less often, violent shaking more often.
	_cooldown = lerpf(0.16, MIN_INTERVAL, current_intensity)
	# The water lags behind the window: it is flung opposite to the motion.
	var dir: Vector2 = -smoothed_velocity.normalized()
	if smoothed_accel.length() > 4000.0:
		dir = (-smoothed_accel).normalized().lerp(dir, 0.5).normalized()
	shaken.emit(dir, current_intensity)
