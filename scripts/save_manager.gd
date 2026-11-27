extends Node
## Persistent save data (JSON in user://). Handles missing, corrupted and
## outdated saves: corrupt files are set aside as .corrupt and the backup
## (.bak) is tried before falling back to defaults.

const Scoring = preload("res://scripts/scoring.gd")

signal coins_changed(total: int)
signal settings_changed

const SAVE_PATH := "user://ring_shift_save.json"
const BACKUP_PATH := "user://ring_shift_save.bak"
const CORRUPT_PATH := "user://ring_shift_save.corrupt"
const SAVE_VERSION := 2
const MAX_SCORES_PER_BOARD := 10

var data: Dictionary = {}
## "new", "ok", "recovered" (from backup/defaults after corruption) or "migrated"
var load_status: String = "new"

var _save_timer: Timer


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.6
	_save_timer.timeout.connect(save)
	add_child(_save_timer)
	load_data()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


static func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"player_name": "Player",
		"coins": 0,
		"owned_colors": ["red", "blue", "green", "yellow"],
		"equipped": ["red", "blue", "green", "yellow"],
		"unlocked_levels": 1,
		"stats": {"games_played": 0, "games_won": 0, "failed_attempts": 0, "rings_placed": 0},
		"failed_by_board": {},
		"scores": {},
		"settings": {
			"master_volume": 0.8,
			"sfx_volume": 1.0,
			"music_volume": 0.5,
			"music_track": 0,
			"window_shake": true,
			"shake_sensitivity": 1.0,
			"shake_max": 1.0,
			"quality": 2,
			"fullscreen": false,
			"resolution": 0,
			"vfx": true,
			"camera_shake": true,
			"alt_keys": true,
		},
	}


# --- Load / save ------------------------------------------------------------

func load_data() -> void:
	data = default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		load_status = "new"
		return
	var parsed: Variant = _read_json(SAVE_PATH)
	if parsed == null:
		# Corrupted: keep the broken file for inspection, try the backup.
		DirAccess.copy_absolute(SAVE_PATH, CORRUPT_PATH)
		push_warning("RingShift: save file corrupted, trying backup")
		parsed = _read_json(BACKUP_PATH)
		load_status = "recovered"
		if parsed == null:
			push_warning("RingShift: backup unusable, starting with defaults")
			return
	else:
		load_status = "ok"
	var loaded: Dictionary = parsed
	var old_version: int = int(loaded.get("version", 0))
	_merge_loaded(loaded)
	if old_version < SAVE_VERSION and load_status == "ok":
		load_status = "migrated"
	data["version"] = SAVE_VERSION
	_sanitize()


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text: String = f.get_as_text()
	f.close()
	var result: Variant = JSON.parse_string(text)
	if result is Dictionary:
		return result
	return null


## Copies known keys from the loaded dictionary into data, coercing types.
func _merge_loaded(loaded: Dictionary) -> void:
	for key in ["player_name"]:
		if loaded.has(key) and loaded[key] is String:
			data[key] = loaded[key]
	for key in ["coins", "unlocked_levels"]:
		if loaded.has(key) and (loaded[key] is float or loaded[key] is int):
			data[key] = int(loaded[key])
	for key in ["owned_colors", "equipped"]:
		if loaded.has(key) and loaded[key] is Array:
			var arr: Array = []
			for v in loaded[key]:
				if v is String:
					arr.append(v)
			data[key] = arr
	if loaded.has("stats") and loaded["stats"] is Dictionary:
		for k in data["stats"].keys():
			if loaded["stats"].has(k):
				data["stats"][k] = int(loaded["stats"][k])
	if loaded.has("failed_by_board") and loaded["failed_by_board"] is Dictionary:
		for k in loaded["failed_by_board"].keys():
			data["failed_by_board"][str(k)] = int(loaded["failed_by_board"][k])
	if loaded.has("scores") and loaded["scores"] is Dictionary:
		for k in loaded["scores"].keys():
			var arr: Array = []
			if loaded["scores"][k] is Array:
				for rec in loaded["scores"][k]:
					if rec is Dictionary and rec.has("time"):
						arr.append(rec)
			data["scores"][str(k)] = arr
	if loaded.has("settings") and loaded["settings"] is Dictionary:
		var defaults: Dictionary = data["settings"]
		for k in defaults.keys():
			if not loaded["settings"].has(k):
				continue
			var lv: Variant = loaded["settings"][k]
			var dv: Variant = defaults[k]
			if dv is bool and lv is bool:
				defaults[k] = lv
			elif dv is int and (lv is float or lv is int):
				defaults[k] = int(lv)
			elif dv is float and (lv is float or lv is int):
				defaults[k] = float(lv)


## Repairs impossible values (unknown colors, out-of-range settings, etc.).
func _sanitize() -> void:
	var Shop_ = load("res://scripts/shop_manager.gd")
	var valid_ids: Array = Shop_.color_ids()
	var owned: Array = []
	for id in data["owned_colors"]:
		if valid_ids.has(id) and not owned.has(id):
			owned.append(id)
	for id in ["red", "blue", "green", "yellow"]:
		if not owned.has(id):
			owned.append(id)
	data["owned_colors"] = owned
	var eq: Array = data["equipped"]
	var fixed: Array = []
	var defaults: Array = ["red", "blue", "green", "yellow"]
	for i in range(4):
		var id: String = eq[i] if i < eq.size() else defaults[i]
		if not owned.has(id) or fixed.has(id):
			id = ""
			for cand in owned:
				if not fixed.has(cand):
					id = cand
					break
		fixed.append(id)
	data["equipped"] = fixed
	data["coins"] = maxi(0, int(data["coins"]))
	data["unlocked_levels"] = clampi(int(data["unlocked_levels"]), 1, Scoring.level_count())
	var s: Dictionary = data["settings"]
	for k in ["master_volume", "sfx_volume", "music_volume"]:
		s[k] = clampf(float(s[k]), 0.0, 1.0)
	s["shake_sensitivity"] = clampf(float(s["shake_sensitivity"]), 0.1, 3.0)
	s["shake_max"] = clampf(float(s["shake_max"]), 0.1, 1.0)
	s["quality"] = clampi(int(s["quality"]), 0, 2)
	s["resolution"] = maxi(0, int(s["resolution"]))
	var name_str: String = str(data["player_name"]).strip_edges()
	data["player_name"] = name_str.substr(0, 16) if name_str != "" else "Player"
	for board in data["scores"].keys():
		var arr: Array = data["scores"][board]
		Scoring.sort_records(Scoring.board_kind(str(board)), arr)
		if arr.size() > MAX_SCORES_PER_BOARD:
			arr.resize(MAX_SCORES_PER_BOARD)


func save() -> bool:
	var tmp: String = SAVE_PATH + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("RingShift: cannot write save file")
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, BACKUP_PATH)
		DirAccess.remove_absolute(SAVE_PATH)
	var err: int = DirAccess.rename_absolute(tmp, SAVE_PATH)
	if err != OK:
		# Fallback: write directly.
		var f2: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(JSON.stringify(data, "\t"))
		f2.close()
	return true


func save_soon() -> void:
	if _save_timer != null:
		_save_timer.start()


## Wipes everything (used by Settings > Reset Progress).
func reset_all() -> void:
	data = default_data()
	save()
	coins_changed.emit(0)
	settings_changed.emit()


# --- Settings ----------------------------------------------------------------

func get_setting(key: String) -> Variant:
	return data["settings"].get(key)


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	settings_changed.emit()
	save_soon()


# --- Player / progress ---------------------------------------------------------

func player_name() -> String:
	return str(data["player_name"])


func set_player_name(n: String) -> void:
	var t: String = n.strip_edges().substr(0, 16)
	data["player_name"] = t if t != "" else "Player"
	save_soon()


func coins() -> int:
	return int(data["coins"])


func add_coins(n: int) -> void:
	data["coins"] = maxi(0, coins() + n)
	coins_changed.emit(coins())
	save_soon()


func spend_coins(n: int) -> bool:
	if coins() < n:
		return false
	data["coins"] = coins() - n
	coins_changed.emit(coins())
	save_soon()
	return true


func unlocked_levels() -> int:
	return int(data["unlocked_levels"])


func unlock_level(level_id: int) -> void:
	var v: int = clampi(level_id, 1, Scoring.level_count())
	if v > unlocked_levels():
		data["unlocked_levels"] = v
		save_soon()


func add_stat(key: String, amount: int = 1) -> void:
	data["stats"][key] = int(data["stats"].get(key, 0)) + amount
	save_soon()


# --- Colors ---------------------------------------------------------------------

func owned_colors() -> Array:
	return data["owned_colors"]


func owns_color(id: String) -> bool:
	return data["owned_colors"].has(id)


func add_owned_color(id: String) -> void:
	if not owns_color(id):
		data["owned_colors"].append(id)
		save_soon()


func equipped(slot: int) -> String:
	return str(data["equipped"][clampi(slot, 0, 3)])


func set_equipped_slots(slots: Array) -> void:
	data["equipped"] = slots
	save_soon()


# --- Scores ------------------------------------------------------------------------

func get_scores(board: String) -> Array:
	if not data["scores"].has(board):
		return []
	return data["scores"][board]


func best_record(board: String) -> Dictionary:
	var arr: Array = get_scores(board)
	if arr.is_empty():
		return {}
	return arr[0]


## Inserts a record, keeps the board sorted and trimmed.
## Returns {"rank": index or -1, "is_best": bool}
func insert_score(board: String, record: Dictionary) -> Dictionary:
	var kind: String = Scoring.board_kind(board)
	if not data["scores"].has(board):
		data["scores"][board] = []
	var arr: Array = data["scores"][board]
	var was_best: bool = arr.is_empty() or Scoring.is_better(kind, record, arr[0])
	arr.append(record)
	Scoring.sort_records(kind, arr)
	var rank: int = -1
	for i in range(arr.size()):
		if arr[i].get("id", "") == record["id"]:
			rank = i
			break
	if arr.size() > MAX_SCORES_PER_BOARD:
		arr.resize(MAX_SCORES_PER_BOARD)
		if rank >= MAX_SCORES_PER_BOARD:
			rank = -1
	save_soon()
	return {"rank": rank, "is_best": was_best and rank == 0}


func failed_attempts(board: String) -> int:
	return int(data["failed_by_board"].get(board, 0))


func add_failed_attempt(board: String) -> void:
	data["failed_by_board"][board] = failed_attempts(board) + 1
	add_stat("failed_attempts")
