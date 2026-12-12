class_name Unit
extends Entity
## A mobile unit: moves on the navmesh, auto-targets when idle, obeys move/attack/stop orders.

signal fired(u: Unit, at: Vector3, weapon: StringName)

enum Order { IDLE, MOVE, ATTACK }

const LEASH := 15.0
const SCAN_INTERVAL := 0.25
const REPATH_DIST := 1.0
## A move order ends if the remaining path gets no STALL_DIST shorter within STALL_TIME
## (e.g. a crowded destination where avoidance keeps it jostling). Path length, not straight-line
## distance, so walking around an obstacle still counts as progress.
const STALL_TIME := 1.5
const STALL_DIST := 0.3

var order := Order.IDLE
var target: Entity
var guard_pos: Vector3
var speed := 1.0

@onready var agent: NavigationAgent3D = $Agent
var _turret: Node3D
var _cooldown := 0.0
var _scan_timer := 0.0
var _safe_velocity := Vector3.ZERO
var _stall_time := 0.0
var _stall_best := INF  # shortest remaining path length so far

func setup(p_side: int, p_def: Resource) -> void:
	super(p_side, p_def)
	speed = Stats.speed(def, faction())
	var crimson := faction().id == &"crimson"
	$ModelAzure.visible = not crimson
	$ModelCrimson.visible = crimson
	_turret = get_node_or_null(^"ModelCrimson/Turret" if crimson else ^"ModelAzure/Turret")

func _ready() -> void:
	global_position.y = 0.0  # units live on the ground plane; the agent's path_height_offset assumes it
	guard_pos = global_position
	agent.radius = radius
	agent.max_speed = speed
	agent.velocity_computed.connect(func(v: Vector3): _safe_velocity = v)
	agent.target_position = global_position

func order_move(pos: Vector3) -> void:
	order = Order.MOVE
	target = null
	agent.target_position = pos
	_stall_time = 0.0
	_stall_best = INF

func order_attack(t: Entity) -> void:
	order = Order.ATTACK
	target = t

func order_stop() -> void:
	_end_order()

func is_idle() -> bool:
	return order == Order.IDLE

## Goes idle where it stands. Used when an order ends by itself; order_stop() is the player's X.
func _end_order() -> void:
	order = Order.IDLE
	target = null
	_hold_here()

## Center distance minus the target's radius is within weapon range.
func in_range(t: Entity) -> bool:
	return _flat_dist(global_position, t.global_position) - t.radius <= def.attack_range

func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_scan_timer -= delta
	var moving := false
	match order:
		Order.MOVE:
			if agent.is_navigation_finished() or _stalled(delta):
				_end_order()
			else:
				moving = true
		Order.ATTACK:
			if not _valid(target):
				_end_order()  # go idle; the idle scan re-acquires
			else:
				moving = _engage(target)
		Order.IDLE:
			moving = _idle()
	if moving:
		_steer(delta)
	else:
		agent.velocity = Vector3.ZERO
		_safe_velocity = Vector3.ZERO

## Idle: auto-target enemies in range, chase within the leash, otherwise return to guard_pos.
func _idle() -> bool:
	if not _valid(target):
		target = null
	if target and (_flat_dist(target.global_position, guard_pos) > LEASH + def.attack_range
			or _flat_dist(global_position, guard_pos) > LEASH):
		target = null
	if target == null and def.attack_range > 0.0 and _scan_timer <= 0.0:
		_scan_timer = SCAN_INTERVAL
		target = _nearest_enemy_in_range()
	if target:
		return _engage(target)
	if _flat_dist(global_position, guard_pos) > 1.0:
		_set_destination(guard_pos)
		return true
	return false

## Fires at t if in range, otherwise moves toward it. Returns true while moving.
func _engage(t: Entity) -> bool:
	if in_range(t):
		_aim_at(t.global_position)
		if _cooldown <= 0.0:
			_fire(t)
		return false
	_set_destination(t.global_position)
	return true

func _fire(t: Entity) -> void:
	_cooldown = def.reload
	var at := t.global_position
	fired.emit(self, at, def.weapon)
	var lift := Vector3(0, 0.8, 0)
	Effects.shot(global_position + lift, at + lift, def.weapon)
	Sfx.play_at(Sfx.weapon_sound(def.weapon), global_position)
	t.take_damage(CombatRules.damage(def.weapon, t.armor(), def.damage), self)
	if def.splash_radius > 0.0:
		for e in Game.enemies_of(side):
			if e != t and e.is_alive() and _flat_dist(e.global_position, at) <= def.splash_radius:
				e.take_damage(CombatRules.damage(def.weapon, e.armor(), def.damage) * CombatRules.SPLASH_FRACTION, self)

func _nearest_enemy_in_range() -> Entity:
	var best: Entity = null
	var best_d := INF
	for e in Game.enemies_of(side):
		if e.is_alive() and Game.is_visible_to(side, e) and in_range(e):
			var d := _flat_dist(global_position, e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best

func _set_destination(pos: Vector3) -> void:
	if _flat_dist(agent.target_position, pos) > REPATH_DIST or agent.is_navigation_finished():
		agent.target_position = pos

func _steer(delta: float) -> void:
	var next := agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	agent.velocity = dir.normalized() * speed if dir.length() > 0.01 else Vector3.ZERO
	var v := Vector3(_safe_velocity.x, 0.0, _safe_velocity.z)
	if v.length() > 0.05:
		global_position += v * delta
		look_at(global_position + v, Vector3.UP)
		if _turret:
			_turret.rotation = Vector3.ZERO

func _aim_at(at: Vector3) -> void:
	var flat := Vector3(at.x, global_position.y, at.z)
	if flat.distance_to(global_position) < 0.01:
		return
	if _turret:
		_turret.look_at(Vector3(at.x, _turret.global_position.y, at.z), Vector3.UP)
	else:
		look_at(flat, Vector3.UP)

func _hold_here() -> void:
	guard_pos = global_position
	if is_inside_tree():
		agent.target_position = global_position

func _stalled(delta: float) -> bool:
	var d := _remaining_path()
	if d < _stall_best - STALL_DIST:
		_stall_best = d
		_stall_time = 0.0
		return false
	_stall_time += delta
	return _stall_time >= STALL_TIME

func _remaining_path() -> float:
	var path := agent.get_current_navigation_path()
	var i := agent.get_current_navigation_path_index()
	if i >= path.size():
		return _flat_dist(global_position, agent.target_position)
	var total := _flat_dist(global_position, path[i])
	for k in range(i, path.size() - 1):
		total += _flat_dist(path[k], path[k + 1])
	return total

func _valid(t) -> bool:  # untyped: t may already be freed
	return is_instance_valid(t) and t.is_alive()

static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
