extends GutTest
## The town as data: which street a point is on, kerbs, where a walker may go, the bridge.

var map: TownMap


func before_all() -> void:
	map = TownMap.new()


func test_streets_and_sidewalks() -> void:
	assert_eq(map.road_at(Vector3(0, 0, 42)).name, "Gartenstraße")
	assert_eq(map.road_at(Vector3(30, 0, 16)).name, "Ahornweg")
	assert_true(map.road_at(Vector3(0, 0, -62)).is_main())
	assert_null(map.road_at(Vector3(-4.5, 0, 42)), "sidewalk")
	assert_almost_eq(map.ground_height(Vector3(-4.5, 0, 42)), TownMap.SIDEWALK_Y, 0.001)
	assert_almost_eq(map.ground_height(Vector3(0, 0, 42)), TownMap.ROAD_Y, 0.001)


func test_kerb_points_into_the_street() -> void:
	var c := map.curb(Vector3(-3.6, 0, 42))
	assert_eq(c.road.name, "Gartenstraße")
	assert_almost_eq(c.across.x, 1.0, 0.001)
	assert_almost_eq(c.dist, 0.6, 0.001)


func test_houses_and_hedges_block_the_way() -> void:
	var r: Array = map.walk(Vector3(-10, 0, 42), 0.3, false)
	assert_gt((r[0] as Vector3).x, -5.6, "pushed out of the lot onto the sidewalk")
	assert_false(map.is_free(Vector3(10, 0, -41.9)), "hedge")
	assert_true(map.is_free(Vector3(20, 0, -41.9)), "gap in the hedge at the bridge")


func test_every_errand_door_and_route_point_is_walkable() -> void:
	for key in map.spots:
		assert_true(map.is_free(map.spots[key].door), key)
	for route in Autopilot.ROUTES:
		for node in route:
			if node.has("to"):
				assert_true(map.is_free(node.to) or map.bridge.at_foot(node.to), str(node.to))


func test_up_the_bridge_and_down_again() -> void:
	var p := Vector3(20, 0, -42.5)
	var on := false
	var top := 0.0
	while p.z > -84.0:
		p.z -= 0.1
		var r: Array = map.walk(p, 0.3, on)
		p = r[0]
		on = r[1]
		top = maxf(top, map.walk_height(p, on))
	assert_false(on)
	assert_almost_eq(top, TownMap.FootBridge.DECK, 0.01)


func test_junctions_and_entries() -> void:
	assert_eq(map.junctions.size(), 11,
		"eight in the grid (the Spielplatzweg starts at the Ahornweg), three where side streets meet the Schulstraße")
	for e in map.entries():
		assert_false(TownMap.BOUNDS.has_point(Vector2((e.road as Road).point(e.s, 0).x, (e.road as Road).point(e.s, 0).z)),
			"cars come in outside the walkable area")


func test_the_schulstrasse_and_its_crossings() -> void:
	assert_true(map.road_at(Vector3(10, 0, TownMap.SCHUL_Z)).is_collector())
	assert_eq(map.crossing_at(Vector3(30, 0, TownMap.SCHUL_Z)).get("kind"), "zebra")
	assert_eq(map.crossing_at(Vector3(-30, 0, TownMap.SCHUL_Z + 2.0)).get("kind"), "ampel")
	assert_true(map.crossing_at(Vector3(10, 0, TownMap.SCHUL_Z)).is_empty(), "between the crossings")
	assert_true(map.crossing_at(Vector3(30, 0, 119.6)).is_empty(), "the kerb is not the crossing")
	assert_eq(map.crossing_at(Vector3(30, 0, 119.6), TownMap.CURB_ZONE).get("kind"), "zebra", "waiting at it")
	for key in ["eisdiele", "schule"]:
		assert_gt(map.spots[key].door.z, TownMap.SCHUL_Z, key + " is across the Schulstraße")
	assert_lt(map.spots.oma.door.z, TownMap.SCHUL_Z, "Oma lives on this side")
	for e in map.entries():
		assert_false((e.road as Road).is_collector(), "Schulstraße cars come in at its own ends")


func test_parked_cars_on_the_birkenweg() -> void:
	assert_gt(map.parked.size(), 8)
	var birken: float = TownMap.STREETS_X[2][1]
	for c in map.parked:
		var p: Vector3 = c.pos
		assert_gte(p.z - birken - TownMap.PARK_W * 0.5, TownMap.PARK_IN + 1.79, "clear of the moving lane")
		for j in map.junctions:
			assert_false((j.box as Rect2).grow(4.0).has_point(Vector2(p.x, p.z)), "not at a junction")
	# the gap in front of the mailbox
	var gap_w := INF
	for c in map.parked:
		gap_w = minf(gap_w, absf(c.pos.x + 30.0) - c.length * 0.5)
	assert_gte(gap_w * 2.0, 1.6, "a gap wide enough to step into")
	assert_true(map.is_free(Vector3(-30, 0, 72.7)), "behind the gap")
	assert_true(map.sight_blocked(Vector3(-30, 0, 71.4)), "the cars hide the street")
	assert_true(map.peeking(Vector3(-30, 0, 70.6)), "out at the edge")
	assert_false(map.sight_blocked(Vector3(-30, 0, 70.6)))
	assert_false(map.sight_blocked(Vector3(-4.3, 0, 71.4)), "no cars at the corner")


func test_the_ball_comes_to_rest_on_the_far_sidewalk() -> void:
	assert_true(map.is_free(Ball.REST))
	assert_null(map.road_at(Ball.REST), "off the street")
	assert_eq(map.road_at(Ball.REST + Vector3(0, 0, -3)).name, "Ahornweg", "across the Ahornweg")


func test_pauls_driveway_opens_onto_the_gartenstrasse() -> void:
	var at: Vector3 = TownMap.DRIVEWAY.at
	assert_eq(map.road_at(at - (TownMap.DRIVEWAY.in as Vector3) * 4.0).name, "Gartenstraße")
	assert_true(map.in_driveway_mouth(Vector3(-4.3, 0, 89.0)), "the sidewalk in front of it")
	assert_false(map.in_driveway_mouth(Vector3(-4.3, 0, 85.0)), "further along the sidewalk")
	assert_false(map.in_driveway_mouth(Vector3(-1.5, 0, 89.0)), "the street")
	assert_true(map.is_free(map.spots.paul.door))


func test_the_park_behind_the_school() -> void:
	var r := map.road_at(Vector3(TownMap.GATE_X, 0, TownMap.RADWEG_Z))
	assert_not_null(r)
	assert_true(r.is_bike(), "the Radweg")
	assert_almost_eq(map.ground_height(Vector3(TownMap.GATE_X, 0, TownMap.RADWEG_Z)), TownMap.SIDEWALK_Y, 0.001,
		"level with the paths")
	assert_eq(map.curb(Vector3(TownMap.GATE_X, 0, 164.0)).road, r, "its edge is a kerb to look from")
	assert_true(map.is_free(Vector3(TownMap.GATE_X, 0, 140.0)), "the footpath between the houses")
	assert_false(map.is_free(Vector3(TownMap.GATE_X - 4.0, 0, 140.0)), "the gardens beside it")
	assert_false(map.is_free(Vector3(TownMap.POND.x + 3.0, 0, TownMap.POND.y)), "not into the pond")
	assert_true(map.is_free(Vector3(TownMap.POND.x + TownMap.POND.z + 1.0, 0, TownMap.POND.y)), "round it")
	assert_true(map.junctions.all(func(j): return not (j.box as Rect2).intersects(r.rect())),
		"no junction on the Radweg")


func test_the_spielstrasse_is_level_with_its_sides_and_has_no_kerb() -> void:
	var r := map.play_street
	assert_true(r.is_play())
	assert_eq(map.roads[map.roads.size() - 2], r, "just before the Radweg")
	var mid := (r.from + r.to) * 0.5
	assert_eq(map.road_at(r.point(mid, 0.0)), r)
	assert_almost_eq(map.ground_height(r.point(mid, 0.0)), TownMap.SIDEWALK_Y, 0.001, "level with the paving")
	assert_almost_eq(map.ground_height(r.point(r.from + TownMap.PLAY_RAMP * 0.5, 0.0)),
		(TownMap.ROAD_Y + TownMap.SIDEWALK_Y) * 0.5, 0.001, "halfway up the ramp from the Lindenstraße")
	assert_true(map.curb(r.point(mid, r.width * 0.5 + 0.5)).is_empty(), "no kerb to look from")
	assert_true(map.junctions.all(func(j): return j.x_road != r and j.z_road != r), "no junction")
	for t in map.tubs:
		assert_false(r.contains(t), "the tubs stand beside the carriageway")
	assert_true(map.is_free(map.emma), "Emma's spot")
