class_name Fences
## Garden fences by the metre, along X with the street on -Z, foot at y = 0: the criss-cross
## Jägerzaun, a picket fence, and iron railings. Town stretches them a little to fit a lot.

const LENGTH := {"jaeger": 1.6, "latten": 1.6, "eisen": 1.6}
const WOOD := [Color(0.56, 0.40, 0.27), Color(0.50, 0.36, 0.25), Color(0.61, 0.45, 0.31), Color(0.53, 0.40, 0.30)]

static var _meshes := {}


## style: jaeger, latten, latten_weiss, eisen; with _post only the post that ends a run.
static func mesh(style: String) -> ArrayMesh:
	if not _meshes.has(style):
		_meshes[style] = _build(style)
	return _meshes[style]


static func length(style: String) -> float:
	return LENGTH[style.get_slice("_", 0)]


static func _build(style: String) -> ArrayMesh:
	var s := Shapes.new()
	var l := length(style)
	if style.ends_with("_post"):
		_post(s, style, 0.0)
		return s.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	if style == "jaeger":
		# half-round palings nailed crosswise over two rails, one layer behind the other
		var n := 8
		var step := l / n
		var tall := 0.86
		var run := step * 3.0
		for layer in 2:
			var z := -0.045 if layer == 0 else -0.012
			var lean := 1.0 if layer == 0 else -1.0
			for i in n:
				var x := -l * 0.5 + step * (i + 0.5)
				var a := Vector3(x - lean * run * 0.5, 0.07, z)
				var b := Vector3(x + lean * run * 0.5, 0.07 + tall, z)
				var c: Color = WOOD[(i * 3 + layer) % 4] * (0.94 + 0.12 * rng.randf())
				# each paling keeps inside its metre: what sticks out comes back in on the other side
				for shift in [-l, 0.0, l]:
					var ends := [a + Vector3(shift, 0, 0), b + Vector3(shift, 0, 0)]
					var t0 := clampf((-l * 0.5 - ends[0].x) / (ends[1].x - ends[0].x), 0.0, 1.0)
					var t1 := clampf((l * 0.5 - ends[0].x) / (ends[1].x - ends[0].x), 0.0, 1.0)
					if absf(t1 - t0) > 0.02:
						s.tube(ends[0].lerp(ends[1], minf(t0, t1)), ends[0].lerp(ends[1], maxf(t0, t1)), 0.021, 0.021, c, 6)
		for y in [0.27, 0.72]:
			s.tube(Vector3(-l * 0.5, y, 0.026), Vector3(l * 0.5, y, 0.026), 0.028, 0.028, WOOD[1], 6, false)
	elif style.begins_with("latten"):
		var white := style == "latten_weiss"
		s.finish("satin" if white else "matt")
		var n := 12
		var step := l / n
		for i in n:
			var x := -l * 0.5 + step * (i + 0.5)
			var c: Color = Color(0.95, 0.94, 0.90) if white else WOOD[(i * 5) % 4]
			c *= 0.95 + 0.07 * rng.randf()
			var w := 0.040
			var top := 0.95 + (0.0 if white else rng.randf_range(-0.012, 0.012))
			s.plate(PackedVector2Array([Vector2(x - w, 0.08), Vector2(x + w, 0.08), Vector2(x + w, top - 0.05),
				Vector2(x, top), Vector2(x - w, top - 0.05)]), 0.02, c, Vector3(0, 0, -0.03))
		var rail := Color(0.90, 0.89, 0.85) if white else WOOD[1]
		for y in [0.28, 0.74]:
			s.box(Vector3(0, y, 0.0), Vector3(l, 0.07, 0.035), rail)
	else:
		s.finish("satin")
		var iron := Color(0.15, 0.17, 0.17)
		var n := 13
		for i in n:
			var x := -l * 0.5 + l * (i + 0.5) / n
			s.tube(Vector3(x, 0.05, 0), Vector3(x, 0.96, 0), 0.009, 0.009, iron, 6, false)
			s.tube(Vector3(x, 0.96, 0), Vector3(x, 1.03, 0), 0.017, 0.001, iron, 6)
		for y in [0.14, 0.86]:
			s.box(Vector3(0, y, 0), Vector3(l, 0.03, 0.018), iron)
	_post(s, style, -l * 0.5)
	return s.commit()


static func _post(s: Shapes, style: String, x: float) -> void:
	if style.begins_with("jaeger"):
		s.finish("matt").tube(Vector3(x, -0.1, 0.075), Vector3(x, 0.98, 0.075), 0.045, 0.045, WOOD[3] * 0.92, 8)
		s.tube(Vector3(x, 0.98, 0.075), Vector3(x, 1.01, 0.075), 0.045, 0.012, WOOD[3] * 0.92, 8)
	elif style.begins_with("latten"):
		var white := style.begins_with("latten_weiss")
		s.finish("satin" if white else "matt")
		s.box(Vector3(x, 0.45, 0.055), Vector3(0.085, 1.06, 0.085), Color(0.88, 0.87, 0.83) if white else WOOD[1] * 0.97,
			Basis.IDENTITY, 0.008)
	else:
		s.finish("satin").box(Vector3(x, 0.5, 0), Vector3(0.05, 1.1, 0.05), Color(0.15, 0.17, 0.17))
		s.ball(Vector3(x, 1.09, 0), 0.04, Color(0.15, 0.17, 0.17), 6, 8)
