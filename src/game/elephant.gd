class_name Elephant
extends Node3D
## An elephant at a gallop, nose toward +Z: a soft body, legs that swing from the hip, ears that flap
## and a raised trunk. About 4.6 m long, 3.2 m high. walk() moves it.

const GREY := Color(0.60, 0.65, 0.70)
const PALE := Color(0.70, 0.73, 0.76)
const PINK := Color(0.90, 0.66, 0.66)
const IVORY := Color(0.97, 0.94, 0.84)
const HIPS := [Vector3(0.44, 1.42, 0.62), Vector3(-0.44, 1.42, 0.62), Vector3(0.46, 1.42, -1.02), Vector3(-0.46, 1.42, -1.02)]

static var _meshes := {}
static var _skin: ShaderMaterial
static var _noise: NoiseTexture2D

var _legs: Array[Node3D] = []
var _ears: Array[Node3D] = []
var _trunk: Node3D
var _tail: Node3D


func _init() -> void:
	_part("body", Vector3.ZERO)
	for hip: Vector3 in HIPS:
		_legs.append(_part("leg", hip))
	for side: float in [1.0, -1.0]:
		var ear := _part("ear", Vector3(side * 0.50, 2.52, 1.02))
		ear.scale.x = side
		_ears.append(ear)
	_trunk = _part("trunk", Vector3(0, 2.12, 1.72))
	_tail = _part("tail", Vector3(0, 2.05, -1.62))
	walk(0.6, 0.0)


## Builds the meshes before they are needed.
static func warm() -> void:
	for name_: String in ["body", "leg", "ear", "trunk", "tail"]:
		_mesh(name_)


## `phase` runs with the way it goes, k is how fast it still is (0 to 1).
func walk(phase: float, k: float) -> void:
	for i in 4:
		# the legs of a diagonal go together, not quite in time
		var beat := phase + (0.0 if i == 0 or i == 3 else PI) + 0.35 * float(i / 2)
		_legs[i].rotation.x = sin(beat) * 0.55 * k
		_legs[i].position.y = HIPS[i].y + maxf(0.0, cos(beat)) * 0.10 * k
	for i in 2:
		var side := 1.0 - 2.0 * i
		_ears[i].rotation = Vector3(0.05, side * (0.42 - 0.38 * k * (0.5 + 0.5 * sin(phase * 1.0 + 0.4))), 0.06 * side)
	_trunk.rotation = Vector3(sin(phase * 0.5) * 0.12 * k, sin(phase * 0.37) * 0.16 * k, 0)
	_tail.rotation = Vector3(0.25 * k + 0.1 * sin(phase), 0, sin(phase * 0.8) * 0.35 * k)


func _part(name_: String, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(name_)
	mi.position = at
	add_child(mi)
	return mi


static func _mesh(name_: String) -> ArrayMesh:
	if _meshes.has(name_):
		return _meshes[name_]
	var s := Shapes.new().finish("matt")
	match name_:
		"body":
			_body(s)
		"leg":
			_leg(s)
		"ear":
			_ear(s)
		"trunk":
			_nose(s)
		"tail":
			s.pipe([Vector3.ZERO, Vector3(0, -0.22, -0.16), Vector3(0, -0.55, -0.24), Vector3(0, -0.85, -0.22)], 0.045, GREY, 10)
			s.loft([[Vector3(0, -0.80, -0.22), Vector2(0.05, 0.05), GREY * 0.5], [Vector3(0, -0.95, -0.22), Vector2(0.10, 0.09), GREY * 0.45],
				[Vector3(0, -1.18, -0.20), Vector2(0.012, 0.012), GREY * 0.4]], 10)
	var m := s.commit()
	# the matt parts are hide; eyes and tusks keep their gloss
	if _skin == null:
		_skin = skin(0.78)
	m.surface_set_material(0, _skin)
	_meshes[name_] = m
	return m


## Skin with folds and blotches, for the elephant and (wet) the snail.
static func skin(rough: float) -> ShaderMaterial:
	if _noise == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.noise = noise
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.width = 256
		_noise.height = 256
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/world/shaders/hide.gdshader")
	m.set_shader_parameter("noise_map", _noise)
	m.set_shader_parameter("rough", rough)
	return m


static func _body(s: Shapes) -> void:
	var under := GREY.lerp(PALE, 0.6)
	s.loft(soft([[Vector3(0, 1.86, -1.72), Vector2(0.02, 0.02), GREY], [Vector3(0, 1.84, -1.66), Vector2(0.34, 0.38), GREY],
		[Vector3(0, 1.80, -1.42), Vector2(0.62, 0.70), GREY], [Vector3(0, 1.76, -0.95), Vector2(0.79, 0.86), GREY],
		[Vector3(0, 1.72, -0.30), Vector2(0.86, 0.92), GREY], [Vector3(0, 1.78, 0.35), Vector2(0.80, 0.86), GREY],
		[Vector3(0, 1.94, 0.82), Vector2(0.60, 0.70), GREY], [Vector3(0, 2.10, 1.15), Vector2(0.46, 0.54), GREY]], 5), 28)
	# the head: a round skull with two bumps, cheeks, and the mouth under the trunk
	s.ball(Vector3(0, 2.34, 1.26), 0.66, GREY, 18, 28, Vector3(0.98, 1.06, 0.98))
	for side: float in [1.0, -1.0]:
		s.ball(Vector3(side * 0.23, 2.70, 1.24), 0.40, GREY, 12, 20)
		s.ball(Vector3(side * 0.31, 2.06, 1.50), 0.31, GREY, 12, 18, Vector3(0.95, 0.9, 1.0))
	s.loft(soft([[Vector3(0, 1.80, 1.20), Vector2(0.26, 0.20), under], [Vector3(0, 1.72, 1.55), Vector2(0.24, 0.12), under],
		[Vector3(0, 1.70, 1.86), Vector2(0.15, 0.07), under], [Vector3(0, 1.72, 1.98), Vector2(0.02, 0.02), under]], 3), 18)
	s.ball(Vector3(0, 1.80, 1.72), 0.20, Color(0.62, 0.22, 0.25), 8, 14, Vector3(0.95, 0.35, 0.9))
	for side: float in [1.0, -1.0]:
		# brows over the eyes, a little cross
		s.loft([[Vector3(side * 0.40, 2.52, 1.60), Vector2(0.02, 0.02), GREY * 0.9], [Vector3(side * 0.36, 2.60, 1.70), Vector2(0.13, 0.05), GREY * 0.9],
			[Vector3(side * 0.31, 2.55, 1.83), Vector2(0.14, 0.045), GREY * 0.9], [Vector3(side * 0.27, 2.47, 1.89), Vector2(0.02, 0.02), GREY * 0.9]], 10)
		s.finish("gloss")
		s.ball(Vector3(side * 0.33, 2.42, 1.755), 0.125, Color(0.98, 0.98, 0.96), 12, 16)
		s.ball(Vector3(side * 0.325, 2.42, 1.838), 0.062, Color(0.05, 0.04, 0.05), 8, 12, Vector3(1, 1.15, 0.8))
		s.ball(Vector3(side * 0.305, 2.45, 1.882), 0.017, Color.WHITE, 5, 8)
		# tusks curve out from beside the trunk
		var tusk := []
		for i in 9:
			var t := i / 8.0
			tusk.append([Vector3(side * 0.31, 2.00 - 0.30 * sin(t * PI * 0.62) + 0.20 * t * t, 1.72 + 0.72 * t),
				Vector2.ONE * lerpf(0.085, 0.022, pow(t, 1.4)), IVORY])
		tusk.append([tusk[8][0] + Vector3(0, 0.012, 0.022), Vector2.ONE * 0.002, IVORY])
		s.loft(tusk, 12)
		s.finish("matt")


static func _leg(s: Shapes) -> void:
	s.turned([Vector2(0.0, 0.42), Vector2(0.20, 0.38), Vector2(0.33, 0.22), Vector2(0.37, 0.0), Vector2(0.35, -0.28), Vector2(0.29, -0.58), Vector2(0.265, -0.80),
		Vector2(0.27, -1.00), Vector2(0.30, -1.17), Vector2(0.335, -1.30), Vector2(0.345, -1.37), Vector2(0.32, -1.41), Vector2(0.0, -1.42)], GREY, 20, true)
	# creases above the foot
	for y: float in [-0.76, -0.88]:
		s.turned([Vector2(0.262, y - 0.035), Vector2(0.282, y), Vector2(0.262, y + 0.035)], GREY * 0.93, 20, true)
	s.finish("satin")
	for i in 4:
		var a := (i - 1.5) * 0.52
		s.ball(Vector3(sin(a) * 0.315, -1.31, cos(a) * 0.315), 0.078, IVORY * 0.94, 7, 10, Vector3(1.0, 1.15, 0.6))
	s.finish("matt")


## The left ear (+X), hung at its front edge: a rounded triangle, a little hollow, pink inside.
static func _ear(s: Shapes) -> void:
	var rings := 7
	var sides := 30
	var grid := []
	for face: float in [1.0, -1.0]:
		var rows := []
		for r in rings + 1:
			var t := float(r) / rings
			var row := []
			for k in sides:
				var a := TAU * k / sides
				# wide above, pointed below
				var wide := 0.66 + 0.10 * cos(a - 0.9) - 0.05 * sin(a * 3.0)
				var tall := 0.80 + 0.10 * sin(a * 2.0 + 0.4)
				var p := Vector2(cos(a) * wide * (1.0 + 0.22 * sin(a)), sin(a) * tall) * t
				var hollow := 0.16 * (p.x * p.x + p.y * p.y) + 0.035 * sin(a * 5.0) * t * t * t
				row.append(Vector3(p.x + 0.52, p.y - 0.18, hollow - 0.10 + face * 0.05 * sqrt(1.0 - 0.96 * t * t)))
			rows.append(row)
		grid.append(rows)
	for f in 2:
		var rows: Array = grid[f]
		var face := 1.0 - 2.0 * f
		var normal := func(r: int, k: int) -> Vector3:
			if r == 0:
				return Vector3(0, 0, face)
			var along: Vector3 = rows[mini(r + 1, rings)][k] - rows[r - 1][k]
			var round_: Vector3 = rows[r][(k + 1) % sides] - rows[r][(k + sides - 1) % sides]
			var n := along.cross(round_).normalized()
			return n if n.z * face > 0.0 else -n
		for r in rings:
			var col := PINK if f == 0 and r < rings - 2 else (PINK.lerp(GREY, 0.55) if f == 0 and r < rings - 1 else GREY)
			for k in sides:
				var j := (k + 1) % sides
				s._corner_quad([rows[r][k], rows[r + 1][k], rows[r + 1][j], rows[r][j]],
					[normal.call(r, k), normal.call(r + 1, k), normal.call(r + 1, j), normal.call(r, j)], col)


## The trunk from its root, raised to trumpet, with rings all along.
static func _nose(s: Shapes) -> void:
	var way := soft([[Vector3(0, 0.10, -0.30), Vector2(0.33, 0.36), GREY], [Vector3(0, 0.02, 0.0), Vector2(0.30, 0.32), GREY],
		[Vector3(0, -0.22, 0.30), Vector2(0.245, 0.25), GREY], [Vector3(0, -0.34, 0.66), Vector2(0.205, 0.205), GREY],
		[Vector3(0, -0.18, 0.98), Vector2(0.175, 0.175), GREY], [Vector3(0, 0.16, 1.10), Vector2(0.155, 0.155), GREY],
		[Vector3(0, 0.48, 1.05), Vector2(0.15, 0.15), GREY], [Vector3(0, 0.62, 1.10), Vector2(0.18, 0.17), GREY]], 6)
	for i in way.size():
		if i > 6 and i < way.size() - 3 and i % 2 == 0:
			way[i][1] *= 1.05
			way[i][2] = GREY * 0.95
	# the open end: over the lip and back in
	var tip: Vector3 = way[-1][0]
	var out: Vector3 = (tip - (way[-2][0] as Vector3)).normalized()
	way.append([tip + out * 0.03, Vector2(0.16, 0.15), PINK])
	way.append([tip + out * 0.035, Vector2(0.11, 0.10), PINK])
	way.append([tip + out * 0.045, Vector2(0.08, 0.07), Color(0.35, 0.16, 0.18)])
	way.append([tip + out * 0.05, Vector2(0.004, 0.004), Color(0.25, 0.10, 0.12)])
	s.loft(way, 20)


## More sections between those of a loft, on a soft curve through them.
static func soft(rows: Array, steps: int) -> Array:
	var out := []
	for i in rows.size() - 1:
		var a: Array = rows[maxi(i - 1, 0)]
		var b: Array = rows[i]
		var c: Array = rows[i + 1]
		var d: Array = rows[mini(i + 2, rows.size() - 1)]
		for k in steps:
			var t := float(k) / steps
			var size: Vector2 = (b[1] as Vector2).cubic_interpolate(c[1], a[1], d[1], t)
			out.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t), size.max(Vector2.ONE * 0.002), (b[2] as Color).lerp(c[2], t)])
	out.append(rows[-1])
	return out
