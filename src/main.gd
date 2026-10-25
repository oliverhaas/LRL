extends Node3D
## Game flow. A day of errands through the neighbourhood: to the bakery, to the playground, over the
## footbridge to the candy shop and home again. At every kerb: look left, right, left, then cross.
## Step onto a street without looking and something absurd appears out of thin air and runs you
## over; set foot on the Hauptstraße and a whole herd comes. Either way a card explains what went
## wrong, and you try that kerb again.

enum State { BRIEF, PLAY, DOOM, FLYING, LESSON, WIN }

const SLOWMO := 0.45
const CARD_DELAY := 1.4
const BRIEF_SEC := 1.2  ## demos confirm the errand card after this long
const CURB_STICK := 0.3  ## at a corner, the other street's kerb takes over once it is this much nearer
const MAIN_WARNING := "Hauptstraße! Hier geht man nie rüber.\nNimm die Brücke!"

var state := State.BRIEF
var map: TownMap
var town: Town
var player: Player
var traffic: Traffic
var punisher: Punisher
var knockout: Knockout
var hud: Hud
var sfx: Sfx
var look := LookCheck.new()
var autopilot: Autopilot
var missions: Array
var mission := 0
var goal := 0
var knocks := 0
## Tests call tick() themselves.
var manual := false

var _beacon: Node3D
var _curb_road: Road  ## the street whose kerb the player is at; the look check is for it
var _at_curb := false
var _crossing: Road  ## the street the player is walking on
var _last_off_road := Vector3.ZERO
var _cause := {}
var _landed := false
var _card_timer := 0.0
var _brief_timer := 0.0


func _ready() -> void:
	Controls.setup()
	add_child(preload("res://src/world/sky.gd").new())
	map = TownMap.new()
	town = Town.new(map)
	add_child(town)
	missions = Missions.all(map)
	add_child(preload("res://src/world/pedestrians.gd").new(map))
	traffic = Traffic.new(map)
	traffic.enabled = Args.value("traffic", "1") != "0"
	add_child(traffic)
	punisher = Punisher.new()
	add_child(punisher)
	punisher.hit.connect(_on_punisher_hit)
	knockout = Knockout.new()
	knockout.map = map
	add_child(knockout)
	knockout.landed.connect(_on_landed)
	player = Player.new()
	player.map = map
	add_child(player)
	player.stepped.connect(func(): sfx.play("step", -14.0, randf_range(0.85, 1.15)))
	_beacon = preload("res://src/world/beacon.gd").new()
	_beacon.viewer = player
	add_child(_beacon)
	hud = Hud.new()
	add_child(hud)
	sfx = Sfx.new()
	add_child(sfx)
	look.look_counted.connect(func(step: int, _side: String): sfx.play("tick_%d" % step, -4.0))
	add_child(preload("res://src/util/shots.gd").new())
	start_mission(clampi(int(Args.value("mission", "1")) - 1, 0, missions.size() - 1))
	if Args.has("place"):
		var v := Args.value("place").split_floats(",")
		_respawn(Vector3(v[0], 0, v[1]), deg_to_rad(v[2]) if v.size() > 2 else 0.0)
	traffic.prefill(player.position)
	if autopilot == null and DisplayServer.get_name() != "headless":
		hud.hint("Klick ins Bild, dann guckst du mit der Maus", 6.0)


## Starts errand i at its door, with its card up.
func start_mission(i: int) -> void:
	var spot: Dictionary = map.spots[missions[i].start]
	_respawn(spot.door, spot.yaw)
	_brief(i, "Aufgabe %d: %s" % [i + 1, missions[i].title], missions[i].lines, false)


func _brief(i: int, title: String, lines: String, good: bool) -> void:
	mission = i
	goal = 0
	_show_goal()
	state = State.BRIEF
	player.controls = false
	hud.show_play(false)
	hud.show_card(title, lines, missions[i].rule, "Enter oder A: Los geht's", good)
	_brief_timer = BRIEF_SEC
	if Args.has("demo"):
		autopilot = Autopilot.demo(Args.value("demo"), i)


func _respawn(pos: Vector3, yaw: float) -> void:
	Engine.time_scale = 1.0
	knockout.clear()
	punisher.clear()
	traffic.halted = false
	player.place(pos, yaw)
	player.force_look_at(null)
	player.camera.current = true
	look.reset()
	_curb_road = null
	_crossing = null
	_last_off_road = player.position
	_landed = false
	hud.hide_card()


func _go() -> void:
	state = State.PLAY
	player.controls = true
	hud.hide_card()
	hud.show_play(true)


## Back to the kerb where it went wrong, facing the street.
func _retry() -> void:
	var across: Vector3 = _cause.across
	var p: Vector3 = map.walk(_cause.from - across * 0.6, Player.RADIUS, false)[0]
	_respawn(p, atan2(-across.x, -across.z))
	if autopilot:
		autopilot = Autopilot.demo(Args.value("demo"), mission)
	_go()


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
		State.BRIEF:
			_brief_timer -= dt
			if _brief_timer <= 0.0 and (autopilot != null or Args.has("go")):
				confirm()
		State.PLAY:
			_play(dt)
		State.FLYING:
			if _landed:
				_card_timer -= dt
				if _card_timer <= 0.0:
					_lesson()


func confirm() -> void:
	match state:
		State.BRIEF:
			_go()
		State.LESSON:
			_retry()
		State.WIN:
			knocks = 0
			start_mission(0)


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
	var road: Road = null if player.on_bridge else map.road_at(p)
	if road == null:
		if _crossing != null:
			_crossing = null
			look.reset()
		_last_off_road = p
		_track_curb(p, dt)
	elif _crossing == null:
		_crossing = _entered_road(p)
		var across := _crossing.toward_centre(_last_off_road)
		if _crossing.is_main():
			_doom_main(across)
			return
		if _crossing != _curb_road:
			_doom("left", 0, across)
			return
		if not look.is_safe():
			_doom(look.missing_side(), look.progress(), across)
			return
	_update_hud(p)
	if road != null:
		var car := traffic.car_hitting(p, Player.RADIUS)
		if car:
			_car_hit(car)
			return
	_check_goal(p)


## Which kerb the player stands at. At a corner the nearer street wins, but only once it is clearly
## nearer; changing streets starts the looking over. Up on the bridge there is no kerb.
func _track_curb(p: Vector3, dt: float) -> void:
	var near := {} if player.on_bridge else map.curb(p, TownMap.CURB_ZONE + 1.0)
	var road: Road = near.get("road")
	if _curb_road != null and road != _curb_road and road != null:
		var d := _kerb_dist(_curb_road, p)
		if d <= TownMap.CURB_ZONE + 1.0 and d - near.dist < CURB_STICK:
			road = _curb_road
	if road != _curb_road:
		_curb_road = road
		look.reset()
	_at_curb = _curb_road != null and not _curb_road.is_main() and _kerb_dist(_curb_road, p) <= TownMap.CURB_ZONE
	look.update(player.look_dir(), _across(p), _at_curb, dt)


func _kerb_dist(r: Road, p: Vector3) -> float:
	return absf(r.offset(p)) - r.width * 0.5


func _across(p: Vector3) -> Vector3:
	return _curb_road.toward_centre(p) if _curb_road else Vector3.ZERO


## The street just stepped onto. Where two meet, the one being looked at, else the one the step
## goes across.
func _entered_road(p: Vector3) -> Road:
	if _curb_road and _curb_road.contains(p):
		return _curb_road
	var step := p - _last_off_road
	var best: Road = null
	for r in map.roads:
		if r.contains(p) and (best == null or absf(step.dot(r.across_axis())) > absf(step.dot(best.across_axis()))):
			best = r
	return best


func _update_hud(p: Vector3) -> void:
	if _crossing == null and _curb_road != null and _curb_road.is_main():
		hud.warn(MAIN_WARNING)
		hud.show_curb(false, 0, false, "")
	else:
		hud.warn("")
		var turned := LookCheck.side_of(player.look_dir(), _across(p)) if _at_curb else ""
		hud.show_curb(_at_curb and _crossing == null, look.progress(), look.is_safe(), turned)
	var to: Vector3 = _goal().pos - p
	to.y = 0.0
	hud.show_compass(player.look_dir().signed_angle_to(to.normalized(), Vector3.UP), to.length())


func _goal() -> Dictionary:
	return missions[mission].goals[goal]


func _show_goal() -> void:
	var g := _goal()
	hud.set_goal("Aufgabe %d: %s" % [mission + 1, missions[mission].title], g.text)
	_beacon.position = g.pos


func _check_goal(p: Vector3) -> void:
	var g := _goal()
	var reached := player.on_bridge if g.get("bridge", false) else \
		not player.on_bridge and Vector2(p.x - g.pos.x, p.z - g.pos.z).length() < 1.0
	if not reached:
		return
	goal += 1
	if goal < missions[mission].goals.size():
		sfx.play("tick_3", -4.0)
		_show_goal()
		return
	sfx.play("win")
	if mission + 1 >= missions.size():
		_win()
		return
	var next: Dictionary = missions[mission + 1]
	_brief(mission + 1, missions[mission].done, "Nächste Aufgabe: %s\n%s" % [next.title, next.lines], true)


## Stepped onto a street without looking: summon something from the side that wasn't checked.
func _doom(side: String, step: int, across: Vector3) -> void:
	var left := across.rotated(Vector3.UP, PI / 2)
	var side_dir := left if side == "left" else -left
	var e := Punisher.find(Args.value("punish"))
	if e.is_empty():
		e = punisher.pick()
	_summon(e, side_dir, Punisher.SPAWN_DIST, 28.0)
	_cause = {"kind": "punish", "side": side, "step": step, "entry": e, "side_dir": side_dir, "road": _crossing,
		"across": across, "from": _last_off_road}


## Set foot on the Hauptstraße: a whole herd comes down the lanes from the left.
func _doom_main(across: Vector3) -> void:
	var left := across.rotated(Vector3.UP, PI / 2)
	var e := Punisher.find(Args.value("punish"))
	if not e.has("count"):
		e = punisher.pick(Punisher.MEGA)
	_summon(e, left, Punisher.MAIN_SPAWN_DIST, 80.0)
	_cause = {"kind": "main", "entry": e, "side_dir": left, "road": _crossing, "across": across,
		"from": _last_off_road}


func _summon(e: Dictionary, side_dir: Vector3, dist: float, clear_reach: float) -> void:
	state = State.DOOM
	player.controls = false
	var v := punisher.spawn(e, player.position, side_dir, dist, _crossing)
	traffic.make_way(player.position, clear_reach)
	punisher.target = player
	player.force_look_at(v)
	Engine.time_scale = SLOWMO
	sfx.play("poof")
	sfx.horn(e.horn)
	hud.show_play(false)


func _on_punisher_hit(_vehicle: Node3D, e: Dictionary) -> void:
	var side_dir: Vector3 = _cause.side_dir
	var words := ["HIER NIE!", "Nimm die Brücke"]
	if _cause.kind == "punish":
		words = ["LINKS!" if _cause.side == "left" else "RECHTS!", "Hier hast du nicht geguckt"]
	_knock(-side_dir, e.speed, side_dir, words, _cause.kind == "main")


func _car_hit(car: Car) -> void:
	car.hit_someone = true
	traffic.halted = true
	sfx.play("screech", -4.0)
	_cause = {"kind": "car", "road": _crossing, "across": _crossing.toward_centre(_last_off_road), "from": _last_off_road}
	_knock(car.heading, car.speed, Vector3.ZERO, [], false)


func _knock(push_dir: Vector3, speed: float, came_from: Vector3, words: Array, big: bool) -> void:
	state = State.FLYING
	knocks += 1
	_landed = false
	Engine.time_scale = SLOWMO
	player.force_look_at(null)
	player.controls = false
	knockout.start(player, push_dir, speed, came_from, words, _cause.road, _cause.across, big)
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
	if _cause.kind == "car":
		title = "Da kam ein Auto!"
		lines = "Das Auto war schon zu nah.\nAutos können nicht sofort anhalten."
		rule = "Warte, bis die Straße frei ist."
	else:
		var e: Dictionary = _cause.entry
		var name_text: String = e.name
		title = name_text.left(1).to_upper() + name_text.substr(1) + "!"
		if _cause.kind == "main":
			lines = "Du bist auf die Hauptstraße gelaufen.\nDa fahren so viele Autos, da kommt keiner heil rüber."
			rule = "Über die Hauptstraße nie zu Fuß!\nNimm die Brücke."
		else:
			var word := "links" if _cause.side == "left" else "rechts"
			if _cause.side == "left" and _cause.step == 2:
				lines = "Du hast nicht noch einmal nach links geguckt."
			else:
				lines = "Du hast nicht nach %s geguckt." % word
			lines += "\nUnd schon kam %s von %s." % [name_text, word]
			rule = "Am Bordstein: links, rechts, links.\nErst wenn alles frei ist, gehen!"
	hud.show_banner(title, lines, rule, "Umgefahren: %d-mal" % knocks, "Enter oder A: Nochmal")


func _win() -> void:
	state = State.WIN
	player.controls = false
	hud.show_play(false)
	var lines := "Brötchen geholt, mit Mats gespielt, Bonbons gekauft\nund heil wieder zu Hause."
	if knocks > 0:
		lines += "\n\nUnterwegs umgefahren: %d-mal" % knocks
	hud.show_card("Geschafft!", lines, "Links, rechts, links: du kannst das!", "Enter oder A: Nochmal", true)
