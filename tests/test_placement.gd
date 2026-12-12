extends TestCase
const B := Rect2(-80, -80, 160, 160)
func test_edge_gap() -> void:
	assert_almost(PlacementRules.edge_gap(Rect2(0, 0, 5, 5), Rect2(15, 0, 5, 5)), 10.0)
	assert_almost(PlacementRules.edge_gap(Rect2(0, 0, 5, 5), Rect2(3, 3, 5, 5)), 0.0)
	assert_almost(PlacementRules.edge_gap(Rect2(0, 0, 5, 5), Rect2(8, 9, 5, 5)), 5.0)  # diagonal 3,4
func test_valid_near_own_building() -> void:
	var own: Array[Rect2] = [Rect2(0, 0, 10, 8)]
	assert_true(PlacementRules.is_valid(Rect2(25, 0, 5, 6), own, own, B))    # gap 15
	assert_true(not PlacementRules.is_valid(Rect2(35, 0, 5, 6), own, own, B)) # gap 25
func test_invalid_overlap_bounds_and_no_own() -> void:
	var own: Array[Rect2] = [Rect2(0, 0, 10, 8)]
	var unit_rect: Array[Rect2] = [Rect2(0, 0, 10, 8), Rect2(14, 1, 1, 1)]  # a unit standing there
	assert_true(not PlacementRules.is_valid(Rect2(12, 0, 5, 6), own, unit_rect, B))
	assert_true(not PlacementRules.is_valid(Rect2(78, 0, 5, 6), [Rect2(70, 0, 5, 5)], [], B))
	assert_true(not PlacementRules.is_valid(Rect2(12, 0, 5, 6), [], [], B))
func test_footprint_rect() -> void:
	assert_eq(PlacementRules.footprint_rect(Vector3(10, 0, 20), Vector2(4, 6)), Rect2(8, 17, 4, 6))
