extends GutTest
## Cars stay on the streets, don't drive into each other, and brake for a child on the road.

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
