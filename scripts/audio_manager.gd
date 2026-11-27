extends Node

signal track_changed(index: int)

const SFX_DIR := "res://assets/audio/"
const MUSIC_DIR := "res://assets/audio/music/"
const EXTS := ["ogg", "wav", "mp3"]
const VOICES := 8

## Edit titles here. "file" is the file name without extension inside assets/audio/music/.
const TRACKS: Array = [
	{"title": "Track One", "file": "track_01"},
	{"title": "Track Two", "file": "track_02"},
	{"title": "Track Three", "file": "track_03"},
]

var current_track: int = -1
var _sfx: Dictionary = {}
var _players: Array = []
var _next_voice: int = 0
var _last_played: Dictionary = {}
var _music: AudioStreamPlayer
var _music_wanted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")
	for i in range(VOICES):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(next_track)
	add_child(_music)
	apply_volumes()
	SaveManager.settings_changed.connect(apply_volumes)


func apply_volumes() -> void:
	_set_bus("Master", float(SaveManager.get_setting("master_volume")))
	_set_bus("SFX", float(SaveManager.get_setting("sfx_volume")))
	_set_bus("Music", float(SaveManager.get_setting("music_volume")))


func _set_bus(bus_name: String, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))


func _find(dir: String, base: String) -> AudioStream:
	for ext in EXTS:
		var path: String = "%s%s.%s" % [dir, base, ext]
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				return res
	return null


func play(sound_name: String, volume: float = 1.0, pitch: float = 1.0, min_gap: float = 0.03) -> void:
	if not _sfx.has(sound_name):
		_sfx[sound_name] = _find(SFX_DIR, sound_name)
	var stream: AudioStream = _sfx[sound_name]
	if stream == null:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sound_name, -10.0)) < min_gap:
		return
	_last_played[sound_name] = now
	var p: AudioStreamPlayer = _players[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	p.stream = stream
	p.volume_db = linear_to_db(clampf(volume, 0.01, 1.5))
	p.pitch_scale = pitch
	p.play()


func play_varied(base: String, variants: int, volume: float = 1.0, min_gap: float = 0.03) -> void:
	play("%s%d" % [base, randi() % variants + 1], volume, randf_range(0.9, 1.12), min_gap)


func click() -> void:
	play("click", 0.7)


func hover() -> void:
	play("hover", 0.35, 1.0, 0.05)


func available_tracks() -> Array:
	var out: Array = []
	for i in range(TRACKS.size()):
		var t: Dictionary = TRACKS[i]
		for ext in EXTS:
			if ResourceLoader.exists("%s%s.%s" % [MUSIC_DIR, t["file"], ext]):
				out.append(i)
				break
	return out


func track_title(index: int) -> String:
	if index < 0 or index >= TRACKS.size():
		return ""
	var t: Dictionary = TRACKS[index]
	return str(t["title"])


func play_music() -> void:
	_music_wanted = true
	if _music.playing:
		return
	var avail: Array = available_tracks()
	if avail.is_empty():
		return
	var start: int = int(SaveManager.get_setting("music_track"))
	play_track(start if avail.has(start) else int(avail[0]))


func play_track(index: int) -> void:
	var t: Dictionary = TRACKS[clampi(index, 0, TRACKS.size() - 1)]
	var stream: AudioStream = _find(MUSIC_DIR, str(t["file"]))
	if stream == null:
		return
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.set("loop", false)
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	_music_wanted = true
	current_track = index
	_music.stream = stream
	_music.play()
	SaveManager.set_setting("music_track", index)
	track_changed.emit(index)


func next_track() -> void:
	if not _music_wanted:
		return
	var avail: Array = available_tracks()
	if avail.is_empty():
		return
	var pos: int = avail.find(current_track)
	play_track(int(avail[(pos + 1) % avail.size()]))


func stop_music() -> void:
	_music_wanted = false
	_music.stop()


func set_music_ducked(ducked: bool) -> void:
	_music.volume_db = -9.0 if ducked else 0.0
