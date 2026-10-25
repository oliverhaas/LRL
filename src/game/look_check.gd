class_name LookCheck
extends RefCounted
## The crossing rule: at the curb, look left, then right, then left again, and go while that is fresh.
## A look counts when the head is turned far enough to one side and held there for a moment.

signal look_counted(step: int, side: String)

const SEQUENCE: Array[String] = ["left", "right", "left"]
const TURN_DEG := 60.0  ## how far the head must turn from straight across
const BACK_DEG := 140.0  ## turned further than this, the head looks back, away from the road
const HOLD_SEC := 0.25  ## how long it must stay there
const FRESH_SEC := 5.0  ## how long after the last look the sequence stays valid

var _clock := 0.0
var _step := 0
var _last_time := 0.0
var _held_side := ""
var _held_time := 0.0
var _counted := false


## Which way the head is turned relative to the crossing direction: "left", "right" or "".
static func side_of(look_dir: Vector3, across_dir: Vector3) -> String:
	var a := Vector3(look_dir.x, 0, look_dir.z)
	var b := Vector3(across_dir.x, 0, across_dir.z)
	if a.length_squared() < 0.0001 or b.length_squared() < 0.0001:
		return ""
	var ang := rad_to_deg(b.signed_angle_to(a, Vector3.UP))
	if absf(ang) > BACK_DEG:
		return ""
	if ang >= TURN_DEG:
		return "left"
	if ang <= -TURN_DEG:
		return "right"
	return ""


func update(look_dir: Vector3, across_dir: Vector3, at_curb: bool, dt: float) -> void:
	_clock += dt
	if _step > 0 and _clock - _last_time > FRESH_SEC:
		_step = 0
	var side := side_of(look_dir, across_dir) if at_curb else ""
	if side != _held_side:
		_held_side = side
		_held_time = 0.0
		_counted = false
		return
	if side == "" or _counted:
		return
	_held_time += dt
	if _held_time >= HOLD_SEC:
		_counted = true
		_count(side)


func _count(side: String) -> void:
	if _step < SEQUENCE.size() and side == SEQUENCE[_step]:
		_step += 1
		_last_time = _clock
		look_counted.emit(_step, side)
	elif _step > 0 and side == SEQUENCE[_step - 1]:
		_last_time = _clock  # the same side again keeps the sequence fresh


## How many steps of left-right-left are done (0 to 3).
func progress() -> int:
	return _step


func is_safe() -> bool:
	return _step == SEQUENCE.size() and _clock - _last_time <= FRESH_SEC


## The side the player has not checked yet, "" when the crossing is safe.
func missing_side() -> String:
	if is_safe():
		return ""
	return SEQUENCE[mini(_step, SEQUENCE.size() - 1)] if _step < SEQUENCE.size() else "left"


func reset() -> void:
	_step = 0
	_held_side = ""
	_held_time = 0.0
	_counted = false
