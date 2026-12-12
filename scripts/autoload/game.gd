extends Node
## Match-wide state: the two sides and the registry of every living entity.

signal entity_died(e: Entity)
signal building_attacked(side: int, attacker: Entity)
signal message(text: String, side: int)
signal building_ready(side: int)
signal match_over(winner: int)

var sides: Array[SideState] = []
var match_time := 0.0  # seconds of unpaused game time since reset()
var map: GameMap  # the match map or the test arena
var world: Node3D  # container that entities are spawned into
var _entities: Array[Entity] = []

func reset() -> void:
	sides.clear()
	match_time = 0.0
	_entities.clear()
	map = null
	world = null

## Side 0 = player with `player_faction`, side 1 = AI with the other faction.
func setup_sides(player_faction: StringName, money := 5000) -> void:
	var other := &"crimson" if player_faction == &"azure" else &"azure"
	sides = [SideState.new(0, Defs.faction(player_faction), money), SideState.new(1, Defs.faction(other), money)]

func register(e: Entity) -> void:
	if not _entities.has(e):
		_entities.append(e)

func unregister(e: Entity) -> void:
	_entities.erase(e)

func entities_of(side: int) -> Array[Entity]:
	return _entities.filter(func(e: Entity): return e.side == side)

func units_of(side: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for e in _entities:
		if e.side == side and e is Unit:
			out.append(e)
	return out

func buildings_of(side: int) -> Array[Building]:
	var out: Array[Building] = []
	for e in _entities:
		if e.side == side and e is Building:
			out.append(e)
	return out

func enemies_of(side: int) -> Array[Entity]:
	return _entities.filter(func(e: Entity): return e.side != side)

## Single visibility check for AI and minimap. No fog of war in v1.
func is_visible_to(_side: int, _e: Entity) -> bool:
	return true

func spawn_unit(id: StringName, side: int, pos: Vector3) -> Unit:
	var def := Defs.unit(id)
	var u: Unit = load(def.scene_path).instantiate()
	u.setup(side, def)
	u.position = pos
	world.add_child(u)
	return u

## Free and unchecked: for HQ setup and for Orders.place_building.
func spawn_building(id: StringName, side: int, pos: Vector3) -> Building:
	var def := Defs.building(id)
	var b: Building = load(def.scene_path).instantiate()
	b.setup(side, def)
	b.position = pos
	world.add_child(b)
	return b

## Ticks each side's build slot; a building that just became READY emits building_ready.
func _process(delta: float) -> void:
	match_time += delta
	for s in sides:
		if not s.build_slot.tick(delta, s.production_speed()).is_empty():
			building_ready.emit(s.index)
