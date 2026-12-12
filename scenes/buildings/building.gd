class_name Building
extends Entity
## A placed structure: counts toward its side's buildings and power, carves the navmesh,
## and (factories) trains units from its own queue.

const QUEUE_MAX := 5

var queue: ProductionQueue  # null unless def.produces has entries
var rally_point: Vector3
var _rally_n := 0  # units sent to the rally point so far; spreads them around it
var _last_attacker: Entity

## Call before adding to the tree. Radius is half the shorter footprint side, so units' range
## checks (center distance minus radius) reach the building's edge.
func setup(p_side: int, p_def: Resource) -> void:
	super(p_side, p_def)
	radius = minf(def.footprint.x, def.footprint.y) / 2.0
	if not def.produces.is_empty():
		queue = ProductionQueue.new(QUEUE_MAX, false)

func _enter_tree() -> void:
	if def != null:  # a scene instanced without setup (e.g. a placement ghost) isn't a building
		super()

func _ready() -> void:
	if def == null:
		set_process(false)
		return
	var out: Vector3 = $Exit.global_position - global_position
	out.y = 0.0
	rally_point = $Exit.global_position + out.normalized() * 4.0  # clear of the spawn point
	Game.sides[side].add_building(def)
	if Game.map:
		Game.map.request_rebake()
	if def.id == &"refinery":
		_spawn_free_harvester.call_deferred()

func footprint() -> Rect2:
	return PlacementRules.footprint_rect(global_position, def.footprint)

## True for a living factory whose queue can take another unit.
func has_room() -> bool:
	return queue != null and is_alive() and queue.size() < QUEUE_MAX

func set_rally(p: Vector3) -> void:
	rally_point = p

## Rally point for the next unit: the first goes to the point itself, the rest to a 3x3 grid around it.
func _next_rally_slot() -> Vector3:
	var grid := SelectionRules.spread(rally_point, 9)
	var i := _rally_n % 9
	_rally_n += 1
	return grid[4] if i == 0 else grid[i - 1 if i <= 4 else i]

func _process(delta: float) -> void:
	if queue == null or _dead:
		return
	for d in queue.tick(delta, Game.sides[side].production_speed()):
		var u := Game.spawn_unit(d.id, side, _nav_point($Exit.global_position))
		if not u is Harvester:  # a harvester goes straight to work instead of the rally point
			u.order_move(_next_rally_slot())
		Game.sides[side].units_built += 1
		if side == 0:  # the player's side (HUD.SIDE)
			Sfx.ui(&"unit_ready")

func take_damage(amount: float, attacker: Entity) -> void:
	if _dead:
		return
	_last_attacker = attacker
	Game.building_attacked.emit(side, attacker)
	super(amount, attacker)

func ring_radius() -> float:
	return def.footprint.length() * 0.5 if def else radius

func _die() -> void:
	Game.sides[side].remove_building(def)
	if queue != null:  # queued units are paid for but will never be built: refund, newest first
		while queue.size() > 0:
			Game.sides[side].refund(queue.cancel(queue.size() - 1))
	if is_instance_valid(_last_attacker) and _last_attacker.side != side:
		Game.sides[_last_attacker.side].buildings_destroyed += 1
	if Game.map:
		Game.map.request_rebake()
	super()

## Large explosion, scorch mark and sound (instead of the unit death effect).
func _death_fx() -> void:
	var c := global_position
	Effects.explosion(c + Vector3(0, 1.0, 0), true)
	Effects.scorch(c, def.footprint.length() * 0.45)
	Sfx.play_at(&"explosion_large", c)

## A new refinery comes with one free harvester at its Dock.
func _spawn_free_harvester() -> void:
	if _dead:
		return
	Game.spawn_unit(&"harvester", side, _nav_point($Dock.global_position))

## Closest navmesh point to `p`, so a boxed-in exit never puts a unit inside geometry.
func _nav_point(p: Vector3) -> Vector3:
	var rid: RID = get_world_3d().navigation_map
	if Game.map:
		rid = Game.map.nav.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(rid) == 0:
		return p  # no navmesh yet
	return NavigationServer3D.map_get_closest_point(rid, p)
