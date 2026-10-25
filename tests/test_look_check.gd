extends GutTest

const ACROSS := Vector3(0, 0, -1)  # crossing to the north: left is west (-X), right is east (+X)
const LEFT := Vector3(-1, 0, 0)
const RIGHT := Vector3(1, 0, 0)

var check: LookCheck


func before_each() -> void:
	check = LookCheck.new()


func _hold(dir: Vector3, sec: float, at_curb := true, across := ACROSS) -> void:
	var steps := int(sec / 0.05)
	for i in steps:
		check.update(dir, across, at_curb, 0.05)


func test_left_right_left_makes_it_safe() -> void:
	_hold(LEFT, 0.5)
	_hold(RIGHT, 0.5)
	_hold(LEFT, 0.5)
	assert_true(check.is_safe())
	assert_eq(check.progress(), 3)


func test_left_and_right_only_is_not_enough() -> void:
	_hold(LEFT, 0.5)
	_hold(RIGHT, 0.5)
	assert_false(check.is_safe())
	assert_eq(check.progress(), 2)
	assert_eq(check.missing_side(), "left")


func test_starting_right_does_not_count_as_first_left() -> void:
	_hold(RIGHT, 0.5)
	assert_eq(check.progress(), 0)
	_hold(LEFT, 0.5)
	assert_eq(check.progress(), 1)


func test_nothing_looked_means_left_is_missing() -> void:
	_hold(ACROSS, 2.0)
	assert_false(check.is_safe())
	assert_eq(check.missing_side(), "left")


func test_left_only_means_right_is_missing() -> void:
	_hold(LEFT, 0.5)
	_hold(ACROSS, 0.5)
	assert_eq(check.missing_side(), "right")


func test_a_glance_is_too_short() -> void:
	_hold(LEFT, 0.1)
	_hold(ACROSS, 0.3)
	assert_eq(check.progress(), 0)


func test_a_slight_turn_is_not_a_look() -> void:
	_hold(Vector3(-0.5, 0, -1).normalized(), 1.0)  # about 27 degrees
	assert_eq(check.progress(), 0)


func test_looks_away_from_the_curb_do_not_count() -> void:
	_hold(LEFT, 0.5, false)
	_hold(RIGHT, 0.5, false)
	_hold(LEFT, 0.5, false)
	assert_false(check.is_safe())
	assert_eq(check.progress(), 0)


func test_waiting_too_long_after_the_last_look_goes_stale() -> void:
	_hold(LEFT, 0.5)
	_hold(RIGHT, 0.5)
	_hold(LEFT, 0.5)
	_hold(ACROSS, LookCheck.FRESH_SEC + 0.5)
	assert_false(check.is_safe())
	assert_eq(check.progress(), 0, "a stale sequence starts over")


func test_sides_follow_the_crossing_direction() -> void:
	var south := Vector3(0, 0, 1)  # crossing south: left is east
	_hold(RIGHT, 0.5, true, south)
	_hold(LEFT, 0.5, true, south)
	_hold(RIGHT, 0.5, true, south)
	assert_true(check.is_safe())


func test_reset_forgets_everything() -> void:
	_hold(LEFT, 0.5)
	check.reset()
	assert_eq(check.progress(), 0)


func test_looking_left_twice_in_a_row_still_needs_right() -> void:
	_hold(LEFT, 0.5)
	_hold(ACROSS, 0.3)
	_hold(LEFT, 0.5)
	assert_eq(check.progress(), 1)
	assert_eq(check.missing_side(), "right")


func test_side_of_reports_current_head_turn() -> void:
	assert_eq(LookCheck.side_of(LEFT, ACROSS), "left")
	assert_eq(LookCheck.side_of(RIGHT, ACROSS), "right")
	assert_eq(LookCheck.side_of(ACROSS, ACROSS), "")


func test_looking_back_away_from_the_road_counts_for_nothing() -> void:
	_hold(-ACROSS, 1.0)
	_hold(Vector3(-0.3, 0, 1).normalized(), 1.0)
	assert_eq(check.progress(), 0)
