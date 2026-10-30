class_name Abbieger
extends Node
## On the errand to the kiosk a car turns off the Schulstraße into the side street just as the child
## comes to the corner to cross it: it comes along the Schulstraße from beyond the side street,
## blinks, slows down and swings round the corner, right over the place where the child crosses.
## Coming from west of the side street it turns left, from the east right; either way the child sees
## it come and blink. It is timed to blink while the child looks; a child who goes then has not
## watched the blinker. It comes once on each way past the corner.

signal passed  ## it has turned in and is past the corner

enum State { IDLE, COMING, GONE }

const START := 70.0  ## it comes into the Schulstraße this far from the corner, or after the junction before
const NEAR := 18.0  ## a child this close to the corner sets it off
const LEAD := 5.0  ## it reaches the corner this long after the child comes to the kerb
const DANGER := 30.0  ## this close to the child's crossing, along its way, it is too close to go
const CORNER_REACH := 6.0  ## the side street's kerb this close to the Schulstraße is the corner
const RUN_UP := 10.0  ## something else that comes instead starts this far before the corner

var map: TownMap
var traffic: Traffic
var side: Road  ## the street it turns into; null: not on this errand
var state := State.IDLE
var car: Car
var dir := 0  ## the way it drives along the Schulstraße: +1 east, -1 west

var _t_left := 0.0
var _seen := false  ## the child came to the kerb while it was on its way


func _init(town_map: TownMap, town_traffic: Traffic) -> void:
	map = town_map
	traffic = town_traffic


## On this errand it turns into the street of that name ("": it does not come).
func arm(street: String) -> void:
	side = null
	for r in map.roads:
		if r.name == street:
			side = r
	reset()


## Ready to come again. A car already on its way drives on like any other.
func reset() -> void:
	state = State.IDLE
	car = null


## Where the side street meets the Schulstraße's kerb, in its middle.
func corner() -> Vector3:
	return side.point(_kerb_s(), 0.0, TownMap.SIDEWALK_Y)


## Is p at the side street's kerb, at the corner?
func at_corner(p: Vector3) -> bool:
	if side == null or map.curb(p, TownMap.CURB_ZONE).get("road") != side:
		return false
	var to := _kerb_s() - side.along(p)
	return to > -0.5 and to < CORNER_REACH


## Stepping onto road at p now, would it be too close (on its way, blinking)?
func danger(road: Road, p: Vector3) -> bool:
	return road == side and coming() and car.distance_to(side, side.along(p)) < DANGER


func coming() -> bool:
	return state == State.COMING and car != null


## The flat way from p to it.
func toward(p: Vector3) -> Vector3:
	var to := car.position - p
	return Vector3(to.x, 0.0, to.z).normalized()


## A way for something else to take instead: along its lane of the Schulstraße from RUN_UP before
## the corner, and round the corner in a curve that runs right through p.
func route(p: Vector3) -> Array[Vector3]:
	var road := map.collector
	var lane := road.lane_offset(dir)
	var entry := road.point(side.centre - dir * side.width * 0.5, lane, TownMap.ROAD_Y)
	var out: Array[Vector3] = [road.point(side.centre - dir * (side.width * 0.5 + RUN_UP), lane, TownMap.ROAD_Y), entry]
	var into := side.axis() * signf(_kerb_s() - road.centre)
	var corner := Vector3(p.x, entry.y, entry.z) if road.along_x else Vector3(entry.x, entry.y, p.z)
	var end := Vector3(p.x, entry.y, p.z) + into * 3.0
	for i in range(1, 9):
		var t := i / 8.0
		out.append(entry.lerp(corner, t).lerp(corner.lerp(end, t), t))
	return out


## It disappears in a puff (something else is about to come instead).
func vanish() -> void:
	if car != null and car in traffic.cars:
		traffic.puff_away(car)
	car = null
	state = State.GONE


## walker: where the child is while playing, else null.
func tick(dt: float, walker: Variant) -> void:
	if side == null:
		return
	match state:
		State.IDLE:
			if walker != null and _near(walker):
				_spawn(walker)
		State.COMING:
			if car == null or car not in traffic.cars:
				reset()
				return
			if walker != null and not _seen and at_corner(walker):
				_seen = true
				_t_left = LEAD
			elif walker != null and not _seen:
				_t_left = _to_kerb(walker) / Player.WALK + LEAD
			else:
				_t_left -= dt
			var to_go := _to_entry()
			if to_go > 0.0:
				# just in time for the child at the corner, whatever held it up
				car.cruise = clampf(to_go / maxf(_t_left, 0.3), 5.0, 14.0)
			if side.contains(car.position) and _kerb_s() - side.along(car.position) > CORNER_REACH + car.half_length:
				car = null
				if _seen:
					state = State.GONE
					passed.emit()
				else:
					state = State.IDLE  # nobody saw it; another comes when the child is back


func _spawn(walker: Vector3) -> void:
	var road := map.collector
	# from across the side street, into it away from the Schulstraße
	dir = 1 if side.offset(walker) > 0.0 else -1
	var s := side.centre - dir * (side.width * 0.5 + START)
	for x in map.crossings(road):
		if x.other == side:
			continue
		var after: float = x.s + dir * ((x.other as Road).width * 0.5 + 4.0)
		if (after - s) * dir > 0.0 and (side.centre - after) * dir > 0.0:
			s = after
	car = traffic.send_turning(road, dir, s, int(signf(_kerb_s() - road.centre)))
	_seen = false
	_t_left = _to_kerb(walker) / Player.WALK + LEAD
	state = State.COMING


func _near(p: Vector3) -> bool:
	return map.road_at(p) == null and Vector2(p.x - corner().x, p.z - corner().z).length() < NEAR


## About how far the child still walks to the kerb at the corner.
func _to_kerb(p: Vector3) -> float:
	return maxf(0.0, Vector2(p.x - corner().x, p.z - corner().z).length() - side.width * 0.5 - 0.6)


## Metres left to where it turns off the Schulstraße (negative once in the turn).
func _to_entry() -> float:
	return (side.centre - dir * side.width * 0.5 - car.position.x) * dir


## Along the side street, where the Schulstraße's kerb is.
func _kerb_s() -> float:
	return map.collector.centre - map.collector.width * 0.5
