extends TestCase
var soldier := Defs.unit(&"soldier")
func test_max_five() -> void:
	var q := ProductionQueue.new(5, false)
	for i in 5: assert_true(q.enqueue(soldier, 150, 5.0))
	assert_true(not q.enqueue(soldier, 150, 5.0))
func test_tick_finishes_in_order_and_respects_speed() -> void:
	var q := ProductionQueue.new(5, false); q.enqueue(soldier, 150, 5.0); q.enqueue(soldier, 150, 5.0)
	assert_eq(q.tick(5.0, 0.5).size(), 0); assert_almost(q.front_progress(), 0.5)
	assert_eq(q.tick(5.0, 0.5), [soldier]); assert_eq(q.size(), 1)
func test_cancel_refunds_full_cost() -> void:
	var q := ProductionQueue.new(5, false); q.enqueue(soldier, 150, 5.0); q.tick(3.0, 1.0)
	assert_eq(q.cancel(0), 150); assert_eq(q.size(), 0)
	assert_eq(q.cancel(0), 0)
func test_counts_and_lookup() -> void:
	var q := ProductionQueue.new(5, false); var r := Defs.unit(&"rocket_soldier")
	q.enqueue(soldier, 150, 5.0); q.enqueue(r, 300, 8.0); q.enqueue(soldier, 150, 5.0)
	assert_eq(q.count_of(&"soldier"), 2); assert_eq(q.index_of_last(&"soldier"), 2)
	assert_eq(q.index_of_last(&"tank"), -1); assert_eq(q.front_def(), soldier)
func test_hold_mode_keeps_ready_item() -> void:
	var q := ProductionQueue.new(1, true); var pp := Defs.building(&"power_plant")
	assert_true(q.enqueue(pp, 500, 10.0)); assert_true(not q.enqueue(pp, 500, 10.0))
	assert_eq(q.tick(10.0, 1.0), [pp]); assert_true(q.is_ready())
	assert_eq(q.tick(10.0, 1.0).size(), 0)   # reported once
	assert_eq(q.take_ready(), pp); assert_eq(q.size(), 0)
