class_name WaterSystem
extends Node3D
## Mathematical water model (no fluid solver).
## Each physics tick, for every free ring in the water:
##   - buoyancy slightly below gravity (rings sink slowly), fading near the surface
##   - drag toward the local water velocity u(x,y,t): F = k * (u - v)
##   - angular drag + shear/turbulence torques
## The flow field u is built from two pumps (left/right) plus shake flow.

const C = preload("res://scripts/constants.gd")

signal bubbles_requested(pos: Vector3, count: int)
signal splash_requested(pos: Vector3, strength: float)

const BUOYANCY := 0.78            # fraction of weight cancelled in water
const DRAG := 2.3                 # 1/s coupling to flow
const ANG_DRAG := 1.1             # extra angular damping in water (torque / (m*omega))
const PUMP_SPEED := 7.0           # peak horizontal water speed (units/s)
const JET_SPEED := 7.0            # peak jet (upward) speed
const PUMP_ATTACK := 22.0
const PUMP_RELEASE := 4.5
const MAX_RIPPLES := 8

var rings: Array = []
var pressure_l: float = 0.0
var pressure_r: float = 0.0
var enabled: bool = true
var vfx: bool = true

# Surface state (read by the shader through bind_surface)
var slosh: float = 0.0            # surface tilt (units), oscillating
var slosh_vel: float = 0.0
var wave_amp: float = 0.04
var ripples: Array = []           # each: Vector4(x, birth_time, strength, 0)
var shake_flow: Vector3 = Vector3.ZERO
var shake_level: float = 0.0

var _surface_mat: ShaderMaterial = null
var _t: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _burst_timer: float = 0.0
var _turb_gain: float = 0.0
var _bubble_acc: float = 0.0
var _flow_cache: Vector3 = Vector3.ZERO


func _ready() -> void:
	_rng.randomize()
	for i in range(MAX_RIPPLES):
		ripples.append(Vector4(0, -100.0, 0, 0))
	set_physics_process(true)


func bind_surface(mat: ShaderMaterial) -> void:
	_surface_mat = mat


# --- Input from game ---------------------------------------------------------------------

## side: -1 left, +1 right. Called on key down: a short strong "pump" kick.
func pump_kick(side: int) -> void:
	if not enabled:
		return
	var src_x: float = -float(side) * C.HALF_W * 0.55
	add_ripple(src_x, 0.8)
	slosh_vel += float(side) * -0.9
	bubbles_requested.emit(Vector3(src_x, 0.5, 0.0), 10)
	# Impulse to nearby rings: direct shove so the response feels instant.
	for r in rings:
		var ring: Ring = r
		if not is_instance_valid(ring) or ring.is_placed():
			continue
		var p: Vector3 = ring.global_position
		var d: float = absf(p.x - src_x)
		var w: float = exp(-pow(d / 6.0, 2.0)) * 0.6 + 0.4
		var kick: Vector3 = Vector3(float(side) * 2.4, 2.2 * exp(-pow(d / 4.5, 2.0)), _rng.randf_range(-0.2, 0.2))
		ring.apply_central_impulse(kick * ring.mass * w * 2.2)
		ring.apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), float(side) * -_rng.randf_range(0.3, 1.0)) * ring.mass * 0.9 * w)


func apply_shake(dir: Vector2, intensity: float) -> void:
	# dir: direction the water/rings should be flung (screen space, x right, y up)
	intensity = clampf(intensity, 0.0, 1.5)
	if intensity <= 0.0:
		return
	shake_flow += Vector3(dir.x, dir.y * 0.8, 0.0) * intensity * 3.4
	shake_flow += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.8), _rng.randf_range(-0.5, 0.5)) * intensity * 1.2
	shake_flow = shake_flow.limit_length(7.0)
	slosh_vel += dir.x * intensity * 2.2
	shake_level = maxf(shake_level, clampf(intensity, 0.0, 1.0))
	add_ripple(_rng.randf_range(-C.HALF_W, C.HALF_W) * 0.7, clampf(intensity, 0.2, 1.0))
	for r in rings:
		var ring: Ring = r
		if not is_instance_valid(ring) or ring.is_placed():
			continue
		ring.apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * ring.mass * 1.6 * intensity)
		ring.apply_central_impulse(Vector3(dir.x, dir.y * 0.6, 0.0) * ring.mass * 2.0 * intensity)
	if intensity > 0.35:
		splash_requested.emit(Vector3(_rng.randf_range(-4.0, 4.0), C.WATER_LEVEL, 0.0), intensity)
		bubbles_requested.emit(Vector3(_rng.randf_range(-4.5, 4.5), 1.0, 0.0), int(6 + intensity * 14.0))


func add_ripple(x: float, strength: float) -> void:
	# Replace the oldest ripple.
	var oldest: int = 0
	var oldest_t: float = INF
	for i in range(ripples.size()):
		var rp: Vector4 = ripples[i]
		if rp.y < oldest_t:
			oldest_t = rp.y
			oldest = i
	ripples[oldest] = Vector4(x, _t, strength, 0.0)


func reset() -> void:
	pressure_l = 0.0
	pressure_r = 0.0
	slosh = 0.0
	slosh_vel = 0.0
	shake_flow = Vector3.ZERO
	shake_level = 0.0
	for i in range(ripples.size()):
		ripples[i] = Vector4(0, -100.0, 0, 0)


# --- Flow field -----------------------------------------------------------------------------

## Water velocity at position p (ring-independent part of the field).
func flow_at(p: Vector3) -> Vector3:
	var u: Vector3 = Vector3.ZERO
	var net: float = pressure_r - pressure_l
	# Horizontal push strongest in the lower/middle chamber
	var band: float = 0.8 + 0.2 * exp(-pow((p.y - 3.0) / 4.0, 2.0))
	u.x = net * PUMP_SPEED * band
	# Jets: left pump pushes water leftward and rises at the RIGHT wall (source),
	# the far side gets a mild downwash. Right pump mirrors that.
	var src_l: float = C.HALF_W * 0.55
	var src_r: float = -C.HALF_W * 0.55
	var spread: float = 4.4
	u.y += pressure_l * JET_SPEED * exp(-pow((p.x - src_l) / spread, 2.0))
	u.y += pressure_r * JET_SPEED * exp(-pow((p.x - src_r) / spread, 2.0))
	u.y -= pressure_l * 2.2 * exp(-pow((p.x + src_l) / spread, 2.0))
	u.y -= pressure_r * 2.2 * exp(-pow((p.x + src_r) / spread, 2.0))
	# Opposing pumps meet and churn
	var churn: float = minf(pressure_l, pressure_r)
	u.y += churn * 4.0 * sin(p.x * 1.2 + _t * 9.0)
	# Shake flow decays with height (water near the surface sloshes most)
	u += shake_flow * (0.55 + 0.45 * clampf(p.y / C.WATER_LEVEL, 0.0, 1.0))
	return u


func turbulence_at(p: Vector3, id: float) -> Vector3:
	var t: float = _t
	return Vector3(
		sin(t * 7.3 + id * 1.7 + p.y * 1.3),
		sin(t * 5.9 + id * 2.9 + p.x * 0.9),
		sin(t * 6.7 + id * 0.8 + p.x * 1.1 + p.y * 0.7)
	)


# --- Simulation step --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	var left_target: float = 1.0 if (enabled and ShiftInput.left_down) else 0.0
	var right_target: float = 1.0 if (enabled and ShiftInput.right_down) else 0.0
	pressure_l = move_toward(pressure_l, left_target, delta * (PUMP_ATTACK if left_target > pressure_l else PUMP_RELEASE))
	pressure_r = move_toward(pressure_r, right_target, delta * (PUMP_ATTACK if right_target > pressure_r else PUMP_RELEASE))
	var activity: float = maxf(pressure_l, pressure_r)
	_turb_gain = move_toward(_turb_gain, activity + shake_flow.length() * 0.15, delta * 6.0)
	shake_flow = shake_flow.lerp(Vector3.ZERO, 1.0 - exp(-delta * 2.6))
	shake_level = move_toward(shake_level, 0.0, delta * 0.7)
	_step_surface(delta, activity)
	_apply_to_rings(delta)
	# Continuous bubbles while pumping
	if activity > 0.2 and vfx:
		_bubble_acc += delta * activity * 14.0
		while _bubble_acc >= 1.0:
			_bubble_acc -= 1.0
			var side_x: float = 0.0
			if pressure_l >= pressure_r:
				side_x = C.HALF_W * 0.55
			else:
				side_x = -C.HALF_W * 0.55
			bubbles_requested.emit(Vector3(side_x + _rng.randf_range(-0.6, 0.6), 0.4, _rng.randf_range(-0.4, 0.4)), 1)


func _step_surface(delta: float, activity: float) -> void:
	# Damped oscillator for tilt, driven by net pump pressure.
	var net: float = pressure_r - pressure_l
	var k: float = 14.0
	var c: float = 2.2
	var target: float = -net * 0.45
	var acc: float = -k * (slosh - target) - c * slosh_vel
	slosh_vel += acc * delta
	slosh += slosh_vel * delta
	slosh = clampf(slosh, -1.2, 1.2)
	wave_amp = lerpf(wave_amp, 0.04 + activity * 0.07 + shake_level * 0.22, 1.0 - exp(-delta * 5.0))
	if _surface_mat != null:
		_surface_mat.set_shader_parameter("time_s", _t)
		_surface_mat.set_shader_parameter("slosh", slosh)
		_surface_mat.set_shader_parameter("amp", wave_amp)
		_surface_mat.set_shader_parameter("ripples", PackedVector4Array(ripples))
		_surface_mat.set_shader_parameter("pressure", Vector2(pressure_l, pressure_r))


func _apply_to_rings(delta: float) -> void:
	var g: float = C.GRAVITY
	for r in rings:
		var ring: Ring = r
		if not is_instance_valid(ring) or ring.is_placed() or ring.freeze:
			continue
		var p: Vector3 = ring.global_position
		var m: float = ring.mass
		var depth: float = C.WATER_LEVEL - p.y
		# Fraction submerged (smooth around the surface)
		var sub: float = clampf(depth / 0.6 + 0.5, 0.0, 1.0)
		if sub <= 0.0:
			continue
		# Buoyancy (weight is applied by the engine)
		ring.apply_central_force(Vector3(0.0, m * g * BUOYANCY * sub, 0.0))
		# Drag relative to the flow
		var v: Vector3 = ring.linear_velocity
		var u: Vector3 = flow_at(p)
		var turb: Vector3 = turbulence_at(p, ring.seed_id)
		u += turb * (_turb_gain * 2.0)
		var f: Vector3 = (u - v) * (m * DRAG * sub)
		# Light z-drag so rings keep to the chamber depth
		f.z += -p.z * m * 2.0
		ring.apply_central_force(f)
		# Angular: drag + shear torque + turbulence torque
		var w: Vector3 = ring.angular_velocity
		var shear: float = (u.y - v.y) * 0.18 * signf(p.x)
		var torque: Vector3 = -w * (m * ANG_DRAG * sub)
		var flow_mag: float = u.length()
		torque += Vector3(turb.y, turb.z, turb.x) * (_turb_gain * m * 5.0)
		torque.z += -(pressure_r - pressure_l) * m * 1.6 * sin(ring.seed_id + _t * 3.0)
		torque.z += shear * m
		# Gentle tendency to lie flat when the water is calm (like real rings)
		var calm: float = clampf(1.0 - flow_mag * 0.5, 0.0, 1.0)
		var ax: Vector3 = ring.axis()
		torque += ax.cross(Vector3.UP) * (m * 0.55 * calm * sub)
		ring.apply_torque(torque)
