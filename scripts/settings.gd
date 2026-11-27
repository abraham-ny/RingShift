extends Control
## Settings: audio, window shake, graphics, display and save management.

const UIKit = preload("res://scripts/ui_kit.gd")

var _res_option: OptionButton
var _name_edit: LineEdit
var _shake_note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 600)
	panel.add_child(scroll)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	scroll.add_child(vb)
	vb.add_child(UIKit.label("SETTINGS", 52, UIKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER))

	vb.add_child(UIKit.label("Player", 26, UIKit.TEAL))
	_name_edit = LineEdit.new()
	_name_edit.text = SaveManager.player_name()
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(0, 44)
	_name_edit.text_changed.connect(func(t): SaveManager.set_player_name(t))
	vb.add_child(UIKit.form_row("Display name", _name_edit))

	vb.add_child(UIKit.label("Audio", 26, UIKit.TEAL))
	vb.add_child(_slider_row("Master volume", "master_volume", 0.0, 1.0, 0.05))
	vb.add_child(_slider_row("Effects volume", "sfx_volume", 0.0, 1.0, 0.05))

	vb.add_child(UIKit.label("Soundtrack", 26, UIKit.TEAL))
	vb.add_child(SoundtrackPanel.new())

	vb.add_child(UIKit.label("Window shaking (desktop only)", 26, UIKit.TEAL))
	vb.add_child(_check_row("Enabled", "window_shake"))
	vb.add_child(_slider_row("Sensitivity", "shake_sensitivity", 0.2, 3.0, 0.1))
	vb.add_child(_slider_row("Max intensity", "shake_max", 0.1, 1.0, 0.05))
	_shake_note = UIKit.label("", 18, UIKit.MUTED)
	_shake_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_shake_note)
	if not WindowShake.detect_support():
		_shake_note.text = "Window shaking is not available in this environment (web or headless). The setting is ignored here."
	else:
		_shake_note.text = "Drag the game window around to slosh the water. Works in windowed mode only. On Linux/Wayland the OS may hide the window position - see README."

	vb.add_child(UIKit.label("Graphics", 26, UIKit.TEAL))
	vb.add_child(UIKit.form_row("Quality", UIKit.choice_row([0, 1, 2], int(SaveManager.get_setting("quality")), func(v): SaveManager.set_setting("quality", int(v)), ["Low", "Medium", "High"])))
	vb.add_child(_check_row("Visual effects", "vfx"))
	vb.add_child(_check_row("Camera shake", "camera_shake"))
	vb.add_child(_check_row("Fullscreen (F11)", "fullscreen", true))
	_res_option = OptionButton.new()
	_res_option.custom_minimum_size = Vector2(0, 44)
	var resolutions: Array = App.available_resolutions()
	var sel: int = 0
	var cur: int = int(SaveManager.get_setting("resolution"))
	for i in range(resolutions.size()):
		var r: Vector2i = resolutions[i]
		_res_option.add_item("%d x %d" % [r.x, r.y], i)
		if i == cur:
			sel = i
	_res_option.select(sel)
	_res_option.item_selected.connect(func(i): SaveManager.set_setting("resolution", i); App.apply_display(false))
	vb.add_child(UIKit.form_row("Resolution", _res_option))

	vb.add_child(UIKit.label("Controls", 26, UIKit.TEAL))
	vb.add_child(_check_row("Also allow A / D and arrow keys", "alt_keys"))
	var loc: String = "Left/Right Shift are detected separately via key location."
	if not ShiftInput.location_supported:
		loc += " (Press each Shift key once to verify your platform reports it.)"
	var ln: Label = UIKit.label(loc, 18, UIKit.MUTED)
	ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(ln)

	vb.add_child(UIKit.label("Save data", 26, UIKit.TEAL))
	vb.add_child(UIKit.button("Reset all progress...", _confirm_reset))
	vb.add_child(UIKit.accent_button("Back", func(): SaveManager.save(); App.goto(App.SCENE_MENU), UIKit.CORAL))


func _slider_row(caption: String, key: String, lo: float, hi: float, step: float) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var cap: Label = UIKit.label(caption, 22)
	cap.custom_minimum_size = Vector2(190, 0)
	row.add_child(cap)
	var s: HSlider = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(SaveManager.get_setting(key))
	s.custom_minimum_size = Vector2(0, 28)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var val: Label = UIKit.label("%d%%" % int(round(s.value * 100.0)), 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size = Vector2(70, 0)
	s.value_changed.connect(func(v):
		SaveManager.set_setting(key, v)
		val.text = "%d%%" % int(round(v * 100.0))
		if key.ends_with("volume"):
			AudioManager.play("tick", 0.6, 1.0, 0.1))
	row.add_child(s)
	row.add_child(val)
	return row


func _check_row(caption: String, key: String, apply_display: bool = false) -> Control:
	var cb: CheckButton = CheckButton.new()
	cb.text = caption
	cb.button_pressed = bool(SaveManager.get_setting(key))
	cb.toggled.connect(func(on):
		AudioManager.click()
		SaveManager.set_setting(key, on)
		if apply_display:
			App.apply_display(false))
	return cb


func _confirm_reset() -> void:
	var m: Dictionary = UIKit.make_modal(self, "RESET PROGRESS?", 560.0)
	var box: VBoxContainer = m["box"]
	var ov: Control = m["overlay"]
	var l: Label = UIKit.label("This erases coins, purchases, high scores, unlocked levels and settings. It cannot be undone.", 22, UIKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	box.add_child(UIKit.accent_button("Erase everything", func(): SaveManager.reset_all(); App.apply_display(false); App.goto(App.SCENE_MENU), UIKit.BAD.darkened(0.3)))
	box.add_child(UIKit.button("Cancel", func(): ov.queue_free()))
