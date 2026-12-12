@tool
class_name Obstacle
extends StaticBody3D
## A navmesh-blocking map obstacle. Builds its low-poly meshes and box collider from `kind` and `size`.

enum Kind { TREES, ROCKS, POND, RIDGE }

@export var kind: Kind = Kind.TREES
@export var size := Vector2(6, 6)  # footprint, meters (X × Z)
@export var seed := 0

const HEIGHT := {Kind.TREES: 4.0, Kind.ROCKS: 2.0, Kind.POND: 1.0, Kind.RIDGE: 1.6}

func _ready() -> void:
	collision_layer = 1 << 4  # layer 5: obstacles
	collision_mask = 0
	add_to_group("navmesh_source")
	if get_child_count() == 0:
		_build()

func footprint() -> Rect2:
	return PlacementRules.footprint_rect(global_position, size)

func _build() -> void:
	var h: float = HEIGHT[kind]
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, h, size.y)
	col.shape = box
	col.position.y = h / 2.0
	add_child(col)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	match kind:
		Kind.TREES: _build_trees(rng)
		Kind.ROCKS: _build_rocks(rng)
		Kind.POND: _build_pond()
		Kind.RIDGE: _build_ridge(h)

func _random_point(rng: RandomNumberGenerator, margin: float) -> Vector3:
	return Vector3(rng.randf_range(-size.x / 2 + margin, size.x / 2 - margin), 0,
			rng.randf_range(-size.y / 2 + margin, size.y / 2 - margin))

func _build_trees(rng: RandomNumberGenerator) -> void:
	var n := clampi(int(size.x * size.y / 9.0), 3, 14)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.15; trunk.bottom_radius = 0.2; trunk.height = 0.8; trunk.radial_segments = 6
	for i in n:
		var p := _random_point(rng, 1.0)
		FlatMaterials.add_mesh(self, trunk, Color("6b4a2b"), p + Vector3(0, 0.4, 0))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(0.9, 1.4)
		cone.height = rng.randf_range(2.4, 3.6)
		cone.radial_segments = 7
		cone.rings = 1
		var green := Color("3f7d3a").lerp(Color("2d5e2c"), rng.randf())
		var mi := FlatMaterials.add_mesh(self, cone, green, p + Vector3(0, 0.8 + cone.height / 2, 0))
		mi.rotation.y = rng.randf() * TAU

func _build_rocks(rng: RandomNumberGenerator) -> void:
	var n := clampi(int(size.x * size.y / 6.0), 2, 6)
	for i in n:
		var s := SphereMesh.new()
		var r := rng.randf_range(0.8, 1.4)
		s.radius = r; s.height = r * 1.6; s.radial_segments = 6; s.rings = 3
		var mi := FlatMaterials.add_mesh(self, s, Color("8a8a84").lerp(Color("6e6e6a"), rng.randf()),
				_random_point(rng, r) + Vector3(0, r * 0.5, 0))
		mi.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf()) * 0.6

func _build_pond() -> void:
	var sand := CylinderMesh.new()
	sand.top_radius = 0.5; sand.bottom_radius = 0.5; sand.height = 0.04; sand.radial_segments = 10
	FlatMaterials.add_mesh(self, sand, Color("c9b27a"), Vector3(0, 0.02, 0)).scale = Vector3(size.x + 1.5, 1, size.y + 1.5)
	var water := CylinderMesh.new()
	water.top_radius = 0.5; water.bottom_radius = 0.5; water.height = 0.06; water.radial_segments = 10
	FlatMaterials.add_mesh(self, water, Color("3d7fb8"), Vector3(0, 0.05, 0)).scale = Vector3(size.x, 1, size.y)

func _build_ridge(h: float) -> void:
	var prism := PrismMesh.new()
	var along_x := size.x >= size.y
	prism.size = Vector3(size.y if along_x else size.x, h, size.x if along_x else size.y)
	var mi := FlatMaterials.add_mesh(self, prism, Color("7d7a52"), Vector3(0, h / 2, 0))
	if along_x:
		mi.rotation.y = PI / 2
