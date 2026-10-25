class_name Shopfront
extends Node3D
## A shop entrance on a house front: a striped awning, a sign board and, on a pole, a giant bread
## roll for the bakery or a giant ice-cream cone for the ice-cream parlour. The node stands at the
## door on the sidewalk side; local +Z points out to the street.

var title := "LADEN"
var stripe := Color(0.9, 0.3, 0.3)
var roll := false
var cone := false

var _t := 0.0
var _roll: Node3D


func _ready() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec4 a : source_color;
uniform vec4 b : source_color;
void fragment() {
	ALBEDO = mix(a.rgb, b.rgb, step(0.5, fract(UV.x * 7.0)));
	ROUGHNESS = 0.8;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("a", stripe)
	mat.set_shader_parameter("b", Color(1.0, 0.97, 0.92))
	var awning := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(5.0, 0.1, 1.6)
	awning.mesh = mesh
	awning.material_override = mat
	awning.position = Vector3(0, 3.0, 0.75)
	awning.rotation.x = deg_to_rad(16)
	add_child(awning)
	var sign := board(title, Color(1.0, 0.96, 0.82), stripe.darkened(0.25), 5.4, 0.9)
	sign.position = Vector3(0, 3.9, 0.12)
	add_child(sign)
	if roll:
		_bread_roll()
	if cone:
		_ice_cone()


func _process(dt: float) -> void:
	_t += dt
	if _roll:
		_roll.rotation.y = sin(_t * 1.3) * 0.25


## A flat sign board with big letters on it, facing +Z.
static func board(text: String, bg: Color, ink: Color, width: float, height: float) -> Node3D:
	var root := Node3D.new()
	var plate := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, 0.12)
	plate.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = bg
	plate.material_override = mat
	root.add_child(plate)
	var label := Label3D.new()
	label.text = text
	label.font = preload("res://src/ui/fonts.gd").bold()
	label.font_size = 120
	label.pixel_size = minf(height * 0.0055, width / (text.length() * 70.0))
	label.modulate = ink
	label.outline_size = 0
	label.position = Vector3(0, 0, 0.07)
	root.add_child(label)
	return root


## A pole beside the door for something big to swing on.
func _pole() -> void:
	_roll = Node3D.new()
	_roll.position = Vector3(3.6, 0, 0.9)
	add_child(_roll)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.07
	cyl.height = 3.4
	pole.mesh = cyl
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.35, 0.35, 0.38)
	pole.material_override = grey
	pole.position.y = 1.7
	_roll.add_child(pole)


## A Brötchen the size of a car, golden and slightly squashed, cut across the top.
func _bread_roll() -> void:
	_pole()
	var bun := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.9
	sphere.height = 1.8
	bun.mesh = sphere
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 crust = vec3(0.78, 0.47, 0.17);
	vec3 top = vec3(0.62, 0.34, 0.1);
	float k = smoothstep(-0.2, 0.6, lp.y);
	vec3 c = mix(crust, top, k);
	float ang = atan(lp.z, lp.x);
	float cut = smoothstep(0.08, 0.02, abs(sin(ang * 2.5))) * step(0.45, lp.y);
	c = mix(c, vec3(0.98, 0.88, 0.62), cut);
	ALBEDO = pow(c, vec3(2.2));
	ROUGHNESS = 0.7;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	bun.material_override = mat
	bun.scale = Vector3(1.0, 0.62, 1.0)
	bun.position.y = 3.7
	_roll.add_child(bun)


## A waffle cone taller than a child with three scoops on it: strawberry, chocolate, vanilla.
func _ice_cone() -> void:
	_pole()
	var waffle := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.03
	cyl.height = 1.5
	waffle.mesh = cyl
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float ang = atan(lp.z, lp.x) * 3.0;
	float g = max(step(0.85, fract(ang + lp.y * 6.0)), step(0.85, fract(ang - lp.y * 6.0)));
	vec3 c = mix(vec3(0.86, 0.62, 0.32), vec3(0.62, 0.38, 0.16), g);
	ALBEDO = pow(c, vec3(2.2));
	ROUGHNESS = 0.8;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	waffle.material_override = mat
	waffle.position.y = 3.45
	_roll.add_child(waffle)
	var scoops := [[Color(0.97, 0.55, 0.68), Vector3(-0.22, 4.35, 0.05)], [Color(0.45, 0.26, 0.15), Vector3(0.24, 4.32, -0.05)],
		[Color(0.99, 0.94, 0.78), Vector3(0.0, 4.78, 0.0)]]
	for sp in scoops:
		var scoop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.42
		sphere.height = 0.8
		scoop.mesh = sphere
		var m := StandardMaterial3D.new()
		m.albedo_color = sp[0]
		m.roughness = 0.6
		scoop.material_override = m
		scoop.position = sp[1]
		_roll.add_child(scoop)
