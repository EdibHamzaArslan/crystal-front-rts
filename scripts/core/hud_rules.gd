class_name HudRules
## Pure HUD rules: what state a sidebar button is in, and minimap <-> world mapping.

enum BtnState { LOCKED, UNAFFORDABLE, AVAILABLE, BUSY, READY }

## Buildings: LOCKED (requirement missing), READY (this id waits in the build slot), BUSY (the slot
## holds anything else, or this id still in progress), UNAFFORDABLE, AVAILABLE.
## Units: LOCKED (no factory), UNAFFORDABLE, BUSY (every factory queue of that type is full), AVAILABLE.
static func button_state(id: StringName, side: SideState) -> BtnState:
	var def := Defs.def_of(id)
	if not side.meets_requirement(def):
		return BtnState.LOCKED
	var affordable := side.can_afford(Stats.cost(def, side.faction))
	if def is UnitDef:
		if not affordable:
			return BtnState.UNAFFORDABLE
		return BtnState.BUSY if all_factories_full(side.index, def.produced_at) else BtnState.AVAILABLE
	var slot := side.build_slot
	if slot.size() > 0:
		return BtnState.READY if slot.is_ready() and slot.front_def().id == id else BtnState.BUSY
	return BtnState.AVAILABLE if affordable else BtnState.UNAFFORDABLE

## True if the side has no factory of `type` with room left in its queue.
static func all_factories_full(side: int, type: StringName) -> bool:
	for b in Game.buildings_of(side):
		if b.def.id == type and b.queue != null and b.is_alive() and b.queue.size() < Building.QUEUE_MAX:
			return false
	return true

## Units: the progress (0..1) of the furthest `id` at the front of one of the side's factory queues.
## Buildings: the build slot's progress if it holds `id`. -1 if nothing of `id` is in progress.
static func progress_of(id: StringName, side: SideState) -> float:
	var best := -1.0
	if id in Defs.UNIT_IDS:
		for b in Game.buildings_of(side.index):
			if b.queue != null and b.queue.front_def() != null and b.queue.front_def().id == id:
				best = maxf(best, b.queue.front_progress())
	elif side.build_slot.front_def() != null and side.build_slot.front_def().id == id:
		best = side.build_slot.front_progress()
	return best

## World XZ inside `bounds` -> minimap pixel inside `size` (top-left = bounds.position).
static func world_to_minimap(p: Vector3, bounds: Rect2, size: Vector2) -> Vector2:
	return Vector2((p.x - bounds.position.x) / bounds.size.x * size.x,
			(p.z - bounds.position.y) / bounds.size.y * size.y)

static func minimap_to_world(p: Vector2, bounds: Rect2, size: Vector2) -> Vector3:
	return Vector3(bounds.position.x + p.x / size.x * bounds.size.x, 0,
			bounds.position.y + p.y / size.y * bounds.size.y)
