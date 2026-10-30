extends GutTest

var pun: Punisher


func before_each() -> void:
	pun = Punisher.new()
	add_child_autofree(pun)
	pun.rng.seed = 3


func test_picks_differ_from_the_last_one() -> void:
	var last := ""
	for i in 40:
		var e := pun.pick()
		assert_ne(e.id, last)
		last = e.id


func test_every_entry_shows_up_eventually() -> void:
	var seen := {}
	for i in 400:
		seen[pun.pick().id] = true
	assert_eq(seen.size(), Punisher.CATALOG.size())


func test_spawns_close_by_on_the_side_the_player_did_not_check() -> void:
	var player_pos := Vector3(2, 0, 3.5)
	var left := Vector3(-1, 0, 0)
	var e: Dictionary = Punisher.CATALOG[0]
	var v := pun.spawn(e, player_pos, left, Punisher.near(e))
	assert_almost_eq(v.position.x + pun._front, player_pos.x - Punisher.near(e), 0.01, "its nose that far away")
	assert_almost_eq(v.position.z, player_pos.z, 0.01)


func test_every_one_appears_less_than_a_second_away() -> void:
	for e in Punisher.CATALOG + Punisher.MEGA + Punisher.RADWEG:
		assert_between(Punisher.near(e), Punisher.NEAR_MIN, Punisher.NEAR_MAX)
		assert_lt(Punisher.near(e) / e.speed, 1.0, e.id)


func _target(at: Vector3) -> Node3D:
	var target := Node3D.new()
	add_child_autofree(target)
	target.position = at
	pun.target = target
	return target


func _run(sec: float) -> void:
	var t := 0.0
	while t < sec and get_signal_emit_count(pun, "hit") == 0:
		pun.tick(1.0 / 60.0)
		t += 1.0 / 60.0


func test_gets_a_player_who_stands_in_its_way() -> void:
	var e: Dictionary = Punisher.CATALOG[0]
	watch_signals(pun)
	var target := _target(Vector3(0, 0, 3.0))
	pun.spawn(e, target.position, Vector3(1, 0, 0), Punisher.near(e))
	_run(1.0)
	assert_signal_emitted(pun, "hit", "within a second")
	assert_signal_not_emitted(pun, "missed")


func test_a_player_who_steps_out_of_its_lane_in_time_is_missed() -> void:
	var e: Dictionary = Punisher.CATALOG[0]
	watch_signals(pun)
	var target := _target(Vector3(0, 0, 3.0))
	pun.spawn(e, target.position, Vector3(-1, 0, 0), Punisher.near(e))
	target.position.z = 0.5
	_run(3.0)
	assert_signal_not_emitted(pun, "hit")
	assert_signal_emitted(pun, "missed")
	assert_null(pun.vehicle, "and it went up in a puff")

