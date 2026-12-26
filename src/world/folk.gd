class_name Folk
## The people of the town: Kenney's mini characters with smooth colours, cloth, hair and faces that
## blink (folk.gdshader). Children get clothes of their own (LOOKS); walkers who share a model get
## other colours.

const DIR := "res://assets/kenney/characters/character-%s.glb"
## Colours by part: hair, top, shirt (what shows at the neck), hands, legs, shoes. "stripes": the top
## has white stripes. "satchel": the colour of the school bag.
const LOOKS := {
	"kind": {"model": "female-d", "top": Color(0.98, 0.76, 0.16), "shirt": Color(0.95, 0.95, 0.96), "legs": Color(0.27, 0.40, 0.62),
		"shoes": Color(0.80, 0.22, 0.24), "satchel": Color(0.20, 0.42, 0.72)},
	"paul": {"model": "male-d", "hair": Color(0.88, 0.69, 0.38), "top": Color(0.18, 0.56, 0.60), "stripes": true,
		"shirt": Color(0.95, 0.95, 0.96), "legs": Color(0.30, 0.38, 0.56), "shoes": Color(0.86, 0.32, 0.22)},
	"mats": {"model": "male-d", "hair": Color(0.36, 0.22, 0.14), "top": Color(0.87, 0.28, 0.20), "shirt": Color(0.98, 0.84, 0.36),
		"legs": Color(0.66, 0.56, 0.40), "shoes": Color(0.24, 0.42, 0.70)},
	"emma": {"model": "female-e", "hair": Color(0.42, 0.24, 0.16), "top": Color(0.93, 0.45, 0.60), "shirt": Color(0.98, 0.95, 0.90),
		"hands": Color(0.93, 0.72, 0.56), "legs": Color(0.42, 0.36, 0.66), "shoes": Color(0.96, 0.95, 0.94)},
}
enum Kind { SKIN, FACE, CLOTH, STRIPES, HAIR, SHOE, LENS }
const FACE_Z := 0.158  ## the flat front of every head
const PLATE_Z := 0.160  ## the model's own eyes and mouth stand just before it; the shader draws better ones
const HEAD := 6  ## bones, the same in every model
const ARMS := [4, 5]
const LEGS := [1, 2]

static var _meshes := {}
static var _material: ShaderMaterial
static var _palette: Image


## A child from LOOKS.
static func child(name: String) -> Node3D:
	var look: Dictionary = LOOKS[name]
	var n: Node3D = (load(DIR % look.model) as PackedScene).instantiate()
	_dress(n, "%s/%s" % [look.model, name], look, 0)
	if look.has("satchel"):
		_satchel(n, look.satchel)
	return n


## A grown-up. variant 0 wears the model's own colours, others wear them turned to another hue.
static func adult(model: String, variant := 0) -> Node3D:
	var n: Node3D = (load(DIR % model) as PackedScene).instantiate()
	_dress(n, "%s/%d" % [model, variant], {}, variant)
	return n


static func _dress(n: Node3D, key: String, look: Dictionary, variant: int) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://src/world/shaders/folk.gdshader")
		_material.set_shader_parameter("grain", preload("res://assets/textures/concrete.png"))
		_palette = (preload("res://assets/kenney/characters/Textures/colormap.png") as Texture2D).get_image()
		if _palette.is_compressed():
			_palette.decompress()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var id := "%s/%s" % [key, mi.name]
		if not _meshes.has(id):
			_meshes[id] = _paint(mi.mesh, _skin_cell(n), look, variant)
		mi.mesh = _meshes[id]
		mi.material_override = _material
		mi.set_instance_shader_parameter("blink", float(posmod(hash(key), 97)) * 0.13)


static func _cell(uv: Vector2) -> Vector2i:
	return Vector2i((uv.posmod(1.0) * Vector2(16, 4)).floor())


## The swatch of the skin: what the front of the head has.
static func _skin_cell(n: Node3D) -> Vector2i:
	for m in n.find_children("head-mesh", "MeshInstance3D", true, false):
		var arrays := (m as MeshInstance3D).mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var cell := _cell(arrays[Mesh.ARRAY_TEX_UV][i])
			if absf(v[i].z - FACE_Z) < 0.001 and arrays[Mesh.ARRAY_NORMAL][i].z > 0.9:
				return cell
	return Vector2i(15, 3)


## A copy of the mesh with a colour and a kind (alpha) per corner and its place at rest in CUSTOM0,
## which stays with the surface while the bones move it.
static func _paint(mesh: Mesh, skin: Vector2i, look: Dictionary, variant: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per := bones.size() / v.size()
	var face := PackedByteArray()
	face.resize(v.size())
	var shoe := PackedByteArray()
	shoe.resize(v.size())
	var kept := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		var features := true
		var flat := true
		for k in 3:
			features = features and absf(v[idx[i + k]].z - PLATE_Z) < 0.0005 and normals[idx[i + k]].z > 0.9
			flat = flat and absf(v[idx[i + k]].z - FACE_Z) < 0.001
		if features and bones[idx[i] * per] == HEAD:
			continue
		kept.append_array([idx[i], idx[i + 1], idx[i + 2]])
		if flat:
			for k in 3:
				face[idx[i + k]] = 1
		if maxf(v[idx[i]].y, maxf(v[idx[i + 1]].y, v[idx[i + 2]].y)) < 0.092:
			for k in 3:
				shoe[idx[i + k]] = 1
	var part := PackedStringArray()
	var own := PackedColorArray()
	var kinds := PackedByteArray()
	var light := {}  # part -> darkest and lightest
	var forehead := Color(0.9, 0.7, 0.55)
	for i in v.size():
		var cell := _cell(uv[i])
		var bone := bones[i * per]
		for k in range(1, per):
			if weights[i * per + k] > weights[i * per]:
				bone = bones[i * per + k]
		var at := uv[i].posmod(1.0) * Vector2(_palette.get_size() - Vector2i.ONE)
		var c := _palette.get_pixelv(Vector2i(at.round()))
		var p := "skin"
		var kind := Kind.SKIN
		if bone == HEAD:
			if cell == skin and face[i] == 1:
				kind = Kind.FACE
				if v[i].y > 0.45:
					forehead = c
			elif cell == Vector2i(9, 3) and v[i].z > PLATE_Z:
				kind = Kind.LENS  # of glasses
				p = "lens"
			elif cell != skin:
				kind = Kind.HAIR
				p = "hair"
		elif bone in LEGS and shoe[i] == 1 and cell != skin:
			kind = Kind.SHOE
			p = "shoes"
		elif cell != skin:
			kind = Kind.CLOTH
			p = "legs" if bone in LEGS else "top"
			if bone in ARMS and cell == Vector2i(11, 2) and look.has("hands"):
				p = "hands"
				kind = Kind.SKIN
			elif p == "top" and cell in [Vector2i(9, 3), Vector2i(7, 3), Vector2i(9, 2)] and not (look.has("hands") and cell.x == 9):
				p = "shirt"
			elif p == "top" and look.get("stripes", false):
				kind = Kind.STRIPES
		part.append(p)
		own.append(c)
		kinds.append(kind)
		var l := c.get_luminance()
		var range_: Vector2 = light.get(p, Vector2(l, l))
		light[p] = Vector2(minf(range_.x, l), maxf(range_.y, l))
	var colours := PackedColorArray()
	var rest := PackedFloat32Array()
	for i in v.size():
		var c := own[i]
		var p := part[i]
		if p == "lens":
			c = forehead.lerp(Color(0.86, 0.93, 1.0), 0.45)
		elif look.has(p):
			var span: Vector2 = light[p]
			var bright := inverse_lerp(span.x, span.y, c.get_luminance()) if span.y > span.x + 0.01 else 1.0
			c = look[p] * lerpf(0.80, 1.0, bright)
		elif variant > 0 and p in ["top", "legs", "hair"] and c.s > 0.2 and (p != "hair" or c.s > 0.75):
			c = Color.from_hsv(fposmod(c.h + 0.28 * variant, 1.0), c.s * 0.62, c.v * 0.92)
		c.a = kinds[i] / 6.0
		colours.append(c)
		rest.append_array([v[i].x, v[i].y, v[i].z])
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_CUSTOM0] = rest
	arrays[Mesh.ARRAY_INDEX] = kept
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


## A school bag on the back, with the strips that shine in the headlights.
static func _satchel(n: Node3D, colour: Color) -> void:
	var skeletons := n.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var sk: Skeleton3D = skeletons[0]
	var bone := sk.find_bone("torso")
	var s := Shapes.new().finish("satin")
	s.box(Vector3(0, 0.262, -0.185), Vector3(0.21, 0.17, 0.095), colour, Basis.IDENTITY, 0.014)
	s.box(Vector3(0, 0.315, -0.19), Vector3(0.216, 0.07, 0.10), colour.darkened(0.25), Basis.IDENTITY, 0.014)
	s.box(Vector3(0, 0.222, -0.238), Vector3(0.15, 0.06, 0.02), colour.darkened(0.15), Basis.IDENTITY, 0.006)
	s.box(Vector3(0, 0.272, -0.236), Vector3(0.19, 0.016, 0.01), Color(0.95, 0.93, 0.45))
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(0.06 * side, 0.278, -0.243), Vector3(0.02, 0.026, 0.008), Color(0.86, 0.87, 0.90))
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	var att := BoneAttachment3D.new()
	att.bone_name = "torso"
	sk.add_child(att)
	att.add_child(mi)
	mi.transform = sk.get_bone_global_rest(bone).affine_inverse()
