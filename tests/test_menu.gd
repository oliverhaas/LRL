extends GutTest
## The pause menu stops the game and starts it again, by gamepad and by keyboard. The graphics levels
## reach the town, and "Automatisch" goes down while the game stutters.

const MainScene := preload("res://src/main.tscn")

var game: Node


func before_each() -> void:
	Settings._file = null
	game = MainScene.instantiate()
	game.manual = true
	add_child_autofree(game)


func after_each() -> void:
	get_tree().paused = false
	Settings._file = null


func _press(event: InputEvent) -> void:
	for down in [true, false]:
		event.pressed = down
		Input.parse_input_event(event.duplicate())
		Input.flush_buffered_events()
		await get_tree().process_frame


func _button(b: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	await _press(e)


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	await _press(e)


func test_start_pauses_and_a_goes_on() -> void:
	await _button(JOY_BUTTON_START)
	assert_true(game.menu.is_open())
	assert_true(get_tree().paused)
	await _button(JOY_BUTTON_A)
	assert_false(game.menu.is_open(), "the first line is Weiter spielen")
	assert_false(get_tree().paused)
	assert_eq(game.state, game.State.BRIEF, "the A of the menu does not answer the card")


func test_ways_out_of_the_menu() -> void:
	for out: Callable in [_key.bind(KEY_ESCAPE), _key.bind(KEY_P), _button.bind(JOY_BUTTON_START), _button.bind(JOY_BUTTON_B)]:
		await _key(KEY_ESCAPE)
		assert_true(get_tree().paused)
		await out.call()
		assert_false(get_tree().paused)


func test_graphics_by_gamepad() -> void:
	assert_eq(game.graphics.choice, "high", "headless runs stay on high")
	await _button(JOY_BUTTON_START)
	await _button(JOY_BUTTON_DPAD_DOWN)
	await _button(JOY_BUTTON_DPAD_LEFT)
	assert_eq(game.graphics.choice, "medium")
	await _button(JOY_BUTTON_DPAD_RIGHT)
	await _button(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(game.graphics.choice, "auto", "after the last comes the first")


func test_levels_reach_the_town() -> void:
	var grass: Node = game.town.find_children("*", "Grass", true, false)[0]
	var tufts: MultiMesh = grass.get_child(0).multimesh
	var sun: DirectionalLight3D = game.find_children("*", "DirectionalLight3D", true, false)[0]
	game.graphics.choose("low")
	assert_eq(tufts.visible_instance_count, int(Grass.TUFTS * 0.25))
	assert_almost_eq(sun.directional_shadow_max_distance, 60.0, 0.01)
	game.graphics.choose("high")
	assert_eq(tufts.visible_instance_count, Grass.TUFTS)
	assert_almost_eq(sun.directional_shadow_max_distance, 150.0, 0.01)


## At every level a plant is drawn at every distance, and only once.
func test_plants_have_no_gap() -> void:
	var plants: Node = game.town.find_children("*", "Foliage", true, false)[0]
	for level in Graphics.ORDER:
		game.graphics.choose(level)
		var ends := {}
		var begins := {}
		for m: GeometryInstance3D in plants.get_children():
			if m.has_meta("far"):
				if m.visibility_range_end > 0.0:
					ends[m.visibility_range_end] = true
				else:
					begins[m.visibility_range_begin] = true
		assert_eq(ends.size(), 2)
		for e in ends:
			assert_true(begins.has(e), "%s: the simple plants begin at %s" % [level, e])


func _frames(g: Graphics, fps: float, sec: float) -> void:
	for i in int(fps * sec):
		g.watch(1.0 / fps, 60.0)


func test_auto_goes_down_while_it_stutters() -> void:
	var g: Graphics = game.graphics
	g.choice = "auto"
	g._apply("high")
	_frames(g, 60.0, 30.0)
	assert_eq(g.level, "high")
	_frames(g, 45.0, 4.5)
	assert_eq(g.level, "medium")
	_frames(g, 45.0, 3.0)
	assert_eq(g.level, "medium", "it settles first")
	_frames(g, 60.0, 30.0)
	assert_eq(g.level, "medium")
	_frames(g, 45.0, 9.0)
	assert_eq(g.level, "low")


func test_auto_jumps_when_far_too_slow() -> void:
	var g: Graphics = game.graphics
	g.choice = "auto"
	g._apply("high")
	_frames(g, 15.0, 9.0)
	assert_eq(g.level, "low")


func test_a_hitch_is_no_slow_card() -> void:
	var g: Graphics = game.graphics
	g.choice = "auto"
	g._apply("high")
	for i in 20:
		_frames(g, 60.0, 1.0)
		g.watch(0.3, 60.0)
	assert_eq(g.level, "high")


func test_first_level() -> void:
	assert_eq(Graphics.first_level(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU), "high")
	assert_eq(Graphics.first_level(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU), "low")
