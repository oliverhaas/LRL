class_name Car
extends Node3D
## A car following a path through the streets. It keeps its distance to the car in front, slows down
## for bends, waits until a junction is free, and brakes for a person on the road ahead if it still
## can; if it is too close to stop, it can't. Before a turn it blinks. A bike (setup_bike) is a cyclist
## on the Radweg: it rings its bell instead of honking.

const MODELS := ["sedan", "sedan-sports", "hatchback-sports", "suv", "suv-luxury", "taxi", "van", "police",
	"delivery"]
const TRUCKS := ["truck", "truck-flat", "delivery", "garbage-truck", "delivery-flat"]
const SCALE := 1.35
const BRAKE := 7.0  ## m/s^2, full braking
const EASE := 3.5  ## m/s^2, braking for bends, stop lines and the car in front
const REACTION := 0.4  ## seconds before the driver reacts
const ACCEL := 2.5
const LOOKAHEAD := 40.0
const BLINK_DIST := 30.0  ## it starts to blink this far before a turn
const BLINK_SEC := 0.7  ## one on and off of the blinker
const WALKING_PACE := 2.5  ## m/s, in the Spielstraße

var cruise := 8.3
var speed := 8.3
var half_length := 1.7
var half_width := 1.0
var heading := Vector3(0, 0, 1)
## The rest of the route: points, and for each a speed limit, a junction mark (+n: entering
## junction n-1 here, -n: leaving it, 0: nothing), a new cruising speed from there on (0: keep) and
## the way it turns there (+1 right, -1 left, 0 straight on).
var path: Array[Vector3] = []
var limits: Array[float] = []
var marks: Array[int] = []
var cruises: Array[float] = []
var turns: Array[int] = []
var temper := 0.0  ## this driver's speed above or below the limit
## Where the planned route ends: on which road, which way, and where along it.
var plan_road: Road
var plan_dir := 1
var plan_s := 0.0
var leaving := false  ## the route runs out of the map; the car goes when it gets there
var holds := -1  ## the junction this car has reserved
var honked := false
var hit_someone := false
var halted := false
var reckless := false  ## drives through red lights and zebra crossings
var bike := false
## A person on the road this far ahead (plus a metre per m/s) makes the driver stop, farther away
## only slow down.
var caution := 25.0
## The way it turns at the next junction (+1 or -1 along the other street, as Traffic plans turns);
## 0: traffic picks.
var want_turn := 0
var blink := 0  ## the blinker that is on: +1 right, -1 left, 0 none

var _wheels: Array[Node3D] = []
var _wheel_r := 0.4
var _engine: AudioStreamPlayer3D
var _blinkers: Array[Node3D] = []  ## front and back on the right, then on the left
var _blink_t := 0.0


func setup(model: String, pos: Vector3, facing: Vector3, cruise_speed: float, scale_by := SCALE) -> void:
	cruise = cruise_speed
	speed = cruise_speed
	var m: Node3D = load("res://assets/kenney/cars/%s.glb" % model).instantiate()
	m.scale = Vector3.ONE * scale_by
	add_child(m)
	Bodywork.dress(m, model, get_instance_id())
	_add_blinkers(global_transform.affine_inverse() * Town.mesh_aabb(m))  # before it turns
	position = pos
	heading = facing.normalized()
	rotation.y = atan2(heading.x, heading.z)
	for w in m.find_children("wheel*", "", true, false):
		_wheels.append(w)
	half_length = 1.72 * scale_by / SCALE
	if model in TRUCKS:
		half_length = 2.3 * scale_by / SCALE
	half_width = 1.0 * scale_by / SCALE


## A cyclist instead of a car. seed picks the bike and the rider.
func setup_bike(pos: Vector3, facing: Vector3, cruise_speed: float, seed_value: int, racer := false) -> void:
	cruise = cruise_speed
	speed = cruise_speed
	bike = true
	caution = 8.0
	half_length = Bike.BASE + Bike.WHEEL_R + 0.05
	half_width = 0.35
	add_child(Bike.new(racer, seed_value))
	position = pos
	heading = facing.normalized()
	rotation.y = atan2(heading.x, heading.z)


func add_point(p: Vector3, limit: float, mark := 0, new_cruise := 0.0, turn := 0) -> void:
	path.append(p)
	limits.append(limit)
	marks.append(mark)
	cruises.append(new_cruise)
	turns.append(turn)


func add_engine_sound(stream: AudioStream) -> void:
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = stream
	_engine.unit_size = 4.0
	_engine.max_distance = 60.0
	_engine.volume_db = -14.0
	add_child(_engine)
	_engine.play(randf() * 0.9)


## Unit vector to the car's right.
func right() -> Vector3:
	return Vector3(-heading.z, 0, heading.x)


## p in the car's frame: x = ahead of the centre, y = to the right.
func local(p: Vector3) -> Vector2:
	var d := p - position
	return Vector2(d.dot(heading), d.dot(right()))


func stopping_distance() -> float:
	return speed * REACTION + speed * speed / (2.0 * BRAKE)


## Does the car's body overlap a round walker at p?
func overlaps(p: Vector3, radius: float) -> bool:
	var l := local(p)
	return absf(l.x) < half_length + radius and absf(l.y) < half_width + radius


## leader_gap: free road to the car in front (INF when none). walker: a person on the road, or null.
## owners: junction index -> the car that has reserved it.
func tick(dt: float, leader_gap: float, walker: Variant, owners: Dictionary) -> void:
	var want := minf(cruise, _plan_speed(owners))
	if leader_gap < 30.0:
		want = minf(want, sqrt(2.0 * EASE * maxf(0.0, leader_gap - 2.5)))
	if walker != null and not hit_someone:
		var l := local(walker)
		var d := l.x - half_length
		if absf(l.y) < half_width + 1.0 and d > 0.0 and d < 45.0:
			if d > stopping_distance() * 0.8 + 1.0 or speed < 1.0:
				# at walking pace already, it does not go slower until it has to stop
				var slow := 1.0 if cruise <= WALKING_PACE else 0.5
				want = 0.0 if d < caution + speed else want * slow
				if not honked and d < caution + 5.0:
					honk()
	if hit_someone or halted:
		want = 0.0
	var rate := ACCEL
	if want < speed:
		rate = BRAKE if halted or want < speed - 2.0 else EASE
	if hit_someone:
		rate = BRAKE * 3.0  # slams the brakes, so it doesn't roll over the child it just knocked away
	speed = move_toward(speed, want, rate * dt)
	_advance(speed * dt, owners)
	rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), 1.0 - exp(-dt * 14.0))
	roll(speed * dt)
	_update_blink(dt)
	if _engine:
		_engine.pitch_scale = 0.7 + speed / maxf(cruise, 1.0) * 0.5


## Turns the wheels for `dist` metres of driving (negative: backwards).
func roll(dist: float) -> void:
	for w in _wheels:
		w.rotate_object_local(Vector3.RIGHT, dist / _wheel_r)


## How far the car drives until its middle crosses the line across r at s along it, or INF when its
## route does not cross it. A car still across the line is at 0.
func distance_to(r: Road, s: float) -> float:
	if r.contains(position) and absf(r.along(position) - s) < half_length + 0.5:
		return 0.0
	var d := 0.0
	var from := position
	for p in path:
		var a := r.along(from) - s
		var b := r.along(p) - s
		var seg := Vector2(p.x - from.x, p.z - from.z).length()
		if a * b <= 0.0 and a != b:
			var t := a / (a - b)
			if r.contains(from.lerp(p, t), 0.5):
				return d + seg * t
		d += seg
		from = p
	return INF


## Free road left on the route: the length of the path ahead.
func path_left() -> float:
	var total := 0.0
	var from := position
	for p in path:
		total += from.distance_to(p)
		from = p
	return total


## The fastest speed that still lets the car slow down in time for the bends and stop lines ahead,
## reserving junctions as it comes close to them.
func _plan_speed(owners: Dictionary) -> float:
	var want := INF
	var d := 0.0
	var from := position
	for i in path.size():
		d += Vector2(path[i].x - from.x, path[i].z - from.z).length()
		from = path[i]
		if d > LOOKAHEAD:
			break
		want = minf(want, sqrt(limits[i] * limits[i] + 2.0 * EASE * d))
		var m := marks[i]
		if m > 0:
			var j := m - 1
			var owner: Variant = owners.get(j)
			if owner != null and owner != self:
				return minf(want, sqrt(2.0 * EASE * maxf(0.0, d - half_length - 0.8)))  # nose at the line
			if d < 14.0 and holds != j:
				owners[j] = self
				holds = j
	return want


## Drives step metres along the path, up and down with its points (the ramps of the Spielstraße).
func _advance(step: float, owners: Dictionary) -> void:
	while step > 0.0 and path.size() > 0:
		var to := path[0] - position
		var rise := to.y
		to.y = 0.0
		var l := to.length()
		if l > 0.001:
			heading = to / l
		if l <= step:
			position = path[0]
			step -= l
			if marks[0] < 0 and holds == -marks[0] - 1:
				owners.erase(holds)
				holds = -1
			if cruises[0] > 0.0:
				cruise = cruises[0]
			path.pop_front()
			limits.pop_front()
			marks.pop_front()
			cruises.pop_front()
			turns.pop_front()
		else:
			position += to / l * step
			position.y += rise * step / l
			step = 0.0


## Gives up a reserved junction (when the car is removed).
func release(owners: Dictionary) -> void:
	if holds >= 0 and owners.get(holds) == self:
		owners.erase(holds)
	holds = -1


## Blinks toward the next turn within BLINK_DIST along the route.
func _update_blink(dt: float) -> void:
	var side := 0
	var d := 0.0
	var from := position
	for i in path.size():
		d += Vector2(path[i].x - from.x, path[i].z - from.z).length()
		from = path[i]
		if d > BLINK_DIST:
			break
		if turns[i] != 0:
			side = turns[i]
			break
	if side != blink:
		_blink_t = 0.0
	blink = side
	_blink_t += dt
	var on := blink != 0 and fmod(_blink_t, BLINK_SEC) < BLINK_SEC * 0.5
	for k in _blinkers.size():
		_blinkers[k].visible = on and (k < 2) == (blink > 0)


## Orange lights at the four corners of the body (box in the car's frame, nose toward +Z; its right
## is -X).
func _add_blinkers(box: AABB) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.05)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.0)
	mat.emission_energy_multiplier = 3.0
	var y := box.position.y + box.size.y * 0.4
	# big and a little proud of the body, so a child sees them from across the street
	for x in [box.position.x + 0.16, box.end.x - 0.16]:
		for z in [box.end.z + 0.02, box.position.z - 0.02]:
			var mi := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.36, 0.2, 0.12)
			mi.mesh = mesh
			mi.material_override = mat
			mi.position = Vector3(x, y, z)
			mi.visible = false
			add_child(mi)
			_blinkers.append(mi)


func honk() -> void:
	honked = true
	var p := AudioStreamPlayer3D.new()
	p.stream = preload("res://assets/sfx/bell.wav") if bike else preload("res://assets/sfx/horn_car.wav")
	p.unit_size = 8.0
	p.volume_db = -4.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
