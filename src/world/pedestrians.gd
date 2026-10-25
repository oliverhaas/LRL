class_name Pedestrians
extends Node3D
## People strolling up and down the sidewalks and along the square, so the town feels lived in.
## They step aside for the child and stop when there is no room to pass, and they wait where
## `halt` says so (in front of a car backing out).

const MODELS := ["character-female-a", "character-female-b", "character-female-c", "character-female-e",
	"character-female-f", "character-male-a", "character-male-b", "character-male-c", "character-male-d",
	"character-male-e", "character-male-f"]
const SCALE := 2.5
const COUNT := 22
const CLEAR := 1.1  ## they pass the child this far to the side
const ROOM := 1.05  ## and may move this far off the middle of the sidewalk to do it
const SEES := 5.0  ## they start stepping aside this far ahead
const HEARS := 2.5  ## and for a child coming up behind them this far back
const SHIFT := 1.4  ## m/s sideways

var map: TownMap
var player: Node3D  ## the child, or null
var halt: Callable  ## halt.call(p): nobody steps onto p now; unset: everywhere is fine
var _walkers: Array[Dictionary] = []


func _init(town_map: TownMap) -> void:
	map = town_map


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var ways := map.walkways()
	for i in COUNT:
		var way: Array = ways[(i * 7) % ways.size()]
		var n: Node3D = load("res://assets/kenney/characters/%s.glb" % MODELS[i % MODELS.size()]).instantiate()
		n.scale = Vector3.ONE * SCALE
		add_child(n)
		var w := {"node": n, "a": way[0], "b": way[1], "t": rng.randf(), "dir": 1.0 if rng.randf() < 0.5 else -1.0,
			"speed": rng.randf_range(1.1, 1.6), "side": rng.randf_range(-way[2], way[2]), "off": 0.0, "go": 1.0,
			"pass": 0, "ap": null}
		w.off = w.side
		var players := n.find_children("*", "AnimationPlayer", true, false)
		if players.size() > 0:
			var ap: AnimationPlayer = players[0]
			for anim_name in ["walk", "idle"]:
				var anim := ap.get_animation(anim_name)
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR
			if ap.has_animation("walk"):
				ap.play("walk")
				ap.speed_scale = w.speed / 1.3
				ap.seek(rng.randf() * ap.get_animation("walk").length, true)
				w.ap = ap
		_walkers.append(w)
		_place(w, 0.0)


func _process(dt: float) -> void:
	for w in _walkers:
		var a: Vector3 = w.a
		var b: Vector3 = w.b
		var length := a.distance_to(b)
		var heading: Vector3 = (b - a) / length * w.dir
		var right := Vector3(-heading.z, 0, heading.x)
		var want: float = w.side
		var go := 1.0
		if player != null:
			var n: Node3D = w.node
			var ahead := (player.position - n.position).dot(heading)
			var lat := (player.position - a).dot(right)
			if ahead > -HEARS and ahead < SEES and absf(lat - w.off) < CLEAR + 0.05:
				if w.pass == 0:
					# the side with more room; when both have enough, the side they are on
					var up := clampf(lat + CLEAR, -ROOM, ROOM) - lat
					var down := lat - clampf(lat - CLEAR, -ROOM, ROOM)
					w.pass = 1 if up > down + 0.05 or (absf(up - down) <= 0.05 and w.off >= lat) else -1
				want = clampf(lat + CLEAR * w.pass, -ROOM, ROOM)
				if absf(lat - want) < 0.6 and ahead > -0.3 and ahead < 1.4:
					go = 0.0
			else:
				w.pass = 0
		var next: float = w.t + w.dir * w.speed * dt / length
		if halt.is_valid() and halt.call(a.lerp(b, clampf(next, 0.0, 1.0)) + right * w.off + heading * 0.7) \
				and not halt.call(a.lerp(b, w.t) + right * w.off):
			go = 0.0
		w.go = move_toward(w.go, go, dt * 4.0)
		w.off = move_toward(w.off, want, SHIFT * dt)
		w.t += w.dir * w.speed * w.go * dt / length
		if w.t > 1.0 or w.t < 0.0:
			w.t = clampf(w.t, 0.0, 1.0)
			w.dir = -w.dir
			w.off = -w.off  # same spot on the sidewalk, seen the other way round
			w.pass = -w.pass
		_animate(w)
		_place(w, signf(want - w.off) * minf(absf(want - w.off) * 4.0, 1.0) * SHIFT)


## Walks or stands, depending on how fast they go.
func _animate(w: Dictionary) -> void:
	var ap: AnimationPlayer = w.ap
	if ap == null:
		return
	if w.go < 0.1 and ap.current_animation == "walk" and ap.has_animation("idle"):
		ap.play("idle", 0.25)
		ap.speed_scale = 1.0
	elif w.go >= 0.1 and ap.current_animation != "walk":
		ap.play("walk", 0.25)
	if ap.current_animation == "walk":
		ap.speed_scale = w.speed / 1.3 * maxf(w.go, 0.3)


## sideways: how fast they are stepping aside, so they turn into it a little.
func _place(w: Dictionary, sideways: float) -> void:
	var a: Vector3 = w.a
	var b: Vector3 = w.b
	var heading: Vector3 = (b - a).normalized() * w.dir
	var right := Vector3(-heading.z, 0, heading.x)
	var n: Node3D = w.node
	n.position = a.lerp(b, w.t) + right * w.off
	var facing: Vector3 = heading * maxf(w.speed * w.go, 0.4) + right * sideways
	n.rotation.y = atan2(facing.x, facing.z)
