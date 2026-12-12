extends GameMap
## 60×60 m flat test ground (bounds set in arena.tscn). Navigation, ore and blockers come from GameMap.

## Adds an ore field under the arena (so ore_fields() and Game.map see it).
func add_ore(pos: Vector3, amount: int) -> OreField:
	var f: OreField = load("res://scenes/ore/ore_field.tscn").instantiate()
	f.amount = amount
	f.position = pos
	add_child(f)
	return f
