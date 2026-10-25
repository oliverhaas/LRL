extends Node3D
## People walking up and down the sidewalks, so the street feels lived in.

const MODELS := ["character-female-a", "character-female-b", "character-female-c", "character-female-e",
	"character-female-f", "character-male-a", "character-male-b", "character-male-c", "character-male-d",
	"character-male-e", "character-male-f"]
const SCALE := 2.5
const COUNT := 10

var _walkers: Array[Dictionary] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in COUNT:
		var n: Node3D = load("res://assets/kenney/characters/%s.glb" % MODELS[i % MODELS.size()]).instantiate()
		n.scale = Vector3.ONE * SCALE
		add_child(n)
		var side := 1.0 if i % 2 == 0 else -1.0
		var w := {
			"node": n, "dir": 1.0 if rng.randf() < 0.5 else -1.0, "speed": rng.randf_range(1.1, 1.6),
			"z": side * rng.randf_range(7.2, 8.8),
		}
		n.position = Vector3(rng.randf_range(-Street.BLOCK_END, Street.BLOCK_END), Street.SIDEWALK_Y, w.z)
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


func _process(dt: float) -> void:
	for w in _walkers:
		var n: Node3D = w.node
		n.position.x += w.dir * w.speed * dt
		if absf(n.position.x) > Street.BLOCK_END + 0.5:
			w.dir = -signf(n.position.x)
		n.rotation.y = PI / 2 * w.dir
