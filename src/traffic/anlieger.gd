class_name Anlieger
extends Node
## A resident drives home through the Spielstraße at walking pace: it turns right into it at one end,
## drives along it on its right and turns right out of it at the other end. Children play on the
## street there, but when a car comes they go to the edge and let it pass. On an errand with
## "spielstrasse" one comes each time the child has caught a few more bubbles, in at the end farther
## from the child, so the child sees it come.

signal passed  ## it has driven past the child

enum State { IDLE, COMING }

const AFTER := [2, 5]  ## it comes once the child has caught this many bubbles
const RUN_IN := 24.0  ## it starts this far before the Spielstraße, on the street it turns in from
const DANGER := 6.0  ## a child on the carriageway when its nose is this close is in its way
const CAUTION := 3.0  ## it stops only this close (plus a metre per m/s) before a child in its lane
const RUN_UP := 8.0  ## something else that comes instead starts this far before the child

var map: TownMap
var traffic: Traffic
var armed := false
var state := State.IDLE
var car: Car
var dir := 0  ## the way it drives through the Spielstraße: +1 toward +Z (south), -1 north
var visits := 0  ## how many have driven through on this errand

var _inside := false  ## it has come into the Spielstraße
var _by_child := false  ## it has driven past the child


func _init(town_map: TownMap, town_traffic: Traffic) -> void:
	map = town_map
	traffic = town_traffic


## On an errand in the Spielstraße (on), or not.
func arm(on: bool) -> void:
	armed = on
	visits = 0
	reset()


## Ready to come again. A car already on its way drives on like any other.
func reset() -> void:
	state = State.IDLE
	car = null


func coming() -> bool:
	return state == State.COMING and car != null


## Have all the cars of this errand driven through?
func done() -> bool:
	return visits >= AFTER.size()


## How many bubbles the child can have before the next car comes; past the last one, any number.
func next_at() -> int:
	var k := visits + (1 if coming() else 0)
	return AFTER[k] if armed and k < AFTER.size() else 1 << 30


## Is p in the Spielstraße, on the carriageway or on the paving at its sides?
func in_street(p: Vector3) -> bool:
	var r := map.play_street
	var a := r.along(p)
	return a > r.from and a < r.to and absf(r.offset(p)) < r.width * 0.5 + TownMap.SIDEWALK


## Metres from its nose to the line across the Spielstraße at p; INF when it is not coming or is
## past.
func gap(p: Vector3) -> float:
	if not coming():
		return INF
	return car.distance_to(map.play_street, map.play_street.along(p)) - car.half_length


## Is a child at p in its way: on the carriageway while it is close?
func danger(p: Vector3) -> bool:
	return map.play_street.contains(p) and gap(p) < DANGER


## The way from p to the car.
func toward(p: Vector3) -> Vector3:
	var to := car.position - p
	to.y = 0.0
	return to.normalized()


## Where the child at p waits: at the edge of the Spielstraße on its side, out of the car's way,
## short of the tubs and beside Emma.
func edge(p: Vector3) -> Vector3:
	var r := map.play_street
	var side := 1.0 if r.offset(p) > 0.0 else -1.0
	var a := clampf(r.along(p), r.from + 2.0, r.to - 2.0)
	var e := r.along(map.emma_edge)
	if signf(r.offset(map.emma_edge)) == side and absf(a - e) < 1.4:
		a = e + (1.4 if a >= e else -1.4)
	return r.point(a, side * (r.width * 0.5 + 0.6), TownMap.SIDEWALK_Y)


## The way something else takes instead: in its lane from RUN_UP before the child at p, and over to
## where the child stands on the carriageway.
func route(p: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r := map.play_street
	var s := clampf(r.along(p) - dir * RUN_UP, r.from, r.to)
	out.append(r.point(s, r.lane_offset(dir), TownMap.SIDEWALK_Y))
	out.append(r.point(r.along(p), clampf(r.offset(p), -r.width * 0.5, r.width * 0.5), TownMap.SIDEWALK_Y))
	return out


## It disappears in a puff (something else is about to come instead).
func vanish() -> void:
	if car != null and car in traffic.cars:
		traffic.puff_away(car)
	reset()


## walker: where the child is while playing, else null. caught: bubbles caught so far.
func tick(_dt: float, walker: Variant, caught: int) -> void:
	if not armed:
		return
	if state == State.IDLE:
		if walker != null and not done() and caught >= AFTER[visits] and in_street(walker):
			_send(walker)
		return
	if car == null or car not in traffic.cars:
		reset()
		return
	if walker != null and not _by_child and gap(walker) == INF:
		_by_child = true
		passed.emit()
	if map.play_street.contains(car.position, 0.5):
		_inside = true
	elif _inside:
		visits += 1
		reset()


## Sends a car in at the end farther from the child: along the street it turns in from, right into
## the Spielstraße, up the ramp, at walking pace to the other end, down and right out again.
func _send(walker: Vector3) -> void:
	var r := map.play_street
	dir = 1 if r.along(walker) > (r.from + r.to) * 0.5 else -1
	var lane := r.lane_offset(dir)
	var y := TownMap.ROAD_Y
	var in_end := r.from if dir > 0 else r.to
	var out_end := r.to if dir > 0 else r.from
	var cross_in := _cross_at(r.point(in_end - dir * 3.0, 0.0))
	var cross_out := _cross_at(r.point(out_end + dir * 3.0, 0.0))
	# it turns right in and right out: it comes the way to the left of `into` and leaves the way to
	# its right (seen from above, right of (x, z) is (-z, x))
	var into := r.axis() * dir
	var d_in := _way(cross_in, Vector3(into.z, 0, -into.x))
	var d_out := _way(cross_out, Vector3(-into.z, 0, into.x))
	var start := cross_in.point(r.centre - d_in * RUN_IN, cross_in.lane_offset(d_in), y)
	var entry := cross_in.point(r.centre - d_in * r.width * 0.5, cross_in.lane_offset(d_in), y)
	var exit := cross_out.point(r.centre + d_out * r.width * 0.5, cross_out.lane_offset(d_out), y)
	car = traffic.send_route(start, cross_in.axis() * d_in, cross_out, d_out, cross_out.along(exit))
	car.caution = CAUTION
	_turn(entry, r.point(in_end, lane, y), cross_in.along_x, _junction(cross_in), Car.WALKING_PACE)
	car.add_point(r.point(in_end + dir * TownMap.PLAY_RAMP, lane, TownMap.SIDEWALK_Y), Car.WALKING_PACE)
	car.add_point(r.point(out_end - dir * TownMap.PLAY_RAMP, lane, TownMap.SIDEWALK_Y), Car.WALKING_PACE)
	_turn(r.point(out_end, lane, y), exit, r.along_x, _junction(cross_out),
		Traffic.RESIDENTIAL_SPEED + car.temper)
	_inside = false
	_by_child = false
	state = State.COMING


## The street along X that p is on.
func _cross_at(p: Vector3) -> Road:
	for c in map.roads:
		if c.along_x and c.contains(p):
			return c
	return null


## +1 when v points toward +axis of `cross`, else -1.
static func _way(cross: Road, v: Vector3) -> int:
	return 1 if v.dot(cross.axis()) > 0.0 else -1


## A right turn from a to b round the corner where their lines meet, through junction j (-1:
## none); `x_first`: the way to a runs along X. After it the car cruises at `then`.
func _turn(a: Vector3, b: Vector3, x_first: bool, j: int, then: float) -> void:
	var corner := Vector3(b.x, a.y, a.z) if x_first else Vector3(a.x, a.y, b.z)
	car.add_point(a, Traffic.TURN_SPEED, j + 1 if j >= 0 else 0, 0.0, 1)
	for i in range(1, 8):
		var t := i / 8.0
		car.add_point(a.lerp(corner, t).lerp(corner.lerp(b, t), t), Traffic.TURN_SPEED, 0, 0.0, 1)
	car.add_point(b, Traffic.TURN_SPEED, -(j + 1) if j >= 0 else 0, then, 1)


## The junction where the Spielstraße's line meets `cross`, or -1.
func _junction(cross: Road) -> int:
	for x in map.crossings(cross):
		if absf(x.s - map.play_street.centre) < 0.5:
			return x.junction
	return -1
