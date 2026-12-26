class_name Shopfront
extends Node3D
## A small shop built onto the front of a house, from the sidewalk to the house wall: two shop windows
## with things to buy behind the glass, a door between them, the name on the board above, a striped
## awning, and on the roof a big golden pretzel (the bakery), an ice-cream cone (the ice-cream parlour)
## or a sweet in its wrapper (the candy shop).
## The node stands at the middle of the front on the ground; local +Z points out to the street.

const W := 6.8
const H := 3.5
const DEPTH := 2.7
const IRON := Color(0.13, 0.14, 0.15)
const GLASS_X := [0.78, 3.0]  ## a window reaches from here to here on both sides of the door
const GLASS_Y := [0.62, 2.45]

var title := "LADEN"
var stripe := Color(0.9, 0.3, 0.3)
var wall := Color(0.95, 0.9, 0.8)
var goods := "news"  ## "bread", "ice", "sweets" or "news"

var _t := 0.0
var _top: Node3D  ## what turns to and fro on the roof


func _ready() -> void:
	_front()
	_inside()
	_awning()
	var name_board := board(title, stripe.darkened(0.12), Color(1.0, 0.97, 0.88), W - 0.3, 0.72)
	name_board.position = Vector3(0, 3.02, 0.0)
	add_child(name_board)
	if goods == "bread":
		_pretzel()
	elif goods == "ice":
		_ice_cone()
	elif goods == "sweets":
		_sweet()


func _process(dt: float) -> void:
	_t += dt
	if _top:
		_top.rotation.y = sin(_t * 0.9) * 0.22


func _add(s: Shapes, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	parent.add_child(mi)
	return mi


func _front() -> void:
	var s := Shapes.new()
	var frame := stripe.darkened(0.45)
	var stone := Color(0.60, 0.57, 0.53)
	# walls, a stone plinth, the roof's edge
	for side in [-1.0, 1.0]:
		s.box(Vector3(side * (W * 0.5 - 0.1), H * 0.5, -DEPTH * 0.5), Vector3(0.2, H, DEPTH), wall, Basis.IDENTITY, 0.02)
		s.box(Vector3(side * (W * 0.5 - 0.17), H * 0.5, -0.1), Vector3(0.36, H, 0.26), wall, Basis.IDENTITY, 0.02)
		s.box(Vector3(side * (W * 0.5 - 0.16), 0.16, -0.09), Vector3(0.42, 0.32, 0.32), stone, Basis.IDENTITY, 0.02)
		s.box(Vector3(side * 1.88, 0.30, -0.12), Vector3(2.36, 0.60, 0.20), wall * 0.96, Basis.IDENTITY, 0.01)
		s.box(Vector3(side * 1.88, 0.09, -0.10), Vector3(2.36, 0.18, 0.22), stone)
	s.box(Vector3(0, 3.02, -0.14), Vector3(W - 0.1, 0.96, 0.18), wall)
	s.box(Vector3(0, H + 0.04, -DEPTH * 0.5 + 0.06), Vector3(W + 0.24, 0.12, DEPTH + 0.2), Color(0.93, 0.92, 0.88), Basis.IDENTITY, 0.03)
	s.box(Vector3(0, H + 0.115, -DEPTH * 0.5), Vector3(W - 0.1, 0.04, DEPTH - 0.1), Color(0.45, 0.45, 0.44))
	s.box(Vector3(0, 0.03, -DEPTH * 0.5), Vector3(W - 0.3, 0.06, DEPTH - 0.1), Color(0.62, 0.50, 0.38))
	s.box(Vector3(0, 0.045, 0.02), Vector3(1.5, 0.09, 0.36), stone * 1.12, Basis.IDENTITY, 0.015)
	# window frames, their middle bars, and the door
	s.finish("satin")
	for side in [-1.0, 1.0]:
		var x0: float = GLASS_X[0]
		var x1: float = GLASS_X[1]
		var y0: float = GLASS_Y[0]
		var y1: float = GLASS_Y[1]
		s.box(Vector3(side * (x0 + x1) * 0.5, y0 - 0.02, -0.07), Vector3(x1 - x0 + 0.16, 0.07, 0.24), frame, Basis.IDENTITY, 0.01)
		s.box(Vector3(side * (x0 + x1) * 0.5, y1 + 0.03, -0.1), Vector3(x1 - x0 + 0.1, 0.08, 0.14), frame, Basis.IDENTITY, 0.01)
		for x in [x0, x1]:
			s.box(Vector3(side * x, (y0 + y1) * 0.5, -0.1), Vector3(0.09, y1 - y0, 0.14), frame, Basis.IDENTITY, 0.01)
		s.box(Vector3(side * (x0 + x1) * 0.5, 2.02, -0.1), Vector3(x1 - x0, 0.05, 0.08), frame)
		s.box(Vector3(side * 0.66, 1.27, -0.1), Vector3(0.16, 2.44, 0.16), frame, Basis.IDENTITY, 0.01)
		s.box(Vector3(side * 0.52, 1.17, -0.16), Vector3(0.11, 2.16, 0.06), frame * 1.25, Basis.IDENTITY, 0.01)
	s.box(Vector3(0, 2.42, -0.1), Vector3(1.4, 0.13, 0.16), frame, Basis.IDENTITY, 0.01)
	s.box(Vector3(0, 2.20, -0.16), Vector3(1.1, 0.12, 0.06), frame * 1.25)
	s.box(Vector3(0, 0.28, -0.16), Vector3(1.0, 0.40, 0.05), frame * 1.25, Basis.IDENTITY, 0.01)
	s.finish("metal").tube(Vector3(0.40, 0.95, -0.08), Vector3(0.40, 1.50, -0.08), 0.018, 0.018, Color(0.85, 0.85, 0.86), 8)
	for y in [1.0, 1.45]:
		s.tube(Vector3(0.40, y, -0.08), Vector3(0.40, y, -0.15), 0.012, 0.012, Color(0.85, 0.85, 0.86), 6)
	# a lamp over the door
	_add(s)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.70, 0.76, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic_specular = 0.8
	var panes := [[Vector3(0, 1.31, -0.16), Vector2(0.94, 1.7)]]
	for side in [-1.0, 1.0]:
		panes.append([Vector3(side * 1.89, 1.535, -0.1), Vector2(2.2, 1.83)])
	for p in panes:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = p[1]
		mi.mesh = quad
		mi.material_override = glass
		mi.position = p[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var open_sign := board("OFFEN", Color(0.97, 0.95, 0.88), Color(0.12, 0.42, 0.22), 0.46, 0.17)
	open_sign.position = Vector3(0, 1.62, -0.13)
	open_sign.scale = Vector3(1, 1, 0.2)
	add_child(open_sign)


## The room behind the glass: a bright back wall with shelves, the counter, the shop windows' displays.
func _inside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(title)
	var s := Shapes.new()
	var oak := Color(0.66, 0.47, 0.29)
	s.box(Vector3(0, 1.75, -DEPTH + 0.1), Vector3(W - 0.4, 3.4, 0.1), Color(0.93, 0.86, 0.72))
	for y in [1.15, 1.62, 2.09]:
		s.box(Vector3(0, y, -DEPTH + 0.34), Vector3(W - 0.6, 0.04, 0.38), oak)
	s.box(Vector3(0.0, 0.52, -1.75), Vector3(4.6, 1.0, 0.5), oak * 0.85, Basis.IDENTITY, 0.02)
	s.box(Vector3(0.0, 1.05, -1.75), Vector3(4.8, 0.05, 0.62), Color(0.88, 0.86, 0.82), Basis.IDENTITY, 0.01)
	for side in [-1.0, 1.0]:  # the ledge in the window
		s.box(Vector3(side * 1.89, 0.56, -0.48), Vector3(2.2, 0.06, 0.66), oak)
	match goods:
		"bread":
			var crusts := [Color(0.62, 0.33, 0.12), Color(0.72, 0.43, 0.18), Color(0.50, 0.26, 0.11), Color(0.80, 0.55, 0.27)]
			for y in [1.17, 1.64, 2.11]:
				var x := -2.8
				while x < 2.8:
					var long := rng.randf() < 0.5
					var size := Vector3(rng.randf_range(0.18, 0.23), 0.11, 0.13) if long else Vector3.ONE * 0.14
					s.ball(Vector3(x, y + size.y * 0.8, -DEPTH + 0.36), 1.0, crusts[rng.randi() % 4], 6, 10, size)
					x += size.x * 2.0 + 0.05
			for side in [-1.0, 1.0]:  # baskets of rolls, and a cake
				for k in 2:
					var at := Vector3(side * (1.35 + k * 0.72), 0.59, -0.48)
					s.at = Transform3D(Basis.IDENTITY, at)
					s.turned([Vector2(0.22, 0.0), Vector2(0.30, 0.16), Vector2(0.27, 0.16), Vector2(0.0, 0.10)], Color(0.72, 0.53, 0.30), 14)
					for i in 11:
						var a := i * 2.4
						s.ball(Vector3(cos(a) * 0.055 * sqrt(i) * 1.1, 0.17 + 0.05 * (1.0 - i / 11.0), sin(a) * 0.055 * sqrt(i) * 1.1), 0.085,
							crusts[1] if (i + k) % 3 else crusts[3], 5, 9, Vector3(1, 0.75, 0.8))
				s.at = Transform3D(Basis.IDENTITY, Vector3(side * 2.68, 0.59, -0.46))
				s.turned([Vector2(0.20, 0.0), Vector2(0.03, 0.02), Vector2(0.03, 0.18), Vector2(0.24, 0.20), Vector2(0.24, 0.22), Vector2(0.0, 0.22)], Color(0.92, 0.92, 0.90), 18)
				s.turned([Vector2(0.20, 0.22), Vector2(0.20, 0.38), Vector2(0.0, 0.39)], Color(0.98, 0.93, 0.88) if side < 0 else Color(0.36, 0.20, 0.12), 18)
				for i in 8:
					s.ball(Vector3(cos(TAU * i / 8) * 0.15, 0.40, sin(TAU * i / 8) * 0.15), 0.028, Color(0.80, 0.08, 0.12), 5, 7)
				s.at = Transform3D.IDENTITY
		"ice":
			var kinds := [Color(0.97, 0.55, 0.65), Color(0.42, 0.24, 0.14), Color(0.99, 0.93, 0.74), Color(0.62, 0.84, 0.60), Color(0.98, 0.78, 0.30), Color(0.55, 0.40, 0.72), Color(0.96, 0.96, 0.94)]
			for side in [-1.0, 1.0]:
				for k in 5:
					var at := Vector3(side * (1.02 + k * 0.44), 0.62, -0.46)
					s.box(at + Vector3(0, 0.05, 0), Vector3(0.40, 0.12, 0.56), Color(0.80, 0.82, 0.84), Basis(Vector3.RIGHT, 0.25), 0.01)
					var c: Color = kinds[(k + (3 if side > 0 else 0)) % 7]
					for i in 5:
						s.ball(at + Vector3(rng.randf_range(-0.07, 0.07), 0.12, -0.17 + i * 0.085), 0.12, c, 6, 9, Vector3(1.1, 0.8, 0.9))
			for y in [1.17, 1.64, 2.11]:
				for i in 13:  # sundae glasses and syrup bottles
					var at := Vector3(-2.75 + i * 0.46, y, -DEPTH + 0.36)
					s.at = Transform3D(Basis.IDENTITY, at)
					if (i + int(y * 3.0)) % 3:
						s.turned([Vector2(0.06, 0.0), Vector2(0.015, 0.03), Vector2(0.015, 0.09), Vector2(0.09, 0.24)], Color(0.82, 0.90, 0.93), 10)
						s.ball(Vector3(0, 0.25, 0), 0.085, kinds[i % 7], 6, 9)
					else:
						s.turned([Vector2(0.05, 0.0), Vector2(0.05, 0.18), Vector2(0.018, 0.24), Vector2(0.018, 0.31), Vector2(0.0, 0.31)], kinds[(i * 3) % 7] * 0.8, 10)
				s.at = Transform3D.IDENTITY
		"sweets":
			var sugar := [Color(0.90, 0.16, 0.30), Color(0.98, 0.74, 0.14), Color(0.30, 0.66, 0.26), Color(0.16, 0.48, 0.82), Color(0.95, 0.45, 0.12), Color(0.94, 0.52, 0.68), Color(0.52, 0.26, 0.60)]
			for y in [1.17, 1.64, 2.11]:
				for i in 15:  # big jars, each full of one kind
					var c: Color = sugar[(i + int(y * 9.0)) % 7]
					s.at = Transform3D(Basis.IDENTITY, Vector3(-2.75 + i * 0.393, y, -DEPTH + 0.36))
					s.turned([Vector2(0.14, 0.0), Vector2(0.15, 0.04), Vector2(0.15, 0.22), Vector2(0.10, 0.27), Vector2(0.0, 0.27)], c, 12)
					s.turned([Vector2(0.11, 0.27), Vector2(0.11, 0.32), Vector2(0.0, 0.33)], Color(0.80, 0.62, 0.30), 12)
			for side in [-1.0, 1.0]:
				for k in 3:  # heaps of sweets in bowls
					s.at = Transform3D(Basis.IDENTITY, Vector3(side * (1.12 + k * 0.76), 0.59, -0.46))
					s.turned([Vector2(0.12, 0.0), Vector2(0.10, 0.05), Vector2(0.28, 0.20), Vector2(0.26, 0.20), Vector2(0.0, 0.12)], Color(0.94, 0.93, 0.90), 16)
					for i in 26:
						var a := i * 2.4
						var r := 0.045 * sqrt(i)
						s.ball(Vector3(cos(a) * r, 0.30 - r * 0.42, sin(a) * r), 0.052, sugar[(i * (k + 2)) % 7], 5, 7)
				for k in 4:  # lollipops on a stand between them
					s.at = Transform3D(Basis.IDENTITY, Vector3(side * (1.48 + (k % 2) * 0.76), 0.59, -0.56 + (k / 2) * 0.22))
					var high := 0.52 + 0.22 * ((k + 1) / 2 % 2)
					s.tube(Vector3.ZERO, Vector3(0, high, 0), 0.010, 0.010, Color(0.95, 0.95, 0.92), 6)
					s.tube(Vector3(0, high + 0.08, -0.018), Vector3(0, high + 0.08, 0.018), 0.10, 0.10, sugar[(k * 2 + (1 if side > 0 else 0)) % 7], 16)
			s.at = Transform3D.IDENTITY
		_:
			var covers := [Color(0.85, 0.16, 0.14), Color(0.10, 0.36, 0.70), Color(0.97, 0.76, 0.12), Color(0.18, 0.55, 0.30), Color(0.93, 0.92, 0.88), Color(0.90, 0.45, 0.60), Color(0.25, 0.25, 0.30)]
			for side in [-1.0, 1.0]:
				for row in 3:  # magazines, leaning back in rows
					for k in 8:
						var c: Color = covers[rng.randi() % 7]
						var at := Vector3(side * (0.98 + k * 0.26), 0.74 + row * 0.30, -0.36 - row * 0.15)
						var lean := Basis(Vector3.RIGHT, -0.28)
						s.box(at, Vector3(0.21, 0.28, 0.015), c, lean)
						s.box(at + lean * Vector3(0, 0.09, 0.010), Vector3(0.17, 0.05, 0.004), Color(0.98, 0.98, 0.95) if c.get_luminance() < 0.6 else Color(0.75, 0.1, 0.1), lean)
						s.box(at + lean * Vector3(rng.randf_range(-0.03, 0.03), -0.05, 0.010), Vector3(0.10, 0.12, 0.004), covers[rng.randi() % 7].lightened(0.3), lean)
			for y in [1.17, 1.64, 2.11]:
				for i in 25:  # bottles, tins and sweets
					var at := Vector3(-2.8 + i * 0.235, y, -DEPTH + 0.36)
					s.at = Transform3D(Basis.IDENTITY, at)
					var c: Color = covers[(i / 3 + int(y * 7.0)) % 7]
					if (i / 5) % 2:
						s.turned([Vector2(0.05, 0.0), Vector2(0.05, 0.17), Vector2(0.018, 0.24), Vector2(0.018, 0.30), Vector2(0.0, 0.30)], c, 9)
					else:
						s.turned([Vector2(0.085, 0.0), Vector2(0.085, 0.19), Vector2(0.0, 0.19)], c, 10)
						s.turned([Vector2(0.07, 0.19), Vector2(0.07, 0.24), Vector2(0.0, 0.24)], Color(0.94, 0.94, 0.92), 10)
				s.at = Transform3D.IDENTITY
	_add(s).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.6, -1.0)
	light.omni_range = 4.2
	light.light_energy = 1.7
	light.light_color = Color(1.0, 0.86, 0.66)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 10.0
	add_child(light)


## Striped cloth on a frame that folds out of the wall, with a scalloped edge.
func _awning() -> void:
	var s := Shapes.new()
	var white := Color(0.97, 0.95, 0.90)
	var n := 17
	var w := (W - 0.2) / n
	var from := Vector3(0, 2.62, 0.02)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(24))
	var long := 1.35
	for i in n:
		var c := stripe if i % 2 == 0 else white
		var x := (i - (n - 1) * 0.5) * w
		s.box(from + Vector3(x, 0, 0) + tilt * Vector3(0, 0, long * 0.5), Vector3(w + 0.001, 0.02, long), c, tilt)
		var edge := from + Vector3(x, 0, 0) + tilt * Vector3(0, 0, long)
		var flap := PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
		for k in 7:
			var a := PI * k / 6.0
			flap.append(Vector2(cos(a) * w * 0.5, -0.12 - sin(a) * 0.08))
		s.plate(flap, 0.012, c, edge)
	s.finish("metal")
	var rim := from + tilt * Vector3(0, -0.03, long - 0.02)
	s.tube(rim + Vector3(-W * 0.5 + 0.1, 0, 0), rim + Vector3(W * 0.5 - 0.1, 0, 0), 0.02, 0.02, Color(0.8, 0.8, 0.8), 8)
	for side in [-1.0, 1.0]:
		var x: float = side * (W * 0.5 - 0.35)
		s.tube(Vector3(x, 2.05, 0.02), rim + Vector3(x, 0, 0), 0.014, 0.014, Color(0.8, 0.8, 0.8), 6)
	_add(s)


## A flat sign board with big letters on it, facing +Z, or on both sides.
static func board(text: String, bg: Color, ink: Color, width: float, height: float, both := false) -> Node3D:
	var root := Node3D.new()
	var plate := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, 0.12)
	plate.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = bg
	plate.material_override = mat
	root.add_child(plate)
	var label := Label3D.new()
	label.text = text
	label.font = preload("res://src/ui/fonts.gd").bold()
	label.font_size = 120
	label.pixel_size = minf(height * 0.0055, width / (text.length() * 70.0))
	label.modulate = ink
	label.outline_size = 0
	label.position = Vector3(0, 0, 0.07)
	label.double_sided = false
	root.add_child(label)
	if both:
		var back := label.duplicate() as Label3D
		back.position.z = -0.07
		back.rotation.y = PI
		root.add_child(back)
	return root


## The bakers' old sign: a golden pretzel as big as a child.
func _pretzel() -> void:
	_top = Node3D.new()
	_top.position = Vector3(0, H + 0.1, -0.35)
	add_child(_top)
	var s := Shapes.new().finish("satin")
	for x in [-0.4, 0.4]:
		s.tube(Vector3(x, 0, 0), Vector3(x, 0.45, 0), 0.03, 0.03, IRON, 8)
	var crust := Color(0.62, 0.31, 0.08)
	# one half of the rope: from the belly up the side, over the top, round the other half twice and
	# down onto the belly
	var way := [Vector4(-0.45, -0.55, 0.0, 0.15), Vector4(0.0, -0.64, 0.0, 0.16), Vector4(0.45, -0.54, 0.0, 0.15), Vector4(0.78, -0.16, 0.0, 0.125),
		Vector4(0.74, 0.30, 0.0, 0.105), Vector4(0.40, 0.50, 0.0, 0.095), Vector4(0.12, 0.30, 0.05, 0.088), Vector4(-0.08, 0.08, 0.07, 0.085),
		Vector4(0.02, -0.12, -0.06, 0.082), Vector4(0.24, -0.32, 0.06, 0.078), Vector4(0.40, -0.50, 0.16, 0.070), Vector4(0.44, -0.62, 0.16, 0.05)]
	var middle := Vector3(0, 1.05, 0)
	for side in [1.0, -1.0]:
		var last := Vector4()
		for i in range(1, way.size() - 1):
			for k in 6:
				var a: Vector4 = way[i - 1]
				var b: Vector4 = way[i]
				var c: Vector4 = way[i + 1]
				var d: Vector4 = way[mini(i + 2, way.size() - 1)]
				var q := b.cubic_interpolate(c, a, d, k / 6.0)
				q.x *= side
				if side < 0.0 and i > 5:
					q.z = -q.z if i < 9 else q.z
				if i > 1 or k > 0:
					s.tube(middle + Vector3(last.x, last.y, last.z), middle + Vector3(q.x, q.y, q.z), last.w, q.w, crust, 12, false)
					s.ball(middle + Vector3(q.x, q.y, q.z), q.w, crust, 6, 12)
				last = q
	# the belly has burst open, pale inside, and carries coarse salt
	for i in 9:
		var t := (i - 4) / 4.0
		s.ball(middle + Vector3(t * 0.36, -0.64 + 0.045 * t * t, 0.10), 0.075, Color(0.93, 0.80, 0.55), 6, 10, Vector3(1.0, 0.75 - 0.5 * absf(t), 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 40:
		var x := rng.randf_range(-0.62, 0.62)
		var y := -0.62 + 0.33 * x * x + rng.randf_range(0.03, 0.11)
		s.box(middle + Vector3(x, y, 0.115 - (y + 0.62 - 0.33 * x * x) * 0.5), Vector3.ONE * 0.026, Color(0.98, 0.97, 0.94), Basis(Vector3(1, 1, 0).normalized(), i))
	_add(s, _top)
	_top.scale = Vector3.ONE * 1.25


## A waffle cone taller than a child with three scoops on it: strawberry, chocolate, vanilla.
func _ice_cone() -> void:
	_top = Node3D.new()
	_top.position = Vector3(0, H + 0.1, -0.45)
	add_child(_top)
	var s := Shapes.new()
	var dough := Color(0.86, 0.60, 0.28)
	s.finish("satin").turned([Vector2(0.03, 0.02), Vector2(0.52, 1.45), Vector2(0.56, 1.45), Vector2(0.58, 1.56), Vector2(0.50, 1.56), Vector2(0.0, 1.50)], dough, 26)
	# the waffle's ribs wind up both ways
	for way in [1.0, -1.0]:
		for i in 9:
			var last := Vector3.INF
			for k in 13:
				var t := k / 12.0
				var a: float = TAU * i / 9.0 + way * t * 1.5
				var r := lerpf(0.035, 0.525, t)
				var p := Vector3(cos(a) * r, lerpf(0.03, 1.45, t), sin(a) * r)
				if last != Vector3.INF:
					s.tube(last, p, 0.012, 0.014, dough * 0.72, 5, false)
				last = p
	s.finish("matt")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for scoop in [[Color(0.94, 0.42, 0.55), Vector3(-0.25, 1.78, 0.06)], [Color(0.36, 0.19, 0.10), Vector3(0.27, 1.76, 0.0)], [Color(0.98, 0.89, 0.62), Vector3(0.0, 2.16, 0.0)]]:
		s.ball(scoop[1], 0.38, scoop[0], 14, 22)
		for k in 15:  # the ragged foot a scoop leaves
			var a := TAU * k / 15.0
			s.ball((scoop[1] as Vector3) + Vector3(cos(a) * 0.34, -0.19 + rng.randf_range(-0.03, 0.03), sin(a) * 0.34), rng.randf_range(0.07, 0.11), scoop[0], 6, 9)
	s.finish("satin").box(Vector3(0.22, 2.55, -0.08), Vector3(0.22, 0.52, 0.03), dough, Basis(Vector3.BACK, -0.35))
	s.tube(Vector3(0, 0, 0), Vector3(0, 0.3, 0), 0.10, 0.10, IRON, 12)
	_add(s, _top)


## A boiled sweet as big as a dog in pink and white paper, twisted shut at both ends.
func _sweet() -> void:
	_top = Node3D.new()
	_top.position = Vector3(0, H + 0.1, -0.40)
	add_child(_top)
	var s := Shapes.new().finish("satin")
	for x in [-0.35, 0.35]:
		s.tube(Vector3(x, 0, 0), Vector3(x, 0.55, 0), 0.03, 0.03, IRON, 8)
	var white := Color(0.97, 0.94, 0.90)
	var tilt := Basis(Vector3.BACK, 0.16)
	var middle := Vector3(0, 0.98, 0)
	# stripes run round the body like longitudes round a globe lying on its side
	var n := 10
	var rings := 10
	for i in n:
		var c := stripe if i % 2 == 0 else white
		for k in rings:
			var q := []
			for uv in [[k, i], [k + 1, i], [k + 1, i + 1], [k, i + 1]]:
				var lat: float = PI * uv[0] / rings - PI / 2
				var lon: float = TAU * (uv[1] + 0.55 * sin(lat)) / n
				q.append(middle + tilt * Vector3(sin(lat) * 0.74, cos(lat) * cos(lon) * 0.52, cos(lat) * sin(lon) * 0.52))
			s.sheet(q, ((q[0] + q[1] + q[2] + q[3]) * 0.25 - middle).normalized(), c)
	for side in [-1.0, 1.0]:  # the twisted ends open like fans
		s.tube(middle + tilt * Vector3(side * 0.66, 0, 0), middle + tilt * Vector3(side * 0.80, 0, 0), 0.13, 0.10, stripe, 12)
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			var d0 := 0.05 if i % 2 == 0 else -0.05
			var c := stripe if i % 4 < 2 else white
			var q := [Vector3(0.78, cos(a0) * 0.09, sin(a0) * 0.09), Vector3(1.22 + d0, cos(a0) * 0.40, sin(a0) * 0.40),
				Vector3(1.22 - d0, cos(a1) * 0.40, sin(a1) * 0.40), Vector3(0.78, cos(a1) * 0.09, sin(a1) * 0.09)]
			for j in 4:
				q[j] = middle + tilt * (q[j] * Vector3(side, 1, 1))
			var out := tilt * Vector3(-side * 0.6, cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)).normalized()
			s.sheet(q, out, c)
			s.sheet(q, -out, c)
	_add(s, _top)
