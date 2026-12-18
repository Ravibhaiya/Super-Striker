extends Node3D
class_name StreetAthlete

## Sculpted 3D Soft-Clay Bobblehead Disc for Turn-Based Slingshot Football.
## All 4 players on a team share an identical visual design and physical profile.

const PITCH_CENTER := Vector2(640.0, 368.0)
const WORLD_SCALE := 0.02

@export var team_id: int = 0 # 0 = Player Team (attacks right), 1 = Rival Team (attacks left)
@export var squad_index: int = 0 # 0..3 within team (used only for kickoff slot & idle phase offset)
@export var body_radius: float = 36.0
@export var disc_mass: float = 3.4
@export var linear_drag: float = 1.54
@export var stop_decel: float = 76.0
@export var max_launch_speed: float = 1160.0

# Logical 2D pitch coordinates & physics state (stepped by NeonArena)
var pos2d: Vector2 = PITCH_CENTER
var prev_pos2d: Vector2 = PITCH_CENTER
var render_pos2d: Vector2 = PITCH_CENTER
var velocity: Vector2 = Vector2.ZERO
var facing_dir: Vector2 = Vector2.RIGHT

# Turn-based aiming state
var has_aim: bool = false
var is_manual_aim: bool = false
var aim_velocity: Vector2 = Vector2.ZERO
var is_being_dragged: bool = false
var drag_pull_vec: Vector2 = Vector2.ZERO
var ai_intent: int = 0
var ai_intent_target: Vector2 = Vector2.ZERO

# 3D Bobblehead spring-damper & clay squash-and-stretch state
var _bobble_tilt: Vector2 = Vector2.ZERO
var _bobble_vel: Vector2 = Vector2.ZERO
var _squash: Vector2 = Vector2.ONE
var _squash_vel: Vector2 = Vector2.ZERO
var _body_lean: float = 0.0
var _pulse_time: float = 0.0
var _celebrate_timer: float = 0.0
var _celebrate_happy: bool = true
var _trail_points: Array[Vector2] = []

var _team_color: Color = Color("#74BEE0")
var _accent_color: Color = Color("#F6D472")
var _world_radius: float = 0.72

# Base stats & temporary magical item buff state
var _base_body_radius: float = 36.0
var _base_disc_mass: float = 3.4
var _base_max_launch_speed: float = 1160.0
var _base_linear_drag: float = 1.54
var active_magic_item: int = MagicItems.ItemType.NONE
var frost_chilled: bool = false
var shockwave_armed: bool = false
var _magic_scale: float = 1.0
var _target_magic_scale: float = 1.0

# 3D visual nodes
var _puck_pivot: Node3D = null
var _body_pivot: Node3D = null
var _head_pivot: Node3D = null
var _halo_mesh: MeshInstance3D = null
var _halo_mat: StandardMaterial3D = null
var _magic_aura_mesh: MeshInstance3D = null
var _magic_aura_mat: StandardMaterial3D = null
var _frost_aura_mesh: MeshInstance3D = null
var _frost_aura_mat: StandardMaterial3D = null


func _ready() -> void:
	_base_body_radius = body_radius
	_base_disc_mass = disc_mass
	_base_max_launch_speed = max_launch_speed
	_base_linear_drag = linear_drag
	facing_dir = Vector2.RIGHT if team_id == 0 else Vector2.LEFT
	_world_radius = body_radius * WORLD_SCALE
	_setup_visuals()
	_sync_3d_transform()


func setup_team_visuals() -> void:
	_world_radius = body_radius * WORLD_SCALE
	_setup_visuals()


static var _shared_meshes: Dictionary = {}
static var _shared_common_mats: Dictionary = {}
static var _shared_team_mats: Dictionary = {}


static func _make_clay_mat(col: Color, rough: float = 0.52) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.24
	return m


static func _get_shared_meshes(r: float) -> Dictionary:
	var key := int(roundf(r * 1000.0))
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var halo_torus := TorusMesh.new()
	halo_torus.inner_radius = r * 1.04
	halo_torus.outer_radius = r * 1.24
	halo_torus.rings = 22
	halo_torus.ring_segments = 8

	var aura_torus := TorusMesh.new()
	aura_torus.inner_radius = r * 1.18
	aura_torus.outer_radius = r * 1.38
	aura_torus.rings = 22
	aura_torus.ring_segments = 8

	var frost_torus := TorusMesh.new()
	frost_torus.inner_radius = r * 1.08
	frost_torus.outer_radius = r * 1.32
	frost_torus.rings = 20
	frost_torus.ring_segments = 8

	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = r * 0.98
	base_cyl.bottom_radius = r * 1.02
	base_cyl.height = 0.26
	base_cyl.radial_segments = 22

	var collar_cyl := CylinderMesh.new()
	collar_cyl.top_radius = r * 1.03
	collar_cyl.bottom_radius = r * 0.99
	collar_cyl.height = 0.08
	collar_cyl.radial_segments = 22

	var dish_cyl := CylinderMesh.new()
	dish_cyl.top_radius = r * 0.78
	dish_cyl.bottom_radius = r * 0.80
	dish_cyl.height = 0.05
	dish_cyl.radial_segments = 18

	var shoe_mesh := CapsuleMesh.new()
	shoe_mesh.radius = r * 0.16
	shoe_mesh.height = r * 0.44
	shoe_mesh.radial_segments = 12
	shoe_mesh.rings = 4

	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = r * 0.50
	torso_mesh.height = r * 1.05
	torso_mesh.radial_segments = 16
	torso_mesh.rings = 6

	var stripe_mesh := CylinderMesh.new()
	stripe_mesh.top_radius = r * 0.515
	stripe_mesh.bottom_radius = r * 0.515
	stripe_mesh.height = r * 0.20
	stripe_mesh.radial_segments = 16

	var arm_r := r * 0.19
	var arm_mesh := SphereMesh.new()
	arm_mesh.radius = arm_r
	arm_mesh.height = arm_r * 2.0
	arm_mesh.radial_segments = 12
	arm_mesh.rings = 6

	var head_mesh := SphereMesh.new()
	head_mesh.radius = r * 0.54
	head_mesh.height = r * 1.04
	head_mesh.radial_segments = 20
	head_mesh.rings = 10

	var eye_r := r * 0.09
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = eye_r
	eye_mesh.height = eye_r * 2.1
	eye_mesh.radial_segments = 10
	eye_mesh.rings = 6

	var cap_dome := SphereMesh.new()
	cap_dome.radius = r * 0.57
	cap_dome.height = r * 0.66
	cap_dome.radial_segments = 20
	cap_dome.rings = 8

	var brim_mesh := CylinderMesh.new()
	brim_mesh.top_radius = r * 0.42
	brim_mesh.bottom_radius = r * 0.44
	brim_mesh.height = r * 0.11
	brim_mesh.radial_segments = 14

	var btn_r := r * 0.11
	var btn_mesh := SphereMesh.new()
	btn_mesh.radius = btn_r
	btn_mesh.height = btn_r * 2.0
	btn_mesh.radial_segments = 10
	btn_mesh.rings = 6

	var pack := {
		"halo": halo_torus,
		"aura": aura_torus,
		"frost": frost_torus,
		"base": base_cyl,
		"collar": collar_cyl,
		"dish": dish_cyl,
		"shoe": shoe_mesh,
		"torso": torso_mesh,
		"stripe": stripe_mesh,
		"arm": arm_mesh,
		"head": head_mesh,
		"eye": eye_mesh,
		"cap": cap_dome,
		"brim": brim_mesh,
		"btn": btn_mesh,
	}
	_shared_meshes[key] = pack
	return pack


static func _get_common_mats() -> Dictionary:
	if not _shared_common_mats.is_empty():
		return _shared_common_mats
	_shared_common_mats = {
		"cream": _make_clay_mat(PopUITheme.CREAM, 0.48),
		"skin": _make_clay_mat(Color("#F5C5A6"), 0.52),
		"eye": _make_clay_mat(Color("#242024"), 0.25),
		"shoe": _make_clay_mat(Color("#FFF8EE"), 0.45),
	}
	return _shared_common_mats


static func _get_team_mats(t_id: int, team_col: Color, accent_col: Color) -> Dictionary:
	if _shared_team_mats.has(t_id):
		return _shared_team_mats[t_id]
	var pack := {
		"team": _make_clay_mat(team_col, 0.48),
		"team_dark": _make_clay_mat(team_col.darkened(0.20), 0.52),
		"accent": _make_clay_mat(accent_col, 0.46),
	}
	_shared_team_mats[t_id] = pack
	return pack


func _setup_visuals() -> void:
	for child in get_children():
		child.queue_free()

	if team_id == 0:
		_team_color = GameState.PLAYER_TEAM["primary"]
		_accent_color = GameState.PLAYER_TEAM["accent"]
	else:
		_team_color = GameState.RIVAL_TEAM["primary"]
		_accent_color = GameState.RIVAL_TEAM["accent"]

	var r := _world_radius
	var meshes := _get_shared_meshes(r)
	var common := _get_common_mats()
	var tmats := _get_team_mats(team_id, _team_color, _accent_color)

	# Ground shadow disc removed per user request (no player shadows)

	# 2. Selection / Ready Halo Ring on pitch surface
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.albedo_color = PopUITheme.YELLOW
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mesh = MeshInstance3D.new()
	_halo_mesh.mesh = meshes["halo"]
	_halo_mesh.material_override = _halo_mat
	_halo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo_mesh.position = Vector3(0.0, 0.04, 0.0)
	_halo_mesh.scale = Vector3(1.0, 0.35, 1.0)
	_halo_mesh.visible = false
	add_child(_halo_mesh)

	# 2b. Magical Item Buff Aura Ring on pitch surface
	_magic_aura_mat = StandardMaterial3D.new()
	_magic_aura_mat.albedo_color = Color(1.0, 0.85, 0.3, 0.85)
	_magic_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_magic_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_magic_aura_mesh = MeshInstance3D.new()
	_magic_aura_mesh.mesh = meshes["aura"]
	_magic_aura_mesh.material_override = _magic_aura_mat
	_magic_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magic_aura_mesh.position = Vector3(0.0, 0.055, 0.0)
	_magic_aura_mesh.scale = Vector3(1.0, 0.35, 1.0)
	_magic_aura_mesh.visible = false
	add_child(_magic_aura_mesh)

	# 2c. Frost Trap icy chill ring + frosty base tint on pitch surface
	_frost_aura_mat = StandardMaterial3D.new()
	_frost_aura_mat.albedo_color = Color(0.55, 0.86, 1.0, 0.88)
	_frost_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_frost_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_frost_aura_mesh = MeshInstance3D.new()
	_frost_aura_mesh.mesh = meshes["frost"]
	_frost_aura_mesh.material_override = _frost_aura_mat
	_frost_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_frost_aura_mesh.position = Vector3(0.0, 0.068, 0.0)
	_frost_aura_mesh.scale = Vector3(1.0, 0.38, 1.0)
	_frost_aura_mesh.visible = false
	add_child(_frost_aura_mesh)

	# 3. Puck Pivot (handles squash-and-stretch)
	_puck_pivot = Node3D.new()
	_puck_pivot.name = "PuckPivot"
	add_child(_puck_pivot)

	var mat_team: StandardMaterial3D = tmats["team"]
	var mat_team_dark: StandardMaterial3D = tmats["team_dark"]
	var mat_cream: StandardMaterial3D = common["cream"]
	var mat_accent: StandardMaterial3D = tmats["accent"]
	var mat_skin: StandardMaterial3D = common["skin"]
	var mat_eye: StandardMaterial3D = common["eye"]
	var mat_shoe: StandardMaterial3D = common["shoe"]

	# Chunky 3D soft-clay base puck (outer coloured rim + recessed cream top disc)
	var base_inst := MeshInstance3D.new()
	base_inst.mesh = meshes["base"]
	base_inst.material_override = mat_team
	base_inst.position = Vector3(0.0, 0.13, 0.0)
	_puck_pivot.add_child(base_inst)

	# Subtle bevelled bottom collar
	var collar_inst := MeshInstance3D.new()
	collar_inst.mesh = meshes["collar"]
	collar_inst.material_override = mat_team_dark
	collar_inst.position = Vector3(0.0, 0.04, 0.0)
	_puck_pivot.add_child(collar_inst)

	# Cream alabaster top dish on puck
	var dish_inst := MeshInstance3D.new()
	dish_inst.mesh = meshes["dish"]
	dish_inst.material_override = mat_cream
	dish_inst.position = Vector3(0.0, 0.265, 0.0)
	_puck_pivot.add_child(dish_inst)

	# 4. Upright Streetwear Bobblehead Character (+Z is forward) — identical for all 4 on each team
	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	_body_pivot.position = Vector3(0.0, 0.28, 0.0)
	_puck_pivot.add_child(_body_pivot)

	# Chunky streetwear trainers
	for sx: float in [-0.22, 0.22]:
		var shoe := MeshInstance3D.new()
		shoe.mesh = meshes["shoe"]
		shoe.material_override = mat_shoe
		shoe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		shoe.position = Vector3(sx * r, r * 0.14, r * 0.12)
		_body_pivot.add_child(shoe)

	# Plump hoodie torso
	var torso := MeshInstance3D.new()
	torso.mesh = meshes["torso"]
	torso.material_override = mat_team
	torso.position = Vector3(0.0, r * 0.62, 0.0)
	_body_pivot.add_child(torso)

	# Uniform cream chest stripe band
	var stripe := MeshInstance3D.new()
	stripe.mesh = meshes["stripe"]
	stripe.material_override = mat_cream
	stripe.position = Vector3(0.0, r * 0.60, 0.0)
	_body_pivot.add_child(stripe)

	# Uniform chunky clay hands
	for sx: float in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		arm.mesh = meshes["arm"]
		arm.material_override = mat_skin
		arm.position = Vector3(sx * r * 0.54, r * 0.64, r * 0.22)
		_body_pivot.add_child(arm)

	# 5. Springy Oversized Bobblehead Pivot
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, r * 1.10, 0.0)
	_body_pivot.add_child(_head_pivot)

	var head := MeshInstance3D.new()
	head.mesh = meshes["head"]
	head.material_override = mat_skin
	head.position = Vector3(0.0, r * 0.44, 0.0)
	_head_pivot.add_child(head)

	# Expressive glossy clay eyes on +Z face
	for ex: float in [-0.18, 0.18]:
		var eye := MeshInstance3D.new()
		eye.mesh = meshes["eye"]
		eye.material_override = mat_eye
		eye.position = Vector3(ex * r, r * 0.45, r * 0.47)
		_head_pivot.add_child(eye)

	# Uniform chunky streetwear cap
	var cap := MeshInstance3D.new()
	cap.mesh = meshes["cap"]
	cap.material_override = mat_team_dark
	cap.position = Vector3(0.0, r * 0.68, -r * 0.03)
	_head_pivot.add_child(cap)

	# Uniform backwards streetwear cap brim
	var brim := MeshInstance3D.new()
	brim.mesh = meshes["brim"]
	brim.material_override = mat_accent
	brim.position = Vector3(0.0, r * 0.60, -r * 0.36)
	brim.scale = Vector3(0.95, 1.0, 0.72)
	_head_pivot.add_child(brim)

	# Top cap button
	var btn := MeshInstance3D.new()
	btn.mesh = meshes["btn"]
	btn.material_override = mat_cream
	btn.position = Vector3(0.0, r * 1.01, -r * 0.02)
	_head_pivot.add_child(btn)

	NeonArena._disable_shadows_recursive(self)


func capture_prev_pos() -> void:
	prev_pos2d = pos2d


func get_render_pos2d() -> Vector2:
	return render_pos2d


func trigger_pickup_pop() -> void:
	_squash = Vector2(1.15, 0.86)
	_squash_vel = Vector2(0.8, -0.8)


func _sync_3d_transform() -> void:
	position = Vector3(
		(render_pos2d.x - PITCH_CENTER.x) * WORLD_SCALE,
		0.0,
		(render_pos2d.y - PITCH_CENTER.y) * WORLD_SCALE
	)


func reset_to(pos: Vector2) -> void:
	pos2d = pos
	prev_pos2d = pos
	render_pos2d = pos
	velocity = Vector2.ZERO
	facing_dir = Vector2.RIGHT if team_id == 0 else Vector2.LEFT
	has_aim = false
	is_manual_aim = false
	aim_velocity = Vector2.ZERO
	is_being_dragged = false
	drag_pull_vec = Vector2.ZERO
	ai_intent = 0
	ai_intent_target = Vector2.ZERO
	_bobble_tilt = Vector2.ZERO
	_bobble_vel = Vector2.ZERO
	_squash = Vector2.ONE
	_squash_vel = Vector2.ZERO
	_body_lean = 0.0
	_celebrate_timer = 0.0
	_trail_points.clear()
	clear_magic_buff(true)
	if _body_pivot != null:
		_body_pivot.position = Vector3(0.0, 0.28, 0.0)
		_body_pivot.rotation = Vector3(0.0, atan2(facing_dir.x, facing_dir.y), 0.0)
	if _head_pivot != null:
		_head_pivot.rotation = Vector3.ZERO
	if _puck_pivot != null:
		_puck_pivot.position = Vector3.ZERO
		_puck_pivot.scale = Vector3.ONE
	_sync_3d_transform()


func _recompute_magic_stats() -> void:
	_target_magic_scale = 1.0
	body_radius = _base_body_radius
	disc_mass = _base_disc_mass
	max_launch_speed = _base_max_launch_speed
	linear_drag = _base_linear_drag

	match active_magic_item:
		MagicItems.ItemType.TITAN_SIZE:
			_target_magic_scale = 1.42
			body_radius = _base_body_radius * 1.42
			disc_mass = _base_disc_mass * 2.15
		MagicItems.ItemType.POWER_SURGE:
			max_launch_speed *= 1.32
		MagicItems.ItemType.TURBO_BOOST:
			max_launch_speed *= 1.48
			linear_drag *= 0.72

	if frost_chilled:
		max_launch_speed *= 0.58
		linear_drag *= 1.35


func set_magic_buff(item_type: int) -> void:
	active_magic_item = item_type
	shockwave_armed = (item_type == MagicItems.ItemType.SHOCKWAVE)
	_recompute_magic_stats()
	match item_type:
		MagicItems.ItemType.TITAN_SIZE:
			_squash = Vector2(1.24, 0.78)
			_squash_vel = Vector2(1.4, -1.4)
		MagicItems.ItemType.POWER_SURGE, MagicItems.ItemType.TURBO_BOOST:
			_squash = Vector2(0.86, 1.20)
		MagicItems.ItemType.BALL_MAGNET, MagicItems.ItemType.SHOCKWAVE:
			_squash = Vector2(1.14, 0.88)
		MagicItems.ItemType.NONE:
			clear_magic_buff(false)


func set_frost_chilled(chilled: bool) -> void:
	frost_chilled = chilled
	_recompute_magic_stats()
	if chilled:
		_squash = Vector2(1.12, 0.88)
		if has_aim:
			aim_velocity = aim_velocity.limit_length(max_launch_speed)


func clear_magic_buff(instant: bool = false) -> void:
	active_magic_item = MagicItems.ItemType.NONE
	frost_chilled = false
	shockwave_armed = false
	_recompute_magic_stats()
	if instant:
		_magic_scale = 1.0
	if _magic_aura_mesh != null:
		_magic_aura_mesh.visible = false
	if _frost_aura_mesh != null:
		_frost_aura_mesh.visible = false


func clear_aim() -> void:
	has_aim = false
	is_manual_aim = false
	aim_velocity = Vector2.ZERO
	is_being_dragged = false
	drag_pull_vec = Vector2.ZERO
	ai_intent = 0
	ai_intent_target = Vector2.ZERO


func set_aim(launch_vel: Vector2) -> void:
	var spd := launch_vel.length()
	if spd < 25.0:
		clear_aim()
		return
	aim_velocity = launch_vel.limit_length(max_launch_speed)
	has_aim = true
	facing_dir = aim_velocity.normalized()
	_squash = Vector2(1.14, 0.86)
	_bobble_vel += facing_dir * 1.6


func set_manual_aim(launch_vel: Vector2) -> void:
	set_aim(launch_vel)
	if has_aim:
		is_manual_aim = true
		ai_intent = 0
		ai_intent_target = Vector2.ZERO


func set_ai_plan(launch_vel: Vector2, intent: int, intent_target: Vector2) -> void:
	set_aim(launch_vel)
	is_manual_aim = false
	if has_aim:
		ai_intent = intent
		ai_intent_target = intent_target
	else:
		ai_intent = 0
		ai_intent_target = Vector2.ZERO


func launch_queued_aim() -> void:
	if not has_aim or aim_velocity.length() < 10.0:
		clear_aim()
		return
	velocity = aim_velocity
	facing_dir = velocity.normalized()
	var power_t := clampf(velocity.length() / maxf(max_launch_speed, 1.0), 0.2, 1.0)
	_bobble_vel -= facing_dir * lerpf(1.8, 5.4, power_t)
	_squash = Vector2(1.0 - 0.16 * power_t, 1.0 + 0.24 * power_t)
	_squash_vel = Vector2(-1.4 * power_t, 2.2 * power_t)
	_body_lean = 0.28 * power_t
	clear_aim()


func trigger_impact_bobble(impulse_dir: Vector2, impact_speed: float) -> void:
	var norm := impulse_dir.normalized() if impulse_dir.length_squared() > 0.001 else Vector2.RIGHT
	var wobble_power := clampf(impact_speed * 0.0062, 1.2, 6.0)
	_bobble_vel += norm * wobble_power
	var sq := clampf(impact_speed / 820.0, 0.10, 0.30)
	_squash = Vector2(1.0 + sq * 0.92, 1.0 - sq * 0.78)
	_squash_vel += Vector2(sq * 2.5, -sq * 2.5)


func trigger_celebration(is_happy: bool, duration: float = 1.85) -> void:
	_celebrate_happy = is_happy
	_celebrate_timer = duration
	if is_happy:
		_squash = Vector2(0.86, 1.20)
		_bobble_vel += Vector2(randf_range(-2.5, 2.5), randf_range(-2.5, 2.5))
	else:
		_squash = Vector2(1.12, 0.88)


static func apply_friction_vel(vel: Vector2, drag: float, decel: float, dt: float) -> Vector2:
	var spd_sq := vel.length_squared()
	if spd_sq <= 0.0001:
		return Vector2.ZERO
	var v := vel * exp(-drag * dt)
	var spd := v.length()
	if spd <= 0.001:
		return Vector2.ZERO
	var low_spd_t := clampf(1.0 - spd / 200.0, 0.0, 1.0)
	var eff_decel := decel * (1.0 + low_spd_t * low_spd_t * 1.40)
	var next_spd := maxf(0.0, spd - eff_decel * dt)
	if next_spd < 7.0:
		return Vector2.ZERO
	return v * (next_spd / spd)


func step_friction(dt: float) -> void:
	velocity = apply_friction_vel(velocity, linear_drag, stop_decel, dt)


func update_visuals(delta: float, is_aiming_phase: bool, interp_alpha: float = 1.0) -> void:
	render_pos2d = prev_pos2d.lerp(pos2d, clampf(interp_alpha, 0.0, 1.0))
	_pulse_time += delta
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)

	var spd := velocity.length()
	var face_blend := 1.0 - exp(-15.0 * delta)
	if spd > 24.0:
		facing_dir = facing_dir.lerp(velocity.normalized(), face_blend).normalized()
	elif is_being_dragged and drag_pull_vec.length() > 12.0:
		facing_dir = facing_dir.lerp((-drag_pull_vec).normalized(), 1.0 - exp(-26.0 * delta)).normalized()
	elif has_aim and aim_velocity.length() > 10.0:
		facing_dir = facing_dir.lerp(aim_velocity.normalized(), 1.0 - exp(-18.0 * delta)).normalized()

	var pull_ratio := 0.0
	if is_being_dragged and drag_pull_vec.length() > 4.0:
		pull_ratio = clampf(drag_pull_vec.length() / NeonArena.MAX_PULL_DIST, 0.0, 1.0)

	# 3D Spring-damper bobblehead tilt
	var target_tilt := Vector2.ZERO
	if pull_ratio > 0.02:
		target_tilt = drag_pull_vec.limit_length(NeonArena.MAX_PULL_DIST) * (0.46 / NeonArena.MAX_PULL_DIST)
	var k := 215.0
	var damp := 9.8
	_bobble_vel += (target_tilt - _bobble_tilt) * k * delta
	_bobble_vel *= exp(-damp * delta)
	_bobble_tilt += _bobble_vel * delta
	_bobble_tilt = _bobble_tilt.limit_length(0.52)

	# Spring-back clay squash and stretch
	var target_squash := Vector2.ONE
	if pull_ratio > 0.02:
		target_squash = Vector2(1.0 + pull_ratio * 0.22, 1.0 - pull_ratio * 0.20)
	elif spd > 280.0:
		var spd_t := clampf((spd - 280.0) / 720.0, 0.0, 1.0)
		target_squash = Vector2(1.0 - spd_t * 0.08, 1.0 + spd_t * 0.11)
	var sq_k := 230.0
	var sq_d := 12.5
	_squash_vel += (target_squash - _squash) * sq_k * delta
	_squash_vel *= exp(-sq_d * delta)
	_squash += _squash_vel * delta

	var target_lean := 0.0
	if pull_ratio > 0.02:
		target_lean = -0.24 * pull_ratio
	elif spd > 120.0:
		target_lean = clampf(spd / 980.0, 0.0, 1.0) * 0.26
	elif is_aiming_phase and is_manual_aim and has_aim:
		target_lean = 0.07
	_body_lean = lerpf(_body_lean, target_lean, 1.0 - exp(-15.0 * delta))

	var phase_off := float(squad_index) * 1.45 + float(team_id) * 2.1
	var breath_rate := 5.4 if (is_aiming_phase and is_manual_aim and has_aim) else 3.2
	var breath_amp := 0.032 if (is_aiming_phase and is_manual_aim and has_aim) else 0.018
	var breath_y := sin(_pulse_time * breath_rate + phase_off) * breath_amp

	var hop_y := 0.0
	if _celebrate_timer > 0.0 and _celebrate_happy:
		hop_y = absf(sin(_pulse_time * 9.5 + phase_off)) * 0.42 * clampf(_celebrate_timer * 1.4, 0.0, 1.0)

	var jitter_x := 0.0
	var jitter_z := 0.0
	if pull_ratio > 0.72:
		var trem := (pull_ratio - 0.72) / 0.28 * 0.028
		jitter_x = sin(_pulse_time * 58.0) * trem
		jitter_z = cos(_pulse_time * 63.0) * trem

	if _body_pivot != null:
		var target_yaw := atan2(facing_dir.x, facing_dir.y)
		var yaw_rate := 24.0 if is_being_dragged else 16.0
		_body_pivot.rotation.y = lerp_angle(_body_pivot.rotation.y, target_yaw, 1.0 - exp(-yaw_rate * delta))
		_body_pivot.rotation.x = _body_lean
		_body_pivot.position = Vector3(jitter_x, 0.28 + breath_y, jitter_z)

	if _head_pivot != null:
		var idle_nod := sin(_pulse_time * 3.5 + phase_off) * 0.048
		var idle_sway := cos(_pulse_time * 2.4 + phase_off * 0.8) * 0.042
		if _celebrate_timer > 0.0:
			if _celebrate_happy:
				idle_nod += sin(_pulse_time * 13.0 + phase_off) * 0.16
				idle_sway += cos(_pulse_time * 11.0 + phase_off) * 0.18
			else:
				idle_nod += 0.22
				idle_sway += sin(_pulse_time * 7.5) * 0.12
		var yaw := _body_pivot.rotation.y if _body_pivot != null else 0.0
		var local_tilt := _bobble_tilt.rotated(-yaw)
		_head_pivot.rotation.x = clampf(local_tilt.y + idle_nod, -0.52, 0.52)
		_head_pivot.rotation.z = clampf(-local_tilt.x + idle_sway, -0.52, 0.52)

	_magic_scale = lerpf(_magic_scale, _target_magic_scale, 1.0 - exp(-11.0 * delta))

	if _puck_pivot != null:
		var sxz := clampf(_squash.x, 0.74, 1.32) * _magic_scale
		var sy := clampf(_squash.y, 0.74, 1.32) * _magic_scale
		_puck_pivot.scale = Vector3(sxz, sy, sxz)
		_puck_pivot.position = Vector3(0.0, hop_y, 0.0)

	# Update selection halo ring (all 4 player-team athletes can be tapped/dragged during aiming)
	if _halo_mesh != null and _halo_mat != null:
		if team_id == 0 and is_aiming_phase:
			_halo_mesh.visible = true
			var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.8 + phase_off)
			if is_being_dragged:
				_halo_mat.albedo_color = Color(PopUITheme.YELLOW.r, PopUITheme.YELLOW.g, PopUITheme.YELLOW.b, 0.98)
				var s_drag := (1.10 + pull_ratio * 0.14) * _magic_scale
				_halo_mesh.scale = Vector3(s_drag, 0.35, s_drag)
			elif is_manual_aim and has_aim:
				_halo_mat.albedo_color = Color(PopUITheme.LIME.r, PopUITheme.LIME.g, PopUITheme.LIME.b, 0.96)
				var s_aim := (1.04 + pulse * 0.04) * _magic_scale
				_halo_mesh.scale = Vector3(s_aim, 0.35, s_aim)
			else:
				_halo_mat.albedo_color = Color(PopUITheme.YELLOW.r, PopUITheme.YELLOW.g, PopUITheme.YELLOW.b, 0.52 + pulse * 0.22)
				var s := (1.00 + pulse * 0.06) * _magic_scale
				_halo_mesh.scale = Vector3(s, 0.35, s)
		else:
			_halo_mesh.visible = false

	# Update magical item buff aura ring (Power Surge, Titan Size, Ball Magnet, Turbo Boost, Shockwave)
	if _magic_aura_mesh != null and _magic_aura_mat != null:
		var show_aura := (
			active_magic_item != MagicItems.ItemType.NONE
			and active_magic_item != MagicItems.ItemType.GOAL_SHIELD
			and active_magic_item != MagicItems.ItemType.FROST_TRAP
			and (active_magic_item != MagicItems.ItemType.SHOCKWAVE or shockwave_armed)
		)
		if show_aura:
			_magic_aura_mesh.visible = true
			var a_col := MagicItems.get_primary_color(active_magic_item)
			var a_pulse := 0.5 + 0.5 * sin(_pulse_time * 7.2 + phase_off)
			_magic_aura_mat.albedo_color = Color(a_col.r, a_col.g, a_col.b, 0.68 + a_pulse * 0.26)
			var as_scale := (1.02 + a_pulse * 0.10) * _magic_scale
			_magic_aura_mesh.scale = Vector3(as_scale, 0.35, as_scale)
		else:
			_magic_aura_mesh.visible = false

	# Update Frost Trap icy chill ring on chilled athletes
	if _frost_aura_mesh != null and _frost_aura_mat != null:
		if frost_chilled:
			_frost_aura_mesh.visible = true
			var f_col := MagicItems.get_primary_color(MagicItems.ItemType.FROST_TRAP)
			var f_acc := MagicItems.get_accent_color(MagicItems.ItemType.FROST_TRAP)
			var f_pulse := 0.5 + 0.5 * sin(_pulse_time * 5.0 + phase_off)
			var mix_col := f_col.lerp(f_acc, f_pulse * 0.55)
			_frost_aura_mat.albedo_color = Color(mix_col.r, mix_col.g, mix_col.b, 0.78 + f_pulse * 0.18)
			var fs_scale := (1.00 + f_pulse * 0.06) * _magic_scale
			_frost_aura_mesh.scale = Vector3(fs_scale, 0.38, fs_scale)
		else:
			_frost_aura_mesh.visible = false

	if spd > 210.0:
		_trail_points.push_front(render_pos2d)
		if _trail_points.size() > 9:
			_trail_points.pop_back()
	elif not _trail_points.is_empty():
		_trail_points.pop_back()

	_sync_3d_transform()


func get_team_color() -> Color:
	return _team_color


func get_trail_points() -> Array[Vector2]:
	return _trail_points
