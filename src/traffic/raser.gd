class_name Raser
extends Node
## On the errand to school a car runs the red at the pedestrian light: it comes along the lane next
## to the waiting child a moment after the green man lights up, much too fast, honks and does not
## stop. So that nothing stands in its way, no other car comes into that lane on this errand, and the
## light keeps the cars' green until the lane is empty.

signal passed  ## it is through the crossing

enum State { IDLE, COMING, GONE }

const MODEL := "sedan-sports"
const SPEED := 14.0  ## 50 km/h where 40 is allowed
const LATE := 1.6  ## it reaches the crossing this long after the green man lights up
const HONK_AT := 30.0  ## it honks this far before the crossing

var map: TownMap
var traffic: Traffic
var dir := 0  ## the way it drives along the Schulstraße (+1 east, -1 west); 0: not on this errand
var state := State.IDLE
var car: Car

var _t_left := 0.0


func _init(town_map: TownMap, town_traffic: Traffic) -> void:
	map = town_map
	traffic = town_traffic


## Ready to come on this errand, driving way d (0: no car runs the red).
func arm(d: int) -> void:
	dir = d
	state = State.IDLE
	car = null
	traffic.quiet_lane = d
	traffic.signals.hold = false
	if d != 0:
		# the errand card hides the street: the cars already in its lane go now, not one by one
		for c in traffic.cars.duplicate():
			if _in_its_way(c, INF):
				traffic.remove(c)


## Is it still on its way to the crossing?
func coming() -> bool:
	return state == State.COMING and car != null


## The way to look to see it come (from the waiting child).
func from_dir() -> Vector3:
	return map.collector.axis() * -dir


## It disappears in a puff (something else is about to come instead).
func vanish() -> void:
	if car != null and car in traffic.cars:
		traffic.puff_away(car)
	car = null
	state = State.GONE


func tick(dt: float) -> void:
	if dir == 0:
		return
	var signals := traffic.signals
	match state:
		State.IDLE:
			signals.hold = signals.requested and not _lane_clear()
			if signals.light == Signals.Light.CARS_AMBER:
				_spawn()
		State.COMING:
			if car == null or car not in traffic.cars:
				car = null
				state = State.GONE
				return
			_t_left -= dt
			var to_go := _to_crossing()
			# just in time for the green man, whatever held it up
			car.cruise = clampf(to_go / maxf(_t_left, 0.25), 8.0, 18.0)
			if not car.honked and to_go < HONK_AT:
				car.honk()
			if to_go < -(TownMap.CROSSING_HALF + car.half_length + 0.5):
				car.reckless = false
				car.cruise = SPEED
				car = null
				state = State.GONE
				passed.emit()


## How long it has from amber to reach the crossing: amber, all red, and late into the green man.
static func lead_time() -> float:
	return Signals.DURATION[Signals.Light.CARS_AMBER] + Signals.DURATION[Signals.Light.ALL_RED] + LATE


func _spawn() -> void:
	var road := map.collector
	var s: float = traffic.signals.ampel().x - dir * SPEED * lead_time()
	car = traffic.send(MODEL, road, dir, s, SPEED)
	car.reckless = true
	_t_left = lead_time()
	traffic.signals.hold = false
	state = State.COMING


## Metres left to the middle of the crossing (negative once past it).
func _to_crossing() -> float:
	return (traffic.signals.ampel().x - car.position.x) * dir


## No car in its lane between where it will come from and the crossing.
func _lane_clear() -> bool:
	for c in traffic.cars:
		if _in_its_way(c, SPEED * lead_time() + 25.0):
			return false
	return true


## Is c in its lane, not yet through the crossing and closer to it than reach?
func _in_its_way(c: Car, reach: float) -> bool:
	if not map.collector.contains(c.position) or c.heading.x * dir < 0.9:
		return false
	var ahead: float = (traffic.signals.ampel().x - c.position.x) * dir
	return ahead > -TownMap.CROSSING_HALF - c.half_length and ahead < reach
