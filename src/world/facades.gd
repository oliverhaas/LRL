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
static var _sides := {}  ## model path + side -> its faces toward that side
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


## What a look at side `out` (a main direction of the model) meets at `across` (its x or z) and `y`, in
## the model's own measure: [how far out, whether it is bare wall], or [] for nothing.
static func _meets(n: Node3D, out: Vector3, across: float, y: float) -> Array:
	var key := n.scene_file_path + str(out)
	if not _sides.has(key):
		var found := []
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var to_n := n.global_transform.affine_inverse() * mi.global_transform
			for k in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(k)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i in range(0, idx.size(), 3):
					var a := to_n * v[idx[i]]
					var b := to_n * v[idx[i + 1]]
					var c := to_n * v[idx[i + 2]]
					var normal: Vector3 = to_n.basis * (arrays[Mesh.ARRAY_NORMAL][idx[i]] as Vector3)
					if normal.normalized().dot(out) < 0.35:
						continue
					var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][idx[i]]
					var cell := int(fposmod(uv.x, 1.0) * 16.0)
					var wall := normal.normalized().dot(out) > 0.95 and uv.y >= 0.5 and uv.y < 0.75 and cell >= 6 and cell < 8
					var pts := PackedVector2Array()
					for q: Vector3 in [a, b, c]:
						pts.append(Vector2(q.z if absf(out.x) > 0.5 else q.x, q.y))
					found.append([pts, (a + b + c).dot(out) / 3.0, wall])
		_sides[key] = found
	var best := []
	for f: Array in _sides[key]:
		var pts: PackedVector2Array = f[0]
		if (best.is_empty() or f[1] > best[0]) and Geometry2D.point_is_inside_triangle(Vector2(across, y), pts[0], pts[1], pts[2]):
			best = [f[1], f[2]]
	return best


## The widest stretch of bare wall on the side `out` of a standing building, `tall` metres high:
## where it is (its foot in the world, turned so that +Z comes out of the wall) and its width in
## metres, or [] when it is narrower than `least`. The plinth below 0.9 m does not count.
static func bare(n: Node3D, out: Vector3, tall: float, least: float) -> Array:
	var s := n.global_transform.basis.y.length()
	const STEP := 0.3
	var best := []
	var from := INF
	var depth := 0.0
	var reach := 9.0
	var u := -reach
	while u <= reach:
		var here := INF
		for k in 5:
			var hit := _meets(n, out, u / s, lerpf(0.95, tall, k / 4.0) / s)
			if hit.is_empty() or not hit[1] or here != INF and absf(hit[0] - here) * s > 0.03:
				here = INF
				break
			here = hit[0]
		if here != INF and from != INF and absf(here - depth) * s > 0.03:
			here = INF
		if here != INF and from == INF:
			from = u
			depth = here
		elif here == INF and from != INF:
			var wide := u - STEP - from
			if wide >= least and (best.is_empty() or wide > best[1]):
				var side := Vector3(0, 0, 1) if absf(out.x) > 0.5 else Vector3(1, 0, 0)
				var foot := n.global_transform * (out * depth + side * (from + wide * 0.5) / s)
				var way := (n.global_transform.basis * out).normalized()
				best = [Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), foot), wide]
			from = INF
		u += STEP
	return best


## Where a number plate fits beside the front door: on bare wall, at the height of the eyes, turned so
## that +Z comes out of the wall; null when there is no such place.
static func beside_door(n: Node3D) -> Variant:
	var at := door(n)
	if at == Vector3.INF:
		return null
	var s := n.global_transform.basis.y.length()
	var d := n.global_transform.affine_inverse() * at
	for off in [0.95, -0.95, 1.15, -1.15, 1.4, -1.4]:
		var depth := INF
		for c: Vector2 in [Vector2(-0.17, -0.15), Vector2(0.17, -0.15), Vector2(-0.17, 0.15), Vector2(0.17, 0.15)]:
			var hit := _meets(n, Vector3.FORWARD, d.x + (off + c.x) / s, (1.75 + c.y) / s)
			if hit.is_empty() or not hit[1] or depth != INF and absf(hit[0] - depth) * s > 0.02:
				depth = INF
				break
			depth = hit[0]
		if depth != INF:
			var way := (n.global_transform.basis * Vector3.FORWARD).normalized()
			return Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), n.global_transform * Vector3(d.x + off / s, 1.75 / s, -depth))
	return null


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
