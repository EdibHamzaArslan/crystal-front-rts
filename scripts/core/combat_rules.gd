class_name CombatRules
## Weapon vs armor damage multipliers (spec §5.3).

const MULT := {
	&"bullets": {&"infantry": 1.0, &"vehicle": 0.25, &"building": 0.2},
	&"rocket": {&"infantry": 0.3, &"vehicle": 2.0, &"building": 1.0},
	&"cannon": {&"infantry": 1.25, &"vehicle": 0.8, &"building": 1.2},
}
## Cannon splash deals this fraction of the main hit to other enemies (plan decision).
const SPLASH_FRACTION := 0.5

static func damage(weapon: StringName, armor: StringName, base: float) -> float:
	return base * MULT.get(weapon, {}).get(armor, 0.0)
