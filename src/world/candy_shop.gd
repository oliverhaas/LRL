extends Node3D
## The goal across the street: a shop front with a pink awning, a BONBONS sign, giant lollipops and a
## glowing doormat. The node sits on the building line, its door at local x = 0.

const DOOR_OFFSET := -2.35  ## where building-a's double door sits from its centre once turned around

var _mat_t := 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	var b: Node3D = load("res://assets/kenney/city/building-a.glb").instantiate()
	b.scale = Vector3.ONE * Street.BUILDING_SCALE
	b.rotation.y = PI
	add_child(b)
	var box := Street.mesh_aabb(b)
	b.position = Vector3(-DOOR_OFFSET, -position.y, -(box.end.z - global_position.z))
	_awning()
	_sign()
	for x in [-2.2, 2.2]:
		_lollipop(Vector3(x, 0, 0.9), Color(1.0, 0.35, 0.6) if x < 0 else Color(0.35, 0.75, 1.0))
	_doormat()


func _process(dt: float) -> void:
	_mat_t += dt
	if _mat:
		_mat.emission_energy_multiplier = 1.2 + 0.8 * sin(_mat_t * 4.0)


func _awning() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec4 a : source_color = vec4(1.0, 0.42, 0.68, 1.0);
uniform vec4 b : source_color = vec4(1.0, 0.97, 0.95, 1.0);
void fragment() {
	float s = step(0.5, fract(UV.x * 8.0));
	ALBEDO = mix(a.rgb, b.rgb, s);
	ROUGHNESS = 0.8;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var mesh := BoxMesh.new()
	mesh.size = Vector3(6.4, 0.12, 1.8)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = Vector3(0, 3.9, 0.85)
	m.rotation.x = deg_to_rad(18)
	add_child(m)
	# scalloped front edge
	for i in 8:
		var bump := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.4
		sm.height = 0.4
		bump.mesh = sm
		bump.scale = Vector3(1, 0.7, 0.35)
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(1.0, 0.42, 0.68) if i % 2 == 0 else Color(1.0, 0.97, 0.95)
		bump.material_override = bm
		bump.position = Vector3(-2.8 + i * 0.8, 3.55, 1.72)
		add_child(bump)


func _sign() -> void:
	var board := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(6.0, 1.3, 0.2)
	board.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.75)
	board.material_override = mat
	board.position = Vector3(0, 5.0, 0.25)
	add_child(board)
	var label := Label3D.new()
	label.text = "BONBONS"
	label.font = preload("res://src/ui/fonts.gd").bold()
	label.font_size = 160
	label.pixel_size = 0.006
	label.modulate = Color(0.95, 0.2, 0.5)
	label.outline_modulate = Color(1, 1, 1)
	label.outline_size = 36
	label.position = Vector3(0, 5.0, 0.37)
	add_child(label)


func _lollipop(pos: Vector3, col: Color) -> void:
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.06
	cyl.height = 2.2
	stick.mesh = cyl
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.98, 0.97, 0.95)
	stick.material_override = white
	stick.position = pos + Vector3(0, 1.1, 0)
	add_child(stick)
	var candy := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.7
	disc.bottom_radius = 0.7
	disc.height = 0.18
	candy.mesh = disc
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec4 col : source_color;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float r = length(p);
	float s = step(0.5, fract(ang / 6.2831 * 3.0 + r * 2.5));
	ALBEDO = mix(col.rgb, vec3(1.0), s);
	ROUGHNESS = 0.25;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("col", col)
	candy.material_override = mat
	candy.position = pos + Vector3(0, 2.6, 0)
	candy.rotation.x = PI / 2
	add_child(candy)


func _doormat() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.1
	ring.mesh = torus
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(1.0, 0.85, 0.3)
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.75, 0.2)
	ring.material_override = _mat
	ring.scale = Vector3(1, 0.15, 1)
	ring.position = Vector3(0, 0.03, 0.6)
	add_child(ring)
