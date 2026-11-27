extends Control
## Local leaderboard viewer. Sort boards rank by fastest time, retro boards by
## highest score. Boards are fetched through App.score_backend so an online
## backend could be swapped in later.

const Scoring = preload("res://scripts/scoring.gd")
const UIKit = preload("res://scripts/ui_kit.gd")

var _list: VBoxContainer
var _title: Label
var _tab: String = "sort"
var _board: String = "sort_L1"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 60)
	m.add_theme_constant_override("margin_top", 30)
	m.add_theme_constant_override("margin_bottom", 30)
	add_child(m)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	m.add_child(root)
	root.add_child(UIKit.label("HIGH SCORES", 64, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER))
	root.add_child(UIKit.choice_row(["sort", "retro"], _tab, _on_tab, ["Color Sort (fastest time)", "Retro (best score)"]))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)
	# Board selector on the left
	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(340, 0)
	_selector = side
	scroll.custom_minimum_size = Vector2(340, 0)
	scroll.add_child(side)
	body.add_child(scroll)
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	panel.add_child(pv)
	_title = UIKit.label("", 30, UIKit.CREAM)
	pv.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	pv.add_child(_list)
	root.add_child(UIKit.button("Back", func(): App.goto(App.SCENE_MENU), Vector2(0, 54)))
	_rebuild_selector()
	_show_board(_board)


var _selector: VBoxContainer


func _on_tab(v: Variant) -> void:
	_tab = str(v)
	_board = "sort_L1" if _tab == "sort" else Scoring.retro_key(2, 12)
	_rebuild_selector()
	_show_board(_board)


func _rebuild_selector() -> void:
	for c in _selector.get_children():
		c.queue_free()
	for key in Scoring.all_board_keys():
		var k: String = str(key)
		if Scoring.board_kind(k) != _tab:
			continue
		var count: int = SaveManager.get_scores(k).size()
		var b: Button = UIKit.button("%s  (%d)" % [Scoring.board_label(k), count], func(): _show_board(k), Vector2(0, 44))
		b.add_theme_font_size_override("font_size", 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_selector.add_child(b)


func _show_board(key: String) -> void:
	_board = key
	_title.text = Scoring.board_label(key)
	for c in _list.get_children():
		c.queue_free()
	var rows: Array = App.score_backend.fetch(key, 10)
	var kind: String = Scoring.board_kind(key)
	if rows.is_empty():
		_list.add_child(UIKit.spacer(10))
		_list.add_child(UIKit.label("No records yet - go set one!", 24, UIKit.MUTED))
		return
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 6)
	_list.add_child(grid)
	for h in ["#", "Player", "Time" if kind == "sort" else "Score (time)", "Date"]:
		grid.add_child(UIKit.label(str(h), 18, UIKit.MUTED))
	var i: int = 1
	for rec in rows:
		var d: Dictionary = rec
		var value: String = Scoring.format_time(float(d["time"]))
		if kind != "sort":
			value = "%d  (%s)" % [int(d.get("score", 0)), Scoring.format_time(float(d["time"]))]
		var date_s: String = str(d.get("date", "")).replace("T", "  ").substr(0, 16)
		var col: Color = UIKit.YELLOW if i == 1 else UIKit.CREAM
		grid.add_child(UIKit.label(str(i), 22, col))
		grid.add_child(UIKit.label(str(d.get("name", "Player")).substr(0, 16), 22, col))
		grid.add_child(UIKit.label(value, 22, col))
		grid.add_child(UIKit.label(date_s, 20, UIKit.MUTED))
		i += 1
