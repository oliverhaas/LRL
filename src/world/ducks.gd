class_name Ducks
extends Node3D
## Ducks on the pond: they paddle about, keep off the water lilies and bob on the water. feed(p)
## brings them to the bank nearest p, where they gather and quack.

const COUNT := 7
const SPEED := 0.6
const WATER_Y := TownMap.SIDEWALK_Y + 0.03

var centre := Vector2(TownMap.POND.x, TownMap.POND.y)
var radius: float = TownMap.POND.z - 1.5  ## they keep this close to the middle
var fed_at := Vector2.INF  ## where the bread lands, or INF

var keep_off: Array[Vector3] = []  ## circles (x, z, radius) they swim round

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
		elif _blocked(pos) != Vector2.INF:
			want = (pos - _blocked(pos)).angle()
		elif pos.distance_to(centre) > radius:
			want = atan2(centre.y - pos.y, centre.x - pos.x)
		elif _rng.randf() < dt * 0.3:
			d.turn = _rng.randf_range(-0.6, 0.6)
		d.heading = lerp_angle(d.heading, want, 1.0 - exp(-dt * 2.0))
		d.pos = pos + Vector2(cos(d.heading), sin(d.heading)) * speed * dt
		_place(d)


## The middle of the patch of lilies at pos, or INF.
func _blocked(pos: Vector2) -> Vector2:
	for c in keep_off:
		if pos.distance_to(Vector2(c.x, c.y)) < c.z + 0.5:
			return Vector2(c.x, c.y)
	return Vector2.INF


## Where they are and where they head, for the water: x, z and the heading (its z part 2 more, so an
## empty entry is told from a duck).
func wakes() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for d in _ducks:
		out.append(Vector4(d.pos.x, d.pos.y, cos(d.heading), sin(d.heading) + 2.0))
	return out


func _place(d: Dictionary) -> void:
	var n: Node3D = d.node
	var bob := sin(_t * 2.2 + d.phase) * 0.025
	n.position = Vector3(d.pos.x, WATER_Y + bob, d.pos.y)
	n.rotation = Vector3(sin(_t * 1.7 + d.phase) * 0.06, -d.heading + PI / 2, 0)


## A duck facing +Z: body and tail in one piece, folded wings, a curved neck, a flat bill.
static func _duck(drake: bool, white: bool, size: float) -> Node3D:
	var s := Shapes.new().finish("satin")
	var cream := Color(0.97, 0.96, 0.91)
	var body := cream if white else (Color(0.70, 0.69, 0.66) if drake else Color(0.60, 0.44, 0.29))
	var tail := cream if white else (Color(0.20, 0.19, 0.19) if drake else Color(0.48, 0.34, 0.22))
	var chest := cream if white else (Color(0.42, 0.23, 0.15) if drake else Color(0.63, 0.46, 0.30))
	var wing := Color(0.90, 0.89, 0.84) if white else (Color(0.55, 0.52, 0.48) if drake else Color(0.43, 0.30, 0.20))
	var head := cream if white else (Color(0.05, 0.38, 0.22) if drake else Color(0.56, 0.41, 0.27))
	var bill := Color(0.98, 0.62, 0.12) if white or not drake else Color(0.93, 0.78, 0.20)
	s.loft([[Vector3(0, 0.20, -0.36), Vector2(0.012, 0.008), tail], [Vector3(0, 0.17, -0.31), Vector2(0.055, 0.022), tail],
		[Vector3(0, 0.12, -0.24), Vector2(0.10, 0.06), tail if drake else body], [Vector3(0, 0.08, -0.15), Vector2(0.145, 0.105), body],
		[Vector3(0, 0.06, -0.02), Vector2(0.17, 0.135), body], [Vector3(0, 0.06, 0.09), Vector2(0.162, 0.135), body.lerp(chest, 0.6)],
		[Vector3(0, 0.075, 0.18), Vector2(0.13, 0.115), chest], [Vector3(0, 0.09, 0.245), Vector2(0.075, 0.07), chest],
		[Vector3(0, 0.10, 0.27), Vector2(0.01, 0.01), chest]], 16)
	var ring := cream if drake else head
	s.loft([[Vector3(0, 0.10, 0.13), Vector2(0.085, 0.085), chest], [Vector3(0, 0.19, 0.165), Vector2(0.062, 0.066), chest.lerp(head, 0.5)],
		[Vector3(0, 0.235, 0.172), Vector2(0.055, 0.058), ring], [Vector3(0, 0.255, 0.174), Vector2(0.055, 0.058), ring],
		[Vector3(0, 0.275, 0.177), Vector2(0.058, 0.062), head], [Vector3(0, 0.33, 0.187), Vector2(0.084, 0.096), head],
		[Vector3(0, 0.385, 0.193), Vector2(0.088, 0.102), head], [Vector3(0, 0.435, 0.19), Vector2(0.062, 0.074), head],
		[Vector3(0, 0.455, 0.187), Vector2(0.01, 0.012), head]], 14)
	s.loft([[Vector3(0, 0.355, 0.255), Vector2(0.045, 0.036), bill], [Vector3(0, 0.345, 0.32), Vector2(0.044, 0.018), bill],
		[Vector3(0, 0.34, 0.37), Vector2(0.046, 0.012), bill], [Vector3(0, 0.34, 0.395), Vector2(0.022, 0.007), bill]], 10)
	for side in [-1.0, 1.0]:
		s.loft([[Vector3(side * 0.045, 0.20, -0.31), Vector2(0.006, 0.006), wing], [Vector3(side * 0.09, 0.165, -0.22), Vector2(0.026, 0.045), wing],
			[Vector3(side * 0.138, 0.13, -0.10), Vector2(0.034, 0.078), wing], [Vector3(side * 0.148, 0.115, 0.02), Vector2(0.034, 0.082), wing.lightened(0.08)],
			[Vector3(side * 0.125, 0.115, 0.11), Vector2(0.022, 0.055), wing.lightened(0.08)], [Vector3(side * 0.11, 0.115, 0.14), Vector2(0.004, 0.01), wing]], 10)
		if not white:
			# the blue mirror on the wing
			s.box(Vector3(side * 0.163, 0.128, -0.10), Vector3(0.014, 0.034, 0.075), Color(0.16, 0.30, 0.72), Basis(Vector3.UP, side * 0.25), 0.005)
		s.finish("gloss").ball(Vector3(side * 0.079, 0.385, 0.232), 0.017, Color(0.04, 0.04, 0.05), 6, 8)
		s.finish("satin")
	var root := MeshInstance3D.new()
	root.mesh = s.commit()
	root.scale = Vector3.ONE * size * 1.3
	return root
