extends RefCounted
## Scoring rules, level definitions, board keys and record sorting.
## Pure static helpers (no state) so an online backend can reuse them later.
## Use via: const Scoring = preload("res://scripts/scoring.gd")

# chaos: 0 = rings start flat, 1 = fully random orientations
# spawn: 0 = settled near the bottom, 1 = scattered mid-water, 2 = dropped from the top
# size_var: 0..1 ring size variation
const LEVELS: Array = [
	{"id": 1, "name": "Starter", "colors": 2, "rings": 6, "size_var": 0.0, "chaos": 0.0, "spawn": 0, "time_limit": 120.0, "par": 60.0},
	{"id": 2, "name": "Rookie", "colors": 2, "rings": 8, "size_var": 0.25, "chaos": 0.2, "spawn": 0, "time_limit": 120.0, "par": 70.0},
	{"id": 3, "name": "Trio", "colors": 3, "rings": 9, "size_var": 0.3, "chaos": 0.3, "spawn": 1, "time_limit": 150.0, "par": 90.0},
	{"id": 4, "name": "Tumble", "colors": 2, "rings": 12, "size_var": 0.4, "chaos": 0.7, "spawn": 1, "time_limit": 150.0, "par": 95.0},
	{"id": 5, "name": "Mixer", "colors": 3, "rings": 12, "size_var": 0.6, "chaos": 0.7, "spawn": 1, "time_limit": 180.0, "par": 115.0},
	{"id": 6, "name": "Quad", "colors": 4, "rings": 12, "size_var": 0.6, "chaos": 0.8, "spawn": 2, "time_limit": 210.0, "par": 135.0},
	{"id": 7, "name": "Chaos", "colors": 4, "rings": 16, "size_var": 0.8, "chaos": 1.0, "spawn": 2, "time_limit": 240.0, "par": 160.0},
	{"id": 8, "name": "Master", "colors": 4, "rings": 20, "size_var": 1.0, "chaos": 1.0, "spawn": 2, "time_limit": 300.0, "par": 210.0},
]

const RETRO_RING_OPTIONS: Array = [8, 12, 16, 20]
const RETRO_POLE_OPTIONS: Array = [1, 2, 3]


static func level_count() -> int:
	return LEVELS.size()


static func get_level(level_id: int) -> Dictionary:
	var idx: int = clampi(level_id, 1, LEVELS.size()) - 1
	return LEVELS[idx]


# --- Board keys -------------------------------------------------------------

static func sort_key(level_id: int) -> String:
	return "sort_L%d" % level_id


static func retro_key(poles: int, rings: int) -> String:
	return "retro_p%d_r%d" % [poles, rings]


static func board_kind(key: String) -> String:
	return "sort" if key.begins_with("sort_") else "retro"


static func board_label(key: String) -> String:
	if key.begins_with("sort_L"):
		var id: int = int(key.substr(6))
		var lv: Dictionary = get_level(id)
		return "Color Sort - L%d %s" % [id, lv["name"]]
	if key.begins_with("retro_"):
		var parts: PackedStringArray = key.split("_")
		var p: String = parts[1].substr(1)
		var r: String = parts[2].substr(1)
		return "Retro - %s pole%s, %s rings" % [p, "" if p == "1" else "s", r]
	return key


static func all_board_keys() -> Array:
	var keys: Array = []
	for lv in LEVELS:
		var d: Dictionary = lv
		keys.append(sort_key(int(d["id"])))
	for p in RETRO_POLE_OPTIONS:
		for r in RETRO_RING_OPTIONS:
			keys.append(retro_key(int(p), int(r)))
	return keys


# --- Records ----------------------------------------------------------------

static func make_record(player: String, mode: String, board: String, time_sec: float, score: int) -> Dictionary:
	return {
		"id": "%d_%d" % [Time.get_ticks_usec(), randi() % 100000],
		"name": player,
		"mode": mode,
		"config": board,
		"time": snappedf(time_sec, 0.001),
		"score": score,
		"date": Time.get_datetime_string_from_system(),
	}


## Dictionary suitable for sending to a future online leaderboard.
static func to_submission_payload(record: Dictionary) -> Dictionary:
	return {
		"board": record.get("config", ""),
		"player": record.get("name", "Player"),
		"time": record.get("time", 0.0),
		"score": record.get("score", 0),
		"date": record.get("date", ""),
		"client_version": 1,
	}


## true when record a ranks better than record b on this board kind.
static func is_better(kind: String, a: Dictionary, b: Dictionary) -> bool:
	var ta: float = float(a.get("time", 0.0))
	var tb: float = float(b.get("time", 0.0))
	if kind == "sort":
		return ta < tb
	var sa: int = int(a.get("score", 0))
	var sb: int = int(b.get("score", 0))
	if sa != sb:
		return sa > sb
	return ta < tb


static func sort_records(kind: String, records: Array) -> void:
	records.sort_custom(func(a, b): return is_better(kind, a, b))


# --- Rating, score and coins -------------------------------------------------

static func rating_for(elapsed: float, par: float) -> String:
	if par <= 0.0:
		return "C"
	var ratio: float = elapsed / par
	if ratio <= 0.6:
		return "S"
	if ratio <= 0.85:
		return "A"
	if ratio <= 1.1:
		return "B"
	return "C"


static func sort_score(placed: int, total: int, elapsed: float, limit: float, completed: bool) -> int:
	var s: int = placed * 100
	if completed:
		s += 250 + int(maxf(0.0, limit - elapsed) * 5.0)
	return s


static func coins_for_sort(level_id: int, completed: bool, placed: int, rating: String) -> int:
	if not completed:
		return placed / 2
	var bonus: int = 3
	match rating:
		"S":
			bonus = 25
		"A":
			bonus = 15
		"B":
			bonus = 8
	return 10 + level_id * 5 + bonus + placed


static func coins_for_retro(placed: int) -> int:
	return placed


static func format_time(seconds: float) -> String:
	var s: float = maxf(0.0, seconds)
	var m: int = int(s) / 60
	var rem: float = s - float(m * 60)
	return "%d:%05.2f" % [m, rem]


static func format_time_short(seconds: float) -> String:
	var t: int = int(ceilf(maxf(0.0, seconds)))
	return "%d:%02d" % [t / 60, t % 60]
