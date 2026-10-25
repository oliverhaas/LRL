extends Node3D
## Game flow. Walk to the curb, look left, right, left, cross to the candy shop. Step onto the road
## without looking and something absurd appears out of thin air and runs you over; walk in front of
## a car that can't stop and that car gets you. Either way a card explains what went wrong.

enum State { PLAY, DOOM, FLYING, LESSON, WIN }

const SLOWMO := 0.45
const CARD_DELAY := 1.4

var state := State.PLAY
var street: Street
var player: Player
var traffic: Traffic
var punisher: Punisher
var knockout: Knockout
var hud: Hud
var sfx: Sfx
var look := LookCheck.new()
var autopilot: Autopilot
var knocks := 0
## Tests call tick() themselves.
var manual := false

var _home := 1.0  ## +1 on the south sidewalk, -1 on the north one
var _was_on_road := false
var _cause := {}
var _landed := false
var _card_timer := 0.0


func _ready() -> void:
	Controls.setup()
	add_child(preload("res://src/world/sky.gd").new())
	street = Street.new()
	add_child(street)
	add_child(preload("res://src/world/pedestrians.gd").new())
	traffic = Traffic.new()
	traffic.enabled = Args.value("traffic", "1") != "0"
	add_child(traffic)
	punisher = Punisher.new()
	add_child(punisher)
	punisher.hit.connect(_on_punisher_hit)
	knockout = Knockout.new()
	add_child(knockout)
	knockout.landed.connect(_on_landed)
	player = Player.new()
	add_child(player)
	player.obstacles = street.obstacles
	player.stepped.connect(func(): sfx.play("step", -14.0, randf_range(0.85, 1.15)))
	hud = Hud.new()
	add_child(hud)
	sfx = Sfx.new()
	add_child(sfx)
	look.look_counted.connect(func(step: int, _side: String): sfx.play("tick_%d" % step, -4.0))
	add_child(preload("res://src/util/shots.gd").new())
	restart()
	traffic.prefill()
	if autopilot == null and DisplayServer.get_name() != "headless":
		hud.hint("Klick ins Bild, dann guckst du mit der Maus", 6.0)


func restart() -> void:
	Engine.time_scale = 1.0
	knockout.clear()
	punisher.clear()
	traffic.halted = false
	player.place(Street.START, 0.0)
	player.controls = true
	player.force_look_at(null)
	player.camera.current = true
	look.reset()
	_home = 1.0
	_was_on_road = false
	_landed = false
	hud.hide_card()
	hud.show_play(true)
	state = State.PLAY
	match Args.value("demo"):
		"careless":
			autopilot = Autopilot.careless()
		"careful":
			autopilot = Autopilot.careful()
		"glance":
			autopilot = Autopilot.glance()


func _physics_process(dt: float) -> void:
	if not manual:
		tick(dt)
		if Input.is_action_just_pressed("confirm"):
			confirm()


func tick(dt: float) -> void:
	if autopilot and state == State.PLAY:
		autopilot.tick(player, dt)
	player.tick(dt)
	traffic.tick(dt, player.position if state == State.PLAY or state == State.DOOM else null)
	punisher.tick(dt)
	knockout.tick(dt)
	match state:
		State.PLAY:
			_play(dt)
		State.FLYING:
			if _landed:
				_card_timer -= dt
				if _card_timer <= 0.0:
					_lesson()


func confirm() -> void:
	if state == State.LESSON:
		restart()
	elif state == State.WIN:
		knocks = 0
		restart()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and state == State.PLAY and autopilot == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("mute"):
		sfx.set_muted(not sfx.is_muted())
	elif event.is_action_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _play(dt: float) -> void:
	var p := player.position
	var on_road := Street.is_on_road(p)
	if not on_road:
		_home = signf(p.z)
	var across := Vector3(0, 0, -_home)
	var at_curb := Street.is_at_curb(p)
	look.update(player.look_dir(), across, at_curb, dt)
	var turned := LookCheck.side_of(player.look_dir(), across) if at_curb else ""
	hud.show_curb(at_curb, look.progress(), look.is_safe(), turned)
	if on_road and not _was_on_road and not look.is_safe():
		_was_on_road = true
		_doom(look.missing_side(), look.progress(), across)
		return
	if not on_road and _was_on_road:
		look.reset()
	_was_on_road = on_road
	var car := traffic.car_hitting(p, Player.RADIUS)
	if car:
		_car_hit(car)
		return
	if Vector2(p.x - Street.SHOP_DOOR.x, p.z - Street.SHOP_DOOR.z).length() < 1.0:
		_win()


## Stepped onto the road without looking: summon something from the side that wasn't checked.
func _doom(side: String, step: int, across: Vector3) -> void:
	state = State.DOOM
	player.controls = false
	var left := across.rotated(Vector3.UP, PI / 2)
	var side_dir := left if side == "left" else -left
	var e := _entry_for_demo()
	if e.is_empty():
		e = punisher.pick()
	var v := punisher.spawn(e, player.position, side_dir)
	traffic.make_way(player.position)
	punisher.target = player
	player.force_look_at(v)
	Engine.time_scale = SLOWMO
	sfx.play("poof")
	sfx.horn(e.horn)
	hud.show_play(false)
	_cause = {"kind": "punish", "side": side, "step": step, "entry": e, "side_dir": side_dir}


func _entry_for_demo() -> Dictionary:
	var want := Args.value("punish")
	for e in Punisher.CATALOG:
		if e.id == want:
			return e
	return {}


func _on_punisher_hit(_vehicle: Node3D, e: Dictionary) -> void:
	var side_dir: Vector3 = _cause.side_dir
	_knock(-side_dir, e.speed, side_dir, "links" if _cause.side == "left" else "rechts")


func _car_hit(car: Car) -> void:
	car.hit_someone = true
	traffic.halted = true
	sfx.play("screech", -4.0)
	_cause = {"kind": "car"}
	_knock(Vector3(car.dir, 0, 0), car.speed, Vector3.ZERO, "")


func _knock(push_dir: Vector3, speed: float, came_from: Vector3, word: String) -> void:
	state = State.FLYING
	knocks += 1
	_landed = false
	Engine.time_scale = SLOWMO
	player.force_look_at(null)
	player.controls = false
	knockout.start(player, push_dir, speed, came_from, word)
	hud.show_play(false)
	hud.bam()
	sfx.play("crash")
	sfx.play("boing", -3.0)
	sfx.play("whoosh", -6.0)


func _on_landed() -> void:
	_landed = true
	_card_timer = CARD_DELAY
	Engine.time_scale = 1.0


func _lesson() -> void:
	state = State.LESSON
	var title: String
	var lines: String
	var rule: String
	if _cause.kind == "punish":
		var e: Dictionary = _cause.entry
		var name_text: String = e.name
		title = name_text.left(1).to_upper() + name_text.substr(1) + "!"
		var word := "links" if _cause.side == "left" else "rechts"
		if _cause.side == "left" and _cause.step == 2:
			lines = "Du hast nicht noch einmal nach links geguckt."
		else:
			lines = "Du hast nicht nach %s geguckt." % word
		lines += "\nUnd schon kam %s von %s." % [name_text, word]
		rule = "Am Bordstein: links, rechts, links.\nErst wenn alles frei ist, gehen!"
	else:
		title = "Da kam ein Auto!"
		lines = "Das Auto war schon zu nah.\nAutos können nicht sofort anhalten."
		rule = "Warte, bis die Straße frei ist."
	hud.show_banner(title, lines, rule, "Umgefahren: %d-mal" % knocks, "Enter oder A: Nochmal")


func _win() -> void:
	state = State.WIN
	player.controls = false
	sfx.play("win")
	hud.show_play(false)
	var lines := "Du bist heil über die Straße gekommen.\nJetzt gibt es Bonbons!"
	if knocks > 0:
		lines += "\n\nUnterwegs umgefahren: %d-mal" % knocks
	hud.show_card("Geschafft!", lines, "", "Enter oder A: Nochmal", true)
