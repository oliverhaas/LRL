class_name Oddities
extends Node3D
## The slow punishers for the Spielstraße, nose toward +Z like the car models: a steamroller with its
## driver, and a giant snail. roll() moves their parts.

const RED := Color(0.80, 0.15, 0.11)
const GREEN := Color(0.13, 0.38, 0.23)
const DARK := Color(0.13, 0.13, 0.14)
const BRASS := Color(0.90, 0.71, 0.30)
const STEEL := Color(0.62, 0.63, 0.64)
const SKIN := Color(0.80, 0.64, 0.40)
const BROWN := Color(0.52, 0.27, 0.13)
const ORANGE := Color(0.93, 0.60, 0.24)

static var _meshes := {}

var _wheels: Array = []  ## [node, radius]
var _stalks: Array[Node3D] = []
var _body: Node3D
var _way := 0.0


## A green steamroller: a steel-rimmed drum in a fork at the front, the boiler with its chimney, two
## big spoked wheels at the back, a flywheel, and a cab with a roof. About 5 m long and 3.4 m high.
static func steamroller() -> Node3D:
	var o := Oddities.new()
	o._part("engine", Vector3.ZERO)
	o._wheels.append([o._part("drum", Vector3(0, 0.75, 1.75)), 0.75])
	for side: float in [1.0, -1.0]:
		o._wheels.append([o._part("wheel", Vector3(side * 1.02, 1.0, -1.3)), 1.0])
	o._wheels.append([o._part("flywheel", Vector3(0.78, 2.02, 0.05)), -0.35])
	var driver := Folk.adult("male-c", 1)
	driver.scale = Vector3.ONE * 2.3
	driver.position = Vector3(-0.15, 1.02, -1.62)
	o.add_child(driver)
	var anim: AnimationPlayer = driver.find_children("*", "AnimationPlayer", true, false).front()
	if anim and anim.has_animation("idle"):
		anim.play("idle")
	o.add_child(_smoke())
	return o


## A giant snail: a long soft body on a wavy foot, two stalks with eyes and a spiral shell, striped
## brown and orange. About 4.4 m long and 3 m high.
static func snail() -> Node3D:
	var o := Oddities.new()
	o._body = o._part("snail", Vector3.ZERO)
	o._part("shell", Vector3(0, 1.53, -0.42))
	for side: float in [1.0, -1.0]:
		var stalk := o._part("stalk", Vector3(side * 0.20, 1.42, 1.72))
		stalk.rotation = Vector3(0.25, 0, -side * 0.28)
		o._stalks.append(stalk)
	return o


## Builds what takes long before it is needed.
static func warm() -> void:
	for name_: String in ["engine", "drum", "wheel", "flywheel", "snail", "shell", "stalk"]:
		_mesh(name_)


## Moves the parts as far as a way of `d` metres takes them.
func roll(d: float) -> void:
	_way += d
	for w in _wheels:
		(w[0] as Node3D).rotation.x = _way / float(w[1])
	for i in _stalks.size():
		var side := 1.0 - 2.0 * i
		_stalks[i].rotation = Vector3(0.25 + 0.14 * sin(_way * 1.7 + i), 0, side * (-0.28 + 0.10 * sin(_way * 1.3 + i * 2.0)))
	if _body:
		# it creeps: the body draws together and stretches
		_body.scale = Vector3(1.0 - 0.03 * sin(_way * 3.0), 1.0, 1.0 + 0.04 * sin(_way * 3.0))


func _part(name_: String, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(name_)
	mi.position = at
	add_child(mi)
	return mi


static func _mesh(name_: String) -> ArrayMesh:
	if not _meshes.has(name_):
		var s := Shapes.new().finish("satin")
		match name_:
			"engine":
				_engine(s)
			"drum":
				_drum(s)
			"wheel":
				_wheel(s)
			"flywheel":
				_flywheel(s)
			"snail":
				_snail(s)
			"shell":
				_shell(s)
			"stalk":
				_stalk(s)
		var m := s.commit()
		if name_ == "snail":
			m.surface_set_material(0, Elephant.skin(0.38))
		_meshes[name_] = m
	return _meshes[name_]


## Turned parts whose axis is X (wheels) or Z (the boiler).
static func _lying(s: Shapes, centre: Vector3, along: Vector3) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, -PI / 2) if along == Vector3.RIGHT else Basis(Vector3.RIGHT, PI / 2), centre)


static func _engine(s: Shapes) -> void:
	# boiler and smokebox with its round door
	_lying(s, Vector3(0, 1.75, 0), Vector3.BACK)
	s.turned([Vector2(0.60, -0.85), Vector2(0.62, -0.80), Vector2(0.62, 1.02)], GREEN, 32)
	s.finish("matt").turned([Vector2(0.60, 1.0), Vector2(0.645, 1.02), Vector2(0.645, 1.66), Vector2(0.62, 1.70), Vector2(0.52, 1.70)], DARK, 32)
	s.finish("satin").turned([Vector2(0.52, 1.69), Vector2(0.52, 1.74), Vector2(0.46, 1.79), Vector2(0.0, 1.83)], DARK * 1.5, 32)
	s.finish("metal")
	for z: float in [-0.55, 0.10, 0.92]:
		s.turned([Vector2(0.62, z - 0.05), Vector2(0.64, z - 0.04), Vector2(0.64, z + 0.04), Vector2(0.62, z + 0.05)], BRASS, 32)
	s.turned([Vector2(0.0, 1.88), Vector2(0.10, 1.87), Vector2(0.11, 1.82)], BRASS, 20)
	s.at = Transform3D.IDENTITY
	for i in 12:
		var a := TAU * i / 12.0
		s.ball(Vector3(cos(a) * 0.485, 1.75 + sin(a) * 0.485, 1.765), 0.026, BRASS, 5, 8)
	# chimney with a flared cap, steam dome, whistle, lamp
	s.at = Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.36))
	s.finish("satin").turned([Vector2(0.27, 2.30), Vector2(0.21, 2.42), Vector2(0.165, 2.54), Vector2(0.155, 3.30)], DARK, 24, true)
	s.finish("metal").turned([Vector2(0.158, 3.24), Vector2(0.18, 3.28), Vector2(0.25, 3.40), Vector2(0.255, 3.46), Vector2(0.21, 3.47), Vector2(0.15, 3.40)], BRASS, 24)
	s.at = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.42))
	s.turned([Vector2(0.23, 2.30), Vector2(0.22, 2.40), Vector2(0.22, 2.56), Vector2(0.17, 2.68), Vector2(0.0, 2.74)], BRASS, 24, true)
	s.at = Transform3D.IDENTITY
	s.tube(Vector3(0.16, 2.30, -0.30), Vector3(0.16, 2.72, -0.30), 0.03, 0.03, BRASS, 10)
	s.finish("satin").box(Vector3(0, 2.50, 1.86), Vector3(0.24, 0.28, 0.16), DARK, Basis.IDENTITY, 0.02)
	s.finish("gloss").ball(Vector3(0, 2.50, 1.95), 0.09, Color(1.0, 0.93, 0.70), 8, 14, Vector3(1, 1, 0.4))
	# the fork that holds the drum, from the head under the smokebox
	s.finish("satin").box(Vector3(0, 1.62, 1.92), Vector3(0.46, 0.34, 0.50), GREEN, Basis.IDENTITY, 0.05)
	s.box(Vector3(0, 1.58, 1.80), Vector3(2.16, 0.14, 0.24), GREEN, Basis.IDENTITY, 0.03)
	for side: float in [1.0, -1.0]:
		s.box(Vector3(side * 1.04, 1.14, 1.76), Vector3(0.09, 0.98, 0.20), GREEN, Basis.IDENTITY, 0.025)
		s.finish("metal").tube(Vector3(side * 0.98, 0.75, 1.75), Vector3(side * 1.13, 0.75, 1.75), 0.10, 0.09, BRASS, 14)
		s.finish("satin")
	# the frame, the tender with its bunker of coal, and the footplate
	s.box(Vector3(0, 1.12, -0.35), Vector3(0.86, 0.22, 2.5), DARK, Basis.IDENTITY, 0.02)
	s.box(Vector3(0, 0.98, -1.55), Vector3(1.48, 0.12, 1.40), DARK, Basis.IDENTITY, 0.02)
	for side: float in [1.0, -1.0]:
		s.box(Vector3(side * 0.72, 1.55, -1.55), Vector3(0.07, 1.05, 1.36), GREEN, Basis.IDENTITY, 0.025)
		# a lining as sign painters draw it
		for y: float in [1.18, 1.94]:
			s.box(Vector3(side * 0.757, y, -1.55), Vector3(0.006, 0.022, 1.14), BRASS)
		for z: float in [-2.12, -0.98]:
			s.box(Vector3(side * 0.757, 1.56, z), Vector3(0.006, 0.78, 0.022), BRASS)
	s.box(Vector3(0, 1.55, -2.22), Vector3(1.50, 1.05, 0.07), GREEN, Basis.IDENTITY, 0.025)
	s.box(Vector3(0, 1.45, -2.05), Vector3(1.36, 0.70, 0.28), DARK * 0.9)
	s.finish("gloss")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		s.ball(Vector3(rng.randf_range(-0.6, 0.6), 1.82 + rng.randf() * 0.10, rng.randf_range(-2.14, -1.94)), rng.randf_range(0.06, 0.10),
			Color(0.07, 0.07, 0.08), 3, 5)
	s.finish("satin").box(Vector3(0, 1.70, -0.86), Vector3(1.10, 1.30, 0.10), GREEN, Basis.IDENTITY, 0.03)
	# steering wheel on its column
	s.finish("metal").tube(Vector3(-0.15, 1.95, -0.92), Vector3(-0.15, 2.14, -1.16), 0.025, 0.025, STEEL, 8)
	var hub := Vector3(-0.15, 2.15, -1.17)
	var tilt := Basis(Vector3.RIGHT, -0.9)
	var last := Vector3.INF
	for i in 21:
		var a := TAU * i / 20.0
		var p := hub + tilt * Vector3(cos(a) * 0.23, 0, sin(a) * 0.23)
		if last != Vector3.INF:
			s.tube(last, p, 0.02, 0.02, DARK, 7, false)
		if i % 5 == 0 and i < 20:
			s.tube(hub, p, 0.012, 0.012, BRASS, 6, false)
		last = p
	# the roof on its posts, arched, with a pale rim
	for x: float in [-0.80, 0.80]:
		for z: float in [-0.30, -2.18]:
			s.finish("metal").tube(Vector3(x, 1.4 if z < -1.0 else 2.0, z), Vector3(x, 3.12, z), 0.028, 0.028, BRASS, 10)
		s.tube(Vector3(x, 2.0, -0.30), Vector3(x * 0.6, 2.0, -0.30), 0.028, 0.028, BRASS, 10)
	s.finish("satin")
	for i in 8:
		var x0 := -1.05 + 2.10 * i / 8.0
		var x1 := x0 + 2.10 / 8.0
		var y0 := 3.30 - 0.17 * x0 * x0
		var y1 := 3.30 - 0.17 * x1 * x1
		s.box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -1.24), Vector3(Vector2(x1 - x0, y1 - y0).length() + 0.012, 0.055, 2.30), GREEN * 0.85,
			Basis(Vector3.BACK, atan2(y1 - y0, x1 - x0)))
		for z: float in [-0.08, -2.40]:
			s.box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.03, z), Vector3(Vector2(x1 - x0, y1 - y0).length() + 0.012, 0.13, 0.03), Color(0.95, 0.90, 0.76),
				Basis(Vector3.BACK, atan2(y1 - y0, x1 - x0)))
	# cylinder and rod to the flywheel
	s.finish("metal").tube(Vector3(0.44, 2.28, 0.98), Vector3(0.44, 2.28, 0.62), 0.12, 0.12, STEEL, 16)
	s.tube(Vector3(0.44, 2.28, 0.62), Vector3(0.44, 2.10, 0.10), 0.025, 0.025, STEEL, 8)
	s.tube(Vector3(0.30, 2.02, 0.05), Vector3(0.86, 2.02, 0.05), 0.04, 0.04, STEEL, 10)


## The roller: 1.9 m wide, red discs set back in a bright steel rim.
static func _drum(s: Shapes) -> void:
	_lying(s, Vector3.ZERO, Vector3.RIGHT)
	s.finish("metal").turned([Vector2(0.66, -0.94), Vector2(0.735, -0.94), Vector2(0.75, -0.92), Vector2(0.75, -0.012), Vector2(0.735, 0.0), Vector2(0.75, 0.012),
		Vector2(0.75, 0.92), Vector2(0.735, 0.94), Vector2(0.66, 0.94)], STEEL, 48)
	s.finish("satin").turned([Vector2(0.0, -0.90), Vector2(0.16, -0.90), Vector2(0.18, -0.86), Vector2(0.62, -0.84), Vector2(0.665, -0.94)], RED, 40)
	s.turned([Vector2(0.665, 0.94), Vector2(0.62, 0.84), Vector2(0.18, 0.86), Vector2(0.16, 0.90), Vector2(0.0, 0.90)], RED, 40)
	s.at = Transform3D.IDENTITY
	for side: float in [1.0, -1.0]:
		for i in 6:
			var a := TAU * i / 6.0
			var way := Vector3(0, sin(a), cos(a))
			s.box(way * 0.40 + Vector3(side * 0.862, 0, 0), Vector3(0.045, 0.40, 0.085), RED * 1.08, Basis(Vector3.RIGHT, PI / 2 - a), 0.015)
		for i in 12:
			var a := TAU * (i + 0.5) / 12.0
			s.finish("metal").ball(Vector3(side * 0.865, sin(a) * 0.57, cos(a) * 0.57), 0.022, BRASS, 5, 8)
		s.finish("satin")


## A back wheel, 2 m high: steel tread with slanting cleats, red spokes, a brass hub.
static func _wheel(s: Shapes) -> void:
	_lying(s, Vector3.ZERO, Vector3.RIGHT)
	s.finish("metal").turned([Vector2(0.90, -0.23), Vector2(0.985, -0.23), Vector2(0.985, 0.23), Vector2(0.90, 0.23)], STEEL, 48)
	s.finish("satin").turned([Vector2(0.90, 0.232), Vector2(0.80, 0.20), Vector2(0.80, -0.20), Vector2(0.90, -0.232)], RED, 48)
	s.turned([Vector2(0.0, -0.24), Vector2(0.17, -0.24), Vector2(0.20, -0.20), Vector2(0.20, 0.20), Vector2(0.17, 0.24), Vector2(0.0, 0.24)], RED, 24)
	s.finish("metal").turned([Vector2(0.0, -0.30), Vector2(0.09, -0.29), Vector2(0.10, -0.24), Vector2(0.10, 0.24), Vector2(0.09, 0.29), Vector2(0.0, 0.30)], BRASS, 20)
	s.at = Transform3D.IDENTITY
	for i in 24:
		var a := TAU * i / 24.0
		s.finish("metal").box(Vector3(0, sin(a), cos(a)) * 0.988, Vector3(0.46, 0.024, 0.05), STEEL * 0.85, Basis(Vector3.RIGHT, PI / 2 - a) * Basis(Vector3.UP, 0.35), 0.006)
	s.finish("satin")
	for i in 10:
		var a := TAU * i / 10.0
		var way := Vector3(0, sin(a), cos(a))
		s.tube(way * 0.18 + Vector3(0.10 if i % 2 == 0 else -0.10, 0, 0), way * 0.82 + Vector3(0.04 if i % 2 == 0 else -0.04, 0, 0), 0.050, 0.036, RED, 10, false)


static func _flywheel(s: Shapes) -> void:
	_lying(s, Vector3.ZERO, Vector3.RIGHT)
	s.turned([Vector2(0.31, 0.055), Vector2(0.31, -0.055), Vector2(0.38, -0.055), Vector2(0.39, 0.0), Vector2(0.38, 0.055), Vector2(0.31, 0.055)], RED, 32)
	s.turned([Vector2(0.0, -0.07), Vector2(0.08, -0.07), Vector2(0.08, 0.07), Vector2(0.0, 0.07)], DARK, 16)
	s.at = Transform3D.IDENTITY
	for i in 5:
		var a := TAU * i / 5.0
		s.tube(Vector3.ZERO, Vector3(0, sin(a), cos(a)) * 0.33, 0.035, 0.026, RED, 8, false)


static func _smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 3.5, 1.36)
	p.amount = 14
	p.lifetime = 1.8
	p.preprocess = 1.8
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 9.0
	p.gravity = Vector3(0.3, 0.5, 0)
	p.initial_velocity_min = 1.1
	p.initial_velocity_max = 1.6
	var ball := SphereMesh.new()
	ball.radius = 0.24
	ball.height = 0.48
	ball.radial_segments = 14
	ball.rings = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.94, 0.94, 0.95)
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.36, 0.38)
	ball.material = mat
	p.mesh = ball
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size := Curve.new()  # out of the chimney small, a puff, then gone
	size.add_point(Vector2(0.0, 0.35))
	size.add_point(Vector2(0.45, 1.0))
	size.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = size
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	return p


static func _snail(s: Shapes) -> void:
	var pale := SKIN.lerp(Color(0.97, 0.92, 0.76), 0.55)
	s.finish("matt")  # the hide
	# the foot, flat with a wavy rim, then the body on it
	s.loft(Elephant.soft([[Vector3(0, 0.05, -2.30), Vector2(0.03, 0.02), pale], [Vector3(0, 0.08, -1.9), Vector2(0.34, 0.07), pale],
		[Vector3(0, 0.11, -1.0), Vector2(0.70, 0.10), pale], [Vector3(0, 0.12, 0.0), Vector2(0.80, 0.11), pale],
		[Vector3(0, 0.12, 1.0), Vector2(0.72, 0.11), pale], [Vector3(0, 0.12, 1.70), Vector2(0.52, 0.10), pale],
		[Vector3(0, 0.12, 2.02), Vector2(0.10, 0.05), pale]], 6), 28)
	s.loft(Elephant.soft([[Vector3(0, 0.12, -2.15), Vector2(0.03, 0.02), SKIN], [Vector3(0, 0.18, -1.7), Vector2(0.28, 0.13), SKIN],
		[Vector3(0, 0.36, -0.9), Vector2(0.54, 0.30), SKIN], [Vector3(0, 0.46, 0.1), Vector2(0.60, 0.40), SKIN],
		[Vector3(0, 0.56, 0.85), Vector2(0.52, 0.44), SKIN], [Vector3(0, 0.80, 1.32), Vector2(0.45, 0.46), SKIN],
		[Vector3(0, 1.08, 1.66), Vector2(0.42, 0.42), SKIN], [Vector3(0, 1.16, 1.98), Vector2(0.34, 0.34), SKIN],
		[Vector3(0, 1.14, 2.20), Vector2(0.18, 0.18), SKIN], [Vector3(0, 1.13, 2.28), Vector2(0.01, 0.01), SKIN]], 6), 28)
	# two feelers, cheeks and a smile
	for side: float in [1.0, -1.0]:
		s.tube(Vector3(side * 0.17, 0.92, 2.10), Vector3(side * 0.24, 0.78, 2.36), 0.05, 0.035, SKIN, 10)
		s.ball(Vector3(side * 0.24, 0.78, 2.36), 0.05, SKIN * 0.95, 7, 10)
		s.ball(Vector3(side * 0.27, 1.14, 2.10), 0.075, Color(0.95, 0.60, 0.50), 6, 10, Vector3(0.8, 0.7, 0.6))
	s.finish("satin")
	var mouth := []
	for i in 9:
		var a := lerpf(-0.75, 0.75, i / 8.0)
		mouth.append(Vector3(sin(a) * 0.24, 1.09 - cos(a) * 0.10, 2.05 + cos(a) * 0.19))
	s.pipe(mouth, 0.016, Color(0.35, 0.16, 0.12), 7)


## The shell: one tube wound up in a spiral, growing toward its mouth, with a stripe and growth lines.
static func _shell(s: Shapes) -> void:
	s.finish("gloss")
	const TURNS := 3.3
	const STEPS := 150
	var rows := [[Vector3(0, 0, 0.09), Vector2(0.004, 0.004), BROWN]]
	for i in STEPS + 1:
		var a := TAU * TURNS * i / STEPS
		var grown := exp((a - TAU * TURNS) * 0.135)
		var r := 0.90 * grown
		var tube := 0.50 * grown
		# the mouth comes down in front, onto the neck
		var turn := a - TAU * TURNS + 0.75
		var stripe := smoothstep(-0.25, 0.25, sin(a * 5.0))
		var line := 0.90 if i % 3 == 0 else 1.0
		var c := BROWN.lerp(ORANGE, stripe) * line
		rows.append([Vector3(0, -sin(turn) * r, cos(turn) * r), Vector2(tube * lerpf(1.55, 1.22, grown), tube) * (1.0 if i % 3 else 0.985), c])
	# lip and dark inside of the mouth
	var end: Vector3 = rows[-1][0]
	var way: Vector3 = (end - (rows[-2][0] as Vector3)).normalized()
	rows.append([end + way * 0.03, rows[-1][1] * 1.06, ORANGE.lightened(0.4)])
	rows.append([end + way * 0.06, rows[-2][1] * 0.98, ORANGE.lightened(0.4)])
	rows.append([end + way * 0.02, rows[-2][1] * 0.80, BROWN * 0.5])
	rows.append([end - way * 0.05, Vector2(0.01, 0.01), BROWN * 0.3])
	s.loft(rows, 22)


static func _stalk(s: Shapes) -> void:
	s.finish("gloss").loft(Elephant.soft([[Vector3(0, -0.12, 0), Vector2(0.12, 0.12), SKIN], [Vector3(0, 0.15, 0), Vector2(0.085, 0.085), SKIN],
		[Vector3(0, 0.50, 0.0), Vector2(0.065, 0.065), SKIN], [Vector3(0, 0.78, 0.0), Vector2(0.075, 0.075), SKIN]], 4), 14)
	s.ball(Vector3(0, 0.90, 0.02), 0.20, Color(0.98, 0.98, 0.96), 14, 20)
	s.ball(Vector3(0, 0.90, 0.165), 0.085, Color(0.05, 0.05, 0.06), 9, 14, Vector3(1, 1.1, 0.7))
	s.ball(Vector3(0.025, 0.935, 0.222), 0.02, Color.WHITE, 5, 8)
	# a heavy lid: it is a slow one
	s.ball(Vector3(0, 0.915, 0.0), 0.212, SKIN * 0.96, 12, 20, Vector3(1.0, 1.0, 0.86))
