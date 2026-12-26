class_name Controls
## Input actions, set up in code so keyboard, mouse and gamepad stay in one place.


static func setup() -> void:
	_keys("move_forward", [KEY_W, KEY_UP])
	_keys("move_back", [KEY_S, KEY_DOWN])
	_keys("move_left", [KEY_A])
	_keys("move_right", [KEY_D])
	_keys("turn_left", [KEY_LEFT, KEY_Q])
	_keys("turn_right", [KEY_RIGHT, KEY_E])
	_keys("run", [KEY_SHIFT])
	_keys("confirm", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	_keys("pause", [KEY_ESCAPE, KEY_P])
	_keys("mute", [KEY_M])
	_keys("fullscreen", [KEY_F11])
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_buttons("run", [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER])
	_buttons("confirm", [JOY_BUTTON_A])
	_buttons("pause", [JOY_BUTTON_START])
	# Godot's own menu actions know the D-pad and the stick, but not A and B
	_buttons("ui_accept", [JOY_BUTTON_A])
	_buttons("ui_cancel", [JOY_BUTTON_B])


static func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)


static func _keys(action: String, keys: Array) -> void:
	_ensure(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


static func _axis(action: String, axis: JoyAxis, dir: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = dir
	InputMap.action_add_event(action, ev)


static func _buttons(action: String, buttons: Array) -> void:
	_ensure(action)
	for b in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		InputMap.action_add_event(action, ev)
