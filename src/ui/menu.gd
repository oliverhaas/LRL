class_name Menu
extends CanvasLayer
## The pause menu: Esc, P or Start stops the game. Works with mouse, keyboard and gamepad (up and down
## choose, left and right change a value, B or Esc goes back). It also takes M and F11, which work all
## the time.

const Fonts := preload("res://src/ui/fonts.gd")
const KEYS := [["Laufen", "W A S D", "linker Stick"], ["Umsehen", "Maus oder Q / E", "rechter Stick"],
	["Rennen", "Umschalt", "L oder R"], ["Weiter", "Enter", "A"]]

var graphics: Graphics
var sfx: Sfx
var _shade: ColorRect
var _rows := {}
var _values := {}
var _captured := false  ## the mouse was caught when the menu opened


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_shade.visible = false
	graphics.changed.connect(_refresh)


func is_open() -> bool:
	return _shade.visible


func open() -> void:
	if is_open():
		return
	_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_shade.visible = true
	_refresh()
	_rows.resume.grab_focus()


func close() -> void:
	if not is_open():
		return
	_shade.visible = false
	get_tree().paused = false
	if _captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if is_open():
			close()
		else:
			open()
	elif event.is_action_pressed("ui_cancel") and is_open():
		close()
	elif event.is_action_pressed("mute"):
		_toggle_sound()
	elif event.is_action_pressed("fullscreen"):
		_toggle_fullscreen()
	else:
		return
	get_viewport().set_input_as_handled()


func _toggle_sound() -> void:
	sfx.set_muted(not sfx.is_muted())
	Settings.store("muted", sfx.is_muted())
	_refresh()


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


static func set_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if not on:
		# the usual window does not fit on a small screen
		var room := DisplayServer.screen_get_usable_rect()
		var size := DisplayServer.window_get_size()
		if size.x >= room.size.x or size.y >= room.size.y:
			size = Vector2i(Vector2(16, 9) * minf(room.size.x / 16.0, room.size.y / 9.0) * 0.85)
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(room.position + (room.size - size) / 2)


func _toggle_fullscreen() -> void:
	var on := not is_fullscreen()
	set_fullscreen(on)
	Settings.store("fullscreen", on)
	_refresh()


func _change_graphics(by: int) -> void:
	var all := Graphics.NAMES.keys()
	graphics.choose(all[posmod(all.find(graphics.choice) + by, all.size())])


func _refresh() -> void:
	_values.graphics.text = "‹  %s  ›" % graphics.label()
	_values.sound.text = "‹  %s  ›" % ("Aus" if sfx.is_muted() else "An")
	_values.fullscreen.text = "‹  %s  ›" % ("An" if is_fullscreen() else "Aus")


func _build() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0.1, 0.09, 0.18, 0.55)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(Hud.PAPER, Hud.INK, 28, 5, 34))
	panel.custom_minimum_size = Vector2(680, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := Hud.label("Pause", 56, Hud.PINK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_row(v, "resume", "Weiter spielen", close)
	_row(v, "graphics", "Grafik", _change_graphics.bind(1), _change_graphics)
	_row(v, "sound", "Ton", _toggle_sound, func(_by): _toggle_sound())
	_row(v, "fullscreen", "Vollbild", _toggle_fullscreen, func(_by): _toggle_fullscreen())
	_row(v, "quit", "Spiel beenden", func(): get_tree().quit())
	# from the last row down to the first, and back
	_rows.resume.focus_neighbor_top = _rows.resume.get_path_to(_rows.quit)
	_rows.quit.focus_neighbor_bottom = _rows.quit.get_path_to(_rows.resume)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	v.add_child(gap)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 0)
	for line in [["", "Tastatur", "Gamepad"]] + KEYS:
		for i in 3:
			grid.add_child(Hud.label(line[i], 22, Hud.INK if i == 0 or line[0] == "" else Color(0.38, 0.37, 0.48), i == 0 or line[0] == ""))
	v.add_child(grid)


## A line of the menu. press: Enter, A or a click; turn: left and right, for lines with a value.
func _row(into: Control, key: String, text: String, press: Callable, turn := Callable()) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if turn.is_valid() else HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y = 62
	b.add_theme_font_override("font", Fonts.bold())
	b.add_theme_font_size_override("font_size", 30)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Hud.INK)
	var plain := Hud.panel_style(Color(1, 1, 1), Color(0.82, 0.81, 0.86), 16, 3)
	plain.shadow_size = 0
	plain.content_margin_left = 22
	var chosen := Hud.panel_style(Color(1.0, 0.93, 0.55), Hud.PINK, 16, 4)
	chosen.shadow_size = 0
	chosen.content_margin_left = 22
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, plain)
	b.add_theme_stylebox_override("focus", chosen)
	b.pressed.connect(press)
	b.mouse_entered.connect(b.grab_focus)
	if turn.is_valid():
		var value := Hud.label("", 30, Hud.INK, false)
		value.set_anchors_preset(Control.PRESET_FULL_RECT)
		value.offset_right = -22
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(value)
		_values[key] = value
		b.gui_input.connect(func(e: InputEvent) -> void:
			for side in ["ui_left", "ui_right"]:
				if e.is_action_pressed(side):
					b.accept_event()
					# a stick sends many events on its way to the side
					if not e is InputEventJoypadMotion or Input.is_action_just_pressed(side):
						turn.call(-1 if side == "ui_left" else 1))
	into.add_child(b)
	_rows[key] = b
