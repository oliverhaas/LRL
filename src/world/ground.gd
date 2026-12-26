class_name Ground
## Materials for street surfaces and other plain matter, drawn in world space by ground.gdshader, so
## pieces next to each other match. One shared material per kind (and per street with markings).

enum { ASPHALT, SLABS, GRASS, KERB, PAVERS, HEDGE, SAND, CONCRETE, PAINT, RADWEG, GRAVEL, WATER, WOOD, PLAY }

const TEX := "res://assets/textures/"
## The texture under each kind (assets/textures, made by tools/make_textures.py).
const MAPS := {ASPHALT: "asphalt", GRASS: "grass", HEDGE: "hedge", RADWEG: "asphalt", GRAVEL: "gravel", SAND: "gravel"}

static var _mats := {}


static func material(kind: int, road: Road = null) -> ShaderMaterial:
	var key := "%d_%s" % [kind, road.name if road else ""]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/world/shaders/ground.gdshader")
		m.set_shader_parameter("kind", kind)
		var map: String = MAPS.get(kind, "concrete")
		m.set_shader_parameter("tex", load(TEX + map + ".png"))
		m.set_shader_parameter("tex_n", load(TEX + map + "_n.png"))
		m.set_shader_parameter("cloud", load(TEX + "concrete.png"))
		if road and (road.is_main() or road.is_collector()):
			m.set_shader_parameter("marks", 1 if road.is_main() else 2)
			m.set_shader_parameter("road_width", road.width)
			var gaps := PackedVector2Array()
			for c in TownMap.CROSSINGS:
				gaps.append(Vector2(c.x, TownMap.CROSSING_HALF + 4.0))
			for s in TownMap.STREETS_Z:
				gaps.append(Vector2(s[1], TownMap.STREET_W * 0.5 + 1.0))
			m.set_shader_parameter("line_gaps", gaps)
		if road:
			m.set_shader_parameter("road_centre", road.centre)
		_mats[key] = m
	return _mats[key]


## Tells the asphalt where all the streets run, so gutters follow the kerbs and stop at junctions.
static func set_roads(roads: Array[Road]) -> void:
	var rects := PackedVector4Array()
	for r in roads:
		if r.is_bike() or r.is_play():
			continue
		var c := r.rect()
		rects.append(Vector4(c.get_center().x, c.get_center().y, c.size.x * 0.5, c.size.y * 0.5))
	for r in roads:
		if not r.is_bike() and not r.is_play():
			var m := material(ASPHALT, r)
			m.set_shader_parameter("streets", rects)
			m.set_shader_parameter("street_count", rects.size())
