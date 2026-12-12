class_name Stats
## Applies faction modifiers to a UnitDef or BuildingDef.

static func cost(def: Resource, f: FactionDef) -> int:
	return snappedi(roundi(def.cost * f.cost_mul), 5)

static func build_time(def: Resource, f: FactionDef) -> float:
	return def.build_time * f.time_mul

static func max_hp(def: Resource, f: FactionDef) -> float:
	return def.max_hp * f.hp_mul

static func speed(def: UnitDef, f: FactionDef) -> float:
	return def.speed * f.speed_mul
