extends Node3D
## Lays out Kenney pieces at game scale to check orientation and proportions.
## SCENE=res://tools/inspect.tscn tools/screenshot.sh shots/inspect.png 2

func _ready() -> void:
	add_child(preload("res://src/util/shots.gd").new())
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.6, 0.75, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_put("res://assets/kenney/roads/road-straight.glb", Vector3(0, 0, 0), 10)
	_put("res://assets/kenney/roads/road-straight.glb", Vector3(10, 0, 0), 10)
	_put("res://assets/kenney/roads/road-crossing.glb", Vector3(-10, 0, 0), 10)
	_put("res://assets/kenney/roads/tile-low.glb", Vector3(0, 0, 10), 10)
	_put("res://assets/kenney/roads/light-square.glb", Vector3(4, 0, 6), 10)
	_put("res://assets/kenney/roads/traffic-light.glb", Vector3(-4, 0, 6), 10)
	_put("res://assets/kenney/city/building-a.glb", Vector3(0, 0, -12), 11)
	_put("res://assets/kenney/city/building-b.glb", Vector3(12, 0, -12), 11)
	_put("res://assets/kenney/cars/sedan.glb", Vector3(-3, 0, 2.5), 1.35)
	_put("res://assets/kenney/cars/garbage-truck.glb", Vector3(5, 0, -2.5), 1.6)
	_put("res://assets/kenney/characters/character-male-a.glb", Vector3(1, 0, 7), 2.6)
	_put("res://assets/models/elephant.glb", Vector3(-12, 0, 8), 0.0167)
	_put("res://assets/models/elephant_grey.glb", Vector3(12, 1.6, 8), 0.0171)
	var cam := Camera3D.new()
	cam.position = Vector3(6, 8, -40)
	cam.rotation_degrees = Vector3(-10, 180, 0)
	cam.fov = 60
	add_child(cam)


func _put(path: String, pos: Vector3, s: float) -> void:
	var n: Node3D = load(path).instantiate()
	n.position = pos
	n.scale = Vector3.ONE * s
	add_child(n)
	var aabb := _aabb(n)
	print(path.get_file(), " size ", aabb.size, " pos ", aabb.position)


func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).get_aabb()
		b = (m as MeshInstance3D).global_transform * b
		box = b if first else box.merge(b)
		first = false
	return box
