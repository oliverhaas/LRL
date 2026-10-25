class_name Chalk
extends RefCounted
## Chalk drawings for the Spielstraße, drawn into small images with rough, patchy lines: a hopscotch
## (Himmel und Hölle), a sun and a flower. One pixel is about 2 cm.

const WHITE := Color(0.97, 0.96, 0.92, 0.9)
const PINK := Color(0.98, 0.62, 0.78, 0.9)
const YELLOW := Color(1.0, 0.88, 0.35, 0.9)
const BLUE := Color(0.55, 0.78, 1.0, 0.9)
const GREEN := Color(0.55, 0.9, 0.5, 0.9)


## Ten boxes up to the sky: 1, 2, 3 alone, 4 and 5 side by side, 6 alone, 7 and 8 side by side,
## then the half circle of the Himmel. 64 x 160, the sky at the top.
static func hopscotch() -> ImageTexture:
	var img := _blank(64, 160)
	var rng := _rng(1)
	var w := 30.0
	var h := 22.0
	var y := 156.0
	for row: int in [1, 1, 1, 2, 1, 2]:
		var left := 32.0 - w * row * 0.5
		var right := 32.0 + w * row * 0.5
		for edge in [y, y - h]:
			_line(img, Vector2(left, edge), Vector2(right, edge), 1.6, WHITE, rng)
		_line(img, Vector2(left, y), Vector2(left, y - h), 1.6, WHITE, rng)
		_line(img, Vector2(right, y), Vector2(right, y - h), 1.6, WHITE, rng)
		if row == 2:
			_line(img, Vector2(32, y), Vector2(32, y - h), 1.6, WHITE, rng)
		y -= h
	_arc(img, Vector2(32, y), w * 0.75, PI, TAU, 1.6, BLUE, rng)
	return ImageTexture.create_from_image(img)


## A yellow sun with a face and rays. 64 x 64.
static func sun() -> ImageTexture:
	var img := _blank(64, 64)
	var rng := _rng(2)
	var c := Vector2(32, 32)
	_arc(img, c, 13.0, 0.0, TAU, 1.8, YELLOW, rng)
	for k in 10:
		var a := TAU * k / 10.0
		var d := Vector2(cos(a), sin(a))
		_line(img, c + d * 18.0, c + d * 28.0, 1.6, YELLOW, rng)
	_line(img, c + Vector2(-5, -4), c + Vector2(-5, -3), 1.6, YELLOW, rng)
	_line(img, c + Vector2(5, -4), c + Vector2(5, -3), 1.6, YELLOW, rng)
	_arc(img, c + Vector2(0, 1), 6.0, 0.4, PI - 0.4, 1.4, YELLOW, rng)
	return ImageTexture.create_from_image(img)


## A pink flower on a green stem with two leaves. 64 x 64, the flower at the top.
static func flower() -> ImageTexture:
	var img := _blank(64, 64)
	var rng := _rng(3)
	var c := Vector2(32, 22)
	for k in 6:
		var a := TAU * k / 6.0
		_arc(img, c + Vector2(cos(a), sin(a)) * 9.0, 5.5, 0.0, TAU, 1.5, PINK, rng)
	_arc(img, c, 4.0, 0.0, TAU, 1.6, YELLOW, rng)
	_line(img, Vector2(32, 37), Vector2(32, 62), 1.6, GREEN, rng)
	_arc(img, Vector2(38, 50), 6.0, PI * 0.9, PI * 1.6, 1.5, GREEN, rng)
	_arc(img, Vector2(26, 54), 6.0, PI * 1.4, PI * 2.1, 1.5, GREEN, rng)
	return ImageTexture.create_from_image(img)


static func _blank(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	return img


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## A chalk line: dabs along it, some missing, some fainter.
static func _line(img: Image, a: Vector2, b: Vector2, r: float, color: Color, rng: RandomNumberGenerator) -> void:
	var n := maxi(1, int(a.distance_to(b) * 2.0))
	for i in n + 1:
		_dab(img, a.lerp(b, float(i) / n), r, color, rng)


static func _arc(img: Image, c: Vector2, radius: float, a0: float, a1: float, r: float, color: Color,
		rng: RandomNumberGenerator) -> void:
	var n := maxi(4, int(radius * (a1 - a0) * 2.0))
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		_dab(img, c + Vector2(cos(a), sin(a)) * radius, r, color, rng)


static func _dab(img: Image, at: Vector2, r: float, color: Color, rng: RandomNumberGenerator) -> void:
	for y in range(int(at.y - r), int(at.y + r) + 1):
		for x in range(int(at.x - r), int(at.x + r) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			if Vector2(x + 0.5, y + 0.5).distance_to(at) > r or rng.randf() < 0.25:
				continue
			var k := color
			k.a *= rng.randf_range(0.55, 1.0)
			if img.get_pixel(x, y).a < k.a:
				img.set_pixel(x, y, k)
