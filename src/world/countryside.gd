class_name Countryside
extends Node3D
## What lies round the town: flat meadows at its edge, then hills with fields, hedgerows and woods
## that turn blue in the haze, and to the north the old town climbing its hill round the church.

const FLAT := Rect2(-222, -156, 444, 392)  ## the ground stays level here
const SIZE := 3000.0  ## the woods map covers this much
const HILL := Vector2(-40, -330)  ## middle of the old town's hill

var _wood := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _plants: Foliage


func _init(plants: Foliage) -> void:
	_plants = plants
	_wood.seed = 4
	_wood.frequency = 0.0042
	_wood.fractal_octaves = 3
	_bumps.seed = 11
	_bumps.frequency = 0.0021
	_bumps.fractal_octaves = 3


func _ready() -> void:
	_terrain()
	_woods()
	_old_town()


## How far p is outside the flat part.
static func outside(p: Vector2) -> float:
	var q := (p - FLAT.get_center()).abs() - FLAT.size * 0.5
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()


func height(p: Vector2) -> float:
	var d := outside(p)
	var h := smoothstep(0.0, 900.0, d) * (95.0 + 90.0 * _bumps.get_noise_2dv(p))
	h += smoothstep(0.0, 160.0, d) * (3.0 + 5.0 * _bumps.get_noise_2dv(p * 4.0))
	# the two big streets run out between the hills
	for z in [TownMap.MAIN_Z, TownMap.SCHUL_Z]:
		h *= smoothstep(6.0, 130.0, absf(p.y - z)) if absf(p.x) > 200.0 else 1.0
	# the old town's hill
	var k := (p - HILL) / Vector2(330.0, 175.0)
	h = maxf(h, 46.0 * smoothstep(1.0, 0.12, k.length()) * smoothstep(0.0, 60.0, d))
	return h - 0.05


## Woods stand where this is positive, never close to the town or on the old town's hill.
func wooded(p: Vector2) -> float:
	var far := smoothstep(60.0, 260.0, outside(p))
	return _wood.get_noise_2dv(p) - 0.10 + 0.35 * (far - 1.0) - smoothstep(1.5, 0.9, ((p - HILL) / Vector2(330.0, 175.0)).length())


func _terrain() -> void:
	var radii := [0.0, 90.0, 150.0]
	var r := 180.0
	while r < 1500.0:
		radii.append(r)
		r += 9.0 + r * 0.035
	var segs := 160
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for ring: float in radii:
		for i in segs + 1:
			var a := TAU * i / segs
			var p := Vector2(cos(a), sin(a)) * ring + Vector2(0, 30)
			v.append(Vector3(p.x, height(p), p.y))
	for k in radii.size() - 1:
		for i in segs:
			var q := k * (segs + 1) + i
			idx.append_array([q, q + segs + 1, q + 1, q + 1, q + segs + 1, q + segs + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/countryside.gdshader")
	mat.set_shader_parameter("tex", preload("res://assets/textures/grass.png"))
	mat.set_shader_parameter("cloud", preload("res://assets/textures/concrete.png"))
	var woods := Image.create(256, 256, false, Image.FORMAT_L8)
	for y in 256:
		for x in 256:
			var p := (Vector2(x + 0.5, y + 0.5) / 256.0 - Vector2(0.5, 0.5)) * SIZE
			woods.set_pixel(x, y, Color.WHITE * clampf(wooded(p) * 5.0 + 0.5, 0.0, 1.0))
	mat.set_shader_parameter("woods", ImageTexture.create_from_image(woods))
	mat.set_shader_parameter("size", SIZE)
	mi.material_override = mat
	add_child(mi)


## Woods on the hills, hedgerows and single trees in the fields.
func _woods() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var many := 0
	var tries := 0
	while many < 2600 and tries < 30000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(0.03, 1.0)) * 1000.0
		var p := Vector2(cos(a), sin(a)) * r + Vector2(0, 30)
		var w := wooded(p)
		var d := outside(p)
		if d < 14.0 or absf(p.y - TownMap.MAIN_Z) < 14.0 or absf(p.y - TownMap.SCHUL_Z) < 12.0:
			continue
		if w < 0.0 and not (d < 240.0 and rng.randf() < 0.05):
			continue
		var conifer := _bumps.get_noise_2dv(p * 6.0) > 0.12
		var kind: String = "fichte" if conifer and w > 0.0 else Foliage.TREES[rng.randi() % 4]
		_plants.add(kind, Vector3(p.x, height(p) - 0.3, p.y), rng.randf_range(10.0, 16.0), rng.randf() * TAU, d > 40.0)
		many += 1
	# an avenue along the two big streets where they leave the town
	for z in [TownMap.MAIN_Z, TownMap.SCHUL_Z]:
		var x := 214.0
		while x < 560.0:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var p := Vector2(sx * x, z + sz * 10.5)
					_plants.add("linde", Vector3(p.x, height(p) - 0.1, p.y), rng.randf_range(8.5, 10.5), rng.randf() * TAU, x > 240.0)
			x += 14.0


## Rows of red roofs up the hill behind the square, and the church on top.
func _old_town() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var made := []
	for row in 9:
		var z := -172.0 - row * 17.0
		var half := 185.0 - row * 9.0
		var x := HILL.x - half + rng.randf() * 10.0
		while x < HILL.x + half:
			var p := Vector2(x, z + rng.randf_range(-4.0, 4.0))
			if p.distance_to(HILL + Vector2(0, 24)) > 30.0 and rng.randf() < 0.86:
				made.append(p)
			x += rng.randf_range(12.0, 17.0)
	# the same few houses again and again, drawn together
	var models := ["a", "c", "e", "h", "k", "n"]
	var lists := {}
	for p: Vector2 in made:
		var m: String = models[rng.randi() % models.size()]
		var turn := rng.randf_range(-0.25, 0.25) + PI + (PI / 2 if rng.randf() < 0.3 else 0.0)
		var s := rng.randf_range(8.0, 10.5)
		(lists.get_or_add(m, []) as Array).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(s, s * 1.15, s)),
			Vector3(p.x, height(p) - 0.6, p.y)))
		if rng.randf() < 0.55:
			var q := p + Vector2(rng.randf_range(-9.0, 9.0), 8.5)
			_plants.add(Foliage.TREES[rng.randi() % 3], Vector3(q.x, height(q) - 0.3, q.y), rng.randf_range(5.0, 8.0), rng.randf() * TAU, true)
	for m in lists:
		Facades.many(self, load("res://assets/kenney/suburban/building-type-%s.glb" % m), lists[m])
	var church := MeshInstance3D.new()
	church.mesh = _church()
	church.position = Vector3(HILL.x, height(HILL + Vector2(0, 24)) - 0.5, HILL.y + 24.0)
	church.rotation.y = -0.35
	add_child(church)


## A baroque village church: white walls, red nave, square tower with a clock and an onion dome.
func _church() -> ArrayMesh:
	var s := Shapes.new()
	var wall := Color(0.94, 0.90, 0.81)
	var stone := Color(0.74, 0.68, 0.58)
	var red := Color(0.62, 0.28, 0.20)
	var glass := Color(0.20, 0.25, 0.32)
	var copper := Color(0.36, 0.55, 0.48)
	# nave along Z, behind the tower
	s.box(Vector3(0, 6, -17), Vector3(13, 12, 26), wall)
	var gable := PackedVector2Array([Vector2(-7.2, 11.6), Vector2(7.2, 11.6), Vector2(0, 20)])
	s.plate(gable, 26.8, red, Vector3(0, 0, -17))
	s.plate(PackedVector2Array([Vector2(-6.5, 11.7), Vector2(6.5, 11.7), Vector2(0, 19.2)]), 27.0, wall, Vector3(0, 0, -17))
	for side in [-1.0, 1.0]:
		for k in 5:
			var at := Vector3(side * 6.52, 6.2, -7.0 - k * 5.0)
			s.box(at, Vector3(0.12, 5.6, 1.7), stone)
			s.box(at + Vector3(side * 0.05, 0, 0), Vector3(0.12, 5.0, 1.2), glass)
	# tower
	s.box(Vector3(0, 13, 0), Vector3(7.2, 26, 7.2), wall)
	for y in [9.0, 18.5, 26.0]:
		s.box(Vector3(0, y, 0), Vector3(7.8, 0.5, 7.8), stone)
	for c in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		s.box(Vector3(c.x * 3.45, 13, c.y * 3.45), Vector3(0.8, 26, 0.8), stone)
	for q in 4:
		var b := Basis(Vector3.UP, q * PI / 2)
		s.box(b * Vector3(0, 21.6, 3.62), Vector3(1.9, 4.2, 0.12), Color(0.24, 0.20, 0.17), b)
		s.at = Transform3D(b * Basis(Vector3.RIGHT, PI / 2), b * Vector3(0, 15.6, 3.62))
		s.tube(Vector3.ZERO, Vector3(0, 0.18, 0), 1.7, 1.7, Color(0.16, 0.20, 0.32), 24)
		s.tube(Vector3(0, 0.1, 0), Vector3(0, 0.2, 0), 1.5, 1.5, Color(0.93, 0.92, 0.86), 24)
		s.box(Vector3(0, 0.24, -0.5), Vector3(0.14, 0.06, 1.1), Color(0.75, 0.58, 0.2))
		s.box(Vector3(0.35, 0.24, 0.1), Vector3(0.8, 0.06, 0.16), Color(0.75, 0.58, 0.2))
		s.at = Transform3D.IDENTITY
	s.finish("satin")
	s.turned([Vector2(5.1, 26.2), Vector2(4.4, 27.2), Vector2(3.0, 28.4), Vector2(2.7, 29.2), Vector2(3.3, 30.4), Vector2(3.6, 31.6),
		Vector2(3.2, 33.0), Vector2(2.0, 34.6), Vector2(0.9, 36.2), Vector2(0.35, 38.4), Vector2(0.12, 41.0)], copper, 8)
	s.finish("metal").ball(Vector3(0, 41.2, 0), 0.4, Color(0.95, 0.78, 0.3))
	s.box(Vector3(0, 42.6, 0), Vector3(0.12, 2.2, 0.12), Color(0.95, 0.78, 0.3))
	s.box(Vector3(0, 42.9, 0), Vector3(1.0, 0.12, 0.12), Color(0.95, 0.78, 0.3))
	return s.commit()
