extends Control
## Main menu: Play (quick start), Game Modes, Practice, Retro, Ranked / Time
## Attack, Shop, High Scores, Settings, Credits, Exit. Mode setup dialogs are
## modal overlays built from code.

const Scoring = preload("res://scripts/scoring.gd")
const UIKit = preload("res://scripts/ui_kit.gd")

var _coins_label: Label
var _modal: Control = null
var _buttons: Array = []
var _title: Label

# Remembered choices for the setup dialogs
var _retro_poles: int = 2
var _retro_rings: int = 12
var _retro_timer: bool = false
var _prac_poles: int = 2
var _prac_rings: int = 10
var _prac_colors: int = 2


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music()
	var bg: MenuBackground = MenuBackground.new()
	add_child(bg)
	_build_title()
	_build_buttons()
	_build_footer()
	SaveManager.coins_changed.connect(_on_coins)
	_on_coins(SaveManager.coins())
	UIKit.stagger_in(_buttons)


func _build_title() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -420
	box.offset_right = 420
	box.offset_top = 14
	add_child(box)
	_title = UIKit.label("RING SHIFT", 124, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_title.add_theme_color_override("font_outline_color", Color("0a4f87"))
	_title.add_theme_constant_override("outline_size", 28)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_title.add_theme_constant_override("shadow_offset_y", 8)
	box.add_child(_title)
	box.add_child(UIKit.label("Pump the water.  Shift the rings.  Sort them all.", 24, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER))
	var tw: Tween = create_tween().set_loops()
	_title.pivot_offset = Vector2(420, 60)
	tw.tween_property(_title, "scale", Vector2(1.02, 1.02), 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_title, "scale", Vector2(1.0, 1.0), 1.6).set_trans(Tween.TRANS_SINE)


func _build_buttons() -> void:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 230
	add_child(center)
	var grid: HBoxContainer = HBoxContainer.new()
	grid.add_theme_constant_override("separation", 28)
	center.add_child(grid)
	var left: VBoxContainer = VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	grid.add_child(left)
	grid.add_child(right)
	var sz: Vector2 = Vector2(380, 60)
	var next_level: int = clampi(SaveManager.unlocked_levels(), 1, Scoring.level_count())
	_add(left, UIKit.accent_button("PLAY  (Level %d)" % next_level, _quick_play, UIKit.CORAL, Vector2(380, 70)))
	_add(left, UIKit.button("Game Modes", _open_modes, sz))
	_add(left, UIKit.button("Practice", _open_practice, sz))
	_add(left, UIKit.button("Retro Mode", _open_retro, sz))
	_add(left, UIKit.button("Ranked / Time Attack", _open_ranked, sz))
	_add(right, UIKit.accent_button("Shop", func(): App.goto(App.SCENE_SHOP), UIKit.TEAL.darkened(0.15), Vector2(380, 70)))
	_add(right, UIKit.button("High Scores", func(): App.goto(App.SCENE_SCORES), sz))
	_add(right, UIKit.button("Settings", func(): App.goto(App.SCENE_SETTINGS), sz))
	_add(right, UIKit.button("Soundtrack", _open_soundtrack, sz))
	_add(right, UIKit.button("Credits", _open_credits, sz))
	_add(right, UIKit.button("Exit", func(): App.quit_game(), sz))


func _add(parent: Node, b: Button) -> void:
	parent.add_child(b)
	_buttons.append(b)


func _build_footer() -> void:
	_coins_label = UIKit.label("", 28, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	_coins_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_coins_label.offset_left = -360
	_coins_label.offset_right = -24
	_coins_label.offset_top = 18
	add_child(_coins_label)
	var hint: Label = UIKit.label("LEFT SHIFT / RIGHT SHIFT pump the water   -   F11 fullscreen", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -44
	hint.offset_bottom = -12
	add_child(hint)
	var who: Label = UIKit.label("Player: %s" % SaveManager.player_name(), 20, UIKit.MUTED)
	who.position = Vector2(24, 22)
	add_child(who)


func _on_coins(total: int) -> void:
	if _coins_label != null:
		_coins_label.text = "%d coins" % total


# --- Modals -----------------------------------------------------------------------------------------

func _open_modal(title: String, width: float = 700.0) -> VBoxContainer:
	_close_modal()
	var m: Dictionary = UIKit.make_modal(self, title, width)
	_modal = m["overlay"]
	return m["box"]


func _close_modal() -> void:
	if _modal != null and is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null


func _close_button(box: VBoxContainer, text: String = "Back") -> void:
	box.add_child(UIKit.button(text, _close_modal))


func _quick_play() -> void:
	var lvl: int = clampi(SaveManager.unlocked_levels(), 1, Scoring.level_count())
	App.start_sort(lvl)


func _open_modes() -> void:
	var box: VBoxContainer = _open_modal("GAME MODES", 760.0)
	box.add_child(_mode_card("COLOR SORT  -  Ranked / Time Attack", "Sort every ring onto the pole of its color before time runs out. Fastest times make the leaderboard and earn coins.", UIKit.CORAL, _open_ranked))
	box.add_child(_mode_card("NORMAL RETRO", "The classic toy. No sorting, no countdown - just thread as many rings onto 1, 2 or 3 poles as you can.", UIKit.YELLOW.darkened(0.15), _open_retro))
	box.add_child(_mode_card("PRACTICE", "Unlimited experimenting. Choose rings, colors and poles, and play with the water pressure.", UIKit.TEAL.darkened(0.2), _open_practice))
	_close_button(box)


func _mode_card(title: String, desc: String, color: Color, cb: Callable) -> Control:
	var b: Button = UIKit.accent_button("", cb, color, Vector2(0, 110))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 46
	vb.offset_right = -46
	vb.offset_top = 8
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t: Label = UIKit.label(title, 26, Color.WHITE)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d: Label = UIKit.label(desc, 18, Color(1, 1, 1, 0.9))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	vb.add_child(d)
	b.add_child(vb)
	return b


func _open_ranked() -> void:
	var box: VBoxContainer = _open_modal("COLOR SORT  -  SELECT LEVEL", 880.0)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	var unlocked: int = SaveManager.unlocked_levels()
	for lv in Scoring.LEVELS:
		var d: Dictionary = lv
		var id: int = int(d["id"])
		var best: Dictionary = SaveManager.best_record(Scoring.sort_key(id))
		var txt: String = "L%d  %s\n%d rings, %d colors" % [id, d["name"], d["rings"], d["colors"]]
		if id > unlocked:
			txt = "L%d  LOCKED\nBeat level %d" % [id, id - 1]
		elif not best.is_empty():
			txt += "\nBest %s" % Scoring.format_time(float(best["time"]))
		else:
			txt += "\nNo time yet"
		var b: Button = UIKit.button(txt, func(): App.start_sort(id), Vector2(196, 100))
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = id > unlocked
		grid.add_child(b)
	_close_button(box)


func _open_retro() -> void:
	var box: VBoxContainer = _open_modal("NORMAL RETRO", 700.0)
	box.add_child(UIKit.label("Thread rings onto the poles. No color rules, no countdown.", 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UIKit.form_row("Poles", UIKit.choice_row(Scoring.RETRO_POLE_OPTIONS, _retro_poles, func(v): _retro_poles = int(v))))
	box.add_child(UIKit.form_row("Rings", UIKit.choice_row(Scoring.RETRO_RING_OPTIONS, _retro_rings, func(v): _retro_rings = int(v))))
	var cb: CheckButton = CheckButton.new()
	cb.text = "Show stopwatch"
	cb.button_pressed = _retro_timer
	cb.toggled.connect(func(on): _retro_timer = on)
	box.add_child(UIKit.form_row("Timer", cb))
	box.add_child(UIKit.accent_button("START", func(): App.start_retro(_retro_poles, _retro_rings, _retro_timer), UIKit.CORAL))
	_close_button(box)


func _open_practice() -> void:
	var box: VBoxContainer = _open_modal("PRACTICE", 700.0)
	box.add_child(UIKit.label("No countdown. Change everything again inside the game.", 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UIKit.form_row("Poles", UIKit.choice_row([1, 2, 3, 4], _prac_poles, func(v): _prac_poles = int(v))))
	box.add_child(UIKit.form_row("Rings", UIKit.choice_row([4, 8, 12, 20, 30], _prac_rings, func(v): _prac_rings = int(v))))
	box.add_child(UIKit.form_row("Colors", UIKit.choice_row([1, 2, 3, 4], _prac_colors, func(v): _prac_colors = int(v))))
	box.add_child(UIKit.accent_button("START", func(): App.start_practice(_prac_poles, _prac_rings, _prac_colors), UIKit.TEAL.darkened(0.2)))
	_close_button(box)


func _open_soundtrack() -> void:
	var box: VBoxContainer = _open_modal("SOUNDTRACK", 760.0)
	box.add_child(SoundtrackPanel.new())
	_close_button(box)


func _open_credits() -> void:
	var box: VBoxContainer = _open_modal("CREDITS", 760.0)
	var lines: Array = [
		"RING SHIFT  -  made for GitHub Game Off 2026 (theme: SHIFT)",
		"Design, code and procedural art generated in-project.",
		"Music: original soundtrack by the developer.",
		"Font: Fredoka One by Milena B Brandao (SIL Open Font License 1.1).",
		"Built with Godot Engine 4 (MIT License) - godotengine.org",
		"",
				"Inspired by the classic handheld water ring-toss toys.",
	]
	for t in lines:
		var l: Label = UIKit.label(str(t), 20, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	_close_button(box)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		if _modal != null:
			_close_modal()
			get_viewport().set_input_as_handled()
