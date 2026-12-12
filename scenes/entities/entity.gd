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
var selected := false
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
	Game.unregister(self)
	queue_free()
