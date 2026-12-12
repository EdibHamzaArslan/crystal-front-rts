class_name Defs
## Static registry of all unit, building and faction definitions.

const UNIT_IDS: Array[StringName] = [&"soldier", &"rocket_soldier", &"tank", &"harvester"]
const BUILD_IDS: Array[StringName] = [&"power_plant", &"barracks", &"refinery", &"war_factory"]

static func unit(id: StringName) -> UnitDef:
	return load("res://data/units/%s.tres" % id) as UnitDef

static func building(id: StringName) -> BuildingDef:
	return load("res://data/buildings/%s.tres" % id) as BuildingDef

static func faction(id: StringName) -> FactionDef:
	return load("res://data/factions/%s.tres" % id) as FactionDef

## Unit or building definition for `id`.
static func def_of(id: StringName) -> Resource:
	if id in UNIT_IDS:
		return unit(id)
	return building(id)
