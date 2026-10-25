extends Node3D
## The town without the game, for looking at it from anywhere.
## SCENE=res://tools/town_view.tscn tools/screenshot.sh shots/town.png 4 -- --cam=x,y,z,yaw,pitch
## (yaw and pitch in degrees; yaw 0 looks north.)

func _ready() -> void:
	add_child(preload("res://src/util/shots.gd").new())
	add_child(preload("res://src/world/sky.gd").new())
	var t0 := Time.get_ticks_msec()
	var town := Town.new(TownMap.new())
	add_child(town)
	print("town built in %d ms, %d nodes" % [Time.get_ticks_msec() - t0, town.get_child_count()])
	var c := Args.value("cam", "0,40,90,0,-25").split_floats(",")
	var cam := Camera3D.new()
	cam.position = Vector3(c[0], c[1], c[2])
	cam.rotation_degrees = Vector3(c[4], c[3], 0)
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
