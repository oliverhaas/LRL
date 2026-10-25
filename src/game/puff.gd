extends Node3D
## A cartoon puff of smoke: white balls that swell and fade, then the node frees itself.

const LIFE := 0.7

var _t := 0.0
var _balls: Array[MeshInstance3D] = []
var _dirs: Array[Vector3] = []
var _mat: StandardMaterial3D


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(1, 1, 1, 0.95)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 6
	for i in 14:
		var b := MeshInstance3D.new()
		b.mesh = mesh
		b.material_override = _mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var d := Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)).normalized()
		_dirs.append(d * randf_range(1.2, 2.6))
		b.position = d * 0.3
		add_child(b)
		_balls.append(b)


func _process(dt: float) -> void:
	_t += dt
	var k := _t / LIFE
	for i in _balls.size():
		_balls[i].position = _dirs[i] * ease(k, 0.35)
		_balls[i].scale = Vector3.ONE * lerpf(0.6, 2.4, ease(k, 0.4))
	_mat.albedo_color.a = 0.95 * (1.0 - k * k)
	if _t >= LIFE:
		queue_free()
