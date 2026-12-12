class_name Harvester
extends Unit
## Collects ore: drives to the nearest field with ore left, collects one load, brings it to the
## nearest own Refinery's Dock and unloads it for money, then repeats. No weapon.
## A manual move pauses the loop until the next order_harvest; order_stop resumes it (SEEK).

enum HState { SEEK, TO_FIELD, COLLECTING, TO_REFINERY, UNLOADING, WAITING }

const LOAD := 300
const COLLECT_TIME := 6.0
const UNLOAD_TIME := 2.0
const RETRY_TIME := 1.0  # SEEK and WAITING look for a field / refinery this often
const FIELD_REACH := OreField.RADIUS - 1.0  # within this of the field's center counts as there
## Within this of the Dock counts as docked. Larger than two harvester radii, so a second
## harvester can dock next to one that's still unloading instead of waiting for it.
const DOCK_REACH := 2.5
const DUST_EVERY := 0.3  # seconds between dust puffs while driving

var hstate := HState.SEEK
var load := 0  # (shadows the global load(); use ResourceLoader.load in this script)
var field: OreField
var refinery: Building
var paused := false  # true after a manual move, until order_harvest or order_stop
var _timer := 0.0
var _dust_in := 0.0

@onready var _cargo: Array[Node3D] = [$ModelAzure/Cargo, $ModelCrimson/Cargo]

func _ready() -> void:
	super()
	_update_cargo()

## Harvests field `f` (after unloading first if already full).
func order_harvest(f: OreField) -> void:
	paused = false
	if load >= LOAD or f == null or f.is_empty():
		field = f if f != null and not f.is_empty() else null
		if load > 0:
			_go_unload()
		else:
			_seek()
	else:
		_go_field(f)

func order_move(pos: Vector3) -> void:
	paused = true
	super(pos)

func order_stop() -> void:
	super()
	paused = false
	_seek()

## Harvesters can't fight.
func order_attack(_t: Entity) -> void:
	pass

func _physics_process(delta: float) -> void:
	_dust_in -= delta
	if _dust_in <= 0.0 and _safe_velocity.length_squared() > 1.0:
		_dust_in = DUST_EVERY
		Effects.dust(global_position)
	if not paused:
		_tick_loop(delta)
	super(delta)  # Unit moves it (MOVE order) or keeps it still (IDLE, nothing to attack)

func _tick_loop(delta: float) -> void:
	_timer -= delta
	match hstate:
		HState.SEEK:
			if _timer <= 0.0:
				_timer = RETRY_TIME
				var f := field if _field_ok() else _nearest_field()  # stays on its field until it's empty
				if f:
					_go_field(f)
				elif load > 0:
					_go_unload()
		HState.TO_FIELD:
			if not _field_ok():
				_seek()
			elif _flat_dist(global_position, field.global_position) <= FIELD_REACH:
				_end_order()
				hstate = HState.COLLECTING
				_timer = COLLECT_TIME
			elif order == Order.IDLE:  # the move ended short (crowd, stall): keep going
				_drive(field.global_position)
		HState.COLLECTING:
			if not _field_ok():
				_seek()
			elif _timer <= 0.0:
				load += field.take(LOAD - load)
				_update_cargo()
				if load >= LOAD:
					_go_unload()
				else:
					_seek()  # field ran dry: top up at the next one
		HState.TO_REFINERY:
			if not _valid(refinery):
				_go_unload()
			elif _flat_dist(global_position, _dock()) <= DOCK_REACH:
				_end_order()
				hstate = HState.UNLOADING
				_timer = UNLOAD_TIME
			elif order == Order.IDLE:
				_drive(_dock())
		HState.UNLOADING:
			if not _valid(refinery):
				_go_unload()  # keeps the load
			elif _timer <= 0.0:
				Game.sides[side].add_income(load)
				Sfx.play_at(&"unload", global_position)
				load = 0
				_update_cargo()
				_seek()
		HState.WAITING:
			if _timer <= 0.0:
				_go_unload()

func _seek() -> void:
	hstate = HState.SEEK
	_timer = 0.0
	if is_inside_tree():
		_end_order()

func _go_field(f: OreField) -> void:
	field = f
	hstate = HState.TO_FIELD
	_drive(f.global_position)

## Heads for the nearest own refinery, or waits (keeping the load) if there is none.
func _go_unload() -> void:
	refinery = _nearest_refinery()
	if refinery:
		hstate = HState.TO_REFINERY
		_drive(_dock())
	else:
		hstate = HState.WAITING
		_timer = RETRY_TIME
		_end_order()

## Moves without pausing the loop (order_move is the player's manual move).
func _drive(pos: Vector3) -> void:
	super.order_move(pos)

func _dock() -> Vector3:
	return refinery.get_node(^"Dock").global_position

func _field_ok() -> bool:
	return is_instance_valid(field) and not field.is_empty()

func _nearest_field() -> OreField:
	var best: OreField = null
	var best_d := INF
	if Game.map == null:
		return null
	for f in Game.map.ore_fields():
		if not f.is_empty():
			var d := _flat_dist(global_position, f.global_position)
			if d < best_d:
				best_d = d
				best = f
	return best

func _nearest_refinery() -> Building:
	var best: Building = null
	var best_d := INF
	for b in Game.buildings_of(side):
		if b.def.id == &"refinery" and b.is_alive():
			var d := _flat_dist(global_position, b.global_position)
			if d < best_d:
				best_d = d
				best = b
	return best

func _update_cargo() -> void:
	for c in _cargo:
		c.visible = load > 0
