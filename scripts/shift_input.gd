extends Node
## Independent LEFT SHIFT / RIGHT SHIFT detection using InputEventKey.location
## (KEY_LOCATION_LEFT = 1, KEY_LOCATION_RIGHT = 2). Numeric values are used so
## the script still parses on engine builds where the enum names differ.
## Optional alternate keys (A/Left arrow, D/Right arrow) can be enabled in
## Settings for keyboards/platforms that do not report Shift location.

signal pump_pressed(side: int)   # side: -1 = left, +1 = right
signal pump_released(side: int)

const LOC_LEFT := 1
const LOC_RIGHT := 2

var left_down: bool = false
var right_down: bool = false
## True once a Shift event with a real left/right location has been seen.
var location_supported: bool = false

var _src: Dictionary = {"shift_l": false, "shift_r": false, "alt_l": false, "alt_r": false}
var _unknown_sides: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


func release_all() -> void:
	for k in _src.keys():
		_src[k] = false
	_unknown_sides.clear()
	_recompute()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.echo:
		return
	if k.keycode == KEY_SHIFT or k.physical_keycode == KEY_SHIFT:
		_handle_shift(k)
	elif bool(SaveManager.get_setting("alt_keys")):
		var code: int = k.physical_keycode
		if code == KEY_A or code == KEY_LEFT:
			_src["alt_l"] = k.pressed
			_recompute()
		elif code == KEY_D or code == KEY_RIGHT:
			_src["alt_r"] = k.pressed
			_recompute()


func _handle_shift(k: InputEventKey) -> void:
	var raw: Variant = k.get("location")
	var loc: int = 0
	if raw != null:
		loc = int(raw)
	if loc == LOC_LEFT:
		location_supported = true
		_src["shift_l"] = k.pressed
	elif loc == LOC_RIGHT:
		location_supported = true
		_src["shift_r"] = k.pressed
	else:
		# Platform did not report a side: assign presses to whichever side is free.
		if k.pressed:
			var side: int = -1
			if _src["shift_l"] and not _src["shift_r"]:
				side = 1
			_unknown_sides.append(side)
			_src["shift_l" if side == -1 else "shift_r"] = true
		else:
			if _unknown_sides.is_empty():
				_src["shift_l"] = false
				_src["shift_r"] = false
			else:
				var s: int = int(_unknown_sides.pop_back())
				_src["shift_l" if s == -1 else "shift_r"] = false
	_recompute()


func _recompute() -> void:
	var new_left: bool = bool(_src["shift_l"]) or bool(_src["alt_l"])
	var new_right: bool = bool(_src["shift_r"]) or bool(_src["alt_r"])
	if new_left != left_down:
		left_down = new_left
		if left_down:
			pump_pressed.emit(-1)
		else:
			pump_released.emit(-1)
	if new_right != right_down:
		right_down = new_right
		if right_down:
			pump_pressed.emit(1)
		else:
			pump_released.emit(1)


func is_down(side: int) -> bool:
	return left_down if side < 0 else right_down
