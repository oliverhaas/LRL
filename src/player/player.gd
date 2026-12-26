class_name Player
extends Node3D
## First-person walker, child height. Moves on the ground without physics: the town map gives the
## ground height and where a walker may go, and carries it up the footbridge stairs.
## yaw 0 looks north (-Z); positive yaw turns left.

signal stepped

const EYE := 1.15
const RADIUS := 0.3
const WALK := 3.2
const RUN := 5.4
const MOUSE_SENS := 0.0022
const STICK_TURN := 2.8
const KEY_TURN := 2.2

var yaw := 0.0
var pitch := 0.0
var controls := true
var map: TownMap
var on_bridge := false
var camera: Camera3D
## Autopilot input for demos and tests: move vector in local space (x right, y forward) and a yaw
## to turn to. Both are ignored when null.
var auto_move: Variant = null
var auto_yaw: Variant = null
## The game slows the walker down where it has to inch forward.
var speed_cap := INF

var _look_target: Variant = null
var _look_height := 1.4
var _bob := 0.0
var _speed := 0.0
var _step_phase := 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.05
	camera.far = 600.0
	camera.position = Vector3(0, EYE, 0)
	add_child(camera)
	camera.current = true


func place(pos: Vector3, facing_yaw: float) -> void:
	position = pos
	on_bridge = false
	position.y = map.walk_height(pos, false)
	yaw = facing_yaw
	pitch = 0.0
	_look_target = null
	_apply_view(0.0)


## Horizontal unit vector the head points at.
func look_dir() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


## Could the eyes see any of a box (its corners, see box())? Not when all of it lies beyond one edge
## of the view. Things hidden behind houses count as seen.
func sees(corners: PackedVector3Array) -> bool:
	for plane in camera.get_frustum():
		var beyond := true
		for c in corners:
			if not plane.is_point_over(c):
				beyond = false
				break
		if beyond:
			return false
	return true


## The corners of a box standing at `base`: `ahead` metres along dir, `behind` metres back,
## `half_width` to either side and `top` high.
static func box(base: Vector3, dir: Vector3, ahead: float, behind: float, half_width: float,
		top: float) -> PackedVector3Array:
	var left := Vector3(dir.z, 0, -dir.x)
	var out := PackedVector3Array()
	for a in [ahead, -behind]:
		for s in [half_width, -half_width]:
			for h in [0.0, top]:
				out.append(base + dir * a + left * s + Vector3.UP * h)
	return out


## Turns the head to follow target (looking at this height above it) until called with null. With
## controls on, the walker can still walk.
func force_look_at(target: Variant, height := 1.4) -> void:
	_look_target = target
	_look_height = height


func _unhandled_input(event: InputEvent) -> void:
	if not controls:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, -1.2, 1.2)


func tick(dt: float) -> void:
	var move := Vector2.ZERO
	var running := false
	if _look_target != null and is_instance_valid(_look_target):
		var to: Vector3 = (_look_target as Node3D).global_position + Vector3(0, _look_height, 0) - camera.global_position
		var want := atan2(-to.x, -to.z)
		yaw = lerp_angle(yaw, want, 1.0 - exp(-dt * 9.0))
		var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
		pitch = lerpf(pitch, clampf(want_pitch, -0.4, 0.4), 1.0 - exp(-dt * 6.0))
	elif controls:
		if auto_yaw != null:
			yaw = move_toward_angle(yaw, auto_yaw, STICK_TURN * dt)
		else:
			var look := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
			yaw -= (look.x * STICK_TURN + Input.get_axis("turn_left", "turn_right") * KEY_TURN) * dt
			pitch = clampf(pitch - look.y * STICK_TURN * 0.6 * dt, -1.2, 1.2)
	if controls:
		if auto_move != null:
			move = auto_move
		else:
			move = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
			running = Input.is_action_pressed("run")
	if move.length() > 1.0:
		move = move.normalized()
	var fwd := look_dir()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var target_speed := minf((RUN if running else WALK) * move.length(), speed_cap)
	var dir := (right * move.x + fwd * move.y)
	if dir.length() > 0.001:
		dir = dir.normalized()
	_speed = move_toward(_speed, target_speed, dt * 14.0)
	var walked: Array = map.walk(position + dir * _speed * dt, RADIUS, on_bridge)
	var p: Vector3 = walked[0]
	on_bridge = walked[1]
	p.y = lerpf(position.y, map.walk_height(p, on_bridge), 1.0 - exp(-dt * 18.0))
	position = p
	_apply_view(dt)


static func move_toward_angle(from: float, to: float, delta: float) -> float:
	var diff := wrapf(to - from, -PI, PI)
	return from + clampf(diff, -delta, delta)


func _apply_view(dt: float) -> void:
	var walking := _speed > 0.3
	if walking:
		_bob += dt * _speed * 2.4
		var phase := fmod(_bob, PI)
		if phase < _step_phase:
			stepped.emit()
		_step_phase = phase
	var bob := sin(_bob * 2.0) * 0.035 * clampf(_speed / WALK, 0.0, 1.0)
	camera.position = Vector3(0, EYE + bob, 0)
	camera.rotation = Vector3(pitch, yaw, sin(_bob) * 0.006 * _speed)
