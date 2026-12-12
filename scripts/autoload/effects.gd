extends Node
## Visual effects. Milestone 2 only has a minimal move marker; Milestone 3 adds the real effects.

const MARKER_TIME := 0.6

## A flat green ring on the ground at `pos` for MARKER_TIME seconds.
func move_marker(pos: Vector3) -> void:
	var parent: Node = Game.world if is_instance_valid(Game.world) else get_tree().current_scene
	if parent == null:
		return
	var ring := TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.75
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.3, 1.0, 0.4)
	var mi := MeshInstance3D.new()
	mi.mesh = ring
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(1, 0.15, 1)
	parent.add_child(mi)
	mi.global_position = Vector3(pos.x, 0.05, pos.z)
	get_tree().create_timer(MARKER_TIME).timeout.connect(mi.queue_free)
