extends GutTest
## The models built in code: every face must be drawn from the side its normals point to.

const FURNITURE := ["kerb", "tub", "grate", "lamp", "mast", "manhole", "drain", "letterbox", "cabinet", "litfass",
	"fountain", "trampoline", "cafe_table", "parasol_white", "bin_black", "gate_jaeger", "gate_latten", "gate_latten_weiss", "gate_eisen", "gate_mauer"]


func _inside_out(mesh: Mesh) -> int:
	var bad := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx := PackedInt32Array(range(v.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			idx = a[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var face := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
			if face.length() < 1e-7:
				continue
			if face.normalized().dot(n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) < -0.05:
				bad += 1
	return bad


func test_no_part_is_inside_out() -> void:
	var c := Color.WHITE
	assert_eq(_inside_out(Shapes.new().box(Vector3.ZERO, Vector3.ONE, c, Basis.IDENTITY, 0.1).commit()), 0, "box")
	assert_eq(_inside_out(Shapes.new().tube(Vector3.ZERO, Vector3(0, 1, 0), 0.1, 0.1, c).commit()), 0, "tube")
	assert_eq(_inside_out(Shapes.new().ball(Vector3.ZERO, 1.0, c).commit()), 0, "ball")
	assert_eq(_inside_out(Shapes.new().plate(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), 0.1, c).commit()), 0, "plate")


func test_furniture_and_fences_are_right_side_out() -> void:
	for name in FURNITURE:
		assert_eq(_inside_out(Furniture.mesh(name)), 0, name)
	for style in ["jaeger", "latten", "latten_weiss", "eisen"]:
		assert_eq(_inside_out(Fences.mesh(style)), 0, style)
		assert_eq(_inside_out(Fences.mesh(style + "_post")), 0, style + "_post")
