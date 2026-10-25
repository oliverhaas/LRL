extends GutTest
## People on the sidewalks step round the child and wait where they are told to.

var map: TownMap
var peds: Pedestrians
var child: Node3D


func before_each() -> void:
	map = TownMap.new()
	peds = Pedestrians.new(map)
	add_child_autofree(peds)
	child = Node3D.new()
	add_child_autofree(child)
	peds.set_process(false)


## The child stands on the walker's line, 4 m ahead of them.
func _in_the_way(w: Dictionary) -> void:
	w.t = 0.3 if w.dir > 0.0 else 0.7
	peds._place(w, 0.0)
	var heading: Vector3 = ((w.b as Vector3) - (w.a as Vector3)).normalized() * w.dir
	child.position = (w.node as Node3D).position + heading * 4.0


func _closest(w: Dictionary, to: Vector3, sec: float) -> float:
	var closest := INF
	for i in int(sec * 60.0):
		peds._process(1.0 / 60.0)
		var d := (w.node as Node3D).position - to
		closest = minf(closest, Vector2(d.x, d.z).length())
	return closest


func test_they_step_round_the_child() -> void:
	peds.player = child
	for i in [0, 5, 11]:
		var w: Dictionary = peds._walkers[i]
		_in_the_way(w)
		assert_gt(_closest(w, child.position, 8.0), 0.6, "walker %d" % i)


func test_they_step_aside_for_a_child_coming_up_behind() -> void:
	peds.player = child
	var w: Dictionary = peds._walkers[0]
	_in_the_way(w)
	var heading: Vector3 = ((w.b as Vector3) - (w.a as Vector3)).normalized() * w.dir
	child.position = (w.node as Node3D).position - heading * 2.0
	var closest := INF
	for i in 240:
		child.position += heading * 2.5 / 60.0
		peds._process(1.0 / 60.0)
		var d := (w.node as Node3D).position - child.position
		closest = minf(closest, Vector2(d.x, d.z).length())
	assert_gt(closest, 0.6)


func test_without_the_child_they_walk_straight_through() -> void:
	var w: Dictionary = peds._walkers[0]
	_in_the_way(w)
	assert_lt(_closest(w, child.position, 8.0), 0.6, "the test puts the child in the way")


func test_they_wait_where_halt_says() -> void:
	var w: Dictionary = peds._walkers[3]
	_in_the_way(w)
	var spot := child.position
	peds.halt = func(p: Vector3) -> bool: return Vector2(p.x - spot.x, p.z - spot.z).length() < 1.0
	assert_gt(_closest(w, spot, 8.0), 0.5)
	assert_almost_eq(w.go as float, 0.0, 0.01, "standing")
