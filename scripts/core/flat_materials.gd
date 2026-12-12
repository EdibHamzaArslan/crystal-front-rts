class_name FlatMaterials
## Shared flat-colored materials for the low-poly look (one material per color).

static var _cache := {}

static func get_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		_cache[key] = m
	return _cache[key]

## Adds a MeshInstance3D child with a flat color and returns it.
static func add_mesh(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = get_mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi
