class_name AIController
extends Node
## Plays one side by the rules in AIBrain, once per second, acting only through Orders and
## unit orders: build order, harvesters, counter-picked army, attack waves and base defense.

const THINK_INTERVAL := 1.0
const RING_STEP := 4.0
const RING_MAX := 40.0
const CLEARANCE := 3.0  # free space kept around a new building, so exits and docks stay reachable
const RALLY_DISTANCE := 15.0
const RALLY_TOLERANCE := 8.0  # idle units this close to the rally point stay put
const DEFENSE_RADIUS := 40.0
const QUEUE_TARGET := 2
const WAVE_ENGAGE_MARGIN := 4.0  # wave units attack enemy units this far beyond weapon range
const FACTORIES: Array[StringName] = [&"barracks", &"war_factory"]

@export var side := 1

var brain := AIBrain.new()
var wave := 0  # waves launched so far
var _active := false
var _since_think := 0.0
var _elapsed := 0.0
var _wave_units: Array[Unit] = []
var _last_income := 0  # side's total_income at the last think
var _income_grew_at := 0.0  # _elapsed when it last grew

func _ready() -> void:
	Game.building_attacked.connect(_on_building_attacked)
	var m := get_parent()
	if m is Match:
		m.ready_to_play.connect(start)  # sides and HQs exist only after Match._ready has run
	else:
		set_process(false)

## Begins thinking. Called when the match is ready; tests may call it directly.
func start() -> void:
	_active = true
	set_process(true)

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_since_think += delta
	if _since_think >= THINK_INTERVAL:
		_since_think = 0.0
		think()

func think() -> void:
	if Game.sides.size() <= side or Game.map == null:
		return
	var s := Game.sides[side]
	_think_building(s)
	_think_harvesters(s)
	_think_army_production(s)
	_think_army(s)

# --- building -------------------------------------------------------------------------------

func _think_building(s: SideState) -> void:
	if s.build_slot.size() == 0:
		var id := brain.next_building(s)
		if id != &"":
			Orders.order_building(side, id)
	elif s.build_slot.is_ready():
		var id: StringName = s.build_slot.front_def().id
		var spot = find_spot(id)
		if spot != null:
			Orders.place_building(side, spot)

## A valid placement for building `id` on the nearest ring around the base (4 m steps out to
## 40 m); within that ring the spot farthest from the enemy's start. Spots that leave CLEARANCE
## around the building are preferred (a dock or exit walled in by neighbours strands harvesters
## and units); if none exists anywhere, the clearance is dropped. null if nothing fits.
func find_spot(id: StringName) -> Variant:
	var anchor = _base_position()
	if anchor == null:
		return null
	var def := Defs.building(id)
	var own: Array[Rect2] = []
	for b in Game.buildings_of(side):
		own.append(PlacementRules.footprint_rect(b.global_position, b.def.footprint))
	var enemy_start: Vector3 = Game.map.start_position(1 - side)
	for clearance in [CLEARANCE, 0.0]:
		var r := RING_STEP
		while r <= RING_MAX:
			var best = null
			var best_d := -1.0
			var n := maxi(8, int(TAU * r / RING_STEP))
			for i in n:
				var a := TAU * i / n
				var pos: Vector3 = anchor + Vector3(cos(a), 0.0, sin(a)) * r
				var d := pos.distance_to(enemy_start)
				if d > best_d and _has_clearance(pos, def, own, clearance) and Orders.can_place(side, id, pos):
					best = pos
					best_d = d
			if best != null:
				return best
			r += RING_STEP
	return null

func _has_clearance(pos: Vector3, def: BuildingDef, own: Array[Rect2], clearance: float) -> bool:
	var r := PlacementRules.footprint_rect(pos, def.footprint).grow(clearance)
	for o in own:
		if r.intersects(o):
			return false
	return true

## The HQ, or any own building if the HQ is gone. null with no buildings.
func _base_position() -> Variant:
	var any: Building = null
	for b in Game.buildings_of(side):
		if b.def.id == &"hq":
			return b.global_position
		if any == null:
			any = b
	return null if any == null else any.global_position

# --- economy and army production ------------------------------------------------------------

func _harvester_count() -> int:
	var have := Orders.queued_count(side, &"harvester")
	for u in Game.units_of(side):
		if u is Harvester:
			have += 1
	return have

func _think_harvesters(s: SideState) -> void:
	if brain.needs_harvester(s, _harvester_count()):
		Orders.order_unit(side, &"harvester")

func _think_army_production(s: SideState) -> void:
	var id := brain.choose_unit(_enemy_counts(), s)
	if id == &"":
		return
	var def := Defs.unit(id)
	if not _has_room(def.produced_at):
		return
	var reserve := s.money - Stats.cost(def, s.faction)
	var next := brain.next_building(s)  # keep the next building affordable
	if next != &"" and s.build_slot.size() == 0:
		reserve -= Stats.cost(Defs.building(next), s.faction)
	if brain.needs_harvester(s, _harvester_count()):
		reserve -= Stats.cost(Defs.unit(&"harvester"), s.faction)  # a lost harvester comes before army
	if reserve >= 0:
		Orders.order_unit(side, id)

func _has_room(factory_id: StringName) -> bool:
	for b in Game.buildings_of(side):
		if b.def.id == factory_id and b.queue != null and b.queue.size() < QUEUE_TARGET:
			return true
	return false

## Combat units the AI can see, by id.
func _enemy_counts() -> Dictionary:
	var counts := {}
	for u in Game.units_of(1 - side):
		if not u is Harvester and Game.is_visible_to(side, u):
			counts[u.def.id] = counts.get(u.def.id, 0) + 1
	return counts

# --- army -----------------------------------------------------------------------------------

func _combat_units() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in Game.units_of(side):
		if not u is Harvester:
			out.append(u)
	return out

func _rally_point() -> Variant:
	var base = _base_position()
	if base == null:
		return null
	var toward_center: Vector3 = -base
	toward_center.y = 0.0
	return base + toward_center.normalized() * RALLY_DISTANCE

func _think_army(s: SideState) -> void:
	_wave_units = _wave_units.filter(func(u): return is_instance_valid(u) and u.is_alive())
	var rally = _rally_point()
	if rally == null:
		return
	var gathering: Array[Unit] = []
	var value := 0
	for u in _combat_units():
		if u in _wave_units:
			continue
		gathering.append(u)
		value += Stats.cost(u.def, s.faction)
	var income: int = Game.sides[side].total_income
	if income > _last_income:
		_income_grew_at = _elapsed
	_last_income = income
	if brain.should_attack(value, wave, _elapsed, _elapsed - _income_grew_at):
		_wave_units.append_array(gathering)
		wave += 1
	else:
		var slots := SelectionRules.spread(rally, gathering.size())
		for i in gathering.size():
			var u := gathering[i]
			if u.is_idle() and u.global_position.distance_to(rally) > RALLY_TOLERANCE:
				u.order_move(slots[i])
	for u in _wave_units:
		var met := _unit_in_reach(u)
		if met != null and not _targets_unit(u):
			u.order_attack(met)  # fight units met on the way; back to buildings once it dies
		elif u.is_idle() or not is_instance_valid(u.target) or not u.target.is_alive():
			var t := _nearest_target(u.global_position)
			if t != null:
				u.order_attack(t)

## Nearest visible enemy unit within weapon range + WAVE_ENGAGE_MARGIN of `u`, or null.
func _unit_in_reach(u: Unit) -> Entity:
	var best: Entity = null
	var best_d := INF
	var reach: float = u.def.attack_range + WAVE_ENGAGE_MARGIN
	for e in Game.enemies_of(side):
		if e is Unit and e.is_alive() and Game.is_visible_to(side, e):
			var d: float = u.global_position.distance_to(e.global_position) - e.radius
			if d <= reach and d < best_d:
				best = e
				best_d = d
	return best

## Nearest visible enemy building, else nearest visible enemy unit.
func _nearest_target(from: Vector3) -> Entity:
	var best: Entity = null
	var best_d := INF
	for pass_buildings in [true, false]:
		for e in Game.enemies_of(side):
			if (e is Building) == pass_buildings and e.is_alive() and Game.is_visible_to(side, e):
				var d := from.distance_squared_to(e.global_position)
				if d < best_d:
					best = e
					best_d = d
		if best != null:
			break
	return best

# --- defense --------------------------------------------------------------------------------

func _targets_unit(u: Unit) -> bool:
	return is_instance_valid(u.target) and u.target is Unit and u.target.is_alive()

func _on_building_attacked(attacked_side: int, attacker) -> void:
	if attacked_side != side or not is_instance_valid(attacker) or not _active:
		return
	if not attacker.is_alive() or not Game.is_visible_to(side, attacker):
		return
	var base = _base_position()
	if base == null:
		return
	for u in _combat_units():
		if _targets_unit(u):
			continue  # already fighting a unit; this signal fires on every hit
		var near_base: bool = u.global_position.distance_to(base) <= DEFENSE_RADIUS
		if u in _wave_units and not near_base:
			continue
		u.order_attack(attacker)
