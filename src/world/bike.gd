class_name Bike
extends Node3D
## A bicycle with a rider, built from simple shapes, facing +Z like the cars. The wheels turn and the
## legs pedal as far as it moves forward. A racer rides a racing bike, crouched low, with a helmet.

const RIDERS := ["character-female-a", "character-female-b", "character-female-c", "character-female-e",
	"character-male-a", "character-male-b", "character-male-c", "character-male-e", "character-male-f"]
const FRAMES := [Color(0.85, 0.15, 0.15), Color(0.15, 0.4, 0.85), Color(0.2, 0.65, 0.3), Color(0.95, 0.75, 0.1),
	Color(0.95, 0.95, 0.95), Color(0.15, 0.15, 0.18), Color(0.95, 0.45, 0.7), Color(0.1, 0.7, 0.75)]
const WHEEL_R := 0.32
const BASE := 0.52  ## from the middle to each axle
const SADDLE := Vector3(0, 0.74, -0.24)
const RIDER_SCALE := 2.1

var wheels: Array[Node3D] = []
var racer := false

var _skeleton: Skeleton3D
var _legs: Array[int] = []
var _crank: Node3D
var _phase := 0.0
var _last := Vector3.INF
var _rng := RandomNumberGenerator.new()


## seed picks the colours and the rider.
func _init(as_racer := false, seed_value := 0) -> void:
	racer = as_racer
	_rng.seed = seed_value
	var frame := _mat(FRAMES[_rng.randi() % FRAMES.size()], 0.35)
	var dark := _mat(Color(0.12, 0.12, 0.13), 0.8)
	var metal := _mat(Color(0.72, 0.73, 0.75), 0.3)
	for z in [-BASE, BASE]:
		var w := Node3D.new()
		w.name = "wheel-back" if z < 0 else "wheel-front"
		w.position = Vector3(0, WHEEL_R, z)
		add_child(w)
		var tyre := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = WHEEL_R - (0.03 if racer else 0.045)
		torus.outer_radius = WHEEL_R
		torus.rings = 24
		torus.ring_segments = 8
		tyre.mesh = torus
		tyre.material_override = dark
		tyre.rotation.z = PI / 2
		w.add_child(tyre)
		for k in 3:
			var spoke := _box(Vector3(0.012, WHEEL_R * 1.9, 0.012), Vector3.ZERO, metal)
			spoke.rotation.x = k * PI / 3.0
			w.add_child(spoke)
		wheels.append(w)
	var rear := Vector3(0, WHEEL_R, -BASE)
	var front := Vector3(0, WHEEL_R, BASE)
	var bb := Vector3(0, 0.3, -0.02)
	var seat_top := Vector3(0, SADDLE.y - 0.08, SADDLE.z + 0.04)
	var head_top := Vector3(0, SADDLE.y + (0.0 if racer else 0.06), 0.36)
	var head_low := Vector3(0, 0.6, 0.4)
	for t in [[rear, bb], [bb, seat_top], [seat_top, rear], [seat_top, head_top], [bb, head_low], [head_low, head_top]]:
		_tube(t[0], t[1], 0.022, frame)
	for side in [-1.0, 1.0]:
		_tube(head_low + Vector3(side * 0.04, 0, 0), front + Vector3(side * 0.04, 0, 0), 0.016, frame)
	add_child(_box(Vector3(0.13, 0.05, 0.26), SADDLE, dark))
	var bar := head_top + Vector3(0, 0.12 if racer else 0.16, -0.02)
	_tube(head_top, bar, 0.018, metal)
	if racer:
		# drop bars, curling forward and down
		for side in [-1.0, 1.0]:
			_tube(bar + Vector3(side * 0.2, 0, 0), bar + Vector3(side * 0.2, -0.12, 0.08), 0.016, dark)
		_tube(bar + Vector3(-0.2, 0, 0), bar + Vector3(0.2, 0, 0), 0.016, dark)
	else:
		_tube(bar + Vector3(-0.28, 0.03, -0.05), bar + Vector3(0.28, 0.03, -0.05), 0.016, metal)
		# a mudguard over each wheel and a little basket in front
		for z in [-BASE, BASE]:
			add_child(_box(Vector3(0.09, 0.015, 0.42), Vector3(0, WHEEL_R * 2.0 + 0.04, z - 0.06 * signf(z)), frame))
		add_child(_box(Vector3(0.3, 0.2, 0.22), bar + Vector3(0, -0.12, 0.2), _mat(Color(0.75, 0.55, 0.3), 0.9)))
	_crank = Node3D.new()
	_crank.position = bb
	add_child(_crank)
	for side in [-1.0, 1.0]:
		var arm := _box(Vector3(0.025, 0.17, 0.035), Vector3(side * 0.1, -0.085 * side, 0), metal)
		_crank.add_child(arm)
		var pedal := _box(Vector3(0.1, 0.025, 0.07), Vector3(side * 0.14, -0.17 * side, 0), dark)
		_crank.add_child(pedal)


func _ready() -> void:
	_rider()


func _process(_dt: float) -> void:
	var at := global_position
	if _last != Vector3.INF:
		roll((at - _last).dot(global_basis.z.normalized()))
	_last = at


## Turns the wheels and the pedals for `dist` metres forward.
func roll(dist: float) -> void:
	for w in wheels:
		w.rotate_object_local(Vector3.RIGHT, dist / WHEEL_R)
	_phase += dist / 2.4 * TAU  # one turn of the pedals for 2.4 m
	_crank.rotation.x = _phase
	if _skeleton:
		for k in 2:
			var swing := 0.55 + 0.4 * sin(_phase + k * PI)
			_skeleton.set_bone_pose_rotation(_legs[k], Quaternion(Vector3.RIGHT, -swing))


func _rider() -> void:
	var model: String = RIDERS[_rng.randi() % RIDERS.size()]
	var n: Node3D = load("res://assets/kenney/characters/%s.glb" % model).instantiate()
	n.scale = Vector3.ONE * RIDER_SCALE
	# the hips (0.176 up and 0.029 back in the model) on the saddle, leaning toward the handlebar
	var lean := 0.45 if racer else 0.15
	n.rotation.x = lean
	var hip := Basis(Vector3.RIGHT, lean) * Vector3(0, 0.176, -0.029) * RIDER_SCALE
	n.position = SADDLE + Vector3(0, 0.04, 0) - hip
	add_child(n)
	var skeletons := n.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var sk: Skeleton3D = skeletons[0]
	_skeleton = sk
	# no animation plays: the arms reach for the handlebar, the legs pedal in roll()
	# the model stands in a T-pose: turn each arm from out to the side to forward and a bit down
	for side in [1.0, -1.0]:
		var bone := sk.find_bone("arm-left" if side > 0 else "arm-right")
		var down := 0.0 if racer else 0.3
		sk.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, down) * Quaternion(Vector3.UP, -side * PI / 2))
	_legs = [sk.find_bone("leg-left"), sk.find_bone("leg-right")]
	if racer:
		var helmet := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = 0.19
		dome.height = 0.19
		dome.is_hemisphere = true
		helmet.mesh = dome
		helmet.material_override = _mat(FRAMES[_rng.randi() % FRAMES.size()], 0.3)
		var att := BoneAttachment3D.new()
		att.bone_name = "head"
		sk.add_child(att)
		att.add_child(helmet)
		helmet.position = Vector3(0, 0.16, 0)
		helmet.scale = Vector3(1.0, 0.95, 1.1)
	roll(0.0)


## A thin cylinder from a to b.
func _tube(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 6
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	add_child(mi)


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
