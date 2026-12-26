class_name Signals
extends Node3D
## The two places to cross the Schulstraße. At the zebra crossing the cars stop for a child who
## waits at the kerb, if they still can; whoever is already too close drives on. The pedestrian light
## turns red for the cars a little after a child comes to it (the button presses itself), shows the
## green man for a while, and gives the road back to the cars.

signal changed(light: Light)

enum Light { CARS_GREEN, CARS_AMBER, ALL_RED, WALK, CLEAR, CARS_READY }

const NEXT := {Light.CARS_AMBER: Light.ALL_RED, Light.ALL_RED: Light.WALK, Light.WALK: Light.CLEAR,
	Light.CLEAR: Light.CARS_READY, Light.CARS_READY: Light.CARS_GREEN}
const DURATION := {Light.CARS_AMBER: 2.5, Light.ALL_RED: 1.5, Light.WALK: 8.0, Light.CLEAR: 3.0,
	Light.CARS_READY: 1.0}
const MIN_GREEN := 5.0  ## the cars get at least this long
const REQUEST_DELAY := 1.5  ## from the button to amber
const STOP_BACK := 1.2  ## the stop lines are this far before a crossing
const WAIT_REACH := TownMap.CURB_ZONE + 0.2  ## how far from the kerb a child counts as waiting
const LOOK_AHEAD := 45.0

const FACE := 0.33  ## the lamps are this far in front of the middle of the post

var map: TownMap
var light := Light.CARS_GREEN
var requested := false
var hold := false  ## keeps the cars' green although someone pressed the button
## A child is waiting at the zebra crossing, or on it.
var zebra_wanted := false

var _t := 0.0
var _request_t := 0.0
var _stopping := {}  ## car -> the x of the crossing it has decided to stop at
var _lamps := {}  ## "car_red", "car_amber", "car_green", "walk", "stop", "button" -> [MeshInstance3D]
var _on := {}  ## lamp name -> [material on, material off]


func _init(town_map: TownMap) -> void:
	map = town_map


func _ready() -> void:
	for c in TownMap.CROSSINGS:
		if c.kind == "ampel":
			_build_ampel(c)
	_show()


func walk_ok() -> bool:
	return light == Light.WALK


func ampel() -> Dictionary:
	for c in TownMap.CROSSINGS:
		if c.kind == "ampel":
			return c
	return {}


func zebra() -> Dictionary:
	for c in TownMap.CROSSINGS:
		if c.kind == "zebra":
			return c
	return {}


func tick(dt: float, walker: Variant) -> void:
	var at: Dictionary = map.crossing_at(walker, WAIT_REACH) if walker != null else {}
	zebra_wanted = at.get("kind", "") == "zebra"
	if at.get("kind", "") == "ampel" and light == Light.CARS_GREEN and not requested:
		requested = true
		_request_t = 0.0
		_show()
	_t += dt
	if light == Light.CARS_GREEN:
		_request_t += dt
		if requested and _request_t >= REQUEST_DELAY and _t >= MIN_GREEN and not hold:
			_switch(Light.CARS_AMBER)
	elif _t >= DURATION[light]:
		_switch(NEXT[light])


func _switch(l: Light) -> void:
	light = l
	_t = 0.0
	if l == Light.WALK:
		requested = false
	_show()
	changed.emit(l)


## Free road to the stop line of a closed crossing ahead, for a car on the Schulstraße, in the same
## terms as the gap to the car in front; or INF. A car that can no longer stop in time drives on;
## one that has started to stop sees it through.
func stop_gap(c: Car) -> float:
	var road := map.collector
	if c.reckless or not road.contains(c.position) or absf(c.heading.x) < 0.9:
		_stopping.erase(c)
		return INF
	var d := signf(c.heading.x)
	var best := INF
	for x in TownMap.CROSSINGS:
		if not _closed(x):
			if _stopping.get(c) == x.x:
				_stopping.erase(c)
			continue
		var line: float = x.x - d * (TownMap.CROSSING_HALF + STOP_BACK)
		var ahead: float = (line - c.position.x) * d - c.half_length
		if ahead < -1.5 or ahead > LOOK_AHEAD:
			continue
		if _stopping.get(c) == x.x or ahead >= c.stopping_distance() * 0.7 or c.speed < 2.0:
			_stopping[c] = x.x
			# aim for a gentler stop than the car could make, so it gets there in time
			best = minf(best, maxf(ahead, 0.0) * 0.6 + 2.5)
	return best


## Lets go of a car that leaves.
func forget(c: Car) -> void:
	_stopping.erase(c)


func _closed(x: Dictionary) -> bool:
	if x.kind == "zebra":
		return zebra_wanted
	return light != Light.CARS_GREEN and light != Light.CARS_READY


## Is a car still driving toward the zebra or over it? The first car in each lane decides; the ones
## behind it can't get past.
func zebra_cars_coming(cars: Array[Car]) -> bool:
	var x: float = zebra().x
	for d in [1.0, -1.0]:
		var first: Car = null
		var first_ahead := INF
		for c in cars:
			if not map.collector.contains(c.position) or c.heading.x * d < 0.9:
				continue
			var ahead: float = (x - c.position.x) * d
			if ahead + c.half_length + TownMap.CROSSING_HALF < 0.0 or ahead > LOOK_AHEAD:
				continue
			if ahead < first_ahead:
				first_ahead = ahead
				first = c
		if first != null and first.speed > 0.5:
			return true
	return false


# --- the light -----------------------------------------------------------------------------------

func _show() -> void:
	var cars_red := light != Light.CARS_GREEN and light != Light.CARS_AMBER
	_light("car_red", cars_red)
	_light("car_amber", light == Light.CARS_AMBER or light == Light.CARS_READY)
	_light("car_green", light == Light.CARS_GREEN)
	_light("walk", light == Light.WALK)
	_light("stop", light != Light.WALK)
	_light("button", requested)


func _light(name_key: String, on: bool) -> void:
	for mi in _lamps.get(name_key, []):
		(mi as MeshInstance3D).material_override = _on[name_key][0 if on else 1]


func _build_ampel(c: Dictionary) -> void:
	_lamp_materials("car_red", Color(1.0, 0.15, 0.1))
	_lamp_materials("car_amber", Color(1.0, 0.65, 0.05))
	_lamp_materials("car_green", Color(0.2, 1.0, 0.45))
	_lamp_materials("stop", Color(1.0, 0.15, 0.1), Signs.figure(false))
	_lamp_materials("walk", Color(0.2, 1.0, 0.45), Signs.figure(true))
	_lamp_materials("button", Color(1.0, 0.85, 0.3))
	for post in map.crossing_posts(c):
		var pole := Shapes.new()
		pole.at.origin = post.pos
		pole.finish("metal").turned([Vector2(0.13, 0.0), Vector2(0.13, 0.03), Vector2(0.085, 0.06), Vector2(0.075, 0.5),
			Vector2(0.062, 3.32), Vector2(0.066, 3.33), Vector2(0.05, 3.38), Vector2(0.0, 3.40)], Color(0.60, 0.62, 0.64), 20)
		_model(self, pole)
		# the head for the cars, with red, amber and green, on a white-edged board
		var head := _head(post.pos + Vector3(0, 2.72, 0), post.cars, 0.34, 1.02, [0.33, 0.0, -0.33], true)
		for i in 3:
			var key: String = ["car_red", "car_amber", "car_green"][i]
			var disc := MeshInstance3D.new()
			var m := SphereMesh.new()  # a lens, a little domed
			m.radius = 0.115
			m.height = 0.05
			m.is_hemisphere = false
			disc.mesh = m
			disc.rotation.x = PI / 2
			disc.position = Vector3(0, 0.33 - i * 0.33, FACE)
			head.add_child(disc)
			_add_lamp(key, disc)
		# the head for people across the road: red man above, green man below
		var ped := _head(post.pos + Vector3(0, 1.85, 0), post.across, 0.35, 0.78, [0.18, -0.18], false)
		for i in 2:
			var quad := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.27, 0.33)
			quad.mesh = q
			quad.position = Vector3(0, 0.18 - i * 0.36, FACE + 0.006)
			ped.add_child(quad)
			_add_lamp("stop" if i == 0 else "walk", quad)
		# the button box, toward the kerb this post stands on
		var button := Node3D.new()
		button.position = post.pos + Vector3(0, 1.1, 0)
		button.rotation.y = atan2(-post.across.x, -post.across.z)
		add_child(button)
		var box := Shapes.new().finish("satin")
		box.box(Vector3(0, 0, 0.08), Vector3(0.18, 0.30, 0.12), Color(0.98, 0.78, 0.1), Basis.IDENTITY, 0.02)
		box.box(Vector3(0, -0.02, 0.142), Vector3(0.13, 0.13, 0.008), Color(0.12, 0.13, 0.15), Basis.IDENTITY, 0.003)
		box.ball(Vector3(0, -0.02, 0.145), 0.045, Color(0.82, 0.84, 0.86), 8, 16, Vector3(1, 1, 0.45))
		for y in [-0.11, 0.11]:  # the clamps round the pole
			box.finish("metal").tube(Vector3(0, y - 0.012, 0), Vector3(0, y + 0.012, 0), 0.084, 0.084, Color(0.72, 0.74, 0.76), 16)
		_model(button, box)
		var lamp := MeshInstance3D.new()
		var bq := QuadMesh.new()
		bq.size = Vector2(0.11, 0.045)
		lamp.mesh = bq
		lamp.position = Vector3(0, 0.095, 0.146)
		button.add_child(lamp)
		_add_lamp("button", lamp)


## A signal head beside the post at `pos`, its lamps (heights in `lamps`) toward `face`: a housing in
## one part per lamp with a visor over each, ribs on the back and two arms to the post. The lamps go
## to z = FACE.
func _head(pos: Vector3, face: Vector3, wide: float, tall: float, lamps: Array, board: bool) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = atan2(face.x, face.z)
	add_child(n)
	var dark := Color(0.17, 0.18, 0.19)
	var s := Shapes.new().finish("satin")
	var each := tall / lamps.size()
	var mid := FACE - 0.10
	for y: float in lamps:
		s.box(Vector3(0, y, mid), Vector3(wide, each - 0.012, 0.18), dark, Basis.IDENTITY, 0.025)
		s.box(Vector3(0, y, mid - 0.10), Vector3(wide - 0.08, each - 0.09, 0.05), dark.lightened(0.05), Basis.IDENTITY, 0.02)
		for k in 3:
			s.box(Vector3(0, y + (k - 1) * 0.07, mid - 0.13), Vector3(wide - 0.14, 0.014, 0.02), dark.lightened(0.10))
		for x in [-1.0, 1.0]:  # hinge and catch
			s.box(Vector3(x * (wide * 0.5 + 0.004), y + 0.08, mid + 0.04), Vector3(0.02, 0.05, 0.03), dark.lightened(0.14), Basis.IDENTITY, 0.005)
		if board:
			_visor(s, Vector3(0, y, FACE - 0.012), 0.132, 0.20, dark)
		else:
			s.box(Vector3(0, y + each * 0.5 - 0.018, FACE + 0.045), Vector3(wide - 0.04, 0.012, 0.11), dark)
			for x in [-1.0, 1.0]:
				s.box(Vector3(x * (wide * 0.5 - 0.026), y + 0.05, FACE + 0.025), Vector3(0.012, each - 0.13, 0.07), dark)
	if board:
		s.box(Vector3(0, 0, mid - 0.03), Vector3(wide + 0.26, tall + 0.24, 0.012), Color(0.93, 0.93, 0.91), Basis.IDENTITY, 0.004)
		s.box(Vector3(0, 0, mid - 0.03), Vector3(wide + 0.19, tall + 0.17, 0.018), dark, Basis.IDENTITY, 0.004)
	s.finish("metal")
	for y in [-1.0, 1.0]:
		var at_y: float = y * (tall * 0.5 - 0.10)
		s.box(Vector3(0, at_y, (mid - 0.14) * 0.5), Vector3(0.06, 0.045, mid - 0.10), Color(0.62, 0.64, 0.66), Basis.IDENTITY, 0.006)
		s.tube(Vector3(0, at_y - 0.03, 0), Vector3(0, at_y + 0.03, 0), 0.085, 0.085, Color(0.62, 0.64, 0.66), 16)
	_model(n, s)
	return n


## The hood over a round lamp: a tube cut off slanting, open below.
static func _visor(s: Shapes, at: Vector3, r: float, reach: float, col: Color) -> void:
	var last := []
	for i in 19:
		var a := lerpf(-0.75, PI + 0.75, i / 18.0)
		var o := Vector3(cos(a), sin(a), 0)
		var z := reach * lerpf(0.30, 1.0, smoothstep(-0.7, 0.9, sin(a)))
		var now := [at + o * r, at + o * r + Vector3(0, 0, z), o]
		if not last.is_empty():
			var out: Vector3 = (o + (last[2] as Vector3)).normalized()
			s.sheet([last[0], last[1], now[1], now[0]], out, col)
			var inner := out * -0.006
			s.sheet([(last[0] as Vector3) + inner, (last[1] as Vector3) + inner, (now[1] as Vector3) + inner, (now[0] as Vector3) + inner], -out, col.darkened(0.3))
			s.sheet([last[1], (last[1] as Vector3) + inner, (now[1] as Vector3) + inner, now[1]], Vector3.BACK, col.lightened(0.12))
		last = now


static func _model(to: Node3D, s: Shapes) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	to.add_child(mi)


func _add_lamp(key: String, mi: MeshInstance3D) -> void:
	if not _lamps.has(key):
		_lamps[key] = []
	_lamps[key].append(mi)


func _lamp_materials(key: String, color: Color, tex: Texture2D = null) -> void:
	var on := StandardMaterial3D.new()
	on.albedo_color = color
	on.emission_enabled = true
	on.emission = color
	on.emission_energy_multiplier = 2.5
	var off := StandardMaterial3D.new()
	off.albedo_color = color.darkened(0.8)
	if tex:
		for m in [on, off]:
			m.albedo_texture = tex
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		on.emission_texture = tex
	_on[key] = [on, off]
