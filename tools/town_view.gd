extends Node3D
## The town without the game, for looking at it from anywhere.
## SCENE=res://tools/town_view.tscn tools/screenshot.sh shots/town.png 4 -- --cam=x,y,z,yaw,pitch
## (yaw and pitch in degrees; yaw 0 looks north.) Several views in one run, one per --at time:
## --cam="x,y,z,yaw,pitch;x,y,z,yaw,pitch;..." With --costs it holds the first view and prints the frame
## time at full load with one thing after another switched off (--costs=plants,shadow: only those). --bikes=x,z and --fleet=x,z put vehicles there,
## --people=x,z the people, --oddities=x,z the elephant, the steamroller and the snail.

func _ready() -> void:
	var shots := preload("res://src/util/shots.gd").new()
	add_child(shots)
	add_child(preload("res://src/world/sky.gd").new())
	var t0 := Time.get_ticks_msec()
	var town := Town.new(TownMap.new())
	add_child(town)
	print("town built in %d ms, %d nodes" % [Time.get_ticks_msec() - t0, town.get_child_count()])
	var views := Args.value("cam", "0,40,90,0,-25").split(";")
	var cam := Camera3D.new()
	_aim(cam, views[0])
	cam.fov = float(Args.value("fov", "70"))
	cam.far = 1000.0
	add_child(cam)
	if Args.has("bikes"):
		# --bikes=x,z: a town bike and a racing bike side by side there, facing east
		var at := Args.value("bikes").split_floats(",")
		for k in 2:
			var b := Bike.new(k == 1, 3 + k)
			b.position = Vector3(at[0] + k * 3.5, TownMap.BIKE_Y, at[1] + k * 1.6)
			b.rotation.y = PI / 2
			add_child(b)
			b.roll(0.3 + k)
	if Args.has("fleet"):
		# --fleet=x,z: one of every vehicle in rows of six there, noses to the south
		var at := Args.value("fleet").split_floats(",")
		var models := ["sedan", "sedan-sports", "hatchback-sports", "suv", "suv-luxury", "taxi", "van", "police", "delivery", "truck", "truck-flat", "garbage-truck", "delivery-flat", "ambulance", "firetruck", "tractor", "race"]
		for k in models.size():
			var c := Car.new()
			add_child(c)
			c.setup(models[k], Vector3(at[0] + k % 6 * 3.4, 0.05, at[1] - k / 6 * 8.0), Vector3.BACK, 0.0)
			c.set_process(false)
	if Args.has("oddities"):
		# --oddities=x,z: the punishers that are no Kenney vehicles, side by side there, facing east
		var at := Args.value("oddities").split_floats(",")
		var punisher := Punisher.new()
		add_child(punisher)
		for k in 3:
			var e := Punisher.find(["elefant", "dampfwalze", "schnecke"][k])
			var n: Node3D = punisher._model(e, e.model)
			n.position = Vector3(at[0], 0.05, at[1] + k * 6.0)
			n.rotation.y += PI / 2
			if n is Elephant:
				(n as Elephant).walk(0.9, 1.0)
			add_child(n)
	if Args.has("people"):
		# --people=x,z: every character in two rows there
		var at := Args.value("people").split_floats(",")
		for k in 16:
			var n: Node3D = Folk.child(Folk.LOOKS.keys()[k]) if k < 4 \
				else Folk.adult("%s-%s" % ["female" if k < 10 else "male", "abcdef"[(k - 4) % 6]], k % 2)
			n.scale = Vector3.ONE * 2.4
			n.position = Vector3(at[0] + k % 8 * 1.4, 0.2, at[1] - k / 8 * 3.0)
			add_child(n)
	if Args.has("mirror"):
		var pic := TextureRect.new()
		pic.texture = (town.find_children("*", "Pond", true, false)[0] as Pond)._mirror.get_texture()
		add_child(pic)
	add_child(Graphics.new())  # --graphics=low and so on
	if Args.has("costs"):
		await _costs(town)
		get_tree().quit()
	for i in views.size() - 1:
		await shots.taken
		_aim(cam, views[i + 1])


func _aim(cam: Camera3D, view: String) -> void:
	var c := view.split_floats(",")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.rotation_degrees = Vector3(c[4], c[3], 0)


func _costs(town: Town) -> void:
	var view := get_viewport()
	var env: Environment = (find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var sun: DirectionalLight3D = find_children("*", "DirectionalLight3D", true, false)[0]
	var pond: Pond = town.find_children("*", "Pond", true, false)[0]
	var plants := town.find_children("*", "Foliage", true, false)
	var leaves: Array = plants[0].get_children()
	var hills := leaves.filter(func(m): return not m.has_meta("far"))
	var shrubs := leaves.filter(func(m): return m.get_meta("far", 0.0) == Foliage.SHRUB_FAR)
	var shrub_shadows := shrubs.filter(func(m): return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var grass := town.find_children("*", "Grass", true, false)
	var show := func(list: Array, on: bool) -> void:
		for n: Node3D in list:
			n.visible = on
	var all := func(_on: bool) -> void: pass
	var tests := {"everything": all, "ssil": func(on: bool): env.ssil_enabled = on,
		"ssao": func(on: bool): env.ssao_enabled = on, "glow": func(on: bool): env.glow_enabled = on,
		"msaa": func(on: bool): view.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
		"hills": all, "shrubs": all, "shadow of shrubs": func(on: bool): shrub_shadows.map(func(m): m.visible = on),
		"shadow": func(on: bool): sun.shadow_enabled = on,
		"far shadow": func(on: bool): sun.directional_shadow_max_distance = 150.0 if on else 70.0,
		"big shadow map": func(on: bool): RenderingServer.directional_shadow_atlas_set_size(8192 if on else 4096, true),
		"soft shadow": func(on: bool): RenderingServer.directional_soft_shadow_filter_set_quality(3 if on else 2), "plants": all, "mirror": func(on: bool): pond.set_graphics({"mirror": 0.5 if on else 0.0}),
		"mirror shadow": func(on: bool): sun.layers = 1 if on else 2, "grass": all, "town": all,
		"half the pixels": func(on: bool): view.scaling_3d_scale = 1.0 if on else 0.707,
		"again everything": all}
	# each kind of thing in the town by itself: its direct children, by class or script
	var parts := {}
	for n in town.get_children():
		if n is Node3D:
			var kind: String = n.get_script().resource_path.get_file() if n.get_script() else str(n.name).rstrip("0123456789").replace("@", "") if not n is MultiMeshInstance3D else "multimesh"
			if n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() and n.get_script() == null:
				var m: Material = n.material_override if n.material_override else n.mesh.surface_get_material(0)
				if m is ShaderMaterial:
					kind = m.shader.resource_path.get_file()
			parts.get_or_add(kind, []).append(n)
	print(parts.keys().map(func(k): return "%s %d" % [k, parts[k].size()]))
	var cells := {}
	for m in town.find_children("*", "Foliage", true, false)[0].get_children():
		cells.get_or_add(str(m.get_meta("far", "hill")), []).append(m.multimesh.instance_count)
	for k in cells:
		print("plants ", k, ": ", cells[k].size(), " batches, ", cells[k].reduce(func(a, b): return a + b), " plants")
	# the batches with the most triangles
	var heavy := []
	for n in town.find_children("*", "MultiMeshInstance3D", true, false):
		var tris := 0
		for i in n.multimesh.mesh.get_surface_count():
			tris += n.multimesh.mesh.surface_get_array_index_len(i) / 3 if n.multimesh.mesh is ArrayMesh else 0
		heavy.append([tris * n.multimesh.instance_count / 1000, tris, n.multimesh.instance_count, n.cast_shadow, str(town.get_path_to(n)), n.multimesh.mesh.resource_path.get_file()])
	heavy.sort_custom(func(a, b): return a[0] > b[0])
	for h in heavy.slice(0, 45):
		print(h)
	for k in parts:
		tests["part " + k] = all
	var only := Args.value("costs")
	await get_tree().create_timer(2.0).timeout
	for name in tests:
		if only != "1" and name.find("every") < 0 and not Array(only.split(",")).has(name.trim_prefix("part ")):
			continue
		var f: Callable = tests[name]
		var list: Array = plants if name == "plants" else hills if name == "hills" else shrubs if name == "shrubs" else grass if name == "grass" else [town] if name == "town" \
			else parts.get(name.trim_prefix("part "), [])
		if not list.is_empty():
			show.call(list, false)
		else:
			f.call(false)
		await get_tree().process_frame
		for i in 4:
			await get_tree().process_frame
		# as many frames as the card can draw, for between single ones it idles at a low clock
		var from := Time.get_ticks_usec()
		var n := 0
		while Time.get_ticks_usec() - from < 700000:
			RenderingServer.force_draw(false)
			n += 1
		print("without %-18s %5.1f ms, %5d draw calls" % [name if name.find("every") < 0 else "nothing",
			(Time.get_ticks_usec() - from) / 1000.0 / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		if not list.is_empty():
			show.call(list, true)
		else:
			f.call(true)
