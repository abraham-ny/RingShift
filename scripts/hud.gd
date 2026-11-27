class_name Hud
extends Control
## In-game HUD built entirely from code: top strip (score / timer / rings),
## bottom strip (LEFT SHIFT / RIGHT SHIFT indicators), pause + restart,
## countdown overlay, toasts, pause menu and the practice-mode panel.

const UIKit = preload("res://scripts/ui_kit.gd")

signal pause_requested
signal resume_requested
signal restart_requested
signal menu_requested
signal finish_requested
signal practice_changed(poles: int, rings: int, colors: int)

var _top_left: Label
var _top_mid: Label
var _top_right: Label
var _sub_mid: Label
var _coins_label: Label
var _count_label: Label
var _toast_label: Label
var _key_l: PanelContainer
var _key_r: PanelContainer
var _key_l_label: Label
var _key_r_label: Label
var _pause_overlay: Control = null
var _pause_btn: Button
var _is_practice: bool = false
var _practice_panel: PanelContainer
var _practice_body: VBoxContainer
var _p_poles: int = 2
var _p_rings: int = 10
var _p_colors: int = 2
var _rings_val_label: Label
var _toast_tween: Tween
var _l_tween: Tween
var _r_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_strips()
	_build_key_indicators()
	_build_center()
	ShiftInput.pump_pressed.connect(_on_pump_pressed)
	ShiftInput.pump_released.connect(_on_pump_released)


func _outlined(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Color("0a4f87"))
	l.add_theme_constant_override("outline_size", 8)
	return l


func _build_strips() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 18
	row.offset_right = -18
	row.offset_top = 6
	row.offset_bottom = 54
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_top_left = _outlined(UIKit.label("", 24, UIKit.CREAM))
	_top_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_left.size_flags_stretch_ratio = 1.0
	_top_left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_top_left)
	var mid: VBoxContainer = VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", -4)
	row.add_child(mid)
	_top_mid = _outlined(UIKit.label("0:00", 38, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER))
	mid.add_child(_top_mid)
	_top_right = _outlined(UIKit.label("", 24, UIKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT))
	_top_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_top_right)
	# Secondary line below the strip: sub-label centered (best time / coins)
	_sub_mid = _outlined(UIKit.label("", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_sub_mid.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sub_mid.offset_left = -300
	_sub_mid.offset_right = 300
	_sub_mid.offset_top = 56
	_sub_mid.offset_bottom = 82
	add_child(_sub_mid)
	_coins_label = _outlined(UIKit.label("", 20, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT))
	_coins_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_coins_label.offset_left = -400
	_coins_label.offset_right = -18
	_coins_label.offset_top = 58
	_coins_label.offset_bottom = 84
	add_child(_coins_label)
	# Pause / restart buttons in the top-left under the strip
	var btns: HBoxContainer = HBoxContainer.new()
	btns.position = Vector2(14, 60)
	btns.add_theme_constant_override("separation", 8)
	add_child(btns)
	_pause_btn = UIKit.button("Pause  [Esc]", func(): pause_requested.emit(), Vector2(170, 56))
	_pause_btn.add_theme_font_size_override("font_size", 20)
	btns.add_child(_pause_btn)
	var rb: Button = UIKit.button("Restart  [R]", func(): restart_requested.emit(), Vector2(170, 56))
	rb.add_theme_font_size_override("font_size", 20)
	btns.add_child(rb)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	rb.focus_mode = Control.FOCUS_NONE


func _build_key_indicators() -> void:
	var l: Dictionary = _make_key("LEFT SHIFT", "<<")
	var r: Dictionary = _make_key("RIGHT SHIFT", ">>")
	_key_l = l["panel"]
	_key_l_label = l["label"]
	_key_r = r["panel"]
	_key_r_label = r["label"]
	_key_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_key_l.offset_left = 18
	_key_l.offset_bottom = -6
	_key_l.offset_top = -52
	_key_l.offset_right = 230
	_key_r.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_key_r.offset_left = -230
	_key_r.offset_bottom = -6
	_key_r.offset_top = -52
	_key_r.offset_right = -18
	add_child(_key_l)
	add_child(_key_r)
	for k in [_key_l, _key_r]:
		var kc: Control = k
		kc.pivot_offset = Vector2(106, 23)
	var hint: Label = _outlined(UIKit.label("Pump the water with LEFT / RIGHT SHIFT   -   hold both to churn   -   drag the window to shake", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -44
	hint.offset_bottom = -12
	hint.offset_left = 240
	hint.offset_right = -240
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	_set_key_visual(_key_l, _key_l_label, false)
	_set_key_visual(_key_r, _key_r_label, false)


func _make_key(text: String, arrows: String) -> Dictionary:
	var pc: PanelContainer = PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb: Label = UIKit.label("%s  %s" % [text, arrows] if arrows == "<<" else "%s  %s" % [arrows, text], 20, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(lb)
	return {"panel": pc, "label": lb}


func _set_key_visual(panel: PanelContainer, lb: Label, down: bool) -> void:
	if down:
		panel.add_theme_stylebox_override("panel", UIKit.box(UIKit.GOLD, 40, Color.WHITE, 4, 4))
		lb.add_theme_color_override("font_color", Color.WHITE)
	else:
		panel.add_theme_stylebox_override("panel", UIKit.box(UIKit.OCEAN, 40, Color("bfeaff"), 3, 4))
		lb.add_theme_color_override("font_color", UIKit.CREAM)


func _on_pump_pressed(side: int) -> void:
	var p: PanelContainer = _key_l if side < 0 else _key_r
	var lb: Label = _key_l_label if side < 0 else _key_r_label
	_set_key_visual(p, lb, true)
	var tw: Tween = create_tween()
	tw.tween_property(p, "scale", Vector2(0.92, 0.88), 0.05)
	tw.tween_property(p, "scale", Vector2(0.96, 0.94), 0.08)
	if side < 0:
		_l_tween = tw
	else:
		_r_tween = tw


func _on_pump_released(side: int) -> void:
	var p: PanelContainer = _key_l if side < 0 else _key_r
	var lb: Label = _key_l_label if side < 0 else _key_r_label
	_set_key_visual(p, lb, false)
	var tw: Tween = create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_center() -> void:
	_count_label = UIKit.label("", 140, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_count_label.set_anchors_preset(Control.PRESET_CENTER)
	_count_label.offset_left = -400
	_count_label.offset_right = 400
	_count_label.offset_top = -120
	_count_label.offset_bottom = 120
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.add_theme_color_override("font_outline_color", UIKit.BG_DARK)
	_count_label.add_theme_constant_override("outline_size", 14)
	_count_label.pivot_offset = Vector2(400, 120)
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count_label)
	_toast_label = UIKit.label("", 34, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -400
	_toast_label.offset_right = 400
	_toast_label.offset_top = 150
	_toast_label.offset_bottom = 200
	_toast_label.add_theme_color_override("font_outline_color", UIKit.BG_DARK)
	_toast_label.add_theme_constant_override("outline_size", 8)
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_label)


# --- Public API ----------------------------------------------------------------------------------

func configure(session: Dictionary) -> void:
	_is_practice = str(session["mode"]) == "practice"
	_p_poles = int(session["poles"])
	_p_rings = int(session["rings"])
	_p_colors = int(session["colors"])
	if _is_practice:
		_build_practice_panel()
	_top_left.text = str(session["name"])


func set_timer(text: String, color: Color = UIKit.YELLOW) -> void:
	_top_mid.text = text
	_top_mid.add_theme_color_override("font_color", color)


func set_left(text: String) -> void:
	_top_left.text = text


func set_right(text: String) -> void:
	_top_right.text = text


func set_sub(text: String) -> void:
	_sub_mid.text = text


func set_coins(text: String) -> void:
	_coins_label.text = text


func show_countdown(text: String) -> void:
	_count_label.text = text
	_count_label.modulate.a = 1.0
	_count_label.scale = Vector2(1.5, 1.5)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_count_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_count_label, "modulate:a", 0.0, 0.55).set_delay(0.4)


func toast(text: String, color: Color = UIKit.CREAM) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_label.position.y = 150.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.8).set_delay(0.9)


func set_pause_label(paused: bool) -> void:
	_pause_btn.text = "Resume  [Esc]" if paused else "Pause  [Esc]"


func show_pause_menu(can_finish: bool) -> void:
	if _pause_overlay != null:
		return
	var m: Dictionary = UIKit.make_modal(self, "PAUSED", 480.0)
	_pause_overlay = m["overlay"]
	var box: VBoxContainer = m["box"]
	box.add_child(UIKit.accent_button("Resume", func(): resume_requested.emit(), UIKit.TEAL.darkened(0.2)))
	box.add_child(UIKit.button("Restart", func(): restart_requested.emit()))
	if can_finish:
		box.add_child(UIKit.button("Finish and see results", func(): finish_requested.emit()))
	box.add_child(UIKit.button("Quit to menu", func(): menu_requested.emit()))


func hide_pause_menu() -> void:
	if _pause_overlay != null:
		_pause_overlay.queue_free()
		_pause_overlay = null


# --- Practice panel ----------------------------------------------------------------------------------

func _build_practice_panel() -> void:
	if _practice_panel != null:
		return
	_practice_panel = PanelContainer.new()
	_practice_panel.position = Vector2(14, 126)
	_practice_panel.custom_minimum_size = Vector2(250, 0)
	add_child(_practice_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_practice_panel.add_child(vb)
	var toggle: Button = UIKit.button("PRACTICE OPTIONS  [Tab]", _toggle_practice_body, Vector2(0, 36))
	toggle.add_theme_font_size_override("font_size", 17)
	toggle.focus_mode = Control.FOCUS_NONE
	vb.add_child(toggle)
	_practice_body = VBoxContainer.new()
	_practice_body.add_theme_constant_override("separation", 6)
	vb.add_child(_practice_body)
	_rings_val_label = UIKit.label("Rings: %d" % _p_rings, 18)
	_practice_body.add_child(_rings_val_label)
	var sl: HSlider = HSlider.new()
	sl.min_value = 1
	sl.max_value = 30
	sl.step = 1
	sl.value = _p_rings
	sl.custom_minimum_size = Vector2(0, 24)
	sl.focus_mode = Control.FOCUS_NONE
	sl.value_changed.connect(_on_rings_slider)
	_practice_body.add_child(sl)
	_practice_body.add_child(UIKit.label("Poles", 18))
	_practice_body.add_child(_choice_row([1, 2, 3, 4], _p_poles, func(v): _on_poles(v)))
	_practice_body.add_child(UIKit.label("Colors", 18))
	_practice_body.add_child(_choice_row([1, 2, 3, 4], _p_colors, func(v): _on_colors(v)))
	_practice_body.add_child(UIKit.accent_button("Reset rings", func(): _emit_practice(), UIKit.CORAL, Vector2(0, 42)))
	_practice_body.add_child(UIKit.label("F9: simulate a window shake", 16, UIKit.MUTED))


func _toggle_practice_body() -> void:
	if _practice_body != null:
		_practice_body.visible = not _practice_body.visible
		_practice_panel.reset_size()


func _unhandled_key_input(event: InputEvent) -> void:
	if _is_practice and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_TAB:
		_toggle_practice_body()
		get_viewport().set_input_as_handled()


func _choice_row(values: Array, current: int, cb: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for v in values:
		var val: int = v
		var b: Button = UIKit.button(str(val), func(): cb.call(val), Vector2(52, 38))
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = (val == current)
		b.set_meta("value", val)
		row.add_child(b)
	return row


func _refresh_row(row: HBoxContainer, current: int) -> void:
	for c in row.get_children():
		var b: Button = c
		b.set_pressed_no_signal(int(b.get_meta("value")) == current)


func _on_rings_slider(v: float) -> void:
	_p_rings = int(v)
	_rings_val_label.text = "Rings: %d" % _p_rings
	_emit_practice()


func _on_poles(v: int) -> void:
	_p_poles = v
	_sync_rows()
	_emit_practice()


func _on_colors(v: int) -> void:
	_p_colors = v
	_sync_rows()
	_emit_practice()


func _sync_rows() -> void:
	var rows: Array = []
	for c in _practice_body.get_children():
		if c is HBoxContainer:
			rows.append(c)
	if rows.size() >= 2:
		_refresh_row(rows[0], _p_poles)
		_refresh_row(rows[1], _p_colors)


func _emit_practice() -> void:
	practice_changed.emit(_p_poles, _p_rings, _p_colors)
