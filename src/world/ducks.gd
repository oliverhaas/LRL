class_name Ducks
extends Node3D
## Ducks on the pond, made of simple shapes: they paddle about and bob on the water. feed(p) brings
## them to the bank nearest p, where they gather and quack.

const COUNT := 7
const SPEED := 0.6
const WATER_Y := TownMap.SIDEWALK_Y + 0.035

var centre := Vector2(TownMap.POND.x, TownMap.POND.y)
var radius: float = TownMap.POND.z - 0.9  ## they keep this close to the middle
var fed_at := Vector2.INF  ## where the bread lands, or INF

var _ducks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _ready() -> void:
	_rng.seed = 9
	for i in COUNT:
		var drake := i % 3 == 0
		var white := i % 3 == 2
		var n := _duck(drake, white, 0.8 if i == COUNT - 1 else 1.0)
		add_child(n)
		var a := TAU * i / COUNT
		var d := {"node": n, "pos": centre + Vector2(cos(a), sin(a)) * radius * _rng.randf_range(0.3, 0.9),
			"heading": a + PI / 2, "turn": _rng.randf_range(-0.4, 0.4), "phase": _rng.randf() * TAU}
		_ducks.append(d)
		_place(d)


## Bread on the water by the bank nearest p: the ducks come.
func feed(p: Vector3) -> void:
	var to := Vector2(p.x, p.z) - centre
	fed_at = centre + to.normalized() * (radius - 0.3)


func _process(dt: float) -> void:
	_t += dt
	for i in _ducks.size():
		var d: Dictionary = _ducks[i]
		var pos: Vector2 = d.pos
		var want: float = d.heading + d.turn * dt
		var speed := SPEED
		if fed_at != Vector2.INF:
			# gather round the bread, each at its own spot, and stop there
			var spot := fed_at + Vector2(cos(i * 2.4), sin(i * 2.4)) * (0.4 + 0.25 * (i % 3))
			var to := spot - pos
			want = atan2(to.y, to.x)
			speed = clampf(to.length(), 0.0, 1.2)
		elif pos.distance_to(centre) > radius:
			want = atan2(centre.y - pos.y, centre.x - pos.x)
		elif _rng.randf() < dt * 0.3:
			d.turn = _rng.randf_range(-0.6, 0.6)
		d.heading = lerp_angle(d.heading, want, 1.0 - exp(-dt * 2.0))
		d.pos = pos + Vector2(cos(d.heading), sin(d.heading)) * speed * dt
		_place(d)


func _place(d: Dictionary) -> void:
	var n: Node3D = d.node
	var bob := sin(_t * 2.2 + d.phase) * 0.025
	n.position = Vector3(d.pos.x, WATER_Y + bob, d.pos.y)
	n.rotation = Vector3(sin(_t * 1.7 + d.phase) * 0.06, -d.heading + PI / 2, 0)


## A duck facing +Z: a body, a tail tip, a head on a neck and a beak.
static func _duck(drake: bool, white: bool, size: float) -> Node3D:
	var root := Node3D.new()
	var body_c := Color(0.97, 0.96, 0.92) if white else (Color(0.62, 0.6, 0.58) if drake else Color(0.55, 0.4, 0.26))
	var head_c := body_c if white else (Color(0.1, 0.45, 0.25) if drake else Color(0.5, 0.36, 0.24))
	var parts := [
		[Vector3(0.34, 0.24, 0.5), Vector3(0, 0.08, 0), body_c, true],
		[Vector3(0.18, 0.1, 0.2), Vector3(0, 0.16, -0.25), body_c, false],
		[Vector3(0.11, 0.2, 0.11), Vector3(0, 0.26, 0.16), head_c, false],
		[Vector3(0.2, 0.19, 0.22), Vector3(0, 0.39, 0.18), head_c, true],
		[Vector3(0.1, 0.05, 0.13), Vector3(0, 0.36, 0.33), Color(0.98, 0.6, 0.1), false],
	]
	if drake:
		parts.append([Vector3(0.13, 0.04, 0.13), Vector3(0, 0.29, 0.16), Color(0.97, 0.96, 0.92), false])
	for part in parts:
		var mi := MeshInstance3D.new()
		if part[3]:
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 10
			s.rings = 6
			mi.mesh = s
		else:
			var b := BoxMesh.new()
			mi.mesh = b
		mi.scale = part[0]
		mi.position = part[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = part[2]
		m.roughness = 0.7
		mi.material_override = m
		root.add_child(mi)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var e := BoxMesh.new()
		e.size = Vector3(0.02, 0.035, 0.035)
		eye.mesh = e
		eye.position = Vector3(side * 0.1, 0.42, 0.24)
		var black := StandardMaterial3D.new()
		black.albedo_color = Color(0.05, 0.05, 0.05)
		eye.material_override = black
		root.add_child(eye)
	root.scale = Vector3.ONE * size * 1.3
	return root
