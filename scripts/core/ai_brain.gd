class_name AIBrain
extends RefCounted
## The computer opponent's decisions as pure rules: what to build, which unit counters the
## enemy, and when to launch an attack wave. No scene access.

const BUILD_ORDER: Array[StringName] = [&"power_plant", &"refinery", &"barracks", &"power_plant", &"war_factory", &"refinery"]
const COMBAT_UNITS: Array[StringName] = [&"soldier", &"rocket_soldier", &"tank"]
const COUNTERS := {&"tank": &"rocket_soldier", &"rocket_soldier": &"soldier", &"soldier": &"tank"}
const POWER_MARGIN := 40
const WAVE_BASE := 2500.0
const WAVE_GROWTH := 1.25
const FIRST_WAVE_TIME := 330.0
const STALL_TIME := 90.0  # income flat this long means the ore ran out; the army is then sent anyway

var _cycle := 0  # position in the soldier / rocket soldier / tank rotation

## The first build-order entry the side still lacks (counting repeats), skipping entries whose
## required building is missing. After the list: a power plant if the power margin is thin.
func next_building(s: SideState) -> StringName:
	var needed := {}
	for id in BUILD_ORDER:
		needed[id] = needed.get(id, 0) + 1
		if s.count(id) < needed[id] and s.meets_requirement(Defs.building(id)):
			return id
	if s.power_produced - s.power_used < POWER_MARGIN and s.meets_requirement(Defs.building(&"power_plant")):
		return &"power_plant"
	return &""

func harvesters_wanted(s: SideState) -> int:
	return 2 * s.count(&"refinery")

## True when the side has fewer harvesters than it wants (`have` includes queued ones) and
## could build one. The AI reserves the harvester's price before buying army, so losses are replaced first.
func needs_harvester(s: SideState, have: int) -> bool:
	return have < harvesters_wanted(s) and s.meets_requirement(Defs.unit(&"harvester"))

## Counter to the enemy's most numerous combat type. If that unit can't be built or there is no
## enemy army, rotates through the buildable combat units. &"" if nothing is buildable.
func choose_unit(enemy_counts: Dictionary, s: SideState) -> StringName:
	var top := &""
	var top_n := 0
	for id in COMBAT_UNITS:
		if enemy_counts.get(id, 0) > top_n:
			top = id
			top_n = enemy_counts[id]
	if top != &"" and s.meets_requirement(Defs.unit(COUNTERS[top])):
		return COUNTERS[top]
	for i in COMBAT_UNITS.size():
		var id := COMBAT_UNITS[(_cycle + i) % COMBAT_UNITS.size()]
		if s.meets_requirement(Defs.unit(id)):
			_cycle = (_cycle + i + 1) % COMBAT_UNITS.size()
			return id
	return &""

func wave_threshold(wave: int) -> int:
	return int(WAVE_BASE * pow(WAVE_GROWTH, wave))

## Attack once the army is worth the wave's threshold; the first wave also goes after FIRST_WAVE_TIME,
## and, from FIRST_WAVE_TIME on, any non-empty army goes once income has been flat for STALL_TIME.
func should_attack(army_value: int, wave: int, elapsed: float, income_stalled_for := 0.0) -> bool:
	if army_value >= wave_threshold(wave):
		return true
	if army_value > 0 and elapsed >= FIRST_WAVE_TIME and income_stalled_for >= STALL_TIME:
		return true
	return wave == 0 and elapsed >= FIRST_WAVE_TIME and army_value > 0
