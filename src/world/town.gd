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
const SHOP_INSET := Shopfront.DEPTH - 0.35  ## a house with a shop built onto its front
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
var _placed := {}  ## mesh -> {"at": Array[Transform3D], "material"}
var _boxes := {}  ## ground kind -> Array[Transform3D] of unit boxes
var _plants := Foliage.new()
var _lawn := Grass.new()
var _corners := {}  ## corner of a block -> [style, fence] of the first fence there
var _last_house := ""


func _init(town_map: TownMap) -> void:
	map = town_map


func _ready() -> void:
	_rng.seed = 20261025
	Ground.set_roads(map.roads)
	add_child(_plants)
	add_child(_lawn)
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
	_street_details()
	_crossings()
	_parked_cars()
	_mailbox()
	_barriers()
	_far_away()
	var bridge := preload("res://src/world/bridge_model.gd").new()
	add_child(bridge)
	playground = preload("res://src/world/playground.gd").new()
	add_child(playground)
	_lawn.clear(playground.SAND)
	for r in map.roads:
		_lawn.clear(r.rect().grow(0.15))
	_planters()
	_room_for_houses()
	_flush()


## Real bushes in the planters of the houses (a shop built onto a house stands over its planters).
func _planters() -> void:
	var shops := get_children().filter(func(n: Node) -> bool: return n is Shopfront)
	for shop: Shopfront in shops:
		var a: Vector3 = shop.transform * Vector3(-Shopfront.W * 0.5, 0, 0.4)
		var b: Vector3 = shop.transform * Vector3(Shopfront.W * 0.5, 0, -Shopfront.DEPTH)
		_lawn.clear(Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)))
	for n in get_children():
		if n is Node3D and n.scene_file_path.contains("building"):
			for b in Facades.bushes(n):
				var foot: Vector3 = b[0]
				if not shops.any(func(shop: Shopfront) -> bool: return shop.position.distance_to(foot) < Shopfront.W * 0.75):
					_plants.add("busch", foot, b[1] * 1.15, foot.x * 3.0 + foot.z)


## No tree grows into a house.
func _room_for_houses() -> void:
	var houses: Array[AABB] = []
	for n in get_children():
		if n is Node3D and n.scene_file_path.contains("building"):
			houses.append(mesh_aabb(n))
	_plants.keep_clear(houses)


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


## A box over a ground rectangle from height y0 to y1.
func slab(r: Rect2, y0: float, y1: float, kind: int, road: Road = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(r.size.x, y1 - y0, r.size.y)
	mi.mesh = mesh
	mi.material_override = Ground.material(kind, road)
	mi.position = Vector3(r.get_center().x, (y0 + y1) * 0.5, r.get_center().y)
	mi.layers = Pond.UNMIRRORED
	add_child(mi)
	if y1 > 0.1:
		if kind == Ground.GRASS:
			_lawn.cover(r)
		else:
			_lawn.clear(r)
	return mi


## A box of the given size, drawn with the others of its kind in one MultiMesh.
func box(kind: int, centre: Vector3, size: Vector3, yaw := 0.0) -> void:
	if not _boxes.has(kind):
		_boxes[kind] = []
	_boxes[kind].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), centre))
	if centre.y - size.y * 0.5 < Y + 0.1:
		var half := Vector2(size.x, size.z) * 0.5
		if absf(sin(yaw)) > 0.7:
			half = Vector2(half.y, half.x)
		_lawn.clear(Rect2(Vector2(centre.x, centre.z) - half, half * 2.0))


## A copy of a model, drawn with its siblings in one MultiMesh per mesh part. stretch scales it
## further along its own axes.
func batch(path: String, pos: Vector3, scale_by: float, yaw := 0.0, stretch := Vector3.ONE) -> void:
	if not _batches.has(path):
		_batches[path] = []
	_batches[path].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(stretch * scale_by), pos))


## A copy of a mesh, drawn with its siblings in one MultiMesh.
func place(mesh: Mesh, at: Transform3D, material: Material = null) -> void:
	if not _placed.has(mesh):
		_placed[mesh] = {"at": [], "material": material}
	_placed[mesh].at.append(at)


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
		mmi.material_override = Ground.material(kind)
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
			var vehicle: bool = path.begins_with(CARS)
			mm.use_colors = vehicle
			mm.use_custom_data = vehicle
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i] * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if vehicle:
				var seeds: Array = list.map(func(t: Transform3D) -> int: return hash(t.origin.round()))
				Bodywork.dress_many(mmi, mi, path.get_file().get_basename(), seeds)
			add_child(mmi)
		scene.free()
	for mesh: Mesh in _placed:
		var list: Array = _placed[mesh].at
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _placed[mesh].material
		add_child(mmi)
	_boxes.clear()
	_batches.clear()
	_placed.clear()
	_plants.flush()
	_lawn.flush()


# --- ground and streets -------------------------------------------------------------------------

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
		if r.is_main() or r.is_collector():
			rect = rect.grow_side(SIDE_LEFT, 380.0).grow_side(SIDE_RIGHT, 380.0)  # on into the country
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
		ramp_box.material_override = Ground.material(13)
		ramp_box.position = r.point(end + d * ramp * 0.5, 0.0, (RY + Y) * 0.5 - 0.05)
		ramp_box.rotation.x = -d * atan2(rise, ramp)
		add_child(ramp_box)
	for side in [-1.0, 1.0]:
		box(3, r.point((r.from + r.to) * 0.5, side * (r.width * 0.5 - 0.15), Y + 0.003),
			Vector3(0.3, 0.01, inner.size.y))
	for t in map.tubs:
		_tub(t, 1.0)
	for c in [{"tex": Chalk.hopscotch(), "s": 4.0, "off": -1.2, "size": Vector2(1.3, 3.2), "yaw": 0.0},
			{"tex": Chalk.sun(), "s": -12.0, "off": 1.1, "size": Vector2(1.3, 1.3), "yaw": 0.6},
			{"tex": Chalk.flower(), "s": -21.0, "off": -1.4, "size": Vector2(1.1, 1.1), "yaw": PI + 0.3},
			{"tex": Chalk.sun(), "s": 8.5, "off": 1.6, "size": Vector2(0.9, 0.9), "yaw": 2.0}]:
		_chalk(c.tex, r.point(c.s, c.off, Y + 0.004), c.size, c.yaw)
	bubbles = Bubbles.new(map)
	add_child(bubbles)


## A chalk picture on the ground.
func _chalk(tex: Texture2D, at: Vector3, size: Vector2, yaw: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	var q := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	q.mesh = plane
	q.material_override = mat
	q.position = at
	q.rotation.y = yaw
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)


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
	place(Furniture.mesh("kerb"), Transform3D(Basis(Vector3.UP, facing_yaw(e.out)) * Basis.from_scale(Vector3(s1 - s0, 1, 1)),
		Vector3(mid.x, Y + 0.006, mid.z)), Ground.material(Ground.KERB))
	_lawn.clear(Rect2(Vector2(mid.x - size.x * 0.5, mid.z - size.z * 0.5), Vector2(size.x, size.z)))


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
				_plants.add("ahorn", _edge_point(e, s0 + (s1 - s0) * (k + 0.5) / 3.0, e.line) - \
					(e.out as Vector3) * (6.0 + 4.0 * (k % 2)), 7.5, k * 1.7)
		elif l[2] and spot == "":
			var house := _house(e, sc, s1 - s0)
			if house and _rng.randf() < 0.35 and may_park:
				drive = _driveway(e, house, s0, s1)
				if drive != 0.0:
					gaps.append([drive - 1.5, drive + 1.5])
			var entry := _entry(e, house)
			if entry != INF:
				gaps.append([entry - 0.6, entry + 0.6])
			_front_garden(e, s0, s1, house, entry, drive)
			_fence(e, s0, s1, gaps, spot, entry)
			continue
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
		n.free()
		return null
	_place_front(n, aabb, e, sc, inset)
	Facades.paint(n, int(sc * 13.0 + e.line * 7.0))
	if path.begins_with(SUBURB):
		_climbers(n)
		_house_number(n, e, sc)
	return n


## A rose on a trellis at the bare side wall of some houses.
func _climbers(n: Node3D) -> void:
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		var dice := absi(hash([n.position.round(), side])) % 100
		if dice >= 45:
			continue
		var wall := Facades.bare(n, side, 2.7, 2.3)
		if wall.is_empty():
			continue
		var at: Transform3D = wall[0]
		# not always in the middle of the wall, and clear of its plinth
		at.origin += at.basis.x * (wall[1] - 2.3) * 0.5 * (float(dice % 11) / 5.0 - 1.0) + at.basis.z * 0.19
		place(Furniture.mesh("trellis"), at)
		_plants.add_stretched("kletterrose", at)


## A blue enamel plate beside the door, odd numbers on one side of the street, even ones on the other.
func _house_number(n: Node3D, e: Dictionary, sc: float) -> void:
	var at: Variant = Facades.beside_door(n)
	if at == null or e.get("road") == null:
		return
	var road: Road = e.road
	var number := 2 * int((sc - road.from) / 12.0) + (1 if e.line > road.centre else 2)
	place(Furniture.mesh("number"), at)
	var label := Label3D.new()
	label.text = str(number)
	label.font = preload("res://src/ui/fonts.gd").bold()
	label.font_size = 64
	label.pixel_size = 0.0030
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.modulate = Color(0.97, 0.97, 0.97)
	label.visibility_range_end = 40.0
	label.transform = (at as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.022))
	add_child(label)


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


## Where the front door of a house is along the edge, with a path from there to the sidewalk; INF
## when it has none toward the street.
func _entry(e: Dictionary, house: Node3D) -> float:
	if house == null:
		return INF
	var at := Facades.door(house)
	if at == Vector3.INF:
		return INF
	var s := at.x if e.along_x else at.z
	var deep := absf((at.z if e.along_x else at.x) - e.line)
	if deep < 1.0 or deep > 9.0:
		return INF
	var out: Vector3 = e.out
	box(1, _edge_point(e, s, e.line, Y + 0.02) - out * (deep * 0.5 + 0.1), Vector3(1.0, 0.03, deep + 0.2), facing_yaw(out))
	return s


## A small tree on the front lawn, shrubs and flowers along the wall of the house, bins by the wall.
func _front_garden(e: Dictionary, s0: float, s1: float, house: Node3D, entry := INF, drive := 0.0) -> void:
	var inward := -(e.out as Vector3)
	if _rng.randf() < 0.6:
		var s := lerpf(s0 + 1.8, s1 - 1.8, _rng.randf())
		var p := _edge_point(e, s, e.line) + inward * _rng.randf_range(2.0, 2.8)
		if (house == null or not _near(house, p, 0.6)) and absf(s - entry) > 1.6 and (drive == 0.0 or absf(s - drive) > 2.8):
			var kind: String = ["kugel", "apfel", "kugel"][_rng.randi() % 3]
			_plants.add(kind, p, _rng.randf_range(3.6, 4.6), _rng.randf() * TAU)
	if house == null:
		return
	var box := mesh_aabb(house)
	var h0 := box.position.x if e.along_x else box.position.z
	var h1 := box.end.x if e.along_x else box.end.z
	var turn := Basis(Vector3.UP, facing_yaw(e.out))
	var s := h0 + 0.5
	if _rng.randf() < 0.6:
		# the bins stand at one end of the wall
		var bins := ["bin_black", "bin_blue", "bin_brown", "bin_yellow"]
		var n := 2 + _rng.randi() % 3
		if absf(h0 + 0.4 + n * 0.35 - entry) > 1.4 + n * 0.35:
			for i in n:
				place(Furniture.mesh(bins[i]), Transform3D(turn * Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12)),
					_edge_point(e, h0 + 0.4 + i * 0.7, e.line) + inward * (GARDEN - 0.5)))
			s += n * 0.7 + 0.3
	var shrub: String = ["busch", "hortensie", "hortensie", "busch"][_rng.randi() % 4]
	while s < h1 - 0.4:
		if absf(s - entry) > 1.1 and (drive == 0.0 or absf(s - drive) > 1.9):
			var p := _edge_point(e, s, e.line) + inward * (GARDEN - 0.55)
			if _rng.randf() < 0.75:
				_plants.add(shrub, p, _rng.randf_range(0.8, 1.3), _rng.randf() * TAU)
			if _rng.randf() < 0.6:
				_plants.add("blumen", p - inward * 0.75, _rng.randf_range(0.4, 0.55), _rng.randf() * TAU)
		s += _rng.randf_range(0.9, 1.4)


func _near(n: Node3D, p: Vector3, margin: float) -> bool:
	var aabb := mesh_aabb(n).grow(margin)
	return aabb.has_point(Vector3(p.x, aabb.get_center().y, p.z))


func _backyard_trees(lot: Rect2) -> void:
	var inner := lot.grow(-15.0)
	if inner.size.x <= 0 or inner.size.y <= 0:
		return
	for i in int(inner.size.x / 26.0):
		var p := Vector3(inner.position.x + 26.0 * (i + _rng.randf()), Y, _rng.randf_range(inner.position.y, inner.end.y))
		place(Furniture.mesh("trampoline"), Transform3D(Basis.IDENTITY, p))
	var count := int(inner.get_area() / 120.0) + 1
	for i in count:
		var p := Vector3(_rng.randf_range(inner.position.x, inner.end.x), Y, _rng.randf_range(inner.position.y, inner.end.y))
		var kind: String = ["linde", "ahorn", "birke", "apfel", "apfel", "kastanie", "fichte"][_rng.randi() % 7]
		var tall: float = Foliage.KINDS[kind].h
		_plants.add(kind, p, tall * _rng.randf_range(0.85, 1.15), _rng.randf() * TAU)


## A trimmed hedge: a box of leaves with a leafy skin.
func hedge(foot: Vector3, size: Vector3, yaw := 0.0) -> void:
	# the dark inside, well below the leaves
	box(Ground.HEDGE, foot + Vector3(0, size.y * 0.5 - 0.07, 0), size - Vector3(0.14, 0.14, 0.2), yaw)
	var n := maxi(1, roundi(size.x))
	var turn := Basis(Vector3.UP, yaw)
	for i in n:
		var at := foot + turn * Vector3(size.x * ((i + 0.5) / n - 0.5), 0, 0)
		var way := turn * Basis(Vector3.UP, PI * float(_rng.randi() % 2))
		_plants.add_stretched("hecke", Transform3D(way * Basis.from_scale(Vector3(size.x / n, size.y, size.z)), at))
	for side: float in [-1.0, 1.0]:
		var out := turn * Basis(Vector3.UP, side * PI / 2) * Basis.from_scale(Vector3(size.z, size.y, 1.0))
		_plants.add_stretched("heckenende", Transform3D(out, foot + turn * Vector3(size.x * 0.5 * side, 0, 0)))


## A round tub of flowers, `size` metres across.
func _tub(pos: Vector3, size: float) -> void:
	place(Furniture.mesh("tub"), Transform3D(Basis.from_scale(Vector3.ONE * size), pos))
	_plants.add("blumen", pos + Vector3(0, 0.42 * size, 0), 0.55 * size, pos.x)


## Hedge, fence or low wall along the lot line, with gaps.
func _fence(e: Dictionary, s0: float, s1: float, gaps: Array, spot: String, entry := INF) -> void:
	var style := _rng.randi() % 3
	var fence: String = ["jaeger", "latten", "jaeger", "latten_weiss", "eisen"][_rng.randi() % 5]
	if spot == "zuhause" or spot == "oma":
		style = 1
		fence = "latten_weiss" if spot == "zuhause" else "jaeger"
	elif spot in ["baeckerei", "eisdiele", "kiosk"]:
		return  # the shop front stands right at the sidewalk
	# at the corner of a block two edges meet: the second one goes on with the fence of the first, and
	# both end where they meet
	for end in [[s0, e.s0], [s1, e.s1]]:
		if absf(end[0] - end[1]) < 0.01:
			var corner := _edge_point(e, end[0], e.line).snapped(Vector3.ONE * 0.1)
			if not _corners.has(corner):
				_corners[corner] = [style, fence]
			elif spot == "":
				style = _corners[corner][0]
				fence = _corners[corner][1]
	var inset: float = [0.05, 0.15, 0.07][style]
	if absf(s0 - e.s0) < 0.01:
		s0 += inset
	if absf(s1 - e.s1) < 0.01:
		s1 -= inset
	if entry != INF:
		var kind := fence if style == 1 else ("latten_weiss" if style == 0 else "mauer")
		var turn := Basis(Vector3.UP, facing_yaw(e.out))
		var at := _edge_point(e, entry, e.line) - (e.out as Vector3) * 0.2
		place(Furniture.mesh("gate_" + kind), Transform3D(turn, at))
		place(Furniture.mesh("letterbox"), Transform3D(turn, at + turn * Vector3(-0.95, 0, 0.12 if style == 1 else -0.06)))
		if style != 1:
			gaps.append([entry - 1.15, entry + 0.8] if e.out.dot(Vector3(-1, 0, 1)) > 0.0 else [entry - 0.8, entry + 1.15])
	for shop in ["baeckerei", "eisdiele", "kiosk"]:
		var door: Vector3 = map.spots[shop].door
		var off: float = (door.z - e.line) if e.along_x else (door.x - e.line)
		var along: float = door.x if e.along_x else door.z
		if absf(off) < TownMap.SIDEWALK and along > s0 - 4.0 and along < s1 + 4.0:
			gaps.append([along - Shopfront.W * 0.5 - 1.0, along + Shopfront.W * 0.5 + 1.0])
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
				hedge(mid - Vector3(0, 0.6, 0), Vector3(len, 1.15, 0.7), yaw)
			1:
				var n := maxi(1, roundi(len / Fences.length(fence)))
				var step := len / n
				var turn := Basis(Vector3.UP, facing_yaw(e.out))
				for i in n:
					var pos := _edge_point(e, a + step * (i + 0.5), e.line) + inward * 0.15
					place(Fences.mesh(fence), Transform3D(turn * Basis.from_scale(Vector3(step / Fences.length(fence), 1, 1)), pos))
				for end in [a, b]:
					place(Fences.mesh(fence + "_post"), Transform3D(turn, _edge_point(e, end, e.line) + inward * 0.15))
			2:
				var mid := _edge_point(e, (a + b) * 0.5, e.line, Y + 0.3) + inward * 0.2
				box(7, mid, Vector3(len, 0.6, 0.26), yaw)
				box(3, mid + Vector3(0, 0.33, 0), Vector3(len + 0.04, 0.07, 0.36), yaw)
				hedge(mid + inward * 0.62 - Vector3(0, 0.3, 0), Vector3(len, 1.05, 0.7), yaw)


# --- special places -----------------------------------------------------------------------------

func _home(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 14.0, "c")
	if n:
		Facades.paint_with(n, Color(0.98, 0.86, 0.5), Color(0.72, 0.28, 0.2))
	var door: Vector3 = map.spots.zuhause.door
	var inward := -(e.out as Vector3)
	var gate := door + inward * 0.6
	_garden_path(e, gate, n)
	_gate(gate, facing_yaw(e.out) + PI, "ZUHAUSE", Color(0.85, 0.25, 0.35))


## A wooden arch over a garden gate with a name on it: turned posts, a curved beam and a painted
## board below it.
func _gate(at: Vector3, yaw: float, text: String, colour: Color) -> void:
	var s := Shapes.new().finish("satin")
	var white := Color(0.93, 0.92, 0.88)
	for side in [-1.0, 1.0]:
		var x: float = side * 1.0
		s.box(Vector3(x, 0.09, 0), Vector3(0.20, 0.18, 0.20), Color(0.62, 0.60, 0.57), Basis.IDENTITY, 0.015)
		s.box(Vector3(x, 1.20, 0), Vector3(0.12, 2.08, 0.12), white, Basis.IDENTITY, 0.012)
		s.box(Vector3(x, 1.96, 0), Vector3(0.17, 0.05, 0.17), white, Basis.IDENTITY, 0.012)
	# the beam is an arc of planks
	var n := 14
	var last := Vector3.INF
	for i in n + 1:
		var t := float(i) / n * 2.0 - 1.0
		var p := Vector3(t * 1.16, 2.60 - 0.34 * t * t, 0)
		if last != Vector3.INF:
			var d := p - last
			s.box((p + last) * 0.5, Vector3(d.length() + 0.015, 0.10, 0.17), white, Basis(Vector3.BACK, atan2(d.y, d.x)), 0.01)
		last = p
	var w := 0.26 * text.length() + 0.24
	s.box(Vector3(0, 2.19, 0), Vector3(w, 0.42, 0.05), colour, Basis.IDENTITY, 0.02)
	s.box(Vector3(0, 2.19, 0), Vector3(w - 0.07, 0.35, 0.062), Color(0.97, 0.94, 0.86), Basis.IDENTITY, 0.01)
	s.box(Vector3(0, 2.02, 0), Vector3(2.0, 0.05, 0.04), white)
	s.finish("metal")
	for side in [-1.0, 1.0]:
		var x: float = side * (w * 0.5 - 0.12)
		s.tube(Vector3(x, 2.38, 0), Vector3(x, 2.58 - 0.34 * x * x, 0), 0.010, 0.010, Color(0.25, 0.25, 0.27), 6)
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	root.add_child(mi)
	for side in [1.0, -1.0]:
		var label := Label3D.new()
		label.text = text
		label.font = preload("res://src/ui/fonts.gd").bold()
		label.font_size = 120
		label.pixel_size = 0.0029
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.modulate = colour
		label.position = Vector3(0, 2.19, 0.036 * side)
		label.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(label)
	add_child(root)


## Slabs from the sidewalk through the gate to the front door of the house, round the corner when the
## door is not opposite the gate. The front lawn stays off them.
func _garden_path(e: Dictionary, gate: Vector3, house: Node3D) -> void:
	var inward := -(e.out as Vector3)
	var side := inward.cross(Vector3.UP)
	var start := -absf((gate - _edge_point(e, 0.0, e.line)).dot(inward)) - 0.05
	var to := Vector3(0, 0, 0)
	var at := Facades.door(house) if house else Vector3.INF
	var deep := 4.7
	if at != Vector3.INF:
		to = at - gate
		deep = to.dot(inward) + 0.1
	var aside := to.dot(side)
	var y := Vector3(0, Y + 0.02 - gate.y, 0)
	box(1, gate + inward * (start + deep) * 0.5 + y, Vector3(1.4, 0.03, deep - start), facing_yaw(e.out))
	if absf(aside) > 0.25:
		box(1, gate + inward * (deep - 0.7) + side * aside * 0.5 + y + Vector3(0, 0.002, 0), Vector3(absf(aside) + 1.4, 0.03, 1.4), facing_yaw(e.out))


func _bakery(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 16.0, CITY + "building-c.glb", SHOP_INSET, 8.0)
	if n:
		Facades.paint_with(n, Color(0.97, 0.9, 0.74), Color(0.5, 0.3, 0.2), true)
	var shop := Shopfront.new()
	shop.title = "BÄCKEREI KRÜMEL"
	shop.stripe = Color(0.80, 0.42, 0.08)
	shop.goods = "bread"
	shop.wall = Color(0.97, 0.9, 0.74)
	add_child(shop)
	var door: Vector3 = map.spots.baeckerei.door
	shop.position = door - (e.out as Vector3) * 0.6
	shop.rotation.y = facing_yaw(e.out) + PI


func _kiosk(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, LOT, CITY + "building-a.glb", SHOP_INSET, 8.0)
	if n:
		Facades.paint_with(n, Color(0.8, 0.92, 0.72), Color(0.15, 0.55, 0.5), true)
	var shop := Shopfront.new()
	shop.title = "KIOSK"
	shop.stripe = Color(0.05, 0.42, 0.38)
	shop.wall = Color(0.84, 0.92, 0.78)
	add_child(shop)
	var door: Vector3 = map.spots.kiosk.door
	shop.position = door - (e.out as Vector3) * 0.6
	shop.rotation.y = facing_yaw(e.out) + PI


func _ice_cream(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc + (map.spots.eisdiele.door.x - sc) * 0.55, 16.0, CITY + "building-d.glb", SHOP_INSET, 8.0)
	if n:
		Facades.paint_with(n, Color(0.75, 0.9, 0.95), Color(0.85, 0.35, 0.55), true)
	var shop := Shopfront.new()
	shop.title = "EISCAFÉ VENEZIA"
	shop.stripe = Color(0.82, 0.18, 0.36)
	shop.goods = "ice"
	shop.wall = Color(0.80, 0.90, 0.93)
	add_child(shop)
	var door: Vector3 = map.spots.eisdiele.door
	shop.position = door - (e.out as Vector3) * 0.6
	shop.rotation.y = facing_yaw(e.out) + PI
	# tables out front, with parasols
	var along: Vector3 = (e.out as Vector3).cross(Vector3.UP)
	for side in [-1.0, 1.0]:
		var t: Vector3 = door - (e.out as Vector3) * 0.2 + along * side * 4.2
		var turn := Basis(Vector3.UP, facing_yaw(e.out))
		place(Furniture.mesh("cafe_table"), Transform3D(turn, t))
		place(Furniture.mesh("parasol_white" if side < 0 else "parasol_pink"), Transform3D(turn, t))


func _oma(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 16.0, "k")
	if n:
		Facades.paint_with(n, Color(0.98, 0.78, 0.82), Color(0.45, 0.3, 0.32))
	var door: Vector3 = map.spots.oma.door
	var inward := -(e.out as Vector3)
	var gate := door + inward * 0.6
	_garden_path(e, gate, n)
	_gate(gate, facing_yaw(e.out) + PI, "OMA", Color(0.75, 0.3, 0.5))
	# flowers along the fence
	for k in 6:
		var f := gate + (e.out as Vector3).cross(Vector3.UP) * (k - 2.5) * 1.6 + inward * 0.9
		if absf(k - 2.5) > 1.0:
			_plants.add("hortensie", f, 1.1, k * 1.3)
			_plants.add("blumen", f + inward * 0.9, 0.5, k * 2.0)


## Paul's house beside his driveway (the car on it is the Ausparker's), balloons at the gate for his
## birthday and Paul waiting there.
func _paul(e: Dictionary, s1: float) -> void:
	var drive: Vector3 = TownMap.DRIVEWAY.at
	var inward := -(e.out as Vector3)
	var s0: float = drive.z + TownMap.DRIVEWAY_W * 0.5 + 0.6
	var n: Node3D
	for model in ["e", "h", "b", "a"]:
		n = _house(e, (s0 + s1) * 0.5, s1 - s0, model)
		if n:
			Facades.paint_with(n, Color(0.72, 0.9, 0.82), Color(0.32, 0.42, 0.62))
			break
	box(7, drive + Vector3(0, 0.02, 0) + inward * 3.5, Vector3(TownMap.DRIVEWAY_W, 0.03, 7.0), PI / 2)
	var door: Vector3 = map.spots.paul.door
	var gate := door + inward * 0.6
	_garden_path(e, gate, n)
	_gate(gate, facing_yaw(e.out) + PI, "PAUL", Color(0.25, 0.5, 0.8))
	var side_axis := (e.out as Vector3).cross(Vector3.UP)
	var colours := [Color(0.95, 0.25, 0.3), Color(1.0, 0.8, 0.2), Color(0.3, 0.55, 0.95), Color(0.5, 0.8, 0.35)]
	for side in [-1.0, 1.0]:
		var post: Vector3 = gate + side_axis * side * 1.0
		for k in 2:
			_balloon(post + Vector3(0, 2.2, 0), side_axis * side * (0.25 + k * 0.35) + Vector3(0, 0.9 + k * 0.35, 0),
				colours[(k + (2 if side > 0 else 0)) % colours.size()])
	var paul: Node3D = Folk.child("paul")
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
	# the string hangs in a slack curve from the knot
	var knot := at + rise - Vector3(0, 0.30, 0)
	var s := Shapes.new()
	s.finish("satin").tube(knot + Vector3(0, 0.035, 0), knot, 0.008, 0.026, colour.darkened(0.1), 8)
	s.finish("matt")
	var side := rise.cross(Vector3.UP).normalized() * 0.07
	var last := at
	for i in 12:
		var t := (i + 1) / 12.0
		var p := at.lerp(knot, t) + side * sin(t * TAU) * (1.0 - 0.4 * t) - Vector3(rise.x, 0, rise.z) * 0.35 * sin(t * PI)
		s.tube(last, p, 0.0045, 0.0045, Color(0.93, 0.92, 0.88), 5, false)
		last = p
	var string := MeshInstance3D.new()
	string.mesh = s.commit()
	string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(string)


func _school(e: Dictionary, sc: float) -> void:
	var n := _house(e, sc, 30.0, CITY + "building-e.glb", 3.0, 12.0)
	if n:
		Facades.paint_with(n, Color(1.0, 0.86, 0.58), Color(0.66, 0.24, 0.17), true)
	var line: float = e.line
	var gate := Vector3((map.spots.schule.door as Vector3).x, Y, line)
	# the yard in front, paved from the gate to the end of the building
	box(1, Vector3(gate.x + 7.4, Y + 0.014, line + 2.5), Vector3(17.4, 0.03, 5.0))
	_chalk(Chalk.hopscotch(), Vector3(gate.x + 2.6, Y + 0.034, line + 1.35), Vector2(1.1, 2.7), PI / 2)
	_chalk(Chalk.sun(), Vector3(gate.x + 9.6, Y + 0.034, line + 1.1), Vector2(1.1, 1.1), 0.4)
	_chalk(Chalk.flower(), Vector3(gate.x + 12.6, Y + 0.034, line + 1.6), Vector2(0.9, 0.9), PI)
	add_child(School.new(n, gate, 3.0))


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
		var along := h.size.x > h.size.y
		hedge(Vector3(h.get_center().x, Y, h.get_center().y), Vector3(maxf(h.size.x, h.size.y), 1.2, minf(h.size.x, h.size.y)),
			0.0 if along else PI / 2)
	for t in map.trees:
		# limes along the Lindenstraße, chestnuts on the square, a mixture in the park
		var kind := "linde"
		if t.y < TownMap.PLAZA.end.y:
			kind = "kastanie"
		elif t.y > TownMap.PARK.position.y:
			kind = ["linde", "kastanie", "birke", "ahorn", "birke", "linde"][_rng.randi() % 6]
		var tall: float = Foliage.KINDS[kind].h * _rng.randf_range(0.88, 1.12)
		if t.y < TownMap.PLAZA.end.y:
			tall = 7.5
			_tree_grate(Vector3(t.x, Y, t.y))
		_plants.add(kind, Vector3(t.x, Y, t.y), tall, _rng.randf() * TAU)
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
	var signs := {"building-b": "OPTIK", "building-e": "SPIELZEUG", "building-h": "APOTHEKE", "building-j": "BÜCHER"}
	var x := -150.0
	var last := ""
	var i := 0
	while x < 150.0:
		if x + 9.0 > door.x - 3.8 and x < door.x + 6.4:
			x = door.x + 6.5
			continue
		var pick: String = SHOPS[_rng.randi() % SHOPS.size()]
		if pick == last:
			pick = SHOPS[(SHOPS.find(pick) + 1) % SHOPS.size()]
		last = pick
		var n := piece(CITY + pick + ".glb", Vector3.ZERO, 10.0, PI)
		var aabb := mesh_aabb(n)
		if x + aabb.size.x > door.x - 3.8 and x < door.x + 6.4:
			n.free()
			x = door.x + 6.5
			continue
		n.position = Vector3(x - aabb.position.x, Y, TownMap.SHOP_FRONT - aabb.end.z)
		Facades.paint(n, int(x * 17.0) + 5, true)
		Facades.stock(n)
		if signs.has(pick) and absf(x) < 90.0 and i % 2 == 0:
			var s := Shopfront.board(signs[pick], Color(1, 0.98, 0.92), Color(0.2, 0.45, 0.8), 4.0, 0.9)
			add_child(s)
			s.position = Vector3(x + aabb.size.x * 0.5, Y + 4.6, TownMap.SHOP_FRONT + 0.3)
		i += 1
		x += aabb.size.x + 0.3
	# benches and planters on the square
	for bx in [-50.0, -30.0, 32.0, 52.0, 74.0]:
		_bench(Vector3(bx, Y, -80.0), 0.0)
	_fountain(Vector3(TownMap.FOUNTAIN.x, Y, TownMap.FOUNTAIN.y))
	for c in TownMap.COLUMNS:
		place(Furniture.mesh("litfass"), Transform3D(Basis.IDENTITY, Vector3(c.x, Y, c.y)))
		add_child(Signs.posters(Vector3(c.x, Y, c.y), 0.585, int(c.x)))


## The market fountain: a basin of water with four jets falling from the bowl.
func _fountain(at: Vector3) -> void:
	place(Furniture.mesh("fountain"), Transform3D(Basis(Vector3.UP, PI / 8), at))
	add_child(Pond.water(at + Vector3(0, 0.48, 0), 1.9, 0.36))
	add_child(Pond.water(at + Vector3(0, 1.73, 0), 0.88, 0.08))
	add_child(FountainJets.new(at))


## An iron grate in the paving round a tree.
func _tree_grate(at: Vector3) -> void:
	place(Furniture.mesh("grate"), Transform3D(Basis.IDENTITY, at))


func _lamps() -> void:
	for l in map.lamps:
		var facing: Vector3 = l.facing
		var tall: bool = absf(l.pos.z - map.collector.centre) < 8.0
		place(Furniture.mesh("mast" if tall else "lamp"), Transform3D(Basis(Vector3.UP, facing_yaw(-facing)), l.pos))


## Covers and drains in the carriageways, street names on the corners.
func _street_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for r in map.roads:
		if r.is_bike() or r.is_play():
			continue
		var s := r.from + 12.0
		while s < r.to - 4.0:
			var p := r.point(s, rng.randf_range(-1.0, 1.0), RY + 0.001)
			if not map.crossings(r).any(func(c): return absf(c.s - s) < 5.0) and map.crossing_at(p).is_empty():
				place(Furniture.mesh("manhole"), Transform3D(Basis(Vector3.UP, rng.randf() * 0.5), p))
				for side in [-1.0, 1.0]:
					place(Furniture.mesh("drain"), Transform3D(Basis(Vector3.UP, 0.0 if r.along_x else PI / 2),
						r.point(s + 7.0, side * (r.width * 0.5 - 0.17), RY + 0.001)))
			s += rng.randf_range(24.0, 34.0)
	for j in map.junctions:
		var xr: Road = j.x_road
		var zr: Road = j.z_road
		# on two opposite corners, close to the fence of the garden
		for c: Vector2 in [Vector2(1, 1), Vector2(-1, -1)]:
			var at: Vector3 = j.pos + Vector3(c.x * (zr.width * 0.5 + TownMap.SIDEWALK - 0.08), 0, c.y * (xr.width * 0.5 + TownMap.SIDEWALK - 0.08))
			at.y = Y
			if map.road_at(at) != null or absf(at.x) > TownMap.EDGE - 2.0 or at.z < TownMap.GREEN.end.y:
				continue
			add_child(Signs.street_names(xr.name, zr.name, at))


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


## The ends of the residential streets: a street across with houses on its far side, so no view down
## a street ends in nothing. Beyond them the countryside begins.
func _far_away() -> void:
	var north: float = TownMap.STREETS_X[0][1] - TownMap.STREET_W * 0.5
	var south: float = TownMap.SCHUL_Z - TownMap.SCHUL_W * 0.5
	for d in [-1.0, 1.0]:
		var near: float = d * TownMap.EDGE
		var far: float = d * (TownMap.EDGE + TownMap.STREET_W)
		slab(Rect2(minf(near, far), north, TownMap.STREET_W, south - north), -0.15, RY, 0, map.roads[1])
		var block := Rect2(minf(far, far + d * 24.0), north, 24.0, south - north)
		slab(block, RY - 0.1, Y, 1)
		slab(block.grow(-TownMap.SIDEWALK), Y, Y + 0.012, 2)
		var e := {"along_x": false, "kerb": far, "line": far + d * TownMap.SIDEWALK, "out": Vector3(-d, 0, 0),
			"s0": block.position.y + TownMap.SIDEWALK, "s1": block.end.y - TownMap.SIDEWALK}
		_kerb(e, block.position.y, block.end.y)
		var n := int((e.s1 - e.s0) / LOT)
		var w: float = (e.s1 - e.s0) / n
		for i in n:
			var s0: float = e.s0 + w * i
			var house := _house(e, s0 + w * 0.5, w)
			_front_garden(e, s0, s0 + w, house, _entry(e, house))
			_fence(e, s0, s0 + w, [], "")
			var kind: String = Foliage.TREES[_rng.randi() % 4]
			_plants.add(kind, _edge_point(e, s0 + w * _rng.randf(), e.line + d * 17.0), 0.0, _rng.randf() * TAU)
	add_child(Countryside.new(_plants))


# --- the park -----------------------------------------------------------------------------------

## Lawn, gravel paths, the pond (pond.gd) with a path round it, benches, flowers and
## a wood at the far end.
func _park(b: Dictionary) -> void:
	var r: Rect2 = b.rect
	slab(r, RY - 0.1, Y, 2)
	for p in map.park_paths:
		slab(p, Y, Y + 0.02, 10)
	var pond := Vector3(TownMap.POND.x, Y, TownMap.POND.y)
	var radius: float = TownMap.POND.z
	_disc(pond, radius + TownMap.RING, Y + 0.018, 10)
	var water := Pond.new()
	add_child(water)
	ducks = water.ducks
	for bench in map.benches:
		_bench(bench.pos, bench.yaw)
	# flowers where the footpath comes into the park and beside the pond path
	for z in [156.0, 160.0, 171.0, 175.0]:
		for side in [-1.0, 1.0]:
			var w := TownMap.GATE_HALF if z < TownMap.RADWEG_Z else TownMap.PATH_W * 0.5
			_plants.add("hortensie", Vector3(TownMap.GATE_X + side * (w + 0.7), Y, z), 1.0, z)
	# a wood beyond the far hedge
	var rng := RandomNumberGenerator.new()
	rng.seed = 213
	for i in 70:
		var p := Vector3(rng.randf_range(-170.0, 170.0), Y, rng.randf_range(TownMap.BOUNDS.end.y + 4.0, r.end.y + 20.0))
		_plants.add(["linde", "fichte", "ahorn", "fichte", "birke"][rng.randi() % 5], p, rng.randf_range(9.0, 14.0), rng.randf() * TAU)


## A flat round piece of ground of the given kind, its top at y.
func _disc(centre: Vector3, radius: float, top: float, kind: int) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = top - (RY - 0.1)
	cyl.radial_segments = 128
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = Ground.material(kind)
	mi.position = Vector3(centre.x, (top + RY - 0.1) * 0.5, centre.z)
	mi.layers = Pond.UNMIRRORED
	add_child(mi)
	_lawn.clear_disc(Vector2(centre.x, centre.z), radius)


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
		hedge(Vector3(x, Y, e.line + 1.0 + len * 0.5), Vector3(len, 1.2, 0.8), PI / 2)
		_plants.add("hortensie", Vector3(TownMap.GATE_X + side * (TownMap.GATE_HALF + 0.45), Y, door.z + 1.1), 0.95, side)
		for k in 2:
			_plants.add("birke", Vector3(TownMap.GATE_X + side * (5.0 + 3.0 * k), Y, e.line + 6.0 + 7.0 * k + 1.6 * side), 8.2 + 1.1 * side + 0.8 * k, k * 2.1 + side * 1.3)
