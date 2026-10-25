class_name Ausparker
extends Node3D
## Paul's dad backs his car out of the driveway when the child comes along the sidewalk: white
## reversing lights and a beeper, a moment later the car rolls backwards over the sidewalk into the
## near lane, stops, and drives off as ordinary traffic. The driver does not see a child behind the
## car; main.gd punishes stepping behind it while the lights are on.

signal cleared  ## the car is off the sidewalk

enum State { PARKED, LIGHTS, BACKING, WAITING, GONE }

const MODEL := "suv"
const PARK_DEPTH := 3.5  ## the car's middle, this far up the driveway
const TRIGGER := Vector2(3.2, 12.0)  ## starts when the child is this far from the driveway, along the sidewalk
const LIGHTS_SEC := 1.4
const BACK_SPEED := 1.8
const BACK_ACCEL := 1.5
const WAIT_SEC := 0.8
const END_BACK := 4.5  ## it backs round into the lane until it is this far along the street

var map: TownMap
var traffic: Traffic
var road: Road  ## the street the driveway opens onto
var dir := 1  ## the way the car drives off along the road; it backs round the other way
var state := State.PARKED
var armed := false  ## only on the errand to Paul does the car come out
var car: Car

var _path: Array[Vector3] = []
var _s := 0.0
var _length := 0.0
var _speed := 0.0
var _timer := 0.0
var _lights: Node3D
var _beeper: AudioStreamPlayer3D


func _init(town_map: TownMap, town_traffic: Traffic) -> void:
	map = town_map
	traffic = town_traffic
	var at: Vector3 = TownMap.DRIVEWAY.at
	road = map.road_at(at - (TownMap.DRIVEWAY.in as Vector3) * 4.0)
	dir = 1 if signf(road.lane_offset(1)) == signf(road.offset(at)) else -1


func _ready() -> void:
	reset()


## The car back on the driveway, engine off.
func reset() -> void:
	_drop_car()
	state = State.PARKED
	var inward: Vector3 = TownMap.DRIVEWAY.in
	car = Car.new()
	add_child(car)
	car.setup(MODEL, (TownMap.DRIVEWAY.at as Vector3) + inward * PARK_DEPTH, inward, BACK_SPEED)
	car.speed = 0.0
	_lights = _make_lights()
	car.add_child(_lights)
	_lights.visible = false
	var beep: AudioStreamWAV = preload("res://assets/sfx/reverse_beep.wav").duplicate()
	beep.loop_mode = AudioStreamWAV.LOOP_FORWARD
	beep.loop_end = int(beep.get_length() * beep.mix_rate)
	_beeper = AudioStreamPlayer3D.new()
	_beeper.stream = beep
	_beeper.unit_size = 6.0
	_beeper.volume_db = -6.0
	car.add_child(_beeper)


## Lights on or rolling backwards: nobody may walk behind the car now.
func blocking() -> bool:
	return car != null and (state == State.LIGHTS or state == State.BACKING)


## Is a walker at p in the car's way while it backs out?
func danger(p: Vector3) -> bool:
	return blocking() and (map.in_driveway_mouth(p, Player.RADIUS) or car.overlaps(p, Player.RADIUS))


## The car disappears in a puff (something else is about to come out of the driveway).
func vanish() -> void:
	if car == null:
		return
	var puff := preload("res://src/game/puff.gd").new()
	add_child(puff)
	puff.global_position = car.position + Vector3(0, 1.2, 0)
	_drop_car()
	state = State.GONE


func tick(dt: float, walker: Variant) -> void:
	match state:
		State.PARKED:
			if armed and walker != null and _comes_along(walker):
				_start()
		State.LIGHTS:
			_timer -= dt
			if _timer <= 0.0:
				state = State.BACKING
				traffic.blockers.append(car)
		State.BACKING:
			_back(dt)
		State.WAITING:
			_timer -= dt
			if _timer <= 0.0:
				traffic.blockers.erase(car)
				car.heading = road.axis() * dir
				traffic.adopt(car, road, dir, road.along(car.position))
				car = null  # traffic's now
				state = State.GONE


## Is the walker on the sidewalk in front of the driveway, close enough to make the car start but
## not right in its way?
func _comes_along(p: Vector3) -> bool:
	var at: Vector3 = TownMap.DRIVEWAY.at
	var inward: Vector3 = TownMap.DRIVEWAY.in
	var across := (p - at).dot(-inward)
	var along := absf((p - at).dot(inward.cross(Vector3.UP)))
	return across > -0.5 and across < TownMap.SIDEWALK + 0.3 and along >= TRIGGER.x and along <= TRIGGER.y


## Lights, beeper and engine on; the way out: straight back over the sidewalk, then round into the
## near lane, rear first.
func _start() -> void:
	state = State.LIGHTS
	_timer = LIGHTS_SEC
	_lights.visible = true
	_beeper.play()
	car.add_engine_sound(traffic.engine_stream)
	var at: Vector3 = TownMap.DRIVEWAY.at
	var inward: Vector3 = TownMap.DRIVEWAY.in
	var lane := road.lane_offset(dir)
	var out := at - inward * 1.5
	var corner := road.point(road.along(at), lane)
	var end := road.point(road.along(at) - dir * END_BACK, lane)
	_path = [car.position, out]
	for i in range(1, 11):
		var t := i / 10.0
		_path.append(out.lerp(corner, t).lerp(corner.lerp(end, t), t))
	_length = 0.0
	for i in _path.size() - 1:
		_length += Vector2(_path[i + 1].x - _path[i].x, _path[i + 1].z - _path[i].z).length()
	_s = 0.0
	_speed = 0.0


## Rolls backwards along the path, slowing down before its end.
func _back(dt: float) -> void:
	var left := _length - _s
	_speed = minf(minf(_speed + BACK_ACCEL * dt, BACK_SPEED), sqrt(2.0 * BACK_ACCEL * left) + 0.2)
	var step := minf(_speed * dt, left)
	_s += step
	car.roll(-step)
	var at := _point(_s)
	var ahead := _point(minf(_s + 0.3, _length)) - _point(maxf(_s - 0.3, 0.0))
	ahead.y = 0.0
	if ahead.length() > 0.01:
		car.heading = -ahead.normalized()
		car.rotation.y = atan2(car.heading.x, car.heading.z)
	var y := map.ground_height(at)
	car.position = Vector3(at.x, lerpf(car.position.y, y, 1.0 - exp(-dt * 10.0)), at.z)
	if _s >= _length - 0.001:
		state = State.WAITING
		_timer = WAIT_SEC
		_lights.visible = false
		_beeper.stop()
		cleared.emit()


func _point(s: float) -> Vector3:
	for i in _path.size() - 1:
		var a := _path[i]
		var b := _path[i + 1]
		var d := Vector2(b.x - a.x, b.z - a.z).length()
		if s <= d or i == _path.size() - 2:
			return a.lerp(b, clampf(s / maxf(d, 0.001), 0.0, 1.0))
		s -= d
	return _path[-1]


## Two white lamps at the back of the car and a glow on the ground behind it.
func _make_lights() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 0.95)
	var back := -car.half_length - 0.02
	for side in [-1.0, 1.0]:
		var lamp := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.34, 0.2, 0.06)
		lamp.mesh = box
		lamp.material_override = mat
		lamp.position = Vector3(side * 0.62, 0.78, back)
		root.add_child(lamp)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 1.0, 0.92)
	glow.light_energy = 3.0
	glow.omni_range = 4.0
	glow.position = Vector3(0, 0.8, back - 0.8)
	root.add_child(glow)
	return root


func _drop_car() -> void:
	if car == null:
		return
	traffic.blockers.erase(car)
	car.queue_free()
	car = null
