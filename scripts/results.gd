extends Control
## Results screen shown after a round ends.

const Scoring = preload("res://scripts/scoring.gd")
const UIKit = preload("res://scripts/ui_kit.gd")

var _coins_label: Label
var _coins_target: int = 0
var _coins_shown: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg: MenuBackground = MenuBackground.new()
	add_child(bg)
	var r: Dictionary = App.last_result
	if r.is_empty():
		App.goto(App.SCENE_MENU)
		return
	_build(r)


func _process(delta: float) -> void:
	if _coins_label != null and _coins_shown < float(_coins_target):
		_coins_shown = minf(float(_coins_target), _coins_shown + maxf(1.0, float(_coins_target)) * delta * 1.2)
		_coins_label.text = "+%d coins" % int(_coins_shown)


func _build(r: Dictionary) -> void:
	var mode: String = str(r["mode"])
	var completed: bool = bool(r["completed"])
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var head: String = "LEVEL CLEARED!" if completed else "TIME UP"
	var head_col: Color = UIKit.GOOD if completed else UIKit.BAD
	if mode != "sort":
		head = "ALL RINGS PLACED!" if completed else "RUN COMPLETE"
		head_col = UIKit.GOOD if completed else UIKit.YELLOW
	vb.add_child(UIKit.label(head, 60, head_col, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UIKit.label(str(r["name"]), 26, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if mode == "sort" and completed:
		var rating: String = str(r["rating"])
		var rl: Label = UIKit.label("Rating: %s" % rating, 44, _rating_color(rating), HORIZONTAL_ALIGNMENT_CENTER)
		vb.add_child(rl)
	vb.add_child(UIKit.spacer(4))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	_row(grid, "Status", "Completed" if completed else "Not completed")
	_row(grid, "Time", Scoring.format_time(float(r["time"])))
	_row(grid, "Rings placed", "%d / %d" % [int(r["placed"]), int(r["total"])])
	_row(grid, "Score", str(int(r["score"])))
	var old_best: Dictionary = r["old_best"]
	if mode == "sort":
		if completed:
			if old_best.is_empty():
				_row(grid, "Best time", "First clear!")
			else:
				var diff: float = float(r["time"]) - float(old_best["time"])
				var txt: String = "%s  (%s%.2fs)" % [Scoring.format_time(float(old_best["time"])), "+" if diff >= 0.0 else "-", absf(diff)]
				_row(grid, "Previous best", txt)
			if bool(r["new_best"]):
				_row(grid, "", "NEW PERSONAL BEST!", UIKit.YELLOW)
			_row(grid, "Par time", Scoring.format_time(float(r["par"])))
		else:
			_row(grid, "Failed attempts", str(int(r["failed_attempts"])))
	else:
		if old_best.is_empty():
			_row(grid, "Best score", "First run!")
		else:
			_row(grid, "Previous best", "%d" % int(old_best["score"]))
		if bool(r["new_best"]):
			_row(grid, "", "NEW BEST!", UIKit.YELLOW)
	if int(r["rank"]) >= 0:
		_row(grid, "Leaderboard", "Rank #%d on this board" % (int(r["rank"]) + 1))
	_coins_target = int(r["coins"])
	_coins_label = UIKit.label("+0 coins", 40, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_coins_label)
	if bool(r["unlocked_next"]):
		vb.add_child(UIKit.label("New level unlocked: Level %d" % (int(r["level"]) + 1), 24, UIKit.TEAL, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UIKit.spacer(6))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var retry: Button = UIKit.accent_button("Retry", func(): App.retry(), UIKit.CORAL)
	retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(retry)
	if mode == "sort" and completed and int(r["level"]) < Scoring.level_count():
		var nxt: Button = UIKit.accent_button("Next level", func(): App.start_sort(int(r["level"]) + 1), UIKit.TEAL.darkened(0.2))
		nxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nxt)
	var menu: Button = UIKit.button("Main menu", func(): App.goto(App.SCENE_MENU))
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(menu)
	UIKit.stagger_in([panel])


func _row(grid: GridContainer, key: String, value: String, color: Color = UIKit.CREAM) -> void:
	var k: Label = UIKit.label(key, 24, UIKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	k.custom_minimum_size = Vector2(260, 0)
	grid.add_child(k)
	grid.add_child(UIKit.label(value, 26, color))


func _rating_color(r: String) -> Color:
	match r:
		"S":
			return Color("ffd54a")
		"A":
			return UIKit.GOOD
		"B":
			return UIKit.TEAL
	return UIKit.MUTED
