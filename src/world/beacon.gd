extends Node3D
## Marks where to go: a soft beam of light, a ring on the ground and a fat arrow bobbing above it.
## From afar the beam stands high over the hedges; close by it sinks to a glow, so nobody stands
## inside a yellow fog and it does not hide the door it points at.

const TALL := 13.0

## Who is walking toward it (the player).
var viewer: Node3D

var _t := 0.0
var _arrow: Node3D
var _glow: ShaderMaterial


func _ready() -> void:
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://src/world/shaders/beacon.gdshader")
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.8
	cyl.bottom_radius = 0.8
	cyl.height = TALL
	cyl.radial_segments = 40
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.material_override = _glow
	beam.position.y = TALL * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var ring := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.6, 2.6)
	ring.mesh = plane
	var flat := ShaderMaterial.new()
	flat.shader = _glow.shader
	flat.set_shader_parameter("ring", true)
	ring.material_override = flat
	ring.position.y = 0.03
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var gold := MeshInstance3D.new()
	var outline := PackedVector2Array([Vector2(0, 0), Vector2(0.52, 0.56), Vector2(0.22, 0.56), Vector2(0.22, 1.15),
		Vector2(-0.22, 1.15), Vector2(-0.22, 0.56), Vector2(-0.52, 0.56)])
	gold.mesh = Shapes.new().finish("gloss").plate(outline, 0.22, Color(1.0, 0.66, 0.02)).commit()
	_arrow = Node3D.new()
	_arrow.add_child(gold)
	add_child(_arrow)


func _process(dt: float) -> void:
	_t += dt
	_arrow.position.y = 1.35 + absf(sin(_t * 3.0)) * 0.45
	_arrow.rotation.y += dt * 1.8
	if viewer:
		var d := Vector2(viewer.position.x - position.x, viewer.position.z - position.z).length()
		_glow.set_shader_parameter("tall", lerpf(1.1, TALL, smoothstep(12.0, 40.0, d)))
		_glow.set_shader_parameter("strength", clampf((d - 1.5) / 5.0, 0.0, 1.0))
