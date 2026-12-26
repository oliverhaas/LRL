class_name Furniture
## Small street things built from Shapes, each with its foot at y = 0 and its front toward -Z.

static var _meshes := {}


static func mesh(name: String) -> Mesh:
	if not _meshes.has(name):
		var s := Shapes.new()
		match name:
			"kerb":
				_meshes[name] = _kerb()
				return _meshes[name]
			"tub":
				_tub(s)
			"number":  # enamel plate for a house number, +Z in front
				s.finish("gloss").box(Vector3(0, 0, 0.010), Vector3(0.30, 0.25, 0.014), Color(0.93, 0.94, 0.95), Basis.IDENTITY, 0.005)
				s.box(Vector3(0, 0, 0.012), Vector3(0.275, 0.225, 0.014), Color(0.05, 0.20, 0.50), Basis.IDENTITY, 0.004)
			"trellis":
				_trellis(s)
			"grate":
				_grate(s)
			"lamp":
				_lamp(s)
			"mast":
				_mast(s)
			"manhole":
				_manhole(s)
			"drain":
				_drain(s)
			"letterbox":
				_letterbox(s)
			"cabinet":
				_cabinet(s)
			"litfass":
				_litfass(s)
			"fountain":
				_fountain(s)
			"cafe_table":
				_cafe_table(s)
			"parasol_white", "parasol_pink":
				_parasol(s, Color(0.95, 0.90, 0.78) if name == "parasol_white" else Color(0.85, 0.22, 0.38))
			"trampoline":
				_trampoline(s)
			"bin_black", "bin_blue", "bin_brown", "bin_yellow":
				_bin(s, {"bin_black": Color(0.20, 0.21, 0.22), "bin_blue": Color(0.12, 0.33, 0.62),
					"bin_brown": Color(0.42, 0.27, 0.17), "bin_yellow": Color(0.96, 0.76, 0.10)}[name])
			_:
				if name.begins_with("gate_"):
					_gate(s, name.substr(5))
		_meshes[name] = s.commit()
	return _meshes[name]


## A metre of granite kerb, X along it, its top at y = 0 and its street edge rounded off.
static func _kerb() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.035
	var pts := [Vector2(-0.13, -0.206), Vector2(-0.13, -r)]
	var nrm := [Vector2(-1, 0), Vector2(-1, 0)]
	for i in range(1, 5):
		var a := PI / 2 * i / 4.0
		pts.append(Vector2(-0.13 + r * (1.0 - cos(a)), -r + r * sin(a)))
		nrm.append(Vector2(-cos(a), sin(a)))
	pts.append(Vector2(0.13, 0.0))
	nrm.append(Vector2(0, 1))
	for i in pts.size() - 1:
		var p: Array = []
		for q in [[i, -0.5], [i, 0.5], [i + 1, 0.5], [i, -0.5], [i + 1, 0.5], [i + 1, -0.5]]:
			var c: Vector2 = pts[q[0]]
			var n: Vector2 = nrm[q[0]]
			st.set_normal(Vector3(0, n.y, n.x))
			st.add_vertex(Vector3(q[1], c.y, c.x))
	st.index()
	return st.commit()


static func _tub(s: Shapes) -> void:
	var wood := Color(0.50, 0.34, 0.22)
	s.turned([Vector2(0.36, 0.0), Vector2(0.46, 0.22), Vector2(0.48, 0.46), Vector2(0.43, 0.46), Vector2(0.42, 0.40)], wood, 18)
	s.turned([Vector2(0.42, 0.41), Vector2(0.0, 0.43)], Color(0.20, 0.14, 0.10), 18)
	s.finish("metal")
	for y in [0.10, 0.36]:
		var r := lerpf(0.385, 0.475, y / 0.46) + 0.012 + (0.02 if y < 0.2 else 0.0)
		s.turned([Vector2(r, y - 0.02), Vector2(r + 0.006, y + 0.02)], Color(0.35, 0.34, 0.33), 18)


static func _grate(s: Shapes) -> void:
	var iron := Color(0.23, 0.22, 0.21)
	var soil := Color(0.24, 0.17, 0.12)
	s.box(Vector3(0, 0.004, 0), Vector3(1.7, 0.008, 1.7), soil)
	s.finish("metal")
	for side in [-1.0, 1.0]:
		s.box(Vector3(side * 0.85, 0.008, 0), Vector3(0.05, 0.02, 1.75), iron)
		s.box(Vector3(0, 0.008, side * 0.85), Vector3(1.75, 0.02, 0.05), iron)
	for i in 15:
		var x := -0.77 + i * 0.11
		var gap := sqrt(maxf(0.0, 0.42 * 0.42 - x * x))
		if gap <= 0.0:
			s.box(Vector3(x, 0.008, 0), Vector3(0.05, 0.014, 1.66), iron)
		else:
			for side in [-1.0, 1.0]:
				s.box(Vector3(x, 0.008, side * (0.83 + gap) * 0.5), Vector3(0.05, 0.014, 0.83 - gap), iron)


## The mushroom lamp of a residential street: a slim post and a round cap over a milky glass.
static func _lamp(s: Shapes) -> void:
	var grey := Color(0.40, 0.43, 0.43)
	s.finish("satin")
	s.turned([Vector2(0.075, 0.0), Vector2(0.075, 0.85), Vector2(0.045, 0.95), Vector2(0.036, 3.75), Vector2(0.06, 3.80),
		Vector2(0.06, 3.88), Vector2(0.10, 3.92)], grey, 14)
	s.box(Vector3(0, 0.55, -0.073), Vector3(0.07, 0.30, 0.012), grey * 0.85)
	s.finish("gloss").turned([Vector2(0.10, 3.92), Vector2(0.17, 3.97), Vector2(0.19, 4.10), Vector2(0.17, 4.16)], Color(0.97, 0.96, 0.90), 18, true)
	s.finish("satin").turned([Vector2(0.16, 4.14), Vector2(0.38, 4.13), Vector2(0.385, 4.16), Vector2(0.30, 4.23), Vector2(0.15, 4.28),
		Vector2(0.0, 4.295)], grey, 20)


## The taller mast beside the busier streets, its arm reaching over the road (-Z).
static func _mast(s: Shapes) -> void:
	var zinc := Color(0.62, 0.65, 0.66)
	s.finish("satin")
	s.turned([Vector2(0.09, 0.0), Vector2(0.09, 1.0), Vector2(0.065, 1.08), Vector2(0.045, 6.2)], zinc, 14)
	s.pipe([Vector3(0, 6.18, 0), Vector3(0, 6.42, -0.10), Vector3(0, 6.52, -0.32), Vector3(0, 6.56, -0.75)], 0.04, zinc)
	s.box(Vector3(0, 6.57, -1.12), Vector3(0.24, 0.08, 0.80), zinc * 0.9, Basis(Vector3.RIGHT, 0.06), 0.02)
	s.finish("gloss").box(Vector3(0, 6.52, -1.18), Vector3(0.18, 0.02, 0.56), Color(0.98, 0.97, 0.90), Basis(Vector3.RIGHT, 0.06))


static func _manhole(s: Shapes) -> void:
	var iron := Color(0.27, 0.26, 0.25)
	s.finish("metal").turned([Vector2(0.36, 0.0), Vector2(0.36, 0.006), Vector2(0.315, 0.006), Vector2(0.31, 0.001)], iron, 28)
	s.turned([Vector2(0.305, 0.0015), Vector2(0.0, 0.0015)], Color(0.40, 0.39, 0.38), 28)
	for i in 5:
		for k in 5:
			var p := Vector2(i - 2, k - 2) * 0.115
			if p.length() < 0.27:
				s.box(Vector3(p.x, 0.004, p.y), Vector3(0.07, 0.007, 0.07), iron * 0.95)


static func _drain(s: Shapes) -> void:
	var iron := Color(0.25, 0.24, 0.23)
	s.box(Vector3(0, 0.001, 0), Vector3(0.44, 0.002, 0.30), Color(0.04, 0.04, 0.04))
	s.finish("metal")
	for side in [-1.0, 1.0]:
		s.box(Vector3(side * 0.225, 0.004, 0), Vector3(0.03, 0.008, 0.33), iron)
		s.box(Vector3(0, 0.004, side * 0.15), Vector3(0.48, 0.008, 0.03), iron)
	for i in 8:
		s.box(Vector3(-0.175 + i * 0.05, 0.004, 0), Vector3(0.022, 0.007, 0.28), iron)


## A steel letterbox on a post, its flap to the street.
static func _letterbox(s: Shapes) -> void:
	var steel := Color(0.72, 0.74, 0.75)
	s.finish("metal").box(Vector3(0, 0.55, 0.02), Vector3(0.05, 1.1, 0.05), steel * 0.7)
	s.finish("satin").box(Vector3(0, 1.12, 0), Vector3(0.34, 0.32, 0.12), steel, Basis.IDENTITY, 0.01)
	s.box(Vector3(0, 1.21, -0.062), Vector3(0.26, 0.05, 0.01), steel * 0.72)
	s.box(Vector3(0, 1.08, -0.062), Vector3(0.12, 0.035, 0.008), Color(0.96, 0.96, 0.93))
	s.finish("gloss").box(Vector3(0, 0.93, -0.01), Vector3(0.30, 0.03, 0.10), steel * 0.6)


## A grey telephone cabinet with two doors.
static func _cabinet(s: Shapes) -> void:
	var grey := Color(0.66, 0.68, 0.66)
	s.box(Vector3(0, 0.06, 0), Vector3(1.26, 0.12, 0.36), Color(0.55, 0.54, 0.52))
	s.finish("satin").box(Vector3(0, 0.62, 0), Vector3(1.2, 1.02, 0.34), grey, Basis.IDENTITY, 0.012)
	s.box(Vector3(0, 1.16, 0), Vector3(1.26, 0.05, 0.40), grey * 0.93, Basis.IDENTITY, 0.015)
	s.box(Vector3(0, 0.62, -0.171), Vector3(0.012, 0.94, 0.004), grey * 0.6)
	for side in [-1.0, 1.0]:
		s.box(Vector3(side * 0.08, 0.66, -0.178), Vector3(0.03, 0.14, 0.016), grey * 0.5)
		for k in 5:
			s.box(Vector3(side * 0.32, 0.94 + k * 0.025, -0.172), Vector3(0.3, 0.010, 0.005), grey * 0.55)


## A wheelie bin: tapered body, lid with a grip, two wheels at the back.
static func _bin(s: Shapes, col: Color) -> void:
	var body := Color(0.24, 0.25, 0.26)
	s.finish("satin")
	var w0 := 0.20
	var w1 := 0.27
	var d0 := 0.19
	var d1 := 0.28
	var y0 := 0.05
	var y1 := 0.98
	var lo := [Vector3(-w0, y0, -d0), Vector3(w0, y0, -d0), Vector3(w0, y0, d0), Vector3(-w0, y0, d0)]
	var hi := [Vector3(-w1, y1, -d1), Vector3(w1, y1, -d1), Vector3(w1, y1, d1), Vector3(-w1, y1, d1)]
	for i in 4:
		var j := (i + 1) % 4
		var n: Vector3 = (hi[i] - lo[i]).cross(lo[j] - lo[i]).normalized()
		s._quad(lo[j], hi[j], hi[i], lo[i], n if n.dot(lo[i] + lo[j]) > 0.0 else -n, body)
	s.box(Vector3(0, 0.97, 0), Vector3(0.60, 0.05, 0.62), body, Basis.IDENTITY, 0.012)
	s.box(Vector3(0, 1.03, 0.0), Vector3(0.57, 0.08, 0.60), col, Basis(Vector3.RIGHT, 0.05), 0.03)
	s.box(Vector3(0, 1.02, -0.31), Vector3(0.40, 0.035, 0.05), col * 0.9, Basis.IDENTITY, 0.01)
	s.tube(Vector3(-0.24, 1.0, 0.34), Vector3(0.24, 1.0, 0.34), 0.018, 0.018, body, 8)
	for side in [-1.0, 1.0]:
		s.tube(Vector3(side * 0.20, 0.10, 0.22), Vector3(side * 0.27, 0.10, 0.22), 0.10, 0.10, Color(0.09, 0.09, 0.09), 14)


## An advertising column: posters all round, a green cap with a ball.
static func _litfass(s: Shapes) -> void:
	var stone := Color(0.60, 0.59, 0.56)
	s.turned([Vector2(0.66, 0.0), Vector2(0.66, 0.30), Vector2(0.60, 0.36), Vector2(0.58, 0.40)], stone, 28)
	s.turned([Vector2(0.58, 0.40), Vector2(0.58, 3.0)], Color(0.90, 0.88, 0.82), 28, true)
	var green := Color(0.16, 0.34, 0.28)
	s.finish("satin").turned([Vector2(0.58, 2.98), Vector2(0.68, 3.02), Vector2(0.70, 3.12), Vector2(0.62, 3.20), Vector2(0.42, 3.36),
		Vector2(0.18, 3.52), Vector2(0.05, 3.62)], green, 28)
	s.ball(Vector3(0, 3.68, 0), 0.08, Color(0.85, 0.68, 0.25))


## Water plays from a pillar with a bowl into a round basin (the water itself: Town._fountain).
static func _fountain(s: Shapes) -> void:
	var sand := Color(0.80, 0.70, 0.55)
	s.turned([Vector2(2.35, 0.0), Vector2(2.35, 0.14), Vector2(2.08, 0.14), Vector2(2.08, 0.50), Vector2(2.18, 0.54), Vector2(2.18, 0.64),
		Vector2(1.84, 0.64), Vector2(1.84, 0.10), Vector2(0.0, 0.10)], sand, 8)
	s.turned([Vector2(0.42, 0.10), Vector2(0.42, 0.55), Vector2(0.24, 0.66), Vector2(0.17, 0.95), Vector2(0.22, 1.35), Vector2(0.32, 1.45),
		Vector2(0.80, 1.58), Vector2(0.95, 1.72), Vector2(0.95, 1.78), Vector2(0.86, 1.78), Vector2(0.70, 1.68), Vector2(0.0, 1.62)], sand, 20)
	s.turned([Vector2(0.16, 1.62), Vector2(0.11, 1.80), Vector2(0.10, 2.10), Vector2(0.17, 2.20), Vector2(0.12, 2.30)], sand * 0.95, 12)
	s.ball(Vector3(0, 2.42, 0), 0.17, sand * 1.02, 10, 14)


## A round table with two chairs beside it, a tall ice on it.
static func _cafe_table(s: Shapes) -> void:
	var steel := Color(0.62, 0.64, 0.66)
	s.finish("metal").turned([Vector2(0.24, 0.0), Vector2(0.24, 0.02), Vector2(0.03, 0.05), Vector2(0.03, 0.70)], steel, 16)
	s.finish("satin").turned([Vector2(0.0, 0.70), Vector2(0.38, 0.70), Vector2(0.40, 0.72), Vector2(0.38, 0.74), Vector2(0.0, 0.74)], Color(0.93, 0.92, 0.88), 24)
	for side in [-1.0, 1.0]:
		s.at = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(side * 0.72, 0, 0))
		var red := Color(0.70, 0.12, 0.18)
		s.finish("metal")
		for x in [-0.18, 0.18]:
			s.tube(Vector3(x, 0, -0.18), Vector3(x, 0.45, -0.17), 0.012, 0.012, steel, 6)
			s.tube(Vector3(x, 0, 0.20), Vector3(x, 0.86, 0.24), 0.012, 0.012, steel, 6)
		s.finish("satin").box(Vector3(0, 0.46, 0.01), Vector3(0.40, 0.03, 0.40), red, Basis.IDENTITY, 0.01)
		for y in [0.66, 0.78]:
			s.box(Vector3(0, y, 0.235), Vector3(0.38, 0.07, 0.02), red, Basis(Vector3.RIGHT, 0.1), 0.006)
	s.at = Transform3D(Basis.IDENTITY, Vector3(0.14, 0.74, 0.12))
	s.turned([Vector2(0.05, 0.0), Vector2(0.012, 0.02), Vector2(0.012, 0.07), Vector2(0.065, 0.20)], Color(0.80, 0.90, 0.94), 12)
	s.ball(Vector3(0, 0.21, 0), 0.06, Color(0.94, 0.45, 0.56), 6, 10)
	s.ball(Vector3(0.02, 0.27, 0), 0.045, Color(0.98, 0.93, 0.80), 6, 10)
	s.at = Transform3D.IDENTITY


## Eight panels of cloth, every other one a shade lighter, with a hanging edge.
static func _parasol(s: Shapes, cloth: Color) -> void:
	s.finish("satin").tube(Vector3(0, 0.74, 0), Vector3(0, 2.42, 0), 0.02, 0.02, Color(0.88, 0.86, 0.80), 8)
	s.ball(Vector3(0, 2.44, 0), 0.04, Color(0.88, 0.86, 0.80), 6, 8)
	s.finish("matt")
	for i in 8:
		var a0 := TAU * i / 8.0
		var a1 := TAU * (i + 1) / 8.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var c := cloth if i % 2 else cloth.lightened(0.45)
		var top := Vector3(0, 2.40, 0)
		var mid := Vector3(0, 2.22, 0)
		var low := Vector3(0, 1.96, 0)
		var out := ((d0 + d1) * 0.5 + Vector3.UP * 1.4).normalized()
		for up in [1.0, -1.0]:
			s.sheet([top, mid + d0 * 0.62, mid + d1 * 0.62, top], out * up, c)
			s.sheet([mid + d0 * 0.62, low + d0 * 1.12, low + d1 * 1.12, mid + d1 * 0.62], out * up, c)
			s.sheet([low + d0 * 1.12, low + d0 * 1.12 - Vector3(0, 0.13, 0), low + d1 * 1.12 - Vector3(0, 0.13, 0), low + d1 * 1.12],
				(d0 + d1).normalized() * up, c)


static func _trampoline(s: Shapes) -> void:
	var blue := Color(0.15, 0.38, 0.72)
	var steel := Color(0.70, 0.72, 0.74)
	s.finish("satin").turned([Vector2(1.18, 0.62), Vector2(1.45, 0.60), Vector2(1.52, 0.64), Vector2(1.45, 0.68), Vector2(1.18, 0.65)], blue, 28)
	s.finish("matt").turned([Vector2(0.0, 0.64), Vector2(1.18, 0.64)], Color(0.07, 0.07, 0.08), 28)
	s.turned([Vector2(1.18, 0.63), Vector2(0.0, 0.63)], Color(0.07, 0.07, 0.08), 28)
	s.finish("metal")
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 1.48
		s.tube(p, p + Vector3(0, 0.6, 0), 0.02, 0.02, steel, 8)
		s.finish("satin").tube(p + Vector3(0, 0.6, 0), p + Vector3(0, 2.2, 0), 0.026, 0.026, blue * 1.1, 8)
		s.finish("metal")


## The garden gate for a fence style: a door a metre wide on two posts, its hinge on the left.
static func _gate(s: Shapes, style: String) -> void:
	var white := style == "latten_weiss"
	var wood: Color = Color(0.94, 0.93, 0.89) if white else Fences.WOOD[2]
	var iron := Color(0.15, 0.17, 0.17)
	if style in ["eisen", "mauer"]:
		s.finish("satin")
		for i in 9:
			var x := -0.44 + i * 0.11
			var top := 1.0 - 0.10 * (1.0 - absf(x) / 0.44)
			s.tube(Vector3(x, 0.08, 0), Vector3(x, top, 0), 0.009, 0.009, iron, 6, false)
		for y in [0.12, 0.55]:
			s.box(Vector3(0, y, 0), Vector3(0.96, 0.03, 0.02), iron)
		s.pipe([Vector3(-0.48, 1.0, 0), Vector3(-0.2, 0.925, 0), Vector3(0.2, 0.925, 0), Vector3(0.48, 1.0, 0)], 0.014, iron, 6)
	else:
		s.finish("satin" if white else "matt")
		for i in 7:
			var x := -0.42 + i * 0.14
			var top := 0.98 - 0.12 * (1.0 - pow(absf(x) / 0.42, 2.0))
			s.box(Vector3(x, (0.08 + top) * 0.5, -0.03), Vector3(0.085, top - 0.08, 0.02), wood * (0.95 + 0.02 * (i % 4)))
		for y in [0.26, 0.70]:
			s.box(Vector3(0, y, 0), Vector3(0.96, 0.08, 0.035), wood * 0.95)
		s.box(Vector3(0, 0.48, 0), Vector3(0.96, 0.07, 0.03), wood * 0.93, Basis(Vector3.BACK, 0.45))
	s.finish("metal").box(Vector3(0.40, 0.76, -0.055), Vector3(0.12, 0.025, 0.02), Color(0.25, 0.25, 0.26))
	for side in [-1.0, 1.0]:
		if style in ["eisen", "mauer"]:
			s.finish("matt").box(Vector3(side * 0.66, 0.60, 0.02), Vector3(0.30, 1.2, 0.30), Color(0.72, 0.68, 0.62), Basis.IDENTITY, 0.01)
			s.box(Vector3(side * 0.66, 1.23, 0.02), Vector3(0.38, 0.07, 0.38), Color(0.60, 0.58, 0.55), Basis.IDENTITY, 0.02)
		else:
			s.box(Vector3(side * 0.54, 0.52, 0.03), Vector3(0.10, 1.2, 0.10), wood * 0.92, Basis.IDENTITY, 0.01)
			s.box(Vector3(side * 0.54, 1.14, 0.03), Vector3(0.13, 0.04, 0.13), wood * 0.85, Basis.IDENTITY, 0.01)


## Laths for a climbing plant, 1.9 m wide and 2.45 m tall, +Z in front.
static func _trellis(s: Shapes) -> void:
	var lath := Color(0.47, 0.30, 0.17)
	s.finish("satin")
	for i in 6:
		s.box(Vector3(-0.90 + i * 0.36, 1.22, 0.0), Vector3(0.045, 2.45, 0.022), lath, Basis.IDENTITY, 0.005)
	for i in 6:
		s.box(Vector3(0, 0.32 + i * 0.40, 0.022), Vector3(1.94, 0.045, 0.022), lath, Basis.IDENTITY, 0.005)
	for x: float in [-0.54, 0.54]:
		for y: float in [0.72, 1.92]:
			s.box(Vector3(x, y, -0.09), Vector3(0.05, 0.05, 0.18), Color(0.45, 0.46, 0.48))
