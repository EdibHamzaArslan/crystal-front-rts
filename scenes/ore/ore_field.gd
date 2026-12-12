@tool
class_name OreField
extends Node3D
## A finite field of yellow ore crystals. Crystals shrink and disappear as it empties.

const RADIUS := 6.0
const CRYSTALS := 16

@export var amount := 10000
var initial: int
var _crystals: Array[MeshInstance3D] = []

func _ready() -> void:
	initial = amount
	add_to_group("ore_fields")
	_build()
	_update_visual()

## Removes up to max_amount ore and returns how much was taken.
func take(max_amount: int) -> int:
	var n := mini(max_amount, amount)
	amount -= n
	_update_visual()
	return n

func is_empty() -> bool:
	return amount <= 0

func footprint() -> Rect2:
	return Rect2(global_position.x - RADIUS, global_position.z - RADIUS, RADIUS * 2, RADIUS * 2)

func _build() -> void:
	var body := StaticBody3D.new()
	body.name = "Hitbox"
	body.collision_layer = 1 << 3  # layer 4: ore
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS; cyl.height = 1.0
	col.shape = cyl
	col.position.y = 0.5
	body.add_child(col)
	add_child(body)
	var patch := CylinderMesh.new()
	patch.top_radius = RADIUS + 1.0; patch.bottom_radius = RADIUS + 1.0; patch.height = 0.04; patch.radial_segments = 12
	FlatMaterials.add_mesh(self, patch, Color("9a7b4f"), Vector3(0, 0.02, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in CRYSTALS:
		var c := CylinderMesh.new()
		c.top_radius = 0.12
		c.bottom_radius = rng.randf_range(0.35, 0.6)
		c.height = rng.randf_range(1.0, 2.0)
		c.radial_segments = 8
		c.rings = 1
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * (RADIUS - 1.0)
		var mi := FlatMaterials.add_mesh(self, c, Color("f2c94c").lerp(Color("e0a82e"), rng.randf()),
				Vector3(cos(a) * d, 0, sin(a) * d))
		mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		mi.set_meta("h", c.height)
		_crystals.append(mi)

func _update_visual() -> void:
	if _crystals.is_empty():
		return
	var frac := 0.0 if initial <= 0 else clampf(float(amount) / initial, 0.0, 1.0)
	var shown := ceili(frac * CRYSTALS)
	var s := lerpf(0.45, 1.0, frac)
	for i in _crystals.size():
		var mi := _crystals[i]
		mi.visible = i < shown
		mi.scale = Vector3.ONE * s
		mi.position.y = mi.get_meta("h") * s / 2.0
