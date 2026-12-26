extends Node3D
## The footbridge over the Hauptstraße: blue steel, a deck with railings, a staircase down to the
## grass strip and one down to the square, and big signs at both feet.

const B := TownMap.FootBridge
const Y := TownMap.SIDEWALK_Y
const STEP := 0.19  ## rise of one stair
const BLUE := Color(0.22, 0.48, 0.86)

var _steel: StandardMaterial3D
var _stone: ShaderMaterial


func _ready() -> void:
	_steel = StandardMaterial3D.new()
	_steel.albedo_color = BLUE
	_steel.roughness = 0.45
	_steel.metallic = 0.3
	_stone = Ground.material(Ground.CONCRETE)
	var walk := Ground.material(Ground.SLABS)
	var w := B.X1 - B.X0
	var cx := (B.X0 + B.X1) * 0.5
	# the deck: walkway on blue girders
	_box(Vector3(cx, B.DECK - 0.05, (B.DECK_S + B.DECK_N) * 0.5), Vector3(w, 0.1, B.DECK_S - B.DECK_N), walk)
	for side in [-1.0, 1.0]:
		_box(Vector3(cx + side * (w * 0.5 + 0.12), B.DECK - 0.35, (B.DECK_S + B.DECK_N) * 0.5),
			Vector3(0.25, 0.8, B.DECK_S - B.DECK_N + 0.4), _steel)
	var nosing := StandardMaterial3D.new()
	nosing.albedo_color = Color(0.93, 0.80, 0.36)
	nosing.roughness = 0.8
	# stairs: solid steps down to the ground
	for stair in [[B.SOUTH, B.DECK_S], [B.NORTH, B.DECK_N]]:
		var foot: float = stair[0]
		var top: float = stair[1]
		var n := int(ceil((B.DECK - Y) / STEP))
		var run := (top - foot) / n
		for i in n:
			var z0 := foot + run * i
			var h := Y + (B.DECK - Y) * (i + 1) / n
			_box(Vector3(cx, h * 0.5 - 0.03, z0 + run * 0.5), Vector3(w - 0.02, h - 0.06, absf(run) + 0.01), _stone)
			# a slab on every step that sticks out a little, with a pale strip along its edge
			var out := signf(run) * 0.02
			_box(Vector3(cx, h - 0.03, z0 + run * 0.5 - out), Vector3(w, 0.06, absf(run) + 0.02), walk)
			_box(Vector3(cx, h - 0.02, z0 - out * 1.2 + signf(run) * 0.02), Vector3(w - 0.3, 0.044, 0.05), nosing)
		# side stringers
		var length := Vector2(top - foot, B.DECK - Y).length()
		var angle := atan2(B.DECK - Y, absf(top - foot))
		for side in [-1.0, 1.0]:
			var s := _box(Vector3(cx + side * (w * 0.5 + 0.12), (B.DECK + Y) * 0.5 + 0.1, (foot + top) * 0.5),
				Vector3(0.25, 0.7, length), _steel)
			s.rotation.x = angle if top < foot else -angle
	# pillars at both road edges
	for z in [TownMap.GREEN.position.y + 0.6, TownMap.PLAZA.end.y - 0.6]:
		for px in [B.X0 - 0.4, B.X1 + 0.4]:
			_box(Vector3(px, B.DECK * 0.5, z), Vector3(0.5, B.DECK, 0.5), _steel)
	_railing(cx, w)
	_signs(cx)


func _box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## Hand rails along both sides, following the stairs and the deck.
func _railing(cx: float, w: float) -> void:
	var pts := [B.SOUTH, B.DECK_S, B.DECK_N, B.NORTH]
	var bridge := TownMap.FootBridge.new()
	for side in [-1.0, 1.0]:
		var x: float = cx + side * (w * 0.5 + 0.05)
		for i in 3:
			var z0: float = pts[i]
			var z1: float = pts[i + 1]
			var y0 := bridge.height(z0) + 1.05
			var y1 := bridge.height(z1) + 1.05
			var length := Vector2(z1 - z0, y1 - y0).length()
			var rail := _box(Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(0.1, 0.1, length), _steel)
			rail.rotation.x = atan2(y1 - y0, -(z1 - z0)) if z1 < z0 else -atan2(y1 - y0, z1 - z0)
			var posts := int(absf(z1 - z0) / 1.6) + 1
			for k in posts + 1:
				var z := lerpf(z0, z1, float(k) / posts)
				var h := bridge.height(z)
				_box(Vector3(x, h + 0.52, z), Vector3(0.06, 1.04, 0.06), _steel)
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.75, 0.88, 1.0, 0.25)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var pane := _box(Vector3(x, (y0 + y1) * 0.5 - 0.5, (z0 + z1) * 0.5), Vector3(0.03, 0.9, length), glass)
			pane.rotation.x = rail.rotation.x
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _signs(cx: float) -> void:
	for foot in [[B.SOUTH + 1.6, 0.0, "BRÜCKE"], [B.NORTH - 1.6, PI, "BRÜCKE"]]:
		var pole := _box(Vector3(cx - 2.6, 1.5, foot[0]), Vector3(0.12, 3.0, 0.12), _steel)
		pole.name = "SignPole"
		var s := Shopfront.board(foot[2], BLUE, Color(1, 1, 1), 2.6, 0.8, true)
		s.position = Vector3(cx - 2.6, 3.0, foot[0])
		s.rotation.y = foot[1]
		add_child(s)
