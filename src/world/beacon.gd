extends Node3D
## Marks where to go: a column of light from the ground up and a fat arrow bobbing above it. The
## column fades as the viewer walks up to it, so they never stand inside a yellow fog.

const GLOW_ALPHA := 0.35

## Who is walking toward it (the player).
var viewer: Node3D

var _t := 0.0
var _arrow: Node3D
var _glow: StandardMaterial3D


func _ready() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(1.0, 0.8, 0.25, GLOW_ALPHA)
	glow.disable_receive_shadows = true
	var col := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.9
	cyl.height = 14.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	col.mesh = cyl
	col.material_override = glow
	_glow = glow
	col.position.y = 7.0
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(col)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.6, 0.1)
	mat.emission_energy_multiplier = 0.8
	_arrow = Node3D.new()
	add_child(_arrow)
	var head := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.4, 1.2, 0.4)
	head.mesh = prism
	head.material_override = mat
	head.rotation.z = PI
	_arrow.add_child(head)
	var shaft := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 1.0, 0.36)
	shaft.mesh = box
	shaft.material_override = mat
	shaft.position.y = 1.05
	_arrow.add_child(shaft)


func _process(dt: float) -> void:
	_t += dt
	_arrow.position.y = 3.6 + absf(sin(_t * 3.0)) * 0.8
	_arrow.rotation.y += dt * 1.8
	if viewer:
		var d := Vector2(viewer.position.x - position.x, viewer.position.z - position.z).length()
		_glow.albedo_color.a = GLOW_ALPHA * clampf((d - 1.5) / 5.0, 0.0, 1.0)
