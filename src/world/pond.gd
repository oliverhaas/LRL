class_name Pond
extends Node3D
## The pond in the park (TownMap.POND): field stones round the bank, reeds, water lilies, ducks, and
## water that mirrors what really stands there. A second camera, the first one seen in the water,
## draws the mirrored town into `_mirror`; it only runs while the water is near and in view.

const WATER_Y := TownMap.SIDEWALK_Y + 0.03
const UNMIRRORED := 2  ## the layer of ground and water: the mirror looks up from below them
const NEAR := 17.0  ## the mirror works up to here from the bank, and fades out until FAR: it draws the town twice
const FAR := 25.0
const SIGHT := 90.0  ## how far the mirror sees; beyond it nothing stands high enough to be in the water
const WIDER := 1.12  ## the mirror sees a little more than the screen, for the ripples to reach into
## Reeds along the bank: angle in turns (0 is east, 0.25 south) and how far they reach along it. None
## to the north, where the path comes and the ducks are fed.
const REEDS := [[0.06, 0.035], [0.17, 0.05], [0.335, 0.045], [0.45, 0.03], [0.565, 0.04]]
## Water lilies: angle in turns, distance from the middle, radius of the patch.
const LILIES := [[0.115, 6.3, 1.3], [0.405, 6.2, 1.5], [0.25, 6.7, 0.9], [0.92, 6.6, 0.9]]

var ducks: Ducks
var _shrink := 0.5  ## size of the mirror against the screen, 0: only clouds in the water
var _water: ShaderMaterial
var _mirror: SubViewport
var _eye: Camera3D
var _gaps: Array[Vector2] = []  ## angles between which no stone lies
var _middle := Vector3(TownMap.POND.x, WATER_Y, TownMap.POND.y)


func _ready() -> void:
	process_priority = 100  # after the player has moved
	var surface := water(_middle, TownMap.POND.z + 0.15)
	surface.layers = UNMIRRORED
	add_child(surface)
	_water = surface.material_override
	_water.set_shader_parameter("wider", WIDER)
	_make_mirror()
	_stones()
	_plants()
	ducks = Ducks.new()
	for l in LILIES:
		ducks.keep_off.append(Vector3(_at(l[0], l[1]).x, _at(l[0], l[1]).z, l[2]))
	add_child(ducks)
	add_to_group("graphics")


func set_graphics(g: Dictionary) -> void:
	_shrink = g.mirror


## A point on the water.
func _at(turns: float, r: float) -> Vector3:
	return _middle + Vector3(cos(turns * TAU), 0, sin(turns * TAU)) * r


# --- water --------------------------------------------------------------------------------------

## A round piece of water with its surface at centre. The fountain has two of them, clear ones
## `basin` deep.
static func water(centre: Vector3, radius: float, basin := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	mi.mesh = plane
	mi.position = centre
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/water.gdshader")
	mat.set_shader_parameter("clouds", preload("res://assets/textures/clouds.webp"))
	mat.set_shader_parameter("ripples", preload("res://assets/textures/concrete_n.png"))
	mat.set_shader_parameter("noise_map", preload("res://assets/textures/concrete.png"))
	mat.set_shader_parameter("pond", Vector3(centre.x, centre.z, radius))
	mat.set_shader_parameter("basin", basin > 0.0)
	mat.set_shader_parameter("deep", basin)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.size = Vector2i(16, 16)
	_mirror.use_hdr_2d = true
	_mirror.msaa_3d = Viewport.MSAA_2X
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror)
	_eye = Camera3D.new()
	_eye.cull_mask = 1
	_mirror.add_child(_eye)
	_water.set_shader_parameter("mirror", _mirror.get_texture())


func _process(_dt: float) -> void:
	var birds := PackedVector4Array()
	for d in ducks.wakes():
		birds.append(d)
	_water.set_shader_parameter("birds", birds)
	var cam := get_viewport().get_camera_3d()
	var on := 0.0
	if cam:
		var far := cam.global_position.distance_to(_middle) - TownMap.POND.z
		on = smoothstep(FAR, NEAR, far) if _shrink > 0.0 and _in_view(cam) and cam.global_position.y > WATER_Y + 0.05 else 0.0
	_water.set_shader_parameter("mirrored", on)
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on > 0.0 else SubViewport.UPDATE_DISABLED
	if on > 0.0:
		_follow(cam)


## Puts the mirror's camera where the first one appears in the water. Its picture is upside down.
func _follow(cam: Camera3D) -> void:
	if _eye.environment == null and cam.get_world_3d().environment:
		var env: Environment = cam.get_world_3d().environment.duplicate()
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.glow_enabled = false
		env.adjustment_enabled = false
		_eye.environment = env
	var size := Vector2i(get_viewport().get_visible_rect().size * _shrink)
	if _mirror.size != size:
		_mirror.size = size
	var t := cam.global_transform.orthonormalized()
	var flip := Vector3(1, -1, 1)
	_eye.global_transform = Transform3D(Basis(t.basis.x * flip, -(t.basis.y * flip), t.basis.z * flip),
		Vector3(t.origin.x, 2.0 * WATER_Y - t.origin.y, t.origin.z))
	_eye.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * WIDER))
	_eye.keep_aspect = cam.keep_aspect
	_eye.near = cam.near
	_eye.far = minf(cam.far, SIGHT)


func _in_view(cam: Camera3D) -> bool:
	var r: float = TownMap.POND.z
	for plane in cam.get_frustum():
		var out := true
		for c in [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(-r, 0, r), Vector3(r, 0, r)]:
			out = out and plane.is_point_over(_middle + c)
		if out:
			return false
	return true


# --- the bank -----------------------------------------------------------------------------------

## A bank of damp earth, and field stones on it: big ones and small ones, some rows of them, with gaps
## where the grass comes down to the water.
func _stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var noise := FastNoiseLite.new()
	noise.frequency = 1.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0: float = TownMap.POND.z
	var base := _earth(st, noise)
	var a := 0.0
	while a < TAU - 0.03:
		var left := (TAU - a) * r0
		var dice := rng.randf()
		if dice < 0.16 and left > 1.6:
			var gap := rng.randf_range(0.5, 1.2)
			_gaps.append(Vector2(a, a + gap / r0))
			for i in rng.randi_range(2, 5):
				var s := rng.randf_range(0.05, 0.11)
				base = _field_stone(st, base, a + rng.randf() * gap / r0, rng.randf_range(-0.12, 0.35), Vector3(s, s * 0.7, s * 1.3), rng, noise)
			a += gap / r0
			continue
		var wide := rng.randf_range(0.24, 0.46) if dice < 0.45 else (rng.randf_range(0.5, 0.8) if dice < 0.83 else rng.randf_range(0.85, 1.10))
		wide = minf(wide, left)
		var tall := wide * rng.randf_range(0.24, 0.36) + 0.04
		base = _field_stone(st, base, a + wide * 0.5 / r0, rng.randf_range(0.0, 0.14) + wide * 0.08,
			Vector3(minf(wide * rng.randf_range(0.36, 0.48), 0.42), tall, wide * 0.54), rng, noise)
		# smaller ones lean against it, in the grass and in the water
		for i in rng.randi_range(0, 3):
			var s := rng.randf_range(0.06, 0.17)
			var off := rng.randf_range(0.36, 0.62) if rng.randf() < 0.6 else rng.randf_range(-0.42, -0.24)
			base = _field_stone(st, base, a + rng.randf() * wide / r0, off, Vector3(s, s * rng.randf_range(0.55, 0.8), s * 1.25), rng, noise)
		a += wide * 0.97 / r0
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/stone.gdshader")
	mat.set_shader_parameter("noise_map", preload("res://assets/textures/concrete.png"))
	mat.set_shader_parameter("water_y", WATER_Y)
	mi.material_override = mat
	add_child(mi)


## The bank: from below the water up over its edge and down into the grass.
func _earth(st: SurfaceTool, noise: FastNoiseLite) -> int:
	const SIDES := 200
	const ROWS := [[-0.75, -0.16], [-0.30, -0.02], [-0.02, 0.045], [0.22, 0.03], [0.50, -0.05]]
	for i in SIDES:
		var out := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		for k in ROWS.size():
			var n := noise.get_noise_2dv(Vector2(out.x, out.z) * 5.0 + Vector2(k * 0.3, 0))
			var row: Array = ROWS[k]
			var c := Color(0.27, 0.215, 0.14).lerp(Color(0.20, 0.23, 0.10), clampf(0.4 + n + 0.25 * (k - 2), 0.0, 1.0))
			st.set_color(c.srgb_to_linear())
			st.set_uv(Vector2(i, k))
			st.add_vertex(_middle + out * (TownMap.POND.z + float(row[0]) + n * 0.16) + Vector3(0, float(row[1]) + n * 0.012, 0))
	var rows := ROWS.size()
	for i in SIDES:
		for k in rows - 1:
			var p := i * rows + k
			var q := ((i + 1) % SIDES) * rows + k
			for v in [p, p + 1, q, q, p + 1, q + 1]:
				st.add_index(v)
	return SIDES * rows


## A stone at angle `a`, `off` metres outside the edge of the water.
func _field_stone(st: SurfaceTool, base: int, a: float, off: float, size: Vector3, rng: RandomNumberGenerator, noise: FastNoiseLite) -> int:
	var at := _middle + Vector3(cos(a), 0, sin(a)) * (TownMap.POND.z + off) + Vector3(0, -0.02 if off < 0.3 else -0.05, 0)
	var turn := Basis(Vector3.UP, -a + rng.randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12))
	var grey := rng.randf_range(0.38, 0.64)
	var warm := rng.randf()
	var tint := Color(grey * lerpf(0.98, 1.10, warm), grey, grey * lerpf(1.02, 0.82, warm))
	return _stone(st, base, at, turn, size, tint.srgb_to_linear(), noise)


## A ball pushed in and out by noise, flat on top like a stone one likes to step on.
func _stone(st: SurfaceTool, base: int, at: Vector3, turn: Basis, size: Vector3, c: Color, noise: FastNoiseLite) -> int:
	const RINGS := 10
	const SIDES := 20
	st.set_smooth_group(0)
	for i in RINGS + 1:
		for k in SIDES:
			var th := PI * i / RINGS
			var ph := TAU * k / SIDES
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			# between a ball and a block
			var block := d / maxf(maxf(absf(d.x), absf(d.y)), absf(d.z))
			var p := d.lerp(block, 0.38)
			p *= 0.95 + 0.22 * noise.get_noise_3dv(d * 1.1 + at * 3.0) + 0.05 * noise.get_noise_3dv(d * 3.4 + at * 5.0)
			# damp and mossy at the foot
			var moss := Color(0.16, 0.2, 0.08)
			st.set_color(c.lerp(moss, 0.55 * smoothstep(0.1, -0.5, d.y)))
			st.set_uv(Vector2(ph, th))
			st.add_vertex(at + turn * (p * size))
	for i in RINGS:
		for k in SIDES:
			var p0 := base + i * SIDES + k
			var p1 := base + i * SIDES + (k + 1) % SIDES
			for v in [p0, p0 + SIDES, p1, p1, p0 + SIDES, p1 + SIDES]:
				st.add_index(v)
	return base + (RINGS + 1) * SIDES


# --- reeds and lilies ---------------------------------------------------------------------------

func _plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in REEDS:
		var half: float = r[1]
		for i in int(half * 2600.0):
			var u := rng.randf_range(-1.0, 1.0)
			var deep := rng.randf()
			var foot := _at(r[0] + u * half, TownMap.POND.z - 0.25 - deep * 0.95 * sqrt(1.0 - u * u))
			var tall := rng.randf_range(0.8, 1.55) * (1.0 - 0.35 * absf(u))
			if i % 9 == 0:
				_cattail(st, rng, foot, tall * 1.12)
			else:
				_blade(st, rng, foot, tall)
	# grass hangs over the bank, thick in the gaps between the stones and thin behind them
	for i in 150:
		var a := rng.randf() * TAU
		var off := rng.randf_range(0.42, 0.62)
		if i < _gaps.size() * 7:
			var g: Vector2 = _gaps[i % _gaps.size()]
			a = lerpf(g.x, g.y, rng.randf())
			off = rng.randf_range(0.02, 0.40)
		var foot := _middle + Vector3(cos(a), 0, sin(a)) * (TownMap.POND.z + off)
		for k in rng.randi_range(6, 12):
			_blade(st, rng, foot + Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09)), rng.randf_range(0.16, 0.40))
	for l in LILIES:
		var mid := _at(l[0], l[1])
		var pads: Array[Vector3] = []
		for i in 90:
			var off := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (l[2] as float)
			var p := Vector3(mid.x + off.x, rng.randf_range(0.14, 0.25), mid.z + off.y)
			var free := Vector2(p.x - _middle.x, p.z - _middle.z).length() < TownMap.POND.z - 0.45
			for q in pads:
				free = free and Vector2(q.x - p.x, q.z - p.z).length() > (q.y + p.y) * 0.93
			if free:
				pads.append(p)
				_pad(st, rng, Vector3(p.x, WATER_Y + 0.012, p.z), p.y)
				if pads.size() % 5 == 2:
					_lily(st, rng, Vector3(p.x, WATER_Y + 0.03, p.z) + Vector3(p.y * 0.9, 0, 0), rng.randf() < 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/reeds.gdshader")
	mat.set_shader_parameter("water_y", WATER_Y)
	mi.material_override = mat
	add_child(mi)


## A corner of a plant: UV.x says how far it gives way to the wind.
func _corner(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, sway: float) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(Vector2(sway, 0))
	st.add_vertex(p)


func _face(st: SurfaceTool, p: Array, n: Array, c: Array, sway: Array) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		_corner(st, p[i], n[i], c[i], sway[i])


## A long leaf that bends over at the top.
func _blade(st: SurfaceTool, rng: RandomNumberGenerator, foot: Vector3, tall: float) -> void:
	const STEPS := 5
	var a := rng.randf() * TAU
	var lean := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-lean.z, 0, lean.x)
	var bend := rng.randf_range(0.08, 0.5) * tall
	var wide := rng.randf_range(0.012, 0.024)
	var shade := rng.randf()
	var low := Color(0.20, 0.27, 0.10)
	var high := Color(0.45, 0.56, 0.22).lerp(Color(0.62, 0.60, 0.30), shade * shade)
	var pts := []
	for i in STEPS + 1:
		var t := float(i) / STEPS
		pts.append(foot + Vector3(0, -0.1 + (tall + 0.1) * (t - 0.18 * bend * t * t * t), 0) + lean * bend * t * t * t)
	for i in STEPS:
		var t0 := float(i) / STEPS
		var t1 := float(i + 1) / STEPS
		var w0 := side * wide * (1.0 - t0 * t0)
		var w1 := side * wide * (1.0 - t1 * t1)
		var n := (lean * 0.55 + Vector3.UP).normalized()
		_face(st, [pts[i] - w0, pts[i] + w0, pts[i + 1] + w1, pts[i + 1] - w1], [n, n, n, n],
			[low.lerp(high, t0), low.lerp(high, t0), low.lerp(high, t1), low.lerp(high, t1)],
			[t0 * t0, t0 * t0, t1 * t1, t1 * t1])


## A stalk with a brown club.
func _cattail(st: SurfaceTool, rng: RandomNumberGenerator, foot: Vector3, tall: float) -> void:
	var a := rng.randf() * TAU
	var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.12)
	var green := Color(0.40, 0.47, 0.20)
	var brown := Color(0.36, 0.20, 0.10)
	var rings := [[0.0, 0.007, green], [0.80, 0.006, green], [0.805, 0.021, brown], [0.83, 0.025, brown], [0.94, 0.025, brown],
		[0.965, 0.018, brown], [0.97, 0.004, green], [1.08, 0.002, green]]
	const SIDES := 6
	for i in rings.size() - 1:
		for k in SIDES:
			var p := []
			var n := []
			var c := []
			var s := []
			for e in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var ring: Array = rings[e[0]]
				var out := Vector3(cos(TAU * e[1] / SIDES), 0, sin(TAU * e[1] / SIDES))
				var t: float = ring[0]
				p.append(foot + Vector3.UP * tall * t + lean * t * t + out * (ring[1] as float))
				n.append(out)
				c.append(ring[2])
				s.append(t * t)
			_face(st, p, n, c, s)


## A round leaf with a notch, its rim a little up.
func _pad(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, r: float) -> void:
	const SIDES := 18
	var turn := rng.randf() * TAU
	var green := Color(0.25, 0.42, 0.14).lerp(Color(0.42, 0.55, 0.20), rng.randf())
	var rim := green.lerp(Color(0.55, 0.38, 0.22), rng.randf_range(0.1, 0.5))
	for k in SIDES:
		var a0 := turn + 0.18 + (TAU - 0.36) * k / SIDES
		var a1 := turn + 0.18 + (TAU - 0.36) * (k + 1) / SIDES
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var ribs := green.darkened(0.13) if k % 2 == 0 else green
		_face(st, [at, at + d0 * r * 0.88, at + d1 * r * 0.88, at], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP],
			[green.lightened(0.08), ribs, green, green], [0, 0, 0, 0])
		var up := Vector3(0, r * 0.06, 0)
		_face(st, [at + d0 * r * 0.88, at + d0 * r + up, at + d1 * r + up, at + d1 * r * 0.88],
			[Vector3.UP, (Vector3.UP - d0 * 0.6).normalized(), (Vector3.UP - d1 * 0.6).normalized(), Vector3.UP], [ribs, rim, rim, green], [0, 0, 0, 0])


## Two rings of pointed petals round a yellow heart.
func _lily(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, pink: bool) -> void:
	var tip := Color(0.96, 0.62, 0.74) if pink else Color(0.98, 0.97, 0.93)
	var root := Color(0.98, 0.86, 0.88) if pink else Color(0.93, 0.92, 0.74)
	var turn := rng.randf()
	for ring in 3:
		var n := 9 - ring * 2
		var long := 0.125 - ring * 0.028
		var rise: float = [0.25, 0.75, 1.3][ring]
		for k in n:
			var a := turn + ring * 0.35 + TAU * k / n
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x) * long * 0.27
			var dir := (d * cos(rise) + Vector3.UP * sin(rise)) * long
			var up := (Vector3.UP * cos(rise) - d * sin(rise)).lerp(Vector3.UP, 0.4).normalized()
			_face(st, [at + dir * 0.1, at + dir * 0.55 - side, at + dir + Vector3.UP * long * 0.12, at + dir * 0.55 + side], [up, up, up, up],
				[root, root.lerp(tip, 0.6), tip, root.lerp(tip, 0.6)], [0, 0, 0, 0])
	for k in 6:
		var d := Vector3(cos(TAU * k / 6), 0, sin(TAU * k / 6)) * 0.022
		var e := Vector3(cos(TAU * (k + 1) / 6), 0, sin(TAU * (k + 1) / 6)) * 0.022
		var h := at + Vector3.UP * 0.045
		_face(st, [h + Vector3.UP * 0.012, h + d, h + e, h + Vector3.UP * 0.012], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP],
			[Color(0.98, 0.80, 0.2), Color(0.95, 0.62, 0.1), Color(0.95, 0.62, 0.1), Color(0.98, 0.8, 0.2)], [0, 0, 0, 0])
