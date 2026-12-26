extends Node3D
## The playground behind the Ahornweg: a green fence with a gate, sand, a giant slide, swings that
## swing, a seesaw that rocks, a roundabout that turns, and Mats waiting at the gate with his ball.

const R := TownMap.PLAYGROUND
const Y := TownMap.SIDEWALK_Y
const GATE_X := 30.0
const SAND := Rect2(R.position + Vector2(2.0, 2.0), R.size - Vector2(4.0, 6.0))

var _t := 0.0
var _swings: Array[Node3D] = []
var _seesaw: Node3D
var _spinner: Node3D
var _mats: AnimationPlayer


func _ready() -> void:
	var sand := Ground.material(Ground.SAND)
	_box(Vector3(SAND.get_center().x, Y + 0.02, SAND.get_center().y), Vector3(SAND.size.x, 0.04, SAND.size.y), sand)
	_fence()
	_slide(Vector3(20.0, Y, -4.0))
	_swing_set(Vector3(38.0, Y, -6.0))
	_seesaw_at(Vector3(40.0, Y, 3.5))
	_roundabout(Vector3(24.0, Y, 4.0))
	_sandbox(Vector3(31.0, Y, -2.0))
	_friend()


func _process(dt: float) -> void:
	_t += dt
	for i in _swings.size():
		_swings[i].rotation.x = sin(_t * 2.1 + i * 1.7) * 0.55
	if _seesaw:
		_seesaw.rotation.z = sin(_t * 1.6) * 0.22
	if _spinner:
		_spinner.rotation.y += dt * 1.4


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	return m


func _box(pos: Vector3, size: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _pole(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node3D = self) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 10
	mi.mesh = cyl
	mi.material_override = mat
	parent.add_child(mi)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD) if absf(up.dot(Vector3.FORWARD)) < 0.9 else up.cross(Vector3.RIGHT)
	side = side.normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)


func _fence() -> void:
	var green := _mat(Color(0.11, 0.40, 0.23))
	var pickets: Array[Transform3D] = []
	var corners := [Vector3(R.position.x, Y, R.position.y), Vector3(R.end.x, Y, R.position.y),
		Vector3(R.end.x, Y, R.end.y), Vector3(R.position.x, Y, R.end.y)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var pieces := [[a, b]]
		if i == 2:  # the south side has the gate
			pieces = [[a, Vector3(GATE_X + 1.0, Y, a.z)], [Vector3(GATE_X - 1.0, Y, a.z), b]]
		for p in pieces:
			var p0: Vector3 = p[0]
			var p1: Vector3 = p[1]
			var mid := (p0 + p1) * 0.5
			var len := p0.distance_to(p1)
			var along_x := absf(p1.x - p0.x) > 0.1
			var size := Vector3(len, 0.08, 0.08) if along_x else Vector3(0.08, 0.08, len)
			_box(mid + Vector3(0, 1.1, 0), size, green)
			_box(mid + Vector3(0, 0.15, 0), size, green)
			var n := int(len / 0.25)
			for k in n + 1:
				pickets.append(Transform3D(Basis.from_scale(Vector3(0.04, 1.0, 0.04)), p0.lerp(p1, float(k) / n) + Vector3(0, 0.62, 0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = pickets.size()
	for i in pickets.size():
		mm.set_instance_transform(i, pickets[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = green
	add_child(mmi)
	_gate()


## Two green posts with coloured balls on top and a cloud-shaped board between them.
func _gate() -> void:
	var s := Shapes.new().finish("satin")
	for side in [-1.0, 1.0]:
		var x: float = side * 1.1
		s.box(Vector3(x, 1.5, 0), Vector3(0.18, 3.0, 0.18), Color(0.13, 0.52, 0.24), Basis.IDENTITY, 0.02)
		s.ball(Vector3(x, 3.13, 0), 0.17, School.PAINTS[0] if side < 0.0 else School.PAINTS[4], 12, 18)
	for back in [false, true]:
		var outline := PackedVector2Array()
		var steps := 120
		for i in steps:
			var a := TAU * i / steps
			# a rounded slab whose edge goes in bows
			var p := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45) * 1.62, signf(sin(a)) * pow(absf(sin(a)), 0.55) * 0.40)
			p += Vector2(cos(a), sin(a)) * 0.09 * absf(sin(a * 7.0))
			outline.append(p if back else p - Vector2(cos(a), sin(a)) * 0.06)
		s.plate(outline, 0.09 if back else 0.115, Color(0.96, 0.62, 0.10) if back else Color(0.99, 0.95, 0.84), Vector3(0, 2.55, 0.145))
	var root := Node3D.new()
	root.position = Vector3(GATE_X, Y, R.end.y)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	root.add_child(mi)
	for side in [-1.0, 1.0]:
		var word := School.letters("SPIELPLATZ", 2.75 if side > 0.0 else 1.85)  # behind it are the posts
		word.position = Vector3(0, 2.55, 0.145 + 0.062 * side)
		word.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(word)
	add_child(root)


func _slide(at: Vector3) -> void:
	var red := _mat(Color(0.80, 0.09, 0.07))
	var yellow := _mat(Color(0.98, 0.66, 0.06))
	var blue := _mat(Color(0.10, 0.33, 0.72))
	var h := 4.0
	for c in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		_pole(at + c * 0.9, at + c * 0.9 + Vector3(0, h + 1.4, 0), 0.08, blue)
	_box(at + Vector3(0, h, 0), Vector3(2.0, 0.15, 2.0), yellow)
	# pointy roof
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.6
	cone.height = 1.2
	cone.radial_segments = 4
	roof.mesh = cone
	roof.material_override = red
	roof.position = at + Vector3(0, h + 2.0, 0)
	roof.rotation.y = PI / 4
	add_child(roof)
	# ladder on the north side
	for dx in [-0.45, 0.45]:
		_pole(at + Vector3(dx, 0, -2.2), at + Vector3(dx, h, -1.0), 0.05, blue)
	for k in 9:
		var t := (k + 0.5) / 9.0
		_box(at + Vector3(0, h * t, lerpf(-2.2, -1.0, t)), Vector3(0.9, 0.05, 0.08), yellow)
	# the chute, long and wobbly-looking
	var length := 8.5
	var chute := _box(Vector3.ZERO, Vector3(1.1, 0.12, length), red)
	var drop := h - 0.3
	var run := sqrt(length * length - drop * drop)
	chute.position = at + Vector3(0, (h + 0.3) * 0.5, 1.0 + run * 0.5)
	chute.rotation.x = asin(drop / length)
	for dx in [-0.6, 0.6]:
		var rim := _box(Vector3.ZERO, Vector3(0.1, 0.35, length), red)
		rim.position = chute.position + Vector3(dx, 0.2, 0)
		rim.rotation.x = chute.rotation.x


func _swing_set(at: Vector3) -> void:
	var blue := _mat(Color(0.10, 0.33, 0.72))
	var orange := _mat(Color(0.92, 0.38, 0.05))
	var h := 3.0
	for dx in [-2.4, 2.4]:
		_pole(at + Vector3(dx, 0, -1.0), at + Vector3(dx, h, 0), 0.08, blue)
		_pole(at + Vector3(dx, 0, 1.0), at + Vector3(dx, h, 0), 0.08, blue)
	_pole(at + Vector3(-2.5, h, 0), at + Vector3(2.5, h, 0), 0.08, blue)
	for dx in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = at + Vector3(dx, h, 0)
		add_child(pivot)
		for sx in [-0.3, 0.3]:
			_box(Vector3(sx, -1.1, 0), Vector3(0.03, 2.2, 0.03), _mat(Color(0.3, 0.3, 0.32)), pivot)
		_box(Vector3(0, -2.25, 0), Vector3(0.75, 0.08, 0.35), orange, pivot)
		_swings.append(pivot)


func _seesaw_at(at: Vector3) -> void:
	var green := _mat(Color(0.25, 0.58, 0.16))
	var red := _mat(Color(0.80, 0.09, 0.07))
	_box(at + Vector3(0, 0.3, 0), Vector3(0.3, 0.6, 0.5), red)
	_seesaw = Node3D.new()
	_seesaw.position = at + Vector3(0, 0.62, 0)
	add_child(_seesaw)
	_box(Vector3.ZERO, Vector3(4.2, 0.12, 0.4), green, _seesaw)
	for dx in [-1.8, 1.8]:
		_box(Vector3(dx, 0.3, 0), Vector3(0.06, 0.5, 0.5), red, _seesaw)


func _roundabout(at: Vector3) -> void:
	_spinner = Node3D.new()
	_spinner.position = at
	add_child(_spinner)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 1.6
	cyl.height = 0.15
	disc.mesh = cyl
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float s = step(0.5, fract(atan(p.y, p.x) / 6.2831 * 6.0));
	ALBEDO = mix(vec3(0.9, 0.2, 0.2), vec3(1.0, 0.8, 0.2), s);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	disc.material_override = mat
	disc.position.y = 0.35
	_spinner.add_child(disc)
	var blue := _mat(Color(0.10, 0.33, 0.72))
	for i in 4:
		var a := TAU * i / 4.0
		_pole(Vector3(cos(a) * 1.3, 0.4, sin(a) * 1.3), Vector3(cos(a) * 0.4, 1.3, sin(a) * 0.4), 0.04, blue, _spinner)


func _sandbox(at: Vector3) -> void:
	var wood := _mat(Color(0.65, 0.45, 0.28))
	var sand := Ground.material(Ground.SAND)
	_box(at + Vector3(0, 0.12, 0), Vector3(3.6, 0.2, 3.6), sand)
	for side in [Vector3(1.9, 0, 0), Vector3(-1.9, 0, 0)]:
		_box(at + side + Vector3(0, 0.15, 0), Vector3(0.2, 0.3, 4.0), wood)
	for side in [Vector3(0, 0, 1.9), Vector3(0, 0, -1.9)]:
		_box(at + side + Vector3(0, 0.15, 0), Vector3(4.0, 0.3, 0.2), wood)
	var bucket := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.15
	cyl.height = 0.3
	bucket.mesh = cyl
	bucket.material_override = _mat(Color(1.0, 0.3, 0.5))
	bucket.position = at + Vector3(0.6, 0.38, 0.4)
	add_child(bucket)


func _friend() -> void:
	var n: Node3D = Folk.child("mats")
	n.scale = Vector3.ONE * 1.9
	n.position = Vector3(GATE_X + 2.2, Y, R.end.y - 1.6)
	n.rotation.y = 0.0
	add_child(n)
	var players := n.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		_mats = players[0]
		var anim := _mats.get_animation("emote-yes")
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR
			_mats.play("emote-yes")


## Mats kicks the ball, then goes back to waving.
func kick() -> void:
	if _mats and _mats.has_animation("attack-kick-right"):
		_mats.play("attack-kick-right")
		_mats.queue("emote-yes")
