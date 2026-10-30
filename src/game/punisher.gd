class_name Punisher
extends Node3D
## Step onto the road without looking and something ridiculous appears out of thin air, close by on
## the side you didn't check, in a puff of smoke and with a honk, and comes down its lane. It does not
## chase you: walk on into its lane and it gets you, then stops dead and stays, so the wide shot shows
## what it was; get out of its way in time and it goes past and vanishes. Set foot on the Hauptstraße
## and a whole herd or convoy comes, across all four lanes; on the Radweg a whole bike race; in the
## Spielstraße something slow but huge. Given a route, it takes it (round a corner, or along the
## Spielstraße, where a car was about to go) and then drives straight on.

signal hit(vehicle: Node3D, entry: Dictionary)
signal missed  ## it went past the player

enum Phase { COMING, HIT, PASSED }

const ARRIVE_SEC := 0.6  ## it appears about this long before it gets to the player
const NEAR_MIN := 6.0  ## but never nearer than this (to its nose)
const NEAR_MAX := 12.0  ## or farther
const STOP_DIST := 0.5  ## how far it slides after the hit
const HIT_GAP := 0.2  ## its body gets the player this much before it touches them, so it stops short of the eyes
const GONE_SEC := 1.0  ## after going past it vanishes this much later
const GIVE_UP_SEC := 5.0  ## a player it never reaches counts as missed after this long
const CARS := "res://assets/kenney/cars/"
const ELEPHANT := "res://assets/models/elephant.glb"
const CATALOG := [
	{"id": "muellauto", "model": CARS + "garbage-truck.glb", "scale": 1.8, "speed": 17.0,
		"name": "ein Müllauto", "horn": "truck", "weight": 3.0},
	{"id": "feuerwehr", "model": CARS + "firetruck.glb", "scale": 1.8, "speed": 19.0,
		"name": "die Feuerwehr", "horn": "siren", "weight": 2.5},
	{"id": "paketauto", "model": CARS + "delivery.glb", "scale": 1.7, "speed": 17.0,
		"name": "ein Paketauto", "horn": "truck", "weight": 2.0},
	{"id": "elefant", "model": ELEPHANT, "scale": 0.0167, "speed": 13.0,
		"name": "ein Elefant", "horn": "trumpet", "weight": 2.5, "yaw": 90.0, "bounce": true},
	{"id": "traktor", "model": CARS + "tractor.glb", "scale": 1.9, "speed": 15.0,
		"name": "ein Traktor", "horn": "truck", "weight": 1.5},
	{"id": "rennauto", "model": CARS + "race.glb", "scale": 1.5, "speed": 30.0,
		"name": "ein Rennauto", "horn": "car", "weight": 1.2},
	{"id": "krankenwagen", "model": CARS + "ambulance.glb", "scale": 1.7, "speed": 18.0,
		"name": "ein Krankenwagen", "horn": "siren", "weight": 1.0},
]
## For the Hauptstraße: a leader and a crowd behind it, filling every lane.
const MEGA := [
	{"id": "herde", "model": ELEPHANT, "scale": 0.0167, "speed": 14.0, "name": "eine ganze Elefantenherde",
		"horn": "trumpet", "weight": 3.0, "yaw": 90.0, "bounce": true, "count": 9},
	{"id": "konvoi", "model": CARS + "truck.glb", "scale": 1.8, "speed": 18.0, "name": "ein Lastwagen-Konvoi",
		"horn": "truck", "weight": 2.0, "count": 10,
		"mix": [CARS + "truck.glb", CARS + "garbage-truck.glb", CARS + "truck-flat.glb", CARS + "delivery.glb"]},
	{"id": "blaulicht", "model": CARS + "firetruck.glb", "scale": 1.8, "speed": 20.0,
		"name": "eine Blaulicht-Parade", "horn": "siren", "weight": 2.0, "count": 10,
		"mix": [CARS + "firetruck.glb", CARS + "ambulance.glb", CARS + "police.glb"]},
]
## For the Radweg: a bike race, three abreast, filling the path.
const RADWEG := [
	{"id": "radrennen", "model": "bike", "scale": 1.0, "speed": 12.0, "name": "ein ganzes Radrennen",
		"horn": "bell", "weight": 4.0, "count": 13, "abreast": 3, "spacing": 2.3},
]
## For the Spielstraße: slow, but there is no getting out of the way once it is there.
const SPIELSTRASSE := [
	{"id": "dampfwalze", "model": "steamroller", "scale": 1.0, "speed": 6.0, "name": "eine Dampfwalze",
		"horn": "whistle", "weight": 1.0},
	{"id": "schnecke", "model": "snail", "scale": 1.0, "speed": 6.0, "name": "eine Riesenschnecke",
		"horn": "slurp", "weight": 1.0},
]

var rng := RandomNumberGenerator.new()
## The Node3D it chases (the player).
var target: Node3D
var vehicle: Node3D
var entry: Dictionary = {}

var phase := Phase.COMING

var _dir := Vector3.ZERO
var _speed := 0.0
var _brake := 0.0
var _front := 2.0  ## how far its body reaches from its centre: ahead, measured from the mesh
var _back := 2.0  ## behind (with the crowd)
var _left := 1.0  ## to its left
var _right := 1.0  ## to its right
var _shift := 0.0  ## the models move this far to its left, so they sit in the middle of its way
var _age := 0.0
var _gone := 0.0  ## counts down to vanishing once it went past
var _last_id := ""
var _bounce := 0.0
var _route: Array[Vector3] = []  ## points still to drive through before it drives straight on


func _ready() -> void:
	rng.randomize()


## A random entry from the catalogue, never the same twice in a row.
func pick(from: Array = CATALOG) -> Dictionary:
	var total := 0.0
	for e in from:
		if e.id != _last_id:
			total += e.weight
	var r := rng.randf() * total
	for e in from:
		if e.id == _last_id:
			continue
		r -= e.weight
		if r <= 0.0:
			_last_id = e.id
			return e
	_last_id = from[0].id
	return from[0]


## How far from the player it appears (to its nose): about ARRIVE_SEC away at its speed.
static func near(e: Dictionary) -> float:
	return clampf(e.speed * ARRIVE_SEC, NEAR_MIN, NEAR_MAX)


## The offset of the lane by the kerb, on a road, for something coming from side_dir (right-hand
## traffic: from the left it is the near lane).
static func lane_of(road: Road, side_dir: Vector3) -> float:
	var d := 1 if side_dir.dot(road.axis()) < 0.0 else -1
	return road.lane_offset(d, road.lanes - 1)


## Looks up an entry by id in both catalogues, or {}.
static func find(id: String) -> Dictionary:
	for e in CATALOG + MEGA + RADWEG + SPIELSTRASSE:
		if e.id == id:
			return e
	return {}


## Makes the vehicle appear with its nose `dist` away from `at` toward side_dir, facing that way (or
## with its back to it, `backwards`). On a road it comes in the lane by the kerb, like real traffic,
## or at the offset `lane` across the road when given; with a "count" in the entry, a crowd follows
## in the other lanes. With a route (two points or more) it appears at the first point instead and
## drives along it, alone.
func spawn(e: Dictionary, at: Vector3, side_dir: Vector3, dist: float, road: Road = null,
		backwards := false, route: Array[Vector3] = [], lane := INF) -> Node3D:
	clear()
	entry = e
	vehicle = Node3D.new()
	add_child(vehicle)
	var model := _model(e, e.model)
	if backwards:
		model.rotation.y += PI
	vehicle.add_child(model)
	var y := road.surface() if road else TownMap.ROAD_Y
	vehicle.position = Vector3(at.x, y, at.z) + side_dir.normalized() * dist
	if road and route.is_empty():
		var off := lane if lane != INF else lane_of(road, side_dir)
		vehicle.position = road.point(road.along(vehicle.position), off, y)
	_dir = -side_dir.normalized()
	_route = route.duplicate()
	if _route.size() > 1:
		vehicle.position = Vector3(_route[0].x, y, _route[0].z)
		_route.pop_front()
		_dir = _flat(_route[0] - vehicle.position).normalized()
	else:
		_route.clear()
	vehicle.rotation.y = atan2(_dir.x, _dir.z)
	_speed = e.speed
	phase = Phase.COMING
	_age = 0.0
	_measure()
	_shift = (_right - _left) * 0.5
	model.position.x += _shift
	_measure()
	if _route.is_empty():
		vehicle.position -= _dir * _front
	if road and e.has("count") and _route.is_empty():
		_crowd(e, road)
	_measure()
	_puff(vehicle.position)
	return vehicle


## How far its body and the crowd reach from its centre, from the meshes.
func _measure() -> void:
	var left := Vector3(_dir.z, 0, -_dir.x)
	var box := Town.mesh_aabb(vehicle)
	_front = 0.0
	_back = 0.0
	_left = 0.0
	_right = 0.0
	for i in 8:
		var o := box.get_endpoint(i) - vehicle.position
		_front = maxf(_front, o.dot(_dir))
		_back = maxf(_back, -o.dot(_dir))
		_left = maxf(_left, o.dot(left))
		_right = maxf(_right, -o.dot(left))


## The way it drives (round a corner, the way it drives now).
func heading() -> Vector3:
	return _dir


func _model(e: Dictionary, path: String) -> Node3D:
	if path == "bike":
		return Bike.new(true, rng.randi())
	if path == "steamroller":
		return Oddities.steamroller()
	if path == "snail":
		return Oddities.snail()
	var model: Node3D = load(path).instantiate()
	model.scale = Vector3.ONE * e.scale
	model.rotation.y = deg_to_rad(e.get("yaw", 0.0))
	return model


## The rest of the herd: in every lane, staggered behind the leader. Children of the vehicle, so
## they move and stop with it. Local +X points to the leader's left.
func _crowd(e: Dictionary, road: Road) -> void:
	if e.has("abreast"):
		_peloton(e, road)
		return
	var lanes := []
	for d in [1, -1]:
		for lane in road.lanes:
			lanes.append(road.point(road.along(vehicle.position), road.lane_offset(d, lane), TownMap.ROAD_Y))
	var left := Vector3(_dir.z, 0, -_dir.x)
	var mix: Array = e.get("mix", [e.model])
	for k in e.count - 1:
		var p: Vector3 = lanes[k % lanes.size()]
		var row: int = k / lanes.size()
		var side := (p - vehicle.position).dot(left)
		var back: float = 5.5 + row * 8.0 + rng.randf_range(0.0, 3.0)
		if absf(side) < 1.5 and row == 0:
			back += 6.0
		var m := _model(e, mix[(k + 1) % mix.size()])
		m.position = Vector3(side + _shift, 0, -back) + m.position
		vehicle.add_child(m)


## Rows of riders behind the leader, `abreast` side by side across the whole road.
func _peloton(e: Dictionary, road: Road) -> void:
	var left := Vector3(_dir.z, 0, -_dir.x)
	var centre := (road.point(road.along(vehicle.position), 0.0) - vehicle.position).dot(left)
	var n: int = e.abreast
	var gap := road.width / n
	for k in e.count - 1:
		var side: float = centre + (k % n - (n - 1) * 0.5) * gap
		var back: float = (k / n + 1) * e.spacing + rng.randf_range(-0.3, 0.3)
		var m := _model(e, e.model)
		m.position = Vector3(side, 0, -back)
		vehicle.add_child(m)


func clear() -> void:
	if vehicle:
		vehicle.queue_free()
	vehicle = null
	phase = Phase.COMING


## It disappears in a puff.
func vanish() -> void:
	if vehicle:
		_puff(vehicle.position)
	clear()


func tick(dt: float) -> void:
	if vehicle == null:
		return
	if entry.get("bounce", false):
		_bounce += dt * _speed * 0.9
		var k := _speed / float(entry.speed)
		for i in vehicle.get_child_count():
			var m := vehicle.get_child(i) as Node3D
			m.position.y = absf(sin(_bounce + i * 1.3)) * 0.35 * k
	_age += dt
	if phase == Phase.COMING and target:
		_meet()
	elif phase == Phase.PASSED:
		_gone -= dt
		if _gone <= 0.0:
			vanish()
			return
	if phase == Phase.HIT:
		_speed = maxf(0.0, _speed - _brake * dt)
	if _route.is_empty():
		vehicle.position += _dir * _speed * dt
	else:
		_follow(_speed * dt)
	vehicle.rotation.y = lerp_angle(vehicle.rotation.y, atan2(_dir.x, _dir.z), 1.0 - exp(-dt * 12.0))


## Hits the player when its body reaches them, else goes past.
func _meet() -> void:
	var to := _flat(target.global_position - vehicle.position)
	var along := to.dot(_dir)
	var side := to.dot(Vector3(_dir.z, 0, -_dir.x))
	var r := Player.RADIUS
	if along < _front + r + HIT_GAP and along > -_back - r and side < _left + r and side > -_right - r:
		phase = Phase.HIT
		_route.clear()
		_brake = _speed * _speed / (2.0 * STOP_DIST)
		hit.emit(vehicle, entry)
	elif along < -_back - r - 0.5 or _age > GIVE_UP_SEC:
		phase = Phase.PASSED
		_gone = GONE_SEC
		missed.emit()


## Drives step metres along the route; past its end, straight on.
func _follow(step: float) -> void:
	while step > 0.0 and not _route.is_empty():
		var to := _flat(_route[0] - vehicle.position)
		var l := to.length()
		if l > step:
			_dir = to / l
			vehicle.position += _dir * step
			return
		vehicle.position += to
		step -= l
		_route.pop_front()
	vehicle.position += _dir * step


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _puff(at: Vector3) -> void:
	var p := preload("res://src/game/puff.gd").new()
	if get_parent():
		get_parent().add_child(p)
	else:
		add_child(p)
	p.global_position = at + Vector3(0, 1.2, 0)
