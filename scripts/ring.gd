class_name Ring
extends RigidBody3D
## A single plastic ring: real 3D torus visual + compound sphere collision
## (a chain of spheres around the tube centerline), rigid-body physics.
## Water forces are applied by WaterSystem. Pole detection lives in
## check_threaded(); once threaded, the ring is "placed": it is constrained to
## its pole axis (can only slide up/down and spin) so it stays stacked.

const C = preload("res://scripts/constants.gd")

signal hit(ring: Ring, other: Node, strength: float, point: Vector3)

enum State { FREE, PLACED }

const SEGMENTS := 14
const MAX_SPEED := 9.0
const MAX_SPIN := 14.0

static var _shape: SphereShape3D = null
static var _mesh_cache: Dictionary = {}

var color_slot: int = 0
var color_id: String = "red"
var inner_radius: float = 0.42
var state: int = State.FREE
var pole_index: int = -1
var pole_x: float = 0.0
var scored: bool = false          # counted toward the objective
var seed_id: float = 0.0
var thread_time: float = 0.0
var wrong_flash_cooldown: float = 0.0
var water_active: bool = true     # WaterSystem skips rings when false

var _snap_t: float = 0.0
var _mesh_inst: MeshInstance3D
var _last_hit_time: float = 0.0


static func shared_shape() -> SphereShape3D:
	if _shape == null:
		_shape = SphereShape3D.new()
		_shape.radius = C.TUBE_RADIUS * 1.04
	return _shape


static func mesh_for(inner: float) -> TorusMesh:
	var key: int = int(round(inner * 1000.0))
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m: TorusMesh = TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = inner + 2.0 * C.TUBE_RADIUS
	m.rings = 28
	m.ring_segments = 12
	_mesh_cache[key] = m
	return m


func setup(slot: int, color_identifier: String, inner: float, id_seed: float) -> void:
	color_slot = slot
	color_id = color_identifier
	inner_radius = inner
	seed_id = id_seed
	add_to_group(C.GROUP_RINGS)
	mass = C.RING_MASS
	gravity_scale = 1.0
	linear_damp = 0.0
	angular_damp = 1.2
	continuous_cd = true
	can_sleep = true
	collision_layer = C.LAYER_RING
	collision_mask = C.LAYER_WORLD | C.LAYER_RING
	contact_monitor = true
	max_contacts_reported = 4
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.bounce = 0.08
	pm.friction = 0.35
	physics_material_override = pm
	# Visual
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.mesh = mesh_for(inner)
	_mesh_inst.material_override = Shop.ring_material(color_identifier)
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_inst)
	# Collision: sphere chain
	var r: float = inner + C.TUBE_RADIUS
	for i in range(SEGMENTS):
		var a: float = TAU * float(i) / float(SEGMENTS)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = shared_shape()
		cs.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		add_child(cs)
	body_entered.connect(_on_body_entered)


func set_color(color_identifier: String) -> void:
	color_id = color_identifier
	_mesh_inst.material_override = Shop.ring_material(color_identifier)


func axis() -> Vector3:
	return global_transform.basis.y.normalized()


func is_placed() -> bool:
	return state == State.PLACED


# --- Pole threading -------------------------------------------------------------------

## Returns the index of the pole this ring is currently threaded on, or -1.
## Threaded = pole passes through the hole: ring center near the pole axis,
## ring roughly horizontal, and ring below the pole tip.
func check_threaded(pole_xs: Array) -> int:
	var p: Vector3 = global_position
	var up_dot: float = absf(axis().y)
	if up_dot < 0.8:
		return -1
	if p.y < 0.05 or p.y > C.POLE_HEIGHT - C.TUBE_RADIUS - 0.08:
		return -1
	var clearance: float = maxf(0.04, inner_radius - C.POLE_RADIUS - 0.05)
	for i in range(pole_xs.size()):
		var dx: float = p.x - float(pole_xs[i])
		if sqrt(dx * dx + p.z * p.z) < clearance:
			return i
	return -1


## Lock this ring onto a pole (called by the game once it scored).
func place_on_pole(idx: int, x: float) -> void:
	state = State.PLACED
	pole_index = idx
	pole_x = x
	scored = true
	_snap_t = 0.0
	can_sleep = false


func release_from_pole() -> void:
	state = State.FREE
	pole_index = -1
	scored = false
	thread_time = 0.0
	can_sleep = true


# --- Physics ---------------------------------------------------------------------------

func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	var v: Vector3 = s.linear_velocity
	var w: Vector3 = s.angular_velocity
	if state == State.PLACED:
		_snap_t = minf(_snap_t + s.step, 1.0)
		var t: Transform3D = s.transform
		var k: float = minf(1.0, s.step * 14.0)
		t.origin.x = lerpf(t.origin.x, pole_x, k)
		t.origin.z = lerpf(t.origin.z, 0.0, k)
		# Keep upright: slerp the basis toward a pure yaw rotation.
		var yaw: float = t.basis.get_euler().y
		var upright: Basis = Basis(Vector3.UP, yaw)
		var q_now: Quaternion = t.basis.get_rotation_quaternion()
		var q_up: Quaternion = upright.get_rotation_quaternion()
		t.basis = Basis(q_now.slerp(q_up, k))
		s.transform = t
		v.x *= 0.0
		v.z *= 0.0
		v.y = clampf(v.y, -3.0, 3.0)
		w.x = 0.0
		w.z = 0.0
		w.y *= 0.96
		s.linear_velocity = v
		s.angular_velocity = w
		return
	if v.length() > MAX_SPEED:
		s.linear_velocity = v.normalized() * MAX_SPEED
	if w.length() > MAX_SPIN:
		s.angular_velocity = w.normalized() * MAX_SPIN
	# Hard safety net: never leave the chamber.
	var tr: Transform3D = s.transform
	var changed: bool = false
	var lim_x: float = C.HALF_W - 0.35
	var lim_z: float = C.HALF_D - 0.2
	if absf(tr.origin.x) > lim_x + 0.3 or absf(tr.origin.z) > lim_z + 0.3 or tr.origin.y < -0.5 or tr.origin.y > C.HEIGHT + 0.5:
		tr.origin = Vector3(clampf(tr.origin.x, -lim_x, lim_x), clampf(tr.origin.y, 0.6, C.HEIGHT - 0.6), clampf(tr.origin.z, -lim_z, lim_z))
		s.linear_velocity = Vector3.ZERO
		changed = true
	if changed:
		s.transform = tr


func _on_body_entered(body: Node) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_hit_time < 0.06:
		return
	var rel: Vector3 = linear_velocity
	if body is RigidBody3D:
		rel -= (body as RigidBody3D).linear_velocity
	var strength: float = rel.length()
	if strength < 0.25:
		return
	_last_hit_time = now
	hit.emit(self, body, strength, global_position)
