class_name Autopilot
extends RefCounted
## Scripted walking for demos, screenshots and tests. Each step sets a move and/or a yaw and lasts for
## some seconds, until the player passes a z line, or until a point is reached.

var steps: Array = []
var _i := 0
var _t := 0.0


func _init(script_steps: Array) -> void:
	steps = script_steps


func done() -> bool:
	return _i >= steps.size()


func tick(player: Player, dt: float) -> void:
	if done():
		player.auto_move = Vector2.ZERO
		player.auto_yaw = null
		return
	var s: Dictionary = steps[_i]
	_t += dt
	var finished := false
	if s.has("to"):
		var to: Vector3 = s.to - player.position
		player.auto_yaw = atan2(-to.x, -to.z)
		player.auto_move = Vector2(0, 1) if absf(wrapf(player.auto_yaw - player.yaw, -PI, PI)) < 0.6 else Vector2.ZERO
		finished = Vector2(to.x, to.z).length() < 0.4
	else:
		player.auto_move = s.get("move", Vector2.ZERO)
		player.auto_yaw = s.get("yaw", null)
	if s.has("sec"):
		finished = finished or _t >= s.sec
	if s.has("until_z"):
		finished = finished or player.position.z <= s.until_z
	if finished:
		_i += 1
		_t = 0.0


## Walks straight into the road without looking.
static func careless() -> Autopilot:
	return Autopilot.new([{"move": Vector2(0, 1), "sec": 30.0}])


## Walks to the curb, looks left, right, left, then crosses to the shop door.
static func careful() -> Autopilot:
	return Autopilot.new([
		{"move": Vector2(0, 1), "until_z": Street.CURB + 0.7},
		{"yaw": PI / 2, "sec": 1.0},
		{"yaw": -PI / 2, "sec": 1.3},
		{"yaw": PI / 2, "sec": 1.3},
		{"yaw": 0.0, "sec": 0.5},
		{"to": Street.SHOP_DOOR + Vector3(0, 0, 0.3)},
		{"sec": 30.0},
	])


## Walks to the curb and looks left, then waits (for screenshots of the curb chips).
static func glance() -> Autopilot:
	return Autopilot.new([
		{"move": Vector2(0, 1), "until_z": Street.CURB + 0.7},
		{"yaw": PI / 2, "sec": 30.0},
	])
