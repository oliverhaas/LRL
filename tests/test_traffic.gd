extends GutTest
## Cars stay on the streets, don't drive into each other, and brake for a child on the road. On the
## Schulstraße they stop for a child at the zebra crossing and at a red light. Cyclists on the
## Radweg ring and brake for a child on it, ring at a child at its edge and ride on. Before a turn a
## car blinks on the side it turns to. Only a resident drives through the Spielstraße, at walking
## pace.

const DT := 1.0 / 30.0

var map: TownMap
var traffic: Traffic


func before_each() -> void:
	map = TownMap.new()
	traffic = Traffic.new(map)
	add_child_autofree(traffic)
	traffic.rng.seed = 5


func test_cars_stay_on_the_streets_and_apart() -> void:
	traffic.prefill(Vector3(0, 0, 42))
	var crashes := 0
	for i in 2700:
		traffic.tick(DT, null)
		if i % 15 != 0:
			continue
		for c in traffic.cars:
			assert_not_null(map.road_at(c.position), "car on a street at %s" % c.position)
			assert_false(map.play_street.contains(c.position), "none in the Spielstraße")
		for a in traffic.cars:
			for b in traffic.cars:
				if a != b and a.overlaps(b.position, 0.6):
					crashes += 1
	assert_eq(crashes, 0, "no car drove into another")
	assert_lte(traffic._residential_count(), Traffic.RESIDENTIAL_CARS)


func test_side_street_cars_turn_somewhere() -> void:
	traffic.prefill(Vector3(1000, 0, 1000))
	var roads := {}
	for i in 1800:
		traffic.tick(DT, null)
		for c in traffic.cars:
			if c.plan_road:
				roads[c.plan_road.name] = true
	assert_gt(roads.size(), 3, "cars spread over the grid")


func test_a_car_brakes_for_a_child_far_enough_ahead() -> void:
	traffic.enabled = false
	traffic._spawn_residential(map.roads[2], 1, -40.0)  # Ahornweg, eastbound
	var c: Car = traffic.cars[0]
	var child := c.position + Vector3(30, 0, 0)
	for i in 300:
		traffic.tick(DT, child)
	assert_lt(c.speed, 0.5)
	assert_lt(c.position.x + c.half_length, child.x, "stopped before the child")


func test_a_car_stops_for_a_child_waiting_at_the_zebra() -> void:
	traffic.enabled = false
	traffic._spawn_collector(1, 6.0)  # eastbound, past the Gartenstraße, toward the zebra at x = 30
	var c: Car = traffic.cars[0]
	var child := Vector3(30, TownMap.SIDEWALK_Y, 128.4)
	for i in 300:
		traffic.tick(DT, child)
	assert_lt(c.speed, 0.2, "stands")
	assert_lt(c.position.x + c.half_length, 30.0 - TownMap.CROSSING_HALF, "before the stripes")
	assert_false(traffic.signals.zebra_cars_coming(traffic.cars), "the child may go now")


func test_without_a_child_the_car_drives_over_the_zebra() -> void:
	traffic.enabled = false
	traffic._spawn_collector(1, 6.0)
	var c: Car = traffic.cars[0]
	for i in 300:
		traffic.tick(DT, null)
	assert_gt(c.position.x, 40.0)


func test_a_car_stops_at_the_red_light() -> void:
	traffic.enabled = false
	traffic._spawn_collector(-1, -6.0)  # westbound, past the Gartenstraße, toward the light at x = -30
	var c: Car = traffic.cars[0]
	traffic.signals._switch(Signals.Light.WALK)
	var child := Vector3(-30, TownMap.SIDEWALK_Y, 119.6)
	for i in 210:
		traffic.tick(DT, child)
	assert_eq(traffic.signals.light, Signals.Light.WALK, "still green for the child")
	assert_lt(c.speed, 0.2, "stands")
	assert_gt(c.position.x - c.half_length, -30.0 + TownMap.CROSSING_HALF, "before the crossing")


func test_the_button_turns_the_light_green() -> void:
	var s := traffic.signals
	var child := Vector3(-30, TownMap.SIDEWALK_Y, 119.6)
	var t := 0.0
	while not s.walk_ok() and t < 20.0:
		traffic.tick(DT, child)
		t += DT
	assert_true(s.walk_ok(), "green man")
	assert_lt(t, Signals.MIN_GREEN + 6.0, "after a short wait")
	while s.walk_ok():
		traffic.tick(DT, null)
	for i in 300:
		traffic.tick(DT, null)
	assert_eq(s.light, Signals.Light.CARS_GREEN, "back to the cars when nobody waits")


func test_a_bike_rings_and_brakes_for_a_child_on_the_radweg() -> void:
	traffic.enabled = false
	var b: Car = traffic._spawn_bike(1, TownMap.GATE_X - 25.0)
	var r := map.radweg
	var child := r.point(TownMap.GATE_X, r.lane_offset(1), TownMap.SIDEWALK_Y)
	for i in 300:
		traffic.tick(DT, child)
	assert_true(b.honked, "rang its bell")
	assert_lt(b.speed, 0.3, "stands")
	assert_lt(b.position.x + b.half_length, child.x, "before the child")


func test_a_bike_rings_at_a_child_at_the_edge_and_rides_on() -> void:
	traffic.enabled = false
	var b: Car = traffic._spawn_bike(1, TownMap.GATE_X - 25.0)
	var child := Vector3(TownMap.GATE_X, TownMap.SIDEWALK_Y, map.radweg.centre - 2.0)
	var slowest := INF
	for i in 300:
		traffic.tick(DT, child)
		slowest = minf(slowest, b.speed)
	assert_true(b.honked, "rang its bell")
	assert_gt(slowest, 3.0, "and did not stop")
	assert_gt(b.position.x, child.x + 5.0, "rode past")


func test_bikes_ride_both_ways_and_meet_without_a_crash() -> void:
	traffic.prefill(Vector3(1000, 0, 1000))
	var bikes := traffic.cars.filter(func(c): return c.bike)
	assert_gt(bikes.size(), 4)
	for i in 900:
		traffic.tick(DT, null)
	var ways := {}
	for c in traffic.cars:
		if c.bike:
			assert_true(map.radweg.contains(c.position), "on the Radweg")
			assert_gt(c.speed, 3.0, "riding, not braking for oncoming bikes")
			ways[signf(c.heading.x)] = true
	assert_eq(ways.size(), 2, "both ways")


func _side_street() -> Road:
	for r in map.roads:
		if r.name == "Spielplatzweg":
			return r
	return null


func test_a_car_blinks_before_it_turns_and_stops_after() -> void:
	traffic.enabled = false
	var side := _side_street()
	var c := traffic.send_turning(map.collector, -1, 133.0, -1)  # westbound, into the Spielplatzweg
	assert_eq(c.blink, 0, "far from the corner: no blinking")
	var seen := 0
	var t := 0.0
	while t < 30.0 and c.position.z > 110.0:
		traffic.tick(DT, null)
		t += DT
		if c.blink != 0:
			seen = c.blink
			assert_lt(c.position.x - (side.centre + side.width * 0.5), Car.BLINK_DIST + 1.0, "only near the corner")
	assert_eq(seen, 1, "right, into the side street")
	assert_true(side.contains(c.position), "turned in")
	assert_lt(c.heading.z, -0.9, "heading north")
	assert_eq(c.blink, 0, "and off again")


func test_from_the_other_way_it_blinks_left() -> void:
	traffic.enabled = false
	var c := traffic.send_turning(map.collector, 1, 7.0, -1)  # eastbound, past the Gartenstraße
	var seen := 0
	var t := 0.0
	while t < 30.0 and c.position.z > 110.0:
		traffic.tick(DT, null)
		t += DT
		if c.blink != 0:
			seen = c.blink
	assert_eq(seen, -1)
	assert_true(_side_street().contains(c.position))


func test_distance_to_a_crossing_line() -> void:
	var side := _side_street()
	var c := Car.new()
	add_child_autofree(c)
	c.position = Vector3(80, 0, 122.0)
	c.add_point(Vector3(62, 0, 122.0), 5.0)
	c.add_point(Vector3(62, 0, 110.0), 5.0)
	assert_almost_eq(c.distance_to(side, 118.0), 18.0 + 4.0, 0.01, "along the Schulstraße and round the corner")
	assert_eq(c.distance_to(side, 100.0), INF, "its route ends before that line")
	assert_eq(c.distance_to(map.collector, 50.0), INF, "it never crosses the Schulstraße")
	c.position = Vector3(62, 0, 118.5)
	assert_eq(c.distance_to(side, 118.0), 0.0, "across the line right now")


func test_a_resident_drives_through_the_spielstrasse_at_walking_pace() -> void:
	traffic.enabled = false
	var anlieger := Anlieger.new(map, traffic)
	add_child_autofree(anlieger)
	anlieger.arm(true)
	var r := map.play_street
	var child := anlieger.edge(r.point(r.to - 8.0, r.width * 0.5, TownMap.SIDEWALK_Y))
	var passed := [0]
	anlieger.passed.connect(func(): passed[0] += 1)
	anlieger.tick(DT, child, Anlieger.AFTER[0])
	assert_true(anlieger.coming())
	assert_eq(anlieger.dir, 1, "in at the end away from the child")
	var c := anlieger.car
	var fastest := 0.0
	var top := 0.0
	var t := 0.0
	while t < 60.0 and anlieger.coming():
		traffic.tick(DT, child)
		anlieger.tick(DT, child, Anlieger.AFTER[0])
		t += DT
		if r.contains(c.position, -TownMap.PLAY_RAMP):
			fastest = maxf(fastest, c.speed)
			top = maxf(top, c.position.y)
			assert_lt(absf(r.offset(c.position) - r.lane_offset(1)), 0.2, "on its right")
	assert_eq(anlieger.visits, 1, "through and out again")
	assert_eq(passed[0], 1, "it passed the child at the edge")
	assert_lte(fastest, Car.WALKING_PACE + 0.1, "at walking pace")
	assert_almost_eq(top, TownMap.SIDEWALK_Y, 0.01, "up the ramp onto the paving")
	assert_true(c in traffic.cars, "and drives on with the traffic")
	assert_false(r.contains(c.position, 0.5))
