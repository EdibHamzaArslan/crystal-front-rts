class_name Orders
## The only way for the player and the AI to spend money: unit and building orders, cancels and
## placement. Failing orders tell side 0 why via Game.message.

## Queues unit `id` at the least busy non-full factory of its type and pays for it.
static func order_unit(side: int, id: StringName) -> bool:
	var s := Game.sides[side]
	var def := Defs.unit(id)
	if not s.meets_requirement(def):
		_fail(side, "Requires " + Defs.building(def.produced_at).display_name)
		return false
	var factory := _pick_factory(side, def.produced_at)
	if factory == null:
		_fail(side, "Queue full")
		return false  # every queue of this type is full
	var cost := Stats.cost(def, s.faction)
	if not s.spend(cost):
		_fail(side, "Not enough money")
		return false
	factory.queue.enqueue(def, cost, Stats.build_time(def, s.faction))
	return true

## Removes the most recently queued `id` across all factories and refunds it in full.
static func cancel_unit(side: int, id: StringName) -> bool:
	var best: Building = null
	var best_seq := -1
	for b in Game.buildings_of(side):
		if b.queue != null and b.queue.seq_of_last(id) > best_seq:
			best = b
			best_seq = b.queue.seq_of_last(id)
	if best == null:
		return false
	Game.sides[side].refund(best.queue.cancel(best.queue.index_of_last(id)))
	return true

## Starts building `id` in the side's single build slot and pays for it.
static func order_building(side: int, id: StringName) -> bool:
	var s := Game.sides[side]
	var def := Defs.building(id)
	if def == null or not def.buildable or s.build_slot.size() > 0:
		return false
	if not s.meets_requirement(def):
		_fail(side, "Requires " + Defs.building(def.requires).display_name)
		return false
	var cost := Stats.cost(def, s.faction)
	if not s.spend(cost):
		_fail(side, "Not enough money")
		return false
	s.build_slot.enqueue(def, cost, Stats.build_time(def, s.faction))
	return true

## Cancels the building in progress (or READY) and refunds it in full.
static func cancel_building(side: int) -> bool:
	var s := Game.sides[side]
	if s.build_slot.size() == 0:
		return false
	s.refund(s.build_slot.cancel(0))
	return true

## Footprint of `id` centered at `pos` is inside the map, clear of buildings, map blockers and
## units (a square of their own diameter), and within PlacementRules.MAX_GAP of one of the side's buildings.
static func can_place(side: int, id: StringName, pos: Vector3) -> bool:
	var r := PlacementRules.footprint_rect(pos, Defs.building(id).footprint)
	var own: Array[Rect2] = []
	var blockers: Array[Rect2] = []
	for s in Game.sides.size():
		for b in Game.buildings_of(s):
			blockers.append(b.footprint())
			if s == side:
				own.append(b.footprint())
		for u in Game.units_of(s):
			blockers.append(PlacementRules.footprint_rect(u.global_position, Vector2.ONE * u.radius * 2.0))
	blockers.append_array(Game.map.blocker_rects())
	var map: Object = Game.map
	return PlacementRules.is_valid(r, own, blockers, map.BOUNDS)

## Places the side's READY building at `pos`. False (and the building stays READY) if invalid.
static func place_building(side: int, pos: Vector3) -> bool:
	var s := Game.sides[side]
	if not s.build_slot.is_ready():
		return false
	var def: BuildingDef = s.build_slot.front_def()
	if not can_place(side, def.id, pos):
		return false
	s.build_slot.take_ready()
	Game.spawn_building(def.id, side, pos)
	return true

## Units: how many `id` are queued across the side's factories. Buildings: 1 if in the build slot.
static func queued_count(side: int, id: StringName) -> int:
	if id in Defs.UNIT_IDS:
		var n := 0
		for b in Game.buildings_of(side):
			if b.queue != null:
				n += b.queue.count_of(id)
		return n
	return Game.sides[side].build_slot.count_of(id)

static func _pick_factory(side: int, type: StringName) -> Building:
	var best: Building = null
	for b in Game.buildings_of(side):
		if b.def.id == type and b.queue != null and b.is_alive() and b.queue.size() < Building.QUEUE_MAX:
			if best == null or b.queue.size() < best.queue.size():
				best = b
	return best

static func _fail(side: int, text: String) -> void:
	if side == 0:
		Game.message.emit(text, side)
