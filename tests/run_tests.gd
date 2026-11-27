extends SceneTree
## Headless self-test. Run from the project folder:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exits with code 0 when everything passes, 1 otherwise.
## Covers: scoring/sort order, save round-trip + corruption recovery, shop
## purchase/equip, independent Shift-key state, window-shake math, and a
## physics smoke test (rings stay inside the chamber, pole threading detected).

const Scoring = preload("res://scripts/scoring.gd")
const C = preload("res://scripts/constants.gd")

var _fails: int = 0
var _checks: int = 0


func check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  PASS  ", label)
	else:
		_fails += 1
		print("  FAIL  ", label)


func _initialize() -> void:
	await process_frame
	var sm: Node = root.get_node("SaveManager")
	var shop: Node = root.get_node("Shop")
	var shift: Node = root.get_node("ShiftInput")
	print("== scoring ==")
	test_scoring()
	print("== save ==")
	test_save(sm)
	print("== shop ==")
	test_shop(sm, shop)
	print("== shift keys ==")
	test_shift(shift)
	print("== window shake ==")
	test_window_shake()
	print("== physics ==")
	await test_physics()
	print("")
	print("%d checks, %d failed" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func test_scoring() -> void:
	var recs: Array = [
		{"time": 41.2, "score": 0, "id": "a"}, {"time": 30.5, "score": 0, "id": "b"}, {"time": 55.0, "score": 0, "id": "c"}]
	Scoring.sort_records("sort", recs)
	check(recs[0]["id"] == "b" and recs[2]["id"] == "c", "sort boards order fastest first")
	var retro: Array = [
		{"time": 50.0, "score": 800, "id": "a"}, {"time": 70.0, "score": 1200, "id": "b"}, {"time": 40.0, "score": 800, "id": "c"}]
	Scoring.sort_records("retro", retro)
	check(retro[0]["id"] == "b" and retro[1]["id"] == "c", "retro boards order by score then time")
	check(Scoring.rating_for(30.0, 60.0) == "S" and Scoring.rating_for(100.0, 60.0) == "C", "rating thresholds")
	check(Scoring.format_time(65.5) == "1:05.50", "time formatting")
	check(Scoring.coins_for_sort(1, true, 6, "S") > Scoring.coins_for_sort(1, true, 6, "C"), "better rating earns more coins")


func test_save(sm: Node) -> void:
	var backup: Dictionary = sm.data.duplicate(true)
	sm.data = sm.default_data()
	sm.add_coins(123)
	sm.add_owned_color("gold")
	var rec: Dictionary = Scoring.make_record("Tester", "sort", "sort_L1", 33.3, 900)
	sm.insert_score("sort_L1", rec)
	check(sm.save(), "save writes file")
	sm.data = sm.default_data()
	sm.load_data()
	check(sm.coins() == 123, "coins persist")
	check(sm.owns_color("gold"), "purchased color persists")
	check(sm.get_scores("sort_L1").size() == 1, "high score persists")
	# Corruption: garbage main file, valid backup
	var f: FileAccess = FileAccess.open(sm.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	sm.load_data()
	check(sm.load_status == "recovered", "corrupted save detected")
	check(sm.coins() >= 0, "game still starts with recovered/default data")
	# Outdated save: missing most keys
	f = FileAccess.open(sm.SAVE_PATH, FileAccess.WRITE)
	f.store_string('{"coins": 40}')
	f.close()
	sm.load_data()
	check(sm.coins() == 40 and sm.get_setting("master_volume") != null, "outdated save is migrated with defaults")
	# Leaderboard ordering and trimming
	sm.data = sm.default_data()
	for t in [50.0, 20.0, 35.0, 10.0]:
		sm.insert_score("sort_L2", Scoring.make_record("T", "sort", "sort_L2", t, 0))
	var arr: Array = sm.get_scores("sort_L2")
	check(float(arr[0]["time"]) == 10.0 and float(arr[3]["time"]) == 50.0, "leaderboard stays sorted after inserts")
	sm.data = backup
	sm.save()


func test_shop(sm: Node, shop: Node) -> void:
	var backup: Dictionary = sm.data.duplicate(true)
	sm.data = sm.default_data()
	sm.data["coins"] = 50
	check(not bool(shop.buy("gold")["ok"]), "cannot buy gold with 50 coins")
	sm.data["coins"] = 1000
	var res: Dictionary = shop.buy("gold")
	check(bool(res["ok"]) and sm.coins() == 700, "buying gold deducts price")
	check(not bool(shop.buy("gold")["ok"]), "cannot buy twice")
	shop.equip(0, "gold")
	check(sm.equipped(0) == "gold", "equip to slot 0")
	shop.equip(1, "gold")
	check(sm.equipped(1) == "gold" and sm.equipped(0) != "gold", "equipping a used color swaps slots (no duplicates)")
	sm.data = backup
	sm.save()


func _key(location: int, pressed: bool) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = pressed
	e.set("location", location)
	return e


func test_shift(shift: Node) -> void:
	shift.release_all()
	shift._input(_key(1, true))
	check(shift.left_down and not shift.right_down, "left shift alone")
	shift._input(_key(2, true))
	check(shift.left_down and shift.right_down, "both shifts held together")
	shift._input(_key(1, false))
	check(not shift.left_down and shift.right_down, "release left keeps right")
	shift._input(_key(2, false))
	check(not shift.left_down and not shift.right_down, "all released")
	shift._input(_key(2, true))
	check(shift.right_down and not shift.left_down, "right shift alone")
	shift.release_all()
	check(not shift.right_down, "release_all clears state (focus loss)")


func test_window_shake() -> void:
	var ws: WindowShake = WindowShake.new()
	ws.enabled = true
	ws.sensitivity = 1.0
	ws.max_intensity = 1.0
	var hits: Array = []
	ws.shaken.connect(func(d, i): hits.append(i))
	# Stationary window: nothing
	for i in range(30):
		ws.process_position(Vector2i(100, 100), 1.0 / 60.0)
	check(hits.is_empty(), "stationary window produces no shake")
	# Gentle slow drag
	var x: int = 100
	for i in range(60):
		x += 3
		ws.process_position(Vector2i(x, 100), 1.0 / 60.0)
	var gentle: float = ws.current_intensity
	# Violent back-and-forth
	hits.clear()
	for i in range(60):
		x += 60 if (i / 4) % 2 == 0 else -60
		ws.process_position(Vector2i(x, 100), 1.0 / 60.0)
	check(hits.size() > 0, "fast back-and-forth emits shake impulses")
	check(ws.current_intensity > gentle, "violent shaking is stronger than gentle dragging")
	# Disabled
	ws.enabled = false
	hits.clear()
	for i in range(30):
		x += 80 if (i / 3) % 2 == 0 else -80
		ws.process_position(Vector2i(x, 100), 1.0 / 60.0)
	check(hits.is_empty(), "disabled setting suppresses shaking")
	ws.free()
	check(WindowShake.detect_support() == false, "unsupported (headless) environment reports not supported")


func test_physics() -> void:
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var chamber: Chamber = Chamber.new()
	world.add_child(chamber)
	chamber.build_poles(2, [])
	var water: WaterSystem = WaterSystem.new()
	world.add_child(water)
	var rings: Array = []
	for i in range(20):
		var r: Ring = Ring.new()
		r.setup(i % 2, "red" if i % 2 == 0 else "blue", 0.44, float(i))
		world.add_child(r)
		r.global_position = Vector3(-4.5 + float(i % 10), 2.0 + float(i / 10) * 1.2, 0.0)
		rings.append(r)
	water.rings = rings
	# Simulate 6 seconds of alternating pumping through the real input path.
	var shift: Node = root.get_node("ShiftInput")
	for step in range(720):
		if step % 60 == 0:
			shift.release_all()
			shift._input(_key(1 if (step / 60) % 2 == 0 else 2, true))
		await physics_frame
	shift.release_all()
	var inside: int = 0
	for r2 in rings:
		var p: Vector3 = (r2 as Ring).global_position
		if absf(p.x) < C.HALF_W and p.y > -0.1 and p.y < C.HEIGHT + 0.1 and absf(p.z) < C.HALF_D:
			inside += 1
	check(inside == rings.size(), "all 20 rings stay inside the chamber after pumping (%d/20)" % inside)
	# Threading detection: place a flat ring directly over pole 0
	var tr: Ring = rings[0]
	tr.global_position = Vector3(float(chamber.pole_xs[0]), 2.0, 0.0)
	tr.basis = Basis.IDENTITY
	check(tr.check_threaded(chamber.pole_xs) == 0, "flat ring centered on pole counts as threaded")
	tr.global_position = Vector3(float(chamber.pole_xs[0]) + 1.5, 2.0, 0.0)
	check(tr.check_threaded(chamber.pole_xs) == -1, "ring beside pole is not threaded")
	tr.global_position = Vector3(float(chamber.pole_xs[0]), 2.0, 0.0)
	tr.basis = Basis(Vector3.RIGHT, PI * 0.5)
	check(tr.check_threaded(chamber.pole_xs) == -1, "vertical ring is not threaded")
	world.queue_free()
