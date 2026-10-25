class_name Punisher
extends Node3D
## Step onto the road without looking and something ridiculous appears out of thin air on the side you
## didn't check, in a puff of smoke, and comes straight for you. It always gets you, then stops dead
## and stays, so the wide shot shows what it was. Set foot on the Hauptstraße and a whole herd or
## convoy comes, across all four lanes; on the Radweg a whole bike race; in the Spielstraße something
## slow but huge. Given a route, it takes it (round a corner, or along the Spielstraße, where a car was
## about to go) until the player is just ahead.

signal hit(vehicle: Node3D, entry: Dictionary)

const SPAWN_DIST := 20.0
const MAIN_SPAWN_DIST := 30.0
const STOP_DIST := 0.8  ## how far it slides after the hit
const SWERVE_DIST := 10.0  ## how far before the player it starts to steer at them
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

var _dir := Vector3.ZERO
var _speed := 0.0
var _done := false
var _brake := 0.0
var _front := 2.0  ## from its centre to its nose, measured from the mesh
var _last_id := ""
var _bounce := 0.0
var _route: Array[Vector3] = []  ## points still to drive through before it heads for the player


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


## Looks up an entry by id in both catalogues, or {}.
static func find(id: String) -> Dictionary:
	for e in CATALOG + MEGA + RADWEG + SPIELSTRASSE:
		if e.id == id:
			return e
	return {}


## Makes the vehicle appear `dist` away from player_pos toward side_dir, facing the player (or with
## its back to them, `backwards`). On a road it comes in the lane by the kerb, like real traffic;
## with a "count" in the entry, a crowd follows in the other lanes. With a route (two points or
## more) it appears at the first point instead and drives along it, alone.
func spawn(e: Dictionary, player_pos: Vector3, side_dir: Vector3, dist := SPAWN_DIST, road: Road = null,
		backwards := false, route: Array[Vector3] = []) -> Node3D:
	clear()
	entry = e
	vehicle = Node3D.new()
	add_child(vehicle)
	var model := _model(e, e.model)
	if backwards:
		model.rotation.y += PI
	vehicle.add_child(model)
	var y := road.surface() if road else TownMap.ROAD_Y
	vehicle.position = Vector3(player_pos.x, y, player_pos.z) + side_dir.normalized() * dist
	if road and route.is_empty():
		var d := 1 if side_dir.dot(road.axis()) < 0.0 else -1
		vehicle.position = road.point(road.along(vehicle.position), road.lane_offset(d, road.lanes - 1), y)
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
	_done = false
	_front = 0.0
	var box := Town.mesh_aabb(vehicle)
	for i in 8:
		_front = maxf(_front, (box.get_endpoint(i) - vehicle.position).dot(_dir))
	if road and e.has("count") and _route.is_empty():
		_crowd(e, road)
	_puff(vehicle.position)
	return vehicle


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
		m.position = Vector3(side, 0, -back) + m.position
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
	_done = false


func tick(dt: float) -> void:
	if vehicle == null:
		return
	if entry.get("bounce", false):
		_bounce += dt * _speed * 0.9
		var k := _speed / float(entry.speed)
		for i in vehicle.get_child_count():
			var m := vehicle.get_child(i) as Node3D
			m.position.y = absf(sin(_bounce + i * 1.3)) * 0.35 * k
	if not _done and target:
		var to := _flat(target.global_position - vehicle.position)
		if not _route.is_empty():
			var ahead := to.dot(_dir)
			if ahead > 0.0 and ahead < SWERVE_DIST and (to - _dir * ahead).length() < 1.0:
				_route.clear()  # the player is just ahead: the usual swerve does the rest
		var along := to.dot(_dir)
		var side := to - _dir * along
		if _route.is_empty():
			# keep coming along the street in its lane, and swerve onto the player only at the end
			var near := clampf(1.0 - (along - _front) / SWERVE_DIST, 0.0, 1.0)
			vehicle.position += side * minf(1.0, dt * 9.0 * near)
		if along < _front + 0.9 and (_route.is_empty() or side.length() < 1.0):
			_done = true
			_route.clear()
			_brake = _speed * _speed / (2.0 * STOP_DIST)
			hit.emit(vehicle, entry)
	if _done:
		_speed = maxf(0.0, _speed - _brake * dt)
	if _route.is_empty():
		vehicle.position += _dir * _speed * dt
	else:
		_follow(_speed * dt)
	vehicle.rotation.y = lerp_angle(vehicle.rotation.y, atan2(_dir.x, _dir.z), 1.0 - exp(-dt * 12.0))


## Drives step metres along the route; at its end it turns straight toward the player.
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
	if target:
		var to := _flat(target.global_position - vehicle.position)
		if to.length() > 0.01:
			_dir = to.normalized()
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
