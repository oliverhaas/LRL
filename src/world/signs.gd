class_name Signs
extends RefCounted
## German road signs drawn as SVG, and posts to put them on: the zebra crossing sign (Zeichen 350),
## "Achtung Kinder" (Zeichen 136), the Radweg sign (Zeichen 237), the Spielstraße and its end
## (Zeichen 325.1 and 325.2), the bicycle painted on the Radweg, the little man of the pedestrian
## light, street name plates, and the posters on the advertising columns.

const BLUE := "#0f56ad"
const RED := "#c8161d"
const PX := 384.0  ## the longer side of every picture

## People as thick strokes in a 100 x 150 box: walking, and standing.
const WALKER := """<g stroke="{c}" fill="none" stroke-linecap="round" stroke-linejoin="round">
<circle cx="55" cy="17" r="13" fill="{c}" stroke="none"/><path d="M53 46 L48 84" stroke-width="25"/>
<path d="M56 43 L74 62 L88 70" stroke-width="9"/><path d="M47 43 L30 62 L24 80" stroke-width="9"/>
<path d="M52 88 L66 112 L72 142 L82 142" stroke-width="12"/><path d="M45 88 L38 114 L16 138 L22 144" stroke-width="12"/></g>"""
const STANDER := """<g stroke="{c}" fill="none" stroke-linecap="round" stroke-linejoin="round">
<circle cx="50" cy="17" r="13" fill="{c}" stroke="none"/><path d="M50 47 L50 82" stroke-width="29"/>
<path d="M36 43 L29 66 L30 86" stroke-width="9"/><path d="M64 43 L71 66 L70 86" stroke-width="9"/>
<path d="M42 88 L41 143" stroke-width="13"/><path d="M58 88 L59 143" stroke-width="13"/></g>"""
const BICYCLE := """<g stroke="{c}" fill="none" stroke-width="6" stroke-linecap="round" stroke-linejoin="round">
<circle cx="32" cy="72" r="25"/><circle cx="118" cy="72" r="25"/><path d="M32 72 L54 34 L99 34 L70 72 Z M54 34 L70 72 M50 24 L54 34"/>
<path d="M118 72 L97 22 L108 16"/><path d="M40 23 L60 23" stroke-width="8"/></g>"""


static func _draw(w: float, h: float, body: String) -> ImageTexture:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s">%s</svg>' % [w, h, body], PX / maxf(w, h))
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _at(part: String, x: float, y: float, k: float, colour: String) -> String:
	return '<g transform="translate(%s %s) scale(%s)">%s</g>' % [x, y, k, part.replace("{c}", colour)]


## The little man of a pedestrian light, white on clear: standing still, or walking.
static func figure(walking: bool) -> ImageTexture:
	return _draw(100, 150, _at(WALKER if walking else STANDER, 0, 0, 1.0, "#ffffff"))


## Zeichen 350: a blue square with a white triangle, someone walking over a zebra crossing on it.
static func zebra() -> ImageTexture:
	var stripes := ""
	for i in 5:
		stripes += '<path d="M%d 158 l11 0 l-7 13 l-13 0 Z" fill="#111"/>' % (56 + i * 19)
	return _draw(200, 200, '<rect x="1" y="1" width="198" height="198" rx="14" fill="#fff"/><rect x="6" y="6" width="188" height="188" rx="10" fill="%s"/><path d="M100 22 L182 178 L18 178 Z" fill="#fff"/>' % BLUE
		+ stripes + _at(WALKER, 66, 62, 0.64, "#111"))


## Zeichen 136: a red-edged triangle with two children running.
static func children() -> ImageTexture:
	return _draw(200, 178, '<path d="M100 14 L188 166 L12 166 Z" fill="%s" stroke="%s" stroke-width="20" stroke-linejoin="round"/><path d="M100 40 L166 154 L34 154 Z" fill="#fff" stroke="#fff" stroke-width="4" stroke-linejoin="round"/>' % [RED, RED]
		+ _at(WALKER, 58, 74, 0.52, "#111") + _at(WALKER, 98, 92, 0.41, "#111"))


## Zeichen 237: a blue disc with a white bicycle.
static func bike() -> ImageTexture:
	return _draw(200, 200, '<circle cx="100" cy="100" r="99" fill="#fff"/><circle cx="100" cy="100" r="94" fill="%s"/>' % BLUE
		+ _at(BICYCLE, 25, 44, 1.0, "#ffffff"))


## Zeichen 325.1, the Spielstraße: a blue rectangle with a house, a car, a grown-up and a child
## with a ball, all in white. Zeichen 325.2 (end) has a red bar across it.
static func play_street(end: bool) -> ImageTexture:
	var s := '<rect x="1" y="1" width="298" height="198" rx="14" fill="#fff"/><rect x="6" y="6" width="288" height="188" rx="10" fill="%s"/>' % BLUE
	s += '<path d="M184 78 L232 34 L280 78 L270 78 L270 128 L194 128 L194 78 Z" fill="#fff"/><path d="M238 92 h18 v18 h-18 Z M208 92 h18 v18 h-18 Z" fill="%s"/>' % BLUE
	s += '<path d="M150 170 L150 152 L168 148 L180 134 L222 134 L236 148 L256 152 L256 170 Z" fill="#fff" stroke="%s" stroke-width="4"/>' % BLUE
	s += '<path d="M176 148 L185 139 L199 139 L199 148 Z M205 139 L219 139 L227 148 L205 148 Z" fill="%s"/>' % BLUE
	for x in [176, 232]:
		s += '<circle cx="%d" cy="171" r="11" fill="#fff" stroke="%s" stroke-width="4"/>' % [x, BLUE]
	s += _at(WALKER, 22, 34, 0.95, "#ffffff") + _at(WALKER, 88, 92, 0.58, "#ffffff")
	s += '<circle cx="136" cy="168" r="10" fill="#fff"/>'
	if end:
		s += '<path d="M16 16 L284 184" stroke="%s" stroke-width="20" stroke-linecap="round"/>' % RED
	return _draw(300, 200, s)


## The bicycle painted on the Radweg, white on clear.
static func bike_mark() -> ImageTexture:
	return _draw(160, 100, _at(BICYCLE, 5, 2, 1.0, "#ffffff"))


## The two street names at a corner on one post, white on blue, each plate along its street.
static func street_names(along_x: String, along_z: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var body := MeshInstance3D.new()
	var s := Shapes.new().finish("satin")
	s.tube(Vector3.ZERO, Vector3(0, 2.95, 0), 0.03, 0.03, Color(0.58, 0.60, 0.61), 10)
	s.ball(Vector3(0, 2.96, 0), 0.036, Color(0.50, 0.52, 0.53), 5, 10)
	var font: Font = preload("res://src/ui/fonts.gd").bold()
	for i in 2:
		var text: String = [along_x, along_z][i]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.0021 + 0.14
		var turn := Basis(Vector3.UP, PI / 2 * i)
		var y: float = 2.78 - i * 0.23
		s.at = Transform3D(turn, Vector3(0, y, 0))
		s.box(Vector3(w * 0.5 + 0.02, 0, 0), Vector3(w + 0.02, 0.20, 0.018), Color(0.93, 0.94, 0.95), Basis.IDENTITY, 0.004)
		s.box(Vector3(w * 0.5 + 0.02, 0, 0), Vector3(w, 0.18, 0.022), Color(0.05, 0.22, 0.52))
		for side in [1.0, -1.0]:
			var label := Label3D.new()
			label.text = text
			label.font = font
			label.font_size = 64
			label.pixel_size = 0.0021
			label.outline_size = 0
			label.shaded = true
			label.double_sided = false
			label.modulate = Color(0.97, 0.97, 0.97)
			label.transform = Transform3D(turn * Basis(Vector3.UP, 0.0 if side > 0 else PI), turn * Vector3(w * 0.5 + 0.02, 0, 0.013 * side) + Vector3(0, y, 0))
			root.add_child(label)
	body.mesh = s.commit()
	root.add_child(body)
	return root


## Posters round an advertising column of radius r standing at pos.
static func posters(pos: Vector3, r: float, seed: int) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = seed
	var a := 0.0
	for i in 5:
		var w := TAU / 5.0 - 0.06
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 7:
			var t0 := a + w * k / 7.0
			var t1 := a + w * (k + 1) / 7.0
			for q in [[t0, 0], [t0, 1], [t1, 1], [t0, 0], [t1, 1], [t1, 0]]:
				var d := Vector3(cos(q[0]), 0, sin(q[0]))
				st.set_normal(d)
				st.set_uv(Vector2(1.0 - (q[0] - a) / w, 1.0 - q[1]))
				st.add_vertex(d * r + Vector3(0, 1.05 + 1.05 * q[1] * 1.0 + 0.3 * (i % 2), 0))
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _poster(i)
		mat.roughness = 0.7
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		root.add_child(mi)
		a += TAU / 5.0
	return root


static func _poster(i: int) -> ImageTexture:
	var art := ""
	match i:
		0:  # the circus
			art = '<rect width="140" height="200" fill="#f6c445"/>'
			for k in 12:
				art += '<path d="M70 96 L%f %f L%f %f Z" fill="#e8872e"/>' % [70 + 190 * cos(k * TAU / 12), 96 + 190 * sin(k * TAU / 12), 70 + 190 * cos((k + 0.5) * TAU / 12), 96 + 190 * sin((k + 0.5) * TAU / 12)]
			art += '<path d="M70 50 L118 100 L22 100 Z" fill="#c8232c"/><path d="M70 50 L86 100 L54 100 Z" fill="#fff3dc"/><rect x="28" y="100" width="84" height="56" fill="#c8232c"/><path d="M42 100 h14 v56 h-14 Z M84 100 h14 v56 h-14 Z" fill="#fff3dc"/><path d="M70 104 L84 156 L56 156 Z" fill="#4a1a22"/><path d="M70 50 V32 L88 38 L70 44" fill="#2d6cc0" stroke="#2d2a2a" stroke-width="2"/><rect x="10" y="168" width="120" height="20" rx="6" fill="#4a1a22"/>'
		1:  # a concert by the lake at night
			art = '<rect width="140" height="200" fill="#1e2f5c"/><circle cx="96" cy="48" r="24" fill="#f8e7a6"/><circle cx="106" cy="42" r="21" fill="#1e2f5c"/><path d="M0 130 Q35 118 70 130 T140 130 V200 H0 Z" fill="#35589a"/><path d="M0 152 Q35 140 70 152 T140 152 V200 H0 Z" fill="#5583c4"/><g fill="#ffffff"><ellipse cx="44" cy="112" rx="13" ry="10" transform="rotate(-20 44 112)"/><ellipse cx="86" cy="102" rx="13" ry="10" transform="rotate(-20 86 102)"/><path d="M52 110 V54 L98 44 V100 H92 V60 L58 67 V110 Z"/></g>'
		2:  # the zoo
			art = '<rect width="140" height="200" fill="#8cc6b2"/><path d="M0 150 Q70 120 140 150 V200 H0 Z" fill="#3f8a63"/><path d="M58 200 L62 86 Q56 60 74 52 L110 62 Q116 72 104 76 L88 78 L92 200 Z" fill="#eebd4d"/><g fill="#a5622a"><circle cx="74" cy="104" r="7"/><circle cx="82" cy="126" r="6"/><circle cx="70" cy="142" r="7"/><circle cx="83" cy="162" r="7"/><circle cx="71" cy="182" r="6"/><circle cx="80" cy="84" r="5"/></g><path d="M72 54 L68 36 M82 54 L82 35" stroke="#a5622a" stroke-width="5" stroke-linecap="round"/><circle cx="84" cy="62" r="3.4" fill="#222"/>'
		3:  # the summer fair
			art = '<rect width="140" height="200" fill="#e9546b"/><g stroke="#fff3dc" stroke-width="5" fill="none"><circle cx="70" cy="88" r="50"/><circle cx="70" cy="88" r="9" fill="#fff3dc"/><path d="M70 38 V138 M20 88 H120 M35 53 L105 123 M105 53 L35 123"/><path d="M70 88 L40 178 M70 88 L100 178" stroke-width="7"/></g>'
			for k in 8:
				art += '<rect x="%f" y="%f" width="16" height="13" rx="4" fill="%s"/>' % [62 + 50 * cos(k * TAU / 8), 84 + 50 * sin(k * TAU / 8), ["#ffd35c", "#5cc0e8", "#7fd17a", "#ffffff"][k % 4]]
			art += '<rect x="18" y="178" width="104" height="8" fill="#fff3dc"/>'
		_:  # ride with a helmet
			art = '<rect width="140" height="200" fill="#f4efe2"/><rect width="140" height="70" fill="#4aa3d8"/><circle cx="112" cy="28" r="16" fill="#ffe27a"/>' + _at(BICYCLE, 12, 80, 0.78, "#22313f") + '<path d="M40 58 Q42 22 76 24 Q104 28 102 58 Z" fill="#e4572e"/><path d="M54 52 Q56 34 70 30 M74 52 Q74 38 82 32" stroke="#fff" stroke-width="5" fill="none"/><rect x="14" y="172" width="112" height="14" rx="5" fill="#e4572e"/>'
	return _draw(140, 200, art + '<rect x="1.5" y="1.5" width="137" height="197" fill="none" stroke="#ffffff" stroke-width="3"/>')


## A grey post with a sign on top whose front faces `face`; the back is plain metal.
static func post(tex: Texture2D, size: Vector2, pos: Vector3, face: Vector3, height := 2.4) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = atan2(face.x, face.z)
	var zinc := Color(0.66, 0.68, 0.70)
	var iron := Shapes.new().finish("metal")
	iron.turned([Vector2(0.075, 0.0), Vector2(0.075, 0.025), Vector2(0.042, 0.04), Vector2(0.04, height + size.y - 0.14),
		Vector2(0.044, height + size.y - 0.14), Vector2(0.044, height + size.y - 0.11), Vector2(0.0, height + size.y - 0.09)], zinc, 14)
	# on the back two rails along the sign, each with a clamp round the pole
	for y in [0.28, 0.72]:
		var h: float = height - 0.1 + size.y * y
		iron.box(Vector3(0, h, 0.048), Vector3(size.x * 0.62, 0.035, 0.014), zinc.lightened(0.1), Basis.IDENTITY, 0.004)
		iron.box(Vector3(0, h, -0.046), Vector3(0.12, 0.035, 0.012), zinc.lightened(0.1), Basis.IDENTITY, 0.003)
		for x in [-1.0, 1.0]:
			iron.box(Vector3(x * 0.05, h, 0.0), Vector3(0.012, 0.035, 0.09), zinc.lightened(0.1))
			iron.ball(Vector3(x * 0.066, h, -0.02), 0.011, zinc.lightened(0.2), 5, 6)
	var pole := MeshInstance3D.new()
	pole.mesh = iron.commit()
	root.add_child(pole)
	var front := StandardMaterial3D.new()
	front.albedo_texture = tex
	front.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	front.roughness = 0.5
	var back := StandardMaterial3D.new()
	back.albedo_texture = tex
	back.albedo_color = Color(0, 0, 0)
	back.emission_enabled = true
	back.emission = Color(0.50, 0.52, 0.54)
	back.emission_energy_multiplier = 0.55
	back.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	for side in [1.0, -1.0]:
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = size
		q.mesh = quad
		q.material_override = front if side > 0 else back
		q.position = Vector3(0, height + size.y * 0.5 - 0.1, 0.058 if side > 0 else 0.056)
		q.rotation.y = 0.0 if side > 0 else PI
		root.add_child(q)
	return root
