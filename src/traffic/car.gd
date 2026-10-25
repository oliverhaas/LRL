class_name Car
extends Node3D
## A car driving along a lane. It keeps its distance to the car in front, and brakes for a person on
## the road ahead if it still can; if it is too close to stop, it can't.

const MODELS := ["sedan", "sedan-sports", "hatchback-sports", "suv", "suv-luxury", "taxi", "van", "police",
	"delivery"]
const SCALE := 1.35
const BRAKE := 7.0  ## m/s^2
const REACTION := 0.4  ## seconds before the driver reacts
const ACCEL := 2.5

var dir := 1.0  ## +1 drives east, -1 west
var lane_z := 0.0
var cruise := 11.0
var speed := 11.0
var half_length := 1.7
var half_width := 1.0
var honked := false
var hit_someone := false
var halted := false

var _wheels: Array[Node3D] = []
var _wheel_r := 0.4
var _engine: AudioStreamPlayer3D


func setup(model: String, lane: float, direction: float, start_x: float, cruise_speed: float) -> void:
	lane_z = lane
	dir = direction
	cruise = cruise_speed
	speed = cruise_speed
	var m: Node3D = load("res://assets/kenney/cars/%s.glb" % model).instantiate()
	m.scale = Vector3.ONE * SCALE
	add_child(m)
	position = Vector3(start_x, Street.ROAD_Y, lane)
	rotation.y = PI / 2 * dir
	for w in m.find_children("wheel*", "", true, false):
		_wheels.append(w)
	half_length = 1.72 if model != "delivery" else 2.0
	half_width = 1.0


func add_engine_sound(stream: AudioStream) -> void:
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = stream
	_engine.unit_size = 4.0
	_engine.max_distance = 70.0
	_engine.volume_db = -14.0
	_engine.bus = "Master"
	add_child(_engine)
	_engine.play(randf() * 0.9)


## Distance along the lane from this car's nose to a point (negative when the point is behind).
func ahead_distance(p: Vector3) -> float:
	return (p.x - position.x) * dir - half_length


func stopping_distance() -> float:
	return speed * REACTION + speed * speed / (2.0 * BRAKE)


func in_my_lane(p: Vector3, margin := 0.4) -> bool:
	return absf(p.z - lane_z) < half_width + margin


## Does the car's body overlap a round walker at p?
func overlaps(p: Vector3, radius: float) -> bool:
	var dx := absf(p.x - position.x)
	var dz := absf(p.z - position.z)
	return dx < half_length + radius and dz < half_width + radius


## leader_gap: free road to the car in front (INF when none). walker: where the player is, or null.
func tick(dt: float, leader_gap: float, walker: Variant) -> void:
	var want := cruise
	if leader_gap < 14.0:
		want = minf(want, maxf(0.0, (leader_gap - 4.0) * 1.2))
	if walker != null and not hit_someone:
		var w: Vector3 = walker
		var d := ahead_distance(w)
		if Street.is_on_road(w) and in_my_lane(w, 0.8) and d > 0.0 and d < 45.0:
			if d > stopping_distance() * 0.8 + 1.0 or speed < 1.0:
				want = 0.0 if d < 25.0 + speed else want * 0.5
				if not honked and d < 30.0:
					honked = true
					_honk()
	if hit_someone or halted:
		want = 0.0
	var rate := BRAKE if want < speed else ACCEL
	if hit_someone:
		rate = BRAKE * 3.0  # slams the brakes, so it doesn't roll over the child it just knocked away
	speed = move_toward(speed, want, rate * dt)
	position.x += dir * speed * dt
	for w in _wheels:
		w.rotate_object_local(Vector3.RIGHT, speed * dt / _wheel_r)
	if _engine:
		_engine.pitch_scale = 0.7 + speed / cruise * 0.5


func _honk() -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = preload("res://assets/sfx/horn_car.wav")
	p.unit_size = 8.0
	p.volume_db = -4.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
