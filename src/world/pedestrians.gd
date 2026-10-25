extends Node3D
## People strolling up and down the sidewalks and along the square, so the town feels lived in.

const MODELS := ["character-female-a", "character-female-b", "character-female-c", "character-female-e",
	"character-female-f", "character-male-a", "character-male-b", "character-male-c", "character-male-d",
	"character-male-e", "character-male-f"]
const SCALE := 2.5
const COUNT := 22

var map: TownMap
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
			"speed": rng.randf_range(1.1, 1.6), "side": rng.randf_range(-way[2], way[2])}
		var players := n.find_children("*", "AnimationPlayer", true, false)
		if players.size() > 0:
			var ap: AnimationPlayer = players[0]
			var anim := ap.get_animation("walk")
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
				ap.play("walk")
				ap.speed_scale = w.speed / 1.3
				ap.seek(rng.randf() * anim.length, true)
		_walkers.append(w)
		_place(w)


func _process(dt: float) -> void:
	for w in _walkers:
		var length: float = (w.a as Vector3).distance_to(w.b)
		w.t += w.dir * w.speed * dt / length
		if w.t > 1.0 or w.t < 0.0:
			w.t = clampf(w.t, 0.0, 1.0)
			w.dir = -w.dir
		_place(w)


func _place(w: Dictionary) -> void:
	var a: Vector3 = w.a
	var b: Vector3 = w.b
	var heading: Vector3 = (b - a).normalized() * w.dir
	var n: Node3D = w.node
	n.position = a.lerp(b, w.t) + Vector3(-heading.z, 0, heading.x) * w.side
	n.rotation.y = atan2(heading.x, heading.z)
