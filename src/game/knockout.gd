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
const WORDS_SEC := 1.4  ## the comic burst is gone by then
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
var _real := 0.0  ## seconds since the hit, not slowed down
var _rest_t := 0.0
var _from: Transform3D
var _wide_pos := Vector3.ZERO
var _impact := Vector3.ZERO
var _glance := Basis()  ## the eyes looking back at what hit them
var _center := Vector3.ZERO
var _anim: AnimationPlayer
var _stars: Node3D
var _words: Control
var _words_layer: CanvasLayer


## push_dir: where the vehicle was heading. came_from: unit vector toward where it came from, or
## Vector3.ZERO for no arrow. words: the arrow's big and small labels. road and across: the street it
## happened on and the way the player was crossing it, for framing the wide shot; big frames more.
func start(player: Player, push_dir: Vector3, push_speed: float, came_from: Vector3, words: Array,
		road: Road, across: Vector3, big := false) -> void:
	clear()
	_impact = player.position
	body = Folk.child("kind")
	body.scale = Vector3.ONE * BODY_SCALE
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("dizzy", 1.0)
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
	_real = 0.0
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
		marker = _make_marker()
		add_child(marker)
		_words_layer = _make_words(words)
		add_child(_words_layer)
		marker.global_position = Vector3(_impact.x, 3.4, _impact.z) + came_from * 5.5
		marker.rotation.y = atan2(-came_from.x, -came_from.z)
		anchor = marker.global_position + came_from * 3.5  # the arrow tip and a bit of its label
	# the wide shot looks steeply down from above the far side of the street (clear of lamps and
	# trees) and frames everything from the arrow to where the body lands: the arrow, what hit you, you
	var landing := _impact + push_dir * Vector2(_vel.x, _vel.z).length() * 1.15
	var mid := (anchor + landing) * 0.5
	var high := 24.0 if big else 17.0
	if absf(push_dir.dot(road.axis())) < 0.5:
		# what hit you came from the side of the street (a driveway): look along the street instead, so
		# the scene still lies across the picture and the banner does not hide you
		var ahead := road.axis() * (1.0 if player.look_dir().dot(road.axis()) >= 0.0 else -1.0)
		_center = Vector3(mid.x, 0.6, mid.z)
		_wide_pos = Vector3(mid.x, high, mid.z) - ahead * 5.0
		return
	var s := road.along(mid)
	_center = road.point(s, road.offset(_impact), 0.6)
	_wide_pos = road.point(s, 0.0, high) + across * road.width * (0.3 if big else 0.42)


func clear() -> void:
	for n in [body, cam, marker, _stars, _words_layer]:
		if n and is_instance_valid(n):
			n.queue_free()
	body = null
	cam = null
	marker = null
	_stars = null
	_words = null
	_words_layer = null


func tick(dt: float) -> void:
	if body == null:
		return
	_t += dt
	_real += dt / maxf(Engine.time_scale, 0.05)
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
			_stars.global_position = _head()
	_update_camera(dt)
	_update_words()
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
	_stars.global_position = _head()
	landed.emit()


## A little above the head, wherever the body lies.
func _head() -> Vector3:
	for s: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		var bone := s.find_bone("head")
		if bone >= 0:
			return s.global_transform * s.get_bone_global_pose(bone) * Vector3(0, 0.12, 0) + Vector3(0, 0.45, 0)
	return body.global_position + Vector3(0, 0.9, 0)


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


## A flat arrow like on a road sign, red with a white edge, lying in the air and pointing along -Z.
func _make_marker() -> Node3D:
	var root := Node3D.new()
	var s := Shapes.new().finish("satin")
	for k in 2:
		var g := 0.0 if k == 0 else 0.13
		var outline := PackedVector2Array([Vector2(0, 2.2 + g * 1.5), Vector2(1.15 + g * 2.0, 0.6 - g), Vector2(0.42 + g, 0.6 - g), Vector2(0.42 + g, -2.4 - g),
			Vector2(-0.42 - g, -2.4 - g), Vector2(-0.42 - g, 0.6 - g), Vector2(-1.15 - g * 2.0, 0.6 - g)])
		s.plate(outline, 0.30 - k * 0.08, [Color(0.82, 0.05, 0.05), Color(0.97, 0.96, 0.94)][k], Vector3.ZERO, Basis(Vector3.RIGHT, -PI / 2))
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


## The words are drawn on the screen, not in the street, so that nothing hides them or dulls their
## colour; they ride above the arrow and pop up once the comic burst is gone.
func _make_words(words: Array) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 0
	_words = Control.new()
	_words.modulate.a = 0.0
	layer.add_child(_words)
	var y := 0.0
	for k in 2:
		var label := Label.new()
		label.text = words[k]
		label.add_theme_font_override("font", preload("res://src/ui/fonts.gd").bold())
		label.add_theme_font_size_override("font_size", [120, 44][k])
		label.add_theme_color_override("font_color", [Color(1.0, 0.84, 0.12), Color.WHITE][k])
		label.add_theme_color_override("font_outline_color", [Color(0.30, 0.03, 0.05), Color(0.10, 0.10, 0.16)][k])
		label.add_theme_constant_override("outline_size", [34, 18][k])
		var font: Font = preload("res://src/ui/fonts.gd").bold()
		var size := font.get_string_size(words[k], HORIZONTAL_ALIGNMENT_LEFT, -1, [120, 44][k])
		label.position = Vector2(-size.x * 0.5, y)
		y += size.y * [0.92, 1.0][k]
		_words.add_child(label)
	for label in _words.get_children():
		label.position.y -= y
	return layer


func _update_words() -> void:
	if _words == null or marker == null:
		return
	var tip := marker.global_position + Vector3.UP * 0.9
	var view := cam.get_viewport().get_visible_rect().size
	_words.visible = not cam.is_position_behind(tip)
	if not _words.visible:
		return
	var grow := clampf((_real - WORDS_SEC) / 0.22, 0.0, 1.0)
	var size := view.y / 1080.0 * (1.0 + 0.25 * sin(grow * PI))
	_words.modulate.a = grow
	_words.scale = Vector2.ONE * size * maxf(grow, 0.01)
	# above every point of the arrow's head, from wherever the camera looks
	var at := cam.unproject_position(tip)
	for q in [Vector3(0, 0, -2.4), Vector3(1.4, 0, -0.5), Vector3(-1.4, 0, -0.5)]:
		at.y = minf(at.y, cam.unproject_position(marker.global_transform * q).y - 14.0 * size)
	_words.position = Vector2(clampf(at.x, view.x * 0.22, view.x * 0.78), clampf(at.y, view.y * 0.25, view.y * 0.95))


func _make_stars() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.1)
	mat.emission_energy_multiplier = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED  # they turn to the camera, wherever it is
	var mesh := _star_mesh(0.24, 0.11)
	for i in 5:
		var star := MeshInstance3D.new()
		star.mesh = mesh
		star.material_override = mat
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * i / 5.0
		star.position = Vector3(cos(a) * 0.55, sin(a * 2.0) * 0.08, sin(a) * 0.55)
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
