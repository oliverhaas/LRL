class_name FountainJets
extends Node3D
## The moving water of the market fountain: a jet at the top, eight arcs from the bowl's rim into the
## basin, and rings where they land.

const FALL := 9.8


func _init(at: Vector3) -> void:
	position = at


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		_arc(st, out * 0.90 + Vector3(0, 1.80, 0), out * 0.95 + Vector3(0, 0.75, 0), 0.62, 0.028)
	for i in 5:
		var a := TAU * i / 5.0
		_arc(st, Vector3(0, 2.52, 0), Vector3(cos(a), 0, sin(a)) * 0.55 + Vector3(0, 2.6, 0), 0.74, 0.02)
	var jets := MeshInstance3D.new()
	jets.mesh = st.commit()
	jets.material_override = _material(false)
	jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jets)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var ring := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.75, 0.75)
		ring.mesh = plane
		ring.material_override = _material(true)
		ring.position = Vector3(cos(a), 0, sin(a)) * 1.47 + Vector3(0, 0.485, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)


func _material(ring: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/jet.gdshader")
	mat.set_shader_parameter("ring", ring)
	return mat


## A thrown thread of water from p with speed v for `time` seconds, as two crossed ribbons.
func _arc(st: SurfaceTool, p: Vector3, v: Vector3, time: float, r: float) -> void:
	var n := 14
	var side := v.cross(Vector3.UP).normalized()
	for w: Vector3 in [side, side.cross(v.normalized())]:
		for i in n:
			for q in [[i, -1], [i, 1], [i + 1, 1], [i, -1], [i + 1, 1], [i + 1, -1]]:
				var t: float = time * q[0] / n
				var wide: float = r * (1.0 + 0.9 * t / time)
				st.set_uv(Vector2(q[1] * 0.5 + 0.5, t))
				st.set_normal(Vector3.UP)
				st.add_vertex(p + v * t - Vector3(0, FALL * 0.5 * t * t, 0) + w * wide * q[1])
