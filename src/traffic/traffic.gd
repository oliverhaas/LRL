class_name Traffic
extends Node3D
## Two lanes of right-hand traffic on the main street: eastbound on the south lane (it passes the start
## side first, so it comes from the player's left), westbound on the north lane. Cars come in small
## groups with gaps between them, so there is always a moment to cross.

const SPAWN_X := 150.0
const SPEED_MIN := 9.5
const SPEED_MAX := 12.5

var enabled := true
## Everyone brakes to a stop and no new cars come (while something is knocking the player over).
var halted := false
var cars: Array[Car] = []
var rng := RandomNumberGenerator.new()

var _timers := {1.0: 0.0, -1.0: 0.0}
var _engine_stream: AudioStreamWAV


func _ready() -> void:
	rng.randomize()
	_engine_stream = preload("res://assets/sfx/engine_loop.wav").duplicate()
	_engine_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_engine_stream.loop_end = int(_engine_stream.get_length() * _engine_stream.mix_rate)


## Puts cars along both lanes so the street is busy from the first frame.
func prefill() -> void:
	if not enabled:
		return
	for d in [1.0, -1.0]:
		var x := -SPAWN_X
		while x < SPAWN_X:
			x += rng.randf_range(25.0, 60.0)
			if absf(x) > 20.0:
				spawn(d, x * d)


func spawn(direction: float, x: float) -> Car:
	var car := Car.new()
	add_child(car)
	var model: String = Car.MODELS[rng.randi() % Car.MODELS.size()]
	car.setup(model, Street.LANE_Z * direction, direction, x, rng.randf_range(SPEED_MIN, SPEED_MAX))
	car.add_engine_sound(_engine_stream)
	cars.append(car)
	return car


func clear() -> void:
	for c in cars:
		c.queue_free()
	cars.clear()


## Makes way for a knock-over at p: cars in p's lane within reach vanish in a puff, the rest stop.
func make_way(p: Vector3, reach := 28.0) -> void:
	halted = true
	for c in cars.duplicate():
		if c.in_my_lane(p, 1.6) and absf(c.position.x - p.x) < reach:
			var puff := preload("res://src/game/puff.gd").new()
			add_child(puff)
			puff.global_position = c.position + Vector3(0, 1.2, 0)
			cars.erase(c)
			c.queue_free()


func tick(dt: float, walker: Variant) -> void:
	if enabled and not halted:
		for d in [1.0, -1.0]:
			_timers[d] -= dt
			if _timers[d] <= 0.0:
				_timers[d] = _next_gap()
				spawn(d, -SPAWN_X * d)
	for c in cars:
		c.halted = halted
		c.tick(dt, _leader_gap(c), walker)
	for c in cars.duplicate():
		if c.position.x * c.dir > SPAWN_X + 5.0:
			cars.erase(c)
			c.queue_free()


## The car whose body overlaps the walker, or null.
func car_hitting(p: Vector3, radius: float) -> Car:
	for c in cars:
		if c.overlaps(p, radius) and c.speed > 1.0:
			return c
	return null


func _next_gap() -> float:
	if rng.randf() < 0.45:
		return rng.randf_range(1.6, 2.6)  # a car following close behind
	return rng.randf_range(4.0, 9.0)


func _leader_gap(c: Car) -> float:
	var best := INF
	for o in cars:
		if o == c or o.dir != c.dir:
			continue
		var gap := (o.position.x - c.position.x) * c.dir - o.half_length - c.half_length
		if gap >= -0.5 and gap < best:
			best = gap
	return best
