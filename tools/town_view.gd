extends Node3D
## The town without the game, for looking at it from anywhere.
## SCENE=res://tools/town_view.tscn tools/screenshot.sh shots/town.png 4 -- --cam=x,y,z,yaw,pitch
## (yaw and pitch in degrees; yaw 0 looks north.) Several views in one run, one per --at time:
## --cam="x,y,z,yaw,pitch;x,y,z,yaw,pitch;..." With --costs it holds the first view and prints the GPU
## time with one feature after another switched off. --bikes=x,z and --fleet=x,z put vehicles there,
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
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	var env: Environment = (find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var sun: DirectionalLight3D = find_children("*", "DirectionalLight3D", true, false)[0]
	var plants := town.find_children("*", "Foliage", true, false)
	var grass := town.find_children("*", "Grass", true, false)
	var show := func(list: Array, on: bool) -> void:
		for n: Node3D in list:
			n.visible = on
	var all := func(_on: bool) -> void: pass
	var tests := {"everything": all, "ssil": func(on: bool): env.ssil_enabled = on,
		"ssao": func(on: bool): env.ssao_enabled = on, "glow": func(on: bool): env.glow_enabled = on,
		"msaa": func(on: bool): view.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
		"shadow": func(on: bool): sun.shadow_enabled = on,
		"far shadow": func(on: bool): sun.directional_shadow_max_distance = 150.0 if on else 70.0,
		"big shadow map": func(on: bool): RenderingServer.directional_shadow_atlas_set_size(8192 if on else 4096, true),
		"soft shadow": func(on: bool): RenderingServer.directional_soft_shadow_filter_set_quality(3 if on else 2), "plants": all, "grass": all, "town": all,
		"again everything": all}
	await get_tree().create_timer(2.0).timeout
	for name in tests:
		var f: Callable = tests[name]
		if name in ["plants", "grass", "town"]:
			show.call(plants if name == "plants" else grass if name == "grass" else [town], false)
		else:
			f.call(false)
		for i in 12:
			await get_tree().process_frame
		var times := []
		for i in 25:
			await get_tree().process_frame
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
		times.sort()
		print("without %-18s %5.1f ms gpu" % [name if name.find("every") < 0 else "nothing", times[5]])
		if name in ["plants", "grass", "town"]:
			show.call(plants if name == "plants" else grass if name == "grass" else [town], true)
		else:
			f.call(true)
