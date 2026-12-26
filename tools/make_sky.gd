extends SceneTree
## Bakes the clouds into assets/textures/clouds.webp: a ray-marched layer of summer cumulus as a
## panorama (x: azimuth, y: elevation 90 down to 0 degrees), lit from the sun of src/world/sky.gd.
## Drawn in tiles, so no frame keeps the GPU long.
##   godot --path . -s tools/make_sky.gd -- [width]      (needs a display, e.g. xvfb-run)

const TILES := Vector2i(16, 4)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var w := int(args[0]) if args.size() > 0 else 6144
	var size := Vector2i(w, w / 4)
	var tile := size / TILES
	var view := SubViewport.new()
	view.size = tile
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = tile
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/sky_bake.gdshader")
	mat.set_shader_parameter("sun", preload("res://src/world/sky.gd").to_sun())
	rect.material = mat
	view.add_child(rect)
	root.add_child(view)
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in TILES.y:
		for x in TILES.x:
			mat.set_shader_parameter("part", Vector4(float(x) / TILES.x, float(y) / TILES.y, 1.0 / TILES.x, 1.0 / TILES.y))
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			out.blit_rect(img, Rect2i(Vector2i.ZERO, tile), Vector2i(x, y) * tile)
	out.fix_alpha_edges()
	out.save_webp("res://assets/textures/clouds.webp", true, 0.92)
	print("clouds ", size)
	quit()
