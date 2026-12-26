extends Node3D
## Game flow. A day of errands through the neighbourhood: to the bakery, to the playground, over the
## footbridge to the candy shop and home; in the afternoon over the Schulstraße for an ice cream, to
## Oma and home again. At every kerb: look left, right, left, then cross. Step onto a street without
## looking and something absurd appears out of thin air and runs you over; set foot on the
## Hauptstraße and a whole herd comes. The Schulstraße is crossed only at the zebra crossing, once
## the cars stand, or at the light on green, and even at green only once every car has stopped. A
## car backing out of a driveway: wait. In the Spielstraße you play on the street, but when a car
## comes you go to the edge. Either way a card explains what went wrong, and you try that kerb again.

enum State { BRIEF, PLAY, DOOM, FLYING, LESSON, WIN }

const SLOWMO := 0.45
const CARD_DELAY := 1.4
const BRIEF_SEC := 1.2  ## demos confirm the errand card after this long
const CURB_STICK := 0.3  ## at a corner, the other street's kerb takes over once it is this much nearer
const MAIN_WARNING := "Hauptstraße! Hier geht man nie rüber.\nNimm die Brücke!"
const COLLECTOR_WARNING := "Schulstraße! Rüber nur am Zebrastreifen\noder an der Ampel."
const BLOCKED_HINT := "Die Autos verdecken die Sicht!\nGeh vor bis zur Kante."
const PEEK_SPEED := 1.1  ## between parked cars the child inches forward
const AUSPARKEN_WARNING := "Das Auto fährt rückwärts raus!\nBleib stehen und warte."
const RASER_WARNING := "Das Auto hält nicht an!\nBleib stehen und warte."
const RADWEG_CLEAR := 15.0  ## the autopilot crosses the Radweg while no bike is this close
const ABBIEGER_WARNING := "Das Auto blinkt: Es biegt hier ab!\nBleib stehen und warte."
const ABBIEGER_CLEAR := 30.0  ## the autopilot crosses the corner while no car comes this close to it
const SPIEL_WARNING := "Ein Auto kommt!\nGeh an den Rand."
const STALL_SEC := 1.5  ## after a mistake, standing about on the street this long brings it anyway

var state := State.BRIEF
var map: TownMap
var town: Town
var player: Player
var traffic: Traffic
var ausparker: Ausparker
var pedestrians: Pedestrians
var raser: Raser
var abbieger: Abbieger
var anlieger: Anlieger
var punisher: Punisher
var knockout: Knockout
var hud: Hud
var sfx: Sfx
var graphics: Graphics
var menu: Menu
var look := LookCheck.new()
var autopilot: Autopilot
var ball: Ball
var missions: Array
var mission := 0
var goal := 0
var knocks := 0
var caught := 0  ## Emma's bubbles caught on this errand
## Tests call tick() themselves.
var manual := false

var _beacon: Node3D
var _curb_road: Road  ## the street whose kerb the player is at; the look check is for it
var _at_curb := false
var _at_crossing := {}  ## the crossing over the Schulstraße the player waits at, or {}
var _blocked := false  ## at the kerb, but parked cars hide the street
var _watching_ball := false  ## the head follows the rolling ball
var _crossing: Road  ## the street the player is walking on
var _last_off_road := Vector3.ZERO
var _cause := {}
## A mistake was made: what comes once the child walks into its lane. {"e", "side_dir", "road", "reach",
## "way" (+1 or -1: the way the child crosses, in offsets), "t" (seconds since)}
var _threat := {}
var _was := Vector3.ZERO  ## where the child was a tick ago
var _vel := Vector3.ZERO  ## how fast it walks, flat
## Cars in view in the punisher's way: each goes in a puff when it gets there, the rest at the hit.
var _sweep: Array = []
var _landed := false
var _greeted := false  ## the controls were shown
var _card_timer := 0.0
var _brief_timer := 0.0


func _ready() -> void:
	Controls.setup()
	add_child(preload("res://src/world/sky.gd").new())
	map = TownMap.new()
	town = Town.new(map)
	add_child(town)
	ball = Ball.new(map)
	add_child(ball)
	missions = Missions.all(map)
	pedestrians = Pedestrians.new(map)
	add_child(pedestrians)
	traffic = Traffic.new(map)
	traffic.enabled = Args.value("traffic", "1") != "0"
	add_child(traffic)
	ausparker = Ausparker.new(map, traffic)
	add_child(ausparker)
	ausparker.cleared.connect(_on_driveway_clear)
	raser = Raser.new(map, traffic)
	add_child(raser)
	raser.passed.connect(_on_raser_passed)
	abbieger = Abbieger.new(map, traffic)
	add_child(abbieger)
	abbieger.passed.connect(_on_abbieger_passed)
	anlieger = Anlieger.new(map, traffic)
	add_child(anlieger)
	anlieger.passed.connect(_on_anlieger_passed)
	traffic.signals.changed.connect(_on_light)
	pedestrians.halt = func(p: Vector3) -> bool: return ausparker.blocking() and map.in_driveway_mouth(p, 0.3)
	punisher = Punisher.new()
	add_child(punisher)
	punisher.hit.connect(_on_punisher_hit)
	punisher.missed.connect(_on_punisher_missed)
	knockout = Knockout.new()
	knockout.map = map
	add_child(knockout)
	knockout.landed.connect(_on_landed)
	player = Player.new()
	player.map = map
	add_child(player)
	pedestrians.player = player
	punisher.eyes = player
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
	graphics = Graphics.new()
	add_child(graphics)
	menu = Menu.new()
	menu.graphics = graphics
	menu.sfx = sfx
	add_child(menu)
	start_mission(clampi(int(Args.value("mission", "1")) - 1, 0, missions.size() - 1))
	if Args.has("place"):
		var v := Args.value("place").split_floats(",")
		_respawn(Vector3(v[0], 0, v[1]), deg_to_rad(v[2]) if v.size() > 2 else 0.0)
	traffic.prefill(player.position)
	if autopilot == null and DisplayServer.get_name() != "headless":
		# an exported game starts in fullscreen (project.godot), unless the player chose the window
		var full: bool = Settings.value("fullscreen", OS.has_feature("template"))
		if Settings.kept() and full != Menu.is_fullscreen():
			Menu.set_fullscreen(full)


## Starts errand i at its door, with its card up.
func start_mission(i: int) -> void:
	var spot: Dictionary = map.spots[missions[i].start]
	_respawn(spot.door, spot.yaw)
	_brief(i, "Aufgabe %d: %s" % [i + 1, missions[i].title], missions[i].lines, false)


func _brief(i: int, title: String, lines: String, good: bool) -> void:
	mission = i
	goal = 0
	if ball.state != Ball.State.READY:
		ball.reset()
	ausparker.armed = missions[i].get("ausparken", false)
	if ausparker.armed:
		ausparker.reset()
	raser.arm(missions[i].get("raser", 0))
	abbieger.arm(missions[i].get("abbieger", ""))
	anlieger.arm(missions[i].get("spielstrasse", false))
	caught = 0
	_show_goal()
	state = State.BRIEF
	player.controls = false
	hud.show_play(false)
	hud.show_card(title, lines, missions[i].rule, "Enter oder A: Los geht's", good)
	_brief_timer = BRIEF_SEC
	if Args.has("demo"):
		_start_autopilot()


func _respawn(pos: Vector3, yaw: float) -> void:
	Engine.time_scale = 1.0
	knockout.clear()
	punisher.clear()
	traffic.halted = false
	player.place(pos, yaw)
	player.force_look_at(null)
	_was = player.position
	_vel = Vector3.ZERO
	_threat = {}
	player.camera.current = true
	ball.visible = true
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
	_catch_mouse()
	if autopilot == null and not _greeted:
		_greeted = true
		hud.hint("Linker Stick: laufen. Rechter Stick: gucken." if not Input.get_connected_joypads().is_empty()
			else "W A S D: laufen. Mit der Maus guckst du.", 6.0)
	if missions[mission].get("ball", false) and ball.state == Ball.State.READY:
		ball.kick()
		town.playground.kick()
		player.force_look_at(ball, 0.0)
		_watching_ball = true
		hud.hint("Oh nein, der Ball rollt auf die Straße!", 3.5)


## Back to the kerb where it went wrong, facing the street (or the way it went wrong).
func _retry() -> void:
	var face: Vector3 = _cause.get("face", _cause.across)
	var p: Vector3 = map.walk(_cause.from - face * 0.6, Player.RADIUS, false)[0]
	_respawn(p, atan2(-face.x, -face.z))
	_rearm()
	if autopilot:
		_start_autopilot()
	_go()


## The car of the errand that the mistake was about comes again.
func _rearm() -> void:
	if _cause.kind == "ausparken":
		ausparker.reset()
	elif _cause.kind == "raser":
		raser.arm(raser.dir)
	elif _cause.kind == "abbieger":
		abbieger.reset()
	elif _cause.kind == "spielstrasse":
		anlieger.reset()


func _start_autopilot() -> void:
	autopilot = Autopilot.demo(Args.value("demo"), mission)
	if autopilot:
		autopilot.check = _may_cross
		autopilot.target = _chase


## For the autopilot: "zebra" once no car is coming to the zebra crossing, "green" on the green man,
## "driveway" once the car backing out is off the sidewalk, "raser" once the car running the red is
## through, "radweg" while no bike is close, "abbieger" once the car turning in is round the corner
## and no other car comes over the crossing soon; "bubbles" once enough bubbles are caught.
func _may_cross(what: String) -> bool:
	if what == "bubbles":
		return not _goal().has("bubbles")
	if what == "radweg":
		return traffic.bike_coming(player.position, RADWEG_CLEAR) == null
	if what == "abbieger":
		var side := abbieger.side
		return not abbieger.coming() and traffic.crossing_soon(side, side.along(player.position), ABBIEGER_CLEAR) == null
	if what == "green":
		return traffic.signals.walk_ok()
	if what == "raser":
		return not raser.coming()
	if what == "driveway":
		return ausparker.state != Ausparker.State.PARKED and not ausparker.blocking()
	return not traffic.signals.zebra_cars_coming(traffic.cars)


## For the autopilot's chase: the nearest bubble to run to. aside: while a car comes and has not
## passed, wait at the edge instead, watching it, and go only for the bubbles behind it.
func _chase(_what: String, aside: bool) -> Dictionary:
	var p := player.position
	var coming := aside and anlieger.coming()
	if coming and anlieger.gap(p) < INF:
		return {"to": anlieger.edge(p), "look": anlieger.car.position}
	var best: Variant = null
	for b in town.bubbles.catchable():
		if coming and anlieger.gap(b) < INF:
			continue
		if best == null or Vector2(b.x - p.x, b.z - p.z).length() < Vector2(best.x - p.x, best.z - p.z).length():
			best = b
	return {} if best == null else {"to": best}


func _physics_process(dt: float) -> void:
	if not manual:
		tick(dt)
		if Input.is_action_just_pressed("confirm"):
			confirm()


func tick(dt: float) -> void:
	if autopilot and (state == State.PLAY or state == State.DOOM):
		autopilot.tick(player, dt)
	player.tick(dt)
	if dt > 0.0:
		_vel = Vector3(player.position.x - _was.x, 0.0, player.position.z - _was.z) / dt
	_was = player.position
	ball.tick(dt)
	if _watching_ball and ball.state != Ball.State.ROLLING:
		_watching_ball = false
		if state == State.PLAY:
			player.force_look_at(null)
	raser.tick(dt)
	abbieger.tick(dt, player.position if state == State.PLAY else null)
	anlieger.tick(dt, player.position if state == State.PLAY else null, caught)
	town.bubbles.aside = anlieger.coming()
	town.bubbles.child = player.position
	town.bubbles.tick(dt)
	traffic.tick(dt, player.position if state == State.PLAY or state == State.DOOM else null)
	ausparker.tick(dt, player.position if state == State.PLAY else null)
	punisher.tick(dt)
	_sweep_on()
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
			ausparker.reset()
			start_mission(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if state == State.PLAY:
			_catch_mouse()
		else:
			confirm()  # a click on a card is an answer to it


## From now on the mouse turns the head.
func _catch_mouse() -> void:
	if autopilot == null and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _play(dt: float) -> void:
	var p := player.position
	if not _threat.is_empty() and _threat_due(p, dt):
		return
	if ausparker.danger(p):
		_doom_driveway(p)
		return
	var road: Road = null if player.on_bridge else map.road_at(p)
	player.speed_cap = PEEK_SPEED if map.in_parked_row(p) else INF
	# out at the edge of the parked cars is still the kerb, not the street; the Spielstraße is for
	# playing on
	var street: Road = null if road == null or map.peeking(p) or road.is_play() else road
	if street == null:
		if _crossing != null:
			_crossing = null
			look.reset()
		_last_off_road = p
		_track_curb(p, dt)
		if road != null and road.is_play() and anlieger.danger(p):
			_doom_spielstrasse()
			return
	elif _crossing == null:
		_crossing = _entered_road(p)
		var across := _crossing.toward_centre(_last_off_road)
		if _crossing.is_main():
			_doom_main(across)
			return
		var at := map.crossing_at(p) if _crossing.is_collector() else {}
		if _crossing.is_collector() and at.is_empty():
			_doom_rule("street", across)
			return
		if at.get("kind", "") == "ampel":
			if not traffic.signals.walk_ok():
				_doom_rule("red", across)
				return
			if raser.coming():
				_doom_raser(across)
				return
		elif _crossing != _curb_road:
			_doom("left", 0, across)
			return
		elif not look.is_safe():
			_doom(look.missing_side(), look.progress(), across)
			if not map.parking_at(_last_off_road).is_empty():
				_cause.kind = "parked"
			elif missions[mission].get("ball", false) and ball.state != Ball.State.HELD:
				_cause.kind = "ball"
			return
		elif abbieger.danger(_crossing, p):
			_doom_abbieger(across)
			return
	elif _threat.is_empty() and (not _crossing.is_collector() and map.collector.contains(p) or \
			_crossing.is_collector() and map.crossing_at(p).is_empty()):
		# onto the Schulstraße from a side street, or off the crossing along it
		_crossing = map.collector
		_doom_rule("street", _crossing.toward_centre(_last_off_road))
		return
	_update_hud(p)
	if road != null:
		# at the edge of the parked cars only the middle of the child counts, so a car that passes
		# close by does not catch a child who is doing it right
		var car := traffic.car_hitting(p, 0.0 if map.peeking(p) else Player.RADIUS)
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
	var near_kerb := _curb_road != null and _kerb_dist(_curb_road, p) <= TownMap.CURB_ZONE
	_at_crossing = map.crossing_at(p, TownMap.CURB_ZONE) if near_kerb and _curb_road.is_collector() else {}
	# behind parked cars looking shows nothing, and what was seen before no longer counts
	_blocked = near_kerb and map.sight_blocked(p)
	if _blocked:
		look.reset()
	# at the Schulstraße, looking counts only at the zebra; the light says when to go
	_at_curb = near_kerb and not _blocked and not _curb_road.is_main() and (not _curb_road.is_collector() or
		_at_crossing.get("kind", "") == "zebra")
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
	var off_road := _crossing == null and _curb_road != null
	var ampel: bool = off_road and _at_crossing.get("kind", "") == "ampel"
	hud.show_light(ampel, traffic.signals.walk_ok(), traffic.signals.requested)
	if _crossing == null and ausparker.blocking() and ausparker.car.position.distance_to(p) < 16.0:
		hud.warn(AUSPARKEN_WARNING)
		hud.show_curb(false, 0, false, "")
	elif ampel and raser.coming() and traffic.signals.walk_ok() and player.look_dir().dot(raser.from_dir()) > 0.5:
		hud.warn(RASER_WARNING)
		hud.show_curb(false, 0, false, "")
	elif off_road and abbieger.coming() and abbieger.car.blink != 0 and abbieger.at_corner(p) and \
			player.look_dir().dot(abbieger.toward(p)) > 0.5:
		hud.warn(ABBIEGER_WARNING)
		hud.show_curb(false, 0, false, "")
	elif anlieger.coming() and anlieger.in_street(p) and anlieger.gap(p) < INF:
		# a car in the Spielstraße that has not passed yet: to the edge, and wait there
		var on_it := map.play_street.contains(p)
		hud.warn(SPIEL_WARNING if on_it else "")
		hud.show_curb(false, 0, false, "")
		if not on_it:
			hud.hint("Gut! Warte am Rand, bis es vorbei ist.", 0.6)
	elif off_road and _curb_road.is_main():
		hud.warn(MAIN_WARNING)
		hud.show_curb(false, 0, false, "")
	elif off_road and _curb_road.is_collector() and _at_crossing.is_empty() and \
			_kerb_dist(_curb_road, p) <= TownMap.CURB_ZONE and player.look_dir().dot(_across(p)) > 0.3:
		# facing the Schulstraße away from the crossings; walking along it stays quiet
		hud.warn(COLLECTOR_WARNING)
		hud.show_curb(false, 0, false, "")
	else:
		hud.warn("")
		var turned := LookCheck.side_of(player.look_dir(), _across(p)) if _at_curb else ""
		var title := ""
		var shown := _at_curb and _crossing == null
		if _blocked and _crossing == null and (map.in_parked_row(p) or player.look_dir().dot(_across(p)) > 0.3):
			title = BLOCKED_HINT
			shown = true
		elif _at_crossing.get("kind", "") == "zebra" and traffic.signals.zebra_cars_coming(traffic.cars):
			title = "Warte, bis die Autos stehen!"
		elif shown and map.peeking(p) and not look.is_safe():
			title = "Hier siehst du alles: links, rechts, links!"
		var bikes := _curb_road != null and _curb_road.is_bike()
		hud.show_curb(shown, look.progress(), look.is_safe(), turned, title, "Am Radweg" if bikes else "Am Bordstein")
	var to: Vector3 = _goal().pos - p
	to.y = 0.0
	hud.show_compass(player.look_dir().signed_angle_to(to.normalized(), Vector3.UP), to.length())


func _goal() -> Dictionary:
	return missions[mission].goals[goal]


func _show_goal() -> void:
	var g := _goal()
	var text: String = g.text
	if g.has("bubbles"):
		text += ": %d von %d" % [mini(caught, g.bubbles), g.bubbles]
	hud.set_goal("Aufgabe %d: %s" % [mission + 1, missions[mission].title], text)
	_beacon.position = g.pos


func _check_goal(p: Vector3) -> void:
	var g := _goal()
	if g.get("ball", false) and ball.state != Ball.State.LYING:
		return
	var reached := player.on_bridge if g.get("bridge", false) else \
		not player.on_bridge and Vector2(p.x - g.pos.x, p.z - g.pos.z).length() < 1.0
	if g.has("bubbles"):
		reached = _catch_bubbles(p, g.bubbles)
	if not reached:
		return
	if g.get("ball", false):
		ball.hold(player.camera)
	if g.get("ducks", false):
		town.ducks.feed(p)
		sfx.play("quack", -2.0)
	goal += 1
	abbieger.reset()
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


## Catches the bubbles in reach; true once there are enough and no car is coming through. Until a
## coming car has passed the child they burst, but don't count: watch the car. And the count stops
## where the next car comes, so every car of the errand comes.
func _catch_bubbles(p: Vector3, wanted: int) -> bool:
	var n := town.bubbles.catch(p)
	if n > 0:
		sfx.play("pop", -2.0, randf_range(0.9, 1.25))
		if anlieger.gap(p) == INF:
			caught = mini(caught + n, mini(wanted, anlieger.next_at()))
			_show_goal()
	return caught >= wanted and not anlieger.coming()


## Stepped onto a street without looking: summon something from the side that wasn't checked.
func _doom(side: String, step: int, across: Vector3) -> void:
	var left := across.rotated(Vector3.UP, PI / 2)
	var side_dir := left if side == "left" else -left
	var e := Punisher.find(Args.value("punish"))
	if _crossing.is_bike() and (e.is_empty() or e.has("count") and not e.has("abreast")):
		e = punisher.pick(Punisher.RADWEG)
	elif e.is_empty() or e.has("abreast"):
		e = punisher.pick()
	_threaten(e, side_dir, 28.0)
	_cause = {"kind": "radweg" if _crossing.is_bike() else "punish", "side": side, "came": side, "step": step, "entry": e, "side_dir": side_dir, "road": _crossing,
		"across": across, "from": _last_off_road}


## Broke a rule of the Schulstraße ("street": not at a crossing, "red": against the light):
## something comes down the near lane from the left.
func _doom_rule(kind: String, across: Vector3) -> void:
	var left := across.rotated(Vector3.UP, PI / 2)
	var e := Punisher.find(Args.value("punish"))
	if e.is_empty() or e.has("count"):
		e = punisher.pick()
	_threaten(e, left, 28.0)
	_cause = {"kind": kind, "entry": e, "side_dir": left, "road": _crossing, "across": across,
		"from": _last_off_road}


## Set foot on the Hauptstraße: a whole herd comes down the lanes from the left.
func _doom_main(across: Vector3) -> void:
	var left := across.rotated(Vector3.UP, PI / 2)
	var e := Punisher.find(Args.value("punish"))
	if not e.has("count"):
		e = punisher.pick(Punisher.MEGA)
	_threaten(e, left, 80.0)
	_cause = {"kind": "main", "entry": e, "side_dir": left, "road": _crossing, "across": across,
		"from": _last_off_road}


## Walked behind the car backing out of Paul's driveway: it vanishes, and out of the driveway comes
## something else, backwards and fast, to where the child is about to be.
func _doom_driveway(p: Vector3) -> void:
	var e := Punisher.find(Args.value("punish"))
	if e.is_empty() or e.has("count"):
		e = punisher.pick()
	var at: Vector3 = TownMap.DRIVEWAY.at
	var start := at + (TownMap.DRIVEWAY.in as Vector3) * 6.0
	ausparker.vanish()
	var came := _summon_hidden(e, func(aim: Vector3) -> Array[Vector3]: return [start, aim], null, 20.0, true)
	var along: Vector3 = ausparker.road.axis() * signf(ausparker.road.along(at) - ausparker.road.along(p))
	var before: Vector3 = at - (TownMap.DRIVEWAY.in as Vector3) * 1.2 - along * 4.0  # on the sidewalk, before the driveway
	_cause = {"kind": "ausparken", "entry": e, "side_dir": came, "road": ausparker.road,
		"across": ausparker.road.toward_centre(p), "face": along, "from": before}


func _on_driveway_clear() -> void:
	if state == State.PLAY:
		hud.hint("Jetzt ist der Weg frei!", 2.5)


## Went at green while the car running the red was still coming: it vanishes, and from where it came
## comes something else.
func _doom_raser(across: Vector3) -> void:
	var e := Punisher.find(Args.value("punish"))
	if e.is_empty() or e.has("count"):
		e = punisher.pick()
	var side_dir := raser.from_dir()
	raser.vanish()
	_threaten(e, side_dir, 28.0)
	_cause = {"kind": "raser", "entry": e, "side_dir": side_dir, "road": _crossing, "across": across,
		"from": _last_off_road}


## Stepped into the side street while the car turning into it was close: it vanishes, and round the
## corner, along its way, comes something else, to where the child is about to be.
func _doom_abbieger(across: Vector3) -> void:
	var e := Punisher.find(Args.value("punish"))
	if e.is_empty() or e.has("count"):
		e = punisher.pick()
	var side_dir := _summon_hidden(e, abbieger.route, _crossing, 28.0)
	abbieger.vanish()
	_cause = {"kind": "abbieger", "entry": e, "side_dir": side_dir, "road": _crossing, "across": across,
		"from": _last_off_road}


## Stayed on the carriageway of the Spielstraße while a car came close: it vanishes, and along its
## way comes something slow and huge.
func _doom_spielstrasse() -> void:
	var e := Punisher.find(Args.value("punish"))
	if e.is_empty() or e.has("count"):
		e = punisher.pick(Punisher.SPIELSTRASSE)
	var p := player.position
	var r := map.play_street
	var wait := anlieger.edge(p)
	_crossing = r
	var side_dir := _summon_hidden(e, func(_aim: Vector3) -> Array[Vector3]: return anlieger.route(p), r, 20.0)
	anlieger.vanish()
	# back at the edge beside where it went wrong, facing the street
	_cause = {"kind": "spielstrasse", "entry": e, "side_dir": side_dir, "road": r, "across": r.toward_centre(wait),
		"from": wait}


func _on_anlieger_passed() -> void:
	if state == State.PLAY and anlieger.in_street(player.position):
		hud.hint("Vorbei! Weiter spielen!", 2.5)


func _on_abbieger_passed() -> void:
	if state == State.PLAY and abbieger.at_corner(player.position):
		hud.hint("Jetzt ist es vorbei. Nochmal: links, rechts, links!", 3.0)


func _on_light(light: Signals.Light) -> void:
	if light == Signals.Light.WALK and raser.dir != 0 and state == State.PLAY and \
			_at_crossing.get("kind", "") == "ampel":
		hud.hint("Grün! Aber halten wirklich alle Autos?", 3.0)


func _on_raser_passed() -> void:
	if state == State.PLAY and _at_crossing.get("kind", "") == "ampel":
		hud.hint("Der war viel zu schnell! Jetzt stehen alle.", 3.0)


## A mistake on road: e comes from side_dir down its lane, once the child is about to be in the
## middle of that lane (see _threat_due). Cars within clear_reach make way for it then.
func _threaten(e: Dictionary, side_dir: Vector3, clear_reach: float) -> void:
	var r := _crossing
	_threat = {"e": e, "side_dir": side_dir, "road": r, "reach": clear_reach,
		"way": signf(r.toward_centre(_last_off_road).dot(r.across_axis())), "t": 0.0}


## Brings what the mistake called, where the child does not see it appear: from the side it was
## called from or, while the child looks that way, from the other side; as close as it can be out of
## sight (Punisher.dists). It comes when the child, walking on as now, would be in the middle of its
## lane by the time it gets there; when the child is past that already or stands about on the street,
## at the child; when the child went back off the street, down its lane all the same, to go past
## close by. While the child sees every place it could come from, it waits. True when it came.
func _threat_due(p: Vector3, dt: float) -> bool:
	var r: Road = _threat.road
	var e: Dictionary = _threat.e
	_threat.t += dt
	var on := r.contains(p)
	var closing: float = _vel.dot(r.across_axis()) * _threat.way
	var outer := absf(r.lane_offset(1, r.lanes - 1))
	var front: float = punisher.size(e).front
	for side_dir: Vector3 in [_threat.side_dir, -(_threat.side_dir as Vector3)]:
		var lane := Punisher.lane_of(r, side_dir)
		var to_go: float = (lane - r.offset(p)) * _threat.way
		var at_child: bool = on and (to_go < -r.width * 0.25 / r.lanes or _threat.t > STALL_SEC)
		for d in Punisher.dists(e):
			var arrive: float = d / e.speed
			var aim := _soon(arrive)
			var off := clampf(r.offset(aim), -outer, outer) if at_child else lane
			var nose := r.point(r.along(aim + side_dir * d), off, r.surface())
			if punisher.seen(e, nose + side_dir * front, -side_dir):
				continue
			if on and not at_child and to_go > closing * arrive:
				return false
			if side_dir != _threat.side_dir:
				_cause.side_dir = side_dir
				if _cause.has("came"):
					_cause.came = "right" if _cause.came == "left" else "left"
			_summon(e, aim, side_dir, d, r, _threat.reach, false, [], off)
			_threat = {}
			return true
	return false


## Summons e along a way (route(aim): the points it takes, through aim, where the child will be when
## it gets there), starting where the child does not see it: as close as it can be (Punisher.dists).
## While the child looks along all of it, it comes straight from behind the child instead. Returns
## the way from the child to where it came from.
func _summon_hidden(e: Dictionary, route: Callable, road: Road, clear_reach: float, backwards := false) -> Vector3:
	var s := punisher.size(e)
	var nose: float = s.back if backwards else s.front
	var behind := -player.look_dir()
	for from_behind in [false, true]:
		for d in Punisher.dists(e):
			var aim := _soon(d / e.speed)
			var way: Array[Vector3] = [aim + behind * (d + nose), aim]
			if not from_behind:
				way = _cut(route.call(aim), d + nose, aim)
			var dir := _flat(way[1] - way[0]).normalized()
			if not punisher.seen(e, Vector3(way[0].x, aim.y, way[0].z), dir, backwards):
				_summon(e, aim, -dir, 0.0, road, clear_reach, backwards, way)
				return -dir
	# from right behind the eyes it is never seen; should it be all the same, it comes from there
	var near := Punisher.near(e)
	var at := _soon(near / e.speed)
	var way: Array[Vector3] = [at + behind * (near + nose), at]
	_summon(e, at, behind, 0.0, road, clear_reach, backwards, way)
	return behind


## The end of a way from d metres before its point nearest `at` (farther back than its start: on
## along its first stretch, backwards).
static func _cut(route: Array[Vector3], d: float, at: Vector3) -> Array[Vector3]:
	var k := 0
	for i in route.size():
		if _flat(route[i] - at).length() < _flat(route[k] - at).length():
			k = i
	var left := d
	var out: Array[Vector3] = []
	while k > 0:
		var stretch := _flat(route[k] - route[k - 1]).length()
		if stretch >= left:
			out.append(route[k].lerp(route[k - 1], left / stretch))
			out.append_array(route.slice(k))
			return out
		left -= stretch
		k -= 1
	out.append(route[0] + _flat(route[0] - route[1]).normalized() * left)
	out.append_array(route)
	return out


## Where the child will be in sec seconds, walking on as now.
func _soon(sec: float) -> Vector3:
	return player.position + _vel * sec


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


static func _length(route: Array[Vector3]) -> float:
	var l := 0.0
	for i in range(1, route.size()):
		l += _flat(route[i] - route[i - 1]).length()
	return l


## It appears close by, with a honk, and comes (Punisher.spawn has the arguments). The child keeps
## walking: it gets them or goes past. Traffic stops; cars out of sight make way, cars in view that
## stand in its way (or by the child) go in a puff when it gets to them (see _sweep).
func _summon(e: Dictionary, at: Vector3, side_dir: Vector3, dist: float, road: Road, clear_reach: float,
		backwards := false, route: Array[Vector3] = [], lane := INF) -> void:
	state = State.DOOM
	_watching_ball = false
	player.force_look_at(null)
	punisher.spawn(e, at, side_dir, dist, road, backwards, route, lane)
	_sweep = traffic.make_way(player.position, clear_reach, player,
		func(q: Vector3) -> bool: return punisher.in_way(q) or _flat(q - player.position).length() < 5.0)
	punisher.target = player
	sfx.horn(e.horn, 3.0)


## Takes each car of _sweep off in a puff when the punisher gets to it.
func _sweep_on() -> void:
	if punisher.vehicle == null:
		_sweep.clear()
	for c: Variant in _sweep.duplicate():
		if not is_instance_valid(c) or not traffic.cars.has(c):
			_sweep.erase(c)
		elif punisher.reaches(c.position, c.half_length + 0.5):
			traffic.puff_away(c)
			_sweep.erase(c)


func _on_punisher_hit(_vehicle: Node3D, e: Dictionary) -> void:
	for c: Variant in _sweep:
		if is_instance_valid(c):
			traffic.puff_away(c)
	_sweep.clear()
	_cause.side_dir = -punisher.heading()
	var side_dir: Vector3 = _cause.side_dir
	var words := ["HIER NIE!", "Nimm die Brücke"]
	if _cause.kind == "punish":
		words = ["LINKS!" if _cause.came == "left" else "RECHTS!", "Hier hast du nicht geguckt"]
	elif _cause.kind == "street":
		words = ["NICHT HIER!", "Nur am Zebrastreifen"]
	elif _cause.kind == "red":
		words = ["ROT!", "Bei Rot bleibst du stehen"]
	elif _cause.kind == "parked":
		words = ["VERDECKT!", "Erst vor bis zur Kante"]
	elif _cause.kind == "ball":
		words = ["DER BALL!", "Nie hinterherrennen"]
	elif _cause.kind == "ausparken":
		words = ["RÜCKWÄRTS!", "Weißes Licht: warten"]
	elif _cause.kind == "raser":
		words = ["AUCH BEI GRÜN!", "Erst gucken, dann gehen"]
	elif _cause.kind == "radweg":
		words = ["LINKS!" if _cause.came == "left" else "RECHTS!", "Auch am Radweg gucken"]
	elif _cause.kind == "abbieger":
		words = ["ABBIEGER!", "Auf den Blinker achten"]
	elif _cause.kind == "spielstrasse":
		words = ["AUTO!", "An den Rand gehen"]
	_knock(-side_dir, e.speed, side_dir, words, _cause.kind == "main")


## It went past: the child got out of its way in time. On it goes, and the looking starts over.
func _on_punisher_missed() -> void:
	if state != State.DOOM:
		return
	state = State.PLAY
	traffic.halted = false
	look.reset()
	_rearm()
	var text := "Puh, knapp!\nNächstes Mal: links, rechts, links!"
	if _cause.kind == "main":
		text = "Puh, knapp!\nÜber die Hauptstraße nie zu Fuß!"
	elif _cause.kind == "spielstrasse":
		text = "Puh! Gut, dass du an den Rand gegangen bist."
	elif _cause.kind == "ausparken":
		text = "Puh, knapp!\nWeißes Licht am Auto heißt: warten."
	hud.hint(text, 3.0)
	sfx.play("whoosh", -4.0)


func _car_hit(car: Car) -> void:
	car.hit_someone = true
	traffic.halted = true
	sfx.play("screech", -4.0)
	var road: Road = _crossing if _crossing else map.road_at(player.position)  # none on the Spielstraße
	_cause = {"kind": "bike" if car.bike else "car", "road": road, "across": road.toward_centre(_last_off_road),
		"from": _last_off_road}
	if car.bike:
		car.honk()
	_knock(car.heading, car.speed, Vector3.ZERO, [], false)


func _knock(push_dir: Vector3, speed: float, came_from: Vector3, words: Array, big: bool) -> void:
	state = State.FLYING
	knocks += 1
	_landed = false
	Engine.time_scale = SLOWMO
	player.force_look_at(null)
	player.controls = false
	knockout.start(player, push_dir, speed, came_from, words, _cause.road, _cause.across, big)
	if ball.state == Ball.State.HELD:
		ball.visible = false  # it would fly along with the camera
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
		if _cause.road.is_collector():
			rule = "Am Zebrastreifen: warte, bis die Autos stehen!"
		elif _cause.road.is_play():
			rule = "In der Spielstraße: Kommt ein Auto,\ngeh an den Rand und warte!"
	elif _cause.kind == "bike":
		title = "Da kam ein Fahrrad!"
		lines = "Das Fahrrad war schon zu nah.\nAuch Fahrräder können nicht sofort bremsen."
		rule = "Warte, bis der Radweg frei ist."
	else:
		var e: Dictionary = _cause.entry
		var name_text: String = e.name
		title = name_text.left(1).to_upper() + name_text.substr(1) + "!"
		if _cause.kind == "main":
			lines = "Du bist auf die Hauptstraße gelaufen.\nDa fahren so viele Autos, da kommt keiner heil rüber."
			rule = "Über die Hauptstraße nie zu Fuß!\nNimm die Brücke."
		elif _cause.kind == "street":
			lines = "Du bist einfach so über die Schulstraße gelaufen.\nUnd schon kam %s." % name_text
			rule = "Über die Schulstraße nur am Zebrastreifen\noder an der Ampel!"
		elif _cause.kind == "red":
			lines = "Die Ampel war rot. Bei Rot fahren die Autos.\nUnd schon kam %s." % name_text
			rule = "Bei Rot: stehen bleiben.\nErst bei Grün gehen!"
		elif _cause.kind == "parked":
			lines = "Hinter den Autos hast du nichts gesehen.\nUnd %s hat dich nicht gesehen." % name_text
			rule = "Parkende Autos? Erst vor bis zur Kante.\nDann links, rechts, links!"
		elif _cause.kind == "ball":
			lines = "Du bist einfach dem Ball hinterhergerannt.\nUnd schon kam %s." % name_text
			rule = "Ball auf der Straße? Stehen bleiben!\nErst links, rechts, links. Dann holen."
		elif _cause.kind == "ausparken":
			lines = "Hinten am Auto war weißes Licht.\nUnd rückwärts raus kam %s!" % name_text
			rule = "Weißes Licht am Auto? Stehen bleiben!\nWarte, bis es weggefahren ist."
		elif _cause.kind == "raser":
			lines = "Grün war an, aber ein Auto hielt nicht an.\nUnd statt dem Auto kam %s!" % name_text
			rule = "Auch bei Grün: erst gucken!\nGeh erst, wenn alle Autos stehen."
		elif _cause.kind == "abbieger":
			lines = "Das Auto hat geblinkt: Es wollte abbiegen,\ngenau in deine Straße. Und um die Ecke kam %s!" % name_text
			rule = "Blinkt ein Auto? Es biegt vielleicht ab!\nWarte, bis es vorbei ist."
		elif _cause.kind == "spielstrasse":
			lines = "Ein Auto kam durch die Spielstraße,\nund du warst mittendrauf. Statt dem Auto kam %s!" % name_text
			rule = "In der Spielstraße darfst du spielen.\nKommt ein Auto: an den Rand und warten!"
		elif _cause.kind == "radweg":
			var word := "links" if _cause.side == "left" else "rechts"
			var came := "links" if _cause.came == "left" else "rechts"
			lines = "Am Radweg hast du nicht nach %s geguckt.\nUnd schon kam %s von %s." % [word, name_text, came]
			rule = "Am Radweg auch: links, rechts, links!\nFahrräder sind leise und schnell."
		else:
			var word := "links" if _cause.side == "left" else "rechts"
			if _cause.side == "left" and _cause.step == 2:
				lines = "Du hast nicht noch einmal nach links geguckt."
			else:
				lines = "Du hast nicht nach %s geguckt." % word
			lines += "\nUnd schon kam %s von %s." % [name_text, "links" if _cause.came == "left" else "rechts"]
			rule = "Am Bordstein: links, rechts, links.\nErst wenn alles frei ist, gehen!"
	hud.show_banner(title, lines, rule, "Umgefahren: %d-mal" % knocks, "Enter oder A: Nochmal")


func _win() -> void:
	state = State.WIN
	player.controls = false
	hud.show_play(false)
	var lines := "Brötchen, Ball, Seifenblasen, Bonbons, Geschenk, Kerzen,\nEis, Oma, Turnbeutel, Enten und Brief: alles geschafft\nund heil wieder zu Hause."
	if knocks > 0:
		lines += "\n\nUnterwegs umgefahren: %d-mal" % knocks
	hud.show_card("Geschafft!", lines, "Links, rechts, links: du kannst das!", "Enter oder A: Nochmal", true)
