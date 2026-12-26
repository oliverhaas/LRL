class_name Facades
## Gives Kenney buildings their own colours: pastel plaster, light window frames, wooden or painted
## doors and red, brown or slate roofs, like a German residential street. One shared material per
## palette; the colours are per-instance parameters.

const WALLS := [
	Color(0.96, 0.87, 0.62), Color(0.95, 0.76, 0.64), Color(0.76, 0.84, 0.90), Color(0.78, 0.87, 0.74),
	Color(0.93, 0.79, 0.55), Color(0.96, 0.94, 0.89), Color(0.94, 0.81, 0.78), Color(0.90, 0.85, 0.75),
	Color(0.80, 0.55, 0.43), Color(0.95, 0.93, 0.90),
]
const ROOFS := [
	Color(0.72, 0.33, 0.22), Color(0.62, 0.28, 0.20), Color(0.33, 0.35, 0.39), Color(0.46, 0.30, 0.23),
	Color(0.78, 0.42, 0.28),
]
const TRIMS := [Color(0.95, 0.94, 0.90), Color(0.95, 0.94, 0.90), Color(0.88, 0.84, 0.76), Color(0.72, 0.76, 0.76)]
const DOORS := [Color(0.42, 0.27, 0.18), Color(0.20, 0.36, 0.30), Color(0.24, 0.34, 0.50), Color(0.55, 0.20, 0.18)]

static var _materials := {}
static var _doors := {}  ## model path -> foot of its door
static var _bushes := {}  ## model path -> [foot, height] of the bushes in its planters


## Recolours every mesh under n. seed picks the colours, so a building keeps them between runs.
## grey_walls also tints the light grey swatch, which the city kit uses for walls.
static func paint(n: Node3D, seed: int, grey_walls := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var wall: Color = WALLS[rng.randi() % WALLS.size()]
	var roof: Color = ROOFS[rng.randi() % ROOFS.size()]
	paint_with(n, wall, roof, grey_walls)


## Puts goods behind the ground floor's windows (the shops round the square).
static func stock(n: Node3D) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).set_instance_shader_parameter("shelves", 1.0)


static func paint_with(n: Node3D, wall: Color, roof: Color, grey_walls := false) -> void:
	var pick := absi(hash(wall.to_html() + roof.to_html() + str(n.position.round())))
	var trim: Color = TRIMS[pick % TRIMS.size()]
	var door: Color = DOORS[(pick / 7) % DOORS.size()]
	var tints := {"wall_tint": wall, "roof_tint": roof, "trim_tint": trim, "door_tint": door}
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		if src == null or src.albedo_texture == null:
			continue
		mi.material_override = _material_for(src.albedo_texture)
		for part in tints:
			var c: Color = tints[part]
			mi.set_instance_shader_parameter(part, Vector3(c.r, c.g, c.b))
		mi.set_instance_shader_parameter("grey_walls", 1.0 if grey_walls else 0.0)


## The foot of the front door of a standing building, or INF: the door swatch on a side facing the
## front (-Z), nearest the ground.
static func door(n: Node3D) -> Vector3:
	if not _doors.has(n.scene_file_path):
		var low := INF
		var sum := Vector3.ZERO
		var count := 0
		for pass_ in 2:
			for m in n.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				var to_n := n.global_transform.affine_inverse() * mi.global_transform
				for k in mi.mesh.get_surface_count():
					var arrays := mi.mesh.surface_get_arrays(k)
					for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
						var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
						var cell := int(fposmod(uv.x, 1.0) * 16.0)
						if uv.y < 0.5 or uv.y >= 0.75 or cell < 2 or cell > 3 or arrays[Mesh.ARRAY_NORMAL][i].z > -0.8:
							continue
						var v: Vector3 = to_n * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3)
						if pass_ == 0:
							low = minf(low, v.y)
						elif v.y < low + 0.03:
							sum += v
							count += 1
		_doors[n.scene_file_path] = sum / count if count > 0 and low < 0.25 else Vector3.INF
	var at: Vector3 = _doors[n.scene_file_path]
	return at if at == Vector3.INF else n.global_transform * at


## The window panes at the front (-Z) of a standing building, each as a flat box in the world.
static func panes(n: Node3D) -> Array[AABB]:
	var found: Array[AABB] = []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(k)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size(), 3):
				var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][idx[t]]
				var cell := int(fposmod(uv.x, 1.0) * 16.0)
				if uv.y < 0.25 or uv.y >= 0.5 or cell < 10 or cell > 11 or arrays[Mesh.ARRAY_NORMAL][idx[t]].z > -0.8:
					continue
				var box := AABB(mi.global_transform * (arrays[Mesh.ARRAY_VERTEX][idx[t]] as Vector3), Vector3.ZERO)
				for i in [1, 2]:
					box = box.expand(mi.global_transform * (arrays[Mesh.ARRAY_VERTEX][idx[t + i]] as Vector3))
				for i in range(found.size() - 1, -1, -1):
					if found[i].grow(0.02).intersects(box):
						box = box.merge(found[i])
						found.remove_at(i)
				found.append(box)
	return found


## The bushes in the planters of a standing building as [foot, height]. The models have plain balls
## there; the shader hides them so that real plants can take their place.
static func bushes(n: Node3D) -> Array:
	if not _bushes.has(n.scene_file_path):
		var found: Array[AABB] = []
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var to_n := n.global_transform.affine_inverse() * mi.global_transform
			for k in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(k)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i in range(0, idx.size(), 3):
					var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][idx[i]]
					var cell := int(fposmod(uv.x, 1.0) * 16.0)
					if fposmod(uv.y, 1.0) < 0.75 or cell < 2 or cell > 3:
						continue
					var box := AABB(to_n * v[idx[i]], Vector3.ZERO)
					box = box.expand(to_n * v[idx[i + 1]]).expand(to_n * v[idx[i + 2]])
					var rest: Array[AABB] = []
					for o in found:
						if o.grow(0.002).intersects(box.grow(0.002)):
							box = box.merge(o)
						else:
							rest.append(o)
					rest.append(box)
					found = rest
		var list := []
		for b in found:
			list.append([Vector3(b.get_center().x, b.position.y, b.get_center().z), b.size.y])
		_bushes[n.scene_file_path] = list
	return _bushes[n.scene_file_path].map(func(b: Array) -> Array:
		return [n.global_transform * (b[0] as Vector3), b[1] * n.global_transform.basis.y.length()])


## Many copies of a building drawn together, for the backdrop: colours change by place.
static func many(parent: Node3D, scene: PackedScene, places: Array) -> void:
	var n: Node3D = scene.instantiate()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var local := mi.transform
		var up := mi.get_parent()
		while up != n and up is Node3D:
			local = (up as Node3D).transform * local
			up = up.get_parent()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mi.mesh
		mm.instance_count = places.size()
		for i in places.size():
			mm.set_instance_transform(i, places[i] * local)
			mm.set_instance_color(i, WALLS[absi(hash(places[i].origin)) % WALLS.size()])
			mm.set_instance_custom_data(i, ROOFS[[0, 1, 4, 0, 1, 4, 3][absi(hash(places[i].origin.x)) % 7]])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: ShaderMaterial = _material_for((mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		mmi.material_override = mat
		mmi.set_instance_shader_parameter("many", 1.0)
		parent.add_child(mmi)
	n.free()


static func _material_for(tex: Texture2D) -> ShaderMaterial:
	if not _materials.has(tex):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/world/shaders/facade.gdshader")
		mat.set_shader_parameter("palette", tex)
		mat.set_shader_parameter("concrete", preload("res://assets/textures/concrete.png"))
		mat.set_shader_parameter("concrete_n", preload("res://assets/textures/concrete_n.png"))
		_materials[tex] = mat
	return _materials[tex]
