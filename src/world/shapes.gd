class_name Shapes
extends RefCounted
## Builds small models from bevelled boxes, tubes and turned profiles, coloured per corner, so one
## material draws them all. Colours are given as in a paint program (sRGB). commit() ends a mesh.

const SHINE := {"matt": 0.85, "satin": 0.5, "gloss": 0.22, "metal": 0.35}

static var _mats := {}

var _st := {}  ## finish -> SurfaceTool
var _finish := "matt"
var at := Transform3D.IDENTITY  ## where the next parts go


## The next parts are matt, satin, gloss or metal.
func finish(name: String) -> Shapes:
	_finish = name
	return self


func _tool() -> SurfaceTool:
	if not _st.has(_finish):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[_finish] = st
	return _st[_finish]


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_corner_quad([a, b, c, d], [n, n, n, n], col)


## A thin sheet with four corners (two may be the same), seen from the side n points to.
func sheet(corners: Array, n: Vector3, col: Color) -> Shapes:
	_quad(corners[0], corners[1], corners[2], corners[3], n, col)
	return self


## The corners in order round the edge, a normal each; it is drawn from the side the normals point to.
func _corner_quad(p: Array, n: Array, col: Color) -> void:
	var st := _tool()
	var out: Vector3 = n[0] + n[1] + n[2] + n[3]
	var clockwise: bool = (p[2] - p[0]).cross(p[1] - p[3]).dot(out) > 0.0
	var turn := at.basis.inverse().transposed()  # so a squashed ball takes the light like one
	for i in ([0, 1, 2, 0, 2, 3] if clockwise else [0, 2, 1, 0, 3, 2]):
		st.set_color(col)
		st.set_normal((turn * (n[i] as Vector3)).normalized())
		st.add_vertex(at * (p[i] as Vector3))


## A box with its edges cut off by `bevel`.
func box(centre: Vector3, size: Vector3, col: Color, turn := Basis.IDENTITY, bevel := 0.0) -> Shapes:
	var h := size * 0.5
	var keep := at
	at = at * Transform3D(turn, centre)
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var ext := [h.x, h.y, h.z]
	for i in 3:
		var n: Vector3 = axes[i]
		var u: Vector3 = axes[(i + 1) % 3]
		var v: Vector3 = axes[(i + 2) % 3]
		var eu: float = ext[(i + 1) % 3] - bevel
		var ev: float = ext[(i + 2) % 3] - bevel
		for s in [1.0, -1.0]:
			var o: Vector3 = n * (ext[i] * s)
			var q := [o - u * eu - v * ev, o - u * eu + v * ev, o + u * eu + v * ev, o + u * eu - v * ev]
			if s < 0.0:
				q.reverse()
			_quad(q[0], q[1], q[2], q[3], n * s, col)
		if bevel > 0.0:
			# the four edges that run along n
			for su in [1.0, -1.0]:
				for sv in [1.0, -1.0]:
					var a: Vector3 = u * ((eu + bevel) * su) + v * (ev * sv)
					var b: Vector3 = u * (eu * su) + v * ((ev + bevel) * sv)
					var l: Vector3 = n * (ext[i] - bevel)
					var q := [a - l, b - l, b + l, a + l]
					var nn := [u * su, v * sv, v * sv, u * su]
					if su * sv < 0.0:
						q.reverse()
						nn.reverse()
					_corner_quad(q, nn, col)
	if bevel > 0.0:
		for sx in [1.0, -1.0]:
			for sy in [1.0, -1.0]:
				for sz in [1.0, -1.0]:
					var a := Vector3(h.x * sx, (h.y - bevel) * sy, (h.z - bevel) * sz)
					var b := Vector3((h.x - bevel) * sx, h.y * sy, (h.z - bevel) * sz)
					var c := Vector3((h.x - bevel) * sx, (h.y - bevel) * sy, h.z * sz)
					_corner_quad([a, b, c, a], [Vector3.RIGHT * sx, Vector3.UP * sy, Vector3.BACK * sz, Vector3.RIGHT * sx], col)
	at = keep
	return self


## A round bar from a to b, tapering from ra to rb, closed at both ends.
func tube(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 10, caps := true) -> Shapes:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var o0 := x * cos(t0) + y * sin(t0)
		var o1 := x * cos(t1) + y * sin(t1)
		_corner_quad([a + o1 * ra, b + o1 * rb, b + o0 * rb, a + o0 * ra], [o1, o1, o0, o0], col)
		if caps:
			_corner_quad([a, a + o1 * ra, a + o0 * ra, a], [-d, -d, -d, -d], col)
			_corner_quad([b, b + o0 * rb, b + o1 * rb, b], [d, d, d, d], col)
	return self


## A bar bent through points.
func pipe(points: Array, r: float, col: Color, sides := 8) -> Shapes:
	for i in points.size() - 1:
		tube(points[i], points[i + 1], r, r, col, sides, i == 0 or i == points.size() - 2)
		if i > 0:
			ball(points[i], r, col, 5, sides)
	return self


func ball(centre: Vector3, r: float, col: Color, rings := 8, sides := 12, squash := Vector3.ONE) -> Shapes:
	var pts := []
	for i in rings + 1:
		var th := PI * i / rings
		pts.append(Vector2(sin(th) * r, -cos(th) * r))
	var keep := at
	at = at * Transform3D(Basis.from_scale(squash), centre)
	turned(pts, col, sides, true)
	at = keep
	return self


## A profile of (radius, height) points, bottom to top, turned round the Y axis.
func turned(profile: Array, col: Color, sides := 16, smooth := false) -> Shapes:
	var normals := []
	for i in profile.size():
		var a: Vector2 = profile[maxi(i - 1, 0)]
		var b: Vector2 = profile[mini(i + 1, profile.size() - 1)]
		normals.append(Vector2(b.y - a.y, a.x - b.x).normalized())
	for k in profile.size() - 1:
		var p: Vector2 = profile[k]
		var q: Vector2 = profile[k + 1]
		var flat := Vector2(q.y - p.y, p.x - q.x).normalized()
		var np: Vector2 = normals[k] if smooth else flat
		var nq: Vector2 = normals[k + 1] if smooth else flat
		for i in sides:
			var t0 := TAU * i / sides
			var t1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			_corner_quad([d0 * p.x + Vector3.UP * p.y, d0 * q.x + Vector3.UP * q.y, d1 * q.x + Vector3.UP * q.y,
				d1 * p.x + Vector3.UP * p.y], [d0 * np.x + Vector3.UP * np.y, d0 * nq.x + Vector3.UP * nq.y,
				d1 * nq.x + Vector3.UP * nq.y, d1 * np.x + Vector3.UP * np.y], col)
	return self


## A soft body through sections [centre, half size (x, up), colour], each an ellipse square to the way
## the body goes. The sections must not go sideways: X stays X.
func loft(sections: Array, sides := 12) -> Shapes:
	var grid := []
	for i in sections.size():
		var way: Vector3 = (sections[mini(i + 1, sections.size() - 1)][0] - sections[maxi(i - 1, 0)][0])
		way.x = 0.0
		var up := way.normalized().cross(Vector3.RIGHT)
		var row := []
		for k in sides:
			var a := TAU * k / sides
			row.append((sections[i][0] as Vector3) + Vector3.RIGHT * cos(a) * (sections[i][1].x as float) + up * sin(a) * (sections[i][1].y as float))
		grid.append(row)
	var normal := func(i: int, k: int) -> Vector3:
		var round_: Vector3 = grid[i][(k + 1) % sides] - grid[i][(k + sides - 1) % sides]
		var along: Vector3 = grid[mini(i + 1, grid.size() - 1)][k] - grid[maxi(i - 1, 0)][k]
		return round_.normalized().cross(along).normalized()
	var st := _tool()
	for i in grid.size() - 1:
		for k in sides:
			var j := (k + 1) % sides
			for v in [[i, k], [i + 1, k], [i + 1, j], [i, k], [i + 1, j], [i, j]]:
				st.set_color(sections[v[0]][2])
				st.set_normal((at.basis * (normal.call(v[0], v[1]) as Vector3)).normalized())
				st.add_vertex(at * (grid[v[0]][v[1]] as Vector3))
	return self


## A flat outline (x, y) as a board of the given thickness round z = 0, facing -Z and +Z.
func plate(outline: PackedVector2Array, thick: float, col: Color, centre := Vector3.ZERO, turn := Basis.IDENTITY) -> Shapes:
	var keep := at
	at = at * Transform3D(turn, centre)
	if not Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var idx := Geometry2D.triangulate_polygon(outline)
	var st := _tool()
	for side in [1.0, -1.0]:
		for i in range(0, idx.size(), 3):
			var tri := [outline[idx[i]], outline[idx[i + 1]], outline[idx[i + 2]]]
			var cw: bool = (tri[1] - tri[0]).cross(tri[2] - tri[0]) < 0.0
			if cw != (side > 0.0):
				tri.reverse()
			for p: Vector2 in tri:
				st.set_color(col)
				st.set_normal((at.basis * Vector3(0, 0, side)).normalized())
				st.add_vertex(at * Vector3(p.x, p.y, side * thick * 0.5))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var n := Vector3(a.y - b.y, b.x - a.x, 0).normalized()
		var z := Vector3(0, 0, thick * 0.5)
		var pa := Vector3(a.x, a.y, 0)
		var pb := Vector3(b.x, b.y, 0)
		_quad(pa - z, pb - z, pb + z, pa + z, n, col)
	at = keep
	return self


func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	for f in _st:
		var st: SurfaceTool = _st[f]
		st.index()
		st.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, material(f))
	return m


static func material(name: String) -> StandardMaterial3D:
	if not _mats.has(name):
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = SHINE[name]
		mat.metallic = 0.75 if name == "metal" else 0.0
		mat.metallic_specular = 0.5 if name != "matt" else 0.3
		_mats[name] = mat
	return _mats[name]
