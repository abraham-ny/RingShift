extends RefCounted
## UI helpers: shared theme (retro-toy palette) and widget builders.
## Use via: const UIKit = preload("res://scripts/ui_kit.gd")

const BG_DARK := Color("06284d")
const PANEL := Color("0b5a9c")
const PANEL_LIGHT := Color("1a86d6")
const OCEAN := Color("1aa7ec")
const GOLD := Color("ffb52e")
const YELLOW := Color("ffd23f")
const CORAL := Color("ff6b57")
const TEAL := Color("1fd1b8")
const CREAM := Color("ffffff")
const MUTED := Color("bfe3ff")
const GOOD := Color("62f0a0")
const BAD := Color("ff7b7b")

const FONT_PATH := "res://assets/fonts/ui_font.ttf"


static func box(color: Color, radius: int = 14, border: Color = Color(0, 0, 0, 0), border_w: int = 0, pad: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.border_color = border
	sb.content_margin_left = pad + 6
	sb.content_margin_right = pad + 6
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func build_theme() -> Theme:
	var t: Theme = Theme.new()
	if ResourceLoader.exists(FONT_PATH):
		var f: Resource = load(FONT_PATH)
		if f is Font:
			t.default_font = f
	t.default_font_size = 26
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(st, "Button", none)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("d6e4ef"))
	t.set_color("font_outline_color", "Button", Color("0a4f87"))
	t.set_constant("outline_size", "Button", 6)
	t.set_font_size("font_size", "Button", 28)
	t.set_color("font_color", "Label", CREAM)
	t.set_stylebox("panel", "PanelContainer", box(Color(PANEL, 0.93), 36, Color("bfeaff"), 4, 18))
	t.set_stylebox("panel", "Panel", box(Color(PANEL, 0.93), 36, Color("bfeaff"), 4, 18))
	t.set_stylebox("slider", "HSlider", box(BG_DARK, 12, Color("bfeaff"), 2, 4))
	t.set_stylebox("grabber_area", "HSlider", box(GOLD, 12, Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(YELLOW, 12, Color(0, 0, 0, 0), 0, 4))
	t.set_color("font_color", "CheckBox", CREAM)
	t.set_color("font_color", "CheckButton", CREAM)
	t.set_stylebox("normal", "OptionButton", box(PANEL_LIGHT, 40, Color("bfeaff"), 3))
	t.set_stylebox("hover", "OptionButton", box(PANEL_LIGHT.lightened(0.15), 40, Color.WHITE, 3))
	t.set_stylebox("pressed", "OptionButton", box(PANEL_LIGHT.lightened(0.1), 40, Color.WHITE, 3))
	t.set_stylebox("normal", "LineEdit", box(BG_DARK, 40, Color("bfeaff"), 3))
	t.set_stylebox("focus", "LineEdit", box(BG_DARK, 40, YELLOW, 3))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, 20, Color("bfeaff"), 3, 6))
	return t


static func label(text: String, size: int = 22, color: Color = CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	return l


static func gloss(b: Button, color: Color) -> Button:
	var face: GlossFace = GlossFace.new()
	b.add_child(face)
	face.setup(b, color)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = false
	return b


static func button(text: String, callback: Callable, min_size: Vector2 = Vector2(0, 56), color: Color = OCEAN) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_size.x, maxf(min_size.y, 56.0))
	b.pressed.connect(func(): _press(callback))
	b.mouse_entered.connect(func(): AudioManager.hover())
	return gloss(b, color)


static func _press(callback: Callable) -> void:
	AudioManager.click()
	callback.call()


static func accent_button(text: String, callback: Callable, color: Color, min_size: Vector2 = Vector2(0, 60)) -> Button:
	return button(text, callback, min_size, color)


static func spacer(h: float = 8.0) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## Fullscreen dim background + centered panel. Returns the panel's VBoxContainer.
## overlay is added to `parent`; free it with overlay.queue_free().
static func make_modal(parent: Node, title: String, width: float = 640.0) -> Dictionary:
	var overlay: Control = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0.02, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	if title != "":
		vb.add_child(label(title, 36, YELLOW, HORIZONTAL_ALIGNMENT_CENTER))
	parent.add_child(overlay)
	# pop-in animation
	panel.pivot_offset = Vector2(width * 0.5, 120)
	panel.scale = Vector2(0.9, 0.9)
	overlay.modulate.a = 0.0
	var tw: Tween = overlay.create_tween().set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.15)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return {"overlay": overlay, "box": vb}


## Slide-in animation for a list of controls (staggered).
static func stagger_in(controls: Array, from_x: float = -60.0, delay: float = 0.04) -> void:
	var i: int = 0
	for c in controls:
		var ctl: Control = c
		ctl.modulate.a = 0.0
		var tw: Tween = ctl.create_tween()
		tw.tween_interval(delay * i)
		tw.tween_property(ctl, "modulate:a", 1.0, 0.2)
		i += 1


## Row of exclusive toggle buttons. on_change.call(value) fires when the selection changes.
static func choice_row(values: Array, current: Variant, on_change: Callable, labels: Array = []) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var group: ButtonGroup = ButtonGroup.new()
	for i in range(values.size()):
		var v: Variant = values[i]
		var b: Button = Button.new()
		b.text = str(labels[i]) if i < labels.size() else str(v)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(72, 52)
		b.button_pressed = (v == current)
		b.pressed.connect(_choice_pressed.bind(on_change, v))
		b.mouse_entered.connect(func(): AudioManager.hover())
		gloss(b, OCEAN)
		row.add_child(b)
	return row


static func _choice_pressed(on_change: Callable, v: Variant) -> void:
	AudioManager.click()
	on_change.call(v)


## Labelled row: caption on the left, control on the right.
static func form_row(caption: String, control: Control, caption_width: float = 190.0) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var l: Label = label(caption, 22, CREAM)
	l.custom_minimum_size = Vector2(caption_width, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row
