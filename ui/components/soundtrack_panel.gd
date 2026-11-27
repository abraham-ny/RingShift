class_name SoundtrackPanel
extends VBoxContainer

const UIKit = preload("res://scripts/ui_kit.gd")

var _list: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var s: HSlider = HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(SaveManager.get_setting("music_volume"))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 28)
	s.value_changed.connect(func(v): SaveManager.set_setting("music_volume", v))
	add_child(UIKit.form_row("Music volume", s))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	AudioManager.track_changed.connect(func(_i): _rebuild())
	_rebuild()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var avail: Array = AudioManager.available_tracks()
	if avail.is_empty():
		var l: Label = UIKit.label("No music found. Put your tracks in assets/audio/music/ (see setup.md).", 20, UIKit.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(l)
		return
	for i in avail:
		var idx: int = int(i)
		var playing: bool = idx == AudioManager.current_track
		var title: String = AudioManager.track_title(idx)
		var b: Button = UIKit.button(("NOW PLAYING   %s" if playing else "PLAY   %s") % title, func(): AudioManager.play_track(idx), Vector2(0, 54), UIKit.GOLD if playing else UIKit.OCEAN)
		_list.add_child(b)
