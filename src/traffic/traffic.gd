class_name Traffic
extends Node3D
## Right-hand traffic. A few cars potter through the quiet streets at 30, turning at the junctions
## and taking turns to cross them, blinking before they turn; on the Hauptstraße four lanes of cars
## and lorries rush past at 50.
## The Schulstraße has more cars than the side streets, at 40, and they stop at its zebra crossing
## and its pedestrian light (Signals). Cyclists ride both ways along the Radweg in the park and ring
## at a child waiting at its edge.

const RESIDENTIAL_CARS := 6
const RESIDENTIAL_SPEED := 8.3  ## 30 km/h
const COLLECTOR_SPEED := 11.0  ## 40 km/h
const COLLECTOR_GAP := [3.5, 8.0]  ## seconds between cars coming into the Schulstraße, each way
const TURN_SPEED := 4.5
const MAIN_SPEED := [14.5, 12.5]  ## inner and outer lane
const TRUCK_SHARE := 0.3
const BIKE_SPEED := 5.0  ## 18 km/h
const BIKE_GAP := [5.0, 12.0]  ## seconds between cyclists, each way
const RING_AT := [5.0, 16.0]  ## a cyclist this far from a child at the Radweg's edge rings

var map: TownMap
var signals: Signals
var enabled := true
## Everyone brakes to a stop and no new cars come (while something is knocking the player over).
var halted := false
var cars: Array[Car] = []
var rng := RandomNumberGenerator.new()
## Junction index -> the car that has reserved it.
var owners := {}

var _main_timers := {}
var _collector_timers := {1: 0.0, -1: 2.0}
var _bike_timers := {1: 0.0, -1: 3.0}
## No new cars come into the Schulstraße driving this way, from its ends or the side streets (+1
## east, -1 west; 0: both come).
var quiet_lane := 0
var _spawn_timer := 0.0
## Cars that traffic does not drive but must keep clear of (one backing out of a driveway).
var blockers: Array[Car] = []
var engine_stream: AudioStreamWAV


func _init(town_map: TownMap) -> void:
	map = town_map
	signals = Signals.new(map)
	add_child(signals)


func _ready() -> void:
	rng.randomize()
	engine_stream = preload("res://assets/sfx/engine_loop.wav").duplicate()
	engine_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	engine_stream.loop_end = int(engine_stream.get_length() * engine_stream.mix_rate)
	for d in [1, -1]:
		for lane in [0, 1]:
			_main_timers[Vector2i(d, lane)] = rng.randf_range(0.0, 3.0)


## Fills the streets so the town is busy from the first frame. Side-street cars start well away
## from `keep_clear` (the player).
func prefill(keep_clear: Vector3) -> void:
	if not enabled:
		return
	var main := map.main_road
	for key in _main_timers:
		var s := main.from + rng.randf_range(0.0, 30.0)
		while s < main.to - 20.0:
			_spawn_main(key.x, key.y, s if key.x > 0 else main.to - (s - main.from))
			s += rng.randf_range(28.0, 70.0)
	var col := map.collector
	for d in [1, -1]:
		var s := col.from + rng.randf_range(0.0, 20.0)
		while s < col.to - 10.0:
			var p := col.point(s, col.lane_offset(d), TownMap.ROAD_Y)
			if p.distance_to(keep_clear) > 35.0 and not _near_junction(p, 9.0) and not _near_car(p, 14.0):
				_spawn_collector(d, s)
			s += rng.randf_range(35.0, 70.0)
	var bikes := map.radweg
	for d in [1, -1]:
		var s := bikes.from + rng.randf_range(0.0, 25.0)
		while s < bikes.to - 10.0:
			var p := bikes.point(s, bikes.lane_offset(d), bikes.surface())
			if p.distance_to(keep_clear) > 25.0:
				_spawn_bike(d, s)
			s += rng.randf_range(BIKE_GAP[0], BIKE_GAP[1]) * BIKE_SPEED
	var tries := 0
	while _residential_count() < RESIDENTIAL_CARS and tries < 200:
		tries += 1
		var r: Road = map.roads[rng.randi() % map.roads.size()]
		if r.is_main() or r.is_collector() or r.is_bike() or r.is_play():
			continue
		var d := 1 if rng.randf() < 0.5 else -1
		var s := rng.randf_range(maxf(r.from, -110.0) + 6.0, minf(r.to, 110.0) - 6.0)
		var p := r.point(s, r.lane_offset(d), TownMap.ROAD_Y)
		if p.distance_to(keep_clear) < 35.0 or _near_junction(p, 9.0) or _near_car(p, 14.0):
			continue
		_spawn_residential(r, d, s)


func clear() -> void:
	for c in cars:
		c.release(owners)
		signals.forget(c)
		c.queue_free()
	cars.clear()
	owners.clear()


## Makes way for a knock-over at p: all traffic stops. Cars within reach that eyes do not see leave
## unseen; those they see stay and watch. Returns the ones of those that in_way says stand in the
## way, for the caller to take off when the time comes. Without eyes, every car within reach goes in
## a puff.
func make_way(p: Vector3, reach := 28.0, eyes: Player = null, in_way := Callable()) -> Array[Car]:
	halted = true
	var left: Array[Car] = []
	for c in cars.duplicate():
		if Vector2(c.position.x - p.x, c.position.z - p.z).length() >= reach:
			continue
		if eyes == null:
			puff_away(c)
		elif not eyes.sees(Player.box(c.position, c.heading, c.half_length, c.half_length, c.half_width, 2.2)):
			remove(c)
		elif in_way.is_valid() and in_way.call(c.position):
			left.append(c)
	return left


## Takes a car off the street in a puff (none when it is gone already).
func puff_away(c: Car) -> void:
	if not is_instance_valid(c) or not cars.has(c):
		return
	var puff := preload("res://src/game/puff.gd").new()
	add_child(puff)
	puff.global_position = c.position + Vector3(0, 1.2, 0)
	remove(c)


func tick(dt: float, walker: Variant) -> void:
	if enabled and not halted:
		_spawn_more(dt)
	signals.tick(dt, walker)
	var on_road: Variant = walker if walker != null and map.road_at(walker) != null else null
	if walker != null and on_road == null:
		_ring_at_edge(walker)
	for c in cars:
		c.halted = halted
		c.tick(dt, minf(_leader_gap(c), signals.stop_gap(c)), on_road, owners)
	for c in cars.duplicate():
		if c.path.is_empty() and c.leaving:
			remove(c)
		elif not c.leaving and c.path_left() < Car.LOOKAHEAD + 10.0:
			_extend(c)


## The car whose body overlaps the walker, or null.
func car_hitting(p: Vector3, radius: float) -> Car:
	for c in cars:
		if c.overlaps(p, radius) and c.speed > 1.0:
			return c
	return null


func _spawn_more(dt: float) -> void:
	var main := map.main_road
	for key in _main_timers:
		_main_timers[key] -= dt
		if _main_timers[key] <= 0.0:
			_main_timers[key] = rng.randf_range(1.4, 2.4) if rng.randf() < 0.4 else rng.randf_range(3.0, 7.0)
			_spawn_main(key.x, key.y, main.from if key.x > 0 else main.to)
	var col := map.collector
	for d in _collector_timers:
		_collector_timers[d] -= dt
		if _collector_timers[d] <= 0.0:
			_collector_timers[d] = rng.randf_range(COLLECTOR_GAP[0], COLLECTOR_GAP[1])
			var s := col.from if d > 0 else col.to
			if d != quiet_lane and not _near_car(col.point(s, col.lane_offset(d)), 14.0):
				_spawn_collector(d, s)
	var bikes := map.radweg
	for d in _bike_timers:
		_bike_timers[d] -= dt
		if _bike_timers[d] <= 0.0:
			_bike_timers[d] = rng.randf_range(BIKE_GAP[0], BIKE_GAP[1])
			_spawn_bike(d, bikes.from if d > 0 else bikes.to)
	_spawn_timer -= dt
	if _spawn_timer <= 0.0 and _residential_count() < RESIDENTIAL_CARS:
		_spawn_timer = rng.randf_range(2.0, 6.0)
		var entries := map.entries()
		var e: Dictionary = entries[rng.randi() % entries.size()]
		var r: Road = e.road
		if not _near_car(r.point(e.s, r.lane_offset(e.dir)), 14.0):
			_spawn_residential(r, e.dir, e.s)


func _spawn_main(d: int, lane: int, s: float) -> void:
	var main := map.main_road
	var truck := lane == 1 and rng.randf() < TRUCK_SHARE
	var model: String = Car.TRUCKS[rng.randi() % Car.TRUCKS.size()] if truck else Car.MODELS[rng.randi() % Car.MODELS.size()]
	var off := main.lane_offset(d, lane)
	var p := main.point(s, off, TownMap.ROAD_Y)
	if _near_car(p, 10.0):
		return
	var c := _make_car(model, p, main.axis() * d, MAIN_SPEED[lane] + rng.randf_range(-1.0, 1.5), 1.6 if truck else Car.SCALE)
	c.add_point(main.point(main.to if d > 0 else main.from, off, TownMap.ROAD_Y), c.cruise)
	c.leaving = true


func _spawn_residential(r: Road, d: int, s: float, turn := 0) -> Car:
	var model: String = Car.MODELS[rng.randi() % Car.MODELS.size()]
	var p := r.point(s, r.lane_offset(d), TownMap.ROAD_Y)
	var temper := rng.randf_range(-0.8, 0.6)
	var c := _make_car(model, p, r.axis() * d, _speed_on(r) + temper)
	c.temper = temper
	c.plan_road = r
	c.plan_dir = d
	c.plan_s = s
	c.want_turn = turn
	_extend(c)
	return c


## A car along r from s, driving way d, that turns at the next junction onto the other street, way
## `turn` along it; after that it drives on like any other.
func send_turning(r: Road, d: int, s: float, turn: int) -> Car:
	return _spawn_residential(r, d, s, turn)


## A car at p facing `facing` for a route the caller gives it (add_point); from where that ends, on
## r at s driving way d, it drives on like any other.
func send_route(p: Vector3, facing: Vector3, r: Road, d: int, s: float) -> Car:
	var model: String = Car.MODELS[rng.randi() % Car.MODELS.size()]
	var c := _make_car(model, p, facing, _speed_on(r))
	c.plan_road = r
	c.plan_dir = d
	c.plan_s = s
	return c


## The car that will soonest drive over the line across r at s (along it), within reach metres of
## its route, or null: one coming along r, or one turning into it.
func crossing_soon(r: Road, s: float, reach: float) -> Car:
	var best: Car = null
	var best_d := reach
	for c in cars + blockers:
		if c.bike:
			continue
		var d := c.distance_to(r, s)
		if d < best_d:
			best = c
			best_d = d
	return best


## A cyclist on the Radweg from s, riding way d to its end.
func _spawn_bike(d: int, s: float, racer := false) -> Car:
	var r := map.radweg
	var lane := r.lane_offset(d)
	var p := r.point(s, lane, r.surface())
	if _near_car(p, 5.0):
		return null
	var c := Car.new()
	add_child(c)
	c.setup_bike(p, r.axis() * d, BIKE_SPEED + rng.randf_range(-1.0, 1.5), rng.randi(), racer)
	cars.append(c)
	c.add_point(r.point(r.to if d > 0 else r.from, lane, r.surface()), c.cruise)
	c.leaving = true
	return c


## A cyclist coming toward p along the Radweg within dist, or null.
func bike_coming(p: Vector3, dist: float) -> Car:
	for c in cars:
		if c.bike and c.speed > 0.5:
			var l := c.local(p)
			if l.x > -c.half_length and l.x < dist + c.half_length:
				return c
	return null


## A cyclist rings once at a child standing at the edge of the Radweg ahead of it.
func _ring_at_edge(p: Vector3) -> void:
	var r := map.radweg
	if absf(r.offset(p)) > r.width * 0.5 + TownMap.CURB_ZONE:
		return
	for c in cars:
		if c.bike and not c.honked:
			var l := c.local(p)
			if l.x > RING_AT[0] and l.x < RING_AT[1]:
				c.honk()


func _spawn_collector(d: int, s: float) -> void:
	_spawn_residential(map.collector, d, s)


func _speed_on(r: Road) -> float:
	return COLLECTOR_SPEED if r.is_collector() else RESIDENTIAL_SPEED


func _make_car(model: String, p: Vector3, facing: Vector3, cruise: float, scale_by := Car.SCALE) -> Car:
	var c := Car.new()
	add_child(c)
	c.setup(model, p, facing, cruise, scale_by)
	c.add_engine_sound(engine_stream)
	cars.append(c)
	return c


## A car straight along r from s to the end of the map, at speed: it turns nowhere and reserves no
## junctions.
func send(model: String, r: Road, d: int, s: float, speed: float) -> Car:
	var lane := r.lane_offset(d)
	var c := _make_car(model, r.point(s, lane, TownMap.ROAD_Y), r.axis() * d, speed)
	c.add_point(r.point(r.to if d > 0 else r.from, lane, TownMap.ROAD_Y), speed + 4.0)
	c.leaving = true
	return c


## Takes over a car that came onto the street by itself: from s on road r, driving way d, it
## carries on like any other.
func adopt(c: Car, r: Road, d: int, s: float) -> void:
	c.cruise = _speed_on(r) + c.temper
	c.plan_road = r
	c.plan_dir = d
	c.plan_s = s
	cars.append(c)
	_extend(c)


## Takes the car off the streets at once.
func remove(c: Car) -> void:
	c.release(owners)
	signals.forget(c)
	cars.erase(c)
	c.queue_free()


## Cars on the side streets, or on their way into one.
func _residential_count() -> int:
	var n := 0
	for c in cars:
		if c.plan_road != null and not c.plan_road.is_collector():
			n += 1
	return n


## Plans the car's route on to the next junction and through it: straight on or round a corner,
## whichever ways the streets go; or out of the map when no junction is left.
func _extend(c: Car) -> void:
	var r := c.plan_road
	var d := c.plan_dir
	var lane := r.lane_offset(d)
	var next := {}
	for x in map.crossings(r):
		if (x.s - c.plan_s) * d > 0.5 and (next.is_empty() or (x.s - c.plan_s) * d < (next.s - c.plan_s) * d):
			next = x
	if next.is_empty():
		c.add_point(r.point(r.to if d > 0 else r.from, lane, TownMap.ROAD_Y), c.cruise)
		c.leaving = true
		return
	var other: Road = next.other
	var j: int = next.junction
	var half: float = other.width * 0.5
	var options := []
	var beyond: float = next.s + d * (half + 2.0)
	if beyond > r.from and beyond < r.to:
		options.append_array([0, 0])  # straight on, twice as likely
	# off the Schulstraße into the side streets only while they are quiet
	var may_turn := c.want_turn != 0 or not (r.is_collector() and _residential_count() >= RESIDENTIAL_CARS)
	for od in [1, -1]:
		var exit_s: float = r.centre + od * (r.width * 0.5 + 2.0)
		var quiet: bool = other.is_collector() and od == quiet_lane
		if may_turn and not quiet and exit_s > other.from and exit_s < other.to:
			options.append(od)
	if options.is_empty():
		c.leaving = true
		return
	var pick: int = options[rng.randi() % options.size()]
	if c.want_turn != 0 and c.want_turn in options:
		pick = c.want_turn
	c.want_turn = 0
	var entry := r.point(next.s - d * half, lane, TownMap.ROAD_Y)
	if pick == 0:
		c.add_point(entry, c.cruise, j + 1)
		c.plan_s = next.s + d * half
		c.add_point(r.point(c.plan_s, lane, TownMap.ROAD_Y), c.cruise, -(j + 1))
		return
	# right or left, seen from the driver
	var side := -int(signf((r.axis() * d).cross(other.axis() * pick).y))
	c.add_point(entry, TURN_SPEED, j + 1, 0.0, side)
	var exit_s: float = r.centre + pick * r.width * 0.5
	var exit := other.point(exit_s, other.lane_offset(pick), TownMap.ROAD_Y)
	var corner := Vector3(exit.x, TownMap.ROAD_Y, entry.z) if r.along_x else Vector3(entry.x, TownMap.ROAD_Y, exit.z)
	for i in range(1, 8):
		var t := i / 8.0
		c.add_point(entry.lerp(corner, t).lerp(corner.lerp(exit, t), t), TURN_SPEED, 0, 0.0, side)
	c.add_point(exit, TURN_SPEED, -(j + 1), _speed_on(other) + c.temper, side)
	c.plan_road = other
	c.plan_dir = pick
	c.plan_s = exit_s


## Free road between c and the nearest car ahead of it in its lane, or INF.
func _leader_gap(c: Car) -> float:
	var best := INF
	for o in cars + blockers:
		if o == c:
			continue
		var l := c.local(o.position)
		if l.x <= 0.0 or l.x > 40.0 or absf(l.y) > minf(1.5, c.half_width + o.half_width):
			continue
		var gap := l.x - c.half_length - o.half_length
		best = minf(best, gap)
	return best


func _near_junction(p: Vector3, margin: float) -> bool:
	for j in map.junctions:
		if (j.box as Rect2).grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _near_car(p: Vector3, dist: float) -> bool:
	for c in cars:
		if Vector2(c.position.x - p.x, c.position.z - p.z).length() < dist:
			return true
	return false
