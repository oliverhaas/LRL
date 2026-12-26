class_name Bodywork
## Gives Kenney vehicles glossy paint, dark glass, rubber tyres, door seams and German number plates
## (shaders/vehicle.gdshader). One shared material; the rest are per-instance parameters.

const DIR := "res://assets/kenney/cars/"
const PAINTS := [
	Color(0.74, 0.13, 0.10), Color(0.12, 0.28, 0.56), Color(0.90, 0.90, 0.88), Color(0.62, 0.65, 0.68),
	Color(0.22, 0.24, 0.27), Color(0.36, 0.56, 0.72), Color(0.16, 0.40, 0.27), Color(0.90, 0.66, 0.14),
	Color(0.52, 0.10, 0.16), Color(0.80, 0.74, 0.62),
]
## Vehicles that always have one colour: taxis are ivory, refuse trucks orange, parcel vans yellow.
const OWN := {"taxi": Color(0.90, 0.84, 0.66), "garbage-truck": Color(0.92, 0.36, 0.06),
	"delivery": Color(0.95, 0.72, 0.10), "truck": Color(0.16, 0.34, 0.60)}
const PAINTED := ["sedan", "sedan-sports", "hatchback-sports", "suv", "suv-luxury", "van"]
const FOUR_DOORS := ["sedan", "suv", "suv-luxury", "taxi", "police"]
const NO_DOORS := ["race", "race-future", "tractor", "tractor-police", "tractor-shovel"]
const PLATES := 8  ## in assets/textures/plates.png, one below the other

static var _material: ShaderMaterial
static var _places := {}  ## model -> {"doors": Vector4, "plate_y": Vector2}


## Dresses a vehicle made from DIR + model + ".glb". seed picks its colour and its plate.
static func dress(n: Node3D, model: String, seed: int) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		_dress(mi, mi, model)
		var c := colour(model, seed)
		mi.set_instance_shader_parameter("paint", Vector4(c.r, c.g, c.b, c.a))
		mi.set_instance_shader_parameter("plate", float(posmod(seed, PLATES)))


## The same for many copies in a MultiMesh of the part `source`; seeds has one number per copy.
static func dress_many(mmi: MultiMeshInstance3D, source: MeshInstance3D, model: String, seeds: Array) -> void:
	_dress(mmi, source, model)
	mmi.set_instance_shader_parameter("many", 1.0)
	for i in seeds.size():
		mmi.multimesh.set_instance_color(i, colour(model, seeds[i]))
		mmi.multimesh.set_instance_custom_data(i, Color(posmod(seeds[i], PLATES), 0, 0, 0))


## Alpha 0: the model keeps the colours of its palette.
static func colour(model: String, seed: int) -> Color:
	if model in PAINTED:
		return PAINTS[posmod(hash(seed), PAINTS.size())]
	return OWN.get(model, Color(0, 0, 0, 0))


static func _dress(gi: GeometryInstance3D, source: MeshInstance3D, model: String) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://src/world/shaders/vehicle.gdshader")
		_material.set_shader_parameter("palette", preload("res://assets/kenney/cars/Textures/colormap.png"))
		_material.set_shader_parameter("plates", preload("res://assets/textures/plates.png"))
		_material.set_shader_parameter("clouds", preload("res://assets/textures/concrete.png"))
	gi.material_override = _material
	if source.name != "body":
		return
	if not _places.has(model):
		_places[model] = _find_places(source.mesh, model)
	gi.set_instance_shader_parameter("body", 1.0)
	gi.set_instance_shader_parameter("doors", _places[model].doors)
	gi.set_instance_shader_parameter("plate_y", _places[model].plate_y)


## Where the side windows are, and the lower edges of the plates at the front and at the back.
static func _find_places(mesh: Mesh, model: String) -> Dictionary:
	var side := AABB()
	var plate := Vector2(-9.0, -9.0)
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		var a := v[idx[i]]
		var box := AABB(a, Vector3.ZERO).expand(v[idx[i + 1]]).expand(v[idx[i + 2]])
		var normal := (v[idx[i + 1]] - a).cross(v[idx[i + 2]] - a).normalized()
		var cell := Vector2i((uv[idx[i]].posmod(1.0) * Vector2(16, 4)).floor())
		if cell.y == 3 and cell.x < 2 and absf(normal.x) > 0.7 and a.x > 0.0:
			side = box if side.size == Vector3.ZERO else side.merge(box)
		elif cell.y == 2 and cell.x / 2 == 6 and absf(normal.z) > 0.9 and absf(box.position.x) < 0.18 \
				and absf(box.end.x) < 0.18 and box.end.y < 0.6 and absf(a.z) > 0.6:
			if a.z > 0.0:
				plate.x = box.position.y if plate.x < -1.0 else minf(plate.x, box.position.y)
			else:
				plate.y = box.position.y if plate.y < -1.0 else minf(plate.y, box.position.y)
	var kind := 0.0 if model in NO_DOORS or side.size == Vector3.ZERO else 2.0 if model in FOUR_DOORS else 1.0
	return {"doors": Vector4(side.position.z, side.end.z, side.position.y, kind), "plate_y": plate}
