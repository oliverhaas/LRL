class_name Street
extends Node3D
## The city street the game plays on, built from Kenney's city kits.
## The main road runs along X. The player's block lies between two crossroads at x = +-CROSS_X;
## the candy shop is on the north side (z < 0), the start on the south side.

const ROAD_SCALE := 10.0
const BUILDING_SCALE := 10.0
const CURB := 4.0  ## |z| of the curb: closer to the middle than this is the road
const CURB_ZONE := 2.6  ## how far up the sidewalk the player counts as standing at the curb
const LANE_Z := 1.7  ## lane centres at z = +LANE_Z (eastbound) and -LANE_Z (westbound)
const FRONT := 11.0  ## |z| of the building fronts
const SIDEWALK_Y := 0.2
const ROAD_Y := 0.05
const LENGTH := 160.0  ## the road runs from -LENGTH to +LENGTH
const CROSS_X := 60.0  ## crossroads; the playable block ends just before them
const BLOCK_END := 54.0
const START := Vector3(-3.0, SIDEWALK_Y, 9.0)
const SHOP_DOOR := Vector3(0.0, SIDEWALK_Y, -10.6)

const CITY := "res://assets/kenney/city/"
const ROADS := "res://assets/kenney/roads/"
const SUBURB := "res://assets/kenney/suburban/"
const SHOP_FRONTS := ["building-a", "building-b", "building-c", "building-d", "building-e", "building-f",
	"building-g", "building-h", "building-i", "building-j", "building-k", "building-l", "building-m",
	"building-n"]
const TOWERS := ["building-skyscraper-a", "building-skyscraper-b", "building-skyscraper-c",
	"building-skyscraper-d", "building-skyscraper-e"]
const FAR := ["low-detail-building-a", "low-detail-building-b", "low-detail-building-c",
	"low-detail-building-d", "low-detail-building-e", "low-detail-building-f", "low-detail-building-g",
	"low-detail-building-h", "low-detail-building-i", "low-detail-building-j", "low-detail-building-k",
	"low-detail-building-l", "low-detail-building-m", "low-detail-building-n"]

## Round things the player bumps into: Vector3(x, z, radius).
var obstacles: Array[Vector3] = []
var shop: Node3D

var _rng := RandomNumberGenerator.new()
var _cache := {}


func _ready() -> void:
	_rng.seed = 20261025
	_build_ground()
	_build_roads()
	_build_sidewalks()
	_build_buildings()
	_build_props()
	shop = preload("res://src/world/candy_shop.gd").new()
	shop.position = Vector3(0, SIDEWALK_Y, -FRONT)
	add_child(shop)


## Height of the walkable surface at a point (sidewalk or road).
static func ground_height(p: Vector3) -> float:
	var d := absf(p.z) - CURB
	return lerpf(ROAD_Y, SIDEWALK_Y, clampf(d / 0.12 + 0.5, 0.0, 1.0))


static func is_on_road(p: Vector3) -> bool:
	return absf(p.z) < CURB


static func is_at_curb(p: Vector3) -> bool:
	return absf(p.z) >= CURB and absf(p.z) < CURB + CURB_ZONE


## Keeps a walker inside the block: between the building fronts and before the crossroads.
## The candy shop door lets you step a little further in.
static func clamp_walkable(p: Vector3, radius: float) -> Vector3:
	var q := p
	q.x = clampf(q.x, -BLOCK_END, BLOCK_END)
	var north_limit := -FRONT + radius
	if absf(q.x - SHOP_DOOR.x) < 1.3:
		north_limit = -FRONT - 0.8
	q.z = clampf(q.z, north_limit, FRONT - radius)
	return q


func piece(path: String, pos: Vector3, scale_by: float, yaw_deg := 0.0) -> Node3D:
	if not _cache.has(path):
		_cache[path] = load(path)
	var n: Node3D = _cache[path].instantiate()
	n.position = pos
	n.scale = Vector3.ONE * scale_by
	n.rotation.y = deg_to_rad(yaw_deg)
	add_child(n)
	return n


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


func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(LENGTH * 2.6, 400)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.42)
	mat.roughness = 1.0
	ground.material_override = mat
	ground.position.y = -0.02
	add_child(ground)


func _build_roads() -> void:
	var x := -LENGTH
	while x <= LENGTH:
		if absf(absf(x) - CROSS_X) < 1.0:
			piece(ROADS + "road-crossroad.glb", Vector3(x, 0, 0), ROAD_SCALE)
		elif absf(absf(x) - CROSS_X) < 11.0:
			piece(ROADS + "road-crossing.glb", Vector3(x, 0, 0), ROAD_SCALE)
		else:
			piece(ROADS + "road-straight.glb", Vector3(x, 0, 0), ROAD_SCALE)
		x += ROAD_SCALE
	for cx in [-CROSS_X, CROSS_X]:
		for i in range(1, 9):
			for s in [-1, 1]:
				piece(ROADS + "road-straight.glb", Vector3(cx, 0, s * i * ROAD_SCALE), ROAD_SCALE, 90)


func _build_sidewalks() -> void:
	# The road tiles carry a 1 m kerb strip; the rest of the sidewalk is tile-low stretched to FRONT.
	var depth := FRONT - (CURB + 1.0) + 0.4
	var x := -LENGTH
	while x <= LENGTH:
		if absf(absf(x) - CROSS_X) >= 1.0:
			for s in [-1, 1]:
				var t := piece(ROADS + "tile-low.glb", Vector3(x, 0, s * (CURB + 1.0 + depth / 2)), 1.0)
				t.scale = Vector3(ROAD_SCALE, ROAD_SCALE, depth)
		x += ROAD_SCALE
	# side-street sidewalks
	for cx in [-CROSS_X, CROSS_X]:
		for s in [-1, 1]:
			for i in range(1, 9):
				for side in [-1, 1]:
					var t := piece(ROADS + "tile-low.glb", Vector3(cx + side * (CURB + 1.0 + depth / 2), 0, s * i * ROAD_SCALE), 1.0)
					t.scale = Vector3(depth, ROAD_SCALE, ROAD_SCALE)


func _build_buildings() -> void:
	for s in [-1, 1]:
		_building_row(s, FRONT, SHOP_FRONTS, BUILDING_SCALE, true)
		_building_row(s, FRONT + 14.0, TOWERS, 10.0, false)
		_building_row(s, FRONT + 34.0, FAR, 14.0, false)


func _building_row(side: int, front: float, names: Array, s: float, leave_shop: bool) -> void:
	var x := -LENGTH
	var last := ""
	while x < LENGTH:
		if absf(x + 6.0 - CROSS_X) < 13.0 or absf(x + 6.0 + CROSS_X) < 13.0:
			x += 2.0
			continue
		var pick: String = names[_rng.randi() % names.size()]
		if pick == last:
			pick = names[(names.find(pick) + 1) % names.size()]
		last = pick
		var n := piece(CITY + pick + ".glb", Vector3.ZERO, s, 0.0 if side > 0 else 180.0)
		var box := mesh_aabb(n)
		var w := box.size.x
		if leave_shop and side < 0 and x + w > -7.0 and x < 7.0:
			n.queue_free()
			x = 7.0
			continue
		var z := front - box.position.z if side > 0 else -front - box.end.z
		n.position = Vector3(x - box.position.x, 0, z)
		Facades.paint(n, int(x * 31.0 + front * 7.0 + side * 3.0), true)
		x += w + 0.2


func _build_props() -> void:
	# street lamps on both kerbs, arm over the road
	var x := -LENGTH + 5.0
	while x < LENGTH:
		if absf(absf(x) - CROSS_X) > 9.0:
			for s in [-1, 1]:
				var lx: float = x + (0.0 if s > 0 else 10.0)
				piece(ROADS + "light-square.glb", Vector3(lx, SIDEWALK_Y, s * (CURB + 0.6)), ROAD_SCALE, 0.0 if s > 0 else 180.0)
				obstacles.append(Vector3(lx, s * (CURB + 0.6), 0.35))
		x += 20.0
	# trees between the lamps
	x = -LENGTH + 15.0
	while x < LENGTH:
		if absf(absf(x) - CROSS_X) > 9.0:
			for s in [-1, 1]:
				var tx: float = x + _rng.randf_range(-1.5, 1.5)
				if absf(tx) < 9.0:
					continue  # keep the view from the start to the shop clear
				piece(SUBURB + "tree-large.glb", Vector3(tx, SIDEWALK_Y, s * (CURB + 1.6)), 9.0, _rng.randf_range(0, 360))
				obstacles.append(Vector3(tx, s * (CURB + 1.6), 0.6))
		x += 20.0
	# traffic lights at the crossroads
	for cx in [-CROSS_X, CROSS_X]:
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				piece(ROADS + "traffic-light.glb", Vector3(cx + sx * 6.0, SIDEWALK_Y, sz * (CURB + 1.0)), 7.0, 90.0 * sx + (90.0 if sz > 0 else -90.0))
	# a construction fence closes the block at both ends (the side streets are for later levels)
	for ex in [-BLOCK_END - 1.0, BLOCK_END + 1.0]:
		for s in [-1, 1]:
			for zi in range(3):
				piece(ROADS + "construction-fence.glb", Vector3(ex, SIDEWALK_Y, s * (CURB + 1.4 + zi * 2.0)), 7.0, 90.0)
			piece(ROADS + "construction-cone.glb", Vector3(ex, SIDEWALK_Y, s * (CURB + 0.6)), 6.0)
	# a few bins against the walls
	for bx in [-38.0, -17.0, 22.0, 41.0]:
		piece(ROADS + "dumpster.glb", Vector3(bx, SIDEWALK_Y, FRONT - 1.0), 6.0, 180.0)
		obstacles.append(Vector3(bx, FRONT - 1.0, 1.2))
