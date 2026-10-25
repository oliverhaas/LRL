class_name Punisher
extends Node3D
## Step onto the road without looking and something ridiculous appears out of thin air on the side you
## didn't check, in a puff of smoke, and comes straight for you. It always gets you, then stops dead
## and stays, so the wide shot shows what it was.

signal hit(vehicle: Node3D, entry: Dictionary)

const SPAWN_DIST := 20.0
const STOP_DIST := 0.8  ## how far it slides after the hit
const CATALOG := [
	{"id": "muellauto", "model": "res://assets/kenney/cars/garbage-truck.glb", "scale": 1.8, "speed": 17.0,
		"name": "ein Müllauto", "horn": "truck", "weight": 3.0},
	{"id": "feuerwehr", "model": "res://assets/kenney/cars/firetruck.glb", "scale": 1.8, "speed": 19.0,
		"name": "die Feuerwehr", "horn": "siren", "weight": 2.5},
	{"id": "paketauto", "model": "res://assets/kenney/cars/delivery.glb", "scale": 1.7, "speed": 17.0,
		"name": "ein Paketauto", "horn": "truck", "weight": 2.0},
	{"id": "elefant", "model": "res://assets/models/elephant.glb", "scale": 0.0167, "speed": 13.0,
		"name": "ein Elefant", "horn": "trumpet", "weight": 2.5, "yaw": 90.0},
	{"id": "traktor", "model": "res://assets/kenney/cars/tractor.glb", "scale": 1.9, "speed": 15.0,
		"name": "ein Traktor", "horn": "truck", "weight": 1.5},
	{"id": "rennauto", "model": "res://assets/kenney/cars/race.glb", "scale": 1.5, "speed": 30.0,
		"name": "ein Rennauto", "horn": "car", "weight": 1.2},
	{"id": "krankenwagen", "model": "res://assets/kenney/cars/ambulance.glb", "scale": 1.7, "speed": 18.0,
		"name": "ein Krankenwagen", "horn": "siren", "weight": 1.0},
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


func _ready() -> void:
	rng.randomize()


func pick() -> Dictionary:
	var total := 0.0
	for e in CATALOG:
		if e.id != _last_id:
			total += e.weight
	var r := rng.randf() * total
	for e in CATALOG:
		if e.id == _last_id:
			continue
		r -= e.weight
		if r <= 0.0:
			_last_id = e.id
			return e
	_last_id = CATALOG[0].id
	return CATALOG[0]


## Makes the vehicle appear SPAWN_DIST away from player_pos toward side_dir, facing the player.
func spawn(e: Dictionary, player_pos: Vector3, side_dir: Vector3) -> Node3D:
	clear()
	entry = e
	vehicle = Node3D.new()
	add_child(vehicle)
	var model: Node3D = load(e.model).instantiate()
	model.scale = Vector3.ONE * e.scale
	model.rotation.y = deg_to_rad(e.get("yaw", 0.0))
	vehicle.add_child(model)
	vehicle.position = Vector3(player_pos.x, Street.ROAD_Y, player_pos.z) + side_dir.normalized() * SPAWN_DIST
	_dir = -side_dir.normalized()
	vehicle.rotation.y = atan2(_dir.x, _dir.z)
	_speed = e.speed
	_done = false
	_front = 0.0
	var box := Street.mesh_aabb(vehicle)
	for i in 8:
		_front = maxf(_front, (box.get_endpoint(i) - vehicle.position).dot(_dir))
	_puff(vehicle.position)
	return vehicle


func clear() -> void:
	if vehicle:
		vehicle.queue_free()
	vehicle = null
	_done = false


func tick(dt: float) -> void:
	if vehicle == null:
		return
	if entry.id == "elefant":
		_bounce += dt * _speed * 0.9
		vehicle.get_child(0).position.y = absf(sin(_bounce)) * 0.35 * _speed / float(entry.speed)
	if not _done and target:
		var to := target.global_position - vehicle.position
		to.y = 0.0
		# keep coming along the street, but steer onto the player's line
		var along := to.dot(_dir)
		var side := to - _dir * along
		vehicle.position += side * minf(1.0, dt * 6.0)
		if along < _front + 0.9:
			_done = true
			_brake = _speed * _speed / (2.0 * STOP_DIST)
			hit.emit(vehicle, entry)
	if _done:
		_speed = maxf(0.0, _speed - _brake * dt)
	vehicle.position += _dir * _speed * dt


func _puff(at: Vector3) -> void:
	var p := preload("res://src/game/puff.gd").new()
	if get_parent():
		get_parent().add_child(p)
	else:
		add_child(p)
	p.global_position = at + Vector3(0, 1.2, 0)
