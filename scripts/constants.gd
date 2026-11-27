extends RefCounted
## Shared geometry/physics constants. Use via: const C = preload("res://scripts/constants.gd")

# Chamber (units are Godot units; camera looks along -Z at the XY plane)
const HALF_W := 6.0
const WIDTH := 12.0
const HEIGHT := 8.0
const HALF_D := 0.9
const WATER_LEVEL := 7.2

# Poles
const POLE_HEIGHT := 4.4
const POLE_RADIUS := 0.11
const POLE_BASE_RADIUS := 0.22
const POLE_BASE_HEIGHT := 0.14

# Rings (torus lies in local XZ plane, axis = local Y)
const TUBE_RADIUS := 0.11
const RING_INNER_BASE := 0.40
const RING_MASS := 0.16

const GRAVITY := 9.8

# Collision layers
const LAYER_WORLD := 1
const LAYER_RING := 2

const GROUP_RINGS := &"rings"
const GROUP_POLES := &"poles"


static func pole_positions(n: int) -> Array:
	match n:
		1:
			return [0.0]
		2:
			return [-2.7, 2.7]
		3:
			return [-3.8, 0.0, 3.8]
		_:
			return [-4.6, -1.55, 1.55, 4.6]
