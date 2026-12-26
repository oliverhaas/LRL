extends GutTest
## The whole game driven by the autopilot, without traffic: careless gets knocked over and taught,
## careful runs every errand, the Hauptstraße always ends badly and the bridge is the way over. The
## Schulstraße only at the zebra (after looking) or at the light on green. Between parked cars,
## looking counts only from their edge. Mats's ball rolls onto the street: never run after it. A car
## backing out of a driveway: wait until it is gone. A car running the red: at green, still look.
## The Radweg in the park: look there too, or a bike race comes; wait while bikes are close. At the
## corner a car blinks and turns in: wait until it is round, or something else comes round instead.
## In the Spielstraße play on the street, but go to the edge when a car comes.

const MainScene := preload("res://src/main.tscn")
const MainScript := preload("res://src/main.gd")
const DT := 1.0 / 60.0

var game: Node


func before_each() -> void:
	game = MainScene.instantiate()
	game.manual = true
	add_child_autofree(game)
	game.traffic.enabled = false
	game.traffic.clear()


func after_each() -> void:
	Engine.time_scale = 1.0


## Ticks until the game reaches state or sec run out; true when it got there.
func _run_until(state: int, sec: float) -> bool:
	var t := 0.0
	while t < sec:
		game.tick(DT)
		t += DT
		if game.state == state:
			return true
	return false


func _place(x: float, z: float, yaw: float) -> void:
	game._respawn(Vector3(x, 0, z), yaw)
	game._go()


## Does the child see any of the punisher, or any one of its crowd?
func _sees_punisher() -> bool:
	for m in game.punisher.vehicle.get_children():
		var box := Town.mesh_aabb(m)
		var corners := PackedVector3Array()
		for i in 8:
			corners.append(box.get_endpoint(i))
		if game.player.sees(corners):
			return true
	return false


func test_walking_straight_over_gets_you_knocked_over_and_taught() -> void:
	game.autopilot = Autopilot.demo("careless", 0)
	assert_true(_run_until(MainScript.State.DOOM, 8.0), "doom when stepping onto the road")
	assert_eq(game._cause.side, "left")
	assert_lt(game.punisher.vehicle.position.z, game.player.position.z, "left of east is north")
	assert_lt(game.player.position.distance_to(game.punisher.vehicle.position), Punisher.NEAR_MAX + 4.0, "close by")
	assert_false(_sees_punisher(), "where the child does not see it")
	assert_true(game.player.controls, "the child keeps walking")
	assert_eq(Engine.time_scale, 1.0, "at full speed")
	assert_true(_run_until(MainScript.State.FLYING, 5.0), "the punisher hits")
	assert_true(_run_until(MainScript.State.LESSON, 10.0), "the lesson comes up")
	assert_true(game.hud.card_visible())
	assert_eq(game.knocks, 1)
	game.confirm()
	assert_eq(game.state, MainScript.State.PLAY)
	assert_false(game.hud.card_visible())
	var p: Vector3 = game.player.position
	assert_almost_eq(p.x, -3.6, 0.4, "back at the kerb it went wrong at")
	assert_almost_eq(p.z, 42.0, 0.5)


func test_stepping_straight_back_off_the_street_it_only_just_misses() -> void:
	_place(-3.4, 42.0, -PI / 2)
	game.autopilot = Autopilot.new([
		{"move": Vector2(0, 0.3), "yaw": -PI / 2, "sec": 0.8},
		{"move": Vector2(0, -1), "yaw": -PI / 2, "sec": 1.5},
	])
	assert_true(_run_until(MainScript.State.DOOM, 3.0), "it comes when the child is back at the kerb")
	assert_false(game.map.road_at(game.player.position) != null and game.player.position.x > -3.0, "off the street")
	assert_true(_run_until(MainScript.State.PLAY, 3.0), "it goes past")
	assert_eq(game.knocks, 0)
	for i in 90:
		game.tick(DT)
	assert_null(game.punisher.vehicle, "and is gone")


func test_left_right_left_gets_you_to_the_bakery() -> void:
	game.autopilot = Autopilot.demo("careful", 0)
	assert_true(_run_until(MainScript.State.PLAY, 3.0))
	assert_true(_run_until(MainScript.State.BRIEF, 30.0), "reaches the bakery door")
	assert_eq(game.mission, 1, "on to the playground")
	assert_eq(game.knocks, 0)


func test_it_comes_from_where_the_child_does_not_look() -> void:
	_place(-3.4, 42.0, 0.0)
	# over the street sideways, looking north (left) all the way, without the looks at the kerb
	game.autopilot = Autopilot.new([{"move": Vector2(1, 0), "yaw": 0.0, "sec": 4.0}])
	assert_true(_run_until(MainScript.State.DOOM, 4.0))
	assert_eq(game._cause.side, "left", "left was not checked")
	assert_eq(game._cause.came, "right", "but the child looks left, so it comes from the right")
	assert_gt(game.punisher.vehicle.position.z, game.player.position.z, "right of east is south")
	assert_false(_sees_punisher(), "behind the child")
	assert_true(_run_until(MainScript.State.FLYING, 3.0), "and gets them in its lane")


func test_looking_left_only_brings_it_from_the_right() -> void:
	game.autopilot = Autopilot.new([
		{"to": Vector3(-3.6, TownMap.SIDEWALK_Y, 42.0)},
		{"yaw": 0.0, "sec": 1.0},
		{"yaw": -PI / 2, "sec": 0.6},
		{"move": Vector2(0, 1), "sec": 10.0},
	])
	assert_true(_run_until(MainScript.State.DOOM, 12.0))
	assert_eq(game._cause.side, "right")
	assert_gt(game.punisher.vehicle.position.z, game.player.position.z, "right of east is south")


func test_the_whole_day_careful_without_a_scratch() -> void:
	for i in game.missions.size():
		game.autopilot = Autopilot.demo("careful", i)
		game.autopilot.check = game._may_cross
		game.autopilot.target = game._chase
		var last: bool = i + 1 == game.missions.size()
		assert_true(_run_until(MainScript.State.PLAY, 3.0), "errand %d starts" % (i + 1))
		assert_true(_run_until(MainScript.State.WIN if last else MainScript.State.BRIEF, 150.0), "errand %d done" % (i + 1))
		assert_eq(game.knocks, 0, "no knocks on errand %d" % (i + 1))
		if game.knocks > 0:
			return
	assert_eq(game.state, MainScript.State.WIN)
	game.confirm()
	assert_eq(game.mission, 0, "and the day starts over")


func test_careless_on_the_side_street_too() -> void:
	game.start_mission(1)
	game.autopilot = Autopilot.demo("careless", 1)
	assert_true(_run_until(MainScript.State.DOOM, 40.0))
	assert_eq(game._cause.road.name, "Ahornweg")


func test_the_hauptstrasse_always_ends_badly() -> void:
	_place(0.0, -50.0, 0.0)
	game.autopilot = Autopilot.demo("straight", 0)
	assert_true(_run_until(MainScript.State.DOOM, 10.0))
	assert_eq(game._cause.kind, "main")
	assert_gt(game.punisher.vehicle.get_child_count(), 4, "a whole crowd comes")
	assert_false(_sees_punisher(), "all of it out of sight")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	assert_gt(game.player.position.z, -55.0, "back on the grass, south of the road")


func test_looking_does_not_help_on_the_hauptstrasse() -> void:
	_place(0.0, -54.0, 0.0)
	game.look._step = 3
	game.look._last_time = game.look._clock
	game.autopilot = Autopilot.demo("straight", 0)
	assert_true(_run_until(MainScript.State.DOOM, 5.0))
	assert_eq(game._cause.kind, "main")


func test_the_bridge_takes_you_over() -> void:
	_place(20.0, -41.0, 0.0)
	game.autopilot = Autopilot.demo("straight", 0)
	var top := 0.0
	var t := 0.0
	while t < 20.0 and game.player.position.z > -84.0:
		game.tick(DT)
		t += DT
		top = maxf(top, game.player.position.y)
		if game.player.on_bridge and game._curb_road != null:
			fail_test("a kerb up on the bridge: %s" % game._curb_road.name)
			return
		assert_eq(game.state, MainScript.State.PLAY)
		if game.state != MainScript.State.PLAY:
			return
	assert_lt(game.player.position.z, -83.0, "down on the square")
	assert_gt(top, TownMap.FootBridge.DECK - 0.1, "up on the deck")
	assert_false(game.player.on_bridge)


func test_the_stairs_only_take_you_up_from_the_foot() -> void:
	_place(16.0, -48.0, -PI / 2)
	game.autopilot = Autopilot.demo("straight", 0)
	for i in 180:
		game.tick(DT)
	assert_false(game.player.on_bridge)
	assert_lt(game.player.position.x, TownMap.FootBridge.X0, "stopped at the side of the stairs")
	assert_lt(game.player.position.y, 0.5)


func test_the_schulstrasse_only_at_a_crossing() -> void:
	_place(10.0, 119.6, PI)
	game.autopilot = Autopilot.demo("straight", 0)
	assert_true(_run_until(MainScript.State.DOOM, 5.0))
	assert_eq(game._cause.kind, "street")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))


func test_off_the_zebra_along_the_road() -> void:
	_place(30.0, 119.6, PI)
	game.autopilot = Autopilot.new(Autopilot.look_steps(PI) + [
		{"to": Vector3(30.0, TownMap.ROAD_Y, 122.5)}, {"move": Vector2(0, 1), "yaw": -PI / 2, "sec": 6.0}])
	assert_true(_run_until(MainScript.State.DOOM, 15.0))
	assert_eq(game._cause.kind, "street")
	assert_gt(game.player.position.x, 31.0, "walked off the stripes")


func test_the_zebra_still_wants_looking() -> void:
	_place(30.0, 119.6, PI)
	game.autopilot = Autopilot.demo("straight", 0)
	assert_true(_run_until(MainScript.State.DOOM, 5.0))
	assert_eq(game._cause.kind, "punish")


func test_red_means_stop() -> void:
	game.traffic.signals._switch(Signals.Light.CARS_GREEN)
	_place(-30.0, 128.4, 0.0)
	game.autopilot = Autopilot.demo("straight", 0)
	assert_true(_run_until(MainScript.State.DOOM, 5.0))
	assert_eq(game._cause.kind, "red")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))


func test_wait_for_green_and_cross() -> void:
	game.traffic.signals._switch(Signals.Light.CARS_GREEN)
	_place(-30.0, 128.4, 0.0)
	var a := Autopilot.new([{"wait": "green", "yaw": 0.0, "sec": 30.0}, {"to": Vector3(-30.0, TownMap.SIDEWALK_Y, 119.6)}])
	a.check = game._may_cross
	game.autopilot = a
	var t := 0.0
	while t < 25.0 and not a.done():
		game.tick(DT)
		t += DT
	assert_eq(game.state, MainScript.State.PLAY, "nothing happened")
	assert_true(a.done(), "over the road")
	assert_lt(game.player.position.z, 120.25)


func test_looking_from_behind_parked_cars_does_not_count() -> void:
	_place(-30.0, 71.4, 0.0)
	game.autopilot = Autopilot.new(Autopilot.look_steps(0.0) + [{"move": Vector2(0, 1), "yaw": 0.0, "sec": 6.0}])
	assert_true(_run_until(MainScript.State.DOOM, 15.0))
	assert_eq(game._cause.kind, "parked")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))


func test_look_from_the_edge_of_the_parked_cars() -> void:
	_place(-30.0, 72.8, 0.0)
	var a := Autopilot.new([{"to": Vector3(-30.0, TownMap.SIDEWALK_Y, 70.6), "near": 0.1}] + Autopilot.look_steps(0.0) +
		[{"to": Vector3(-30.0, TownMap.SIDEWALK_Y, 64.0)}])
	game.autopilot = a
	var t := 0.0
	while t < 25.0 and not a.done():
		game.tick(DT)
		t += DT
	assert_eq(game.state, MainScript.State.PLAY, "nothing happened")
	assert_true(a.done(), "over the Birkenweg")


func test_a_passing_car_misses_the_child_at_the_edge() -> void:
	_place(-30.0, 70.6, PI / 2)
	var birken: Road = game.map.parking[0].road
	game.traffic._spawn_residential(birken, 1, -31.0)
	var car: Car = game.traffic.cars[0]
	car.speed = 8.0
	assert_true(car.overlaps(game.player.position, Player.RADIUS), "it would catch the child's shoulder")
	for i in 10:
		game.tick(DT)
	assert_eq(game.state, MainScript.State.PLAY, "the car passes the child at the edge")
	game.traffic.cars.clear()


func test_mats_kicks_the_ball_over_the_street() -> void:
	game.start_mission(2)
	game.confirm()
	assert_eq(game.ball.state, Ball.State.ROLLING)
	var t := 0.0
	while t < 6.0:
		game.tick(DT)
		t += DT
	assert_eq(game.ball.state, Ball.State.LYING)
	assert_almost_eq(game.ball.position.z, Ball.REST.z, 0.01, "on the far sidewalk")
	assert_eq(game.state, MainScript.State.PLAY, "it did not hit the child at the gate")


func test_running_after_the_ball() -> void:
	game.start_mission(2)
	game.autopilot = Autopilot.demo("careless", 2)
	assert_true(_run_until(MainScript.State.DOOM, 20.0))
	assert_eq(game._cause.kind, "ball")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	assert_eq(game.ball.state, Ball.State.LYING, "the ball still waits across the street")


func test_wait_while_the_car_backs_out() -> void:
	game.start_mission(6)
	game.autopilot = Autopilot.demo("careful", 6)
	game.autopilot.check = game._may_cross
	assert_true(_run_until(MainScript.State.PLAY, 3.0))
	var backed := false
	var t := 0.0
	while t < 60.0 and game.state == MainScript.State.PLAY:
		game.tick(DT)
		t += DT
		backed = backed or game.ausparker.state == Ausparker.State.BACKING
	assert_true(backed, "the car backed out while the child waited")
	assert_eq(game.state, MainScript.State.BRIEF, "at Paul's door")
	assert_eq(game.knocks, 0)
	assert_eq(game.ausparker.state, Ausparker.State.GONE)
	assert_eq(game.traffic.cars.size(), 1, "it drives off with the traffic")


func test_walking_behind_the_car_backing_out() -> void:
	game.start_mission(6)
	game.confirm()
	_place(-4.3, 74.0, PI)
	game.autopilot = Autopilot.demo("straight", 0)
	assert_true(_run_until(MainScript.State.DOOM, 10.0))
	assert_eq(game._cause.kind, "ausparken")
	assert_null(game.ausparker.car, "the car went up in a puff")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	assert_almost_eq(game.player.position.z, 84.4, 0.3, "back on the sidewalk before the driveway")
	game.tick(DT)
	assert_eq(game.ausparker.state, Ausparker.State.LIGHTS, "and out it comes again")


func test_at_green_wait_for_the_car_that_does_not_stop() -> void:
	game.start_mission(10)
	game.autopilot = Autopilot.demo("careful", 10)
	game.autopilot.check = game._may_cross
	assert_true(_run_until(MainScript.State.PLAY, 3.0))
	var came := false
	var gone := false
	var t := 0.0
	while t < 60.0 and game.state == MainScript.State.PLAY:
		game.tick(DT)
		t += DT
		came = came or game.raser.coming()
		gone = gone or game.raser.state == Raser.State.GONE
	assert_true(came, "a car ran the red")
	assert_true(gone, "and was through before the child went")
	assert_eq(game.state, MainScript.State.BRIEF, "at school")
	assert_eq(game.knocks, 0)


func test_going_at_green_without_looking() -> void:
	game.start_mission(10)
	game.autopilot = Autopilot.demo("hasty", 10)
	game.autopilot.check = game._may_cross
	assert_true(_run_until(MainScript.State.DOOM, 40.0))
	assert_eq(game._cause.kind, "raser")
	assert_true(game.traffic.signals.walk_ok(), "it was green")
	assert_null(game.raser.car, "the car went up in a puff")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	assert_almost_eq(game.player.position.z, 119.6, 0.3, "back at the kerb")
	assert_eq(game.raser.state, Raser.State.IDLE, "and it will come again")


func test_the_light_waits_until_the_lane_is_clear() -> void:
	game.start_mission(10)
	game.confirm()
	var blocker: Car = game.traffic.send("sedan", game.map.collector, -1, 10.0, 0.0)
	blocker.speed = 0.0
	blocker.halted = true
	_place(-30.0, 119.6, PI)
	for i in int(12.0 / DT):
		game.tick(DT)
	assert_eq(game.traffic.signals.light, Signals.Light.CARS_GREEN, "a car stands in its lane")
	game.traffic.puff_away(blocker)
	var t := 0.0
	while t < 5.0 and game.traffic.signals.light == Signals.Light.CARS_GREEN:
		game.tick(DT)
		t += DT
	assert_eq(game.traffic.signals.light, Signals.Light.CARS_AMBER)
	game.tick(DT)
	assert_true(game.raser.coming(), "and off it goes")


func test_onto_the_radweg_without_looking_brings_a_bike_race() -> void:
	game.start_mission(11)
	game.autopilot = Autopilot.demo("careless", 11)
	assert_true(_run_until(MainScript.State.DOOM, 60.0))
	assert_eq(game._cause.kind, "radweg")
	assert_eq(game._cause.entry.id, "radrennen")
	assert_true(game._cause.road.is_bike())
	var race: Node3D = game.punisher.vehicle
	assert_eq(race.get_child_count(), Punisher.RADWEG[0].count, "the whole field")
	assert_almost_eq(race.position.y, TownMap.BIKE_Y, 0.001, "rides on the Radweg")
	assert_false(_sees_punisher(), "all of it out of sight")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	assert_almost_eq(game.player.position.x, TownMap.GATE_X, 0.3, "back at the Radweg")
	assert_almost_eq(game.player.position.z, 163.4, 0.5)


func test_a_careful_child_waits_for_the_bike_and_feeds_the_ducks() -> void:
	game.start_mission(11)
	game.autopilot = Autopilot.demo("careful", 11)
	game.autopilot.check = game._may_cross
	var t := 0.0
	while t < 60.0 and game.player.position.z < 163.5:
		game.tick(DT)
		t += DT
	var b: Car = game.traffic._spawn_bike(1, TownMap.GATE_X - 12.0)
	var passed_first := false
	while t < 90.0 and game.state == MainScript.State.PLAY:
		game.tick(DT)
		t += DT
		if game.map.radweg.contains(game.player.position) and not passed_first:
			passed_first = not is_instance_valid(b) or b.position.x > TownMap.GATE_X
			assert_true(passed_first, "the bike went by before the child stepped on")
	assert_eq(game.knocks, 0)
	assert_eq(game.mission, 12, "on to the way home")
	assert_ne(game.town.ducks.fed_at, Vector2.INF, "the ducks come for the bread")


func test_a_careful_child_waits_for_the_blinking_car() -> void:
	game.start_mission(7)
	game.autopilot = Autopilot.demo("careful", 7)
	game.autopilot.check = game._may_cross
	assert_true(_run_until(MainScript.State.PLAY, 3.0))
	var blinked := 0
	var passed := [0]
	game.abbieger.passed.connect(func(): passed[0] += 1)
	var t := 0.0
	while t < 120.0 and game.state == MainScript.State.PLAY:
		game.tick(DT)
		t += DT
		if game.abbieger.coming() and game.abbieger.car.blink != 0:
			blinked |= 1 << (game.abbieger.dir + 1)
		if game.abbieger.side and game.abbieger.side.contains(game.player.position):
			assert_false(game.abbieger.coming(), "never on the side street while it comes")
	assert_eq(blinked, 0b101, "it came blinking both ways: from the east, then from the west")
	assert_eq(passed[0], 2, "and turned in before the child went, both times")
	if game.knocks > 0:
		var cc: Dictionary = game._cause.duplicate()
		cc.erase("road")
		printerr("DIAG cause=", cc, " t=", t, " pos=", game.player.position, " yaw=", game.player.yaw)
	assert_eq(game.knocks, 0)
	assert_eq(game.mission, 8, "back at Paul's: on to the ice cream")


func test_going_while_the_car_blinks() -> void:
	game.start_mission(7)
	game.autopilot = Autopilot.demo("impatient", 7)
	game.autopilot.check = game._may_cross
	assert_true(_run_until(MainScript.State.DOOM, 60.0))
	assert_eq(game._cause.kind, "abbieger")
	assert_eq(game._cause.road.name, "Spielplatzweg")
	assert_null(game.abbieger.car, "the car went up in a puff")
	assert_false(_sees_punisher(), "where the child does not see it")
	assert_true(_run_until(MainScript.State.FLYING, 10.0), "round the corner, or from behind, into the child")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	assert_almost_eq(game.player.position.x, 56.4, 0.5, "back at the corner")
	game.tick(DT)
	assert_eq(game.abbieger.state, Abbieger.State.COMING, "and here comes the next one")


func test_bubbles_in_the_spielstrasse_and_to_the_edge_for_the_cars() -> void:
	game.start_mission(3)
	game.autopilot = Autopilot.demo("careful", 3)
	game.autopilot.check = game._may_cross
	game.autopilot.target = game._chase
	assert_true(_run_until(MainScript.State.PLAY, 3.0))
	var passed := [0]
	game.anlieger.passed.connect(func(): passed[0] += 1)
	var caught := 0
	var t := 0.0
	while t < 150.0 and game.state == MainScript.State.PLAY:
		game.tick(DT)
		t += DT
		caught = maxi(caught, game.caught)
	assert_eq(passed[0], 2, "two cars came through, and the child let them pass")
	assert_gte(caught, 8, "enough bubbles")
	assert_eq(game.knocks, 0)
	assert_eq(game.mission, 4, "back at the playground: on to the sweets")


func test_staying_on_the_spielstrasse_while_a_car_comes() -> void:
	game.start_mission(3)
	game.confirm()
	var r: Road = game.map.play_street
	_place(r.point(0, r.lane_offset(1)).x, r.to - 8.0, 0.0)
	game.caught = Anlieger.AFTER[0]
	assert_true(_run_until(MainScript.State.DOOM, 40.0))
	assert_eq(game._cause.kind, "spielstrasse")
	assert_true(game._cause.entry.id in ["dampfwalze", "schnecke"])
	assert_null(game.anlieger.car, "the car went up in a puff")
	assert_false(_sees_punisher(), "where the child does not see it")
	assert_true(_run_until(MainScript.State.FLYING, 15.0), "and rolls into the child")
	assert_true(_run_until(MainScript.State.LESSON, 15.0))
	game.confirm()
	var p: Vector3 = game.player.position
	assert_false(r.contains(p), "back at the edge")
	assert_true(game.anlieger.in_street(p))
	game.tick(DT)
	assert_true(game.anlieger.coming(), "and here comes the next one")
