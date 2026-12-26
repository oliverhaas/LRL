class_name Bubbles
extends Node3D
## Emma blows soap bubbles in the Spielstraße. They come out of the ring of her wand, drift along the
## street, rise and sink a little and burst after a while or at the ends of the street. catch(p)
## bursts the ones a child at p can reach. While a car comes (aside), Emma waits at the edge and
## blows from there. She stands in `map.people`, and on her way she waits for a child in front of
## her. Main calls tick().

const MAX := 7
const EVERY := 0.9  ## seconds between two bubbles
const REACH := 0.8  ## a child catches the bubbles this close, across the ground
const TOP := 2.3  ## and no higher than this
const EMMA_SPEED := 1.3
const EMMA_RADIUS := 1.1  ## with the child's own radius: far enough that her head does not fill the view
const POP_SEC := 0.15
const RIPE := 0.6  ## a bubble can be caught once it is this old (not straight from the wand)

var map: TownMap
var aside := false  ## a car comes: Emma waits at the edge
var spot: Vector3  ## where Emma plays
var edge: Vector3  ## where she waits while a car comes
var child: Variant = null  ## where the child is, or null
var area: Rect2  ## the street and its paved sides: bubbles stay over it

var _emma: Node3D
var _person := 0  ## her circle in map.people
var _anim: AnimationPlayer
var _ring: Node3D  ## the ring of her wand
var _bubbles: Array[Dictionary] = []  ## {"node", "vel", "top", "age", "life", "phase"}
var _pops: Array[Dictionary] = []  ## {"node", "t"}
var _timer := 0.0
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _mesh: SphereMesh


func _init(town_map: TownMap) -> void:
	map = town_map
	var r := map.play_street
	spot = map.emma
	edge = map.emma_edge
	_person = map.people.size()
	map.people.append(Vector3(spot.x, spot.z, EMMA_RADIUS))
	var half := r.width * 0.5 + TownMap.SIDEWALK
	area = Rect2(r.centre - half, r.from, half * 2.0, r.to - r.from)


func _ready() -> void:
	_rng.seed = 7
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://src/world/shaders/bubble.gdshader")
	_mesh = SphereMesh.new()
	_mesh.radial_segments = 16
	_mesh.rings = 8
	_emma = Folk.child("emma")
	_emma.scale = Vector3.ONE * 1.9
	_emma.position = spot
	_emma.rotation.y = 0.0
	add_child(_emma)
	var players := _emma.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		_anim = players[0]
		for a in ["holding-right", "walk"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_play("holding-right")
	_wand()


## Bursts the bubbles a child at p can reach and returns how many.
func catch(p: Vector3) -> int:
	var n := 0
	for b in _bubbles.duplicate():
		var at: Vector3 = (b.node as Node3D).position
		if b.age > RIPE and at.y < TOP and Vector2(at.x - p.x, at.z - p.z).length() < REACH:
			_pop(b)
			n += 1
	return n


## Where the bubbles are that a child could catch.
func catchable() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in _bubbles:
		var at: Vector3 = (b.node as Node3D).position
		if at.y < TOP:
			out.append(at)
	return out


func emma_position() -> Vector3:
	return _emma.position


func tick(dt: float) -> void:
	_walk(dt)
	_timer -= dt
	if _timer <= 0.0 and _bubbles.size() < MAX and _ring != null:
		_timer = EVERY * _rng.randf_range(0.7, 1.3)
		_blow()
	for b in _bubbles.duplicate():
		var n: Node3D = b.node
		b.age += dt
		var v: Vector3 = b.vel
		# stay over the street: turn back from its sides, burst at its ends or when old
		var p := n.position
		if p.x < area.position.x + 0.4 and v.x < 0.0 or p.x > area.end.x - 0.4 and v.x > 0.0:
			v.x = -v.x
		b.vel = v
		var lift: float = (b.top + sin(b.age * 1.8 + b.phase) * 0.15 - p.y) * 0.8
		n.position = p + Vector3(v.x, lift, v.z) * dt
		if b.age > b.life or not area.has_point(Vector2(n.position.x, n.position.z)):
			_pop(b)
	for k in _pops.duplicate():
		k.t += dt
		var m: MeshInstance3D = k.node
		var f: float = k.t / POP_SEC
		m.scale = Vector3.ONE * k.size * (1.0 + f * 0.6)
		m.set_instance_shader_parameter("fade", 1.0 - f)
		if f >= 1.0:
			m.queue_free()
			_pops.erase(k)


## Emma walks to the edge while a car comes and back afterwards; standing, she blows.
func _walk(dt: float) -> void:
	var want := edge if aside else spot
	var to := want - _emma.position
	to.y = 0.0
	if to.length() > 0.05:
		_emma.rotation.y = lerp_angle(_emma.rotation.y, atan2(to.x, to.z), 1.0 - exp(-dt * 10.0))
		if _in_the_way(to.normalized()):
			_play("holding-right")
			return
		var step := minf(to.length(), EMMA_SPEED * dt)
		_emma.position += to.normalized() * step
		map.people[_person] = Vector3(_emma.position.x, _emma.position.z, EMMA_RADIUS)
		_play("walk")
		return
	# at the edge she faces the street, else down the street, where the children come from
	var face := map.play_street.toward_centre(_emma.position) if aside else map.play_street.axis()
	_emma.rotation.y = lerp_angle(_emma.rotation.y, atan2(face.x, face.z), 1.0 - exp(-dt * 6.0))
	_play("holding-right")


## Is the child just ahead of her on the way `dir`?
func _in_the_way(dir: Vector3) -> bool:
	if child == null:
		return false
	var to: Vector3 = child - _emma.position
	to.y = 0.0
	return to.length() < EMMA_RADIUS + 0.6 and to.dot(dir) > 0.0


func _play(anim: String) -> void:
	if _anim and _anim.has_animation(anim) and _anim.current_animation != anim:
		_anim.play(anim, 0.2)


func _blow() -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.material_override = _mat
	var size := _rng.randf_range(0.09, 0.2)
	m.scale = Vector3.ONE * size
	add_child(m)
	m.position = _ring.global_position if _ring.is_inside_tree() else _emma.position + Vector3(0, 1.0, 0)
	m.set_instance_shader_parameter("seed", _rng.randf())
	var a := _rng.randf() * TAU
	var speed := _rng.randf_range(0.4, 0.9)
	# mostly along the street, a little across
	var v := map.play_street.axis() * cos(a) * speed + map.play_street.across_axis() * sin(a) * speed * 0.5
	_bubbles.append({"node": m, "vel": v, "top": _rng.randf_range(0.8, 2.2), "age": 0.0,
		"life": _rng.randf_range(9.0, 15.0), "phase": _rng.randf() * TAU, "size": size})


func _pop(b: Dictionary) -> void:
	_bubbles.erase(b)
	_pops.append({"node": b.node, "t": 0.0, "size": b.size})


## A wand with a ring in her right hand: a stick from the hand, the ring at its end.
func _wand() -> void:
	var skeletons := _emma.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "arm-right"
	skeletons[0].add_child(hand)
	var wand := Node3D.new()
	wand.scale = Vector3.ONE / 1.9  # in metres
	wand.position = Vector3(0, -0.12, 0.02)
	wand.rotation.x = PI / 2  # the stick (+Y) points the way the hand holds it
	hand.add_child(wand)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.35, 0.6)
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.008
	cyl.height = 0.24
	stick.mesh = cyl
	stick.material_override = mat
	stick.position = Vector3(0, 0.12, 0)
	wand.add_child(stick)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.04
	torus.outer_radius = 0.052
	ring.mesh = torus
	ring.material_override = mat
	ring.position = Vector3(0, 0.28, 0)
	ring.rotation.x = PI / 2
	wand.add_child(ring)
	_ring = ring
