extends Node
## Game controller for all three modes (Color Sort, Retro, Practice).
## Owns the round lifecycle: setup -> intro countdown -> playing -> ended,
## spawns rings, detects pole placement, runs timers and scoring and hands the
## result to the results screen.
## Root is PROCESS_MODE_ALWAYS so pause input works; the physical world lives
## under a PAUSABLE "World" node so the simulation really stops when paused.

const C = preload("res://scripts/constants.gd")
const Scoring = preload("res://scripts/scoring.gd")
const UIKit = preload("res://scripts/ui_kit.gd")

enum Phase { INTRO, PLAYING, PAUSED, ENDED }

const THREAD_TIME := 0.45
const CAMERA_DIST := 14.0

var session: Dictionary = {}
var phase: int = Phase.INTRO
var elapsed: float = 0.0
var placed: int = 0
var total: int = 0

var world: Node3D
var chamber: Chamber
var water: WaterSystem
var shake: WindowShake
var camera: Camera3D
var hud: Hud
var rings: Array = []
var pole_slots: Array = []

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _intro_left: float = 0.0
var _intro_shown: int = -1
var _cam_shake: float = 0.0
var _bubble_timer: float = 0.5
var _last_tick_sec: int = -1
var _end_timer: float = -1.0
var _end_result: Dictionary = {}
var _paused_from: int = Phase.PLAYING
var _round_counted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	session = App.session
	if session.is_empty():
		# Launched directly (e.g. F6 in the editor): fall back to Color Sort level 1.
		App.start_sort_session_only(1)
		session = App.session
	_build_world()
	_build_ui()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	ShiftInput.pump_pressed.connect(_on_pump_pressed)
	SaveManager.settings_changed.connect(_apply_settings)
	_apply_settings()
	AudioManager.play_music()
	setup_round()


func _exit_tree() -> void:
	get_tree().paused = false
	ShiftInput.release_all()


# --- Scene construction -----------------------------------------------------------------------

func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	chamber = Chamber.new()
	chamber.name = "Chamber"
	world.add_child(chamber)
	water = WaterSystem.new()
	water.name = "Water"
	world.add_child(water)
	water.bind_surface(chamber.water_material)
	water.bubbles_requested.connect(chamber.spawn_bubbles)
	water.splash_requested.connect(_on_splash)
	shake = WindowShake.new()
	shake.name = "WindowShake"
	world.add_child(shake)
	shake.shaken.connect(_on_window_shaken)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.position = Vector3(0.0, 4.0, CAMERA_DIST)
	camera.current = true
	camera.near = 1.0
	camera.far = 80.0
	world.add_child(camera)


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var bg_layer: CanvasLayer = CanvasLayer.new()
	bg_layer.layer = -1
	add_child(bg_layer)
	var bg: MenuBackground = MenuBackground.new()
	bg.in_game = true
	bg_layer.add_child(bg)
	hud = Hud.new()
	layer.add_child(hud)
	hud.pause_requested.connect(toggle_pause)
	hud.resume_requested.connect(toggle_pause)
	hud.restart_requested.connect(restart)
	hud.menu_requested.connect(quit_to_menu)
	hud.finish_requested.connect(_on_finish_requested)
	hud.practice_changed.connect(_on_practice_changed)
	hud.configure(session)


func _fit_camera() -> void:
	if camera == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = maxf(vp.x / maxf(vp.y, 1.0), 0.5)
	var need_h: float = 10.0
	var need_w: float = 13.6
	var d: float = CAMERA_DIST - C.HALF_D
	var fov_h: float = 2.0 * atan(need_h * 0.5 / d)
	var fov_w: float = 2.0 * atan((need_w * 0.5 / aspect) / d)
	camera.fov = rad_to_deg(maxf(fov_h, fov_w))


func _apply_settings() -> void:
	var vfx: bool = bool(SaveManager.get_setting("vfx"))
	if water != null:
		water.vfx = vfx
	if chamber != null:
		chamber.set_vfx(vfx)


# --- Round setup ----------------------------------------------------------------------------------

func setup_round() -> void:
	_clear_rings()
	water.reset()
	shake.reset_tracking()
	var mode: String = str(session["mode"])
	var n_poles: int = int(session["poles"])
	var n_colors: int = int(session["colors"])
	pole_slots.clear()
	var accents: Array = []
	if mode == "sort":
		for i in range(n_poles):
			pole_slots.append(i)
			accents.append(Shop.equipped_color(i))
	chamber.build_poles(n_poles, accents)
	_spawn_rings()
	total = rings.size()
	placed = 0
	elapsed = 0.0
	_end_timer = -1.0
	_end_result = {}
	_last_tick_sec = -1
	_round_counted = false
	water.rings = rings
	if mode == "practice":
		phase = Phase.PLAYING
		_intro_left = 0.0
	elif mode == "retro":
		phase = Phase.INTRO
		_intro_left = 1.2
	else:
		phase = Phase.INTRO
		_intro_left = 3.0
	_intro_shown = -1
	water.enabled = (phase == Phase.PLAYING)
	_update_hud(true)
	var coin_hint: String = ""
	if mode == "sort":
		var lv: int = int(session["level"])
		coin_hint = "Coins up to +%d" % Scoring.coins_for_sort(lv, true, total, "S")
	hud.set_coins(coin_hint)
	get_tree().paused = false
	hud.hide_pause_menu()
	hud.set_pause_label(false)


func _clear_rings() -> void:
	for r in rings:
		if is_instance_valid(r):
			(r as Node).queue_free()
	rings.clear()


func _spawn_rings() -> void:
	var n: int = int(session["rings"])
	var n_colors: int = int(session["colors"])
	var size_var: float = float(session["size_var"])
	var chaos: float = float(session["chaos"])
	var spawn: int = int(session["spawn"])
	var color_ids: Array = Shop.gameplay_color_ids(n_colors)
	var slots: Array = []
	for i in range(n):
		slots.append(i % n_colors)
	slots.shuffle()
	var pole_xs: Array = C.pole_positions(int(session["poles"]))
	var used: Array = []
	for i in range(n):
		var inner: float = snappedf(0.44 + _rng.randf_range(-1.0, 1.0) * 0.08 * size_var, 0.02)
		var pos: Vector3 = _pick_spawn(spawn, pole_xs, used)
		used.append(pos)
		var ring: Ring = Ring.new()
		var slot: int = int(slots[i])
		ring.setup(slot, str(color_ids[slot]), inner, _rng.randf_range(0.0, 100.0))
		world.add_child(ring)
		ring.global_position = pos
		# Orientation: flat at chaos 0, fully random at chaos 1
		var axis: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		if axis.length() < 0.01:
			axis = Vector3.RIGHT
		var q: Quaternion = Quaternion(axis.normalized(), _rng.randf_range(0.0, PI) * chaos)
		ring.basis = Basis(q) * Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		ring.angular_velocity = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.6 * chaos
		ring.hit.connect(_on_ring_hit)
		rings.append(ring)


func _pick_spawn(mode: int, pole_xs: Array, used: Array) -> Vector3:
	var y_lo: float = 0.45
	var y_hi: float = 2.6
	if mode == 1:
		y_lo = 1.0
		y_hi = 6.0
	elif mode == 2:
		y_lo = 4.6
		y_hi = 6.9
	var min_d: float = 1.05
	var best: Vector3 = Vector3(0, 1.0, 0)
	for attempt in range(80):
		var relax: float = 1.0 - float(attempt) / 120.0
		var p: Vector3 = Vector3(
			_rng.randf_range(-C.HALF_W + 0.9, C.HALF_W - 0.9),
			_rng.randf_range(y_lo, y_hi),
			_rng.randf_range(-0.35, 0.35))
		var ok: bool = true
		for px in pole_xs:
			if absf(p.x - float(px)) < 0.95:
				ok = false
				break
		if not ok:
			continue
		for u in used:
			if p.distance_to(u) < min_d * relax:
				ok = false
				break
		best = p
		if ok:
			return p
	return best


# --- Frame loop -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	# Camera shake decay + small parallax drift
	_cam_shake = move_toward(_cam_shake, 0.0, delta * 1.6)
	if camera != null:
		var s: float = _cam_shake * 0.09
		var off: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * s
		var t: float = Time.get_ticks_msec() / 1000.0
		off += Vector3(sin(t * 0.35) * 0.012, cos(t * 0.27) * 0.01, 0.0)
		camera.position = Vector3(0.0, 4.0, CAMERA_DIST) + off
	if phase == Phase.PAUSED:
		return
	match phase:
		Phase.INTRO:
			_process_intro(delta)
		Phase.PLAYING:
			_process_playing(delta)
		Phase.ENDED:
			_process_ended(delta)
	_process_ambient_audio(delta)


func _process_intro(delta: float) -> void:
	_intro_left -= delta
	var mode: String = str(session["mode"])
	var shown: int = int(ceilf(_intro_left))
	if mode == "retro":
		if _intro_shown != 99:
			_intro_shown = 99
			hud.show_countdown("READY")
	elif shown != _intro_shown and shown >= 1:
		_intro_shown = shown
		hud.show_countdown(str(shown))
		AudioManager.play("tick", 0.8, 1.0, 0.0)
	if _intro_left <= 0.0:
		phase = Phase.PLAYING
		water.enabled = true
		hud.show_countdown("GO!")
		AudioManager.play("place", 0.8, 1.4)
		_update_hud(true)


func _process_playing(delta: float) -> void:
	var mode: String = str(session["mode"])
	elapsed += delta
	for r in rings:
		var ring: Ring = r
		if is_instance_valid(ring):
			ring.wrong_flash_cooldown = maxf(0.0, ring.wrong_flash_cooldown - delta)
	_check_poles(delta)
	if mode == "sort":
		var limit: float = float(session["time_limit"])
		var left: float = limit - elapsed
		var sec: int = int(ceilf(left))
		if left <= 10.0 and sec != _last_tick_sec and sec > 0:
			_last_tick_sec = sec
			AudioManager.play("tick", 0.6, 1.3, 0.0)
		if left <= 0.0:
			_finish_round(false)
			return
	_update_hud(false)


func _process_ended(delta: float) -> void:
	if _end_timer < 0.0:
		return
	_end_timer -= delta
	if _end_timer <= 0.0:
		_end_timer = -1.0
		App.last_result = _end_result
		App.goto(App.SCENE_RESULTS)


func _process_ambient_audio(delta: float) -> void:
	_bubble_timer -= delta
	if _bubble_timer <= 0.0:
		var busy: float = maxf(water.pressure_l, water.pressure_r)
		_bubble_timer = _rng.randf_range(0.5, 1.6) * lerpf(1.0, 0.3, busy)
		AudioManager.play_varied("bubble", 3, 0.22 + busy * 0.25, 0.1)


# --- Pole detection ----------------------------------------------------------------------------------

func _check_poles(delta: float) -> void:
	var mode: String = str(session["mode"])
	var xs: Array = chamber.pole_xs
	for r in rings:
		var ring: Ring = r
		if not is_instance_valid(ring):
			continue
		if ring.is_placed():
			# Knocked/lifted clear of the pole tip: release it again
			if ring.global_position.y > C.POLE_HEIGHT + 0.1:
				ring.release_from_pole()
				placed -= 1
			continue
		var idx: int = ring.check_threaded(xs)
		if idx < 0:
			ring.thread_time = 0.0
			continue
		ring.thread_time += delta
		if ring.thread_time < THREAD_TIME:
			continue
		var accepted: bool = true
		if mode == "sort":
			accepted = (ring.color_slot == int(pole_slots[idx]))
		if accepted:
			_place_ring(ring, idx)
			if phase != Phase.PLAYING:
				return
		elif ring.wrong_flash_cooldown <= 0.0:
			ring.wrong_flash_cooldown = 2.5
			AudioManager.play("error", 0.5)
			hud.toast("Wrong pole!", UIKit.BAD)


func _place_ring(ring: Ring, idx: int) -> void:
	ring.place_on_pole(idx, float(chamber.pole_xs[idx]))
	placed += 1
	chamber.pulse_pole(idx)
	AudioManager.play("place", 0.9, 1.0 + 0.04 * float(placed % 8), 0.0)
	AudioManager.play("plink", 0.6, 1.0, 0.0)
	if bool(SaveManager.get_setting("camera_shake")):
		_cam_shake = maxf(_cam_shake, 0.25)
	_update_hud(true)
	if placed >= total:
		var mode: String = str(session["mode"])
		if mode == "practice":
			hud.toast("All rings placed! Hit Reset rings to go again.", UIKit.GOOD)
			AudioManager.play("complete", 0.7)
		else:
			_finish_round(true)


# --- Ending / results ----------------------------------------------------------------------------------

func _finish_round(completed: bool) -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	water.enabled = false
	var mode: String = str(session["mode"])
	var board: String = str(session["board"])
	var level: int = int(session["level"])
	var limit: float = float(session["time_limit"])
	var par: float = float(session["par"])
	var old_best: Dictionary = SaveManager.best_record(board) if board != "" else {}
	var result: Dictionary = {
		"mode": mode,
		"board": board,
		"level": level,
		"name": str(session["name"]),
		"completed": completed,
		"time": elapsed,
		"placed": placed,
		"total": total,
		"limit": limit,
		"par": par,
		"rating": "-",
		"score": 0,
		"coins": 0,
		"old_best": old_best.duplicate(),
		"new_best": false,
		"rank": -1,
		"failed_attempts": 0,
		"unlocked_next": false,
	}
	var coins: int = 0
	if mode == "sort":
		var rating: String = Scoring.rating_for(elapsed, par) if completed else "-"
		result["rating"] = rating
		result["score"] = Scoring.sort_score(placed, total, elapsed, limit, completed)
		coins = Scoring.coins_for_sort(level, completed, placed, rating)
		if completed:
			var rec: Dictionary = Scoring.make_record(SaveManager.player_name(), "sort", board, elapsed, int(result["score"]))
			var sub: Dictionary = App.score_backend.submit(board, rec)
			result["rank"] = int(sub["rank"])
			result["new_best"] = bool(sub["is_best"])
			if level < Scoring.level_count() and level + 1 > SaveManager.unlocked_levels():
				SaveManager.unlock_level(level + 1)
				result["unlocked_next"] = true
			SaveManager.add_stat("games_won")
		else:
			SaveManager.add_failed_attempt(board)
		result["failed_attempts"] = SaveManager.failed_attempts(board)
	else:
		result["score"] = Scoring.sort_score(placed, total, elapsed, 0.0, completed)
		coins = Scoring.coins_for_retro(placed)
		if placed > 0:
			var rec2: Dictionary = Scoring.make_record(SaveManager.player_name(), "retro", board, elapsed, int(result["score"]))
			var sub2: Dictionary = App.score_backend.submit(board, rec2)
			result["rank"] = int(sub2["rank"])
			result["new_best"] = bool(sub2["is_best"])
		if completed:
			SaveManager.add_stat("games_won")
		result["rating"] = "-"
	SaveManager.add_stat("games_played")
	SaveManager.add_stat("rings_placed", placed)
	if coins > 0:
		SaveManager.add_coins(coins)
	result["coins"] = coins
	SaveManager.save()
	_end_result = result
	if completed:
		AudioManager.play("complete", 1.0)
		hud.show_countdown("CLEAR!")
		_cam_shake = 0.4
		_end_timer = 1.6
	else:
		AudioManager.play("fail", 0.9)
		hud.show_countdown("TIME UP")
		_end_timer = 1.4
	_round_counted = true


func _on_finish_requested() -> void:
	# Retro: end the run and show results with the current ring count
	toggle_pause()
	_finish_round(placed >= total)


# --- HUD ------------------------------------------------------------------------------------------------------

func _update_hud(force: bool) -> void:
	var mode: String = str(session["mode"])
	var board: String = str(session["board"])
	var remaining: int = total - placed
	hud.set_right("Remaining: %d" % remaining)
	var best: Dictionary = SaveManager.best_record(board) if board != "" else {}
	var sub: String = ""
	if mode == "sort":
		var limit: float = float(session["time_limit"])
		var left: float = maxf(0.0, limit - elapsed)
		var col: Color = UIKit.YELLOW
		if phase == Phase.INTRO:
			left = limit
		elif left <= 10.0:
			col = UIKit.BAD
		hud.set_timer(Scoring.format_time_short(left), col)
		sub = "Score %d   -   Placed %d/%d   -   Elapsed %s" % [placed * 100, placed, total, Scoring.format_time(elapsed)]
		if not best.is_empty():
			sub += "   -   Best %s" % Scoring.format_time(float(best["time"]))
	elif mode == "retro":
		if bool(session.get("timer_on", false)):
			hud.set_timer(Scoring.format_time(elapsed), UIKit.YELLOW)
		else:
			hud.set_timer("RETRO", UIKit.YELLOW)
		sub = "Score %d   -   Placed %d/%d" % [placed * 100, placed, total]
		if not best.is_empty():
			sub += "   -   Best %d" % int(best["score"])
	else:
		hud.set_timer("PRACTICE", UIKit.TEAL)
		sub = "Threaded %d/%d   -   no timer, no pressure" % [placed, total]
	hud.set_sub(sub)


# --- Input ----------------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_ESCAPE or k.keycode == KEY_P:
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_R and phase != Phase.ENDED:
		restart()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F9 and str(session["mode"]) == "practice" and phase == Phase.PLAYING:
		# Practice-only: simulate a window shake (for testing without moving the window)
		water.apply_shake(Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.6)).normalized(), 0.85)
		_on_window_shaken_fx(0.85)


func toggle_pause() -> void:
	if phase == Phase.ENDED:
		return
	if phase == Phase.PAUSED:
		phase = _paused_from
		get_tree().paused = false
		hud.hide_pause_menu()
		hud.set_pause_label(false)
		AudioManager.set_music_ducked(false)
		AudioManager.click()
	else:
		_paused_from = phase
		phase = Phase.PAUSED
		get_tree().paused = true
		ShiftInput.release_all()
		hud.show_pause_menu(str(session["mode"]) == "retro" and placed > 0)
		hud.set_pause_label(true)
		AudioManager.set_music_ducked(true)
		AudioManager.click()


func restart() -> void:
	if str(session["mode"]) == "sort" and phase == Phase.PLAYING and elapsed > 5.0 and not _round_counted:
		SaveManager.add_failed_attempt(str(session["board"]))
	AudioManager.set_music_ducked(false)
	ShiftInput.release_all()
	setup_round()


func quit_to_menu() -> void:
	if str(session["mode"]) == "sort" and phase in [Phase.PLAYING, Phase.PAUSED] and elapsed > 5.0 and not _round_counted:
		SaveManager.add_failed_attempt(str(session["board"]))
	AudioManager.set_music_ducked(false)
	App.goto(App.SCENE_MENU)


func _on_practice_changed(poles: int, ring_count: int, colors: int) -> void:
	session["poles"] = poles
	session["rings"] = ring_count
	session["colors"] = colors
	setup_round()


# --- Events from systems --------------------------------------------------------------------------------------------------

func _on_pump_pressed(side: int) -> void:
	if phase != Phase.PLAYING:
		return
	water.pump_kick(side)
	AudioManager.play("shift_pump", 0.9, randf_range(0.97, 1.03), 0.05)
	if bool(SaveManager.get_setting("camera_shake")):
		_cam_shake = maxf(_cam_shake, 0.12)


func _on_ring_hit(ring: Ring, other: Node, strength: float, point: Vector3) -> void:
	var vol: float = clampf(strength / 4.0, 0.1, 1.0)
	if other is Ring:
		AudioManager.play_varied("clack", 3, vol * 0.8, 0.04)
		if strength > 5.0 and bool(SaveManager.get_setting("camera_shake")):
			_cam_shake = maxf(_cam_shake, 0.12)
	elif other.is_in_group(C.GROUP_POLES):
		AudioManager.play("plink", vol * 0.7, randf_range(0.9, 1.2), 0.05)
	elif strength > 1.2:
		AudioManager.play("thud", vol * 0.6, randf_range(0.9, 1.1), 0.06)


func _on_splash(pos: Vector3, strength: float) -> void:
	chamber.spawn_splash(pos, strength)
	AudioManager.play("splash", clampf(strength, 0.3, 1.0) * 0.7, 1.0, 0.2)


func _on_window_shaken(dir: Vector2, intensity: float) -> void:
	if phase != Phase.PLAYING:
		return
	water.apply_shake(dir, intensity)
	_on_window_shaken_fx(intensity)


func _on_window_shaken_fx(intensity: float) -> void:
	if intensity > 0.2:
		AudioManager.play("splash", clampf(intensity, 0.2, 1.0) * 0.6, 1.0, 0.25)
	if bool(SaveManager.get_setting("camera_shake")):
		_cam_shake = maxf(_cam_shake, intensity * 0.4)
