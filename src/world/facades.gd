class_name Facades
## Gives Kenney buildings their own colours: pastel walls and red, brown or grey roofs, like a
## German residential street. One shared material; the colours are per-instance parameters.

const WALLS := [
	Color(0.97, 0.87, 0.56), Color(0.96, 0.72, 0.6), Color(0.72, 0.83, 0.93), Color(0.75, 0.89, 0.76),
	Color(0.92, 0.74, 0.47), Color(0.97, 0.95, 0.9), Color(0.96, 0.79, 0.79), Color(0.9, 0.84, 0.72),
	Color(0.86, 0.58, 0.45), Color(0.82, 0.8, 0.92),
]
const ROOFS := [
	Color(0.7, 0.29, 0.21), Color(0.58, 0.26, 0.19), Color(0.3, 0.31, 0.34), Color(0.42, 0.27, 0.2),
	Color(0.76, 0.38, 0.26),
]

static var _materials := {}


## Recolours every mesh under n. seed picks the colours, so a building keeps them between runs.
## grey_walls also tints the light grey swatch, which the city kit uses for walls.
static func paint(n: Node3D, seed: int, grey_walls := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var wall: Color = WALLS[rng.randi() % WALLS.size()]
	var roof: Color = ROOFS[rng.randi() % ROOFS.size()]
	paint_with(n, wall, roof, grey_walls)


static func paint_with(n: Node3D, wall: Color, roof: Color, grey_walls := false) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		if src == null or src.albedo_texture == null:
			continue
		mi.material_override = _material_for(src.albedo_texture)
		mi.set_instance_shader_parameter("wall_tint", Vector3(wall.r, wall.g, wall.b))
		mi.set_instance_shader_parameter("roof_tint", Vector3(roof.r, roof.g, roof.b))
		mi.set_instance_shader_parameter("grey_walls", 1.0 if grey_walls else 0.0)


static func _material_for(tex: Texture2D) -> ShaderMaterial:
	if not _materials.has(tex):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/world/shaders/facade.gdshader")
		mat.set_shader_parameter("palette", tex)
		_materials[tex] = mat
	return _materials[tex]
