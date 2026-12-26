class_name School
extends Node3D
## What makes a school of the building at TownMap's "schule": two giant crayons that hold up its name,
## bunting, paper pictures in the windows, a clock and a row of scooters. It stands at the gate, its
## front toward -Z, like the building.

const PAINTS := [Color(0.90, 0.16, 0.14), Color(0.98, 0.62, 0.08), Color(0.98, 0.80, 0.12), Color(0.24, 0.66, 0.26),
	Color(0.10, 0.52, 0.86), Color(0.52, 0.28, 0.72), Color(0.92, 0.32, 0.58)]
const NAME := "GRUNDSCHULE"
const HALF := 2.75  ## the crayons stand this far to either side of the gate
const SIGN_Y := 2.78

var _s := Shapes.new()


## `house` is the building, `wall` how far its front lies behind the gate.
func _init(house: Node3D, at: Vector3, wall: float) -> void:
	position = at
	_crayon(Vector3(-HALF, 0, 0), PAINTS[0])
	_crayon(Vector3(HALF, 0, 0), PAINTS[4])
	_name_board()
	_bunting(Vector3(-HALF, 3.25, 0.1), Vector3(1.0, 3.9, wall - 0.05), 0.35, 9)
	_bunting(Vector3(HALF, 3.25, 0.1), Vector3(12.0, 3.1, wall - 0.05), 0.55, 24)
	for i in 5:
		_scooter(Vector3(4.6 + i * 0.62, 0, wall - 1.0), PAINTS[(i * 3 + 1) % PAINTS.size()])
	_rack(Vector3(4.6, 0, wall - 0.55), 4 * 0.62)
	if house:
		_pictures(house)
	var mi := MeshInstance3D.new()
	mi.mesh = _s.commit()
	add_child(mi)


## A wax crayon: a paper sleeve with two dark rings, a blunt tip on top.
func _crayon(foot: Vector3, c: Color) -> void:
	_s.at = Transform3D(Basis.IDENTITY, foot)
	_s.finish("matt").turned([Vector2(0.30, 0.0), Vector2(0.30, 0.10), Vector2(0.27, 0.13), Vector2(0.0, 0.13)], Color(0.62, 0.60, 0.57), 20)
	_s.finish("satin").turned([Vector2(0.17, 0.1), Vector2(0.17, 0.42)], c, 20, true)
	_s.finish("matt")
	_s.turned([Vector2(0.17, 0.42), Vector2(0.185, 0.42), Vector2(0.185, 3.18), Vector2(0.17, 3.18)], c.lightened(0.10), 20)
	for y in [0.55, 2.98]:
		_s.turned([Vector2(0.185, y), Vector2(0.188, y), Vector2(0.188, y + 0.09), Vector2(0.185, y + 0.09)], c.darkened(0.62), 20)
	_s.finish("satin")
	_s.turned([Vector2(0.17, 3.18), Vector2(0.17, 3.36), Vector2(0.155, 3.39)], c, 20, true)
	_s.turned([Vector2(0.105, 3.39), Vector2(0.05, 3.66), Vector2(0.03, 3.69), Vector2(0.0, 3.695)], c, 20, true)
	_s.turned([Vector2(0.155, 3.39), Vector2(0.105, 3.39)], c, 20)
	_s.at = Transform3D.IDENTITY


func _name_board() -> void:
	var w := HALF * 2.0 - 0.30
	_s.finish("satin")
	_s.box(Vector3(0, SIGN_Y, 0), Vector3(w, 0.72, 0.09), Color(0.16, 0.42, 0.74), Basis.IDENTITY, 0.03)
	_s.box(Vector3(0, SIGN_Y, 0), Vector3(w - 0.12, 0.60, 0.115), Color(0.98, 0.95, 0.86), Basis.IDENTITY, 0.02)
	for side in [-1.0, 1.0]:
		var word := letters(NAME, w - 0.55)
		word.position = Vector3(0, SIGN_Y, 0.062 * side)
		word.rotation.y = 0.0 if side > 0.0 else PI
		add_child(word)


## A word `wide` metres long in coloured letters that dance a little, to be read from +Z.
static func letters(word: String, wide: float) -> Node3D:
	var root := Node3D.new()
	var font: Font = preload("res://src/ui/fonts.gd").bold()
	const SIZE := 130
	var px := wide / font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var x := -wide * 0.5
	for i in word.length():
		var adv := font.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x * px
		var l := Label3D.new()
		l.text = word[i]
		l.font = font
		l.font_size = SIZE
		l.pixel_size = px
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.modulate = (PAINTS[i * 3 % PAINTS.size()] as Color).darkened(0.24)
		l.position = Vector3(x + adv * 0.5, 0.05 * adv * (1 if i % 2 else -1), 0)
		l.rotation.z = 0.05 * (1 if i % 3 == 0 else -1)
		root.add_child(l)
		x += adv
	return root


## Pennants on a string that sags in the middle.
func _bunting(a: Vector3, b: Vector3, sag: float, n: int) -> void:
	var last := a
	_s.finish("matt")
	var out := (b - a).cross(Vector3.UP).normalized()
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		if i > 0:
			_s.tube(last, p, 0.006, 0.006, Color(0.9, 0.9, 0.88), 4, false)
			var d := (p - last) * 0.36
			var mid := (p + last) * 0.5
			var c: Color = PAINTS[i % PAINTS.size()]
			var tip := mid + Vector3.DOWN * 0.27 + out * 0.03 * (1 if i % 2 else -1)
			_s.sheet([mid - d, mid + d, tip, tip], out, c)
			_s.sheet([mid - d, mid + d, tip, tip], -out, c)
		last = p
	for end in [a, b]:  # tied to an iron eye
		_s.finish("metal").ball(end, 0.03, Color(0.45, 0.46, 0.48), 6, 8)
		_s.tube(end, end + Vector3(0, 0, 0.10 if end == b else -0.10), 0.012, 0.012, Color(0.45, 0.46, 0.48), 6)
	_s.finish("matt")


## A child's scooter leaning on the rack, its front to +Z.
func _scooter(at: Vector3, c: Color) -> void:
	_s.at = Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, 0.10), at)
	var steel := Color(0.72, 0.73, 0.75)
	var black := Color(0.10, 0.10, 0.11)
	_s.finish("matt")
	for z in [-0.34, 0.36]:
		_s.tube(Vector3(-0.02, 0.09, z), Vector3(0.02, 0.09, z), 0.09, 0.09, black, 14)
		_s.finish("satin").tube(Vector3(-0.024, 0.09, z), Vector3(0.024, 0.09, z), 0.045, 0.045, Color(0.92, 0.92, 0.9), 10)
		_s.finish("matt")
	_s.box(Vector3(0, 0.115, -0.03), Vector3(0.115, 0.03, 0.46), c, Basis.IDENTITY, 0.01)
	_s.box(Vector3(0, 0.133, -0.03), Vector3(0.095, 0.006, 0.40), black)
	_s.finish("satin")
	_s.box(Vector3(0, 0.20, -0.33), Vector3(0.05, 0.02, 0.17), c, Basis(Vector3.RIGHT, 0.25), 0.006)
	_s.tube(Vector3(0, 0.12, 0.19), Vector3(0, 0.24, 0.31), 0.022, 0.022, c, 8)
	_s.tube(Vector3(0, 0.10, 0.36), Vector3(0, 0.42, 0.29), 0.024, 0.022, c, 8)
	_s.finish("metal").tube(Vector3(0, 0.42, 0.29), Vector3(0, 0.80, 0.21), 0.016, 0.016, steel, 8)
	_s.tube(Vector3(-0.16, 0.80, 0.21), Vector3(0.16, 0.80, 0.21), 0.013, 0.013, steel, 8)
	_s.finish("matt")
	for side in [-1.0, 1.0]:
		_s.tube(Vector3(side * 0.10, 0.80, 0.21), Vector3(side * 0.19, 0.80, 0.21), 0.019, 0.019, c.darkened(0.25), 8)
	_s.at = Transform3D.IDENTITY


func _rack(at: Vector3, w: float) -> void:
	_s.finish("metal")
	var steel := Color(0.62, 0.64, 0.66)
	_s.pipe([at + Vector3(-0.35, 0, 0), at + Vector3(-0.35, 0.55, 0), at + Vector3(w + 0.35, 0.55, 0), at + Vector3(w + 0.35, 0, 0)], 0.025, steel)
	_s.tube(at + Vector3(-0.35, 0.25, 0), at + Vector3(w + 0.35, 0.25, 0), 0.018, 0.018, steel, 6)


## Paper stars, flowers, suns and hearts stuck on the panes, the bigger the pane the more.
func _pictures(house: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_s.finish("matt")
	var k := 0
	for pane: AABB in Facades.panes(house):
		if pane.size.x < 0.4 or pane.size.y < 0.4:
			continue
		var n := 2 if pane.size.x > 0.9 else 1
		for i in n:
			var r := minf(0.25, pane.size.y * 0.26)
			var p := Vector3(pane.position.x + pane.size.x * (i + 0.5) / n, pane.position.y + pane.size.y * rng.randf_range(0.33, 0.67), pane.position.z - 0.015)
			var c: Color = PAINTS[(k * 2 + 1) % PAINTS.size()]
			var turn := Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3))
			var outline := PackedVector2Array()
			var steps := 40
			for j in steps:
				var a := TAU * j / steps
				var d := 1.0
				match k % 4:  # and 3: a heart
					0:  # a star
						d = 0.72 + 0.28 * (absf(fposmod(a / TAU * 5.0, 1.0) - 0.5) * 4.0 - 1.0)
					1:  # a flower
						d = 0.78 + 0.2 * absf(cos(a * 2.5))
					2:  # a sun
						d = 0.95 if j % 4 < 2 else 0.70
				if k % 4 == 3:
					outline.append(Vector2(pow(sin(a), 3.0) * 16.0, 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * r / 18.0)
				else:
					outline.append(Vector2(cos(a), sin(a)) * r * d)
			_s.plate(outline, 0.008, c, _here(p), turn)
			if k % 4 in [1, 2]:
				_s.tube(_here(p + Vector3(0, 0, -0.001)), _here(p + Vector3(0, 0, -0.008)), r * 0.36, r * 0.36, Color(1.0, 0.86, 0.30) if k % 4 == 1 else c.lightened(0.35), 16)
			k += 1


## From the world into here; the node is not in the tree yet.
func _here(p: Vector3) -> Vector3:
	return p - position
