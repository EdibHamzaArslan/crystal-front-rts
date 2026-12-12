class_name Entity
extends Node3D
## Anything with a side and hit points: units and buildings.

signal died(e: Entity)
signal damaged(e: Entity, attacker: Entity)

@export var radius := 0.5
var side := 0
var def: Resource
var hp := 1.0
var max_hp := 1.0
var selected := false:  # set by PlayerInput; shows a ring on the ground
	set(v):
		selected = v
		_show_ring(v)
var _ring: MeshInstance3D
static var _ring_mat: StandardMaterial3D
var _dead := false

## Call before adding to the tree. Applies faction stats and team color.
func setup(p_side: int, p_def: Resource) -> void:
	side = p_side
	def = p_def
	max_hp = Stats.max_hp(def, faction())
	hp = max_hp
	var mat := FlatMaterials.get_mat(faction().color)
	for m in find_children("*", "MeshInstance3D", true, false):
		if m.is_in_group(&"team_color"):
			m.material_override = mat

func faction() -> FactionDef:
	return Game.sides[side].faction

func _enter_tree() -> void:
	Game.register(self)

func _exit_tree() -> void:
	Game.unregister(self)

## Radius of the selection ring and the width basis of the health bar.
func ring_radius() -> float:
	return radius

func _show_ring(on: bool) -> void:
	if on and _ring == null:
		var r := ring_radius()
		var torus := TorusMesh.new()
		torus.inner_radius = r
		torus.outer_radius = r + clampf(r * 0.08, 0.08, 0.3)
		torus.rings = 32
		torus.ring_segments = 4
		if _ring_mat == null:
			_ring_mat = StandardMaterial3D.new()
			_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_ring_mat.albedo_color = Color(0.45, 1.0, 0.45)
		_ring = MeshInstance3D.new()
		_ring.name = "SelectionRing"
		_ring.mesh = torus
		_ring.material_override = _ring_mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.position.y = 0.06
		_ring.scale.y = 0.15  # a flat band on the ground
		add_child(_ring)
	if _ring != null:
		_ring.visible = on

func armor() -> StringName:
	return def.armor if def is UnitDef else &"building"

func take_damage(amount: float, attacker: Entity) -> void:
	if _dead:
		return
	hp = maxf(hp - amount, 0.0)
	damaged.emit(self, attacker)
	if hp <= 0.0:
		_die()

func is_alive() -> bool:
	return not _dead

func _die() -> void:
	_dead = true
	died.emit(self)
	Game.entity_died.emit(self)
	_death_fx()
	Game.unregister(self)
	queue_free()

## Explosion and sound on death. Units get a small one; Building overrides this.
func _death_fx() -> void:
	Effects.explosion(global_position + Vector3(0, 0.5, 0), false)
	Sfx.play_at(&"explosion_small", global_position)
