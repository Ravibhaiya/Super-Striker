extends Node3D
class_name StreetBall

## 3D Classic Black-and-White Soft-Clay Football for turn-based slingshot physics.
## Logical 2D pitch coordinates live in `pos2d` (driven by NeonArena) and map
## cleanly onto the 3D XZ pitch plane with authentic 3D rolling spin and squash-stretch.

const PITCH_CENTER := Vector2(640.0, 368.0)
const WORLD_SCALE := 0.02

@export var radius: float = 23.0
@export var mass: float = 0.80
@export var linear_drag: float = 0.68
@export var stop_decel: float = 46.0
@export var max_speed: float = 1860.0

var pos2d: Vector2 = PITCH_CENTER
var prev_pos2d: Vector2 = PITCH_CENTER
var render_pos2d: Vector2 = PITCH_CENTER
var velocity: Vector2 = Vector2.ZERO
var is_goal_scored: bool = false
var last_touch_team: int = -1
var last_touch_athlete: Node = null
var power_surge_team: int = -1
var temp_max_speed: float = 0.0

var _trail_points: Array[Vector2] = []
var _squash: Vector2 = Vector2.ONE
var _squash_vel: Vector2 = Vector2.ZERO
var _hop_y: float = 0.0
var _hop_vel: float = 0.0
var _world_radius: float = 0.46

var _ball_pivot: Node3D = null
var _ball_mesh: MeshInstance3D = null


func _ready() -> void:
	_world_radius = radius * WORLD_SCALE
	_build_3d_ball()
	_sync_3d_transform()


func _build_3d_ball() -> void:
	for child in get_children():
		child.queue_free()

	_ball_pivot = Node3D.new()
	_ball_pivot.name = "BallPivot"
	add_child(_ball_pivot)

	var sphere := SphereMesh.new()
	sphere.radius = _world_radius
	sphere.height = _world_radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12

	var mat := StandardMaterial3D.new()
	var tex: Texture2D = load("res://assets/textures/soccer_ball_bw.png")
	if tex != null:
		mat.albedo_texture = tex
	mat.roughness = 0.44
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	_ball_mesh = MeshInstance3D.new()
	_ball_mesh.name = "BallMesh"
	_ball_mesh.mesh = sphere
	_ball_mesh.material_override = mat
	_ball_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball_pivot.add_child(_ball_mesh)


func capture_prev_pos() -> void:
	prev_pos2d = pos2d


func get_render_pos2d() -> Vector2:
	return render_pos2d


func _sync_3d_transform() -> void:
	position = Vector3(
		(render_pos2d.x - PITCH_CENTER.x) * WORLD_SCALE,
		0.0,
		(render_pos2d.y - PITCH_CENTER.y) * WORLD_SCALE
	)
	if _ball_pivot != null:
		var sy := clampf(_squash.y, 0.70, 1.34)
		var sxz := clampf(_squash.x, 0.70, 1.34)
		_ball_pivot.position = Vector3(0.0, _world_radius * sy + _hop_y, 0.0)
		_ball_pivot.scale = Vector3(sxz, sy, sxz)


func reset_to(pos: Vector2) -> void:
	pos2d = pos
	prev_pos2d = pos
	render_pos2d = pos
	velocity = Vector2.ZERO
	is_goal_scored = false
	last_touch_team = -1
	last_touch_athlete = null
	power_surge_team = -1
	temp_max_speed = 0.0
	_trail_points.clear()
	_squash = Vector2.ONE
	_squash_vel = Vector2.ZERO
	_hop_y = 0.0
	_hop_vel = 0.0
	if _ball_mesh != null:
		_ball_mesh.basis = Basis.IDENTITY
	_sync_3d_transform()


func clear_magic_state() -> void:
	power_surge_team = -1
	temp_max_speed = 0.0


func get_effective_max_speed() -> float:
	return maxf(max_speed, temp_max_speed)


func record_touch(athlete: Node) -> void:
	if athlete == null:
		return
	last_touch_athlete = athlete
	last_touch_team = athlete.team_id


func trigger_impact_squash(_impact_dir: Vector2, strength: float) -> void:
	var s := clampf(strength / 760.0, 0.10, 0.34)
	_squash = Vector2(1.0 + s * 0.90, 1.0 - s * 0.78)
	_squash_vel += Vector2(s * 2.2, -s * 2.2)
	if strength > 340.0 and _hop_y < 0.06:
		_hop_vel = clampf((strength - 300.0) * 0.0055, 1.1, 3.4)


static func apply_friction_vel(vel: Vector2, drag: float, decel: float, max_spd: float, dt: float) -> Vector2:
	var spd_sq := vel.length_squared()
	if spd_sq <= 0.0001:
		return Vector2.ZERO
	var v := vel * exp(-drag * dt)
	var spd := v.length()
	if spd <= 0.001:
		return Vector2.ZERO
	var low_spd_t := clampf(1.0 - spd / 195.0, 0.0, 1.0)
	var eff_decel := decel * (1.0 + low_spd_t * low_spd_t * 1.35)
	var next_spd := maxf(0.0, spd - eff_decel * dt)
	if next_spd < 6.5:
		return Vector2.ZERO
	return v * (minf(next_spd, max_spd) / spd)


func step_friction(dt: float) -> void:
	velocity = apply_friction_vel(velocity, linear_drag, stop_decel, get_effective_max_speed(), dt)


func update_visuals(delta: float, interp_alpha: float = 1.0) -> void:
	render_pos2d = prev_pos2d.lerp(pos2d, clampf(interp_alpha, 0.0, 1.0))
	var spd := velocity.length()
	if spd > 8.0 and _ball_mesh != null:
		# Authentic 3D rolling rotation around axis perpendicular to travel direction in XZ
		var move_dir_3d := Vector3(velocity.x, 0.0, velocity.y).normalized()
		var roll_axis := Vector3.UP.cross(move_dir_3d).normalized()
		if roll_axis.length_squared() > 0.001:
			var roll_angle := (spd * WORLD_SCALE / maxf(_world_radius, 0.05)) * delta
			_ball_mesh.basis = (Basis(roll_axis, roll_angle) * _ball_mesh.basis).orthonormalized()

	# Subtle lively hop physics on hard strikes
	if _hop_y > 0.0 or _hop_vel != 0.0:
		_hop_vel -= 22.0 * delta
		_hop_y += _hop_vel * delta
		if _hop_y <= 0.0:
			_hop_y = 0.0
			if absf(_hop_vel) > 1.2:
				_hop_vel = -_hop_vel * 0.36
				_squash = Vector2(1.12, 0.88)
			else:
				_hop_vel = 0.0

	# Spring-back clay squash and stretch (plus subtle flight stretch at high speed)
	var target_sq := Vector2.ONE
	if spd > 420.0:
		var stretch := clampf((spd - 420.0) / 1100.0, 0.0, 0.14)
		target_sq = Vector2(1.0 + stretch * 0.55, 1.0 - stretch * 0.45)
	var spring_k := 250.0
	var spring_d := 14.5
	_squash_vel += (target_sq - _squash) * spring_k * delta
	_squash_vel *= exp(-spring_d * delta)
	_squash += _squash_vel * delta

	if spd > 210.0 and not is_goal_scored:
		_trail_points.push_front(render_pos2d)
		if _trail_points.size() > 11:
			_trail_points.pop_back()
	elif not _trail_points.is_empty():
		_trail_points.pop_back()

	_sync_3d_transform()


func get_trail_points() -> Array[Vector2]:
	return _trail_points
