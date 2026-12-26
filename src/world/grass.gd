class_name Grass
extends Node3D
## Blades of grass on every lawn round the camera. Two fixed fields of tufts (grass, and daisies and
## clover here and there) wrap round the viewer in the vertex shader; a map of the town says where
## there is lawn: cover() and clear() draw it as the town is built.

const AREA := Rect2(-205, -160, 410, 410)
const RES := 2048
const REACH := 15.0
const TUFTS := 22000
const DAISIES := 420

var _lawn := Image.create(RES, RES, false, Image.FORMAT_L8)


## A piece of ground (x, z) is lawn.
func cover(r: Rect2) -> void:
	_lawn.fill_rect(_pixels(r), Color.WHITE)


## A piece of ground is something else.
func clear(r: Rect2) -> void:
	_lawn.fill_rect(_pixels(r), Color.BLACK)


func clear_disc(centre: Vector2, radius: float) -> void:
	var box := _pixels(Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var p := AREA.position + (Vector2(x, y) + Vector2.ONE * 0.5) * AREA.size / RES
			if p.distance_to(centre) < radius:
				_lawn.set_pixel(x, y, Color.BLACK)


func _pixels(r: Rect2) -> Rect2i:
	var k := RES / AREA.size.x
	var a := Vector2i(((r.position - AREA.position) * k).round())
	var b := Vector2i(((r.end - AREA.position) * k).round())
	return Rect2i(a, b - a).intersection(Rect2i(0, 0, RES, RES))


func flush() -> void:
	var lawn := ImageTexture.create_from_image(_lawn)
	add_child(_field(_tuft(), TUFTS, lawn, false))
	add_child(_field(_daisy(), DAISIES, lawn, true))
	add_to_group("graphics")


func set_graphics(g: Dictionary) -> void:
	for field: MultiMeshInstance3D in get_children():
		field.multimesh.visible_instance_count = int(field.multimesh.instance_count * g.grass)


func _field(mesh: ArrayMesh, count: int, lawn: Texture2D, flower: bool) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 if flower else 78
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var s := rng.randf_range(0.7, 1.25)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, s, 1)),
			Vector3(rng.randf() * REACH * 2.0, 0, rng.randf() * REACH * 2.0)))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/grass.gdshader")
	mat.set_shader_parameter("lawn", lawn)
	mat.set_shader_parameter("area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
	mat.set_shader_parameter("reach", REACH)
	mat.set_shader_parameter("ground", TownMap.SIDEWALK_Y + 0.012)
	mat.set_shader_parameter("flower", flower)
	mat.set_shader_parameter("tex", preload("res://assets/textures/grass.png"))
	mat.set_shader_parameter("cloud", preload("res://assets/textures/concrete.png"))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-300, -1, -300), Vector3(600, 3, 600))
	return mmi


## Five bent blades. UV.y: 0 at the root, 1 at the tip; COLOR.r: a shade per blade.
func _tuft() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var a := rng.randf() * TAU
		var root := Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09))
		var side := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.005, 0.009)
		var lean := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.01, 0.05)
		var h := rng.randf_range(0.035, 0.075)
		var pts := [[root - side, 0.0], [root + side, 0.0], [root - side * 0.8 + lean * 0.35 + Vector3(0, h * 0.6, 0), 0.6],
			[root + side * 0.8 + lean * 0.35 + Vector3(0, h * 0.6, 0), 0.6], [root + lean + Vector3(0, h, 0), 1.0]]
		var shade := rng.randf()
		for i in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(shade, 0, 0))
			st.set_uv(Vector2(0.5, pts[i][1]))
			st.add_vertex(pts[i][0])
	st.index()
	return st.commit()


## A daisy: a ring of white petals on a stalk. COLOR.g: 1 on petals, b: 1 in the yellow middle.
func _daisy() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(p: Vector3, c: Color, v: float) -> void:
		st.set_normal(Vector3.UP)
		st.set_color(c)
		st.set_uv(Vector2(0.5, v))
		st.add_vertex(p)
	var top := 0.085
	var green := Color(0.5, 0, 0)
	for p in [Vector3(-0.002, 0, 0), Vector3(0.002, 0, 0), Vector3(0, top, 0)]:
		add.call(p, green, p.y / top)
	for i in 9:
		var a := TAU * i / 9.0
		var b := a + TAU / 11.0
		add.call(Vector3(0, top, 0), Color(1, 1, 0), 1.0)
		add.call(Vector3(cos(a), 0, sin(a)) * 0.021 + Vector3(0, top + 0.004, 0), Color(1, 1, 0), 1.0)
		add.call(Vector3(cos(b), 0, sin(b)) * 0.021 + Vector3(0, top + 0.004, 0), Color(1, 1, 0), 1.0)
	for i in 6:
		var a := TAU * i / 6.0
		var b := a + TAU / 6.0
		add.call(Vector3(0, top + 0.007, 0), Color(1, 1, 1), 1.0)
		add.call(Vector3(cos(a), 0, sin(a)) * 0.008 + Vector3(0, top + 0.004, 0), Color(1, 1, 1), 1.0)
		add.call(Vector3(cos(b), 0, sin(b)) * 0.008 + Vector3(0, top + 0.004, 0), Color(1, 1, 1), 1.0)
	return st.commit()
