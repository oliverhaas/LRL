class_name Autopilot
extends RefCounted
## Scripted walking for demos, screenshots and tests. Each step sets a move and/or a yaw and lasts for
## some seconds, walks to a point (within "near", default 0.4 m), or waits until `check` says it may
## go on ("zebra", "green", "driveway", "raser", "radweg", "abbieger"). A wait with "relook" (the yaw across the
## street) that took longer than RELOOK_SEC looks left, right, left again and waits again, so the
## looks are fresh when it goes. A "chase" step runs to wherever `target` says (the nearest bubble)
## until `check` says enough; with "aside" it goes to the edge while a car comes.

const Y := TownMap.SIDEWALK_Y
## How far the head turns for a look: well past LookCheck.TURN_DEG, and short of 90 degrees so the
## swing from one side to the other always passes the front, never the back.
const LOOK := 1.4
const RELOOK_SEC := 1.5
## The way through each errand: points to walk to, and kerbs where to look (the yaw that faces
## straight across the street).
const ROUTES := [
	[{"to": Vector3(-3.6, Y, 42.0)}, {"look": -PI / 2}, {"to": Vector3(4.9, Y, 42.0)}],
	[{"to": Vector3(4.3, Y, 22.5)}, {"to": Vector3(4.3, Y, 20.3)}, {"to": Vector3(8.0, Y, 19.6)}, {"look": 0.0},
		{"to": Vector3(8.0, Y, 12.0)}, {"to": Vector3(30.0, Y, 11.4)}],
	[{"sec": 4.0}, {"to": Vector3(30.6, Y, 12.4)}, {"look": PI}, {"to": Vector3(30.8, Y, 20.2)},
		{"to": Vector3(30.6, Y, 19.6)}, {"yaw": 0.0, "sec": 1.2}, {"look": 0.0}, {"to": Vector3(30.0, Y, 11.4)}],
	[{"to": Vector3(55.5, Y, 11.8)}, {"to": Vector3(60.9, Y, -0.3)}, {"chase": "bubbles", "aside": true},
		{"to": Vector3(55.5, Y, 11.8)}, {"to": Vector3(30.0, Y, 11.4)}],
	[{"to": Vector3(4.3, Y, 11.8)}, {"to": Vector3(4.3, Y, -30.5)}, {"to": Vector3(20.0, Y, -32.5)}, {"look": 0.0},
		{"to": Vector3(20.0, Y, -40.5)}, {"to": Vector3(20.0, Y, -82.5)}, {"to": Vector3(-6.0, Y, -89.0)}],
	[{"to": Vector3(20.0, Y, -82.5)}, {"to": Vector3(20.0, Y, -39.6)}, {"look": PI}, {"to": Vector3(20.0, Y, -31.8)},
		{"to": Vector3(4.3, Y, -31.5)}, {"to": Vector3(3.6, Y, -20.0)}, {"look": PI / 2}, {"to": Vector3(-4.2, Y, -20.0)},
		{"to": Vector3(-4.3, Y, 11.0)}, {"to": Vector3(-8.0, Y, 12.4)}, {"look": PI}, {"to": Vector3(-8.0, Y, 20.2)},
		{"to": Vector3(-4.4, Y, 20.5)}, {"to": Vector3(-4.9, Y, 41.6)}],
	[{"to": Vector3(-4.3, Y, 63.5)}, {"to": Vector3(-8.0, Y, 64.4)}, {"look": PI}, {"to": Vector3(-8.0, Y, 71.6)},
		{"to": Vector3(-4.3, Y, 72.5)}, {"to": Vector3(-4.3, Y, 84.4)}, {"wait": "driveway", "yaw": PI},
		{"to": Vector3(-4.5, Y, 98.0)}],
	[{"to": Vector3(-3.6, Y, 110.0)}, {"look": -PI / 2}, {"to": Vector3(4.3, Y, 110.0)},
		{"to": Vector3(4.3, Y, 118.6)}, {"to": Vector3(56.4, Y, 118.6)}, {"wait": "abbieger", "yaw": -PI / 2},
		{"look": -PI / 2}, {"wait": "abbieger", "yaw": -PI / 2, "relook": -PI / 2}, {"to": Vector3(63.6, Y, 118.6)},
		{"to": Vector3(73.2, Y, 118.35)}, {"to": Vector3(63.6, Y, 118.6)}, {"wait": "abbieger", "yaw": PI / 2},
		{"look": PI / 2}, {"wait": "abbieger", "yaw": PI / 2, "relook": PI / 2}, {"to": Vector3(56.4, Y, 118.6)},
		{"to": Vector3(4.3, Y, 118.6)}, {"to": Vector3(3.6, Y, 110.0)}, {"look": PI / 2},
		{"to": Vector3(-3.6, Y, 110.0)}, {"to": Vector3(-4.5, Y, 98.0)}],
	[{"to": Vector3(-3.6, Y, 110.0)}, {"look": -PI / 2}, {"to": Vector3(4.3, Y, 110.0)},
		{"to": Vector3(4.3, Y, 118.6)}, {"to": Vector3(30.0, Y, 118.6)}, {"to": Vector3(30.0, Y, 119.6)},
		{"wait": "zebra", "yaw": PI}, {"look": PI}, {"wait": "zebra", "yaw": PI}, {"to": Vector3(30.0, Y, 128.6)},
		{"to": Vector3(39.8, Y, 129.6)}],
	[{"to": Vector3(38.0, Y, 129.4)}, {"to": Vector3(-30.0, Y, 129.4)}, {"to": Vector3(-30.0, Y, 128.4)},
		{"yaw": 0.0, "sec": 0.5}, {"wait": "green", "yaw": 0.0}, {"to": Vector3(-30.0, Y, 119.6)},
		{"to": Vector3(-46.3, Y, 118.4)}],
	[{"to": Vector3(-31.0, Y, 118.6)}, {"to": Vector3(-30.0, Y, 119.6)}, {"yaw": PI, "sec": 0.5},
		{"wait": "green", "yaw": PI}, {"look": PI}, {"wait": "raser", "yaw": PI}, {"to": Vector3(-30.0, Y, 128.6)},
		{"to": Vector3(-39.8, Y, 129.6)}],
	[{"to": Vector3(8.0, Y, 129.4)}, {"to": Vector3(8.0, Y, 164.0)}, {"wait": "radweg", "yaw": PI}, {"look": PI},
		{"wait": "radweg", "yaw": PI, "relook": PI}, {"to": Vector3(8.0, Y, 168.2)}, {"to": Vector3(8.0, Y, 179.0)}],
	[{"to": Vector3(8.0, Y, 168.0)}, {"wait": "radweg", "yaw": 0.0}, {"look": 0.0},
		{"wait": "radweg", "yaw": 0.0, "relook": 0.0}, {"to": Vector3(8.0, Y, 163.8)}, {"to": Vector3(8.0, Y, 129.4)},
		{"to": Vector3(-30.0, Y, 129.4)}, {"to": Vector3(-30.0, Y, 128.4)}, {"yaw": 0.0, "sec": 0.5},
		{"wait": "green", "yaw": 0.0}, {"to": Vector3(-30.0, Y, 119.6)}, {"to": Vector3(-4.3, Y, 118.6)},
		{"to": Vector3(-4.3, Y, 72.8)},
		{"to": Vector3(-30.0, Y, 72.8)}, {"to": Vector3(-30.0, Y, 71.4), "near": 0.1},
		{"to": Vector3(-30.0, Y, 70.6), "near": 0.1}, {"look": 0.0}, {"to": Vector3(-30.0, Y, 64.0)},
		{"to": Vector3(-4.3, Y, 64.0)}, {"to": Vector3(-4.9, Y, 42.4)}],
]

var steps: Array = []
## Answers "may I cross now?" for wait steps; set by the game.
var check: Callable
## Where a chase step runs to: target.call(what, aside) gives {"to": where to go, "look": what to
## face once there}; either can be missing.
var target: Callable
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
		finished = Vector2(to.x, to.z).length() < s.get("near", 0.4)
	elif s.has("chase"):
		player.auto_move = Vector2.ZERO
		player.auto_yaw = null
		finished = check.is_valid() and check.call(s.chase)
		var aim: Dictionary = target.call(s.chase, s.get("aside", false)) if target.is_valid() else {}
		var to: Vector3 = aim.get("to", player.position) - player.position
		if not finished and Vector2(to.x, to.z).length() > 0.3:
			player.auto_yaw = atan2(-to.x, -to.z)
			player.auto_move = Vector2(0, 1) if absf(wrapf(player.auto_yaw - player.yaw, -PI, PI)) < 0.6 \
				else Vector2.ZERO
		elif not finished and aim.has("look"):
			var at: Vector3 = aim.look - player.position
			player.auto_yaw = atan2(-at.x, -at.z)
	else:
		player.auto_move = s.get("move", Vector2.ZERO)
		player.auto_yaw = s.get("yaw", null)
	if s.has("wait"):
		player.auto_move = Vector2.ZERO
		finished = check.is_valid() and check.call(s.wait)
	if s.has("sec"):
		finished = finished or _t >= s.sec
	if finished and s.has("relook") and _t > RELOOK_SEC:
		var again := look_steps(s.relook)
		again.append(s)
		for k in again.size():
			steps.insert(_i + 1 + k, again[k])
	if finished:
		_i += 1
		_t = 0.0


## The autopilot for --demo=<kind> on errand i, or null:
## careful walks the route and looks left, right, left at every kerb; careless walks it without
## looking or waiting; hasty waits for the light but goes at green without looking; impatient looks
## at every kerb but never waits; glance walks to the first kerb and looks left only; dodge steps out
## at the first kerb without looking and back just in time; straight just walks ahead.
static func demo(kind: String, i: int) -> Autopilot:
	if kind == "straight":
		return Autopilot.new([{"move": Vector2(0, 1), "sec": 60.0}])
	if kind not in ["careful", "careless", "hasty", "glance", "impatient", "dodge"]:
		return null
	var out := []
	for node in ROUTES[i]:
		if node.has("wait") and kind != "careful" and not (kind == "hasty" and node.wait == "green"):
			continue
		if node.has("chase") and kind != "careful":
			node = {"chase": node.chase}  # does not step aside for the car
		if not node.has("look"):
			out.append(node)
			continue
		var across: float = node.look
		if kind == "glance":
			out.append({"yaw": across + LOOK, "sec": 60.0})
			break
		if kind == "dodge":
			# out without looking, and back while turning left, just in time
			out.append_array([{"yaw": across, "sec": 0.5}, {"move": Vector2(0, 0.45), "yaw": across, "sec": 1.0},
				{"move": Vector2(0, -1), "yaw": across + LOOK, "sec": 0.6}, {"yaw": across + LOOK, "sec": 60.0}])
			break
		if kind == "careful" or kind == "impatient":
			out.append_array(look_steps(across))
	out.append({"sec": 60.0})
	return Autopilot.new(out)


## Face the street, look left, right, left and back to straight across, for a kerb where `across`
## faces the street.
static func look_steps(across: float) -> Array:
	return [
		{"yaw": across, "sec": 0.7},
		{"yaw": across + LOOK, "sec": 0.9},
		{"yaw": across - LOOK, "sec": 1.4},
		{"yaw": across + LOOK, "sec": 1.4},
		{"yaw": across, "sec": 0.5},
	]
