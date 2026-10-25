class_name Signs
extends RefCounted
## German road signs drawn into small images, and posts to put them on: the zebra crossing sign
## (Zeichen 350), "Achtung Kinder" (Zeichen 136), the Radweg sign (Zeichen 237), the Spielstraße and
## its end (Zeichen 325.1 and 325.2), the bicycle painted on the Radweg, and the little man of the
## pedestrian light.

const BLUE := Color(0.08, 0.33, 0.72)
const RED := Color(0.85, 0.1, 0.12)


## The little man of a pedestrian light, white on clear: standing still, or walking.
static func figure(walking: bool) -> ImageTexture:
	var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_man(img, Vector2.ZERO, 1.0, walking, Color.WHITE)
	return ImageTexture.create_from_image(img)


## Zeichen 350: a blue square with a white triangle, someone walking over a zebra crossing on it.
static func zebra() -> ImageTexture:
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	_fill(img, func(p: Vector2): return true, Color.WHITE)
	_fill(img, func(p: Vector2): return p.x > 4 and p.x < 92 and p.y > 4 and p.y < 92, BLUE)
	var tri := [Vector2(48, 10), Vector2(88, 84), Vector2(8, 84)]
	_fill(img, func(p: Vector2): return Geometry2D.is_point_in_polygon(p, tri), Color.WHITE)
	_fill(img, func(p: Vector2): return p.y > 70 and p.y < 78 and int(p.x / 7.0) % 2 == 0 and absf(p.x - 48) < 26,
		Color.BLACK)
	_man(img, Vector2(32, 26), 0.95, true, Color.BLACK)
	return ImageTexture.create_from_image(img)


## Zeichen 136: a red-edged triangle with two children running.
static func children() -> ImageTexture:
	var img := Image.create(96, 88, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outer := [Vector2(48, 2), Vector2(94, 84), Vector2(2, 84)]
	var inner := [Vector2(48, 18), Vector2(81, 77), Vector2(15, 77)]
	_fill(img, func(p: Vector2): return Geometry2D.is_point_in_polygon(p, outer), RED)
	_fill(img, func(p: Vector2): return Geometry2D.is_point_in_polygon(p, inner), Color.WHITE)
	_man(img, Vector2(26, 38), 0.78, true, Color.BLACK)
	_man(img, Vector2(44, 46), 0.6, true, Color.BLACK)
	return ImageTexture.create_from_image(img)


## Zeichen 237: a blue disc with a white bicycle.
static func bike() -> ImageTexture:
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_fill(img, func(p: Vector2): return p.distance_to(Vector2(48, 48)) < 47.5, Color.WHITE)
	_fill(img, func(p: Vector2): return p.distance_to(Vector2(48, 48)) < 44.0, BLUE)
	_bicycle(img, Vector2(48, 50), 1.45, Color.WHITE)
	return ImageTexture.create_from_image(img)


## Zeichen 325.1, the Spielstraße: a blue rectangle with a house, a car, a grown-up and a child
## with a ball, all in white. Zeichen 325.2 (end) has a red bar across it.
static func play_street(end: bool) -> ImageTexture:
	var img := Image.create(144, 96, false, Image.FORMAT_RGBA8)
	_fill(img, func(p: Vector2): return true, Color.WHITE)
	_fill(img, func(p: Vector2): return p.x > 4 and p.x < 140 and p.y > 4 and p.y < 92, BLUE)
	var roof := [Vector2(90, 38), Vector2(112, 16), Vector2(134, 38)]
	var house := func(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p, roof) or p.x > 95 and p.x < 129 and p.y >= 37 and p.y < 62
	_fill(img, house, Color.WHITE)
	_fill(img, func(p: Vector2): return p.x > 106 and p.x < 118 and p.y > 44 and p.y < 54, BLUE)
	var cabin := [Vector2(78, 70), Vector2(84, 60), Vector2(104, 60), Vector2(112, 70)]
	var car := func(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p, cabin) or p.x > 66 and p.x < 124 and p.y >= 69 and p.y < 80
	_fill(img, car, Color.WHITE)
	for w in [Vector2(78, 81), Vector2(112, 81)]:
		_fill(img, func(p: Vector2): return p.distance_to(w) < 5.5, BLUE)
		_fill(img, func(p: Vector2): return p.distance_to(w) < 3.5, Color.WHITE)
	_man(img, Vector2(14, 22), 1.15, true, Color.WHITE)
	_man(img, Vector2(44, 52), 0.68, true, Color.WHITE)
	_fill(img, func(p: Vector2): return p.distance_to(Vector2(66, 84)) < 5.0, Color.WHITE)
	if end:
		var a := Vector2(10, 8)
		var b := Vector2(134, 88)
		var bar := func(p: Vector2) -> bool:
			var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			return p.distance_to(a.lerp(b, t)) < 5.0
		_fill(img, bar, RED)
	return ImageTexture.create_from_image(img)


## The bicycle painted on the Radweg, white on clear.
static func bike_mark() -> ImageTexture:
	var img := Image.create(128, 80, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_bicycle(img, Vector2(64, 42), 2.2, Color.WHITE)
	return ImageTexture.create_from_image(img)


## A grey post with a sign on top whose front faces `face`; the back is plain metal.
static func post(tex: Texture2D, size: Vector2, pos: Vector3, face: Vector3, height := 2.4) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = atan2(face.x, face.z)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.04
	cyl.height = height
	pole.mesh = cyl
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.6, 0.62, 0.65)
	pole.material_override = grey
	pole.position.y = height * 0.5
	root.add_child(pole)
	var front := StandardMaterial3D.new()
	front.albedo_texture = tex
	front.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	front.roughness = 0.5
	var back := StandardMaterial3D.new()
	back.albedo_texture = tex
	back.albedo_color = Color(0, 0, 0)
	back.emission_enabled = true
	back.emission = Color(0.42, 0.43, 0.45)
	back.emission_energy_multiplier = 0.4
	back.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	for side in [1.0, -1.0]:
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = size
		q.mesh = quad
		q.material_override = front if side > 0 else back
		q.position = Vector3(0, height + size.y * 0.5 - 0.1, 0.05 * side)
		q.rotation.y = 0.0 if side > 0 else PI
		root.add_child(q)
	return root


static func _fill(img: Image, inside: Callable, color: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			if inside.call(Vector2(x + 0.5, y + 0.5)):
				img.set_pixel(x, y, color)


## A bicycle from the side, centred on `at`, about 56 * k wide: two rings and the frame.
static func _bicycle(img: Image, at: Vector2, k: float, color: Color) -> void:
	var rear := Vector2(-17, 7)
	var front := Vector2(17, 7)
	var bb := Vector2(-1, 7)
	var seat := Vector2(-6, -8)
	var head := Vector2(11, -9)
	var lines := [[rear, bb], [bb, seat], [seat, rear], [seat, head], [bb, head], [head, front],
		[Vector2(-10, -10), Vector2(-2, -10)], [head, Vector2(9, -14)], [Vector2(8, -14), Vector2(14, -14)]]
	for y in range(maxi(0, int(at.y - 26 * k)), mini(img.get_height(), int(at.y + 22 * k))):
		for x in range(maxi(0, int(at.x - 30 * k)), mini(img.get_width(), int(at.x + 30 * k))):
			var p := (Vector2(x + 0.5, y + 0.5) - at) / k
			var on := absf(p.distance_to(rear) - 9.5) < 1.6 or absf(p.distance_to(front) - 9.5) < 1.6
			for l in lines:
				var a: Vector2 = l[0]
				var b: Vector2 = l[1]
				var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
				on = on or p.distance_to(a.lerp(b, t)) < 1.4
			if on:
				img.set_pixel(x, y, color)


## A stick figure of head and limbs in a 32 x 48 box at `at`, scaled by k.
static func _man(img: Image, at: Vector2, k: float, walking: bool, color: Color) -> void:
	var parts: Array
	if walking:
		parts = [[Vector2(17, 7), Vector2(17, 7), 5.0], [Vector2(16, 15), Vector2(15, 29), 4.5],
			[Vector2(16, 17), Vector2(23, 25), 2.2], [Vector2(16, 17), Vector2(9, 26), 2.2],
			[Vector2(15, 29), Vector2(23, 44), 2.6], [Vector2(15, 29), Vector2(8, 43), 2.6]]
	else:
		parts = [[Vector2(16, 7), Vector2(16, 7), 5.0], [Vector2(16, 15), Vector2(16, 30), 4.5],
			[Vector2(16, 17), Vector2(10, 29), 2.2], [Vector2(16, 17), Vector2(22, 29), 2.2],
			[Vector2(14, 30), Vector2(13, 45), 2.6], [Vector2(18, 30), Vector2(19, 45), 2.6]]
	var x0 := int(at.x)
	var y0 := int(at.y)
	for y in range(y0, mini(img.get_height(), y0 + int(48 * k) + 1)):
		for x in range(x0, mini(img.get_width(), x0 + int(32 * k) + 1)):
			var p := (Vector2(x + 0.5, y + 0.5) - at) / k
			for part in parts:
				var a: Vector2 = part[0]
				var b: Vector2 = part[1]
				var t := 0.0 if a == b else clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
				if p.distance_to(a.lerp(b, t)) <= part[2]:
					img.set_pixel(x, y, color)
					break
