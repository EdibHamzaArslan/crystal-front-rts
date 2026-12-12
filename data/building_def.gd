class_name BuildingDef
extends Resource
## Base (Azure) stats for one building type. Faction modifiers are applied by Stats.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var cost: int
@export var build_time: float
@export var max_hp: float
@export var power: int  # + produced / − used
@export var requires: StringName  # &"" = none
@export var produces: Array[StringName] = []
@export var footprint: Vector2  # meters, X × Z
@export var scene_path: String
@export var buildable: bool = true
