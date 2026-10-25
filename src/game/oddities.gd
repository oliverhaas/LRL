class_name Oddities
extends RefCounted
## Punishers built from simple shapes, nose toward +Z like the car models: a steamroller and a giant
## snail, the slow ones for the Spielstraße.


## A green steamroller: a big red roller at the front, the boiler with its chimney, two big wheels at
## the back and a roofed cab. About 5 m long and 3.3 m high.
static func steamroller() -> Node3D:
	var root := Node3D.new()
	var green := _mat(Color(0.18, 0.42, 0.26))
	var red := _mat(Color(0.78, 0.16, 0.12))
	var black := _mat(Color(0.12, 0.12, 0.13))
	var brass := _mat(Color(0.86, 0.68, 0.28), 0.35, 0.8)
	_cylinder(root, red, 0.75, 1.9, Vector3(0, 0.75, 1.75), Vector3(0, 0, PI / 2))  # front roller
	_box(root, green, Vector3(0.5, 0.9, 0.5), Vector3(0, 1.75, 1.75))  # fork over the roller
	_cylinder(root, green, 0.62, 2.6, Vector3(0, 1.75, 0.4), Vector3(PI / 2, 0, 0))  # boiler
	_cylinder(root, brass, 0.64, 0.12, Vector3(0, 1.75, 1.0), Vector3(PI / 2, 0, 0))
	_cylinder(root, brass, 0.64, 0.12, Vector3(0, 1.75, -0.2), Vector3(PI / 2, 0, 0))
	_cylinder(root, black, 0.16, 1.2, Vector3(0, 2.85, 1.45), Vector3.ZERO)  # chimney
	_cylinder(root, brass, 0.22, 0.18, Vector3(0, 3.5, 1.45), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		_cylinder(root, red, 1.0, 0.45, Vector3(side * 1.05, 1.0, -1.3), Vector3(0, 0, PI / 2))  # big wheels
		_cylinder(root, black, 0.3, 0.5, Vector3(side * 1.08, 1.0, -1.3), Vector3(0, 0, PI / 2))
	_box(root, green, Vector3(1.6, 1.4, 1.3), Vector3(0, 1.6, -1.35))  # cab
	_box(root, black, Vector3(2.0, 0.08, 1.8), Vector3(0, 3.1, -1.2))  # roof
	for x in [-0.85, 0.85]:
		for z in [-0.45, -2.0]:
			_box(root, black, Vector3(0.07, 1.0, 0.07), Vector3(x, 2.6, z))
	return root


## A giant snail: a long soft body, two stalks with eyes and a big spiral shell, striped brown and
## orange. About 4 m long and 3 m high.
static func snail() -> Node3D:
	var root := Node3D.new()
	var skin := _mat(Color(0.80, 0.74, 0.50), 0.3)
	var shell_a := _mat(Color(0.55, 0.32, 0.16), 0.5)
	var shell_b := _mat(Color(0.90, 0.58, 0.22), 0.5)
	var white := _mat(Color(0.98, 0.98, 0.96), 0.3)
	var black := _mat(Color(0.05, 0.05, 0.06), 0.2)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.55
	capsule.height = 4.2
	body.mesh = capsule
	body.material_override = skin
	body.rotation.x = PI / 2
	body.scale = Vector3(1.3, 1.0, 0.75)  # wide and flat
	body.position = Vector3(0, 0.42, 0.1)
	root.add_child(body)
	_sphere(root, skin, 0.62, Vector3(0, 0.75, 1.65))  # head
	for side in [-1.0, 1.0]:
		var stalk := _cylinder(root, skin, 0.08, 0.9, Vector3(side * 0.28, 1.5, 1.85), Vector3(0.35, 0, side * 0.3))
		stalk.name = "stalk"
		var eye := Vector3(side * 0.42, 1.95, 2.0)
		_sphere(root, white, 0.2, eye)
		_sphere(root, black, 0.09, eye + Vector3(0, 0.02, 0.15))
	# the shell: balls along a spiral seen from the side, getting smaller toward the middle
	var n := 34
	for i in n:
		var a := i * 0.36
		var r := 1.25 * exp(-a * 0.11)
		var at := Vector3(0, 1.7 + sin(a) * r, -0.5 + cos(a) * r)
		var size := 0.62 * exp(-a * 0.1)
		_sphere(root, shell_a if (i / 3) % 2 == 0 else shell_b, size, at, Vector3(1.5, 1.0, 1.0))
	return root


static func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _box(root: Node3D, mat: Material, size: Vector3, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	root.add_child(mi)
	return mi


static func _cylinder(root: Node3D, mat: Material, radius: float, height: float, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	root.add_child(mi)
	return mi


static func _sphere(root: Node3D, mat: Material, radius: float, at: Vector3, stretch := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.scale = stretch
	root.add_child(mi)
	return mi
