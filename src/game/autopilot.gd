class_name Autopilot
extends RefCounted
## Scripted walking for demos, screenshots and tests. Each step sets a move and/or a yaw and lasts for
## some seconds, or walks to a point.

const Y := TownMap.SIDEWALK_Y
## How far the head turns for a look: well past LookCheck.TURN_DEG, and short of 90 degrees so the
## swing from one side to the other always passes the front, never the back.
const LOOK := 1.4
## The way through each errand: points to walk to, and kerbs where to look (the yaw that faces
## straight across the street).
const ROUTES := [
	[{"to": Vector3(-3.6, Y, 42.0)}, {"look": -PI / 2}, {"to": Vector3(4.9, Y, 42.0)}],
	[{"to": Vector3(4.3, Y, 22.5)}, {"to": Vector3(4.3, Y, 20.3)}, {"to": Vector3(8.0, Y, 19.6)}, {"look": 0.0},
		{"to": Vector3(8.0, Y, 12.0)}, {"to": Vector3(30.0, Y, 11.4)}],
	[{"to": Vector3(4.3, Y, 11.8)}, {"to": Vector3(4.3, Y, -30.5)}, {"to": Vector3(20.0, Y, -32.5)}, {"look": 0.0},
		{"to": Vector3(20.0, Y, -40.5)}, {"to": Vector3(20.0, Y, -82.5)}, {"to": Vector3(-6.0, Y, -89.0)}],
	[{"to": Vector3(20.0, Y, -82.5)}, {"to": Vector3(20.0, Y, -39.6)}, {"look": PI}, {"to": Vector3(20.0, Y, -31.8)},
		{"to": Vector3(4.3, Y, -31.5)}, {"to": Vector3(3.6, Y, -20.0)}, {"look": PI / 2}, {"to": Vector3(-4.2, Y, -20.0)},
		{"to": Vector3(-4.3, Y, 11.0)}, {"to": Vector3(-8.0, Y, 12.4)}, {"look": PI}, {"to": Vector3(-8.0, Y, 20.2)},
		{"to": Vector3(-4.4, Y, 20.5)}, {"to": Vector3(-4.9, Y, 41.6)}],
]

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
	if finished:
		_i += 1
		_t = 0.0


## The autopilot for --demo=<kind> on errand i, or null:
## careful walks the route and looks left, right, left at every kerb; careless walks it without
## looking; glance walks to the first kerb and looks left only; straight just walks ahead.
static func demo(kind: String, i: int) -> Autopilot:
	if kind == "straight":
		return Autopilot.new([{"move": Vector2(0, 1), "sec": 60.0}])
	if kind not in ["careful", "careless", "glance"]:
		return null
	var out := []
	for node in ROUTES[i]:
		if not node.has("look"):
			out.append(node)
			continue
		var across: float = node.look
		if kind == "glance":
			out.append({"yaw": across + LOOK, "sec": 60.0})
			break
		if kind == "careful":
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
