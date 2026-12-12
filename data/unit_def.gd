class_name UnitDef
extends Resource
## Base (Azure) stats for one unit type. Faction modifiers are applied by Stats.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var cost: int
@export var build_time: float
@export var max_hp: float
@export var armor: StringName  # &"infantry" | &"vehicle"
@export var speed: float
@export var attack_range: float
@export var weapon: StringName  # &"bullets" | &"rocket" | &"cannon" | &""
@export var damage: float
@export var reload: float
@export var splash_radius: float
@export var produced_at: StringName
@export var scene_path: String
