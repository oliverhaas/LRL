class_name TownMap
extends RefCounted
## The neighbourhood as data: streets, blocks, the footbridge and the places errands go to. It answers
## what the game asks about a point on the ground: which street is this, how high is the ground,
## where is the nearest kerb, and where may a walker go.
##
## Quiet residential streets form a grid. Along the north edge runs the Hauptstraße, four busy lanes
## that nobody crosses on foot; the footbridge leads over it to the square with the shops.

const ROAD_Y := 0.02
const SIDEWALK_Y := 0.17
const SIDEWALK := 2.5
const CURB_ZONE := 1.3  ## how far up the sidewalk the walker counts as standing at the kerb
const STREET_W := 6.0
const MAIN_W := 14.0
const MAIN_Z := -62.0
const EDGE := 130.0  ## residential streets run out of the map here
const MAIN_EDGE := 200.0
const BOUNDS := Rect2(-100, -92, 200, 192)  ## where a walker may go (x, z)
const STREETS_X := [["Lindenstraße", -36.0], ["Ahornweg", 16.0], ["Birkenweg", 68.0]]
const STREETS_Z := [["Kastanienweg", -60.0], ["Gartenstraße", 0.0], ["Spielplatzweg", 60.0]]
const GREEN := Rect2(-MAIN_EDGE, -55.0, MAIN_EDGE * 2.0, 16.0)  ## grass strip between Lindenstraße and Hauptstraße
const PLAZA := Rect2(-MAIN_EDGE, -150.0, MAIN_EDGE * 2.0, 81.0)  ## the square north of the Hauptstraße
const SHOP_FRONT := -90.0  ## z of the shop fronts on the square
const PLAYGROUND := Rect2(12.0, -12.0, 36.0, 22.5)
const HEDGE_GAPS := [-60.0, -27.0, 0.0, 20.0, 60.0, 88.0]  ## openings in the hedge north of the Lindenstraße
const RAIL_GAPS := [-82.0, -60.0, -9.0, 0.0, 44.0, 60.0]  ## openings in the Hauptstraße railings

var roads: Array[Road] = []
var main_road: Road
## Street crossings: {"x_road", "z_road", "pos", "box"}.
var junctions: Array[Dictionary] = []
## Building blocks from kerb to kerb: {"rect", "kind"} with kind "houses", "playground", "green", "plaza".
var blocks: Array[Dictionary] = []
## What a walker bumps into: rectangles (x, z) and circles Vector3(x, z, radius).
var rects: Array[Rect2] = []
var circles: Array[Vector3] = []
## Rectangles that only block on the ground, under the bridge stairs.
var stair_rects: Array[Rect2] = []
var bridge := FootBridge.new()
## Errand places: {"door": where the goal is on the sidewalk, "yaw": facing away from the door}.
var spots := {}
## Hedge and railing pieces as rectangles, for building them.
var hedges: Array[Rect2] = []
var railings: Array[Rect2] = []
var trees: Array[Vector3] = []
var lamps: Array[Dictionary] = []


## The footbridge runs north-south: stairs up from the grass strip, a deck over the Hauptstraße,
## stairs down to the square.
class FootBridge:
	const X0 := 18.5
	const X1 := 21.5
	const DECK := 5.6
	const SOUTH := -43.0  ## foot of the south stairs
	const DECK_S := -54.0
	const DECK_N := -70.0
	const NORTH := -81.0  ## foot of the north stairs
	const FOOT := 0.9  ## the lowest bit of the stairs, where you step on

	func height(z: float) -> float:
		if z >= DECK_S:
			return lerpf(SIDEWALK_Y, DECK, clampf((SOUTH - z) / (SOUTH - DECK_S), 0.0, 1.0))
		if z <= DECK_N:
			return lerpf(SIDEWALK_Y, DECK, clampf((z - NORTH) / (DECK_N - NORTH), 0.0, 1.0))
		return DECK

	func centre_x() -> float:
		return (X0 + X1) * 0.5

	func at_foot(p: Vector3) -> bool:
		if p.x < X0 or p.x > X1:
			return false
		return (p.z <= SOUTH and p.z >= SOUTH - FOOT) or (p.z >= NORTH and p.z <= NORTH + FOOT)


func _init() -> void:
	main_road = Road.new("Hauptstraße", Road.Kind.MAIN, true, MAIN_Z, -MAIN_EDGE, MAIN_EDGE, MAIN_W, 2)
	roads.append(main_road)
	for s in STREETS_X:
		roads.append(Road.new(s[0], Road.Kind.RESIDENTIAL, true, s[1], -EDGE, EDGE, STREET_W))
	var top: float = STREETS_X[0][1]
	for s in STREETS_Z:
		roads.append(Road.new(s[0], Road.Kind.RESIDENTIAL, false, s[1], top, EDGE, STREET_W))
	spots = {
		"zuhause": {"door": Vector3(-4.9, SIDEWALK_Y, 42.0), "yaw": -PI / 2},
		"baeckerei": {"door": Vector3(4.9, SIDEWALK_Y, 42.0), "yaw": PI / 2},
		"spielplatz": {"door": Vector3(30.0, SIDEWALK_Y, 11.1), "yaw": PI},
		"bonbons": {"door": Vector3(-6.0, SIDEWALK_Y, SHOP_FRONT + 0.6), "yaw": PI},
	}
	_find_junctions()
	_lay_out_blocks()
	_lay_out_green()
	_lay_out_square()
	_lay_out_lamps()


# --- questions about a point --------------------------------------------------------------------

## The street whose carriageway p is on, or null.
func road_at(p: Vector3) -> Road:
	for r in roads:
		if r.contains(p):
			return r
	return null


## Height of the ground at p: the road surface, or the sidewalk with its kerb step.
func ground_height(p: Vector3) -> float:
	var d := INF
	for r in roads:
		d = minf(d, r.sdf(p))
	return lerpf(ROAD_Y, SIDEWALK_Y, clampf(d / 0.12 + 0.5, 0.0, 1.0))


## The nearest kerb to a point beside the road: {"road", "across" (unit vector into the road),
## "dist" (from the kerb edge)}, or an empty dictionary when no street is near.
func curb(p: Vector3, reach := 4.0) -> Dictionary:
	var best := {}
	for r in roads:
		var a := r.along(p)
		if a < r.from or a > r.to:
			continue
		var d := absf(r.offset(p)) - r.width * 0.5
		if d < 0.0 or d > reach:
			continue
		if best.is_empty() or d < best.dist:
			best = {"road": r, "across": r.toward_centre(p), "dist": d}
	return best


## Height for a walker, who may be up on the bridge.
func walk_height(p: Vector3, on_bridge: bool) -> float:
	return bridge.height(p.z) if on_bridge else ground_height(p)


## Moves a round walker to `to` as far as the town allows. Returns [position, on_bridge].
func walk(to: Vector3, radius: float, on_bridge: bool) -> Array:
	var p := to
	if not on_bridge and bridge.at_foot(p):
		on_bridge = true
	if on_bridge:
		p.x = clampf(p.x, FootBridge.X0 + radius, FootBridge.X1 - radius)
		if p.z > FootBridge.SOUTH or p.z < FootBridge.NORTH:
			on_bridge = false
		return [p, on_bridge]
	for r in rects:
		p = _push_out_of_rect(p, r, radius)
	for r in stair_rects:
		p = _push_out_of_rect(p, r, radius)
	for c in circles:
		var d := Vector2(p.x - c.x, p.z - c.y)
		var min_d := c.z + radius
		if d.length() < min_d and d.length() > 0.0001:
			d = d.normalized() * min_d
			p.x = c.x + d.x
			p.z = c.y + d.y
	p.x = clampf(p.x, BOUNDS.position.x, BOUNDS.end.x)
	p.z = clampf(p.z, BOUNDS.position.y, BOUNDS.end.y)
	return [p, on_bridge]


## Is p somewhere a walker could stand (on the ground layer)?
func is_free(p: Vector3, radius := 0.3) -> bool:
	var q: Vector3 = walk(p, radius, false)[0]
	return Vector2(q.x - p.x, q.z - p.z).length() < 0.01


static func _push_out_of_rect(p: Vector3, r: Rect2, radius: float) -> Vector3:
	var cx := clampf(p.x, r.position.x, r.end.x)
	var cz := clampf(p.z, r.position.y, r.end.y)
	var d := Vector2(p.x - cx, p.z - cz)
	var l := d.length()
	if l >= radius:
		return p
	if l > 0.0001:
		d = d / l * radius
		p.x = cx + d.x
		p.z = cz + d.y
		return p
	var sides := [p.x - r.position.x, r.end.x - p.x, p.z - r.position.y, r.end.y - p.z]
	var m: float = sides.min()
	if m == sides[0]:
		p.x = r.position.x - radius
	elif m == sides[1]:
		p.x = r.end.x + radius
	elif m == sides[2]:
		p.z = r.position.y - radius
	else:
		p.z = r.end.y + radius
	return p


## Crossings along a road, sorted by their position on its axis: {"s", "other", "junction"}.
func crossings(road: Road) -> Array:
	var out := []
	for i in junctions.size():
		var j: Dictionary = junctions[i]
		if j.x_road == road:
			out.append({"s": j.pos.x, "other": j.z_road, "junction": i})
		elif j.z_road == road:
			out.append({"s": j.pos.z, "other": j.x_road, "junction": i})
	out.sort_custom(func(a, b): return a.s < b.s)
	return out


## Where cars come into the map: {"road", "dir", "s"}.
func entries() -> Array:
	var out := []
	for r in roads:
		if r.is_main():
			continue
		if r.from <= -EDGE + 1.0:
			out.append({"road": r, "dir": 1, "s": r.from})
		if r.to >= EDGE - 1.0:
			out.append({"road": r, "dir": -1, "s": r.to})
	return out


## Sidewalk centre lines inside the walkable area, as [a, b] pairs, for people strolling along.
func walkways() -> Array:
	var out := []
	for b in blocks:
		if b.kind != "houses" and b.kind != "playground":
			continue
		var r: Rect2 = (b.rect as Rect2).grow(-SIDEWALK * 0.5)
		var corners := [Vector3(r.position.x, SIDEWALK_Y, r.position.y), Vector3(r.end.x, SIDEWALK_Y, r.position.y),
			Vector3(r.end.x, SIDEWALK_Y, r.end.y), Vector3(r.position.x, SIDEWALK_Y, r.end.y)]
		for i in 4:
			var a: Vector3 = corners[i]
			var c: Vector3 = corners[(i + 1) % 4]
			a = Vector3(clampf(a.x, -95, 95), a.y, clampf(a.z, -90, 95))
			c = Vector3(clampf(c.x, -95, 95), c.y, clampf(c.z, -90, 95))
			if a.distance_to(c) > 12.0:
				out.append([a, c])
	var gz := GREEN.end.y - SIDEWALK * 0.5
	out.append([Vector3(-95, SIDEWALK_Y, gz), Vector3(95, SIDEWALK_Y, gz)])
	out.append([Vector3(-95, SIDEWALK_Y, -84.0), Vector3(95, SIDEWALK_Y, -84.0)])
	return out


# --- layout -------------------------------------------------------------------------------------

func _find_junctions() -> void:
	for a in roads:
		if not a.along_x or a.is_main():
			continue
		for b in roads:
			if b.along_x:
				continue
			if b.from > a.centre + 0.01 or b.to < a.centre - 0.01:
				continue
			var box := Rect2(b.centre - b.width * 0.5, a.centre - a.width * 0.5, b.width, a.width)
			junctions.append({"x_road": a, "z_road": b, "pos": Vector3(b.centre, ROAD_Y, a.centre), "box": box})


func _lay_out_blocks() -> void:
	var xs := [-EDGE]
	for s in STREETS_Z:
		xs.append(s[1] - STREET_W * 0.5)
		xs.append(s[1] + STREET_W * 0.5)
	xs.append(EDGE)
	var zs := []
	for i in STREETS_X.size():
		zs.append(STREETS_X[i][1] + STREET_W * 0.5)
		if i + 1 < STREETS_X.size():
			zs.append(STREETS_X[i + 1][1] - STREET_W * 0.5)
	zs.append(EDGE)
	for zi in range(0, zs.size(), 2):
		for xi in range(0, xs.size(), 2):
			var r := Rect2(xs[xi], zs[zi], xs[xi + 1] - xs[xi], zs[zi + 1] - zs[zi])
			var kind := "playground" if r.has_point(PLAYGROUND.get_center()) else "houses"
			blocks.append({"rect": r, "kind": kind})
			rects.append(r.grow(-SIDEWALK))


func _lay_out_green() -> void:
	blocks.append({"rect": GREEN, "kind": "green"})
	# a hedge along the back of the Lindenstraße sidewalk, with openings
	var hz := GREEN.end.y - SIDEWALK
	_line_with_gaps(-BOUNDS.end.x, BOUNDS.end.x, HEDGE_GAPS, 2.0, func(a: float, b: float):
		hedges.append(Rect2(a, hz - 0.8, b - a, 0.8)))
	# railings along the Hauptstraße on both sides
	for z in [GREEN.position.y + 0.15, PLAZA.end.y - 0.35]:
		_line_with_gaps(-BOUNDS.end.x, BOUNDS.end.x, RAIL_GAPS, 1.6, func(a: float, b: float):
			railings.append(Rect2(a, z, b - a, 0.2)))
	for r in hedges:
		rects.append(r)
	for r in railings:
		rects.append(r)
	# trees on the grass
	var x := -96.0
	while x < 96.0:
		var near_gap := false
		for g in HEDGE_GAPS + RAIL_GAPS:
			near_gap = near_gap or absf(x - g) < 4.5
		if not near_gap and absf(x - bridge.centre_x()) > 6.0:
			trees.append(Vector3(x, -48.0 + (int(x) % 3) * 0.8, 0.5))
		x += 11.0
	# under the stairs, the ground is blocked except at the foot
	var f := FootBridge.FOOT
	stair_rects.append(Rect2(FootBridge.X0, FootBridge.DECK_S - 0.3, FootBridge.X1 - FootBridge.X0,
		FootBridge.SOUTH - f - FootBridge.DECK_S + 0.3))
	stair_rects.append(Rect2(FootBridge.X0, FootBridge.NORTH + f, FootBridge.X1 - FootBridge.X0,
		FootBridge.DECK_N + 0.3 - FootBridge.NORTH - f))
	for z in [GREEN.position.y + 0.6, PLAZA.end.y - 0.6]:
		for px in [FootBridge.X0 - 0.4, FootBridge.X1 + 0.4]:
			circles.append(Vector3(px, z, 0.35))


func _lay_out_square() -> void:
	blocks.append({"rect": PLAZA, "kind": "plaza"})
	rects.append(Rect2(-MAIN_EDGE, PLAZA.position.y, MAIN_EDGE * 2.0, SHOP_FRONT - PLAZA.position.y))
	for x in [-70.0, -44.0, -24.0, 40.0, 62.0, 84.0]:
		trees.append(Vector3(x, -78.0, 0.5))
	for t in trees:
		circles.append(t)


func _lay_out_lamps() -> void:
	# one side of each residential street, every 32 m, away from the crossings
	for r in roads:
		if r.is_main():
			continue
		var side := 1.0 if r.along_x else -1.0
		var s := r.from + 9.0
		while s < r.to - 4.0:
			var p := r.point(s, side * (r.width * 0.5 + 0.45), SIDEWALK_Y)
			var free := BOUNDS.grow(10.0).has_point(Vector2(p.x, p.z))
			for j in junctions:
				free = free and not (j.box as Rect2).grow(5.0).has_point(Vector2(p.x, p.z))
			for spot in spots.values():
				free = free and Vector2(p.x - spot.door.x, p.z - spot.door.z).length() > 5.0
			if free:
				lamps.append({"pos": p, "facing": -r.toward_centre(p)})
				circles.append(Vector3(p.x, p.z, 0.22))
			s += 32.0


## Calls add(a, b) for each piece of a line from x0 to x1 that leaves out a gap of `half` around each
## position in gaps.
static func _line_with_gaps(x0: float, x1: float, gaps: Array, half: float, add: Callable) -> void:
	var sorted := gaps.duplicate()
	sorted.sort()
	var a := x0
	for g in sorted:
		if g - half > a:
			add.call(a, g - half)
		a = maxf(a, g + half)
	if x1 > a:
		add.call(a, x1)
