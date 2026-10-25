extends GutTest
## The whole game driven by the autopilot, without traffic: careless gets knocked over and taught,
## careful gets to the candy shop.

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


func test_walking_straight_over_gets_you_knocked_over_and_taught() -> void:
	game.autopilot = Autopilot.careless()
	assert_true(_run_until(MainScript.State.DOOM, 5.0), "doom when stepping onto the road")
	assert_true(_run_until(MainScript.State.FLYING, 5.0), "the punisher hits")
	assert_true(_run_until(MainScript.State.LESSON, 10.0), "the lesson comes up")
	assert_true(game.hud.card_visible())
	assert_eq(game.knocks, 1)
	assert_eq(game._cause.side, "left")
	game.confirm()
	assert_eq(game.state, MainScript.State.PLAY)
	assert_false(game.hud.card_visible())


func test_left_right_left_gets_you_to_the_candy_shop() -> void:
	game.autopilot = Autopilot.careful()
	assert_true(_run_until(MainScript.State.WIN, 30.0), "reaches the shop door")
	assert_eq(game.knocks, 0)


func test_looking_left_only_brings_it_from_the_right() -> void:
	game.autopilot = Autopilot.new([
		{"move": Vector2(0, 1), "until_z": Street.CURB + 0.7},
		{"yaw": PI / 2, "sec": 1.0},
		{"yaw": 0.0, "sec": 0.6},
		{"move": Vector2(0, 1), "sec": 10.0},
	])
	assert_true(_run_until(MainScript.State.DOOM, 10.0))
	assert_eq(game._cause.side, "right")
	assert_gt(game.punisher.vehicle.position.x, game.player.position.x, "it appears to the east")
