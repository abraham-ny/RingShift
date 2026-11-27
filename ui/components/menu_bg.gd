class_name MenuBackground
extends Control
## Animated retro-toy backdrop: deep blue gradient, rising bubbles and a few
## bobbing colored rings. Drawn with _draw() so it costs almost nothing.

const COLORS: Array = [Color("e53935"), Color("1e88e5"), Color("2fbf4a"), Color("fdd835"), Color("ff5fa2"), Color("00e5ff")]

const IMAGE_BASE := "res://assets/textures/bg_ocean"

var in_game: bool = false
var _tex: Texture2D = null
var _t: float = 0.0
var _bubbles: Array = []
var _rings: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ext in ["png", "jpg", "jpeg", "webp"]:
		if ResourceLoader.exists("%s.%s" % [IMAGE_BASE, ext]):
			_tex = load("%s.%s" % [IMAGE_BASE, ext])
			break
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(46):
		_bubbles.append({"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(0.012, 0.05), "v": rng.randf_range(0.03, 0.09), "ph": rng.randf() * TAU})
	for i in range(9):
		_rings.append({"x": rng.randf_range(0.05, 0.95), "y": rng.randf_range(0.1, 0.9), "r": rng.randf_range(34.0, 72.0), "c": COLORS[i % COLORS.size()], "ph": rng.randf() * TAU, "sp": rng.randf_range(0.2, 0.5)})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	if _tex != null:
		var ts: Vector2 = _tex.get_size()
		var k: float = maxf(sz.x / ts.x, sz.y / ts.y)
		var dsz: Vector2 = ts * k
		draw_texture_rect(_tex, Rect2((sz - dsz) * 0.5, dsz), false)
	else:
		var top: Color = Color("1f8fe0")
		var bot: Color = Color("0a3f7a")
		var bands: int = 24
		for i in range(bands):
			draw_rect(Rect2(0.0, sz.y * float(i) / float(bands), sz.x, sz.y / float(bands) + 1.0), top.lerp(bot, float(i) / float(bands - 1)))
		for i in range(4):
			var x0: float = sz.x * (0.15 + 0.22 * float(i)) + sin(_t * 0.2 + float(i)) * 30.0
			draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + 90.0, 0), Vector2(x0 + 260.0, sz.y), Vector2(x0 + 120.0, sz.y)]), Color(0.8, 1.0, 1.0, 0.06))
	for b in _bubbles:
		var d: Dictionary = b
		var y: float = fposmod(float(d["y"]) - _t * float(d["v"]), 1.0)
		var x: float = float(d["x"]) + sin(_t * 0.8 + float(d["ph"])) * 0.01
		var r: float = float(d["s"]) * sz.y * 0.35
		draw_arc(Vector2(x * sz.x, y * sz.y), r, 0.0, TAU, 20, Color(0.8, 0.97, 1.0, 0.35), 2.0)
	if _tex != null or in_game:
		return
	for rg in _rings:
		var d2: Dictionary = rg
		var c: Vector2 = Vector2(float(d2["x"]) * sz.x, float(d2["y"]) * sz.y + sin(_t * float(d2["sp"]) + float(d2["ph"])) * 18.0)
		var rad: float = float(d2["r"])
		var squash: float = 0.28 + 0.18 * sin(_t * float(d2["sp"]) * 0.7 + float(d2["ph"]))
		var col: Color = d2["c"]
		col.a = 0.55
		_draw_ellipse_ring(c, rad, rad * squash, col, rad * 0.22, float(d2["ph"]) + _t * 0.05)


func _draw_ellipse_ring(c: Vector2, rx: float, ry: float, col: Color, width: float, rot: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = 36
	for i in range(n + 1):
		var a: float = TAU * float(i) / float(n)
		var p: Vector2 = Vector2(cos(a) * rx, sin(a) * ry)
		pts.append(c + p.rotated(sin(rot) * 0.4))
	draw_polyline(pts, col, width, true)
