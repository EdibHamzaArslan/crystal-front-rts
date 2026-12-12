class_name PlacementRules
## Building placement rules (spec §5.4). Rects are footprints on the XZ plane.

const MAX_GAP := 20.0

## Shortest edge-to-edge distance; 0 when touching or overlapping.
static func edge_gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dy := maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return Vector2(dx, dy).length()

## Valid = inside bounds, overlaps no blocker, and within MAX_GAP of an own building.
static func is_valid(r: Rect2, own: Array[Rect2], blockers: Array[Rect2], bounds: Rect2) -> bool:
	if not bounds.encloses(r):
		return false
	for b in blockers:
		if r.intersects(b):
			return false
	for o in own:
		if edge_gap(r, o) <= MAX_GAP:
			return true
	return false

static func footprint_rect(center: Vector3, size: Vector2) -> Rect2:
	return Rect2(center.x - size.x / 2.0, center.z - size.y / 2.0, size.x, size.y)
