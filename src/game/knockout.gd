class_name Knockout
extends Node3D
## After a hit: the player's body flies off in a cartoon arc and bounces. The eyes fly off with it and
## turn to what hit them, then the camera pulls out into a wide shot that shows the whole street. A big arrow marks the side the player
## did not look at (or, on the Hauptstraße, says never to go there).

signal landed

const GRAVITY := 24.0
const BODY_SCALE := 1.9  ## Kenney mini characters are 0.67 tall; this makes a child of about 1.3 m
const HOLD_SEC := 0.3  ## first person, right at the impact
const GLANCE_SEC := 0.12  ## the eyes turn to what hit them this fast
const PULL_SEC := 1.3
const ROOM := 0.2  ## once the body rests, lift the scene by this share of half the frame for the banner

var map: TownMap
var body: Node3D
var cam: Camera3D
var marker: Node3D

var _vel := Vector3.ZERO
var _spin_axis := Vector3.RIGHT
var _spin := 0.0
var _resting := false
var _t := 0.0
var _rest_t := 0.0
var _from: Transform3D
var _wide_pos := Vector3.ZERO
var _impact := Vector3.ZERO
var _glance := Basis()  ## the eyes looking back at what hit them
var _center := Vector3.ZERO
var _anim: AnimationPlayer
var _stars: Node3D


## push_dir: where the vehicle was heading. came_from: unit vector toward where it came from, or
## Vector3.ZERO for no arrow. words: the arrow's big and small labels. road and across: the street it
## happened on and the way the player was crossing it, for framing the wide shot; big frames more.
func start(player: Player, push_dir: Vector3, push_speed: float, came_from: Vector3, words: Array,
		road: Road, across: Vector3, big := false) -> void:
	clear()
	_impact = player.position
	body = load("res://assets/kenney/characters/character-female-d.glb").instantiate()
	body.scale = Vector3.ONE * BODY_SCALE
	add_child(body)
	body.global_position = player.position
	body.rotation.y = player.yaw + PI
	var players := body.find_children("*", "AnimationPlayer", true, false)
	_anim = players[0] if players.size() > 0 else null
	if _anim and _anim.has_animation("fall"):
		_anim.play("fall")
	push_dir.y = 0.0
	push_dir = push_dir.normalized()
	_vel = push_dir * clampf(push_speed * 0.5, 6.0, 10.0) + Vector3.UP * 11.0
	_spin_axis = push_dir.cross(Vector3.UP).normalized()
	_spin = 11.0
	_resting = false
	_t = 0.0
	_rest_t = 0.0

	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 600.0
	add_child(cam)
	_from = player.camera.global_transform
	cam.global_transform = _from
	var back := came_from if came_from != Vector3.ZERO else -push_dir
	_glance = _from.looking_at(_impact + back * 4.0 + Vector3.UP * 1.2, Vector3.UP).basis
	cam.current = true
	var anchor := _impact
	if came_from != Vector3.ZERO:
		marker = _make_marker(words)
		add_child(marker)
		marker.global_position = Vector3(_impact.x, 3.4, _impact.z) + came_from * 5.5
		marker.rotation.y = atan2(-came_from.x, -came_from.z)
		anchor = marker.global_position + came_from * 3.5  # the arrow tip and a bit of its label
	# the wide shot looks steeply down from above the far side of the street (clear of lamps and
	# trees) and frames everything from the arrow to where the body lands: the arrow, what hit you, you
	var landing := _impact + push_dir * Vector2(_vel.x, _vel.z).length() * 1.15
	var s := road.along((anchor + landing) * 0.5)
	_center = road.point(s, road.offset(_impact), 0.6)
	_wide_pos = road.point(s, 0.0, 24.0 if big else 17.0) + across * road.width * (0.3 if big else 0.42)


func clear() -> void:
	for n in [body, cam, marker, _stars]:
		if n and is_instance_valid(n):
			n.queue_free()
	body = null
	cam = null
	marker = null
	_stars = null


func tick(dt: float) -> void:
	if body == null:
		return
	_t += dt
	if not _resting:
		_vel.y -= GRAVITY * dt
		body.global_position += _vel * dt
		body.global_rotate(_spin_axis, _spin * dt)
		var ground := map.ground_height(body.global_position)
		if body.global_position.y <= ground and _vel.y < 0.0:
			body.global_position.y = ground
			if absf(_vel.y) < 4.0:
				_come_to_rest()
			else:
				_vel.y = -_vel.y * 0.38
				_vel.x *= 0.55
				_vel.z *= 0.55
				_spin *= 0.6
				body.global_position.y = ground + 0.01
	else:
		_rest_t += dt
		if _stars:
			_stars.rotation.y += dt * 4.0
	_update_camera(dt)
	# the eyes fly off inside the body: it shows once the camera has pulled out of it
	body.visible = cam.global_position.distance_to(body.global_position + Vector3.UP * 0.7) > 1.2


func _come_to_rest() -> void:
	_resting = true
	var yaw := body.rotation.y
	body.rotation = Vector3(0, yaw, 0)
	if _anim and _anim.has_animation("die"):
		_anim.play("die")
	_stars = _make_stars()
	add_child(_stars)
	_stars.global_position = body.global_position + Vector3(0, 0.9, 0)
	landed.emit()


func _update_camera(dt: float) -> void:
	if cam == null:
		return
	var focus := _center
	var k := clampf((_t - HOLD_SEC) / PULL_SEC, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var pos := (_from.origin + body.global_position - _impact).lerp(_wide_pos, k)
	if _resting:
		# drift in a little while the card comes up
		pos = pos.lerp(focus, minf(_rest_t * 0.02, 0.08))
	cam.global_position = pos
	if _resting:
		var half_h := (pos - focus).length() * tan(deg_to_rad(cam.fov * 0.5))
		cam.v_offset = lerpf(cam.v_offset, -ROOM * half_h, 1.0 - exp(-dt * 2.5))
	var look := Transform3D(Basis(), pos).looking_at(focus, Vector3.UP)
	var eyes := _from.basis.slerp(_glance, minf(_t / GLANCE_SEC, 1.0))
	cam.global_basis = eyes.slerp(look.basis, k) if k < 1.0 else look.basis


func _make_marker(words: Array) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.25, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.2, 0.1)
	mat.emission_energy_multiplier = 0.6
	var shaft := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.25, 3.0)
	shaft.mesh = box
	shaft.material_override = mat
	shaft.position = Vector3(0, 0, 1.0)
	root.add_child(shaft)
	var head := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(2.0, 1.8, 0.25)
	head.mesh = prism
	head.material_override = mat
	head.rotation.x = -PI / 2
	head.position = Vector3(0, 0, -1.3)
	root.add_child(head)
	var label := Label3D.new()
	label.text = words[0]
	label.font = preload("res://src/ui/fonts.gd").bold()
	label.font_size = 150
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(1, 0.95, 0.3)
	label.outline_modulate = Color(0.25, 0.05, 0.05)
	label.outline_size = 40
	label.no_depth_test = true
	# Both labels hang from one point and are pushed apart in screen space: seen from high above,
	# a gap along world Y shrinks to nothing and the lines overlap.
	label.position = Vector3(0, 1.9, 0.5)
	label.offset = Vector2(0, 80)
	root.add_child(label)
	var small := Label3D.new()
	small.text = words[1]
	small.font = preload("res://src/ui/fonts.gd").bold()
	small.font_size = 60
	small.pixel_size = 0.01
	small.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	small.outline_modulate = Color(0.1, 0.1, 0.15)
	small.outline_size = 24
	small.no_depth_test = true
	small.position = Vector3(0, 1.9, 0.5)
	small.offset = Vector2(0, -45)
	root.add_child(small)
	return root


func _make_stars() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.1)
	mat.emission_energy_multiplier = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := _star_mesh(0.26, 0.11)
	for i in 5:
		var star := MeshInstance3D.new()
		star.mesh = mesh
		star.material_override = mat
		var a := TAU * i / 5.0
		star.position = Vector3(cos(a) * 0.55, sin(a * 2.0) * 0.08, sin(a) * 0.55)
		star.rotation.y = -a
		root.add_child(star)
	return root


static func _star_mesh(outer: float, inner: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a0 := TAU * i / 10.0 - PI / 2
		var a1 := TAU * (i + 1) / 10.0 - PI / 2
		var r0 := outer if i % 2 == 0 else inner
		var r1 := outer if (i + 1) % 2 == 0 else inner
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a1) * r1, -sin(a1) * r1, 0))
		st.add_vertex(Vector3(cos(a0) * r0, -sin(a0) * r0, 0))
	return st.commit()
