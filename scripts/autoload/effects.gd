extends Node
## Visual effects: tracers, rocket trails, muzzle flashes, explosions, scorch marks, dust and
## the move marker. Everything is a small one-shot node under Game.world that frees itself
## (scorch marks fade out after SCORCH_TIME); with no Game.world the effects are no-ops.

const MARKER_TIME := 0.6
const TRACER_TIME := 0.08
const FLASH_TIME := 0.06
const ROCKET_SPEED := 40.0
const SCORCH_TIME := 30.0
const SCORCH_FADE := 5.0

var _mats := {}  # Color -> unshaded StandardMaterial3D, shared between effects

## Fires the visuals for one shot: muzzle flash at `from`, then a tracer (bullets), a rocket
## trail (rocket) or a tracer plus a small explosion at `to` (cannon).
func shot(from: Vector3, to: Vector3, weapon: StringName) -> void:
	var parent := _world()
	if parent == null:
		return
	_flash(parent, from)
	match weapon:
		&"bullets":
			_tracer(parent, from, to, Color(1.0, 0.95, 0.6), 0.04)
		&"rocket":
			_rocket(parent, from, to)
		&"cannon":
			_tracer(parent, from, to, Color(1.0, 0.7, 0.3), 0.09)
			explosion(to, false)

## A one-shot burst of fire and smoke at `pos`.
func explosion(pos: Vector3, large: bool) -> void:
	var parent := _world()
	if parent == null:
		return
	var life := 0.9 if large else 0.5
	var p := _burst(14 if large else 6, life, Color(1.0, 0.55, 0.15), 1.1 if large else 0.5,
			6.0 if large else 3.5, 0.0)
	_place(parent, p, pos)
	_free_after(p, life + 0.3)
	var f := _ball(Color(1.0, 0.85, 0.4), 1.6 if large else 0.7)  # brief fireball
	_place(parent, f, pos + Vector3(0, 0.5, 0))
	_free_after(f, 0.15)

## A dark disc on the ground that fades out after SCORCH_TIME seconds.
func scorch(pos: Vector3, size: float) -> void:
	var parent := _world()
	if parent == null:
		return
	var disc := CylinderMesh.new()
	disc.top_radius = size
	disc.bottom_radius = size
	disc.height = 0.02
	disc.radial_segments = 12
	disc.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(parent, mi, Vector3(pos.x, 0.03, pos.z))
	var tw := mi.create_tween()
	tw.tween_interval(SCORCH_TIME - SCORCH_FADE)
	tw.tween_property(mat, "albedo_color:a", 0.0, SCORCH_FADE)
	tw.tween_callback(mi.queue_free)

## A small puff of dust, e.g. behind a moving harvester.
func dust(pos: Vector3) -> void:
	var parent := _world()
	if parent == null:
		return
	var p := _burst(4, 0.6, Color(0.6, 0.5, 0.35, 0.6), 0.35, 0.8, -0.3)
	_place(parent, p, Vector3(pos.x, 0.1, pos.z))
	_free_after(p, 0.9)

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
	get_tree().create_timer(MARKER_TIME, false).timeout.connect(mi.queue_free)

# --- internals ---

func _world() -> Node3D:
	return Game.world if is_instance_valid(Game.world) else null

func _place(parent: Node, n: Node3D, pos: Vector3) -> void:
	parent.add_child(n)
	n.global_position = pos

func _free_after(n: Node, secs: float) -> void:
	get_tree().create_timer(secs, false).timeout.connect(n.queue_free)

func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[c] = m
	return _mats[c]

func _ball(c: Color, radius: float) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 8
	s.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = _mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _flash(parent: Node, pos: Vector3) -> void:
	var f := _ball(Color(1.0, 0.9, 0.5), 0.18)
	_place(parent, f, pos)
	_free_after(f, FLASH_TIME)

## A thin bright line from `from` to `to`, visible for TRACER_TIME.
func _tracer(parent: Node, from: Vector3, to: Vector3, c: Color, width: float) -> void:
	var d := to - from
	var len := d.length()
	if len < 0.01:
		return
	var box := BoxMesh.new()
	box.size = Vector3(width, width, len)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(parent, mi, from + d * 0.5)
	mi.look_at(to, Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
	_free_after(mi, TRACER_TIME)

## A rocket that flies from `from` to `to` leaving a smoke trail.
func _rocket(parent: Node, from: Vector3, to: Vector3) -> void:
	var r := _ball(Color(1.0, 0.8, 0.3), 0.12)
	var trail := _burst(10, 0.4, Color(0.7, 0.7, 0.7, 0.7), 0.2, 0.3, 0.0, false)
	r.add_child(trail)
	_place(parent, r, from)
	var t := maxf(from.distance_to(to) / ROCKET_SPEED, 0.05)
	var tw := r.create_tween()
	tw.tween_property(r, "global_position", to, t)
	tw.tween_callback(func(): trail.emitting = false)
	tw.tween_interval(0.5)  # lets the trail's last puffs fade
	tw.tween_callback(r.queue_free)
	_explosion_later(to, t)

## Delayed rocket impact; pausing holds the timer and a restarted match (new world) drops it.
func _explosion_later(pos: Vector3, secs: float) -> void:
	var w := _world()
	var wid := w.get_instance_id() if w != null else 0  # id, not the node: a freed capture errors
	get_tree().create_timer(secs, false).timeout.connect(func():
		if wid != 0 and is_instance_valid(Game.world) and Game.world.get_instance_id() == wid:
			explosion(pos, false))

## Small particle emitter: `amount` puffs of `c` over `life` seconds, `speed` m/s outward.
func _burst(amount: int, life: float, c: Color, size: float, speed: float, gravity: float,
		one_shot := true) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, gravity, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color = c
	var q := SphereMesh.new()
	q.radius = size * 0.5
	q.height = size
	q.radial_segments = 6
	q.rings = 3
	q.material = _mat(c)
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = one_shot
	p.explosiveness = 0.9 if one_shot else 0.0
	p.process_material = pm
	p.draw_pass_1 = q
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	return p
