class_name SelectionRules
## Pure selection rules: box selection and what a right-click means for the current selection.

const SPREAD := 1.5  # m between move targets of a group

## Entities of `side` that are units and whose screen point lies inside `rect` (any drag direction).
static func box_select(rect: Rect2, candidates: Array[Dictionary], side: int) -> Array:
	var r := rect.abs()
	var out := []
	for c in candidates:
		if c.side == side and c.is_unit and r.has_point(c.screen):
			out.append(c.entity)
	return out

## One of &"none", &"move", &"attack", &"harvest", &"rally". `hit` is the Entity or OreField under
## the cursor, or anything else / null for ground. Only living entities of `side` in `selection` count.
static func right_click_action(selection: Array, hit: Object, side: int) -> StringName:
	var units := []
	var factory := false
	for e in selection:
		if not (is_instance_valid(e) and e is Entity and e.is_alive() and e.side == side):
			continue
		if e is Unit:
			units.append(e)
		elif e is Building and e.queue != null:
			factory = true
	if units.is_empty():
		return &"rally" if factory else &"none"
	if is_instance_valid(hit) and hit is Entity and hit.side != side and hit.is_alive():
		return &"attack"
	if is_instance_valid(hit) and hit is OreField:
		for u in units:
			if u is Harvester:
				return &"harvest"
	return &"move"

## `n` move targets on a square grid with SPREAD spacing, centered on `center`.
static func spread(center: Vector3, n: int, spacing := SPREAD) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cols := ceili(sqrt(n))
	var rows := ceili(float(n) / maxi(cols, 1))
	for i in n:
		var x := (i % cols - (cols - 1) / 2.0) * spacing
		var z := (floori(float(i) / cols) - (rows - 1) / 2.0) * spacing
		out.append(center + Vector3(x, 0, z))
	return out
