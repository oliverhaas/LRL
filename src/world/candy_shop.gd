extends Node3D
## The goal across the Hauptstraße: the candy shop BONBONS, built onto a town house, with a giant
## lollipop on each side of the front. The node sits on the building line, the shop's door at x = 0.

const LEFT := -3.6  ## the house reaches from here to the right


func _ready() -> void:
	var house: Node3D = load("res://assets/kenney/city/building-a.glb").instantiate()
	house.scale = Vector3.ONE * 10.0
	house.rotation.y = PI
	add_child(house)
	var box := Town.mesh_aabb(house)
	house.position = Vector3(LEFT - (box.position.x - global_position.x), 0,
		-(box.end.z - global_position.z) - Shopfront.DEPTH + 0.35)
	Facades.paint_with(house, Color(0.96, 0.84, 0.84), Color(0.72, 0.33, 0.22), true)
	var shop := Shopfront.new()
	shop.title = "BONBONS"
	shop.goods = "sweets"
	shop.stripe = Color(0.88, 0.20, 0.46)
	shop.wall = Color(0.97, 0.90, 0.86)
	add_child(shop)
	_lollipop(Vector3(-3.0, 0, 1.75), Color(0.90, 0.16, 0.42))
	_lollipop(Vector3(3.0, 0, 1.75), Color(0.10, 0.46, 0.80))


## Two ropes of sugar wound up together on a stick in an iron foot.
func _lollipop(pos: Vector3, colour: Color) -> void:
	var s := Shapes.new()
	s.at = Transform3D(Basis.IDENTITY, pos)
	s.finish("satin")
	s.turned([Vector2(0.26, 0.0), Vector2(0.24, 0.05), Vector2(0.07, 0.08), Vector2(0.06, 0.16), Vector2(0.0, 0.16)], Color(0.20, 0.20, 0.22), 18)
	s.tube(Vector3(0, 0.08, 0), Vector3(0, 1.75, 0), 0.045, 0.045, Color(0.95, 0.94, 0.90), 10)
	var middle := Vector3(0, 2.28, 0)
	var turns := 2.5
	for rope in 2:
		var last := Vector3.INF
		var n := 64
		for k in n + 1:
			var t := float(k) / n
			var a := t * turns * TAU + rope * PI
			var p := middle + Vector3(cos(a), sin(a), 0) * (0.03 + 0.50 * t)
			if last != Vector3.INF:
				s.tube(last, p, 0.058, 0.058, colour if rope == 0 else Color(0.97, 0.95, 0.92), 8, false)
				s.ball(p, 0.058, colour if rope == 0 else Color(0.97, 0.95, 0.92), 5, 8)
			last = p
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	add_child(mi)
