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


func test_spawns_on_the_side_the_player_did_not_check() -> void:
	var player_pos := Vector3(2, 0, 3.5)
	var left := Vector3(-1, 0, 0)
	var v := pun.spawn(Punisher.CATALOG[0], player_pos, left)
	assert_almost_eq(v.position.x, player_pos.x - Punisher.SPAWN_DIST, 0.01)
	assert_almost_eq(v.position.z, player_pos.z, 0.01)


func test_reaches_the_player_quickly_and_reports_the_hit() -> void:
	var target := Node3D.new()
	add_child_autofree(target)
	target.position = Vector3(0, 0, 3.0)
	watch_signals(pun)
	pun.spawn(Punisher.CATALOG[0], target.position, Vector3(1, 0, 0))
	pun.target = target
	var t := 0.0
	while t < 3.0 and get_signal_emit_count(pun, "hit") == 0:
		pun.tick(1.0 / 60.0)
		t += 1.0 / 60.0
	assert_signal_emitted(pun, "hit")
	assert_lt(t, 2.0, "arrives within two seconds of game time")


func test_homes_in_when_the_player_steps_aside() -> void:
	var target := Node3D.new()
	add_child_autofree(target)
	target.position = Vector3(0, 0, 3.0)
	watch_signals(pun)
	pun.spawn(Punisher.CATALOG[0], target.position, Vector3(-1, 0, 0))
	pun.target = target
	target.position.z = 1.0
	for i in 180:
		pun.tick(1.0 / 60.0)
	assert_signal_emitted(pun, "hit")
