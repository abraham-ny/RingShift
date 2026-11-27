class_name Chamber
extends Node3D
## Builds the whole toy procedurally: housing, back wall, floor, collision
## walls, glass + water shader quads, poles, particles and lights.
## Everything is created from code; no external assets are required.

const C = preload("res://scripts/constants.gd")
const WATER_SHADER = preload("res://shaders/water_surface.gdshader")
const GLASS_SHADER = preload("res://shaders/glass.gdshader")

var water_material: ShaderMaterial
var glass_material: ShaderMaterial
var pole_xs: Array = []
var pole_nodes: Array = []
var _pole_root: Node3D
var _bubbles: CPUParticles3D
var _burst: CPUParticles3D
var _splash: CPUParticles3D
var _ambient_bubbles: CPUParticles3D
var _time: float = 0.0
var _drift_timer: float = 0.0
var _bubble_mat: StandardMaterial3D


func _ready() -> void:
	_build_environment()
	_build_housing()
	_build_collision()
	_build_glass_and_water()
	_build_particles()
	_pole_root = Node3D.new()
	_pole_root.name = "Poles"
	add_child(_pole_root)


func _process(delta: float) -> void:
	_time += delta
	_drift_timer -= delta
	if _drift_timer <= 0.0 and _ambient_bubbles != null:
		_drift_timer = randf_range(1.2, 3.0)
		_ambient_bubbles.global_position = Vector3(randf_range(-4.8, 4.8), 0.1, 0.0)
	if glass_material != null:
		glass_material.set_shader_parameter("time_s", _time)


# --- Environment / lights --------------------------------------------------------------------

func _build_environment() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	#env.canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9c9ff")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35.0, 22.0, 0.0)
	key.light_energy = 1.15
	key.light_color = Color("fff1d6")
	add_child(key)
	var fill: OmniLight3D = OmniLight3D.new()
	fill.position = Vector3(-4.0, 6.5, 6.0)
	fill.light_energy = 0.7
	fill.omni_range = 22.0
	fill.light_color = Color("9fd8ff")
	add_child(fill)


# --- Housing -------------------------------------------------------------------------------------

func _mat(color: Color, rough: float = 0.45, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_housing() -> void:
	var housing: Node3D = Node3D.new()
	housing.name = "Housing"
	add_child(housing)
	var frame: StandardMaterial3D = _mat(Color("1696dc"), 0.3)
	var trim: StandardMaterial3D = _mat(Color("ffe066"), 0.3)
	var dark: StandardMaterial3D = _mat(Color("14223b"), 0.8)
	var t: float = 0.7      # frame thickness
	var d: float = 2.4      # frame depth
	var zc: float = -0.2
	var cx: float = C.HALF_W + t * 0.5
	# Left / right posts
	_box(housing, Vector3(-cx, C.HEIGHT * 0.5, zc), Vector3(t, C.HEIGHT + t * 2.0, d), frame)
	_box(housing, Vector3(cx, C.HEIGHT * 0.5, zc), Vector3(t, C.HEIGHT + t * 2.0, d), frame)
	# Top / bottom bars
	_box(housing, Vector3(0.0, C.HEIGHT + t * 0.5, zc), Vector3(C.WIDTH + t * 2.0, t, d), frame)
	_box(housing, Vector3(0.0, -t * 0.5, zc), Vector3(C.WIDTH + t * 2.0, t, d), frame)
	# Yellow inner trim lines (front)
	var zt: float = zc + d * 0.5 - 0.01
	_box(housing, Vector3(-C.HALF_W - 0.06, C.HEIGHT * 0.5, zt), Vector3(0.12, C.HEIGHT, 0.04), trim)
	_box(housing, Vector3(C.HALF_W + 0.06, C.HEIGHT * 0.5, zt), Vector3(0.12, C.HEIGHT, 0.04), trim)
	_box(housing, Vector3(0.0, C.HEIGHT + 0.06, zt), Vector3(C.WIDTH + 0.24, 0.12, 0.04), trim)
	_box(housing, Vector3(0.0, -0.06, zt), Vector3(C.WIDTH + 0.24, 0.12, 0.04), trim)
	# Rivets in the corners
	for sx in [-1.0, 1.0]:
		for sy in [0.0, 1.0]:
			var rv: MeshInstance3D = MeshInstance3D.new()
			var sm: SphereMesh = SphereMesh.new()
			sm.radius = 0.13
			sm.height = 0.26
			sm.radial_segments = 12
			sm.rings = 6
			rv.mesh = sm
			rv.material_override = _mat(Color("fff4d6"), 0.2, 0.6)
			rv.position = Vector3(float(sx) * (C.HALF_W + t * 0.5), -t * 0.5 + sy * (C.HEIGHT + t), zt + 0.05)
			housing.add_child(rv)
	var back_mat: StandardMaterial3D = StandardMaterial3D.new()
	back_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	back_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back_mat.albedo_color = Color(0.03, 0.27, 0.5, 0.26)
	_box(housing, Vector3(0.0, C.HEIGHT * 0.5, -C.HALF_D - 0.02), Vector3(C.WIDTH, C.HEIGHT, 0.02), back_mat)
	# Floor (sand-colored base with a little sheen)
	var floor_mat: StandardMaterial3D = _mat(Color("c9b18a"), 0.8)
	_box(housing, Vector3(0.0, -0.1, 0.0), Vector3(C.WIDTH, 0.2, C.HALF_D * 2.0), floor_mat)


# --- Collision -------------------------------------------------------------------------------------

func _build_collision() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ChamberBody"
	body.collision_layer = C.LAYER_WORLD
	body.collision_mask = 0
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.friction = 0.4
	pm.bounce = 0.05
	body.physics_material_override = pm
	add_child(body)
	var th: float = 1.0
	var walls: Array = [
		[Vector3(0.0, -th * 0.5, 0.0), Vector3(C.WIDTH + 2.0, th, C.HALF_D * 2.0 + 2.0)],               # floor
		[Vector3(0.0, C.HEIGHT + th * 0.5, 0.0), Vector3(C.WIDTH + 2.0, th, C.HALF_D * 2.0 + 2.0)],      # ceiling
		[Vector3(-C.HALF_W - th * 0.5, C.HEIGHT * 0.5, 0.0), Vector3(th, C.HEIGHT + 2.0, C.HALF_D * 2.0 + 2.0)],
		[Vector3(C.HALF_W + th * 0.5, C.HEIGHT * 0.5, 0.0), Vector3(th, C.HEIGHT + 2.0, C.HALF_D * 2.0 + 2.0)],
		[Vector3(0.0, C.HEIGHT * 0.5, -C.HALF_D - th * 0.5), Vector3(C.WIDTH + 2.0, C.HEIGHT + 2.0, th)],  # back
		[Vector3(0.0, C.HEIGHT * 0.5, C.HALF_D + th * 0.5), Vector3(C.WIDTH + 2.0, C.HEIGHT + 2.0, th)],   # front glass
	]
	for w in walls:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = w[1]
		cs.shape = bs
		cs.position = w[0]
		body.add_child(cs)


# --- Glass + water -------------------------------------------------------------------------------------

func _build_glass_and_water() -> void:
	# Water: front-plane quad slightly inside the glass
	var water: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(C.WIDTH, C.HEIGHT)
	water.mesh = q
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	water_material.render_priority = 0
	water.material_override = water_material
	water.position = Vector3(0.0, C.HEIGHT * 0.5, C.HALF_D - 0.03)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# Glass front pane
	var glass: MeshInstance3D = MeshInstance3D.new()
	var gq: QuadMesh = QuadMesh.new()
	gq.size = Vector2(C.WIDTH, C.HEIGHT)
	glass.mesh = gq
	glass_material = ShaderMaterial.new()
	glass_material.shader = GLASS_SHADER
	glass_material.render_priority = 1
	glass.material_override = glass_material
	glass.position = Vector3(0.0, C.HEIGHT * 0.5, C.HALF_D + 0.01)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)


# --- Particles -----------------------------------------------------------------------------------------------

func _make_bubble_mesh() -> SphereMesh:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 8
	sm.rings = 4
	_bubble_mat = StandardMaterial3D.new()
	_bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bubble_mat.albedo_color = Color(0.85, 0.97, 1.0, 0.45)
	_bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bubble_mat.rim_enabled = false
	sm.material = _bubble_mat
	return sm


func _build_particles() -> void:
	var bm: SphereMesh = _make_bubble_mesh()
	# Ambient bubbles trickling from the floor
	_ambient_bubbles = _make_emitter(bm, 40, 5.0, false)
	_ambient_bubbles.position = Vector3(0.0, 0.1, 0.0)
	_ambient_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ambient_bubbles.emission_box_extents = Vector3(1.6, 0.05, 0.4)
	_ambient_bubbles.direction = Vector3.UP
	_ambient_bubbles.initial_velocity_min = 0.7
	_ambient_bubbles.initial_velocity_max = 1.3
	_ambient_bubbles.gravity = Vector3(0.0, 0.1, 0.0)
	_ambient_bubbles.scale_amount_min = 0.3
	_ambient_bubbles.scale_amount_max = 0.9
	_ambient_bubbles.lifetime = 5.0
	# Burst bubbles for pumps
	_burst = _make_emitter(bm, 90, 1.8, true)
	_burst.explosiveness = 1.0
	_burst.emitting = false
	_burst.direction = Vector3.UP
	_burst.spread = 35.0
	_burst.initial_velocity_min = 1.0
	_burst.initial_velocity_max = 3.2
	_burst.gravity = Vector3(0.0, 0.8, 0.0)
	_burst.scale_amount_min = 0.5
	_burst.scale_amount_max = 1.4
	# Surface splashes
	var dm: SphereMesh = SphereMesh.new()
	dm.radius = 0.045
	dm.height = 0.09
	dm.radial_segments = 6
	dm.rings = 3
	dm.material = _bubble_mat
	_splash = _make_emitter(dm, 40, 1.0, true)
	_splash.explosiveness = 1.0
	_splash.emitting = false
	_splash.direction = Vector3.UP
	_splash.spread = 50.0
	_splash.initial_velocity_min = 2.0
	_splash.initial_velocity_max = 4.5
	_splash.gravity = Vector3(0.0, -9.0, 0.0)
	_splash.scale_amount_min = 0.6
	_splash.scale_amount_max = 1.5
	_bubbles = _burst


func _make_emitter(mesh: Mesh, amount: int, life: float, one_shot: bool) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = one_shot
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func set_vfx(on: bool) -> void:
	_ambient_bubbles.emitting = on
	if water_material != null:
		water_material.set_shader_parameter("fx_on", on)


## Spawns `count` bubbles near pos (rate-limited: the burst emitter restarts).
func spawn_bubbles(pos: Vector3, count: int) -> void:
	if not bool(SaveManager.get_setting("vfx")):
		return
	if count <= 1:
		# Single continuous bubbles: nudge the ambient emitter instead of a restart
		_ambient_bubbles.global_position = Vector3(pos.x, 0.1, pos.z)
		return
	_burst.global_position = pos
	_burst.amount = clampi(count * 3, 8, 90)
	_burst.restart()
	_burst.emitting = true


func spawn_splash(pos: Vector3, strength: float) -> void:
	if not bool(SaveManager.get_setting("vfx")):
		return
	_splash.global_position = Vector3(pos.x, C.WATER_LEVEL - 0.05, 0.3)
	_splash.amount = clampi(int(10 + strength * 30.0), 8, 40)
	_splash.restart()
	_splash.emitting = true


# --- Poles ----------------------------------------------------------------------------------------------------

## Rebuilds poles. slot_colors[i] is the Color of pole i's cap/base (or null for neutral).
func build_poles(count: int, slot_colors: Array) -> void:
	for n in _pole_root.get_children():
		n.queue_free()
	pole_nodes.clear()
	pole_xs = C.pole_positions(count)
	var steel: StandardMaterial3D = _mat(Color("f3efe2"), 0.25, 0.1)
	for i in range(pole_xs.size()):
		var x: float = float(pole_xs[i])
		var accent: Color = Color("ffc43d")
		if i < slot_colors.size() and slot_colors[i] != null:
			accent = slot_colors[i]
		var root: Node3D = Node3D.new()
		root.position = Vector3(x, 0.0, 0.0)
		_pole_root.add_child(root)
		pole_nodes.append(root)
		# Shaft
		var shaft: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = C.POLE_RADIUS
		cm.bottom_radius = C.POLE_RADIUS
		cm.height = C.POLE_HEIGHT
		cm.radial_segments = 16
		shaft.mesh = cm
		shaft.material_override = steel
		shaft.position = Vector3(0.0, C.POLE_HEIGHT * 0.5, 0.0)
		root.add_child(shaft)
		# Colored cap
		var cap: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = C.POLE_RADIUS * 1.35
		sm.height = C.POLE_RADIUS * 2.7
		cap.mesh = sm
		var cap_mat: StandardMaterial3D = _mat(accent, 0.25)
		cap_mat.emission_enabled = true
		cap_mat.emission = accent
		cap_mat.emission_energy_multiplier = 0.4
		cap.material_override = cap_mat
		cap.position = Vector3(0.0, C.POLE_HEIGHT, 0.0)
		root.add_child(cap)
		# Colored base disc
		var base: MeshInstance3D = MeshInstance3D.new()
		var bc: CylinderMesh = CylinderMesh.new()
		bc.top_radius = 0.26
		bc.bottom_radius = 0.3
		bc.height = C.POLE_BASE_HEIGHT
		base.mesh = bc
		base.material_override = cap_mat
		base.position = Vector3(0.0, C.POLE_BASE_HEIGHT * 0.5, 0.0)
		root.add_child(base)
		# Collision: pole + base
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = C.LAYER_WORLD
		sb.collision_mask = 0
		sb.add_to_group(C.GROUP_POLES)
		root.add_child(sb)
		var pcs: CollisionShape3D = CollisionShape3D.new()
		var ps: CylinderShape3D = CylinderShape3D.new()
		ps.radius = C.POLE_RADIUS
		ps.height = C.POLE_HEIGHT
		pcs.shape = ps
		pcs.position = Vector3(0.0, C.POLE_HEIGHT * 0.5, 0.0)
		sb.add_child(pcs)
		var bcs: CollisionShape3D = CollisionShape3D.new()
		var bs: CylinderShape3D = CylinderShape3D.new()
		bs.radius = 0.28
		bs.height = C.POLE_BASE_HEIGHT
		bcs.shape = bs
		bcs.position = Vector3(0.0, C.POLE_BASE_HEIGHT * 0.5, 0.0)
		sb.add_child(bcs)


## Quick "pulse" animation on a pole when a ring lands on it.
func pulse_pole(idx: int) -> void:
	if idx < 0 or idx >= pole_nodes.size():
		return
	var root: Node3D = pole_nodes[idx]
	# Only visuals are animated (children 1 = cap, 2 = base); never scale physics bodies.
	for ci in [1, 2]:
		var n: Node3D = root.get_child(ci)
		var tw: Tween = create_tween()
		tw.tween_property(n, "scale", Vector3(1.5, 1.5, 1.5), 0.07)
		tw.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
