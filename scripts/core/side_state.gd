class_name SideState
extends RefCounted
## Money, power, buildings and stats for one side. Pure rules, no scene access.

signal money_changed(money: int)
signal power_changed()

var index: int
var faction: FactionDef
var money: int
var power_produced := 0
var power_used := 0
var building_counts := {}  # StringName -> int
var build_slot := ProductionQueue.new(1, true)  # one building in progress (or READY) at a time
var units_built := 0
var units_lost := 0
var buildings_destroyed := 0
var total_income := 0
var total_spent := 0

func _init(p_index: int, p_faction: FactionDef, p_money: int) -> void:
	index = p_index
	faction = p_faction
	money = p_money

func can_afford(amount: int) -> bool:
	return money >= amount

func spend(amount: int) -> bool:
	if not can_afford(amount):
		return false
	money -= amount
	total_spent += amount
	money_changed.emit(money)
	return true

## Gives money back from a cancel. Not counted as income.
func refund(amount: int) -> void:
	money += amount
	total_spent -= amount
	money_changed.emit(money)

func add_income(amount: int) -> void:
	money += amount
	total_income += amount
	money_changed.emit(money)

func add_building(def: BuildingDef) -> void:
	building_counts[def.id] = count(def.id) + 1
	_apply_power(def, 1)

func remove_building(def: BuildingDef) -> void:
	if count(def.id) == 0:
		return
	building_counts[def.id] = count(def.id) - 1
	_apply_power(def, -1)

func _apply_power(def: BuildingDef, sign: int) -> void:
	if def.power > 0:
		power_produced += def.power * sign
	else:
		power_used -= def.power * sign
	power_changed.emit()

func count(id: StringName) -> int:
	return building_counts.get(id, 0)

## UnitDef: its factory exists. BuildingDef: its required building exists (or it needs none).
func meets_requirement(def: Resource) -> bool:
	if def is UnitDef:
		return count(def.produced_at) > 0
	return def.requires == &"" or count(def.requires) > 0

func is_low_power() -> bool:
	return power_used > power_produced

func production_speed() -> float:
	return 0.5 if is_low_power() else 1.0

func has_any_building() -> bool:
	for id in building_counts:
		if building_counts[id] > 0:
			return true
	return false
