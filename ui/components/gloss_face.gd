class_name GlossFace
extends Control

var base: Color = Color("1aa7ec")
var _btn: Button
var _body: StyleBoxFlat = StyleBoxFlat.new()
var _shade: StyleBoxFlat = StyleBoxFlat.new()
var _shine: StyleBoxFlat = StyleBoxFlat.new()


func setup(btn: Button, color: Color) -> void:
	_btn = btn
	base = color
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shine.bg_color = Color(1, 1, 1, 0.38)
	_body.set_border_width_all(3)
	for s in [_body, _shade, _shine]:
		(s as StyleBoxFlat).set_corner_radius_all(200)
	for sig in [btn.mouse_entered, btn.mouse_exited, btn.button_down, btn.button_up, btn.toggled]:
		sig.connect(func(_a = null): queue_redraw())
	btn.resized.connect(func():
		btn.pivot_offset = btn.size * 0.5
		queue_redraw())
	btn.mouse_entered.connect(_pop.bind(1.06))
	btn.mouse_exited.connect(_pop.bind(1.0))
	btn.button_down.connect(_pop.bind(0.94))
	btn.button_up.connect(_pop.bind(1.04 if btn.is_hovered() else 1.0))


func _pop(s: float) -> void:
	if _btn.disabled:
		return
	var tw: Tween = _btn.create_tween()
	tw.tween_property(_btn, "scale", Vector2(s, s), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var c: Color = base
	var picked: bool = _btn.toggle_mode and _btn.button_pressed
	var down: bool = _btn.is_hovered() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if picked:
		c = Color("ffb52e")
	elif _btn.disabled:
		c = Color("6b8aa3")
	elif down:
		c = base.darkened(0.18)
	elif _btn.is_hovered():
		c = base.lightened(0.18)
	var w: float = size.x
	var h: float = size.y
	var lift: float = 5.0 if not down else 2.0
	_shade.bg_color = c.darkened(0.45)
	draw_style_box(_shade, Rect2(0, lift, w, h - lift))
	_body.bg_color = c
	_body.border_color = c.lightened(0.55)
	var top: float = 3.0 if down else 0.0
	draw_style_box(_body, Rect2(0, top, w, h - lift - 1.0))
	var bh: float = (h - lift) * 0.42
	draw_style_box(_shine, Rect2(h * 0.28, top + 5.0, maxf(w - h * 0.56, 4.0), bh))
