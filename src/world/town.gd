class_name Town
extends Node3D
## Builds the neighbourhood from a TownMap: streets with sidewalks and kerbs, houses with front
## gardens behind hedges and fences, trees and lamps, the footbridge over the Hauptstraße, the square
## with the shops, home, the bakery and the playground; along the Schulstraße the zebra crossing, the
## markings at the light, the ice-cream parlour, Oma's house and the school; behind the school the
## park with the Radweg, the pond and its ducks; beside the playground the Spielstraße with chalk on
## the paving, flower tubs and Emma blowing bubbles. Repeated small things (fences, trees, hedges,
## kerbs, road paint) are drawn as MultiMeshes.

const SUBURB := "res://assets/kenney/suburban/"
const CITY := "res://assets/kenney/city/"
const ROADS := "res://assets/kenney/roads/"
const CARS := "res://assets/kenney/cars/"
const HOUSE_SCALE := 7.0
const HOUSES := ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s",
	"t", "u"]
const SHOPS := ["building-a", "building-b", "building-c", "building-d", "building-e", "building-f",
	"building-g", "building-h", "building-i", "building-j", "building-k"]
const PARKED := ["sedan", "hatchback-sports", "suv", "van", "suv-luxury", "sedan-sports"]
const GARDEN := 4.5  ## front garden depth
const CORNER := 13.0  ## along a side street, the first metres of a block belong to the corner houses
const LOT := 15.5  ## house lots along a street

const Y := TownMap.SIDEWALK_Y
const RY := TownMap.ROAD_Y

var map: TownMap
var playground: Node3D  ## Mats kicks his ball from here
var ducks: Ducks
var bubbles: Bubbles

var _rng := RandomNumberGenerator.new()
var _cache := {}
var _batches := {}  ## model path -> Array[Transform3D]
var _boxes := {}  ## ground kind -> Array[Transform3D] of unit boxes
var _mats := {}
var _last_house := ""


func _init(town_map: TownMap) -> void:
	map = town_map


func _ready() -> void:
	_rng.seed = 20261025
	_ground()
	_streets()
	for b in map.blocks:
		match b.kind:
			"houses", "playground":
				_house_block(b)
			"green":
				_green_strip(b)
			"plaza":
				_square(b)
			"park":
				_park(b)
	_lamps()
	_crossings()
	_parked_cars()
	_mailbox()
	_barriers()
	_far_away()
	var bridge := preload("res://src/world/bridge_model.gd").new()
	add_child(bridge)
	playground = preload("res://src/world/playground.gd").new()
	add_child(playground)
	_flush()


## World-space bounds of all meshes under n (n must be in the tree).
static func mesh_aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Yaw that turns a Kenney building (front toward -Z) to face `out`.
static func facing_yaw(out: Vector3) -> float:
	return atan2(-out.x, -out.z)


func ground_material(kind: int, road: Road = null) -> ShaderMaterial:
	var key := "%d_%s" % [kind, road.name if road else ""]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/world/shaders/ground.gdshader")
		m.set_shader_parameter("kind", kind)
		if road and (road.is_main() or road.is_collector()):
			m.set_shader_parameter("marks", 1 if road.is_main() else 2)
			m.set_shader_parameter("road_centre", road.centre)
			m.set_shader_parameter("road_width", road.width)
			var gaps := PackedVector2Array()
			for c in TownMap.CROSSINGS:
				gaps.append(Vector2(c.x, TownMap.CROSSING_HALF + 4.0))
			for s in TownMap.STREETS_Z:
				gaps.append(Vector2(s[1], TownMap.STREET_W * 0.5 + 1.0))
			m.set_shader_parameter("line_gaps", gaps)
		elif road and road.is_bike():
			m.set_shader_parameter("road_centre", road.centre)
		_mats[key] = m
	return _mats[key]


## A box over a ground rectangle from height y0 to y1.
func slab(r: Rect2, y0: float, y1: float, kind: int, road: Road = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(r.size.x, y1 - y0, r.size.y)
	mi.mesh = mesh
	mi.material_override = ground_material(kind, road)
	mi.position = Vector3(r.get_center().x, (y0 + y1) * 0.5, r.get_center().y)
	add_child(mi)
	return mi


## A box of the given size, drawn with the others of its kind in one MultiMesh.
func box(kind: int, centre: Vector3, size: Vector3, yaw := 0.0) -> void:
	if not _boxes.has(kind):
		_boxes[kind] = []
	_boxes[kind].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), centre))


## A copy of a model, drawn with its siblings in one MultiMesh per mesh part. stretch scales it
## further along its own axes.
func batch(path: String, pos: Vector3, scale_by: float, yaw := 0.0, stretch := Vector3.ONE) -> void:
	if not _batches.has(path):
		_batches[path] = []
	_batches[path].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(stretch * scale_by), pos))


func piece(path: String, pos: Vector3, scale_by: float, yaw := 0.0) -> Node3D:
	if not _cache.has(path):
		_cache[path] = load(path)
	var n: Node3D = _cache[path].instantiate()
	n.position = pos
	n.scale = Vector3.ONE * scale_by
	n.rotation.y = yaw
	add_child(n)
	return n


func _flush() -> void:
	var unit := BoxMesh.new()
	for kind in _boxes:
		var list: Array = _boxes[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = ground_material(kind)
		add_child(mmi)
	for path in _batches:
		var list: Array = _batches[path]
		var scene: Node3D = load(path).instantiate()
		for m in scene.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var local := mi.transform
			var up := mi.get_parent()
			while up != scene and up is Node3D:
				local = (up as Node3D).transform * local
				up = up.get_parent()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i] * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			add_child(mmi)
		scene.free()
	_boxes.clear()
	_batches.clear()


# --- ground and streets -------------------------------------------------------------------------

func _ground() -> void:
	slab(Rect2(-400, -400, 800, 800), -0.3, -0.02, 2)


func _streets() -> void:
	var edge := map.collector.centre - map.collector.width * 0.5
	for r in map.roads:
		var rect := r.rect()
		if r.is_bike():
			_radweg(r)
			continue
		if r.is_play():
			_play_street(r)
			continue
		if not r.along_x and rect.end.y > edge:
			rect.size.y = edge - rect.position.y  # stop at the Schulstraße, so its markings show
		slab(rect, -0.15, RY, 0, r)


## The red Radweg, level with the paths: kerb stones along its edges, a bicycle painted on it now and
## then, and the blue bike sign where the footpath crosses.
func _radweg(r: Road) -> void:
	var rect := r.rect()
	slab(rect, Y - 0.1, TownMap.BIKE_Y, 9, r)
	var gate := TownMap.GATE_X
	for side in [-1.0, 1.0]:
		var z: float = r.centre + side * (r.width * 0.5 + 0.06)
		for span in [[r.from, gate - TownMap.GATE_HALF], [gate + TownMap.GATE_HALF, r.to]]:
			box(3, Vector3((span[0] + span[1]) * 0.5, TownMap.BIKE_Y, z), Vector3(span[1] - span[0], 0.03, 0.12))
	var mark := StandardMaterial3D.new()
	mark.albedo_texture = Signs.bike_mark()
	mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mark.roughness = 0.8
	var x := r.from + 12.0
	var lane := 1
	while x < r.to - 12.0:
		if absf(x - gate) > 10.0:
			var q := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(1.6, 1.0)
			q.mesh = plane
			q.material_override = mark
			q.position = r.point(x, r.lane_offset(lane), TownMap.BIKE_Y + 0.004)
			q.rotation.y = 0.0 if lane > 0 else PI
			add_child(q)
		x += 12.5
		lane = -lane
	# the sign stands on the right of each lane, a little before the footpath, facing the cyclists
	for d in [1.0, -1.0]:
		var at := r.point(gate - d * 7.0, d * (r.width * 0.5 + 0.45), Y)
		add_child(Signs.post(Signs.bike(), Vector2(0.6, 0.6), at, r.axis() * -d))


## The Spielstraße: warm pavers level with the sidewalks, ramps down to the streets at its ends, a
## gutter of kerb stone along each side, flower tubs, chalk drawings, and Emma with her bubbles.
func _play_street(r: Road) -> void:
	var rect := r.rect()
	var ramp := TownMap.PLAY_RAMP
	var inner := rect.grow_individual(0, -ramp, 0, -ramp)
	slab(inner, RY - 0.1, Y, 13)
	for end in [r.from, r.to]:
		var d := 1.0 if end == r.from else -1.0
		var ramp_box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var rise := Y - RY
		var length := sqrt(ramp * ramp + rise * rise)
		mesh.size = Vector3(r.width, 0.1, length)
		ramp_box.mesh = mesh
		ramp_box.material_override = ground_material(13)
		ramp_box.position = r.point(end + d * ramp * 0.5, 0.0, (RY + Y) * 0.5 - 0.05)
		ramp_box.rotation.x = -d * atan2(rise, ramp)
		add_child(ramp_box)
	for side in [-1.0, 1.0]:
		box(3, r.point((r.from + r.to) * 0.5, side * (r.width * 0.5 - 0.15), Y + 0.003),
			Vector3(0.3, 0.01, inner.size.y))
	for t in map.tubs:
		batch(SUBURB + "planter.glb", t, 4.0, PI / 2)
	for c in [{"tex": Chalk.hopscotch(), "s": 4.0, "off": -1.2, "size": Vector2(1.3, 3.2), "yaw": 0.0},
			{"tex": Chalk.sun(), "s": -12.0, "off": 1.1, "size": Vector2(1.3, 1.3), "yaw": 0.6},
			{"tex": Chalk.flower(), "s": -21.0, "off": -1.4, "size": Vector2(1.1, 1.1), "yaw": PI + 0.3},
			{"tex": Chalk.sun(), "s": 8.5, "off": 1.6, "size": Vector2(0.9, 0.9), "yaw": 2.0}]:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = c.tex
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		var q := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = c.size
		q.mesh = plane
		q.material_override = mat
		q.position = r.point(c.s, c.off, Y + 0.004)
		q.rotation.y = c.yaw
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
	bubbles = Bubbles.new(map)
	add_child(bubbles)


## The four edges of a block: where the kerb runs, the lot edge behind the sidewalk, which way is
## out to the street, and whether there is a street there at all.
func _edges(r: Rect2, lot: Rect2) -> Array:
	var out := []
	out.append({"along_x": true, "kerb": r.position.y, "line": lot.position.y, "out": Vector3(0, 0, -1),
		"s0": lot.position.x, "s1": lot.end.x})
	out.append({"along_x": true, "kerb": r.end.y, "line": lot.end.y, "out": Vector3(0, 0, 1),
		"s0": lot.position.x, "s1": lot.end.x})
	out.append({"along_x": false, "kerb": r.position.x, "line": lot.position.x, "out": Vector3(-1, 0, 0),
		"s0": lot.position.y, "s1": lot.end.y})
	out.append({"along_x": false, "kerb": r.end.x, "line": lot.end.x, "out": Vector3(1, 0, 0),
		"s0": lot.position.y, "s1": lot.end.y})
	for e in out:
		var mid: float = (e.s0 + e.s1) * 0.5
		var probe: Vector3 = _edge_point(e, mid, e.kerb) + e.out * 1.0
		e.road = map.road_at(probe)
	return out


## A point on an edge: s along it, c across (the line's coordinate).
func _edge_point(e: Dictionary, s: float, c: float, y := Y) -> Vector3:
	return Vector3(s, y, c) if e.along_x else Vector3(c, y, s)


func _kerb(e: Dictionary, s0: float, s1: float) -> void:
	var c: float = e.kerb - (e.out as Vector3).dot(Vector3(0, 0, 1) if e.along_x else Vector3(1, 0, 0)) * 0.13
	var mid := _edge_point(e, (s0 + s1) * 0.5, c, (RY - 0.05 + Y + 0.006) * 0.5)
	var size := Vector3(s1 - s0, Y + 0.056 - RY, 0.26) if e.along_x else Vector3(0.26, Y + 0.056 - RY, s1 - s0)
	box(3, mid, size)


# --- houses -------------------------------------------------------------------------------------

func _house_block(b: Dictionary) -> void:
	var r: Rect2 = b.rect
	var lot := r.grow(-TownMap.SIDEWALK)
	slab(r, RY - 0.1, Y, 1)
	slab(lot, Y, Y + 0.012, 2)
	for e in _edges(r, lot):
		if e.road == null:
			continue
		if not e.road.is_play():
			_kerb(e, e.s0 - TownMap.SIDEWALK, e.s1 + TownMap.SIDEWALK)
		_frontage(e, b.kind == "playground")
	_backyard_trees(lot)


## Houses, front gardens and their fences along one street side of a block.
func _frontage(e: Dictionary, playground_block: bool) -> void:
	var lots := []
	if e.along_x:
		var n := maxi(1, int((e.s1 - e.s0) / LOT))
		var w: float = (e.s1 - e.s0) / n
		for i in n:
			lots.append([e.s0 + w * i, e.s0 + w * (i + 1), true])
	else:
		lots.append([e.s0, e.s0 + CORNER, false])
		var span: float = e.s1 - e.s0 - CORNER * 2.0
		var n := int(span / 12.0)
		var w := span / maxi(n, 1)
		for i in n:
			lots.append([e.s0 + CORNER + w * i, e.s0 + CORNER + w * (i + 1), true])
		if n == 0:
			lots.append([e.s0 + CORNER, e.s1 - CORNER, false])
		lots.append([e.s1 - CORNER, e.s1, false])
	for l in lots:
		var s0: float = l[0]
		var s1: float = l[1]
		var sc := (s0 + s1) * 0.5
		var spot := _spot_on(e, s0, s1)
		var in_playground := playground_block and _overlaps_playground(e, s0, s1)
		if in_playground:
			continue  # the playground has its own fence
		var gaps := []
		if spot != "":
			var door: Vector3 = map.spots[spot].door
			gaps.append([(door.x if e.along_x else door.z) - 0.8, (door.x if e.along_x else door.z) + 0.8])
		var drive := 0.0
		var may_park: bool = not map.parked_along(e.road, signf(e.line - (e.road as Road).centre), s0, s1)
		if l[2] and spot == "" and _beside_school(e, sc):
			# the schoolyard: a few trees behind the fence
			for k in 3:
				batch(SUBURB + "tree-small.glb", _edge_point(e, s0 + (s1 - s0) * (k + 0.5) / 3.0, e.line) - \
					(e.out as Vector3) * (6.0 + 4.0 * (k % 2)), 9.0, k * 1.7)
		elif l[2] and spot == "":
			var house := _house(e, sc, s1 - s0)
			if house and _rng.randf() < 0.35 and may_park:
				drive = _driveway(e, house, s0, s1)
				if drive != 0.0:
					gaps.append([drive - 1.5, drive + 1.5])
			_front_garden(e, s0, s1, house)
		elif spot == "zuhause":
			_home(e, sc)
		elif spot == "baeckerei":
			_bakery(e, sc)
		elif spot == "eisdiele":
			_ice_cream(e, sc)
		elif spot == "kiosk":
			_kiosk(e, sc)
		elif spot == "oma":
			_oma(e, sc)
		elif spot == "paul":
			_paul(e, s1)
			var drive_s: float = TownMap.DRIVEWAY.at.z
			gaps.append([drive_s - TownMap.DRIVEWAY_W * 0.5 - 0.1, drive_s + TownMap.DRIVEWAY_W * 0.5 + 0.1])
		elif spot == "schule":
			_school(e, sc)
		elif spot == "park":
			_park_gate(e)
			gaps = [[TownMap.GATE_X - TownMap.GATE_HALF, TownMap.GATE_X + TownMap.GATE_HALF]]
		_fence(e, s0, s1, gaps, spot)


## The school is wider than its lot; the lots on either side are its yard.
func _beside_school(e: Dictionary, sc: float) -> bool:
	var door: Vector3 = map.spots.schule.door
	return e.along_x and absf(door.z - e.line) < TownMap.SIDEWALK and absf(sc - door.x) < 17.0


func _spot_on(e: Dictionary, s0: float, s1: float) -> String:
	for key in map.spots:
		if key == "briefkasten":
			continue  # stands on the sidewalk, the lot behind it is an ordinary one
		var door: Vector3 = map.spots[key].door
		var s := door.x if e.along_x else door.z
		var c := door.z if e.along_x else door.x
		if s > s0 and s < s1 and absf(c - e.line) < TownMap.SIDEWALK:
			return key
	return ""


func _overlaps_playground(e: Dictionary, s0: float, s1: float) -> bool:
	var depth := 16.0
	var c0: float = e.line
	var c1: float = e.line - (e.out as Vector3).dot(Vector3(0, 0, 1) if e.along_x else Vector3(1, 0, 0)) * depth
	var r := Rect2(Vector2(s0, minf(c0, c1)), Vector2(s1 - s0, absf(c1 - c0))) if e.along_x else \
		Rect2(Vector2(minf(c0, c1), s0), Vector2(absf(c1 - c0), s1 - s0))
	return r.intersects(TownMap.PLAYGROUND.grow(1.0))


## Places a house so its front stands GARDEN behind the lot line, centred on sc. Returns it or null.
func _house(e: Dictionary, sc: float, width: float, model := "", inset := GARDEN, scale_by := HOUSE_SCALE) -> Node3D:
	if model == "":
		model = HOUSES[_rng.randi() % HOUSES.size()]
		if model == _last_house:
			model = HOUSES[(HOUSES.find(model) + 3) % HOUSES.size()]
		_last_house = model
	var path: String = model if model.begins_with("res://") else SUBURB + "building-type-%s.glb" % model
	var n := piece(path, Vector3.ZERO, scale_by, facing_yaw(e.out))
	var aabb := mesh_aabb(n)
	if (aabb.size.x if e.along_x else aabb.size.z) > width - 1.0:
		n.queue_free()
		return null
	_place_front(n, aabb, e, sc, inset)
	Facades.paint(n, int(sc * 13.0 + e.line * 7.0))
	return n


## Moves n so its front sits `inset` behind the lot line and its middle is at sc along the edge.
func _place_front(n: Node3D, aabb: AABB, e: Dictionary, sc: float, inset: float) -> void:
	var out: Vector3 = e.out
	var front_c: float = e.line - (out.z if e.along_x else out.x) * inset
	if e.along_x:
		n.position.x += sc - aabb.get_center().x
		n.position.z += front_c - (aabb.position.z if out.z < 0 else aabb.end.z)
	else:
		n.position.z += sc - aabb.get_center().z
		n.position.x += front_c - (aabb.position.x if out.x < 0 else aabb.end.x)
	n.position.y = Y


## A paved drive beside the house with a car on it; returns where it meets the street, or 0.
func _driveway(e: Dictionary, house: Node3D, s0: float, s1: float) -> float:
	var aabb := mesh_aabb(house)
	var h0 := aabb.position.x if e.along_x else aabb.position.z
	var h1 := aabb.end.x if e.along_x else aabb.end.z
	var s := 0.0
	if h0 - s0 > 3.4:
		s = (s0 + h0) * 0.5
	elif s1 - h1 > 3.4:
		s = (h1 + s1) * 0.5
	else:
		return 0.0
	var out: Vector3 = e.out
	var inward := -out
	var mid := _edge_point(e, s, e.line, Y + 0.02) + inward * 3.5
	box(7, mid, Vector3(2.8, 0.03, 7.0), 0.0 if e.along_x else PI / 2)
	var car: String = CARS + PARKED[_rng.randi() % PARKED.size()] + ".glb"
	batch(car, mid + Vector3(0, -0.02, 0), Car.SCALE, facing_yaw(inward) if _rng.randf() < 0.5 else facing_yaw(out))
	return s


func _front_garden(e: Dictionary, s0: float, s1: float, house: Node3D) -> void:
	if _rng.randf() < 0.55:
		var s := lerpf(s0 + 1.5, s1 - 1.5, _rng.randf())
		var p := _edge_point(e, s, e.line) - (e.out as Vector3) * _rng.randf_range(1.5, 3.0)
		if house == null or not _near(house, p, 1.0):
			batch(SUBURB + "tree-small.glb", p, _rng.randf_range(6.0, 8.0), _rng.randf() * TAU)


func _near(n: Node3D, p: Vector3, margin: float) -> bool:
	var aabb := mesh_aabb(n).grow(margin)
	return aabb.has_point(Vector3(p.x, aabb.get_center().y, p.z))


func _backyard_trees(lot: Rect2) -> void:
	var inner := lot.grow(-15.0)
	if inner.size.x <= 0 or inner.size.y <= 0:
		return
	var count := int(inner.get_area() / 120.0) + 1
	for i in count:
		var p := Vector3(_rng.randf_range(inner.position.x, inner.end.x), Y, _rng.randf_range(inner.position.y, inner.end.y))
		var big := _rng.randf() < 0.6
		batch(SUBURB + ("tree-large.glb" if big else "tree-small.glb"), p, _rng.randf_range(8.0, 11.0), _rng.randf() * TAU)


## Hedge, picket fence or low wall along the lot line, with gaps.
func _fence(e: Dictionary, s0: float, s1: float, gaps: Array, spot: String) -> void:
	var style := _rng.randi() % 3
	if spot == "zuhause" or spot == "oma":
		style = 1
	elif spot in ["baeckerei", "eisdiele", "kiosk"]:
		return  # the shop front stands right at the sidewalk
	var pieces := [[s0, s1]]
	for g in gaps:
		var next := []
		for p in pieces:
			if g[1] <= p[0] or g[0] >= p[1]:
				next.append(p)
				continue
			if g[0] > p[0]:
				next.append([p[0], g[0]])
			if g[1] < p[1]:
				next.append([g[1], p[1]])
		pieces = next
	var inward := -(e.out as Vector3)
	for p in pieces:
		var a: float = p[0]
		var b: float = p[1]
		if b - a < 0.3:
			continue
		var len := b - a
		var yaw := 0.0 if e.along_x else PI / 2
		match style:
			0:
				var mid := _edge_point(e, (a + b) * 0.5, e.line, Y + 0.6) + inward * 0.4
				box(5, mid, Vector3(len, 1.2, 0.75), yaw)
			1:
				var n := maxi(1, int(round(len / 1.92)))
				var step := len / n
				for i in n:
					var pos := _edge_point(e, a + step * (i + 0.5), e.line) + inward * 0.15
					batch(SUBURB + "fence.glb", pos, 4.0, yaw, Vector3(step / 0.48 / 4.0, 1.0, 1.0))
			2:
				var mid := _edge_point(e, (a + b) * 0.5, e.line, Y + 0.3) + inward * 0.2
				box(7, mid, Vector3(len, 0.6, 0.32), yaw)
				box(5, mid + inward * 0.6 + Vector3(0, 0.25, 0), Vector3(len, 1.1, 0.7), yaw)


# --- special places -----------------------------------------------------------------------------

func _home(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 14.0, "c")
	if n:
		Facades.paint_with(n, Color(0.98, 0.86, 0.5), Color(0.72, 0.28, 0.2))
	var door: Vector3 = map.spots.zuhause.door
	var inward := -(e.out as Vector3)
	var gate := door + inward * 0.6
	# a little path to the front door and a sign over the gate
	box(1, gate + inward * 2.4 + Vector3(0, 0.02, 0), Vector3(1.4, 0.03, 4.6), facing_yaw(e.out))
	var sign := Shopfront.board("ZUHAUSE", Color(1.0, 0.97, 0.9), Color(0.85, 0.25, 0.35), 2.2, 0.55)
	add_child(sign)
	sign.position = gate + Vector3(0, 2.2, 0)
	sign.rotation.y = facing_yaw(e.out) + PI
	for side in [-1.0, 1.0]:
		var post: Vector3 = gate + (e.out as Vector3).cross(Vector3.UP) * side * 1.0
		box(7, post + Vector3(0, 1.1, 0), Vector3(0.14, 2.2, 0.14))


func _bakery(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 16.0, CITY + "building-c.glb", 0.15, 8.0)
	if n:
		Facades.paint_with(n, Color(0.97, 0.9, 0.74), Color(0.5, 0.3, 0.2), true)
	var shop := Shopfront.new()
	shop.title = "BÄCKEREI KRÜMEL"
	shop.stripe = Color(0.85, 0.55, 0.2)
	shop.roll = true
	add_child(shop)
	var door: Vector3 = map.spots.baeckerei.door
	shop.position = door - (e.out as Vector3) * 0.6
	shop.rotation.y = facing_yaw(e.out) + PI


func _kiosk(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, LOT, CITY + "building-a.glb", 0.15, 8.0)
	if n:
		Facades.paint_with(n, Color(0.8, 0.92, 0.72), Color(0.15, 0.55, 0.5), true)
	var shop := Shopfront.new()
	shop.title = "KIOSK"
	shop.stripe = Color(0.15, 0.6, 0.55)
	add_child(shop)
	var door: Vector3 = map.spots.kiosk.door
	shop.position = door - (e.out as Vector3) * 0.6
	shop.rotation.y = facing_yaw(e.out) + PI


func _ice_cream(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 16.0, CITY + "building-d.glb", 0.15, 8.0)
	if n:
		Facades.paint_with(n, Color(0.75, 0.9, 0.95), Color(0.85, 0.35, 0.55), true)
	var shop := Shopfront.new()
	shop.title = "EISCAFÉ VENEZIA"
	shop.stripe = Color(0.9, 0.35, 0.55)
	shop.cone = true
	add_child(shop)
	var door: Vector3 = map.spots.eisdiele.door
	shop.position = door - (e.out as Vector3) * 0.6
	shop.rotation.y = facing_yaw(e.out) + PI
	# tables out front, with parasols
	var along: Vector3 = (e.out as Vector3).cross(Vector3.UP)
	for side in [-1.0, 1.0]:
		var t: Vector3 = door - (e.out as Vector3) * 0.2 + along * side * 4.2
		box(7, t + Vector3(0, 0.75, 0), Vector3(0.8, 0.06, 0.8))
		box(7, t + Vector3(0, 0.37, 0), Vector3(0.08, 0.75, 0.08))
		box(7, t + Vector3(0, 1.3, 0), Vector3(0.05, 1.2, 0.05))
		var parasol := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 1.1
		cone.height = 0.45
		parasol.mesh = cone
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.98, 0.95, 0.85) if side < 0 else Color(0.95, 0.45, 0.6)
		parasol.material_override = mat
		parasol.position = t + Vector3(0, 2.0, 0)
		add_child(parasol)


func _oma(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 16.0, "k")
	if n:
		Facades.paint_with(n, Color(0.98, 0.78, 0.82), Color(0.45, 0.3, 0.32))
	var door: Vector3 = map.spots.oma.door
	var inward := -(e.out as Vector3)
	var gate := door + inward * 0.6
	box(1, gate + inward * 2.4 + Vector3(0, 0.02, 0), Vector3(1.4, 0.03, 4.6), facing_yaw(e.out))
	var sign := Shopfront.board("OMA", Color(1.0, 0.97, 0.9), Color(0.75, 0.3, 0.5), 1.4, 0.55)
	add_child(sign)
	sign.position = gate + Vector3(0, 2.2, 0)
	sign.rotation.y = facing_yaw(e.out) + PI
	for side in [-1.0, 1.0]:
		var post: Vector3 = gate + (e.out as Vector3).cross(Vector3.UP) * side * 1.0
		box(7, post + Vector3(0, 1.1, 0), Vector3(0.14, 2.2, 0.14))
	# flowers along the fence
	for k in 6:
		var f := gate + (e.out as Vector3).cross(Vector3.UP) * (k - 2.5) * 1.6 + inward * 0.9
		if absf(k - 2.5) > 1.0:
			batch(SUBURB + "planter.glb", f, 3.0, 0.0)


## Paul's house beside his driveway (the car on it is the Ausparker's), balloons at the gate for his
## birthday and Paul waiting there.
func _paul(e: Dictionary, s1: float) -> void:
	var drive: Vector3 = TownMap.DRIVEWAY.at
	var inward := -(e.out as Vector3)
	var s0: float = drive.z + TownMap.DRIVEWAY_W * 0.5 + 0.6
	for model in ["e", "h", "b", "a"]:
		var n := _house(e, (s0 + s1) * 0.5, s1 - s0, model)
		if n:
			Facades.paint_with(n, Color(0.72, 0.9, 0.82), Color(0.32, 0.42, 0.62))
			break
	box(7, drive + Vector3(0, 0.02, 0) + inward * 3.5, Vector3(TownMap.DRIVEWAY_W, 0.03, 7.0), PI / 2)
	var door: Vector3 = map.spots.paul.door
	var gate := door + inward * 0.6
	box(1, gate + inward * 2.4 + Vector3(0, 0.02, 0), Vector3(1.4, 0.03, 4.6), facing_yaw(e.out))
	var sign := Shopfront.board("PAUL", Color(1.0, 0.97, 0.9), Color(0.25, 0.5, 0.8), 1.6, 0.55)
	add_child(sign)
	sign.position = gate + Vector3(0, 2.2, 0)
	sign.rotation.y = facing_yaw(e.out) + PI
	var side_axis := (e.out as Vector3).cross(Vector3.UP)
	var colours := [Color(0.95, 0.25, 0.3), Color(1.0, 0.8, 0.2), Color(0.3, 0.55, 0.95), Color(0.5, 0.8, 0.35)]
	for side in [-1.0, 1.0]:
		var post: Vector3 = gate + side_axis * side * 1.0
		box(7, post + Vector3(0, 1.1, 0), Vector3(0.14, 2.2, 0.14))
		for k in 2:
			_balloon(post + Vector3(0, 2.2, 0), side_axis * side * (0.25 + k * 0.35) + Vector3(0, 0.9 + k * 0.35, 0),
				colours[(k + (2 if side > 0 else 0)) % colours.size()])
	var paul: Node3D = load("res://assets/kenney/characters/character-male-d.glb").instantiate()
	paul.scale = Vector3.ONE * 1.9
	paul.position = gate + inward * 1.4 + Vector3(0, 0, 0)
	paul.rotation.y = facing_yaw(e.out) + PI
	add_child(paul)
	var players := paul.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		var anim: Animation = (players[0] as AnimationPlayer).get_animation("idle")
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR
			(players[0] as AnimationPlayer).play("idle")


## A balloon on a string tied at `at`, floating `rise` above it.
func _balloon(at: Vector3, rise: Vector3, colour: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.3
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.56
	ball.mesh = sphere
	ball.material_override = mat
	add_child(ball)
	ball.position = at + rise
	var string := MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(0.015, rise.length(), 0.015)
	string.mesh = line
	add_child(string)
	string.position = at + rise * 0.5
	string.basis = Basis(Quaternion(Vector3.UP, rise.normalized()))


func _school(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 30.0, CITY + "building-e.glb", 3.0, 12.0)
	if n:
		Facades.paint_with(n, Color(0.97, 0.82, 0.55), Color(0.6, 0.28, 0.22), true)
	var door: Vector3 = map.spots.schule.door
	var sign := Shopfront.board("GRUNDSCHULE", Color(1.0, 0.98, 0.92), Color(0.2, 0.45, 0.8), 6.0, 1.1)
	add_child(sign)
	sign.position = door - (e.out as Vector3) * 0.6 + Vector3(0, 2.9, 0)
	sign.rotation.y = facing_yaw(e.out) + PI
	var along: Vector3 = (e.out as Vector3).cross(Vector3.UP)
	for side in [-1.0, 1.0]:
		var post: Vector3 = door - (e.out as Vector3) * 0.6 + along * side * 3.1
		box(7, post + Vector3(0, 1.45, 0), Vector3(0.16, 2.9, 0.16))


# --- the crossings over the Schulstraße ---------------------------------------------------------

func _crossings() -> void:
	var r := map.collector
	var y := RY + 0.004
	for c in TownMap.CROSSINGS:
		var x: float = c.x
		var half := TownMap.CROSSING_HALF
		if c.kind == "zebra":
			# stripes along the road, half a metre wide and apart, over its full width
			var n := int(r.width)
			for k in n:
				box(8, Vector3(x, y, r.centre + (k - (n - 1) * 0.5)), Vector3(half * 2.0, 0.012, 0.5))
		else:
			# dashed edges of the crossing, and a stop line in each lane before it
			for side in [-1.0, 1.0]:
				var z := r.centre - r.width * 0.5 + 0.3
				while z < r.centre + r.width * 0.5 - 0.3:
					box(8, Vector3(x + side * half, y, z + 0.25), Vector3(0.14, 0.012, 0.5))
					z += 0.75
			for d in [1.0, -1.0]:
				var lane := r.centre + r.lane_offset(int(d))
				box(8, Vector3(x - d * (half + Signals.STOP_BACK), y, lane), Vector3(0.35, 0.012, r.width * 0.5 - 0.2))
	for s in map.road_signs:
		var tex: Texture2D = Signs.children()
		var size := Vector2(0.72, 0.66)
		if s.kind == "zebra":
			tex = Signs.zebra()
			size = Vector2(0.62, 0.62)
		elif s.kind in ["spiel", "spiel_ende"]:
			tex = Signs.play_street(s.kind == "spiel_ende")
			size = Vector2(0.9, 0.6)
		add_child(Signs.post(tex, size, s.pos, s.face))


# --- parked cars and the mailbox ----------------------------------------------------------------

## Half up on the sidewalk, so they lean away from it a little.
func _parked_cars() -> void:
	var lean := 0.12
	for c in map.parked:
		var path: String = CARS + c.model + ".glb"
		if not _batches.has(path):
			_batches[path] = []
		var turn := Basis(Vector3.UP, c.yaw)
		var raise_x := turn.x.dot(c.out) > 0.0
		var b := turn * Basis(Vector3(0, 0, 1), lean if raise_x else -lean) * Basis.from_scale(Vector3.ONE * Car.SCALE)
		_batches[path].append(Transform3D(b, c.pos + Vector3(0, 0.07, 0)))


## A yellow mailbox on a post at the back of the sidewalk.
func _mailbox() -> void:
	var spot: Dictionary = map.spots.briefkasten
	var at: Vector3 = spot.door - Vector3(-sin(spot.yaw), 0, -cos(spot.yaw)) * 1.05
	var root := Node3D.new()
	root.position = at
	root.rotation.y = spot.yaw
	add_child(root)
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.99, 0.78, 0.08)
	yellow.roughness = 0.5
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.35, 0.36, 0.38)
	var parts := [[Vector3(0.09, 0.85, 0.09), Vector3(0, 0.42, 0), grey], [Vector3(0.5, 0.62, 0.38), Vector3(0, 1.12, 0), yellow],
		[Vector3(0.52, 0.06, 0.4), Vector3(0, 1.45, 0), yellow], [Vector3(0.3, 0.035, 0.02), Vector3(0, 1.3, -0.2), grey]]
	for part in parts:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mi.mesh = mesh
		mi.position = part[1]
		mi.material_override = part[2]
		root.add_child(mi)
	var label := Label3D.new()
	label.text = "BRIEFE"
	label.font = preload("res://src/ui/fonts.gd").bold()
	label.font_size = 64
	label.pixel_size = 0.0022
	label.modulate = Color(0.15, 0.15, 0.2)
	label.outline_size = 0
	label.position = Vector3(0, 1.05, -0.195)
	label.rotation.y = PI
	root.add_child(label)


# --- grass strip, square, lamps ----------------------------------------------------------------

func _green_strip(b: Dictionary) -> void:
	var r: Rect2 = b.rect
	slab(r, RY - 0.1, Y, 1)
	var grass := Rect2(r.position.x, r.position.y + 1.2, r.size.x, r.size.y - 1.2 - TownMap.SIDEWALK)
	slab(grass, Y, Y + 0.012, 2)
	_kerb({"along_x": true, "kerb": r.end.y, "out": Vector3(0, 0, 1)}, r.position.x, r.end.x)
	_kerb({"along_x": true, "kerb": r.position.y, "out": Vector3(0, 0, -1)}, r.position.x, r.end.x)
	for h in map.hedges:
		box(5, Vector3(h.get_center().x, Y + 0.6, h.get_center().y), Vector3(h.size.x, 1.2, h.size.y))
	for t in map.trees:
		batch(SUBURB + "tree-large.glb", Vector3(t.x, Y, t.y), _rng.randf_range(9.0, 11.0), _rng.randf() * TAU)
	_railings()


func _railings() -> void:
	for r in map.railings:
		var y0 := Y
		var mid := Vector3(r.get_center().x, y0, r.get_center().y)
		box(7, mid + Vector3(0, 1.0, 0), Vector3(r.size.x, 0.09, 0.09))
		box(7, mid + Vector3(0, 0.55, 0), Vector3(r.size.x, 0.06, 0.06))
		var n := int(r.size.x / 2.0) + 1
		for i in n + 1:
			var x := r.position.x + r.size.x * i / n
			box(7, Vector3(x, y0 + 0.5, mid.z), Vector3(0.08, 1.0, 0.08))


func _square(b: Dictionary) -> void:
	var r: Rect2 = b.rect
	slab(r, RY - 0.1, Y, 4)
	_kerb({"along_x": true, "kerb": r.end.y, "out": Vector3(0, 0, 1)}, r.position.x, r.end.x)
	# shops along the north side, the candy shop among them
	var candy := preload("res://src/world/candy_shop.gd").new()
	var door: Vector3 = map.spots.bonbons.door
	candy.position = Vector3(door.x, Y, TownMap.SHOP_FRONT)
	add_child(candy)
	var signs := {"building-b": "EIS", "building-e": "SPIELZEUG", "building-h": "APOTHEKE", "building-j": "BÜCHER"}
	var x := -150.0
	var last := ""
	var i := 0
	while x < 150.0:
		if x + 9.0 > door.x - 2.6 and x < door.x + 7.2:
			x = door.x + 7.4
			continue
		var pick: String = SHOPS[_rng.randi() % SHOPS.size()]
		if pick == last:
			pick = SHOPS[(SHOPS.find(pick) + 1) % SHOPS.size()]
		last = pick
		var n := piece(CITY + pick + ".glb", Vector3.ZERO, 10.0, PI)
		var aabb := mesh_aabb(n)
		if x + aabb.size.x > door.x - 2.6 and x < door.x + 7.2:
			n.queue_free()
			x = door.x + 7.4
			continue
		n.position = Vector3(x - aabb.position.x, Y, TownMap.SHOP_FRONT - aabb.end.z)
		Facades.paint(n, int(x * 17.0) + 5, true)
		if signs.has(pick) and absf(x) < 90.0 and i % 2 == 0:
			var s := Shopfront.board(signs[pick], Color(1, 0.98, 0.92), Color(0.2, 0.45, 0.8), 4.0, 0.9)
			add_child(s)
			s.position = Vector3(x + aabb.size.x * 0.5, Y + 4.6, TownMap.SHOP_FRONT + 0.3)
		i += 1
		x += aabb.size.x + 0.3
	# taller town behind
	x = -160.0
	while x < 160.0:
		var t := piece(CITY + "building-skyscraper-%s.glb" % ["a", "b", "c", "e"][_rng.randi() % 4], Vector3.ZERO, 9.0, PI)
		var aabb := mesh_aabb(t)
		t.position = Vector3(x - aabb.position.x, Y, TownMap.SHOP_FRONT - 16.0 - aabb.end.z)
		Facades.paint(t, int(x * 7.0) + 11, true)
		x += aabb.size.x + _rng.randf_range(3.0, 8.0)
	# benches and planters on the square
	for bx in [-50.0, -30.0, 32.0, 52.0, 74.0]:
		box(7, Vector3(bx, Y + 0.45, -80.0), Vector3(2.0, 0.12, 0.6))
		box(7, Vector3(bx - 0.8, Y + 0.22, -80.0), Vector3(0.15, 0.45, 0.5))
		box(7, Vector3(bx + 0.8, Y + 0.22, -80.0), Vector3(0.15, 0.45, 0.5))
	for t in [Vector2(-70, -78), Vector2(-44, -78), Vector2(-24, -78), Vector2(40, -78), Vector2(62, -78), Vector2(84, -78)]:
		batch(SUBURB + "tree-large.glb", Vector3(t.x, Y, t.y), 10.0, _rng.randf() * TAU)


func _lamps() -> void:
	for l in map.lamps:
		var facing: Vector3 = l.facing
		batch(ROADS + "light-curved.glb", l.pos, 6.0, atan2(facing.x, facing.z) + PI)


## Construction fences across the sidewalks where the walkable area ends.
func _barriers() -> void:
	var bx := TownMap.BOUNDS
	for r in map.roads:
		if r.is_main() or r.is_bike() or not r.along_x and r.to < bx.end.y:
			continue
		for side in [-1.0, 1.0]:
			var off: float = side * (r.width * 0.5 + TownMap.SIDEWALK * 0.5)
			for end in ([bx.position.x, bx.end.x] if r.along_x else [bx.end.y]):
				var p := r.point(end, off, Y)
				batch(ROADS + "construction-fence.glb", p, 6.0, 0.0 if not r.along_x else PI / 2)
	for z in [-50.0, -46.0, -42.0, -86.0, -82.0, -78.0, -74.0]:
		for x in [bx.position.x, bx.end.x]:
			batch(ROADS + "construction-fence.glb", Vector3(x, Y, z), 6.0, PI / 2)


func _far_away() -> void:
	# trees along the map edges, so the streets don't end in nothing
	for i in 40:
		var a := TAU * i / 40.0
		var p := Vector3(cos(a) * 175.0, 0.0, sin(a) * 175.0)
		if TownMap.PARK.grow(10.0).has_point(Vector2(p.x, p.z)):
			continue  # the park has its own trees
		batch(SUBURB + "tree-large.glb", p, 14.0, a)


# --- the park -----------------------------------------------------------------------------------

## Lawn, gravel paths, the pond with its stone edge, ducks and a path round it, benches, flowers and
## a wood at the far end.
func _park(b: Dictionary) -> void:
	var r: Rect2 = b.rect
	slab(r, RY - 0.1, Y, 2)
	for p in map.park_paths:
		slab(p, Y, Y + 0.02, 10)
	var pond := Vector3(TownMap.POND.x, Y, TownMap.POND.y)
	var radius: float = TownMap.POND.z
	_disc(pond, radius + TownMap.RING, Y + 0.018, 10)
	_disc(pond, radius + 0.1, Y + 0.03, 11)
	var n := 56
	for k in n:
		var a := TAU * k / n
		var at := pond + Vector3(cos(a), 0, sin(a)) * (radius + 0.12)
		box(3, at + Vector3(0, 0.04, 0), Vector3(TAU * (radius + 0.12) / n + 0.02, 0.1, 0.3), -a + PI / 2)
	ducks = Ducks.new()
	add_child(ducks)
	for bench in map.benches:
		_bench(bench.pos, bench.yaw)
	# flowers where the footpath comes into the park and beside the pond path
	for z in [156.0, 160.0, 171.0, 175.0]:
		for side in [-1.0, 1.0]:
			var w := TownMap.GATE_HALF if z < TownMap.RADWEG_Z else TownMap.PATH_W * 0.5
			batch(SUBURB + "planter.glb", Vector3(TownMap.GATE_X + side * (w + 0.6), Y, z), 3.0, 0.0)
	# a wood beyond the far hedge
	var rng := RandomNumberGenerator.new()
	rng.seed = 213
	for i in 70:
		var p := Vector3(rng.randf_range(-170.0, 170.0), Y, rng.randf_range(TownMap.BOUNDS.end.y + 4.0, r.end.y + 20.0))
		batch(SUBURB + ("tree-large.glb" if rng.randf() < 0.7 else "tree-small.glb"), p, rng.randf_range(10.0, 14.0),
			rng.randf() * TAU)


## A flat round piece of ground of the given kind, its top at y.
func _disc(centre: Vector3, radius: float, top: float, kind: int) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = top - (RY - 0.1)
	cyl.radial_segments = 48
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = ground_material(kind)
	mi.position = Vector3(centre.x, (top + RY - 0.1) * 0.5, centre.z)
	add_child(mi)


## A park bench at pos, facing yaw (local +Z): wooden seat and backrest on two concrete feet.
func _bench(pos: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	box(12, pos + turn * Vector3(0, 0.45, 0.02), Vector3(1.8, 0.07, 0.48), yaw)
	box(12, pos + turn * Vector3(0, 0.78, -0.24), Vector3(1.8, 0.3, 0.06), yaw)
	for side in [-1.0, 1.0]:
		box(7, pos + turn * Vector3(side * 0.7, 0.22, 0.0), Vector3(0.12, 0.44, 0.46), yaw)
		box(7, pos + turn * Vector3(side * 0.7, 0.6, -0.25), Vector3(0.1, 0.5, 0.08), yaw)


## The way into the park between two houses of the south row: a sign over the gate, hedges along
## the path and flowers at its start.
func _park_gate(e: Dictionary) -> void:
	var door: Vector3 = map.spots.park.door
	var inward := -(e.out as Vector3)
	var gate := Vector3(TownMap.GATE_X, Y, e.line) + inward * 0.2
	var sign := Shopfront.board("STADTPARK", Color(0.22, 0.5, 0.3), Color(1.0, 0.98, 0.9), 3.8, 0.7)
	add_child(sign)
	sign.position = gate + Vector3(0, 2.6, 0)
	sign.rotation.y = facing_yaw(e.out) + PI
	for side in [-1.0, 1.0]:
		box(12, gate + Vector3(side * (TownMap.GATE_HALF + 0.25), 1.3, 0), Vector3(0.16, 2.6, 0.16))
	var back: float = TownMap.PARK.position.y - TownMap.SIDEWALK - 0.8
	var len: float = back - (e.line + 1.0)
	for side in [-1.0, 1.0]:
		var x: float = TownMap.GATE_X + side * (TownMap.GATE_HALF + 0.45)
		box(5, Vector3(x, Y + 0.6, e.line + 1.0 + len * 0.5), Vector3(0.8, 1.2, len))
		batch(SUBURB + "planter.glb", Vector3(TownMap.GATE_X + side * (TownMap.GATE_HALF + 0.3), Y, door.z + 1.3), 3.0, 0.0)
		for k in 2:
			batch(SUBURB + "tree-small.glb", Vector3(TownMap.GATE_X + side * (5.0 + 3.0 * k), Y, e.line + 6.0 + 7.0 * k), 9.0,
				k * 2.1 + side)
