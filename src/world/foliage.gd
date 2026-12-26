class_name Foliage
extends Node3D
## Trees and shrubs grown from code: a trunk with branches carries puffs of leaf cards, which take
## the light like a round crown (foliage.gdshader). add() collects them, flush() draws each kind as
## MultiMeshes per map cell: the full plant near the camera, one with fewer, bigger cards far away.

const CELL := 40.0
const FAR := 48.0  ## from here on a cell shows the simple plants
const SHRUB_CELL := 20.0
const SHRUB_FAR := 32.0
## Kinds: height, clear trunk, trunk radius, crown (centre height, radius, half height), number of
## puffs and their size, cards per puff and their size, atlas cell, colours in shade and in light.
const KINDS := {
	"linde": {"h": 9.0, "clear": 2.3, "r": 0.20, "mid": 5.7, "rx": 2.75, "ry": 3.1, "puffs": 24, "pr": 1.25,
		"cards": 17, "size": 1.35, "cell": 0, "dark": Color(0.10, 0.20, 0.05), "light": Color(0.46, 0.62, 0.19)},
	"ahorn": {"h": 8.6, "clear": 2.2, "r": 0.19, "mid": 5.3, "rx": 3.1, "ry": 2.8, "puffs": 24, "pr": 1.3,
		"cards": 17, "size": 1.4, "cell": 1, "dark": Color(0.13, 0.23, 0.05), "light": Color(0.58, 0.67, 0.20)},
	"kastanie": {"h": 9.6, "clear": 2.4, "r": 0.25, "mid": 5.9, "rx": 3.4, "ry": 3.3, "puffs": 28, "pr": 1.35,
		"cards": 17, "size": 1.5, "cell": 1, "dark": Color(0.07, 0.17, 0.05), "light": Color(0.34, 0.52, 0.16)},
	"birke": {"h": 9.8, "clear": 2.6, "r": 0.13, "mid": 6.1, "rx": 1.75, "ry": 3.5, "puffs": 24, "pr": 0.85,
		"cards": 14, "size": 1.0, "cell": 0, "birch": true, "dark": Color(0.18, 0.28, 0.07), "light": Color(0.62, 0.72, 0.27)},
	"kugel": {"h": 4.1, "clear": 1.75, "r": 0.09, "mid": 2.95, "rx": 1.2, "ry": 1.05, "puffs": 14, "pr": 0.62,
		"cards": 16, "size": 0.72, "cell": 1, "dark": Color(0.10, 0.20, 0.06), "light": Color(0.44, 0.61, 0.20)},
	"apfel": {"h": 3.9, "clear": 1.2, "r": 0.11, "mid": 2.6, "rx": 1.65, "ry": 1.1, "puffs": 16, "pr": 0.72,
		"cards": 16, "size": 0.84, "cell": 1, "fruit": Color(0.80, 0.14, 0.09), "dark": Color(0.11, 0.21, 0.06), "light": Color(0.50, 0.63, 0.23)},
	"fichte": {"h": 11.0, "cone": true, "clear": 0.9, "r": 0.16, "rx": 2.2, "cards": 330, "size": 1.5, "cell": 2,
		"dark": Color(0.04, 0.11, 0.06), "light": Color(0.21, 0.37, 0.18)},
	"hecke": {"h": 1.0, "clear": 0.0, "slab": true, "cards": 100, "size": 0.32, "cell": 0,
		"dark": Color(0.05, 0.12, 0.03), "light": Color(0.36, 0.53, 0.17)},
	"heckenende": {"h": 1.0, "clear": 0.0, "slab": true, "end": true, "cards": 42, "size": 0.32, "cell": 0,
		"dark": Color(0.05, 0.12, 0.03), "light": Color(0.36, 0.53, 0.17)},
	"kletterrose": {"h": 2.5, "clear": 0.0, "climb": true, "cards": 13, "size": 0.34, "cell": 0, "heads": 26,
		"dark": Color(0.08, 0.18, 0.05), "light": Color(0.38, 0.56, 0.19)},
	"busch": {"h": 1.3, "clear": 0.0, "r": 0.0, "mid": 0.55, "rx": 0.62, "ry": 0.5, "puffs": 8, "pr": 0.42,
		"cards": 13, "size": 0.5, "cell": 0, "dark": Color(0.08, 0.17, 0.05), "light": Color(0.40, 0.57, 0.20)},
	"hortensie": {"h": 1.2, "clear": 0.0, "r": 0.0, "mid": 0.45, "rx": 0.62, "ry": 0.42, "puffs": 11, "pr": 0.4,
		"cards": 13, "size": 0.47, "cell": 1, "heads": 15, "dark": Color(0.08, 0.18, 0.06), "light": Color(0.36, 0.55, 0.20)},
	"blumen": {"h": 0.5, "clear": 0.0, "r": 0.0, "mid": 0.12, "rx": 0.42, "ry": 0.14, "puffs": 7, "pr": 0.17,
		"cards": 10, "size": 0.25, "cell": 1, "heads": 20, "dark": Color(0.10, 0.20, 0.06), "light": Color(0.42, 0.60, 0.22)},
}
enum Detail { NEAR, FAR, HILL }
const SHADOW := 3
const TREES := ["linde", "ahorn", "kastanie", "birke"]
const VARIANTS := 2

static var _meshes := {}
static var _mats := {}

var _plants := {}  ## "kind/variant" -> {cell: Array[Transform3D]}


## A plant of this kind at pos, `tall` metres high (0: its own height).
## `backdrop` is for the hills: nobody comes near, so only its roughest shape is ever drawn.
func add(kind: String, pos: Vector3, tall := 0.0, yaw := 0.0, backdrop := false) -> void:
	var s: float = 1.0 if tall == 0.0 else tall / KINDS[kind].h
	add_stretched(kind, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos), backdrop)


func add_stretched(kind: String, at: Transform3D, backdrop := false) -> void:
	var variants := VARIANTS if not backdrop else 1
	var key := "%s/%d/%d" % [kind, absi(hash(at.origin.snapped(Vector3.ONE * 0.1))) % variants, int(backdrop)]
	var cells: Dictionary = _plants.get_or_add(key, {})
	var size := _cell_size(kind, backdrop)
	var cell := Vector2i(floori(at.origin.x / size), floori(at.origin.z / size))
	(cells.get_or_add(cell, []) as Array).append(at)


## Takes out the trees whose crown would reach into one of these boxes.
func keep_clear(boxes: Array[AABB]) -> void:
	for key: String in _plants:
		var k: Dictionary = KINDS[key.get_slice("/", 0)]
		if k.clear == 0.0 or key.ends_with("/1"):
			continue
		for cell in _plants[key]:
			_plants[key][cell] = _plants[key][cell].filter(func(at: Transform3D) -> bool:
				var s := at.basis.y.length()
				var r: float = k.rx * s * 0.9
				var crown := AABB(at.origin + Vector3(-r, k.clear * s, -r), Vector3(r * 2.0, k.h * s, r * 2.0))
				return not boxes.any(func(b: AABB) -> bool: return b.intersects(crown)))


static func _cell_size(kind: String, backdrop: bool) -> float:
	if backdrop:
		return CELL * 8.0
	return SHRUB_CELL if KINDS[kind].clear == 0.0 else CELL


func flush() -> void:
	for key: String in _plants:
		var kind := key.get_slice("/", 0)
		var variant := int(key.get_slice("/", 1))
		var backdrop := key.get_slice("/", 2) == "1"
		var shrub: bool = KINDS[kind].clear == 0.0
		var far := SHRUB_FAR if shrub else FAR
		var size := _cell_size(kind, backdrop)
		for cell: Vector2i in _plants[key]:
			var list: Array = _plants[key][cell]
			var middle := Vector3((cell.x + 0.5) * size, 0, (cell.y + 0.5) * size)
			# no margins on the ranges: between them neither detail would be drawn. For the same reason
			# all details get the same bounds, for the distance is measured to their middle.
			var bounds := AABB()
			var plant := mesh(kind, variant, Detail.NEAR if not backdrop else Detail.HILL).get_aabb()
			for i in list.size():
				var at: Transform3D = list[i]
				at.origin -= middle
				bounds = at * plant if i == 0 else bounds.merge(at * plant)
			bounds = bounds.grow(0.4)
			# near plants throw the shadow of the simple ones, which costs far less and looks the same
			for detail in ([Detail.NEAR, Detail.FAR, SHADOW] if not backdrop else [Detail.HILL]):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh(kind, variant, detail if detail != SHADOW else Detail.FAR)
				mm.instance_count = list.size()
				for i in list.size():
					var at: Transform3D = list[i]
					at.origin -= middle
					mm.set_instance_transform(i, at)
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.custom_aabb = bounds
				mmi.position = middle
				if detail == Detail.NEAR or detail == SHADOW:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if detail == SHADOW \
						else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mmi.visibility_range_end = far
				elif detail == Detail.FAR:
					mmi.visibility_range_begin = far
				if detail != Detail.HILL:
					mmi.set_meta("far", far)
				if detail == Detail.HILL or shrub and detail == Detail.FAR:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mmi)
	_plants.clear()
	add_to_group("graphics")


## Moves the distance at which the simple plants take over.
func set_graphics(g: Dictionary) -> void:
	for mmi: GeometryInstance3D in get_children():
		if mmi.has_meta("far"):
			var far: float = mmi.get_meta("far") * g.plants
			if mmi.visibility_range_end > 0.0:
				mmi.visibility_range_end = far
			else:
				mmi.visibility_range_begin = far


## The mesh of a kind; variant picks one of its individuals.
static func mesh(kind: String, variant := 0, detail := Detail.NEAR) -> ArrayMesh:
	var key := "%s/%d/%d" % [kind, variant, detail]
	if not _meshes.has(key):
		_meshes[key] = _grow(kind, variant, detail)
	return _meshes[key]


## Arrays of one surface under construction.
class Part:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

	## A card at p facing `face`, turned by roll; it takes the light like `round` says. uv cell of the
	## 2 x 2 atlas. shade: how much light reaches it, sway: how far the wind moves it.
	func card(p: Vector3, face: Vector3, round: Vector3, centre: Vector3, size: float, roll: float, cell: int,
			shade: float, sway: float, tone: float) -> void:
		var side := face.cross(Vector3.UP)
		side = Vector3.RIGHT if side.length() < 0.1 else side.normalized()
		var up := side.cross(face).normalized()
		var a := side * cos(roll) + up * sin(roll)
		var b := up * cos(roll) - side * sin(roll)
		var at := v.size()
		for k in 4:
			var x := -0.5 if k == 0 or k == 3 else 0.5
			var y := -0.5 if k < 2 else 0.5
			var q := p + (a * x + b * y) * size
			v.append(q)
			n.append((round * 0.75 + (q - centre).normalized() * 0.6).normalized())
			uv.append(Vector2((cell % 2) * 0.5 + (x + 0.5) * 0.5, (cell / 2) * 0.5 + (0.5 - y) * 0.5))
			c.append(Color(shade, sway, tone))
		idx.append_array([at, at + 1, at + 2, at, at + 2, at + 3])

	## A tapering round limb from a to b.
	func limb(a: Vector3, b: Vector3, ra: float, rb: float, sides := 8) -> void:
		var d := (b - a).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		var at := v.size()
		for ring in 2:
			for i in sides + 1:
				var t := TAU * i / sides
				var out := x * cos(t) + y * sin(t)
				v.append((a if ring == 0 else b) + out * (ra if ring == 0 else rb))
				n.append(out)
				uv.append(Vector2(float(i) / sides, (a.length() if ring == 0 else a.length() + a.distance_to(b)) * 0.8))
				c.append(Color(1, 0, 0.5))
		for i in sides:
			var q := at + i
			idx.append_array([q, q + sides + 1, q + 1, q + 1, q + sides + 1, q + sides + 2])

	## A rose of radius r at p that faces `out`: rings of petals, flat outside, upright in the heart.
	func rose(p: Vector3, out: Vector3, r: float, rings: int, turn: float, sway: float, tone: float) -> void:
		var x := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := out.cross(x)
		for ring in rings:
			var t := float(ring) / maxi(rings - 1, 1)
			var open := lerpf(0.35, 1.35, t)  # how steep the petals stand
			var long := r * lerpf(1.0, 0.42, t)
			var foot := out * r * 0.12 * ring
			for i in 5:
				var a := turn + ring * 0.63 + TAU * i / 5.0
				var along := (x * cos(a) + y * sin(a)) * cos(open) + out * sin(open)
				var wide := (y * cos(a) - x * sin(a)) * long
				var at := v.size()
				# foot, the widest part left and right, the round rim, which curls out a little
				for q: Vector3 in [Vector3(0, 0, 0), Vector3(-0.62, 0.6, 0.05), Vector3(0.62, 0.6, 0.05),
						Vector3(-0.34, 1.0, -0.04), Vector3(0.34, 1.0, -0.04)]:
					var at_p := foot + wide * q.x + along * long * q.y + out * long * q.z
					v.append(p + at_p)
					n.append((at_p.normalized() * 0.7 + out * 0.6).normalized() if q.y > 0.0 else out)
					uv.append(Vector2.ZERO)
					c.append(Color(lerpf(lerpf(0.35, 0.1, t), lerpf(1.0, 0.72, t), q.y), sway, fposmod(tone + i * 0.37, 1.0)))
				idx.append_array([at, at + 1, at + 2, at + 1, at + 3, at + 4, at + 1, at + 4, at + 2])

	## A small ball (fruit), coloured by its material.
	func ball(p: Vector3, r: float) -> void:
		var at := v.size()
		var rings := 5
		var segs := 7
		for i in rings + 1:
			for k in segs + 1:
				var th := PI * i / rings
				var ph := TAU * k / segs
				var out := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				v.append(p + out * r)
				n.append(out)
				uv.append(Vector2.ZERO)
				c.append(Color(1, 0.3, 0.5))
		for i in rings:
			for k in segs:
				var q := at + i * (segs + 1) + k
				idx.append_array([q, q + 1, q + segs + 1, q + 1, q + segs + 2, q + segs + 1])

	func commit(m: ArrayMesh, mat: Material) -> void:
		if v.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(m.get_surface_count() - 1, mat)


static func _grow(kind: String, variant: int, detail: int) -> ArrayMesh:
	var k: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + variant * 977
	var wood := Part.new()
	var leaves := Part.new()
	var heads := Part.new()
	var fruit := Part.new()
	if k.has("slab"):
		_grow_hedge(k, rng, detail, leaves)
	elif k.has("climb"):
		_grow_climber(k, rng, detail, wood, leaves, heads)
	elif k.has("cone"):
		_grow_cone(k, rng, detail, wood, leaves)
	else:
		_grow_crown(k, rng, detail, wood, leaves, heads, fruit)
	var m := ArrayMesh.new()
	wood.commit(m, _bark(k.get("birch", false)))
	leaves.commit(m, _leaf_material(kind, k.dark, k.light))
	if k.has("heads"):
		var pairs := [[Color(0.45, 0.42, 0.72), Color(0.74, 0.74, 0.96)], [Color(0.72, 0.30, 0.46), Color(0.98, 0.68, 0.78)]]
		if kind == "blumen":
			pairs = [[Color(0.75, 0.16, 0.14), Color(0.98, 0.45, 0.30)], [Color(0.85, 0.52, 0.08), Color(1.0, 0.86, 0.30)]]
		elif kind == "kletterrose":
			pairs = [[Color(0.66, 0.10, 0.16), Color(0.93, 0.30, 0.34)], [Color(0.86, 0.72, 0.62), Color(1.0, 0.95, 0.86)]]
		var paint := _petals if k.has("climb") else _leaf_material
		heads.commit(m, paint.call("%s_%d" % [kind, variant], pairs[variant][0], pairs[variant][1]))
	if k.has("fruit"):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = k.fruit
		mat.roughness = 0.45
		fruit.commit(m, mat)
	return m


## A round crown: puffs spread over and inside an ellipsoid, each a ball of cards.
static func _grow_crown(k: Dictionary, rng: RandomNumberGenerator, detail: int, wood: Part, leaves: Part, heads: Part,
		fruit: Part) -> void:
	var simple := detail != Detail.NEAR
	var mid := Vector3(0, k.mid, 0)
	var radii := Vector3(k.rx, k.ry, k.rx)
	var lean: Vector3 = Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)) * k.rx
	var trunk_top := Vector3(lean.x, k.mid + k.ry * 0.35, lean.z)
	if k.r > 0.0:
		var knee := Vector3(lean.x * 0.25, k.clear, lean.z * 0.25)
		wood.limb(Vector3(0, -0.1, 0), Vector3(0, 0.35, 0), k.r * 1.55, k.r * 1.08, 6 if simple else 10)
		wood.limb(Vector3(0, 0.35, 0), knee, k.r * 1.08, k.r * 0.86, 6 if simple else 10)
		wood.limb(knee, trunk_top, k.r * 0.86, k.r * 0.25, 5 if simple else 8)
	var n: int = k.puffs
	var turn := rng.randf() * TAU
	for i in n:
		# spread evenly over the ball (golden angle), a little uneven, some puffs further in
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var r := sqrt(1.0 - y * y)
		var a := turn + i * 2.39996
		var dir := (Vector3(cos(a) * r, y, sin(a) * r) + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.5).normalized()
		var deep := rng.randf_range(0.62, 0.86) if k.r > 0.0 else rng.randf_range(0.5, 0.8)
		# crowns are fuller above and flatter below
		var at: Vector3 = mid + lean + dir * radii * deep * (Vector3(1, 0.86, 1) if dir.y < 0.0 else Vector3.ONE)
		var pr: float = k.pr * rng.randf_range(0.78, 1.2)
		if k.r > 0.0 and not simple and i % 2 == 0:
			var from := Vector3(lean.x * 0.4, lerpf(k.clear * 0.92, k.mid, rng.randf() * 0.6), lean.z * 0.4)
			wood.limb(from, at - dir * pr * 0.3, k.r * 0.36, k.r * 0.10, 5)
		var cards: int = [k.cards, maxi(4, k.cards / 4), 2][detail]
		var size: float = k.size * [1.0, 1.75, 2.6][detail]
		for c in cards:
			var cy := 1.0 - 2.0 * (c + 0.5) / cards
			var cr := sqrt(1.0 - cy * cy)
			var ca := rng.randf() * 0.7 + c * 2.39996 + i
			var out := Vector3(cos(ca) * cr, cy, sin(ca) * cr)
			var p := at + out * pr * rng.randf_range(0.55, 0.92)
			var face := (out + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.9).normalized()
			var rel: float = ((p - mid - lean) / radii).length()
			var shade := smoothstep(0.25, 1.05, rel) * (0.62 + 0.38 * smoothstep(-0.9, 0.7, out.y))
			shade *= 0.74 + 0.26 * smoothstep(-1.0, 0.8, (p.y - mid.y) / radii.y)
			if k.r == 0.0:
				shade = maxf(shade, 0.42)  # small plants are never dark inside
			var round: Vector3 = (out * 0.65 + (p - mid - lean).normalized() * 0.6).normalized()
			var sway: float = clampf(rel, 0.0, 1.0)
			leaves.card(p, face, round, at, size * rng.randf_range(0.8, 1.2), rng.randf() * TAU, k.cell, shade, sway, rng.randf())
		if k.has("birch") and dir.y < 0.75 and detail != Detail.HILL:
			# the twigs of a birch hang down from the outside of the crown
			for twig in (3 if not simple else 1):
				var way := Vector3(dir.x, 0, dir.z).normalized().rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
				var tip := at + way * pr * rng.randf_range(0.55, 0.95)
				for q in ([0, 1, 2, 3, 4] if not simple else [1, 3]):
					tip += (1.0 if not simple else 2.0) * Vector3(way.x * 0.05, -0.27, way.z * 0.05)
					var face := (way + Vector3(rng.randf() - 0.5, 0.0, rng.randf() - 0.5) * 1.2).normalized()
					leaves.card(tip, face, (way + Vector3.UP * 0.4).normalized(), at, lerpf(0.62, 0.34, q / 4.0) * (1.0 if not simple else 1.7), rng.randf() * TAU, k.cell,
						0.80, 1.0 + 0.25 * q, rng.randf())
	if k.has("heads"):
		var many: int = k.heads if not simple else k.heads / 2
		for i in many:
			var a := i * 2.39996 + turn
			var y := lerpf(0.98, 0.2, (i + 0.5) / many)
			var r := sqrt(1.0 - y * y)
			var out := Vector3(cos(a) * r, y, sin(a) * r)
			var p: Vector3 = mid + out * (radii + Vector3.ONE * k.pr * 0.62)
			var s: float = k.size * (0.72 if not simple else 1.1)
			for q in (3 if not simple else 1):
				var f := (out + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 1.3).normalized()
				heads.card(p, f, out, p - out * 0.3, s, rng.randf() * TAU, 3, 1.0, 0.6, rng.randf())
	if k.has("fruit") and not simple:
		for i in 26:
			var a := i * 2.39996
			var y := rng.randf_range(-0.75, 0.5)
			var r := sqrt(1.0 - y * y)
			fruit.ball(mid + lean + Vector3(cos(a) * r, y, sin(a) * r) * (radii * 0.98 + Vector3.ONE * k.pr * 0.45), 0.05)


## A spruce: whorls of drooping boughs, wide below, a point at the top.
static func _grow_cone(k: Dictionary, rng: RandomNumberGenerator, detail: int, wood: Part, leaves: Part) -> void:
	var simple := detail != Detail.NEAR
	wood.limb(Vector3(0, -0.1, 0), Vector3(0, k.h * 0.96, 0), k.r * 1.3, 0.02, 6)
	var count: int = [k.cards, k.cards / 5, k.cards / 12][detail]
	for i in count:
		var t := float(i) / count
		var up := 1.0 - pow(1.0 - t, 1.55)  # more boughs below
		var y: float = lerpf(k.clear, k.h, up)
		# boughs sit in tiers, so the outline steps
		var tier := fposmod(up * 11.0, 1.0)
		var reach: float = k.rx * pow(1.0 - up, 0.85) * (1.08 - 0.34 * tier) + 0.10
		var a := i * 2.39996 + rng.randf() * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var in_ := sqrt(rng.randf_range(0.18, 1.0))
		var p := out * reach * in_ + Vector3(0, y - reach * in_ * 0.32, 0)
		var face := (out * 0.55 + Vector3.UP * 0.9 + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.7).normalized()
		var size: float = k.size * lerpf(1.0, 0.42, up) * ([1.0, 1.9, 2.7][detail] as float)
		var shade := lerpf(0.22, 1.0, in_ * in_) * lerpf(0.75, 1.0, up)
		leaves.card(p, face, (out + Vector3.UP * 0.45).normalized(), Vector3(0, p.y - 0.4, 0), size, rng.randf() * TAU, k.cell, shade, up * 0.5, rng.randf())


## The leafy skin of a metre of trimmed hedge: a unit box standing on y = 0, X along it. Its inside
## is a box with a leaf pattern (Town.hedge). "end" is the skin of its short side, X across it.
static func _grow_hedge(k: Dictionary, rng: RandomNumberGenerator, detail: int, leaves: Part) -> void:
	var count: int = [k.cards, k.cards / 3, 6][detail]
	for i in count:
		var u := rng.randf() - 0.5
		var w := rng.randf()
		var p: Vector3
		var out: Vector3
		if k.has("end"):
			p = Vector3(u, 0.06 + 0.94 * sqrt(w), 0.0)
			out = Vector3.BACK
		elif i % 3 == 0:
			p = Vector3(u, 1.0, w - 0.5)
			out = Vector3.UP
		else:
			var side := 1.0 if i % 3 == 1 else -1.0
			p = Vector3(u, 0.06 + 0.94 * sqrt(w), 0.5 * side)
			out = Vector3(0, 0, side)
		var edge := smoothstep(0.7, 1.0, p.y) * smoothstep(0.25, 0.5, absf(p.z))
		out = (out + Vector3(0, 0.8 * edge, signf(p.z) * 0.8 * edge)).normalized()
		# this year's shoots stand out of the cut
		p += out * (rng.randf_range(0.02, 0.10) if i % 7 == 0 else -0.05)
		var face := (out + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 1.1).normalized()
		leaves.card(p, face, out, p - out * 0.2, k.size * rng.randf_range(0.8, 1.25) * [1.0, 1.5, 2.2][detail], rng.randf() * TAU,
			k.cell, lerpf(0.45, 0.95, p.y) * rng.randf_range(0.8, 1.05), 0.25, rng.randf())


## A rose on a trellis (Furniture "trellis"): the wall is behind it, seen from +Z, the plant 2 m wide.
## Canes fan out from one root, puffs of leaves sit along them and the blossoms on the puffs.
static func _grow_climber(k: Dictionary, rng: RandomNumberGenerator, detail: int, wood: Part, leaves: Part, heads: Part) -> void:
	var puffs: Array[Vector3] = []  # x, y, radius
	for cane in 8:
		# canes fan out, and each stops where it likes: some reach over the trellis, some stay low
		var aim := (cane - 3.5) / 3.5 + rng.randf_range(-0.12, 0.12)
		var reach: float = k.h * rng.randf_range(0.5, 1.06) * (1.0 - 0.12 * absf(aim))
		var bend := rng.randf_range(-0.22, 0.22)
		var last := Vector3(aim * 0.14, 0.0, 0.05)
		for i in 9:
			var t := (i + 1) / 9.0
			var q := Vector3(aim * 0.86 * smoothstep(0.0, 0.75, t) + bend * t * t + rng.randf_range(-0.03, 0.03), reach * t, 0.06)
			if detail == Detail.NEAR:
				wood.limb(last, q, lerpf(0.020, 0.008, t), lerpf(0.017, 0.006, t), 5)
			last = q
			if t > 0.2 and rng.randf() < 0.86:
				puffs.append(Vector3(q.x, q.y, lerpf(0.21, 0.08, t) * rng.randf_range(0.65, 1.25)))
	var many: int = [k.cards, 4, 2][detail]
	for puff in puffs:
		var at := Vector3(puff.x, puff.y, 0.05)
		for i in many:
			var out := Vector3(rng.randfn(0.0, 0.6), rng.randfn(0.1, 0.6), rng.randf_range(0.25, 1.0)).normalized()
			var p := at + out * puff.z * Vector3(1.0, 1.0, 0.9) * rng.randf_range(0.6, 1.0)
			var face := (out + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.3) * 0.9).normalized()
			leaves.card(p, face, (out + Vector3(0, 0.5, 0.5)).normalized(), at, k.size * rng.randf_range(0.7, 1.15) * [1.0, 1.55, 2.0][detail],
				rng.randf() * TAU, k.cell, lerpf(0.5, 1.0, smoothstep(0.05, 0.26, p.z)), 0.2, rng.randf())
	if detail == Detail.HILL:
		return
	# the same roses near and far, in twos and threes; far ones have fewer petals
	rng.seed += 5
	for i in k.heads as int:
		var puff := puffs[i * puffs.size() / int(k.heads)]
		var out := Vector3(rng.randfn(0.0, 0.5), rng.randfn(0.15, 0.4), 1.0).normalized()
		var p: Vector3 = Vector3(puff.x, puff.y, 0.05) + out * (puff.z * 0.9 + k.size * 0.24)
		for q in 1 + rng.randi() % 3:
			var f := (out + Vector3(rng.randf() - 0.5, rng.randf() - 0.3, 0.2) * 0.9).normalized()
			var by := Vector3(rng.randf() - 0.5, rng.randf() - 0.5, 0.0) * (0.0 if q == 0 else 0.26)
			heads.rose(p + by, f, rng.randf_range(0.055, 0.085), 3 if detail == Detail.NEAR else 2, rng.randf() * TAU, 0.2, rng.randf())


static func _petals(key: String, dark: Color, light: Color) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/world/shaders/petal.gdshader")
		m.set_shader_parameter("dark", dark)
		m.set_shader_parameter("light", light)
		_mats[key] = m
	return _mats[key]


static func _bark(birch: bool) -> ShaderMaterial:
	var key := "bark_%s" % birch
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/world/shaders/bark.gdshader")
		m.set_shader_parameter("bark", preload("res://assets/textures/bark.png"))
		m.set_shader_parameter("bark_n", preload("res://assets/textures/bark_n.png"))
		m.set_shader_parameter("birch", 1.0 if birch else 0.0)
		_mats[key] = m
	return _mats[key]


static func _leaf_material(key: String, dark: Color, light: Color) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/world/shaders/foliage.gdshader")
		m.set_shader_parameter("leaves", preload("res://assets/textures/leaves.png"))
		m.set_shader_parameter("dark", dark)
		m.set_shader_parameter("light", light)
		_mats[key] = m
	return _mats[key]
