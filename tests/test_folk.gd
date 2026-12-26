extends GutTest
## The people: every head gets a face the shader can draw on, and children wear their own clothes.


func _colours(n: Node3D, mesh: String) -> PackedColorArray:
	var mi: MeshInstance3D = n.find_children(mesh, "MeshInstance3D", true, false)[0]
	return mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]


func _has_kind(colours: PackedColorArray, kind: int) -> bool:
	for c in colours:
		if roundi(c.a * 6.0) == kind:
			return true
	return false


func test_every_head_has_a_face_and_hair_or_none() -> void:
	for g in ["female", "male"]:
		for l in "abcdef":
			var n: Node3D = autofree(Folk.adult("%s-%s" % [g, l]))
			assert_true(_has_kind(_colours(n, "head-mesh"), Folk.Kind.FACE), "%s-%s has a face" % [g, l])


func test_the_models_own_eyes_are_gone() -> void:
	var n: Node3D = autofree(Folk.child("paul"))
	var arrays := (n.find_children("head-mesh", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_arrays(0)
	for i in arrays[Mesh.ARRAY_INDEX]:
		var v: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		if absf(v.z - Folk.PLATE_Z) < 0.0003 and arrays[Mesh.ARRAY_NORMAL][i].z > 0.9:
			fail_test("a corner of the old eyes is still drawn")
			return
	pass_test("no plates in front of the face")


func test_children_wear_their_own_clothes() -> void:
	assert_true(_has_kind(_colours(autofree(Folk.child("paul")), "body-mesh"), Folk.Kind.STRIPES))
	assert_false(_has_kind(_colours(autofree(Folk.child("mats")), "body-mesh"), Folk.Kind.STRIPES))
	var bags: Array = (autofree(Folk.child("kind")) as Node3D).find_children("*", "BoneAttachment3D", true, false)
	assert_eq(bags.size(), 1, "the school bag hangs on the back")
