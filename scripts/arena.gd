extends Node3D
class_name NeonArena

## 4v4 Super Striker — 3D Elevated 3/4 Angled Turn-Based Slingshot Football Arena.
## Soft 3D Claymorphism stadium, 4 bouncy concentric corner bumper pads, larger
## classic black-and-white rolling soccer ball & bobblehead discs, exact ray-plane
## drag-to-aim input, and reactive tactical AI teammates & opponents.

const PITCH_RECT := Rect2(168.0, 136.0, 944.0, 464.0)
const PITCH_CENTER := Vector2(640.0, 368.0)
const WORLD_SCALE := 0.02

const GOAL_Y_MIN := 260.0
const GOAL_Y_MAX := 476.0
const GOAL_DEPTH := 56.0
const GOALPOST_RADIUS := 10.5
const CORNER_PAD := 46.0
const CORNER_BUMPER_DEPTH := 52.0

const MIN_PULL_DIST := 14.0
const MAX_PULL_DIST := 210.0
const MIN_LAUNCH_SPEED := 90.0
const BASE_PHYSICS_SUBSTEPS := 8
const MAX_PHYSICS_SUBSTEPS := 24
const MAX_RESOLUTION_TIME := 4.4

const WALL_RESTITUTION_DISC := 0.86
const WALL_RESTITUTION_BALL := 0.93
const CORNER_BUMPER_RESTITUTION_DISC := 1.08
const CORNER_BUMPER_RESTITUTION_BALL := 1.20
const CORNER_MIN_POP_DISC := 270.0
const CORNER_MIN_POP_BALL := 420.0
const CORNER_BOOST_ADD := 95.0
const CORNER_TANGENT_KEEP := 0.93
const POST_RESTITUTION_DISC := 0.86
const POST_RESTITUTION_BALL := 0.94
const DISC_DISC_RESTITUTION := 0.90
const DISC_BALL_RESTITUTION := 1.06

const CAM_BASE_POS := Vector3(0.0, 17.8, 9.7)
const CAM_BASE_TARGET := Vector3(0.0, 0.0, -0.22)

const _INV_SQRT2 := 0.7071067811865476
const _CORNER_VERTS: Array[Vector2] = [
	Vector2(168.0, 136.0),
	Vector2(1112.0, 136.0),
	Vector2(168.0, 600.0),
	Vector2(1112.0, 600.0),
]
const _CORNER_NORMALS: Array[Vector2] = [
	Vector2(_INV_SQRT2, _INV_SQRT2),
	Vector2(-_INV_SQRT2, _INV_SQRT2),
	Vector2(_INV_SQRT2, -_INV_SQRT2),
	Vector2(-_INV_SQRT2, -_INV_SQRT2),
]

enum MatchPhase { KICKOFF_BANNER, AIMING, RESOLUTION, GOAL_CELEBRATION, FULL_TIME }

@export var aim_duration: float = 6.0

var phase: int = MatchPhase.KICKOFF_BANNER
var phase_timer: float = 0.0
var aim_time_left: float = 6.0
var resolution_elapsed: float = 0.0
var turn_number: int = 0
var match_time_left: float = 120.0
var is_overtime: bool = false
var is_paused: bool = false

var all_athletes: Array[StreetAthlete] = []
var player_team: Array[StreetAthlete] = []
var rival_team: Array[StreetAthlete] = []

# Drag-to-aim state (in logical 2D pitch coordinates)
var _dragging_athlete: StreetAthlete = null
var _active_touch_id: int = -1
var _drag_pitch_pos: Vector2 = Vector2.ZERO
var _drag_anchor_pos: Vector2 = Vector2.ZERO
var _reactive_ai_cooldown: float = 0.0
var _reactive_ai_dirty: bool = false
var _last_reactive_drag_vec: Vector2 = Vector2.INF
var _pending_rival_plan: bool = false
var _teammate_react_pulse: Dictionary = {} # athlete -> float pulse timer
var _ai_brain: TacticalAIBrain = TacticalAIBrain.new()

# Cached live-drag trajectory preview (recomputed only when aim velocity changes)
var _cached_traj_ath: StreetAthlete = null
var _cached_traj_vel: Vector2 = Vector2.INF
var _cached_traj_result: Dictionary = {}

# Goalposts (4 solid circular clay posts in 2D pitch coords)
var _goalposts: Array[Vector2] = []

# 3D Stadium dynamic parts (corner bumpers + arched goals + 3D woven nets)
var _stadium_root: Node3D = null
var _bumper_pivots: Array[Node3D] = []
var _bumper_squash: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _bumper_vel: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bumper_flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bumper_ring_mats: Array[StandardMaterial3D] = []
var _left_goal_pivot: Node3D = null
var _right_goal_pivot: Node3D = null
var _left_goal_net_pivot: Node3D = null
var _right_goal_net_pivot: Node3D = null
var _left_goal_floor_mat: StandardMaterial3D = null
var _right_goal_floor_mat: StandardMaterial3D = null
var _left_goal_arch_mat: StandardMaterial3D = null
var _right_goal_arch_mat: StandardMaterial3D = null
var _left_goal_net_mat: StandardMaterial3D = null
var _right_goal_net_mat: StandardMaterial3D = null
var _left_goal_cord_mat: StandardMaterial3D = null
var _right_goal_cord_mat: StandardMaterial3D = null

# Tactile feedback: screen shake, hit-stop, clay dust puffs, impact rings, goal flash, confetti & net ripple
const MAX_PARTICLES := 96
const MAX_IMPACT_RINGS := 16
const MAX_CALLOUTS := 8
const CONFETTI_POOL_SIZE := 40

var _shake_strength: float = 0.0
var _hitstop_timer: float = 0.0
var _particles: Array[Dictionary] = []
var _impact_rings: Array[Dictionary] = []
var _confetti_root: Node3D = null
var _confetti_pool: Array[MeshInstance3D] = []
var _confetti_pieces: Array[Dictionary] = []
var _confetti_meshes: Array[Mesh] = []
var _confetti_mat_cache: Dictionary = {}
var _goal_flash_side: int = -1
var _goal_flash_timer: float = 0.0
var _goal_scoring_color: Color = PopUITheme.YELLOW
var _goal_burst_pos: Vector2 = PITCH_CENTER
var _goal_burst_timer: float = 0.0
var _goal_slowmo_timer: float = 0.0
var _sfx_cooldown: float = 0.0
var _anim_time: float = 0.0
var _left_net_ripple: float = 0.0
var _right_net_ripple: float = 0.0
var _left_net_bulge: float = 0.0
var _left_net_bulge_vel: float = 0.0
var _right_net_bulge: float = 0.0
var _right_net_bulge_vel: float = 0.0
var _left_net_impact_z: float = 0.0
var _right_net_impact_z: float = 0.0
var _bumper_was_flashing: Array[bool] = [false, false, false, false]

# Magical pitch pickups & 1-turn team power-up state (up to 4 held items per team)
const PICKUP_SCENE: PackedScene = preload("res://scenes/magical_pickup.tscn")
const MAX_PITCH_PICKUPS := 2
const GOAL_SHIELD_OFFSET := 38.0
const GOAL_SHIELD_HALF_THICK := 10.0
const GOAL_SHIELD_Y_PAD := 16.0
const GOAL_SHIELD_RESTITUTION := 1.12
const MAGNET_PULL_RANGE := 440.0
const MAGNET_PULL_ACCEL := 620.0
const SHOCKWAVE_RADIUS := 235.0
const SHOCKWAVE_IMPULSE := 680.0

var _pickups_root: Node3D = null
var _active_pickups: Array[MagicalPickup] = []
var _turns_until_pickup: int = 1
var _last_spawned_item_type: int = MagicItems.ItemType.NONE
var player_held_items: Array[int] = []
var rival_held_items: Array[int] = []
var player_active_item: int = MagicItems.ItemType.NONE
var rival_active_item: int = MagicItems.ItemType.NONE
var _rival_item_hold_turns: int = 0
var _full_callout_cooldown: float = 0.0
var _left_shield_node: Node3D = null
var _right_shield_node: Node3D = null
var _left_shield_bounce: float = 0.0
var _right_shield_bounce: float = 0.0
var _left_shield_tween: Tween = null
var _right_shield_tween: Tween = null
var _pre_pause_time_scale: float = 1.0
var _floating_callouts: Array[Dictionary] = []

# Reusable draw buffers (avoid per-frame PackedVector2Array allocations in _draw_pitch_arrow_poly)
var _arrow_scr_pts: PackedVector2Array = PackedVector2Array()
var _arrow_sh_pts: PackedVector2Array = PackedVector2Array()
var _arrow_loop_pts: PackedVector2Array = PackedVector2Array()

# Smooth camera tracking state (kept separate from shake so camera never drifts or jitters)
var _cam_smooth_pos: Vector3 = CAM_BASE_POS
var _cam_smooth_look: Vector3 = CAM_BASE_TARGET

# Perspective-projected 2D overlay (below MatchHUD)
var _overlay_layer: CanvasLayer = null
var _fx_overlay: Control = null

@onready var ball: StreetBall = $Ball
@onready var camera: Camera3D = $Camera3D
@onready var hud: MatchHUD = $MatchHUD
@onready var athletes_root: Node3D = $Athletes


static func pitch_to_world(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(
		(p.x - PITCH_CENTER.x) * WORLD_SCALE,
		height,
		(p.y - PITCH_CENTER.y) * WORLD_SCALE
	)


static func world_to_pitch(w: Vector3) -> Vector2:
	return Vector2(
		w.x / WORLD_SCALE + PITCH_CENTER.x,
		w.z / WORLD_SCALE + PITCH_CENTER.y
	)


func _ready() -> void:
	PillowfortGamepad.clear_controls()
	GameState.reset_match_stats()
	match_time_left = float(GameState.match_duration)
	is_overtime = false
	turn_number = 0

	_goalposts = [
		Vector2(PITCH_RECT.position.x, GOAL_Y_MIN),
		Vector2(PITCH_RECT.position.x, GOAL_Y_MAX),
		Vector2(PITCH_RECT.end.x, GOAL_Y_MIN),
		Vector2(PITCH_RECT.end.x, GOAL_Y_MAX),
	]

	_build_3d_stadium()
	_setup_overlay()
	_setup_entities()
	_connect_hud()

	_cam_smooth_pos = CAM_BASE_POS
	_cam_smooth_look = CAM_BASE_TARGET
	if camera != null:
		camera.far = 260.0
		var init_scale := _get_responsive_cam_scale()
		var init_pos := _cam_smooth_look + (_cam_smooth_pos - _cam_smooth_look) * init_scale
		camera.fov = 37.0
		camera.position = init_pos
		camera.look_at(_cam_smooth_look, Vector3.UP)

	hud.update_scores(0, 0)
	hud.update_timer(match_time_left, false)
	_start_kickoff(true)


func _exit_tree() -> void:
	if _left_shield_tween != null and _left_shield_tween.is_valid():
		_left_shield_tween.kill()
	if _right_shield_tween != null and _right_shield_tween.is_valid():
		_right_shield_tween.kill()
	_particles.clear()
	_impact_rings.clear()
	_floating_callouts.clear()
	_confetti_pieces.clear()
	_confetti_pool.clear()
	_confetti_mat_cache.clear()
	PillowfortGamepad.clear_controls()
	get_tree().paused = false
	Engine.time_scale = 1.0


func _get_responsive_cam_scale() -> float:
	var vp := get_viewport()
	if vp == null:
		return 1.0
	var vp_sz := vp.get_visible_rect().size
	return GameState.compute_camera_dist_scale(vp_sz, 16.0 / 9.0, 1.0)


func _setup_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "SlingshotOverlayLayer"
	_overlay_layer.layer = 2 # Above 3D world, strictly below MatchHUD (layer 10)
	add_child(_overlay_layer)

	_fx_overlay = Control.new()
	_fx_overlay.name = "SlingshotFXOverlay"
	_fx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.draw.connect(_draw_fx_overlay)
	_overlay_layer.add_child(_fx_overlay)


# =============================================================================
# 3D SOFT-CLAY STADIUM, ARCHED GOALS & 4 CORNER BUMPER TARGET PADS
# =============================================================================

func _make_mat(col: Color, rough: float = 0.56, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.22
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _build_3d_stadium() -> void:
	_stadium_root = Node3D.new()
	_stadium_root.name = "Stadium3D"
	add_child(_stadium_root)

	var pw := PITCH_RECT.size.x * WORLD_SCALE # 21.8
	var pd := PITCH_RECT.size.y * WORLD_SCALE # 10.72
	var half_w := pw * 0.5
	var half_d := pd * 0.5

	# 1. Split two-tone studio backdrop floor beneath the stadium (rich soft-clay teal & honey gold)
	var left_bg := MeshInstance3D.new()
	var bg_plane := PlaneMesh.new()
	bg_plane.size = Vector2(240.0, 240.0)
	left_bg.mesh = bg_plane
	left_bg.material_override = _make_mat(Color("#32A2B4"), 0.90, true)
	left_bg.position = Vector3(-120.0, -0.55, 0.0)
	left_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stadium_root.add_child(left_bg)

	var right_bg := MeshInstance3D.new()
	right_bg.mesh = bg_plane
	right_bg.material_override = _make_mat(Color("#EBB94E"), 0.90, true)
	right_bg.position = Vector3(120.0, -0.55, 0.0)
	right_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stadium_root.add_child(right_bg)

	# Soft stadium plinth under the whole arena
	var plinth := MeshInstance3D.new()
	var plinth_box := BoxMesh.new()
	plinth_box.size = Vector3(pw + 3.0, 0.50, pd + 2.6)
	plinth.mesh = plinth_box
	plinth.material_override = _make_mat(Color("#DDD0B4"), 0.74)
	plinth.position = Vector3(0.0, -0.28, 0.0)
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stadium_root.add_child(plinth)

	# 2. Playable Turf Plane (aligned 1:1 to PITCH_RECT)
	var pitch_mesh := PlaneMesh.new()
	pitch_mesh.size = Vector2(pw, pd)
	var pitch_mat := StandardMaterial3D.new()
	var turf_tex: Texture2D = load("res://assets/textures/pitch_turf.png")
	if turf_tex != null:
		pitch_mat.albedo_texture = turf_tex
		pitch_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	else:
		pitch_mat.albedo_color = Color("#5AC460")
	pitch_mat.roughness = 0.92
	pitch_mat.metallic = 0.0
	pitch_mat.metallic_specular = 0.08

	var pitch_inst := MeshInstance3D.new()
	pitch_inst.name = "PitchTurf"
	pitch_inst.mesh = pitch_mesh
	pitch_inst.material_override = pitch_mat
	pitch_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pitch_inst.position = Vector3(0.0, 0.0, 0.0)
	_stadium_root.add_child(pitch_inst)

	# 3. Chunky Soft-Clay Cream Perimeter Wall + Inner Warm Apricot Trim
	var mat_wall := _make_mat(Color("#FBF0DA"), 0.66)
	var mat_trim := _make_mat(Color("#F6A84A"), 0.52)
	var mat_coral_accent := _make_mat(Color("#F0687C"), 0.50)

	var wall_h := 0.85
	var wall_t := 0.95
	var corner_r := CORNER_PAD * WORLD_SCALE + 0.10

	# Top & Bottom long straight walls
	for sz: float in [-1.0, 1.0]:
		var z_pos: float = sz * (half_d + wall_t * 0.5)
		var wall_box := BoxMesh.new()
		wall_box.size = Vector3(pw - corner_r * 1.1, wall_h, wall_t)
		var w_inst := MeshInstance3D.new()
		w_inst.mesh = wall_box
		w_inst.material_override = mat_wall
		w_inst.position = Vector3(0.0, wall_h * 0.42, z_pos)
		_stadium_root.add_child(w_inst)

		# Inner warm golden curb trim along top/bottom touchline
		var trim_box := BoxMesh.new()
		trim_box.size = Vector3(pw - corner_r * 1.4, 0.18, 0.20)
		var t_inst := MeshInstance3D.new()
		t_inst.mesh = trim_box
		t_inst.material_override = mat_trim
		t_inst.position = Vector3(0.0, 0.09, sz * (half_d + 0.08))
		_stadium_root.add_child(t_inst)

	# Left & Right end walls (split around the goalmouth!)
	var goal_half_w := (GOAL_Y_MAX - GOAL_Y_MIN) * 0.5 * WORLD_SCALE
	var end_seg_len := half_d - goal_half_w - corner_r * 0.45
	if end_seg_len > 0.2:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var seg_z: float = sz * (goal_half_w + end_seg_len * 0.5)
				var e_box := BoxMesh.new()
				e_box.size = Vector3(wall_t, wall_h, end_seg_len)
				var e_inst := MeshInstance3D.new()
				e_inst.mesh = e_box
				e_inst.material_override = mat_wall
				e_inst.position = Vector3(sx * (half_w + wall_t * 0.5), wall_h * 0.42, seg_z)
				_stadium_root.add_child(e_inst)

				var et_box := BoxMesh.new()
				et_box.size = Vector3(0.20, 0.18, end_seg_len)
				var et_inst := MeshInstance3D.new()
				et_inst.mesh = et_box
				et_inst.material_override = mat_trim
				et_inst.position = Vector3(sx * (half_w + 0.08), 0.09, seg_z)
				_stadium_root.add_child(et_inst)

	# Rounded exterior corner wall drums + 4 Ground-Level Spring Corner Bumpers inside the pitch!
	_bumper_pivots.clear()
	_bumper_ring_mats.clear()
	var corner_signs := [
		Vector2(-1.0, -1.0), # 0: Top-Left
		Vector2(1.0, -1.0),  # 1: Top-Right
		Vector2(-1.0, 1.0),  # 2: Bottom-Left
		Vector2(1.0, 1.0),   # 3: Bottom-Right
	]
	var bumper_depth_world := CORNER_BUMPER_DEPTH * WORLD_SCALE # 1.16 along 45-deg inward normal
	var spring_metal_mat := _make_mat(Color("#9AA6B2"), 0.40)
	var spring_base_mat := _make_mat(Color("#B84256"), 0.52)

	for i in range(4):
		var cs: Vector2 = corner_signs[i]

		# Chunky rounded cream clay corner drum framing the exterior corner
		var c_cyl := CylinderMesh.new()
		c_cyl.top_radius = corner_r + 0.12
		c_cyl.bottom_radius = corner_r + 0.18
		c_cyl.height = wall_h
		c_cyl.radial_segments = 24
		var c_inst := MeshInstance3D.new()
		c_inst.mesh = c_cyl
		c_inst.material_override = mat_wall
		c_inst.position = Vector3(cs.x * (half_w + 0.44), wall_h * 0.42, cs.y * (half_d + 0.44))
		_stadium_root.add_child(c_inst)

		# Ground-level angled coral-orange base curb tucked into the inner corner
		var inward_3d := Vector3(-cs.x, 0.0, -cs.y).normalized()
		var corner_vertex_3d := Vector3(cs.x * half_w, 0.0, cs.y * half_d)
		var front_face_center := corner_vertex_3d + inward_3d * bumper_depth_world

		var bevel_box := BoxMesh.new()
		bevel_box.size = Vector3(1.85, 0.10, 0.60)
		var b_inst := MeshInstance3D.new()
		b_inst.mesh = bevel_box
		b_inst.material_override = mat_coral_accent
		var curb_pos := corner_vertex_3d + inward_3d * (bumper_depth_world * 0.52)
		b_inst.position = Vector3(curb_pos.x, 0.05, curb_pos.z)
		b_inst.rotation.y = atan2(-cs.x, -cs.y)
		_stadium_root.add_child(b_inst)

		# GROUND-LEVEL SPRING CORNER BUMPER (sits right on the pitch inside the corner, angled 45 deg inward!)
		var pad_pivot := Node3D.new()
		pad_pivot.name = "CornerBumper_%d" % i
		_stadium_root.add_child(pad_pivot)
		# Pivot sits slightly behind the front collision face at ball height (y = 0.46)
		var pad_pos := Vector3(
			front_face_center.x - inward_3d.x * 0.16,
			0.46,
			front_face_center.z - inward_3d.z * 0.16
		)
		# Local -Z faces directly inward at 45 degrees toward the pitch interior
		pad_pivot.look_at_from_position(pad_pos, pad_pos + inward_3d, Vector3.UP)
		_bumper_pivots.append(pad_pivot)

		var ring_mat := _make_mat(Color("#F26076"), 0.46)
		_bumper_ring_mats.append(ring_mat)
		var cream_mat := _make_mat(Color("#FBF5EA"), 0.50)
		var rim_dark_mat := _make_mat(Color("#CC465C"), 0.50)

		# Visible coiled spring shaft behind the pad (+Z in local space, anchoring into the corner wall)
		var shaft_cyl := CylinderMesh.new()
		shaft_cyl.top_radius = 0.16
		shaft_cyl.bottom_radius = 0.16
		shaft_cyl.height = 0.72
		shaft_cyl.radial_segments = 14
		var shaft_inst := MeshInstance3D.new()
		shaft_inst.mesh = shaft_cyl
		shaft_inst.material_override = spring_base_mat
		shaft_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		shaft_inst.position = Vector3(0.0, -0.02, 0.42)
		pad_pivot.add_child(shaft_inst)

		for coil_idx in range(3):
			var coil_torus := TorusMesh.new()
			coil_torus.inner_radius = 0.16
			coil_torus.outer_radius = 0.25
			coil_torus.rings = 16
			coil_torus.ring_segments = 8
			var coil_inst := MeshInstance3D.new()
			coil_inst.mesh = coil_torus
			coil_inst.material_override = spring_metal_mat
			coil_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			coil_inst.position = Vector3(0.0, -0.02, 0.22 + float(coil_idx) * 0.17)
			pad_pivot.add_child(coil_inst)

		# Wide ground-level concentric red-and-white target bumper pad (hugs the pitch surface)
		var pad_face := Node3D.new()
		pad_face.name = "TargetFace"
		pad_face.scale = Vector3(1.42, 0.86, 1.0)
		pad_pivot.add_child(pad_face)

		var layers := [
			{"r": 0.56, "h": 0.26, "z": 0.06, "mat": rim_dark_mat}, # Rear chunky clay bevel
			{"r": 0.53, "h": 0.22, "z": -0.02, "mat": ring_mat},    # Outer coral-red ring
			{"r": 0.37, "h": 0.24, "z": -0.06, "mat": cream_mat},   # Thick cream ring
			{"r": 0.22, "h": 0.26, "z": -0.09, "mat": ring_mat},    # Inner coral-red ring
			{"r": 0.10, "h": 0.28, "z": -0.11, "mat": cream_mat},   # Center cream bullseye
		]
		for ly in layers:
			var d_cyl := CylinderMesh.new()
			d_cyl.top_radius = float(ly["r"])
			d_cyl.bottom_radius = float(ly["r"]) * 1.02
			d_cyl.height = float(ly["h"])
			d_cyl.radial_segments = 24
			var d_inst := MeshInstance3D.new()
			d_inst.mesh = d_cyl
			d_inst.material_override = ly["mat"]
			d_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			d_inst.position = Vector3(0.0, 0.0, float(ly["z"]))
			pad_face.add_child(d_inst)

	# 4. Left & Right 3D Arched Clay Goals
	var p_col: Color = GameState.PLAYER_TEAM["primary"]
	var r_col: Color = GameState.RIVAL_TEAM["primary"]
	_left_goal_pivot = _build_3d_goal(-1.0, p_col, true)
	_right_goal_pivot = _build_3d_goal(1.0, r_col, false)

	# 5. Temporary Bouncy 3D Clay Ice Goal Shields (hidden until Goal Shield item is activated)
	_left_shield_node = _build_3d_goal_shield(true)
	_right_shield_node = _build_3d_goal_shield(false)

	# 6. Dynamic container for floating 3D clay magical item pickups
	_pickups_root = Node3D.new()
	_pickups_root.name = "MagicalPickups"
	add_child(_pickups_root)

	_disable_shadows_recursive(_stadium_root)


func _build_3d_goal_shield(is_left: bool) -> Node3D:
	var shield_x := (PITCH_RECT.position.x + GOAL_SHIELD_OFFSET) if is_left else (PITCH_RECT.end.x - GOAL_SHIELD_OFFSET)
	var shield_w := (GOAL_Y_MAX - GOAL_Y_MIN + GOAL_SHIELD_Y_PAD * 2.0) * WORLD_SCALE
	var shield_h := 1.15

	var root := Node3D.new()
	root.name = "LeftGoalShield3D" if is_left else "RightGoalShield3D"
	root.position = pitch_to_world(Vector2(shield_x, PITCH_CENTER.y), 0.0)
	root.visible = false
	_stadium_root.add_child(root)

	# Translucent frosty cyan clay barrier wall
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#6CE5F8", 0.54)
	wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wall_mat.roughness = 0.28
	wall_mat.metallic = 0.0
	wall_mat.emission_enabled = true
	wall_mat.emission = Color("#5CE1F5")
	wall_mat.emission_energy_multiplier = 0.28

	var mat_pillar := _make_mat(Color("#4ACAE0"), 0.36)
	var mat_cap := _make_mat(PopUITheme.CREAM, 0.42)
	var mat_crest := _make_mat(Color("#CCF8FF"), 0.26)
	mat_crest.emission_enabled = true
	mat_crest.emission = Color("#A8F4FF")
	mat_crest.emission_energy_multiplier = 0.35

	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(GOAL_SHIELD_HALF_THICK * 2.0 * WORLD_SCALE, shield_h, shield_w)
	var w_inst := MeshInstance3D.new()
	w_inst.mesh = wall_box
	w_inst.material_override = wall_mat
	w_inst.position = Vector3(0.0, shield_h * 0.5 + 0.04, 0.0)
	w_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(w_inst)

	# Ground ice-glow strip
	var strip_box := BoxMesh.new()
	strip_box.size = Vector3(0.42, 0.04, shield_w + 0.22)
	var strip_inst := MeshInstance3D.new()
	strip_inst.mesh = strip_box
	strip_inst.material_override = mat_crest
	strip_inst.position = Vector3(0.0, 0.02, 0.0)
	strip_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strip_inst)

	# Top cream clay energy rail
	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(0.24, 0.14, shield_w + 0.08)
	var rail_inst := MeshInstance3D.new()
	rail_inst.mesh = rail_box
	rail_inst.material_override = mat_cap
	rail_inst.position = Vector3(0.0, shield_h + 0.05, 0.0)
	root.add_child(rail_inst)

	# Rounded icy clay end pillars
	for sz: float in [-1.0, 1.0]:
		var p_cyl := CylinderMesh.new()
		p_cyl.top_radius = 0.20
		p_cyl.bottom_radius = 0.24
		p_cyl.height = shield_h + 0.16
		p_cyl.radial_segments = 16
		var p_inst := MeshInstance3D.new()
		p_inst.mesh = p_cyl
		p_inst.material_override = mat_pillar
		p_inst.position = Vector3(0.0, (shield_h + 0.16) * 0.5, sz * shield_w * 0.5)
		root.add_child(p_inst)

		var cap_sph := SphereMesh.new()
		cap_sph.radius = 0.22
		cap_sph.height = 0.44
		var c_inst := MeshInstance3D.new()
		c_inst.mesh = cap_sph
		c_inst.material_override = mat_cap
		c_inst.position = Vector3(0.0, shield_h + 0.18, sz * shield_w * 0.5)
		root.add_child(c_inst)

	# Centre glowing ice diamond crest
	var crest := SphereMesh.new()
	crest.radius = 0.28
	crest.height = 0.56
	var cr_inst := MeshInstance3D.new()
	cr_inst.mesh = crest
	cr_inst.material_override = mat_crest
	cr_inst.scale = Vector3(0.65, 1.15, 1.0)
	cr_inst.position = Vector3(0.0, shield_h * 0.56, 0.0)
	root.add_child(cr_inst)

	return root


func _build_3d_goal(side_sign: float, team_col: Color, is_left: bool) -> Node3D:
	var half_w := PITCH_RECT.size.x * 0.5 * WORLD_SCALE
	var goal_w := (GOAL_Y_MAX - GOAL_Y_MIN) * WORLD_SCALE # 3.36
	var goal_d := GOAL_DEPTH * WORLD_SCALE               # 1.12
	var goal_h := 2.20
	var post_r := GOALPOST_RADIUS * WORLD_SCALE          # 0.25

	var g_pivot := Node3D.new()
	g_pivot.name = "LeftGoal3D" if is_left else "RightGoal3D"
	g_pivot.position = Vector3(side_sign * half_w, 0.0, 0.0)
	_stadium_root.add_child(g_pivot)

	# Coloured goal pocket floor with team colour
	var floor_mat := _make_mat(team_col.lerp(Color("#F6F4EC"), 0.14), 0.68)
	if is_left:
		_left_goal_floor_mat = floor_mat
	else:
		_right_goal_floor_mat = floor_mat

	var f_box := BoxMesh.new()
	f_box.size = Vector3(goal_d, 0.06, goal_w)
	var f_inst := MeshInstance3D.new()
	f_inst.mesh = f_box
	f_inst.material_override = floor_mat
	f_inst.position = Vector3(side_sign * goal_d * 0.5, 0.01, 0.0)
	g_pivot.add_child(f_inst)

	# Chunky coral-pink arched goal hoop
	var arch_mat := _make_mat(Color("#F2667B"), 0.36)
	var post_mat := _make_mat(PopUITheme.CREAM, 0.44)
	if is_left:
		_left_goal_arch_mat = arch_mat
	else:
		_right_goal_arch_mat = arch_mat

	# Two vertical goalposts right on the goal line
	for sz in [-1.0, 1.0]:
		var p_cyl := CylinderMesh.new()
		p_cyl.top_radius = post_r * 0.72
		p_cyl.bottom_radius = post_r * 0.85
		p_cyl.height = goal_h * 0.78
		p_cyl.radial_segments = 16
		var p_inst := MeshInstance3D.new()
		p_inst.mesh = p_cyl
		p_inst.material_override = arch_mat
		p_inst.position = Vector3(0.0, goal_h * 0.39, sz * goal_w * 0.5)
		g_pivot.add_child(p_inst)

		# Cream clay collar at post base
		var col_cyl := CylinderMesh.new()
		col_cyl.top_radius = post_r * 1.02
		col_cyl.bottom_radius = post_r * 1.08
		col_cyl.height = 0.24
		col_cyl.radial_segments = 16
		var col_inst := MeshInstance3D.new()
		col_inst.mesh = col_cyl
		col_inst.material_override = post_mat
		col_inst.position = Vector3(0.0, 0.12, sz * goal_w * 0.5)
		g_pivot.add_child(col_inst)

	# Arched top bar built from smooth curved segments
	var arch_segs := 12
	for k in range(arch_segs):
		var t0 := float(k) / float(arch_segs)
		var t1 := float(k + 1) / float(arch_segs)
		var z0 := lerpf(-goal_w * 0.5, goal_w * 0.5, t0)
		var z1 := lerpf(-goal_w * 0.5, goal_w * 0.5, t1)
		var y0 := goal_h * 0.76 + sin(t0 * PI) * 0.78
		var y1 := goal_h * 0.76 + sin(t1 * PI) * 0.78
		var seg_vec := Vector3(0.0, y1 - y0, z1 - z0)
		var seg_len := seg_vec.length()
		var seg_cyl := CylinderMesh.new()
		seg_cyl.top_radius = post_r * 0.68
		seg_cyl.bottom_radius = post_r * 0.68
		seg_cyl.height = seg_len + 0.08
		seg_cyl.radial_segments = 12
		var seg_inst := MeshInstance3D.new()
		seg_inst.mesh = seg_cyl
		seg_inst.material_override = arch_mat
		seg_inst.position = Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
		var pitch_ang := atan2(seg_vec.z, seg_vec.y)
		seg_inst.rotation.x = pitch_ang
		g_pivot.add_child(seg_inst)

	# Sleek cream clay ground curb framing the back & side base of the net
	var curb_mat := _make_mat(Color("#F7F0DE"), 0.50)
	var back_wall := BoxMesh.new()
	back_wall.size = Vector3(0.28, 0.30, goal_w + 0.36)
	var bw_inst := MeshInstance3D.new()
	bw_inst.mesh = back_wall
	bw_inst.material_override = curb_mat
	bw_inst.position = Vector3(side_sign * (goal_d + 0.08), 0.15, 0.0)
	g_pivot.add_child(bw_inst)

	# Side ground bars connecting front post collars to the back curb
	for sz: float in [-1.0, 1.0]:
		var side_bar := BoxMesh.new()
		side_bar.size = Vector3(goal_d + 0.12, 0.18, 0.16)
		var sb_inst := MeshInstance3D.new()
		sb_inst.mesh = side_bar
		sb_inst.material_override = curb_mat
		sb_inst.position = Vector3(side_sign * (goal_d * 0.5), 0.09, sz * goal_w * 0.5)
		g_pivot.add_child(sb_inst)

	# Slim rear stanchions & arched rear rim supporting the 3D woven net
	var back_post_h := goal_h * 0.62
	var stanchion_r := post_r * 0.38
	for sz: float in [-1.0, 1.0]:
		# Rear vertical stanchion post
		var bp_cyl := CylinderMesh.new()
		bp_cyl.top_radius = stanchion_r
		bp_cyl.bottom_radius = stanchion_r * 1.12
		bp_cyl.height = back_post_h
		bp_cyl.radial_segments = 10
		var bp_inst := MeshInstance3D.new()
		bp_inst.mesh = bp_cyl
		bp_inst.material_override = post_mat
		bp_inst.position = Vector3(side_sign * goal_d, back_post_h * 0.5, sz * goal_w * 0.5)
		g_pivot.add_child(bp_inst)

		# Sloped upper side stanchion bar from front post top to rear stanchion top
		var p_from := Vector3(0.0, goal_h * 0.76, sz * goal_w * 0.5)
		var p_to := Vector3(side_sign * goal_d, back_post_h, sz * goal_w * 0.5)
		var s_vec := p_to - p_from
		var s_cyl := CylinderMesh.new()
		s_cyl.top_radius = stanchion_r
		s_cyl.bottom_radius = stanchion_r
		s_cyl.height = s_vec.length() + 0.06
		s_cyl.radial_segments = 10
		var s_inst := MeshInstance3D.new()
		s_inst.mesh = s_cyl
		s_inst.material_override = post_mat
		s_inst.position = (p_from + p_to) * 0.5
		s_inst.basis = _basis_align_y(s_vec.normalized())
		g_pivot.add_child(s_inst)

	# Curved rear top arch bar connecting the two rear stanchions
	var back_arch_segs := 10
	for k in range(back_arch_segs):
		var t0 := float(k) / float(back_arch_segs)
		var t1 := float(k + 1) / float(back_arch_segs)
		var p0 := Vector3(side_sign * goal_d, back_post_h + sin(t0 * PI) * 0.46, lerpf(-goal_w * 0.5, goal_w * 0.5, t0))
		var p1 := Vector3(side_sign * goal_d, back_post_h + sin(t1 * PI) * 0.46, lerpf(-goal_w * 0.5, goal_w * 0.5, t1))
		var sv := p1 - p0
		var rc_cyl := CylinderMesh.new()
		rc_cyl.top_radius = stanchion_r * 0.92
		rc_cyl.bottom_radius = stanchion_r * 0.92
		rc_cyl.height = sv.length() + 0.05
		rc_cyl.radial_segments = 10
		var rc_inst := MeshInstance3D.new()
		rc_inst.mesh = rc_cyl
		rc_inst.material_override = post_mat
		rc_inst.position = (p0 + p1) * 0.5
		rc_inst.basis = _basis_align_y(sv.normalized())
		g_pivot.add_child(rc_inst)

	# Dedicated NetPivot anchored at x = 0 (goal line) so rippling/flexing billows cleanly from the posts!
	var net_pivot := Node3D.new()
	net_pivot.name = "NetPivot"
	g_pivot.add_child(net_pivot)
	if is_left:
		_left_goal_net_pivot = net_pivot
	else:
		_right_goal_net_pivot = net_pivot

	# Crisp soft-clay woven cord material (high contrast against teal/ochre backdrop & green turf)
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color("#FCF8F0")
	cord_mat.roughness = 0.58
	cord_mat.metallic = 0.0
	if is_left:
		_left_goal_cord_mat = cord_mat
	else:
		_right_goal_cord_mat = cord_mat

	# Subtle translucent inner net backing for soft 3D clay volume & goal-flash glow
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(1.0, 0.98, 0.93, 0.16)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_mat.roughness = 0.86
	if is_left:
		_left_goal_net_mat = net_mat
	else:
		_right_goal_net_mat = net_mat

	var net_meshes := _build_3d_goal_net_meshes(side_sign, goal_w, goal_d, goal_h, back_post_h)

	var cord_inst := MeshInstance3D.new()
	cord_inst.name = "WovenNetCords"
	cord_inst.mesh = net_meshes["cords"]
	cord_inst.material_override = cord_mat
	cord_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net_pivot.add_child(cord_inst)

	var shell_inst := MeshInstance3D.new()
	shell_inst.name = "NetVolumeShell"
	shell_inst.mesh = net_meshes["shell"]
	shell_inst.material_override = net_mat
	shell_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net_pivot.add_child(shell_inst)

	if _confetti_root == null:
		_confetti_root = Node3D.new()
		_confetti_root.name = "GoalConfetti3D"
		_stadium_root.add_child(_confetti_root)
		var ribbon := BoxMesh.new()
		ribbon.size = Vector3(0.34, 0.07, 0.16)
		var bead := SphereMesh.new()
		bead.radius = 0.14
		bead.height = 0.28
		bead.radial_segments = 8
		bead.rings = 5
		var star_cyl := CylinderMesh.new()
		star_cyl.top_radius = 0.16
		star_cyl.bottom_radius = 0.16
		star_cyl.height = 0.08
		star_cyl.radial_segments = 6
		_confetti_meshes = [ribbon, bead, star_cyl]
		_confetti_pool.clear()
		for ci in range(CONFETTI_POOL_SIZE):
			var inst := MeshInstance3D.new()
			inst.mesh = _confetti_meshes[ci % _confetti_meshes.size()]
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.visible = false
			_confetti_root.add_child(inst)
			_confetti_pool.append(inst)

	return g_pivot


static func _basis_align_y(up_dir: Vector3) -> Basis:
	var y_axis := up_dir.normalized()
	var ref := Vector3.RIGHT if absf(y_axis.dot(Vector3.RIGHT)) < 0.92 else Vector3.FORWARD
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)


static func _append_cord_segment(st: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	var seg := b - a
	var seg_len := seg.length()
	if seg_len < 0.001:
		return
	var dir := seg / seg_len
	var ref := Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
	var u := dir.cross(ref).normalized() * radius
	var v := dir.cross(u).normalized() * radius

	# 4-sided diamond prism cord (clean chunky 3D silhouette, low triangle count)
	var a0 := a + u
	var a1 := a + v
	var a2 := a - u
	var a3 := a - v
	var b0 := b + u
	var b1 := b + v
	var b2 := b - u
	var b3 := b - v

	var ring_a: Array[Vector3] = [a0, a1, a2, a3]
	var ring_b: Array[Vector3] = [b0, b1, b2, b3]
	for k in range(4):
		var kn := (k + 1) % 4
		var p0 := ring_a[k]
		var p1 := ring_a[kn]
		var p2 := ring_b[kn]
		var p3 := ring_b[k]
		var n := (p1 - p0).cross(p3 - p0).normalized()
		st.set_normal(n)
		st.add_vertex(p0)
		st.set_normal(n)
		st.add_vertex(p1)
		st.set_normal(n)
		st.add_vertex(p2)
		st.set_normal(n)
		st.add_vertex(p0)
		st.set_normal(n)
		st.add_vertex(p2)
		st.set_normal(n)
		st.add_vertex(p3)


static func _append_shell_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	var n := (p1 - p0).cross(p3 - p0).normalized()
	st.set_normal(n)
	st.add_vertex(p0)
	st.set_normal(n)
	st.add_vertex(p1)
	st.set_normal(n)
	st.add_vertex(p2)
	st.set_normal(n)
	st.add_vertex(p0)
	st.set_normal(n)
	st.add_vertex(p2)
	st.set_normal(n)
	st.add_vertex(p3)


static func _build_3d_goal_net_meshes(side_sign: float, goal_w: float, goal_d: float, goal_h: float, back_post_h: float) -> Dictionary:
	var cord_st := SurfaceTool.new()
	cord_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shell_st := SurfaceTool.new()
	shell_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w := goal_w * 0.5
	var cord_r := 0.029
	var cols := 12
	var roof_rows := 4
	var back_rows := 6
	var side_cols := 4
	var side_rows := 6
	var ground_y := 0.14

	# Helper lambdas for the arched top curves
	var front_arch_y := func(t: float) -> float:
		return goal_h * 0.76 + sin(t * PI) * 0.78
	var back_arch_y := func(t: float) -> float:
		return back_post_h + sin(t * PI) * 0.46

	# 1. ROOF NET (drapes from front red clay arch to rear top arch with gentle sag)
	var roof_pts: Array = []
	for r in range(roof_rows + 1):
		var v := float(r) / float(roof_rows)
		var row_arr: Array[Vector3] = []
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var z := lerpf(-half_w, half_w, u)
			var x := side_sign * lerpf(0.0, goal_d, v)
			var y_f: float = front_arch_y.call(u)
			var y_b: float = back_arch_y.call(u)
			var sag := -sin(v * PI) * 0.06 * (0.4 + 0.6 * sin(u * PI))
			var y := lerpf(y_f, y_b, v) + sag
			row_arr.append(Vector3(x, y, z))
		roof_pts.append(row_arr)

	for r in range(roof_rows + 1):
		for c in range(cols):
			_append_cord_segment(cord_st, roof_pts[r][c], roof_pts[r][c + 1], cord_r)
	for c in range(cols + 1):
		for r in range(roof_rows):
			_append_cord_segment(cord_st, roof_pts[r][c], roof_pts[r + 1][c], cord_r)
	for r in range(roof_rows):
		for c in range(cols):
			_append_shell_quad(shell_st, roof_pts[r][c], roof_pts[r][c + 1], roof_pts[r + 1][c + 1], roof_pts[r + 1][c])

	# 2. BACK NET (drops from rear top arch down to ground curb with subtle outward belly)
	var back_pts: Array = []
	for r in range(back_rows + 1):
		var v := float(r) / float(back_rows)
		var row_arr: Array[Vector3] = []
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var z := lerpf(-half_w, half_w, u)
			var y_top: float = back_arch_y.call(u)
			var y := lerpf(y_top, ground_y, v)
			var belly := sin(v * PI) * sin(u * PI) * 0.11
			var x := side_sign * (goal_d + belly)
			row_arr.append(Vector3(x, y, z))
		back_pts.append(row_arr)

	for r in range(back_rows + 1):
		for c in range(cols):
			_append_cord_segment(cord_st, back_pts[r][c], back_pts[r][c + 1], cord_r)
	for c in range(cols + 1):
		for r in range(back_rows):
			_append_cord_segment(cord_st, back_pts[r][c], back_pts[r + 1][c], cord_r)
	for r in range(back_rows):
		for c in range(cols):
			_append_shell_quad(shell_st, back_pts[r][c], back_pts[r][c + 1], back_pts[r + 1][c + 1], back_pts[r + 1][c])

	# 3. LEFT & RIGHT SIDE NETS (connect front goalposts, sloped top rails, rear posts & ground bars)
	for sz: float in [-1.0, 1.0]:
		var z_side := sz * half_w
		var side_pts: Array = []
		for r in range(side_rows + 1):
			var v := float(r) / float(side_rows)
			var row_arr: Array[Vector3] = []
			for c in range(side_cols + 1):
				var u := float(c) / float(side_cols)
				var x := side_sign * lerpf(0.0, goal_d, u)
				var y_top := lerpf(goal_h * 0.76, back_post_h, u)
				var y := lerpf(y_top, ground_y, v)
				var side_belly := sin(v * PI) * sin(u * PI) * 0.05 * sz
				row_arr.append(Vector3(x, y, z_side + side_belly))
			side_pts.append(row_arr)

		for r in range(side_rows + 1):
			for c in range(side_cols):
				_append_cord_segment(cord_st, side_pts[r][c], side_pts[r][c + 1], cord_r)
		for c in range(side_cols + 1):
			for r in range(side_rows):
				_append_cord_segment(cord_st, side_pts[r][c], side_pts[r + 1][c], cord_r)
		for r in range(side_rows):
			for c in range(side_cols):
				_append_shell_quad(shell_st, side_pts[r][c], side_pts[r][c + 1], side_pts[r + 1][c + 1], side_pts[r + 1][c])

	return {
		"cords": cord_st.commit(),
		"shell": shell_st.commit(),
	}


func _setup_entities() -> void:
	all_athletes.clear()
	player_team.clear()
	rival_team.clear()

	for child in athletes_root.get_children():
		if child is StreetAthlete:
			var ath: StreetAthlete = child
			ath.setup_team_visuals()
			all_athletes.append(ath)
			if ath.team_id == 0:
				player_team.append(ath)
			else:
				rival_team.append(ath)

	player_team.sort_custom(func(a, b): return a.squad_index < b.squad_index)
	rival_team.sort_custom(func(a, b): return a.squad_index < b.squad_index)


func _connect_hud() -> void:
	hud.pause_requested.connect(_toggle_pause)
	hud.resume_requested.connect(_resume_match)
	hud.rematch_requested.connect(_restart_match)
	hud.menu_requested.connect(_go_to_menu)
	hud.magic_item_requested.connect(_on_player_magic_item_pressed)


func _start_kickoff(is_opening: bool, show_kickoff_banner: bool = true) -> void:
	phase = MatchPhase.KICKOFF_BANNER
	phase_timer = 0.75 if is_opening else 0.50
	_cancel_drag()
	_clear_active_magic_effects(true)
	_place_kickoff_positions()
	hud.set_phase_state(false, aim_duration, aim_duration)
	_sync_hud_magic_state()

	if show_kickoff_banner:
		if is_opening:
			hud.show_banner("KICK OFF!", "TAP & DRAG ANY PLAYER TO AIM!", PopUITheme.YELLOW, 0.65)
		else:
			hud.show_banner("NEXT KICK-OFF!", "SET YOUR SHOTS!", PopUITheme.CYAN, 0.45)
		AudioManager.play_sfx("whistle", 0.03, -2.0)


func _place_kickoff_positions() -> void:
	var cx := PITCH_CENTER.x
	var cy := PITCH_CENTER.y
	ball.reset_to(Vector2(cx, cy))

	# Balanced diamond kickoff formation (no fixed roles — everyone attacks & defends dynamically)
	var p_offsets := [
		Vector2(-94.0, 0.0),
		Vector2(-186.0, -108.0),
		Vector2(-212.0, 104.0),
		Vector2(-364.0, 0.0),
	]
	var r_offsets := [
		Vector2(94.0, 0.0),
		Vector2(186.0, 108.0),
		Vector2(212.0, -104.0),
		Vector2(364.0, 0.0),
	]
	for i in range(player_team.size()):
		player_team[i].reset_to(Vector2(cx, cy) + p_offsets[i % p_offsets.size()])
	for i in range(rival_team.size()):
		rival_team[i].reset_to(Vector2(cx, cy) + r_offsets[i % r_offsets.size()])


func _start_aiming_phase() -> void:
	phase = MatchPhase.AIMING
	turn_number += 1
	aim_time_left = aim_duration
	_cancel_drag()
	_teammate_react_pulse.clear()
	_ai_brain.invalidate_turn_cache()
	_reactive_ai_dirty = false
	_reactive_ai_cooldown = 0.0
	_last_reactive_drag_vec = Vector2.INF
	_cached_traj_ath = null
	_cached_traj_vel = Vector2.INF

	for ath in all_athletes:
		ath.velocity = Vector2.ZERO
		ath.capture_prev_pos()
		ath.clear_aim()
	ball.velocity = Vector2.ZERO
	ball.capture_prev_pos()
	ball.clear_magic_state()

	_maybe_spawn_pitch_pickup()

	# Plan player teammates immediately so their intent arrows appear with zero delay,
	# and stagger rival team planning by 1 frame so entering AIMING never hitches!
	_replan_reactive_teammates(false, false)
	_pending_rival_plan = true
	_sync_hud_aim_state()
	_sync_hud_magic_state()


func _begin_resolution(auto_kick_unaimed: bool = false) -> void:
	if phase != MatchPhase.AIMING:
		return

	# Ensure rival team has planned if the player kicked on frame 0
	if _pending_rival_plan:
		_pending_rival_plan = false
		_ai_brain.plan_team(self, rival_team, player_team, 1, GameState.get_difficulty(), {}, false)
		_evaluate_rival_magic_activation()

	# If timer expired mid-drag and the drag is valid, lock it in before launching
	if auto_kick_unaimed and _dragging_athlete != null and is_instance_valid(_dragging_athlete):
		var live_vel := _compute_launch_velocity(_dragging_athlete, _drag_pitch_pos, _drag_anchor_pos)
		if live_vel.length() > 10.0:
			_dragging_athlete.set_manual_aim(live_vel)

	_cancel_drag()
	_reactive_ai_dirty = false

	# Final reactive pass right before launch: any teammate not manually aimed gets an optimal AI move
	_replan_reactive_teammates(false, true)
	phase = MatchPhase.RESOLUTION
	resolution_elapsed = 0.0

	var launched_any := false
	for ath in all_athletes:
		ath.capture_prev_pos()
		if ath.has_aim:
			var spd := ath.aim_velocity.length()
			var puff_col := PopUITheme.YELLOW if ath.is_manual_aim else PopUITheme.CREAM
			if ath.active_magic_item == MagicItems.ItemType.POWER_SURGE:
				puff_col = MagicItems.get_primary_color(MagicItems.ItemType.POWER_SURGE)
			elif ath.active_magic_item == MagicItems.ItemType.TURBO_BOOST:
				puff_col = MagicItems.get_primary_color(MagicItems.ItemType.TURBO_BOOST)
				_spawn_clay_puffs(ath.pos2d - ath.aim_velocity.normalized() * 20.0, PopUITheme.YELLOW, 6, 220.0)
			elif ath.frost_chilled:
				puff_col = MagicItems.get_accent_color(MagicItems.ItemType.FROST_TRAP)
			_spawn_clay_puffs(ath.pos2d - ath.aim_velocity.normalized() * 18.0, puff_col, 9 if ath.active_magic_item == MagicItems.ItemType.TURBO_BOOST else (7 if spd > 550.0 else 4), 195.0 if ath.active_magic_item == MagicItems.ItemType.TURBO_BOOST else 165.0)
			ath.launch_queued_aim()
			launched_any = true
	ball.capture_prev_pos()

	if launched_any:
		AudioManager.play_sfx("dash", 0.05, -2.5)
		_shake_strength = maxf(_shake_strength, 0.16)
	else:
		AudioManager.play_sfx("click", 0.04, -5.0)

	hud.set_phase_state(false, 0.0, aim_duration)
	_sync_hud_magic_state()


func _sync_hud_aim_state() -> void:
	hud.set_phase_state(
		phase == MatchPhase.AIMING,
		aim_time_left,
		aim_duration
	)


# =============================================================================
# MAGICAL PITCH PICKUPS & 1-TURN POWER-UPS
# =============================================================================

func _sync_hud_magic_state() -> void:
	if hud == null:
		return
	hud.update_magic_items(
		player_held_items,
		player_active_item,
		rival_held_items,
		rival_active_item,
		phase == MatchPhase.AIMING
	)


func _spawn_floating_callout(pitch_pos: Vector2, text: String, bg_col: Color) -> void:
	if _floating_callouts.size() >= MAX_CALLOUTS:
		_floating_callouts.pop_front()
	_floating_callouts.append({
		"pos": pitch_pos,
		"text": text,
		"color": bg_col,
		"life": 1.35,
		"max_life": 1.35,
	})


func _maybe_spawn_pitch_pickup() -> void:
	if _pickups_root == null:
		return
	# Clean any freed refs
	for i in range(_active_pickups.size() - 1, -1, -1):
		if not is_instance_valid(_active_pickups[i]) or _active_pickups[i].is_collected:
			_active_pickups.remove_at(i)

	_turns_until_pickup -= 1
	if _turns_until_pickup > 0:
		return
	_turns_until_pickup = randi_range(2, 3)

	if _active_pickups.size() >= MAX_PITCH_PICKUPS:
		return

	# Find a clear neutral/midfield spawn spot well away from both goals
	var spawn_pos := Vector2.ZERO
	var found := false
	for _attempt in range(28):
		var cand := Vector2(
			randf_range(PITCH_CENTER.x - 210.0, PITCH_CENTER.x + 210.0),
			randf_range(PITCH_RECT.position.y + 68.0, PITCH_RECT.end.y - 68.0)
		)
		if ball != null and cand.distance_to(ball.pos2d) < 82.0:
			continue
		var too_close := false
		for ath in all_athletes:
			if cand.distance_to(ath.pos2d) < ath.body_radius + 42.0:
				too_close = true
				break
		if too_close:
			continue
		for p in _active_pickups:
			if is_instance_valid(p) and cand.distance_to(p.pos2d) < 128.0:
				too_close = true
				break
		if not too_close:
			spawn_pos = cand
			found = true
			break

	if not found:
		spawn_pos = Vector2(PITCH_CENTER.x + randf_range(-110.0, 110.0), PITCH_CENTER.y + randf_range(-110.0, 110.0))

	var item_type := MagicItems.pick_random_type(_last_spawned_item_type)
	_last_spawned_item_type = item_type

	var pickup_node: MagicalPickup = PICKUP_SCENE.instantiate() as MagicalPickup
	pickup_node.item_type = item_type
	pickup_node.pos2d = spawn_pos
	_pickups_root.add_child(pickup_node)
	_active_pickups.append(pickup_node)

	var col := MagicItems.get_primary_color(item_type)
	_spawn_clay_puffs(spawn_pos, col, 10, 150.0)
	_spawn_clay_puffs(spawn_pos, PopUITheme.CREAM, 6, 115.0)
	_spawn_impact_ring(spawn_pos, col, 52.0)
	AudioManager.play_sfx("pickup", 0.12, -8.5)


func _check_pickup_collisions() -> void:
	if _active_pickups.is_empty():
		return
	for i in range(_active_pickups.size() - 1, -1, -1):
		var pickup: MagicalPickup = _active_pickups[i]
		if not is_instance_valid(pickup) or pickup.is_collected:
			_active_pickups.remove_at(i)
			continue
		for ath in all_athletes:
			var min_d := ath.body_radius + pickup.pickup_radius
			if ath.pos2d.distance_squared_to(pickup.pos2d) <= min_d * min_d:
				var inv: Array[int] = player_held_items if ath.team_id == 0 else rival_held_items
				if inv.size() >= MagicItems.MAX_INVENTORY_SIZE:
					# Inventory full (4/4): leave pickup on the pitch until the team uses an item
					if ath.team_id == 0 and _full_callout_cooldown <= 0.0:
						_full_callout_cooldown = 1.25
						_spawn_floating_callout(pickup.pos2d, "FULL (4/4) — USE ONE!", PopUITheme.CORAL)
						AudioManager.play_sfx("click", 0.08, -6.0)
					continue

				var item_type := pickup.item_type
				var col := MagicItems.get_primary_color(item_type)
				var item_name := MagicItems.get_short_name(item_type)
				inv.append(item_type)
				if ath.team_id == 0:
					_spawn_floating_callout(pickup.pos2d, "+ %s (%d/4)" % [item_name, inv.size()], col)
				else:
					_rival_item_hold_turns = 0
					_spawn_floating_callout(pickup.pos2d, "RIVAL: %s (%d/4)" % [item_name, inv.size()], col)

				ath.trigger_pickup_pop()
				pickup.collect_and_pop()
				_active_pickups.remove_at(i)

				_spawn_clay_puffs(pickup.pos2d, col, 14, 220.0)
				_spawn_clay_puffs(pickup.pos2d, PopUITheme.CREAM, 8, 175.0)
				_spawn_impact_ring(pickup.pos2d, col, 64.0)
				_spawn_impact_ring(pickup.pos2d, PopUITheme.YELLOW, 46.0)
				AudioManager.play_sfx("pickup", 0.05, -1.5)
				_shake_strength = maxf(_shake_strength, 0.10)
				_sync_hud_magic_state()
				break


func _on_player_magic_item_pressed(slot_index: int = 0) -> void:
	if is_paused or phase != MatchPhase.AIMING:
		return
	if player_active_item != MagicItems.ItemType.NONE:
		return
	if slot_index < 0 or slot_index >= player_held_items.size():
		return
	_activate_team_magic_item(0, slot_index)


func _activate_team_magic_item(team_id: int, slot_index: int = 0) -> bool:
	if phase != MatchPhase.AIMING:
		return false
	var inv: Array[int] = player_held_items if team_id == 0 else rival_held_items
	if slot_index < 0 or slot_index >= inv.size():
		return false
	if team_id == 0 and player_active_item != MagicItems.ItemType.NONE:
		return false
	if team_id == 1 and rival_active_item != MagicItems.ItemType.NONE:
		return false

	var item_type: int = inv[slot_index]
	if item_type == MagicItems.ItemType.NONE:
		return false
	inv.remove_at(slot_index)

	if team_id == 0:
		player_active_item = item_type
	else:
		rival_active_item = item_type
		_rival_item_hold_turns = 0

	var team_arr: Array[StreetAthlete] = player_team if team_id == 0 else rival_team
	var opp_arr: Array[StreetAthlete] = rival_team if team_id == 0 else player_team
	var col := MagicItems.get_primary_color(item_type)
	var accent := MagicItems.get_accent_color(item_type)
	var item_name := MagicItems.get_short_name(item_type)

	match item_type:
		MagicItems.ItemType.POWER_SURGE:
			for ath in team_arr:
				ath.set_magic_buff(MagicItems.ItemType.POWER_SURGE)
				if ath.has_aim:
					ath.aim_velocity = (ath.aim_velocity * 1.32).limit_length(ath.max_launch_speed)
				_spawn_clay_puffs(ath.pos2d, col, 10, 175.0)
				_spawn_impact_ring(ath.pos2d, PopUITheme.YELLOW, 52.0)

		MagicItems.ItemType.TITAN_SIZE:
			for ath in team_arr:
				ath.set_magic_buff(MagicItems.ItemType.TITAN_SIZE)
				_spawn_clay_puffs(ath.pos2d, col, 12, 185.0)
				_spawn_impact_ring(ath.pos2d, col, 64.0)
			# Gently separate any enlarged discs from walls, goalposts, shields, ball, or neighbours immediately
			for _sep in range(3):
				for ath in team_arr:
					_collide_disc_walls(ath)
					_collide_disc_goalposts(ath)
				for i in range(all_athletes.size()):
					for j in range(i + 1, all_athletes.size()):
						var a := all_athletes[i]
						var b := all_athletes[j]
						var diff := b.pos2d - a.pos2d
						var d := diff.length()
						var min_d := a.body_radius + b.body_radius
						if d < min_d and d > 0.001:
							var nrm := diff / d
							var push := (min_d - d) * 0.5
							a.pos2d -= nrm * push
							b.pos2d += nrm * push
				if ball != null:
					for ath in team_arr:
						var bdiff := ball.pos2d - ath.pos2d
						var bd := bdiff.length()
						var bmin := ath.body_radius + ball.radius
						if bd < bmin and bd > 0.001:
							var bnrm := bdiff / bd
							var bpush := bmin - bd
							ath.pos2d -= bnrm * (bpush * 0.75)
							ball.pos2d += bnrm * (bpush * 0.25)
					_collide_ball_walls()
					_collide_ball_goalposts()
				_collide_active_goal_shields()
			for ath in all_athletes:
				ath.capture_prev_pos()
			if ball != null:
				ball.capture_prev_pos()

		MagicItems.ItemType.GOAL_SHIELD:
			var shield_node := _left_shield_node if team_id == 0 else _right_shield_node
			var shield_x := (PITCH_RECT.position.x + GOAL_SHIELD_OFFSET) if team_id == 0 else (PITCH_RECT.end.x - GOAL_SHIELD_OFFSET)
			if shield_node != null:
				shield_node.visible = true
				shield_node.scale = Vector3(1.0, 0.05, 1.0)
				if team_id == 0:
					if _left_shield_tween != null and _left_shield_tween.is_valid():
						_left_shield_tween.kill()
					_left_shield_tween = create_tween()
					_left_shield_tween.tween_property(shield_node, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				else:
					if _right_shield_tween != null and _right_shield_tween.is_valid():
						_right_shield_tween.kill()
					_right_shield_tween = create_tween()
					_right_shield_tween.tween_property(shield_node, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_spawn_clay_puffs(Vector2(shield_x, PITCH_CENTER.y), col, 18, 220.0)
			_spawn_impact_ring(Vector2(shield_x, PITCH_CENTER.y), col, 74.0)

		MagicItems.ItemType.BALL_MAGNET:
			for ath in team_arr:
				ath.set_magic_buff(MagicItems.ItemType.BALL_MAGNET)
				_spawn_clay_puffs(ath.pos2d, col, 8, 145.0)
			_spawn_impact_ring(ball.pos2d, col, 68.0)

		MagicItems.ItemType.TURBO_BOOST:
			for ath in team_arr:
				ath.set_magic_buff(MagicItems.ItemType.TURBO_BOOST)
				if ath.has_aim:
					ath.aim_velocity = (ath.aim_velocity * 1.48).limit_length(ath.max_launch_speed)
				_spawn_clay_puffs(ath.pos2d, col, 11, 195.0)
				_spawn_clay_puffs(ath.pos2d, PopUITheme.YELLOW, 5, 145.0)
				_spawn_impact_ring(ath.pos2d, accent, 58.0)

		MagicItems.ItemType.FROST_TRAP:
			for opp in opp_arr:
				opp.set_frost_chilled(true)
				_spawn_clay_puffs(opp.pos2d, col, 10, 165.0)
				_spawn_clay_puffs(opp.pos2d, accent, 7, 130.0)
				_spawn_impact_ring(opp.pos2d, col, 60.0)

		MagicItems.ItemType.SHOCKWAVE:
			for ath in team_arr:
				ath.set_magic_buff(MagicItems.ItemType.SHOCKWAVE)
				_spawn_clay_puffs(ath.pos2d, col, 9, 160.0)
				_spawn_impact_ring(ath.pos2d, accent, 58.0)

	var callout_pos := Vector2(PITCH_CENTER.x - 160.0 if team_id == 0 else PITCH_CENTER.x + 160.0, PITCH_CENTER.y - 60.0)
	var label_txt := ("★ %s!" % item_name) if team_id == 0 else ("RIVAL ★ %s!" % item_name)
	_spawn_floating_callout(callout_pos, label_txt, col)

	AudioManager.play_magic_activation_sfx(item_type, 0.03, -1.0)
	_shake_strength = maxf(_shake_strength, 0.14)
	_cached_traj_vel = Vector2.INF
	_ai_brain.invalidate_turn_cache()
	if team_id == 0:
		_replan_reactive_teammates(true, false)
		if item_type == MagicItems.ItemType.FROST_TRAP:
			_ai_brain.plan_team(self, rival_team, player_team, 1, GameState.get_difficulty(), {}, false)
	else:
		if item_type in [
			MagicItems.ItemType.TITAN_SIZE,
			MagicItems.ItemType.POWER_SURGE,
			MagicItems.ItemType.GOAL_SHIELD,
			MagicItems.ItemType.TURBO_BOOST,
			MagicItems.ItemType.FROST_TRAP,
			MagicItems.ItemType.BALL_MAGNET,
			MagicItems.ItemType.SHOCKWAVE,
		]:
			_ai_brain.plan_team(self, rival_team, player_team, 1, GameState.get_difficulty(), {}, false)
		if item_type in [
			MagicItems.ItemType.FROST_TRAP,
			MagicItems.ItemType.GOAL_SHIELD,
			MagicItems.ItemType.TITAN_SIZE,
		]:
			_replan_reactive_teammates(true, false)
	_sync_hud_magic_state()
	return true


func _evaluate_rival_magic_activation() -> void:
	if phase != MatchPhase.AIMING:
		return
	if rival_held_items.is_empty() or rival_active_item != MagicItems.ItemType.NONE:
		return
	_rival_item_hold_turns += 1
	var eff_hold := _rival_item_hold_turns + (2 if rival_held_items.size() >= MagicItems.MAX_INVENTORY_SIZE else 0)
	var best_slot := _ai_brain.choose_best_magic_item_slot(self, rival_team, player_team, 1, rival_held_items, eff_hold)
	if best_slot >= 0:
		_activate_team_magic_item(1, best_slot)


func _clear_active_magic_effects(instant: bool = false) -> void:
	player_active_item = MagicItems.ItemType.NONE
	rival_active_item = MagicItems.ItemType.NONE
	for ath in all_athletes:
		ath.clear_magic_buff(instant)
	if ball != null:
		ball.clear_magic_state()
	if _left_shield_tween != null and _left_shield_tween.is_valid():
		_left_shield_tween.kill()
	if _right_shield_tween != null and _right_shield_tween.is_valid():
		_right_shield_tween.kill()
	if _left_shield_node != null:
		_left_shield_node.visible = false
	if _right_shield_node != null:
		_right_shield_node.visible = false
	_left_shield_bounce = 0.0
	_right_shield_bounce = 0.0
	_sync_hud_magic_state()


func _collide_entity_with_shield(pos: Vector2, vel: Vector2, rad: float, is_left: bool, is_ball: bool) -> Dictionary:
	var shield_x := (PITCH_RECT.position.x + GOAL_SHIELD_OFFSET) if is_left else (PITCH_RECT.end.x - GOAL_SHIELD_OFFSET)
	var y_min := GOAL_Y_MIN - GOAL_SHIELD_Y_PAD
	var y_max := GOAL_Y_MAX + GOAL_SHIELD_Y_PAD
	var closest_y := clampf(pos.y, y_min, y_max)
	var closest := Vector2(shield_x, closest_y)
	var diff := pos - closest
	var dist_sq := diff.length_squared()
	var min_d := rad + GOAL_SHIELD_HALF_THICK
	if dist_sq >= min_d * min_d:
		return {"hit": false}

	var dist := sqrt(dist_sq)
	var normal: Vector2
	if dist > 0.001:
		normal = diff / dist
	else:
		normal = Vector2.RIGHT if is_left else Vector2.LEFT

	var new_pos := closest + normal * min_d
	var new_vel := vel
	var vn := vel.dot(normal)
	var imp := 0.0
	if vn < 0.0:
		imp = absf(vn)
		var out_n := maxf(imp * GOAL_SHIELD_RESTITUTION, 240.0 if is_ball else 180.0)
		var tang := vel - normal * vn
		new_vel = tang * 0.94 + normal * out_n
		if is_ball:
			new_vel = new_vel.limit_length(ball.get_effective_max_speed())
		if is_left:
			_left_shield_bounce = 1.0
		else:
			_right_shield_bounce = 1.0
		if imp > 55.0:
			var col := MagicItems.get_primary_color(MagicItems.ItemType.GOAL_SHIELD)
			_spawn_clay_puffs(closest, col, 8, clampf(imp * 0.36, 110.0, 240.0))
			_spawn_impact_ring(closest, col, clampf(imp * 0.08, 30.0, 62.0))
			if _sfx_cooldown <= 0.0:
				AudioManager.play_sfx("shield", 0.08, -2.0)
				_sfx_cooldown = 0.055
			_shake_strength = maxf(_shake_strength, clampf(imp * 0.00034, 0.08, 0.24))
			if is_ball and imp > 240.0:
				_spawn_floating_callout(closest, "SHIELD BLOCK!", col)

	return {"hit": true, "pos": new_pos, "vel": new_vel, "normal": normal, "imp": imp}


func _collide_active_goal_shields() -> void:
	for side_idx in range(2):
		var active := (player_active_item == MagicItems.ItemType.GOAL_SHIELD) if side_idx == 0 else (rival_active_item == MagicItems.ItemType.GOAL_SHIELD)
		if not active:
			continue
		var is_left := (side_idx == 0)

		# Ball vs shield
		var b_res := _collide_entity_with_shield(ball.pos2d, ball.velocity, ball.radius, is_left, true)
		if bool(b_res["hit"]):
			ball.pos2d = b_res["pos"]
			ball.velocity = b_res["vel"]
			if float(b_res["imp"]) > 65.0:
				ball.trigger_impact_squash(b_res["normal"], float(b_res["imp"]))

		# Athletes vs shield
		for ath in all_athletes:
			var a_res := _collide_entity_with_shield(ath.pos2d, ath.velocity, ath.body_radius, is_left, false)
			if bool(a_res["hit"]):
				ath.pos2d = a_res["pos"]
				ath.velocity = a_res["vel"]
				if float(a_res["imp"]) > 75.0:
					ath.trigger_impact_bobble(a_res["normal"], float(a_res["imp"]))


func _find_nearest_athlete_to_ball(team_arr: Array[StreetAthlete]) -> StreetAthlete:
	var best: StreetAthlete = null
	var best_d_sq := INF
	for ath in team_arr:
		var d_sq := ath.pos2d.distance_squared_to(ball.pos2d)
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			best = ath
	return best


func _apply_ball_magnet(dt: float) -> void:
	if ball.is_goal_scored:
		return
	for team_id in range(2):
		var active := (player_active_item == MagicItems.ItemType.BALL_MAGNET) if team_id == 0 else (rival_active_item == MagicItems.ItemType.BALL_MAGNET)
		if not active:
			continue
		var team_arr: Array[StreetAthlete] = player_team if team_id == 0 else rival_team
		var nearest := _find_nearest_athlete_to_ball(team_arr)
		if nearest == null:
			continue
		var to_ath := nearest.pos2d - ball.pos2d
		var dist := to_ath.length()
		var min_stop := nearest.body_radius + ball.radius + 5.0
		if dist > min_stop and dist < MAGNET_PULL_RANGE:
			var falloff := clampf(1.0 - (dist / MAGNET_PULL_RANGE) * 0.52, 0.35, 1.0)
			ball.velocity += (to_ath / dist) * (MAGNET_PULL_ACCEL * falloff * dt)
			ball.velocity = ball.velocity.limit_length(ball.get_effective_max_speed())


func _trigger_shockwave_pulse(ath: StreetAthlete) -> void:
	if not ath.shockwave_armed:
		return
	ath.shockwave_armed = false
	var col := MagicItems.get_primary_color(MagicItems.ItemType.SHOCKWAVE)
	var accent := MagicItems.get_accent_color(MagicItems.ItemType.SHOCKWAVE)
	var opp_arr: Array[StreetAthlete] = rival_team if ath.team_id == 0 else player_team
	var pushed_any := false
	for opp in opp_arr:
		var diff := opp.pos2d - ath.pos2d
		var dist := diff.length()
		if dist < SHOCKWAVE_RADIUS:
			var push_dir := (diff / dist) if dist > 0.001 else (Vector2.RIGHT if ath.team_id == 0 else Vector2.LEFT)
			var falloff := clampf(1.0 - (dist / SHOCKWAVE_RADIUS) * 0.58, 0.36, 1.0)
			var impulse_spd := SHOCKWAVE_IMPULSE * falloff
			opp.velocity += push_dir * impulse_spd
			opp.velocity = opp.velocity.limit_length(opp.max_launch_speed * 1.25)
			opp.trigger_impact_bobble(push_dir, impulse_spd)
			_spawn_clay_puffs(opp.pos2d, col, 6, 180.0)
			pushed_any = true
			if ath.team_id == 0:
				GameState.player_tackles += 1

	ath.trigger_pickup_pop()
	_spawn_impact_ring(ath.pos2d, col, 155.0)
	_spawn_impact_ring(ath.pos2d, accent, 210.0)
	_spawn_clay_puffs(ath.pos2d, col, 14, 260.0)
	_spawn_clay_puffs(ath.pos2d, PopUITheme.CREAM, 8, 210.0)
	if pushed_any:
		_spawn_floating_callout(ath.pos2d, "SHOCKWAVE!", col)
	AudioManager.play_sfx("shockwave_blast", 0.05, -0.5)
	_shake_strength = maxf(_shake_strength, 0.28)


# =============================================================================
# EXACT 3D RAY-PLANE DRAG-TO-AIM INPUT (MOUSE + TOUCH)
# =============================================================================

func _screen_to_pitch(screen_pos: Vector2) -> Vector2:
	if camera == null:
		return PITCH_CENTER
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_origin, ray_dir)
	if hit != null:
		return world_to_pitch(hit as Vector3)
	return PITCH_CENTER


func _pitch_to_screen(p: Vector2, height: float = 0.08) -> Vector2:
	if camera == null:
		return p
	return camera.unproject_position(pitch_to_world(p, height))


func _find_player_at(pitch_pos: Vector2, screen_pos: Vector2, primary_radius: float, fallback_radius: float = 0.0) -> StreetAthlete:
	# Check pitch-plane proximity AND screen-space puck + bobblehead proximity across ALL 4 teammates
	# so clicking anywhere on the character or its halo ring picks up instantly!
	var best: StreetAthlete = null
	var best_dist := primary_radius
	for ath in player_team:
		var d_pitch := ath.pos2d.distance_to(pitch_pos)
		var d_screen_base := _pitch_to_screen(ath.pos2d, 0.20).distance_to(screen_pos)
		var d_screen_head := _pitch_to_screen(ath.pos2d, 0.85).distance_to(screen_pos)
		var eff_d := minf(d_pitch, minf(d_screen_base, d_screen_head) * 0.88)
		if eff_d < best_dist:
			best_dist = eff_d
			best = ath
	if best != null or fallback_radius <= primary_radius:
		return best

	var fb_dist := fallback_radius
	for ath in player_team:
		var d_pitch := ath.pos2d.distance_to(pitch_pos)
		if d_pitch < fb_dist:
			fb_dist = d_pitch
			best = ath
	return best


func _compute_drag_power_ratio(pointer_pitch: Vector2, anchor_pitch: Vector2) -> float:
	var pull_dist := (pointer_pitch - anchor_pitch).length()
	if pull_dist < MIN_PULL_DIST:
		return 0.0
	return clampf((pull_dist - MIN_PULL_DIST) / (MAX_PULL_DIST - MIN_PULL_DIST), 0.0, 1.0)


func _compute_launch_velocity(ath: StreetAthlete, pointer_pitch: Vector2, anchor_pitch: Vector2) -> Vector2:
	var pull_vec := pointer_pitch - anchor_pitch
	var pull_dist := pull_vec.length()
	if pull_dist < MIN_PULL_DIST:
		return Vector2.ZERO
	var ratio := clampf((pull_dist - MIN_PULL_DIST) / (MAX_PULL_DIST - MIN_PULL_DIST), 0.0, 1.0)
	var launch_speed := lerpf(MIN_LAUNCH_SPEED, ath.max_launch_speed, ratio)
	return (-pull_vec.normalized()) * launch_speed


func _begin_drag(ath: StreetAthlete, pitch_pos: Vector2, touch_id: int = -1) -> void:
	_dragging_athlete = ath
	_active_touch_id = touch_id
	_dragging_athlete.is_being_dragged = true
	_dragging_athlete.trigger_pickup_pop()
	_drag_pitch_pos = pitch_pos
	# Always anchor at the exact press point so kick level starts smoothly at 0% and scales continuously as the player drags
	_drag_anchor_pos = pitch_pos
	_dragging_athlete.drag_pull_vec = Vector2.ZERO
	_last_reactive_drag_vec = Vector2.ZERO
	_cached_traj_vel = Vector2.INF
	if _fx_overlay != null:
		_fx_overlay.queue_redraw()
	AudioManager.play_sfx("click", 0.08, -6.0)


func _update_drag(pitch_pos: Vector2) -> void:
	if _dragging_athlete == null or not is_instance_valid(_dragging_athlete):
		return
	_drag_pitch_pos = pitch_pos
	var pull_vec := _drag_pitch_pos - _drag_anchor_pos
	_dragging_athlete.drag_pull_vec = pull_vec
	var preview_vel := _compute_launch_velocity(_dragging_athlete, _drag_pitch_pos, _drag_anchor_pos)
	if preview_vel.length() > 10.0:
		_dragging_athlete.facing_dir = preview_vel.normalized()

	# Mark reactive AI dirty only when aim moved meaningfully; actual replan runs throttled in _process
	# so pointer drag stays 100% zero-lag at 60fps!
	if _last_reactive_drag_vec == Vector2.INF or pull_vec.distance_squared_to(_last_reactive_drag_vec) > 100.0:
		_reactive_ai_dirty = true

	if _fx_overlay != null:
		_fx_overlay.queue_redraw()


func _cancel_drag() -> void:
	if _dragging_athlete != null and is_instance_valid(_dragging_athlete):
		_dragging_athlete.is_being_dragged = false
		_dragging_athlete.drag_pull_vec = Vector2.ZERO
	_dragging_athlete = null
	_active_touch_id = -1
	_cached_traj_ath = null
	_cached_traj_vel = Vector2.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if phase != MatchPhase.FULL_TIME:
			_toggle_pause()


func _input(event: InputEvent) -> void:
	if is_paused or phase != MatchPhase.AIMING or _dragging_athlete == null:
		return

	if event is InputEventMouseMotion and _active_touch_id == -1:
		var mm: InputEventMouseMotion = event
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_update_drag(_screen_to_pitch(mm.position))

	elif event is InputEventMouseButton and _active_touch_id == -1:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var pitch_pos := _screen_to_pitch(mb.position)
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_finish_drag(pitch_pos)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var ath := _dragging_athlete
			_cancel_drag()
			if ath != null and is_instance_valid(ath):
				ath.clear_aim()
			AudioManager.play_sfx("click", 0.12, -7.0)
			_replan_reactive_teammates(true)
			_sync_hud_aim_state()
			get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag and st_matches_active(event):
		var sd: InputEventScreenDrag = event
		_update_drag(_screen_to_pitch(sd.position))

	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if not st.pressed and st.index == _active_touch_id:
			_finish_drag(_screen_to_pitch(st.position))
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game") and phase != MatchPhase.FULL_TIME:
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if is_paused or phase != MatchPhase.AIMING:
		return

	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			var slot_req := -1
			match ke.keycode:
				KEY_1, KEY_KP_1:
					slot_req = 0
				KEY_2, KEY_KP_2:
					slot_req = 1
				KEY_3, KEY_KP_3:
					slot_req = 2
				KEY_4, KEY_KP_4:
					slot_req = 3
				KEY_E:
					slot_req = 0
			if slot_req >= 0:
				if slot_req < player_held_items.size() and player_active_item == MagicItems.ItemType.NONE:
					_on_player_magic_item_pressed(slot_req)
					get_viewport().set_input_as_handled()
					return
			elif ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER:
				_begin_resolution(true)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var pitch_pos := _screen_to_pitch(mb.position)
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _dragging_athlete == null:
			var hit := _find_player_at(pitch_pos, mb.position, 86.0, 152.0)
			if hit != null:
				_begin_drag(hit, pitch_pos, -1)
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var hit := _find_player_at(pitch_pos, mb.position, 90.0, 152.0)
			if hit != null and hit.is_manual_aim:
				hit.clear_aim()
				AudioManager.play_sfx("click", 0.12, -7.0)
				_replan_reactive_teammates(true)
				_sync_hud_aim_state()
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed and _active_touch_id == -1 and _dragging_athlete == null:
			var pitch_pos := _screen_to_pitch(st.position)
			var hit := _find_player_at(pitch_pos, st.position, 106.0, 172.0)
			if hit != null:
				_begin_drag(hit, pitch_pos, st.index)
				get_viewport().set_input_as_handled()


func st_matches_active(event: InputEventScreenDrag) -> bool:
	return _active_touch_id != -1 and event.index == _active_touch_id


func _finish_drag(pitch_pos: Vector2) -> void:
	var ath := _dragging_athlete
	var anchor := _drag_anchor_pos
	_cancel_drag()
	_reactive_ai_dirty = false
	if ath == null or not is_instance_valid(ath):
		return
	var launch_vel := _compute_launch_velocity(ath, pitch_pos, anchor)
	if launch_vel.length() > 10.0:
		ath.set_manual_aim(launch_vel)
		AudioManager.play_sfx("pass", 0.08, -5.0)
	else:
		ath.clear_aim()
		AudioManager.play_sfx("click", 0.12, -8.0)
	_replan_reactive_teammates(true)
	_sync_hud_aim_state()


# =============================================================================
# REACTIVE, AUTONOMOUS TACTICAL AI (DELEGATED TO TacticalAIBrain)
# =============================================================================

func _replan_reactive_teammates(show_pulse: bool, is_final_launch: bool = false) -> void:
	if phase != MatchPhase.AIMING:
		return
	var diff := GameState.get_difficulty()
	var user_ctx := _ai_brain.analyze_user_plans(self)

	var prev_aims: Dictionary = {}
	var prev_intents: Dictionary = {}
	for ath in player_team:
		if not (ath.is_manual_aim and ath.has_aim) and ath != _dragging_athlete:
			prev_aims[ath] = ath.aim_velocity
			prev_intents[ath] = ath.ai_intent

	_ai_brain.plan_team(self, player_team, rival_team, 0, diff, user_ctx, is_final_launch)

	if show_pulse:
		for ath in player_team:
			if not (ath.is_manual_aim and ath.has_aim) and ath != _dragging_athlete and prev_aims.has(ath):
				var old_v: Vector2 = prev_aims[ath]
				var old_i: int = int(prev_intents.get(ath, 0))
				if old_v.distance_to(ath.aim_velocity) > 65.0 or old_i != ath.ai_intent:
					_teammate_react_pulse[ath] = 0.45


# =============================================================================
# MAIN LOOP & ADAPTIVE SUB-STEPPED ELASTIC PHYSICS
# =============================================================================

func _process(delta: float) -> void:
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - delta)
	if _full_callout_cooldown > 0.0:
		_full_callout_cooldown = maxf(0.0, _full_callout_cooldown - delta)
	if _reactive_ai_cooldown > 0.0:
		_reactive_ai_cooldown = maxf(0.0, _reactive_ai_cooldown - delta)

	# Spread rival AI planning 1 frame after entering AIMING so the transition stays silky smooth
	if _pending_rival_plan and phase == MatchPhase.AIMING:
		_pending_rival_plan = false
		_ai_brain.plan_team(self, rival_team, player_team, 1, GameState.get_difficulty(), {}, false)
		_evaluate_rival_magic_activation()
	elif _reactive_ai_dirty and _reactive_ai_cooldown <= 0.0 and phase == MatchPhase.AIMING:
		_reactive_ai_dirty = false
		_reactive_ai_cooldown = 0.18
		if _dragging_athlete != null and is_instance_valid(_dragging_athlete):
			_last_reactive_drag_vec = _dragging_athlete.drag_pull_vec
		_replan_reactive_teammates(true)

	if not _teammate_react_pulse.is_empty():
		for key in _teammate_react_pulse.keys():
			var rem: float = float(_teammate_react_pulse[key]) - delta
			if rem <= 0.0:
				_teammate_react_pulse.erase(key)
			else:
				_teammate_react_pulse[key] = rem

	var real_dt := delta / maxf(Engine.time_scale, 0.02)

	# Hit-stop freeze frame (real-time duration)
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - real_dt)
		if _hitstop_timer <= 0.0:
			Engine.time_scale = 0.52 if _goal_slowmo_timer > 0.0 else 1.0
		return

	# Subtle slow-mo ramp back to full speed during goal celebration
	if _goal_slowmo_timer > 0.0:
		_goal_slowmo_timer = maxf(0.0, _goal_slowmo_timer - real_dt)
		var sm_t := 1.0 - clampf(_goal_slowmo_timer / 0.55, 0.0, 1.0)
		Engine.time_scale = lerpf(0.52, 1.0, sm_t * sm_t)
		if _goal_slowmo_timer <= 0.0:
			Engine.time_scale = 1.0
	elif phase != MatchPhase.GOAL_CELEBRATION and Engine.time_scale != 1.0:
		Engine.time_scale = 1.0

	_anim_time += real_dt
	if _goal_flash_timer > 0.0:
		_goal_flash_timer = maxf(0.0, _goal_flash_timer - real_dt)
	if _goal_burst_timer > 0.0:
		_goal_burst_timer = maxf(0.0, _goal_burst_timer - real_dt)
	if _left_net_ripple > 0.0:
		_left_net_ripple = maxf(0.0, _left_net_ripple - real_dt * 1.45)
	if _right_net_ripple > 0.0:
		_right_net_ripple = maxf(0.0, _right_net_ripple - real_dt * 1.45)
	if _left_shield_bounce > 0.0:
		_left_shield_bounce = maxf(0.0, _left_shield_bounce - real_dt * 4.5)
		if _left_shield_node != null and _left_shield_node.visible:
			var sb := 1.0 + sin(_left_shield_bounce * PI * 2.0) * 0.20 * _left_shield_bounce
			_left_shield_node.scale = Vector3(sb, 1.0 + _left_shield_bounce * 0.10, 1.0 / sqrt(maxf(sb, 0.5)))
	if _right_shield_bounce > 0.0:
		_right_shield_bounce = maxf(0.0, _right_shield_bounce - real_dt * 4.5)
		if _right_shield_node != null and _right_shield_node.visible:
			var sb := 1.0 + sin(_right_shield_bounce * PI * 2.0) * 0.20 * _right_shield_bounce
			_right_shield_node.scale = Vector3(sb, 1.0 + _right_shield_bounce * 0.10, 1.0 / sqrt(maxf(sb, 0.5)))
	_update_stadium_animations(real_dt)
	_update_3d_confetti(real_dt)

	# Update clay dust puff particles
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
			continue
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
		p["vel"] = Vector2(p["vel"]) * exp(-4.8 * delta)

	# Update expanding clay impact rings
	for i in range(_impact_rings.size() - 1, -1, -1):
		var ring: Dictionary = _impact_rings[i]
		ring["life"] = float(ring["life"]) - delta
		if float(ring["life"]) <= 0.0:
			_impact_rings.remove_at(i)

	# Update floating magical item callout pills
	for i in range(_floating_callouts.size() - 1, -1, -1):
		var co: Dictionary = _floating_callouts[i]
		co["life"] = float(co["life"]) - real_dt
		if float(co["life"]) <= 0.0:
			_floating_callouts.remove_at(i)

	# Smooth 3D camera ball tracking, goal celebration zoom-in, and damped screen shake
	# Keep smoothed pos/look strictly separate from shake_vec so camera never jitters or drifts!
	if camera != null:
		var track := Vector3.ZERO
		if ball != null:
			var b_off := (ball.get_render_pos2d() - PITCH_CENTER) * WORLD_SCALE
			track = Vector3(clampf(b_off.x * 0.035, -0.32, 0.32), 0.0, clampf(b_off.y * 0.03, -0.16, 0.16))
		var target_pos := CAM_BASE_POS + track
		var target_look := CAM_BASE_TARGET + track * 0.40

		if phase == MatchPhase.GOAL_CELEBRATION and _goal_flash_side != -1:
			var side_sign := -1.0 if _goal_flash_side == 0 else 1.0
			var goal_x := side_sign * (PITCH_RECT.size.x * 0.5 * WORLD_SCALE)
			target_pos = Vector3(goal_x * 0.34, CAM_BASE_POS.y - 2.3, CAM_BASE_POS.z - 1.0)
			target_look = Vector3(goal_x * 0.32, 0.35, -0.15)

		var shake_vec := Vector3.ZERO
		if _shake_strength > 0.008:
			shake_vec = Vector3(
				randf_range(-_shake_strength, _shake_strength),
				randf_range(-_shake_strength * 0.5, _shake_strength * 0.5),
				randf_range(-_shake_strength, _shake_strength)
			)
			_shake_strength *= exp(-12.0 * real_dt)
		else:
			_shake_strength = 0.0

		var cam_rate := 4.8 if phase == MatchPhase.GOAL_CELEBRATION else 7.5
		var cam_t := 1.0 - exp(-cam_rate * real_dt)
		_cam_smooth_pos = _cam_smooth_pos.lerp(target_pos, cam_t)
		_cam_smooth_look = _cam_smooth_look.lerp(target_look, cam_t)

		var dist_scale := _get_responsive_cam_scale()
		var scaled_pos := _cam_smooth_look + (_cam_smooth_pos - _cam_smooth_look) * dist_scale
		camera.fov = 37.0
		camera.position = scaled_pos + shake_vec
		camera.look_at(_cam_smooth_look, Vector3.UP)

	var is_aim := (phase == MatchPhase.AIMING)
	var use_interp := (phase == MatchPhase.RESOLUTION or phase == MatchPhase.GOAL_CELEBRATION)
	var interp_alpha := Engine.get_physics_interpolation_fraction() if use_interp else 1.0
	for ath in all_athletes:
		ath.update_visuals(delta, is_aim, interp_alpha)
	ball.update_visuals(delta, interp_alpha)

	if _fx_overlay != null:
		_fx_overlay.queue_redraw()


func _update_3d_confetti(dt: float) -> void:
	if _confetti_pieces.is_empty():
		return
	for i in range(_confetti_pieces.size() - 1, -1, -1):
		var c: Dictionary = _confetti_pieces[i]
		var node: MeshInstance3D = c["node"]
		var life: float = float(c["life"]) - dt
		if life <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.visible = false
			_confetti_pieces.remove_at(i)
			continue
		c["life"] = life
		var vel: Vector3 = c["vel"]
		vel.y -= 13.5 * dt
		vel.x *= exp(-1.25 * dt)
		vel.z *= exp(-1.25 * dt)
		var pos: Vector3 = node.position + vel * dt
		if pos.y < 0.12:
			pos.y = 0.12
			if vel.y < -0.5:
				vel.y = absf(vel.y) * 0.42
				vel.x *= 0.72
				vel.z *= 0.72
			else:
				vel.y = 0.0
				vel.x *= 0.85
				vel.z *= 0.85
		c["vel"] = vel
		node.position = pos
		var spin: Vector3 = c["spin"]
		node.rotation += spin * dt
		var base_s: float = float(c["base_scale"])
		var fade_s := clampf(life / 0.42, 0.0, 1.0)
		var twinkle := 1.0 + sin(_anim_time * 16.0 + float(c["phase"])) * 0.12
		var final_s := base_s * fade_s * twinkle
		node.scale = Vector3(final_s, final_s, final_s)


func _trigger_goal_net_ripple(is_left: bool, impact_strength: float, ball_y: float) -> void:
	var s := clampf(impact_strength, 0.25, 1.35)
	var norm_z := clampf((ball_y - PITCH_CENTER.y) / maxf((GOAL_Y_MAX - GOAL_Y_MIN) * 0.5, 1.0), -1.0, 1.0)
	if is_left:
		_left_net_ripple = maxf(_left_net_ripple, s)
		_left_net_bulge = maxf(_left_net_bulge, s * 0.24)
		_left_net_bulge_vel = maxf(_left_net_bulge_vel, s * 2.6)
		_left_net_impact_z = norm_z
	else:
		_right_net_ripple = maxf(_right_net_ripple, s)
		_right_net_bulge = maxf(_right_net_bulge, s * 0.24)
		_right_net_bulge_vel = maxf(_right_net_bulge_vel, s * 2.6)
		_right_net_impact_z = norm_z


func _update_stadium_animations(delta: float) -> void:
	# Corner bumper spring-damper squash-and-stretch + glow flash
	for i in range(mini(_bumper_pivots.size(), 4)):
		var k := 260.0
		var d := 13.0
		_bumper_vel[i] += (1.0 - _bumper_squash[i]) * k * delta
		_bumper_vel[i] *= exp(-d * delta)
		_bumper_squash[i] += _bumper_vel[i] * delta

		var s := clampf(_bumper_squash[i], 0.72, 1.38)
		var inv_s := 1.0 / sqrt(s)
		_bumper_pivots[i].scale = Vector3(s, s, inv_s)

		if _bumper_flash[i] > 0.0:
			_bumper_flash[i] = maxf(0.0, _bumper_flash[i] - delta * 3.2)
			_bumper_was_flashing[i] = true
			if i < _bumper_ring_mats.size():
				_bumper_ring_mats[i].albedo_color = Color("#E55267").lerp(PopUITheme.YELLOW, _bumper_flash[i])
		elif _bumper_was_flashing[i]:
			_bumper_was_flashing[i] = false
			if i < _bumper_ring_mats.size():
				_bumper_ring_mats[i].albedo_color = Color("#E55267")

	# Spring-damper 3D net billow & elastic ripple (pinned cleanly at x = 0 goalposts!)
	var net_k := 175.0
	var net_d := 7.2
	_left_net_bulge_vel += (0.0 - _left_net_bulge) * net_k * delta
	_left_net_bulge_vel *= exp(-net_d * delta)
	_left_net_bulge += _left_net_bulge_vel * delta
	_right_net_bulge_vel += (0.0 - _right_net_bulge) * net_k * delta
	_right_net_bulge_vel *= exp(-net_d * delta)
	_right_net_bulge += _right_net_bulge_vel * delta

	var flash_pulse := 0.5 + 0.5 * sin(_anim_time * 22.0)
	if _left_goal_pivot != null:
		var rip := _left_net_ripple
		var wave := sin(_anim_time * 26.0) * rip
		var bounce_y := absf(sin(_anim_time * 13.0)) * rip * 0.08
		_left_goal_pivot.scale = Vector3(1.0 + rip * 0.06 + wave * 0.025, 1.0 + bounce_y, 1.0 + rip * 0.03)
		_left_goal_pivot.rotation.z = wave * 0.035
	if _left_goal_net_pivot != null:
		var b_l := clampf(_left_net_bulge, -0.14, 0.42)
		var rip_l := _left_net_ripple
		var flex_l := sin(_anim_time * 30.0) * rip_l * 0.07
		_left_goal_net_pivot.scale = Vector3(1.0 + b_l + flex_l, 1.0 - b_l * 0.14 + absf(flex_l) * 0.35, 1.0 + b_l * 0.16)
		_left_goal_net_pivot.rotation.y = _left_net_impact_z * b_l * 0.12
		_left_goal_net_pivot.rotation.z = -b_l * 0.08

	if _right_goal_pivot != null:
		var rip := _right_net_ripple
		var wave := sin(_anim_time * 26.0) * rip
		var bounce_y := absf(sin(_anim_time * 13.0)) * rip * 0.08
		_right_goal_pivot.scale = Vector3(1.0 + rip * 0.06 + wave * 0.025, 1.0 + bounce_y, 1.0 + rip * 0.03)
		_right_goal_pivot.rotation.z = -wave * 0.035
	if _right_goal_net_pivot != null:
		var b_r := clampf(_right_net_bulge, -0.14, 0.42)
		var rip_r := _right_net_ripple
		var flex_r := sin(_anim_time * 30.0) * rip_r * 0.07
		_right_goal_net_pivot.scale = Vector3(1.0 + b_r + flex_r, 1.0 - b_r * 0.14 + absf(flex_r) * 0.35, 1.0 + b_r * 0.16)
		_right_goal_net_pivot.rotation.y = -_right_net_impact_z * b_r * 0.12
		_right_goal_net_pivot.rotation.z = b_r * 0.08

	var base_arch := Color("#E65A70")
	var base_net := Color(1.0, 0.98, 0.93, 0.16)
	var base_cord := Color("#FCF8F0")
	var p_col: Color = GameState.PLAYER_TEAM["primary"].lerp(Color("#6A8B8E"), 0.14)
	var r_col: Color = GameState.RIVAL_TEAM["primary"].lerp(Color("#6A8B8E"), 0.14)

	var fl := (_goal_flash_side == 0 and _goal_flash_timer > 0.0)
	var fr := (_goal_flash_side == 1 and _goal_flash_timer > 0.0)
	var flash_col := PopUITheme.YELLOW.lerp(_goal_scoring_color, flash_pulse * 0.55)

	if _left_goal_floor_mat != null:
		_left_goal_floor_mat.albedo_color = flash_col if fl else p_col
	if _right_goal_floor_mat != null:
		_right_goal_floor_mat.albedo_color = flash_col if fr else r_col

	if _left_goal_arch_mat != null:
		_left_goal_arch_mat.albedo_color = base_arch.lerp(flash_col, 0.78 if fl else 0.0)
	if _right_goal_arch_mat != null:
		_right_goal_arch_mat.albedo_color = base_arch.lerp(flash_col, 0.78 if fr else 0.0)

	if _left_goal_cord_mat != null:
		_left_goal_cord_mat.albedo_color = base_cord.lerp(PopUITheme.YELLOW, 0.55 * flash_pulse if fl else 0.0)
	if _right_goal_cord_mat != null:
		_right_goal_cord_mat.albedo_color = base_cord.lerp(PopUITheme.YELLOW, 0.55 * flash_pulse if fr else 0.0)

	if _left_goal_net_mat != null:
		if fl:
			var nc := _goal_scoring_color.lerp(PopUITheme.YELLOW, flash_pulse * 0.6)
			_left_goal_net_mat.albedo_color = Color(nc.r, nc.g, nc.b, 0.34 + flash_pulse * 0.20)
		else:
			_left_goal_net_mat.albedo_color = base_net
	if _right_goal_net_mat != null:
		if fr:
			var nc := _goal_scoring_color.lerp(PopUITheme.YELLOW, flash_pulse * 0.6)
			_right_goal_net_mat.albedo_color = Color(nc.r, nc.g, nc.b, 0.34 + flash_pulse * 0.20)
		else:
			_right_goal_net_mat.albedo_color = base_net


func _trigger_corner_bumper_fx(corner_idx: int, hit_pos: Vector2, impact_spd: float) -> void:
	if corner_idx < 0 or corner_idx >= 4:
		return
	var bump := clampf(impact_spd / 750.0, 0.14, 0.34)
	_bumper_squash[corner_idx] = 1.0 + bump
	_bumper_vel[corner_idx] = -2.2
	_bumper_flash[corner_idx] = 1.0
	_spawn_clay_puffs(hit_pos, Color("#E55A6C"), 7, clampf(impact_spd * 0.40, 120.0, 260.0))
	_spawn_clay_puffs(hit_pos, PopUITheme.CREAM, 4, clampf(impact_spd * 0.32, 95.0, 210.0))
	_spawn_impact_ring(hit_pos, PopUITheme.YELLOW, clampf(impact_spd * 0.08, 28.0, 56.0))
	if _sfx_cooldown <= 0.0:
		AudioManager.play_sfx("bounce", 0.16, -2.5)
		_sfx_cooldown = 0.045
	_shake_strength = maxf(_shake_strength, clampf(impact_spd * 0.00035, 0.08, 0.24))


func _physics_process(delta: float) -> void:
	match phase:
		MatchPhase.KICKOFF_BANNER:
			phase_timer -= delta
			if phase_timer <= 0.0:
				_start_aiming_phase()

		MatchPhase.AIMING:
			aim_time_left = maxf(0.0, aim_time_left - delta)
			_tick_match_clock(delta)
			_sync_hud_aim_state()
			if aim_time_left <= 0.0:
				_begin_resolution(true)

		MatchPhase.RESOLUTION:
			for ath in all_athletes:
				ath.capture_prev_pos()
			ball.capture_prev_pos()
			resolution_elapsed += delta
			_tick_match_clock(delta)
			_step_slingshot_physics(delta)
			if phase == MatchPhase.RESOLUTION:
				if _is_board_settled() or resolution_elapsed >= MAX_RESOLUTION_TIME:
					_finish_resolution_turn()

		MatchPhase.GOAL_CELEBRATION:
			ball.capture_prev_pos()
			_step_ball_only(delta)
			phase_timer -= delta
			if phase_timer <= 0.0:
				if is_overtime:
					_finish_match()
				elif match_time_left <= 0.0:
					if GameState.player_score == GameState.rival_score:
						is_overtime = true
						hud.update_timer(0.0, true)
						hud.show_banner("GOLDEN GOAL!", "NEXT GOAL WINS!", PopUITheme.CORAL, 1.5)
						AudioManager.play_sfx("whistle", 0.02, -1.0)
						_start_kickoff(false, false)
					else:
						_finish_match()
				else:
					_start_kickoff(false)

		MatchPhase.FULL_TIME:
			pass


func _tick_match_clock(delta: float) -> void:
	if is_overtime:
		return
	match_time_left = maxf(0.0, match_time_left - delta)
	hud.update_timer(match_time_left, false)


func _step_ball_only(delta: float) -> void:
	var sub_dt := delta / 4.0
	for _s in range(4):
		ball.pos2d += ball.velocity * sub_dt
		ball.step_friction(sub_dt)
		_collide_ball_walls()


func _step_slingshot_physics(delta: float) -> void:
	var step_delta := minf(delta, 0.05)
	var max_spd := ball.velocity.length()
	var second_spd := 0.0
	for ath in all_athletes:
		var s := ath.velocity.length()
		if s > max_spd:
			second_spd = max_spd
			max_spd = s
		elif s > second_spd:
			second_spd = s
	# Bound worst-case closing displacement to <= 2.5 px per substep for zero tunneling
	var closing_spd := maxf(max_spd, (max_spd + second_spd) * 0.72)
	var substeps := clampi(int(ceilf((closing_spd * step_delta) / 2.5)), BASE_PHYSICS_SUBSTEPS, MAX_PHYSICS_SUBSTEPS)
	var sub_dt := step_delta / float(substeps)
	var n := all_athletes.size()

	for _s in range(substeps):
		if phase != MatchPhase.RESOLUTION:
			return

		for ath in all_athletes:
			ath.pos2d += ath.velocity * sub_dt
			ath.step_friction(sub_dt)

		ball.pos2d += ball.velocity * sub_dt
		ball.step_friction(sub_dt)
		_apply_ball_magnet(sub_dt)

		for ath in all_athletes:
			_collide_disc_walls(ath)
			_collide_disc_goalposts(ath)
		_collide_ball_walls()
		_collide_ball_goalposts()
		_collide_active_goal_shields()

		# Two-pass collision resolution handles 3-way pinches and wall sandwiches cleanly
		for _pass_i in range(2):
			var had_contact := false
			for i in range(n):
				for j in range(i + 1, n):
					if _resolve_disc_disc(all_athletes[i], all_athletes[j]):
						had_contact = true
			for ath in all_athletes:
				if _resolve_disc_ball(ath):
					had_contact = true
			if not had_contact:
				break

		for ath in all_athletes:
			_collide_disc_walls(ath)
			_collide_disc_goalposts(ath)
		_collide_ball_walls()
		_collide_ball_goalposts()
		_collide_active_goal_shields()
		_check_pickup_collisions()

		_check_goal_scored()


func _collide_disc_walls(ath: StreetAthlete) -> void:
	var r := ath.body_radius
	var left := PITCH_RECT.position.x + r
	var right := PITCH_RECT.end.x - r
	var top := PITCH_RECT.position.y + r
	var bottom := PITCH_RECT.end.y - r
	var rest := WALL_RESTITUTION_DISC

	if ath.pos2d.x < left:
		ath.pos2d.x = left
		var imp := absf(ath.velocity.x)
		if ath.velocity.x < 0.0:
			ath.velocity.x = imp * rest
			if imp > 110.0:
				ath.trigger_impact_bobble(Vector2.RIGHT, imp)
				_play_impact_fx(Vector2(PITCH_RECT.position.x + 2.0, ath.pos2d.y), imp, PopUITheme.CLAY_SAND, "bounce")
	elif ath.pos2d.x > right:
		ath.pos2d.x = right
		var imp := absf(ath.velocity.x)
		if ath.velocity.x > 0.0:
			ath.velocity.x = -imp * rest
			if imp > 110.0:
				ath.trigger_impact_bobble(Vector2.LEFT, imp)
				_play_impact_fx(Vector2(PITCH_RECT.end.x - 2.0, ath.pos2d.y), imp, PopUITheme.CLAY_SAND, "bounce")

	if ath.pos2d.y < top:
		ath.pos2d.y = top
		var imp := absf(ath.velocity.y)
		if ath.velocity.y < 0.0:
			ath.velocity.y = imp * rest
			if imp > 110.0:
				ath.trigger_impact_bobble(Vector2.DOWN, imp)
				_play_impact_fx(Vector2(ath.pos2d.x, PITCH_RECT.position.y + 2.0), imp, PopUITheme.CLAY_SAND, "bounce")
	elif ath.pos2d.y > bottom:
		ath.pos2d.y = bottom
		var imp := absf(ath.velocity.y)
		if ath.velocity.y > 0.0:
			ath.velocity.y = -imp * rest
			if imp > 110.0:
				ath.trigger_impact_bobble(Vector2.UP, imp)
				_play_impact_fx(Vector2(ath.pos2d.x, PITCH_RECT.end.y - 2.0), imp, PopUITheme.CLAY_SAND, "bounce")

	# Zero-allocation corner bumper collision (only checked near corners)
	if ath.pos2d.x < PITCH_RECT.position.x + 150.0 or ath.pos2d.x > PITCH_RECT.end.x - 150.0:
		if ath.pos2d.y < PITCH_RECT.position.y + 150.0 or ath.pos2d.y > PITCH_RECT.end.y - 150.0:
			var min_dist := CORNER_BUMPER_DEPTH + r
			for ci in range(4):
				var cv: Vector2 = _CORNER_VERTS[ci]
				var cn: Vector2 = _CORNER_NORMALS[ci]
				var dist_c := (ath.pos2d - cv).dot(cn)
				if dist_c < min_dist:
					var pen := min_dist - dist_c
					ath.pos2d += cn * pen
					var vn := ath.velocity.dot(cn)
					if vn < -5.0:
						var imp_spd := absf(vn)
						var out_n := maxf(imp_spd * CORNER_BUMPER_RESTITUTION_DISC + CORNER_BOOST_ADD, CORNER_MIN_POP_DISC)
						ath.velocity = ((ath.velocity - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
						if imp_spd > 45.0:
							ath.trigger_impact_bobble(ath.velocity.normalized(), imp_spd)
							_trigger_corner_bumper_fx(ci, ath.pos2d, imp_spd)
					elif pen > 0.6 and vn < 110.0:
						var out_n := maxf(vn, CORNER_MIN_POP_DISC * 0.68)
						ath.velocity = ((ath.velocity - cn * vn) + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
					break


func _collide_disc_goalposts(ath: StreetAthlete) -> void:
	for post in _goalposts:
		var delta_v := ath.pos2d - post
		var dist := delta_v.length()
		var min_d := ath.body_radius + GOALPOST_RADIUS
		if dist < min_d and dist > 0.001:
			var normal := delta_v / dist
			ath.pos2d = post + normal * min_d
			var vn := ath.velocity.dot(normal)
			if vn < 0.0:
				ath.velocity -= normal * ((1.0 + POST_RESTITUTION_DISC) * vn)
				var imp := absf(vn)
				ath.trigger_impact_bobble(normal, imp)
				if imp > 90.0:
					_play_impact_fx(post, imp, PopUITheme.CREAM, "bounce")


func _collide_ball_walls() -> void:
	var r := ball.radius
	var left := PITCH_RECT.position.x + r
	var right := PITCH_RECT.end.x - r
	var top := PITCH_RECT.position.y + r
	var bottom := PITCH_RECT.end.y - r
	var rest := WALL_RESTITUTION_BALL
	var in_goal_y := ball.pos2d.y > GOAL_Y_MIN + r * 0.18 and ball.pos2d.y < GOAL_Y_MAX - r * 0.18

	if ball.pos2d.y < top:
		ball.pos2d.y = top
		var imp := absf(ball.velocity.y)
		if ball.velocity.y < 0.0:
			ball.velocity.y = imp * rest
			if imp > 80.0:
				ball.trigger_impact_squash(Vector2.DOWN, imp)
				_play_impact_fx(ball.pos2d, imp, PopUITheme.CLAY_SAND, "bounce")
	elif ball.pos2d.y > bottom:
		ball.pos2d.y = bottom
		var imp := absf(ball.velocity.y)
		if ball.velocity.y > 0.0:
			ball.velocity.y = -imp * rest
			if imp > 80.0:
				ball.trigger_impact_squash(Vector2.UP, imp)
				_play_impact_fx(ball.pos2d, imp, PopUITheme.CLAY_SAND, "bounce")

	if ball.pos2d.x < left:
		if in_goal_y:
			var back_net := PITCH_RECT.position.x - GOAL_DEPTH + r
			if ball.pos2d.x < back_net:
				var imp := absf(ball.velocity.x)
				ball.pos2d.x = back_net
				ball.velocity.x = imp * 0.24
				ball.velocity.y *= 0.62
				if imp > 45.0:
					_trigger_goal_net_ripple(true, clampf(imp / 480.0, 0.42, 1.15), ball.pos2d.y)
					_spawn_clay_puffs(ball.pos2d, PopUITheme.CREAM, 4, 110.0)
			if ball.pos2d.y < GOAL_Y_MIN + r:
				var simp := absf(ball.velocity.y)
				ball.pos2d.y = GOAL_Y_MIN + r
				ball.velocity.y = simp * 0.45
				if simp > 45.0:
					_trigger_goal_net_ripple(true, clampf(simp / 640.0, 0.25, 0.70), ball.pos2d.y)
			elif ball.pos2d.y > GOAL_Y_MAX - r:
				var simp := absf(ball.velocity.y)
				ball.pos2d.y = GOAL_Y_MAX - r
				ball.velocity.y = -simp * 0.45
				if simp > 45.0:
					_trigger_goal_net_ripple(true, clampf(simp / 640.0, 0.25, 0.70), ball.pos2d.y)
		else:
			ball.pos2d.x = left
			var imp := absf(ball.velocity.x)
			if ball.velocity.x < 0.0:
				ball.velocity.x = imp * rest
				if imp > 80.0:
					ball.trigger_impact_squash(Vector2.RIGHT, imp)
					_play_impact_fx(ball.pos2d, imp, PopUITheme.CLAY_SAND, "bounce")

	elif ball.pos2d.x > right:
		if in_goal_y:
			var back_net := PITCH_RECT.end.x + GOAL_DEPTH - r
			if ball.pos2d.x > back_net:
				var imp := absf(ball.velocity.x)
				ball.pos2d.x = back_net
				ball.velocity.x = -imp * 0.24
				ball.velocity.y *= 0.62
				if imp > 45.0:
					_trigger_goal_net_ripple(false, clampf(imp / 480.0, 0.42, 1.15), ball.pos2d.y)
					_spawn_clay_puffs(ball.pos2d, PopUITheme.CREAM, 4, 110.0)
			if ball.pos2d.y < GOAL_Y_MIN + r:
				var simp := absf(ball.velocity.y)
				ball.pos2d.y = GOAL_Y_MIN + r
				ball.velocity.y = simp * 0.45
				if simp > 45.0:
					_trigger_goal_net_ripple(false, clampf(simp / 640.0, 0.25, 0.70), ball.pos2d.y)
			elif ball.pos2d.y > GOAL_Y_MAX - r:
				var simp := absf(ball.velocity.y)
				ball.pos2d.y = GOAL_Y_MAX - r
				ball.velocity.y = -simp * 0.45
				if simp > 45.0:
					_trigger_goal_net_ripple(false, clampf(simp / 640.0, 0.25, 0.70), ball.pos2d.y)
		else:
			ball.pos2d.x = right
			var imp := absf(ball.velocity.x)
			if ball.velocity.x > 0.0:
				ball.velocity.x = -imp * rest
				if imp > 80.0:
					ball.trigger_impact_squash(Vector2.LEFT, imp)
					_play_impact_fx(ball.pos2d, imp, PopUITheme.CLAY_SAND, "bounce")

	# Zero-allocation corner bumper collision for ball
	if ball.pos2d.x < PITCH_RECT.position.x + 150.0 or ball.pos2d.x > PITCH_RECT.end.x - 150.0:
		if ball.pos2d.y < PITCH_RECT.position.y + 150.0 or ball.pos2d.y > PITCH_RECT.end.y - 150.0:
			var min_dist := CORNER_BUMPER_DEPTH + r
			for ci in range(4):
				var cv: Vector2 = _CORNER_VERTS[ci]
				var cn: Vector2 = _CORNER_NORMALS[ci]
				var dist_c := (ball.pos2d - cv).dot(cn)
				if dist_c < min_dist:
					var pen := min_dist - dist_c
					ball.pos2d += cn * pen
					var vn := ball.velocity.dot(cn)
					if vn < -5.0:
						var imp_spd := absf(vn)
						var out_n := maxf(imp_spd * CORNER_BUMPER_RESTITUTION_BALL + CORNER_BOOST_ADD, CORNER_MIN_POP_BALL)
						ball.velocity = ((ball.velocity - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(ball.get_effective_max_speed())
						if imp_spd > 35.0:
							ball.trigger_impact_squash(ball.velocity.normalized(), imp_spd)
							_trigger_corner_bumper_fx(ci, ball.pos2d, imp_spd)
					elif pen > 0.6 and vn < 130.0:
						var out_n := maxf(vn, CORNER_MIN_POP_BALL * 0.68)
						ball.velocity = ((ball.velocity - cn * vn) + cn * out_n).limit_length(ball.get_effective_max_speed())
					break


func _collide_ball_goalposts() -> void:
	for post in _goalposts:
		var delta_v := ball.pos2d - post
		var dist := delta_v.length()
		var min_d := ball.radius + GOALPOST_RADIUS
		if dist < min_d and dist > 0.001:
			var normal := delta_v / dist
			ball.pos2d = post + normal * min_d
			var vn := ball.velocity.dot(normal)
			if vn < 0.0:
				ball.velocity -= normal * ((1.0 + POST_RESTITUTION_BALL) * vn)
				var imp := absf(vn)
				ball.trigger_impact_squash(normal, imp)
				if imp > 75.0:
					_play_impact_fx(post, imp, PopUITheme.YELLOW, "bounce")
					_shake_strength = maxf(_shake_strength, clampf(imp * 0.00035, 0.08, 0.24))


func _resolve_disc_disc(a: StreetAthlete, b: StreetAthlete) -> bool:
	var diff := b.pos2d - a.pos2d
	var dist_sq := diff.length_squared()
	var min_d := a.body_radius + b.body_radius
	if dist_sq >= min_d * min_d:
		return false

	var dist := sqrt(dist_sq)
	var normal: Vector2
	if dist > 0.0001:
		normal = diff / dist
	else:
		var rel_fallback := b.velocity - a.velocity
		normal = rel_fallback.normalized() if rel_fallback.length_squared() > 0.001 else Vector2.RIGHT

	var overlap := min_d - dist
	var inv_ma := 1.0 / a.disc_mass
	var inv_mb := 1.0 / b.disc_mass
	var inv_sum := inv_ma + inv_mb

	a.pos2d -= normal * (overlap * (inv_ma / inv_sum))
	b.pos2d += normal * (overlap * (inv_mb / inv_sum))

	var rel_vel := b.velocity - a.velocity
	var vel_along_normal := rel_vel.dot(normal)
	if vel_along_normal >= 0.0:
		return true

	var j := -(1.0 + DISC_DISC_RESTITUTION) * vel_along_normal / inv_sum
	var impulse := normal * j
	a.velocity -= impulse * inv_ma
	b.velocity += impulse * inv_mb

	var impact_spd := absf(vel_along_normal)
	if impact_spd > 80.0:
		a.trigger_impact_bobble(-normal, impact_spd)
		b.trigger_impact_bobble(normal, impact_spd)
		var mid := a.pos2d + normal * a.body_radius
		_play_impact_fx(mid, impact_spd, PopUITheme.CREAM, "tackle" if impact_spd > 320.0 else "bounce")
		if impact_spd > 340.0:
			_shake_strength = maxf(_shake_strength, clampf(impact_spd * 0.00035, 0.08, 0.28))
			if (a.team_id == 0 and b.team_id != 0) or (b.team_id == 0 and a.team_id != 0):
				GameState.player_tackles += 1
	if a.team_id != b.team_id:
		if a.shockwave_armed:
			_trigger_shockwave_pulse(a)
		if b.shockwave_armed:
			_trigger_shockwave_pulse(b)
	return true


func _resolve_disc_ball(ath: StreetAthlete) -> bool:
	var diff := ball.pos2d - ath.pos2d
	var dist_sq := diff.length_squared()
	var min_d := ath.body_radius + ball.radius
	if dist_sq >= min_d * min_d:
		return false

	var dist := sqrt(dist_sq)
	var normal: Vector2
	if dist > 0.0001:
		normal = diff / dist
	else:
		var rel_fallback := ball.velocity - ath.velocity
		normal = rel_fallback.normalized() if rel_fallback.length_squared() > 0.001 else Vector2.RIGHT

	var overlap := min_d - dist
	var inv_ma := 1.0 / ath.disc_mass
	var inv_mb := 1.0 / ball.mass
	var inv_sum := inv_ma + inv_mb

	ath.pos2d -= normal * (overlap * (inv_ma / inv_sum))
	ball.pos2d += normal * (overlap * (inv_mb / inv_sum))

	var rel_vel := ball.velocity - ath.velocity
	var vel_along_normal := rel_vel.dot(normal)
	if vel_along_normal >= 0.0:
		return true

	var j := -(1.0 + DISC_BALL_RESTITUTION) * vel_along_normal / inv_sum
	var is_power_surge := (ath.active_magic_item == MagicItems.ItemType.POWER_SURGE)
	var ball_impulse_mult := 1.34 if is_power_surge else 1.0
	var impulse := normal * j
	ath.velocity -= impulse * inv_ma
	ball.velocity += impulse * (inv_mb * ball_impulse_mult)
	if is_power_surge:
		ball.temp_max_speed = 2180.0
		ball.power_surge_team = ath.team_id
	ball.velocity = ball.velocity.limit_length(ball.get_effective_max_speed())
	ball.record_touch(ath)

	var impact_spd := absf(vel_along_normal)
	if impact_spd > 45.0:
		ath.trigger_impact_bobble(-normal, impact_spd * 0.55)
		ball.trigger_impact_squash(normal, impact_spd * (1.25 if is_power_surge else 1.0))
		var contact := ath.pos2d + normal * ath.body_radius
		var fx_col := MagicItems.get_primary_color(MagicItems.ItemType.POWER_SURGE) if is_power_surge else PopUITheme.YELLOW
		_play_impact_fx(contact, impact_spd * (1.25 if is_power_surge else 1.0), fx_col, "kick")
		if is_power_surge:
			_spawn_clay_puffs(contact, PopUITheme.YELLOW, 10, 260.0)
			_spawn_impact_ring(contact, fx_col, 62.0)
			_shake_strength = maxf(_shake_strength, clampf(impact_spd * 0.00055, 0.16, 0.40))
		elif impact_spd > 380.0:
			_shake_strength = maxf(_shake_strength, clampf(impact_spd * 0.00042, 0.10, 0.34))
	if ath.shockwave_armed:
		_trigger_shockwave_pulse(ath)
	return true


func _is_board_settled() -> bool:
	if resolution_elapsed < 0.28:
		return false
	if ball.velocity.length_squared() > 64.0:
		return false
	for ath in all_athletes:
		if ath.velocity.length_squared() > 64.0:
			return false
	return true


func _finish_resolution_turn() -> void:
	for ath in all_athletes:
		ath.velocity = Vector2.ZERO
	ball.velocity = Vector2.ZERO
	_clear_active_magic_effects(false)

	if not is_overtime and match_time_left <= 0.0:
		if GameState.player_score == GameState.rival_score:
			is_overtime = true
			hud.update_timer(0.0, true)
			hud.show_banner("GOLDEN GOAL!", "NEXT GOAL WINS!", PopUITheme.CORAL, 1.5)
			AudioManager.play_sfx("whistle", 0.02, -1.0)
			_start_aiming_phase()
		else:
			_finish_match()
	else:
		_start_aiming_phase()


func _check_goal_scored() -> void:
	if ball.is_goal_scored:
		return
	var in_goal_y := ball.pos2d.y > GOAL_Y_MIN and ball.pos2d.y < GOAL_Y_MAX
	if not in_goal_y:
		return

	if ball.pos2d.x > PITCH_RECT.end.x + ball.radius * 0.35:
		_score_goal(0)
	elif ball.pos2d.x < PITCH_RECT.position.x - ball.radius * 0.35:
		_score_goal(1)


func _score_goal(scoring_team: int) -> void:
	ball.is_goal_scored = true
	phase = MatchPhase.GOAL_CELEBRATION
	phase_timer = 1.90
	_cancel_drag()
	_clear_active_magic_effects(false)
	hud.set_phase_state(false, 0.0, aim_duration)

	var team_col: Color = GameState.PLAYER_TEAM["primary"] if scoring_team == 0 else GameState.RIVAL_TEAM["primary"]
	_goal_scoring_color = team_col
	_goal_burst_pos = ball.pos2d
	_goal_burst_timer = 0.85

	if scoring_team == 0:
		GameState.player_score += 1
		if ball.last_touch_athlete != null and ball.last_touch_athlete is StreetAthlete and (ball.last_touch_athlete as StreetAthlete).team_id == 0:
			GameState.player_goals += 1
		_goal_flash_side = 1
		_trigger_goal_net_ripple(false, 1.25, ball.pos2d.y)
	else:
		GameState.rival_score += 1
		_goal_flash_side = 0
		_trigger_goal_net_ripple(true, 1.25, ball.pos2d.y)

	# Rich 2D clay puffs + staggered double shockwave rings
	_spawn_clay_puffs(ball.pos2d, team_col, 34, 420.0)
	_spawn_clay_puffs(ball.pos2d, PopUITheme.YELLOW, 24, 340.0)
	_spawn_clay_puffs(ball.pos2d, PopUITheme.CREAM, 16, 260.0)
	_spawn_impact_ring(ball.pos2d, PopUITheme.YELLOW, 108.0)
	_spawn_impact_ring(ball.pos2d, team_col, 148.0)

	# 3D soft-clay confetti, stars & sparkles erupting from the scored goal and goal-side corners
	_spawn_goal_confetti(scoring_team, team_col)

	# Lively bobblehead celebration hops for scoring team, slumped shake for conceding team
	for ath in all_athletes:
		ath.trigger_celebration(ath.team_id == scoring_team, 1.85)

	_goal_flash_timer = 1.75
	_goal_slowmo_timer = 0.45
	hud.update_scores(GameState.player_score, GameState.rival_score)
	hud.show_goal_banner(scoring_team, is_overtime, GameState.player_score, GameState.rival_score, 1.55)
	AudioManager.play_sfx("goal", 0.02, -1.0)
	_trigger_juice(0.54, 0.075)


func _get_confetti_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_rgba32()
	if _confetti_mat_cache.has(key):
		return _confetti_mat_cache[key]
	var m := _make_mat(col, 0.36)
	_confetti_mat_cache[key] = m
	return m


func _spawn_goal_confetti(scoring_team: int, team_col: Color) -> void:
	if _confetti_pool.is_empty():
		return

	var palette: Array[Color] = [
		team_col,
		PopUITheme.YELLOW,
		PopUITheme.CREAM,
		PopUITheme.LIME if scoring_team == 0 else PopUITheme.ORANGE,
		Color("#FFFDF9"),
	]
	var mats: Array[StandardMaterial3D] = []
	for col in palette:
		mats.append(_get_confetti_mat(col))

	# Reset any previously active pooled pieces cleanly before launching a new burst
	_confetti_pieces.clear()
	for node in _confetti_pool:
		node.visible = false

	var side_sign := 1.0 if scoring_team == 0 else -1.0
	var half_w := PITCH_RECT.size.x * 0.5 * WORLD_SCALE
	var half_d := PITCH_RECT.size.y * 0.5 * WORLD_SCALE
	var goal_w := (GOAL_Y_MAX - GOAL_Y_MIN) * WORLD_SCALE
	var pool_idx := 0

	# 1. Main fountain bursting directly from the scored goalmouth & posts (26 pooled pieces)
	for i in range(26):
		if pool_idx >= _confetti_pool.size():
			break
		var inst := _confetti_pool[pool_idx]
		pool_idx += 1
		inst.material_override = mats[i % mats.size()]
		inst.position = Vector3(
			side_sign * (half_w + randf_range(-0.3, 0.7)),
			randf_range(0.5, 2.2),
			randf_range(-goal_w * 0.48, goal_w * 0.48)
		)
		inst.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var base_s := randf_range(0.85, 1.45)
		inst.scale = Vector3(base_s, base_s, base_s)
		inst.visible = true

		var inward_x := -side_sign * randf_range(3.2, 10.5)
		var up_y := randf_range(5.8, 11.4)
		var spread_z := randf_range(-5.2, 5.2)
		_confetti_pieces.append({
			"node": inst,
			"vel": Vector3(inward_x, up_y, spread_z),
			"spin": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			"life": randf_range(1.65, 2.30),
			"base_scale": base_s,
			"phase": randf() * TAU,
		})

	# 2. Celebratory corner confetti cannons on the scored end (14 pooled pieces across top & bottom corners)
	for cz: float in [-1.0, 1.0]:
		var corner_origin := Vector3(side_sign * (half_w - 0.6), 0.75, cz * (half_d - 0.6))
		for j in range(7):
			if pool_idx >= _confetti_pool.size():
				break
			var inst := _confetti_pool[pool_idx]
			pool_idx += 1
			inst.material_override = mats[(j + 2) % mats.size()]
			inst.position = corner_origin + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.4), randf_range(-0.3, 0.3))
			inst.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
			var base_s := randf_range(0.80, 1.35)
			inst.scale = Vector3(base_s, base_s, base_s)
			inst.visible = true

			var vel := Vector3(
				-side_sign * randf_range(3.0, 8.8),
				randf_range(6.4, 11.2),
				-cz * randf_range(2.2, 6.8)
			)
			_confetti_pieces.append({
				"node": inst,
				"vel": vel,
				"spin": Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
				"life": randf_range(1.60, 2.25),
				"base_scale": base_s,
				"phase": randf() * TAU,
			})


func _finish_match() -> void:
	phase = MatchPhase.FULL_TIME
	_cancel_drag()
	AudioManager.play_sfx("whistle", 0.01, -1.0)
	hud.show_full_time(GameState.player_score, GameState.rival_score, is_overtime)


func _trigger_juice(shake: float, hitstop_sec: float) -> void:
	_shake_strength = maxf(_shake_strength, shake)
	if hitstop_sec > 0.0:
		_hitstop_timer = hitstop_sec
		Engine.time_scale = 0.08


func _play_impact_fx(pos: Vector2, impact_spd: float, color: Color, sfx_name: String) -> void:
	var count := 5 if impact_spd < 280.0 else 9
	_spawn_clay_puffs(pos, color, count, clampf(impact_spd * 0.38, 95.0, 255.0))
	if impact_spd > 260.0:
		_spawn_impact_ring(pos, color, clampf(impact_spd * 0.075, 26.0, 58.0))
	if _sfx_cooldown <= 0.0:
		var vol := clampf(-11.0 + impact_spd * 0.012, -11.0, -2.0)
		AudioManager.play_sfx(sfx_name, 0.10, vol)
		_sfx_cooldown = 0.045


func _spawn_impact_ring(pos: Vector2, color: Color, max_radius: float) -> void:
	if _impact_rings.size() >= MAX_IMPACT_RINGS:
		_impact_rings.pop_front()
	_impact_rings.append({
		"pos": pos,
		"color": color,
		"max_radius": max_radius,
		"life": 0.28,
		"max_life": 0.28,
	})


func _spawn_clay_puffs(pos: Vector2, color: Color, count: int, speed: float) -> void:
	for _i in range(count):
		if _particles.size() >= MAX_PARTICLES:
			_particles.pop_front()
		var a := randf() * TAU
		var s := randf_range(speed * 0.30, speed)
		var max_life := randf_range(0.28, 0.56)
		_particles.append({
			"pos": pos + Vector2(cos(a), sin(a)) * randf_range(0.0, 8.0),
			"vel": Vector2(cos(a), sin(a)) * s,
			"color": color.lerp(PopUITheme.CREAM, randf_range(0.15, 0.55)),
			"size": randf_range(6.0, 12.5),
			"life": max_life,
			"max_life": max_life,
		})


# =============================================================================
# PAUSE & SCENE FLOW
# =============================================================================

func _toggle_pause() -> void:
	if phase == MatchPhase.FULL_TIME:
		return
	is_paused = not is_paused
	if is_paused:
		_cancel_drag()
		_pre_pause_time_scale = Engine.time_scale
		Engine.time_scale = 1.0
	else:
		Engine.time_scale = _pre_pause_time_scale
	get_tree().paused = is_paused
	hud.set_pause_visible(is_paused)


func _resume_match() -> void:
	is_paused = false
	Engine.time_scale = _pre_pause_time_scale
	get_tree().paused = false
	hud.set_pause_visible(false)


func _restart_match() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _go_to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# =============================================================================
# PERSPECTIVE-PROJECTED AIMING OVERLAY, TRAJECTORY PREVIEW & BADGES
# =============================================================================

func _sim_preview_shield(pos: Vector2, vel: Vector2, rad: float, is_left: bool, is_ball: bool, max_spd: float) -> Dictionary:
	var shield_x := (PITCH_RECT.position.x + GOAL_SHIELD_OFFSET) if is_left else (PITCH_RECT.end.x - GOAL_SHIELD_OFFSET)
	var closest_y := clampf(pos.y, GOAL_Y_MIN - GOAL_SHIELD_Y_PAD, GOAL_Y_MAX + GOAL_SHIELD_Y_PAD)
	var closest := Vector2(shield_x, closest_y)
	var diff := pos - closest
	var dist_sq := diff.length_squared()
	var min_d := rad + GOAL_SHIELD_HALF_THICK
	if dist_sq >= min_d * min_d:
		return {"hit": false}
	var normal := (diff / sqrt(dist_sq)) if dist_sq > 0.0001 else (Vector2.RIGHT if is_left else Vector2.LEFT)
	var new_pos := closest + normal * min_d
	var new_vel := vel
	var vn := vel.dot(normal)
	if vn < 0.0:
		var out_n := maxf(absf(vn) * GOAL_SHIELD_RESTITUTION, 240.0 if is_ball else 180.0)
		new_vel = (vel - normal * vn) * 0.94 + normal * out_n
		if is_ball:
			new_vel = new_vel.limit_length(max_spd)
	return {"hit": true, "pos": new_pos, "vel": new_vel}


func _simulate_aim_trajectory(ath: StreetAthlete, launch_vel: Vector2) -> Dictionary:
	if _cached_traj_ath == ath and _cached_traj_vel.distance_squared_to(launch_vel) < 0.25 and not _cached_traj_result.is_empty():
		return _cached_traj_result

	var r := ath.body_radius
	var left := PITCH_RECT.position.x + r
	var right := PITCH_RECT.end.x - r
	var top := PITCH_RECT.position.y + r
	var bottom := PITCH_RECT.end.y - r
	var corner_min_d := CORNER_BUMPER_DEPTH + r
	var post_min_d := r + GOALPOST_RADIUS
	var post_min_d_sq := post_min_d * post_min_d
	var left_shield_on := (player_active_item == MagicItems.ItemType.GOAL_SHIELD)
	var right_shield_on := (rival_active_item == MagicItems.ItemType.GOAL_SHIELD)
	var is_power_surge := (ath.active_magic_item == MagicItems.ItemType.POWER_SURGE)
	var ball_impulse_mult := 1.34 if is_power_surge else 1.0
	var eff_ball_max_spd := 2180.0 if is_power_surge else (ball.max_speed if ball != null else 1860.0)

	var sim_pos := ath.pos2d
	var sim_vel := launch_vel
	var dt := 0.005
	var max_steps := 170
	var points: Array[Vector2] = [sim_pos]
	var bounce_point := Vector2.INF
	var bounces := 0
	var ball_hit_point := Vector2.INF
	var ball_init_vel := Vector2.ZERO
	var hit_r := (ath.body_radius + ball.radius) if ball != null else 0.0
	var hit_r_sq := hit_r * hit_r

	for step_i in range(max_steps):
		if sim_vel.length_squared() < 144.0:
			break
		var next_pos := sim_pos + sim_vel * dt
		sim_vel = StreetAthlete.apply_friction_vel(sim_vel, ath.linear_drag, ath.stop_decel, dt)

		# Exact disc-to-ball contact check (works both directly AND after wall/bumper banks!)
		if ball_hit_point == Vector2.INF and ball != null:
			var diff_b := ball.pos2d - next_pos
			var dist_b_sq := diff_b.length_squared()
			if dist_b_sq <= hit_r_sq:
				var dist_b := sqrt(dist_b_sq)
				var normal := (diff_b / dist_b) if dist_b > 0.0001 else sim_vel.normalized()
				var vel_along := (-sim_vel).dot(normal)
				if vel_along < -1.0:
					var inv_ma := 1.0 / ath.disc_mass
					var inv_mb := 1.0 / ball.mass
					var j := -(1.0 + DISC_BALL_RESTITUTION) * vel_along / (inv_ma + inv_mb)
					ball_init_vel = (normal * (j * inv_mb * ball_impulse_mult)).limit_length(eff_ball_max_spd)
					ball_hit_point = ball.pos2d
					next_pos = ball.pos2d - normal * hit_r
					points.append(next_pos)
					break

		var hit_wall := false
		if next_pos.x < left:
			next_pos.x = left
			if sim_vel.x < 0.0:
				sim_vel.x = absf(sim_vel.x) * WALL_RESTITUTION_DISC
				hit_wall = true
		elif next_pos.x > right:
			next_pos.x = right
			if sim_vel.x > 0.0:
				sim_vel.x = -absf(sim_vel.x) * WALL_RESTITUTION_DISC
				hit_wall = true

		if next_pos.y < top:
			next_pos.y = top
			if sim_vel.y < 0.0:
				sim_vel.y = absf(sim_vel.y) * WALL_RESTITUTION_DISC
				hit_wall = true
		elif next_pos.y > bottom:
			next_pos.y = bottom
			if sim_vel.y > 0.0:
				sim_vel.y = -absf(sim_vel.y) * WALL_RESTITUTION_DISC
				hit_wall = true

		if (next_pos.x < PITCH_RECT.position.x + 150.0 or next_pos.x > PITCH_RECT.end.x - 150.0) and (next_pos.y < PITCH_RECT.position.y + 150.0 or next_pos.y > PITCH_RECT.end.y - 150.0):
			for ci in range(4):
				var cv: Vector2 = _CORNER_VERTS[ci]
				var cn: Vector2 = _CORNER_NORMALS[ci]
				var dist_c := (next_pos - cv).dot(cn)
				if dist_c < corner_min_d:
					var pen := corner_min_d - dist_c
					next_pos += cn * pen
					var vn := sim_vel.dot(cn)
					if vn < -5.0:
						var out_n := maxf(absf(vn) * CORNER_BUMPER_RESTITUTION_DISC + CORNER_BOOST_ADD, CORNER_MIN_POP_DISC)
						sim_vel = ((sim_vel - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
						hit_wall = true
					elif pen > 0.6 and vn < 110.0:
						var out_n := maxf(vn, CORNER_MIN_POP_DISC * 0.68)
						sim_vel = ((sim_vel - cn * vn) + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
					break

		# Goalpost & active Goal Shield collision for athlete
		if next_pos.x < PITCH_RECT.position.x + 95.0 or next_pos.x > PITCH_RECT.end.x - 95.0:
			for post in _goalposts:
				var dv := next_pos - post
				var pd_sq := dv.length_squared()
				if pd_sq < post_min_d_sq and pd_sq > 0.0001:
					var pd := sqrt(pd_sq)
					var pn := dv / pd
					next_pos = post + pn * post_min_d
					var vn := sim_vel.dot(pn)
					if vn < 0.0:
						sim_vel -= pn * ((1.0 + POST_RESTITUTION_DISC) * vn)
						hit_wall = true
			if left_shield_on and next_pos.x < PITCH_RECT.position.x + 95.0:
				var s_l := _sim_preview_shield(next_pos, sim_vel, r, true, false, ath.max_launch_speed)
				if bool(s_l["hit"]):
					next_pos = s_l["pos"]
					sim_vel = s_l["vel"]
					hit_wall = true
			elif right_shield_on and next_pos.x > PITCH_RECT.end.x - 95.0:
				var s_r := _sim_preview_shield(next_pos, sim_vel, r, false, false, ath.max_launch_speed)
				if bool(s_r["hit"]):
					next_pos = s_r["pos"]
					sim_vel = s_r["vel"]
					hit_wall = true

		if hit_wall:
			bounces += 1
			if bounce_point == Vector2.INF:
				bounce_point = next_pos
			points.append(next_pos)
			if bounces >= 2:
				break
		elif step_i % 3 == 0:
			points.append(next_pos)

		sim_pos = next_pos

	if points.is_empty() or points[points.size() - 1].distance_squared_to(sim_pos) > 4.0:
		points.append(sim_pos)

	# Simulate ball's predicted post-impact path (including wall/corner-bumper/shield bounces!)
	var ball_points: Array[Vector2] = []
	var ball_bounce_point := Vector2.INF
	if ball_hit_point != Vector2.INF and ball != null and ball_init_vel.length_squared() > 256.0:
		var br := ball.radius
		var b_left := PITCH_RECT.position.x + br
		var b_right := PITCH_RECT.end.x - br
		var b_top := PITCH_RECT.position.y + br
		var b_bottom := PITCH_RECT.end.y - br
		var b_corner_min_d := CORNER_BUMPER_DEPTH + br
		var b_post_min_d := br + GOALPOST_RADIUS
		var b_post_min_d_sq := b_post_min_d * b_post_min_d

		var b_pos := ball.pos2d
		var b_vel := ball_init_vel
		var b_dt := 0.006
		var b_bounces := 0
		ball_points.append(b_pos)

		for b_step in range(140):
			if b_vel.length_squared() < 225.0:
				break
			var nb := b_pos + b_vel * b_dt
			b_vel = StreetBall.apply_friction_vel(b_vel, ball.linear_drag, ball.stop_decel, eff_ball_max_spd, b_dt)

			var b_hit_w := false
			if left_shield_on and nb.x < PITCH_RECT.position.x + 88.0:
				var sb_l := _sim_preview_shield(nb, b_vel, br, true, true, eff_ball_max_spd)
				if bool(sb_l["hit"]):
					nb = sb_l["pos"]
					b_vel = sb_l["vel"]
					b_hit_w = true
			elif right_shield_on and nb.x > PITCH_RECT.end.x - 88.0:
				var sb_r := _sim_preview_shield(nb, b_vel, br, false, true, eff_ball_max_spd)
				if bool(sb_r["hit"]):
					nb = sb_r["pos"]
					b_vel = sb_r["vel"]
					b_hit_w = true

			var in_goal_y := nb.y > GOAL_Y_MIN + br * 0.18 and nb.y < GOAL_Y_MAX - br * 0.18
			if in_goal_y and (nb.x < PITCH_RECT.position.x - br * 0.35 or nb.x > PITCH_RECT.end.x + br * 0.35):
				ball_points.append(nb)
				b_pos = nb
				break

			if nb.y < b_top:
				nb.y = b_top
				if b_vel.y < 0.0:
					b_vel.y = absf(b_vel.y) * WALL_RESTITUTION_BALL
					b_hit_w = true
			elif nb.y > b_bottom:
				nb.y = b_bottom
				if b_vel.y > 0.0:
					b_vel.y = -absf(b_vel.y) * WALL_RESTITUTION_BALL
					b_hit_w = true

			if not in_goal_y:
				if nb.x < b_left:
					nb.x = b_left
					if b_vel.x < 0.0:
						b_vel.x = absf(b_vel.x) * WALL_RESTITUTION_BALL
						b_hit_w = true
				elif nb.x > b_right:
					nb.x = b_right
					if b_vel.x > 0.0:
						b_vel.x = -absf(b_vel.x) * WALL_RESTITUTION_BALL
						b_hit_w = true

			if (nb.x < PITCH_RECT.position.x + 150.0 or nb.x > PITCH_RECT.end.x - 150.0) and (nb.y < PITCH_RECT.position.y + 150.0 or nb.y > PITCH_RECT.end.y - 150.0):
				for ci in range(4):
					var cv: Vector2 = _CORNER_VERTS[ci]
					var cn: Vector2 = _CORNER_NORMALS[ci]
					var dist_c := (nb - cv).dot(cn)
					if dist_c < b_corner_min_d:
						var pen := b_corner_min_d - dist_c
						nb += cn * pen
						var vn := b_vel.dot(cn)
						if vn < -5.0:
							var out_n := maxf(absf(vn) * CORNER_BUMPER_RESTITUTION_BALL + CORNER_BOOST_ADD, CORNER_MIN_POP_BALL)
							b_vel = ((b_vel - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(eff_ball_max_spd)
							b_hit_w = true
						elif pen > 0.6 and vn < 130.0:
							var out_n := maxf(vn, CORNER_MIN_POP_BALL * 0.68)
							b_vel = ((b_vel - cn * vn) + cn * out_n).limit_length(eff_ball_max_spd)
						break

			if nb.x < PITCH_RECT.position.x + 70.0 or nb.x > PITCH_RECT.end.x - 70.0:
				for post in _goalposts:
					var dv := nb - post
					var pd_sq := dv.length_squared()
					if pd_sq < b_post_min_d_sq and pd_sq > 0.0001:
						var pd := sqrt(pd_sq)
						var pn := dv / pd
						nb = post + pn * b_post_min_d
						var vn := b_vel.dot(pn)
						if vn < 0.0:
							b_vel -= pn * ((1.0 + POST_RESTITUTION_BALL) * vn)
							b_hit_w = true

			if b_hit_w:
				b_bounces += 1
				if ball_bounce_point == Vector2.INF:
					ball_bounce_point = nb
				ball_points.append(nb)
				if b_bounces >= 2:
					b_pos = nb
					break
			elif b_step % 3 == 0:
				ball_points.append(nb)

			b_pos = nb

		if ball_points.is_empty() or ball_points[ball_points.size() - 1].distance_squared_to(b_pos) > 4.0:
			ball_points.append(b_pos)

	_cached_traj_ath = ath
	_cached_traj_vel = launch_vel
	_cached_traj_result = {
		"points": points,
		"bounce_point": bounce_point,
		"ball_hit_point": ball_hit_point,
		"ball_points": ball_points,
		"ball_bounce_point": ball_bounce_point,
	}
	return _cached_traj_result


func _draw_fx_overlay() -> void:
	if _fx_overlay == null or camera == null:
		return

	# 1. Soft clay motion trails for fast-moving bobbleheads & ball
	for ath in all_athletes:
		var ath_trail := ath.get_trail_points()
		if ath_trail.size() >= 2:
			var is_surge := (ath.active_magic_item == MagicItems.ItemType.POWER_SURGE)
			var is_turbo := (ath.active_magic_item == MagicItems.ItemType.TURBO_BOOST)
			var t_col := ath.get_team_color().lerp(PopUITheme.CREAM, 0.35)
			if is_turbo:
				t_col = MagicItems.get_primary_color(MagicItems.ItemType.TURBO_BOOST)
			elif is_surge:
				t_col = MagicItems.get_primary_color(MagicItems.ItemType.POWER_SURGE)
			elif ath.frost_chilled:
				t_col = MagicItems.get_primary_color(MagicItems.ItemType.FROST_TRAP)
			var base_r := 23.0 if is_turbo else (21.0 if is_surge else 16.0)
			var base_a := 0.62 if is_turbo else (0.54 if is_surge else 0.30)
			for i in range(ath_trail.size()):
				var sp := _pitch_to_screen(ath_trail[i], 0.22)
				var frac := 1.0 - float(i) / float(ath_trail.size())
				_fx_overlay.draw_circle(sp, base_r * frac, Color(t_col.r, t_col.g, t_col.b, frac * base_a))
				if is_turbo:
					var inner_c := MagicItems.get_accent_color(MagicItems.ItemType.TURBO_BOOST) if (i % 2 == 0) else PopUITheme.YELLOW
					_fx_overlay.draw_circle(sp, base_r * 0.54 * frac, Color(inner_c.r, inner_c.g, inner_c.b, frac * 0.80))
				elif is_surge and i % 2 == 0:
					_fx_overlay.draw_circle(sp, base_r * 0.52 * frac, Color(PopUITheme.YELLOW.r, PopUITheme.YELLOW.g, PopUITheme.YELLOW.b, frac * 0.72))

		# Frost Trap icy visual tint & snowflake crystal shimmer on chilled discs
		if ath.frost_chilled:
			var f_sp := _pitch_to_screen(ath.get_render_pos2d(), 0.36)
			var f_col := MagicItems.get_primary_color(MagicItems.ItemType.FROST_TRAP)
			var f_acc := MagicItems.get_accent_color(MagicItems.ItemType.FROST_TRAP)
			_fx_overlay.draw_circle(f_sp, 32.0, Color(f_col.r, f_col.g, f_col.b, 0.22))
			_fx_overlay.draw_arc(f_sp, 33.0, 0.0, TAU, 24, Color(f_acc.r, f_acc.g, f_acc.b, 0.68), 2.6, true)
			var f_rot := _anim_time * 1.1 + float(ath.squad_index)
			for k in range(6):
				var ang := f_rot + float(k) * (TAU / 6.0)
				var tip_p := f_sp + Vector2(cos(ang), sin(ang)) * 35.0
				_fx_overlay.draw_circle(tip_p, 3.2, Color(f_acc.r, f_acc.g, f_acc.b, 0.82))

		# Shockwave armed kinetic pulse shimmer ring
		if ath.shockwave_armed:
			var sw_sp := _pitch_to_screen(ath.get_render_pos2d(), 0.28)
			var sw_col := MagicItems.get_primary_color(MagicItems.ItemType.SHOCKWAVE)
			var sw_acc := MagicItems.get_accent_color(MagicItems.ItemType.SHOCKWAVE)
			var sw_p := fmod(_anim_time * 1.9 + float(ath.squad_index) * 0.25, 1.0)
			_fx_overlay.draw_arc(sw_sp, lerpf(24.0, 44.0, sw_p), 0.0, TAU, 24, Color(sw_col.r, sw_col.g, sw_col.b, (1.0 - sw_p) * 0.72), 3.0, true)
			_fx_overlay.draw_arc(sw_sp, 27.0, 0.0, TAU, 24, Color(sw_acc.r, sw_acc.g, sw_acc.b, 0.50), 2.0, true)

	var ball_trail := ball.get_trail_points()
	if ball_trail.size() >= 2:
		var ball_surged := (ball.power_surge_team != -1)
		var trail_col := MagicItems.get_primary_color(MagicItems.ItemType.POWER_SURGE) if ball_surged else (PopUITheme.YELLOW if ball.velocity.length() > 540.0 else PopUITheme.CREAM)
		var b_rad := 20.0 if ball_surged else 15.0
		for i in range(ball_trail.size()):
			var sp := _pitch_to_screen(ball_trail[i], 0.35)
			var frac := 1.0 - float(i) / float(ball_trail.size())
			_fx_overlay.draw_circle(sp, b_rad * frac, Color(trail_col.r, trail_col.g, trail_col.b, frac * (0.68 if ball_surged else 0.46)))
			if ball_surged:
				_fx_overlay.draw_circle(sp, b_rad * 0.50 * frac, Color(PopUITheme.YELLOW.r, PopUITheme.YELLOW.g, PopUITheme.YELLOW.b, frac * 0.78))

	# 1a. Ball Magnet pulsing magenta field rings & attraction tether
	if not ball.is_goal_scored and (player_active_item == MagicItems.ItemType.BALL_MAGNET or rival_active_item == MagicItems.ItemType.BALL_MAGNET):
		var mag_col := MagicItems.get_primary_color(MagicItems.ItemType.BALL_MAGNET)
		var mag_accent := MagicItems.get_accent_color(MagicItems.ItemType.BALL_MAGNET)
		var ball_sp := _pitch_to_screen(ball.get_render_pos2d(), 0.34)
		var wave_p := fmod(_anim_time * 1.8, 1.0)
		_fx_overlay.draw_arc(ball_sp, lerpf(16.0, 44.0, wave_p), 0.0, TAU, 26, Color(mag_col.r, mag_col.g, mag_col.b, (1.0 - wave_p) * 0.78), 3.4, true)
		_fx_overlay.draw_arc(ball_sp, lerpf(16.0, 44.0, fmod(wave_p + 0.5, 1.0)), 0.0, TAU, 26, Color(mag_accent.r, mag_accent.g, mag_accent.b, (1.0 - fmod(wave_p + 0.5, 1.0)) * 0.65), 2.6, true)
		if phase == MatchPhase.RESOLUTION:
			for team_id in range(2):
				var mag_on := (player_active_item == MagicItems.ItemType.BALL_MAGNET) if team_id == 0 else (rival_active_item == MagicItems.ItemType.BALL_MAGNET)
				if not mag_on:
					continue
				var nearest := _find_nearest_athlete_to_ball(player_team if team_id == 0 else rival_team)
				if nearest != null and nearest.pos2d.distance_to(ball.pos2d) < MAGNET_PULL_RANGE:
					var ath_sp := _pitch_to_screen(nearest.get_render_pos2d(), 0.42)
					_fx_overlay.draw_line(ball_sp, ath_sp, Color(mag_col.r, mag_col.g, mag_col.b, 0.38), 5.0, true)
					for k in range(3):
						var t_dot := fmod(_anim_time * 2.2 + float(k) / 3.0, 1.0)
						var dot_p := ball_sp.lerp(ath_sp, t_dot)
						_fx_overlay.draw_circle(dot_p, 5.2 * (1.0 - t_dot * 0.35), Color(mag_accent.r, mag_accent.g, mag_accent.b, 0.88))

	# 1b. Expanding clay impact shockwave rings
	for ring in _impact_rings:
		var frac := clampf(float(ring["life"]) / float(ring["max_life"]), 0.0, 1.0)
		var prog := 1.0 - frac
		var r_col: Color = ring["color"]
		var rad: float = lerpf(8.0, float(ring["max_radius"]), 1.0 - pow(1.0 - prog, 2.0))
		var sp := _pitch_to_screen(Vector2(ring["pos"]), 0.26)
		_fx_overlay.draw_arc(sp, rad, 0.0, TAU, 26, Color(r_col.r, r_col.g, r_col.b, frac * 0.72), lerpf(4.8, 1.4, prog), true)

	# 2. Aiming arrows (true perspective polygons lying flat on the 3D pitch!)
	if phase == MatchPhase.AIMING:
		var team_col: Color = GameState.PLAYER_TEAM["primary"]
		for ath in player_team:
			if ath == _dragging_athlete:
				continue
			if ath.has_aim:
				if ath.is_manual_aim:
					_draw_slingshot_arrow(_fx_overlay, ath, ath.aim_velocity, false, team_col)
				else:
					var pulse_t: float = float(_teammate_react_pulse.get(ath, 0.0))
					_draw_ai_teammate_arrow(_fx_overlay, ath, ath.aim_velocity, team_col, pulse_t)

		if _dragging_athlete != null and is_instance_valid(_dragging_athlete):
			var live_vel := _compute_launch_velocity(_dragging_athlete, _drag_pitch_pos, _drag_anchor_pos)
			var pull_vec := _drag_pitch_pos - _drag_anchor_pos
			_draw_active_drag_band(_fx_overlay, _dragging_athlete.pos2d, _dragging_athlete.pos2d + pull_vec)
			if live_vel.length() > 10.0:
				_draw_slingshot_arrow(_fx_overlay, _dragging_athlete, live_vel, true, team_col)
			else:
				var cancel_sp := _pitch_to_screen(_dragging_athlete.pos2d, 1.95)
				_draw_cancel_badge(_fx_overlay, cancel_sp)

	# 3. Radial clay starburst rays erupting from scored goalmouth
	if _goal_burst_timer > 0.0:
		var bt := clampf(_goal_burst_timer / 0.85, 0.0, 1.0)
		var prog := 1.0 - bt
		var burst_sp := _pitch_to_screen(_goal_burst_pos, 0.85)
		var ray_count := 14
		var inner_r := lerpf(16.0, 128.0, prog)
		var outer_r := lerpf(58.0, 235.0, 1.0 - pow(1.0 - prog, 2.2))
		for ri in range(ray_count):
			var ang := (float(ri) / float(ray_count)) * TAU + prog * 0.45
			var ray_dir := Vector2(cos(ang), sin(ang))
			var col := PopUITheme.YELLOW if (ri % 2 == 0) else _goal_scoring_color.lerp(PopUITheme.CREAM, 0.25)
			var w := lerpf(7.5, 2.0, prog)
			_fx_overlay.draw_line(
				burst_sp + ray_dir * inner_r,
				burst_sp + ray_dir * outer_r,
				Color(col.r, col.g, col.b, bt * 0.85),
				w,
				true
			)
			# Sparkling clay dot at ray tip
			_fx_overlay.draw_circle(
				burst_sp + ray_dir * (outer_r + 8.0),
				lerpf(6.5, 1.8, prog),
				Color(PopUITheme.CREAM.r, PopUITheme.CREAM.g, PopUITheme.CREAM.b, bt * 0.90)
			)

	# 4. Soft matte clay dust puff particles projected from 3D pitch
	for p in _particles:
		var frac := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var col: Color = p["color"]
		var sz: float = float(p["size"]) * lerpf(1.25, 0.72, frac) * (0.4 + 0.6 * frac)
		var sp := _pitch_to_screen(Vector2(p["pos"]), 0.25 + (1.0 - frac) * 0.45)
		_fx_overlay.draw_circle(sp + Vector2(1.5, 2.5), sz, Color(0.28, 0.21, 0.17, frac * 0.16))
		_fx_overlay.draw_circle(sp, sz, Color(col.r, col.g, col.b, frac * 0.88))

	# 5. Floating clay callout pills for magical item pickups & activations
	var font: Font = PopUITheme.get_display_font()
	for co in _floating_callouts:
		var frac := clampf(float(co["life"]) / float(co["max_life"]), 0.0, 1.0)
		var prog := 1.0 - frac
		var alpha := clampf(frac * 2.2, 0.0, 1.0)
		var bg_c: Color = co["color"]
		var txt: String = str(co["text"])
		var sp := _pitch_to_screen(Vector2(co["pos"]), 1.15 + prog * 1.10)
		var pill_w := maxf(130.0, float(txt.length()) * 11.2 + 28.0)
		var pill_bg := Color(bg_c.r, bg_c.g, bg_c.b, alpha)
		_draw_clay_pill(_fx_overlay, sp, Vector2(pill_w, 32.0), pill_bg)
		var use_white := bg_c.get_luminance() < 0.68
		var tc := PopUITheme.WHITE if use_white else PopUITheme.INK
		_fx_overlay.draw_string(font, sp + Vector2(-pill_w * 0.5, 5.5), txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 16, Color(tc.r, tc.g, tc.b, alpha))


func _draw_pitch_arrow_poly(canvas: Control, origin: Vector2, dir: Vector2, start_off: float, length: float, shaft_half_w: float, head_half_w: float, head_len: float, fill_col: Color, shade_col: Color, alpha: float) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var p_start := origin + dir * start_off
	var p_tip := p_start + dir * length
	var p_neck := p_tip - dir * minf(head_len, length * 0.45)

	if _arrow_scr_pts.size() != 7:
		_arrow_scr_pts.resize(7)
		_arrow_sh_pts.resize(7)
		_arrow_loop_pts.resize(8)

	var p0 := _pitch_to_screen(p_start + perp * shaft_half_w, 0.12)
	var p1 := _pitch_to_screen(p_neck + perp * shaft_half_w, 0.12)
	var p2 := _pitch_to_screen(p_neck + perp * head_half_w, 0.12)
	var p3 := _pitch_to_screen(p_tip, 0.12)
	var p4 := _pitch_to_screen(p_neck - perp * head_half_w, 0.12)
	var p5 := _pitch_to_screen(p_neck - perp * shaft_half_w, 0.12)
	var p6 := _pitch_to_screen(p_start - perp * shaft_half_w, 0.12)

	_arrow_scr_pts[0] = p0
	_arrow_scr_pts[1] = p1
	_arrow_scr_pts[2] = p2
	_arrow_scr_pts[3] = p3
	_arrow_scr_pts[4] = p4
	_arrow_scr_pts[5] = p5
	_arrow_scr_pts[6] = p6

	var sh_off := Vector2(2.0, 4.0)
	for i in range(7):
		_arrow_sh_pts[i] = _arrow_scr_pts[i] + sh_off
		_arrow_loop_pts[i] = _arrow_scr_pts[i]
	_arrow_loop_pts[7] = p0

	canvas.draw_colored_polygon(_arrow_sh_pts, Color(0.20, 0.15, 0.12, 0.24 * alpha))
	canvas.draw_colored_polygon(_arrow_scr_pts, fill_col)
	# Crisp clay rim along arrow edge
	canvas.draw_polyline(_arrow_loop_pts, shade_col, 2.2, true)


func _draw_clay_pill(canvas: Control, center: Vector2, size: Vector2, bg_col: Color) -> void:
	var half := size * 0.5
	var r := half.y
	var left_c := center + Vector2(-half.x + r, 0.0)
	var right_c := center + Vector2(half.x - r, 0.0)
	var sh_col := Color(0.26, 0.20, 0.16, 0.24)
	var shade_col := bg_col.darkened(0.18)
	# Soft drop shadow capsule
	canvas.draw_circle(left_c + Vector2(2.0, 4.0), r + 0.8, sh_col)
	canvas.draw_circle(right_c + Vector2(2.0, 4.0), r + 0.8, sh_col)
	canvas.draw_line(left_c + Vector2(2.0, 4.0), right_c + Vector2(2.0, 4.0), sh_col, size.y + 1.6, true)
	# Bottom-right clay bevel capsule
	canvas.draw_circle(left_c + Vector2(0.8, 2.0), r, shade_col)
	canvas.draw_circle(right_c + Vector2(0.8, 2.0), r, shade_col)
	canvas.draw_line(left_c + Vector2(0.8, 2.0), right_c + Vector2(0.8, 2.0), shade_col, size.y, true)
	# Main clay pill face
	canvas.draw_circle(left_c, r - 0.6, bg_col)
	canvas.draw_circle(right_c, r - 0.6, bg_col)
	canvas.draw_line(left_c, right_c, bg_col, size.y - 1.2, true)


func _draw_cancel_badge(canvas: Control, pos: Vector2) -> void:
	_draw_clay_pill(canvas, pos, Vector2(82.0, 28.0), PopUITheme.PANEL_BG)
	var font: Font = PopUITheme.get_display_font()
	canvas.draw_string(font, pos + Vector2(-30.0, 5.0), "CANCEL", HORIZONTAL_ALIGNMENT_CENTER, 60, 14, PopUITheme.CORAL.darkened(0.18))


func _get_kick_power_color(power: float) -> Color:
	var p := clampf(power, 0.0, 1.0)
	if p < 0.35:
		return PopUITheme.CYAN.lerp(PopUITheme.LIME, p / 0.35)
	elif p < 0.70:
		return PopUITheme.LIME.lerp(PopUITheme.YELLOW, (p - 0.35) / 0.35)
	elif p < 0.90:
		return PopUITheme.YELLOW.lerp(PopUITheme.ORANGE, (p - 0.70) / 0.20)
	return PopUITheme.ORANGE.lerp(PopUITheme.CORAL, (p - 0.90) / 0.10)


func _get_kick_power_label(power: float) -> String:
	if power < 0.30:
		return "SOFT"
	elif power < 0.62:
		return "PASS"
	elif power < 0.90:
		return "SHOT"
	return "MAX!"


func _draw_active_drag_band(canvas: Control, origin: Vector2, pointer: Vector2) -> void:
	var pull := pointer - origin
	var pull_dist := pull.length()
	var power := 0.0
	if pull_dist >= MIN_PULL_DIST:
		power = clampf((pull_dist - MIN_PULL_DIST) / (MAX_PULL_DIST - MIN_PULL_DIST), 0.0, 1.0)
	var power_col := _get_kick_power_color(power) if pull_dist >= MIN_PULL_DIST else PopUITheme.CLAY_SAND

	# Subtle max-pull boundary ring on the pitch so player feels the full drag range
	var ring_segs := 32
	var max_pts := PackedVector2Array()
	max_pts.resize(ring_segs + 1)
	for i in range(ring_segs + 1):
		var a := (float(i) / float(ring_segs)) * TAU
		max_pts[i] = _pitch_to_screen(origin + Vector2(cos(a), sin(a)) * MAX_PULL_DIST, 0.09)
	canvas.draw_polyline(max_pts, Color(PopUITheme.CREAM.r, PopUITheme.CREAM.g, PopUITheme.CREAM.b, 0.24), 2.0, true)

	# Growing circular power gauge ring around the athlete's base (sweeps 0..360 deg with kick level)
	var base_ring_r := 52.0
	var base_bg_pts := PackedVector2Array()
	base_bg_pts.resize(ring_segs + 1)
	for i in range(ring_segs + 1):
		var a := (float(i) / float(ring_segs)) * TAU
		base_bg_pts[i] = _pitch_to_screen(origin + Vector2(cos(a), sin(a)) * base_ring_r, 0.11)
	canvas.draw_polyline(base_bg_pts, Color(0.24, 0.19, 0.16, 0.22), 5.5, true)

	if power > 0.01:
		var arc_segs := maxi(4, int(ceilf(float(ring_segs) * power)))
		var arc_pts := PackedVector2Array()
		arc_pts.resize(arc_segs + 1)
		var start_a := (-pull).angle()
		for i in range(arc_segs + 1):
			var frac := float(i) / float(arc_segs)
			var a := start_a + frac * TAU * power
			arc_pts[i] = _pitch_to_screen(origin + Vector2(cos(a), sin(a)) * base_ring_r, 0.12)
		canvas.draw_polyline(arc_pts, Color(power_col.r, power_col.g, power_col.b, 0.92), 5.0, true)

	# Elastic pull band colored & thickened dynamically with kick tension
	var clamped_end := origin + pull.limit_length(MAX_PULL_DIST)
	var sp_a := _pitch_to_screen(origin, 0.14)
	var sp_b := _pitch_to_screen(clamped_end, 0.14)
	var band_w := lerpf(5.0, 9.2, power)
	canvas.draw_line(sp_a + Vector2(2.0, 4.0), sp_b + Vector2(2.0, 4.0), Color(0.26, 0.20, 0.16, 0.24), band_w + 2.5, true)
	canvas.draw_line(sp_a, sp_b, power_col.darkened(0.22), band_w + 1.6, true)
	canvas.draw_line(sp_a, sp_b, power_col, band_w * 0.72, true)
	var knob_r := lerpf(7.5, 11.5, power)
	canvas.draw_circle(sp_b + Vector2(1.5, 3.0), knob_r + 1.2, Color(0.26, 0.20, 0.16, 0.24))
	canvas.draw_circle(sp_b, knob_r, power_col.darkened(0.18))
	canvas.draw_circle(sp_b, knob_r * 0.76, power_col)
	canvas.draw_circle(sp_b, knob_r * 0.34, PopUITheme.CREAM)


func _draw_slingshot_arrow(canvas: Control, ath: StreetAthlete, vel: Vector2, is_live_drag: bool, _team_col: Color) -> void:
	var origin := ath.pos2d
	var max_spd := ath.max_launch_speed
	var speed := vel.length()
	var power := clampf((speed - MIN_LAUNCH_SPEED) / maxf(max_spd - MIN_LAUNCH_SPEED, 1.0), 0.0, 1.0)
	var display_pct := clampi(int(roundf(lerpf(5.0, 100.0, power))), 5, 100)
	var dir := vel.normalized()
	var arrow_len := lerpf(34.0, 190.0, power)

	var arrow_col := _get_kick_power_color(power)
	var alpha := 1.0 if is_live_drag else 0.92
	var fill_col := Color(arrow_col.r, arrow_col.g, arrow_col.b, alpha)
	var shade_col := Color(arrow_col.darkened(0.26).r, arrow_col.darkened(0.26).g, arrow_col.darkened(0.26).b, alpha)

	if is_live_drag:
		var traj := _simulate_aim_trajectory(ath, vel)
		var pts: Array[Vector2] = traj["points"]
		var bounce_pt: Vector2 = traj["bounce_point"]
		var ball_hit: Vector2 = traj["ball_hit_point"]

		var accum := 0.0
		var dot_spacing := 22.0
		var total_dist := 0.0
		for k in range(1, pts.size()):
			total_dist += pts[k - 1].distance_to(pts[k])
		var walked := 0.0
		for k in range(1, pts.size()):
			var a := pts[k - 1]
			var b := pts[k]
			var seg_len := a.distance_to(b)
			if seg_len < 0.001:
				continue
			var pos_in_seg := dot_spacing - accum
			while pos_in_seg <= seg_len:
				var pt := a.lerp(b, pos_in_seg / seg_len)
				var d_here := walked + pos_in_seg
				if d_here > arrow_len + ath.body_radius + 10.0:
					var frac := clampf(1.0 - (d_here / maxf(total_dist, 1.0)) * 0.75, 0.20, 1.0)
					var sp := _pitch_to_screen(pt, 0.12)
					canvas.draw_circle(sp + Vector2(1.0, 2.2), 4.6, Color(0.26, 0.20, 0.16, frac * 0.22))
					canvas.draw_circle(sp, 4.2, Color(PopUITheme.CREAM.r, PopUITheme.CREAM.g, PopUITheme.CREAM.b, frac * 0.94))
				pos_in_seg += dot_spacing
			accum = seg_len - (pos_in_seg - dot_spacing)
			walked += seg_len

		if bounce_pt != Vector2.INF:
			var bp := _pitch_to_screen(bounce_pt, 0.12)
			canvas.draw_arc(bp, 11.0, 0.0, TAU, 24, PopUITheme.YELLOW, 3.6, true)
			canvas.draw_circle(bp, 4.2, PopUITheme.CREAM)

		if ball_hit != Vector2.INF:
			var bh := _pitch_to_screen(ball_hit, 0.45)
			canvas.draw_arc(bh, 30.0, 0.0, TAU, 28, Color(PopUITheme.YELLOW.r, PopUITheme.YELLOW.g, PopUITheme.YELLOW.b, 0.92), 4.0, true)

			var b_pts: Array[Vector2] = traj.get("ball_points", [])
			var b_bounce: Vector2 = traj.get("ball_bounce_point", Vector2.INF)
			if b_pts.size() >= 2:
				var b_total := 0.0
				for k in range(1, b_pts.size()):
					b_total += b_pts[k - 1].distance_to(b_pts[k])
				var b_accum := 0.0
				var b_spacing := 24.0
				var b_walked := 0.0
				for k in range(1, b_pts.size()):
					var a := b_pts[k - 1]
					var b := b_pts[k]
					var seg_len := a.distance_to(b)
					if seg_len < 0.001:
						continue
					var pos_in_seg := b_spacing - b_accum
					while pos_in_seg <= seg_len:
						var pt := a.lerp(b, pos_in_seg / seg_len)
						var d_here := b_walked + pos_in_seg
						if d_here > ball.radius + 8.0:
							var frac := clampf(1.0 - (d_here / maxf(b_total, 1.0)) * 0.72, 0.22, 1.0)
							var sp := _pitch_to_screen(pt, 0.28)
							canvas.draw_circle(sp + Vector2(1.0, 2.2), 5.0, Color(0.26, 0.20, 0.16, frac * 0.24))
							canvas.draw_circle(sp, 4.6, Color(PopUITheme.YELLOW.r, PopUITheme.YELLOW.g, PopUITheme.YELLOW.b, frac * 0.96))
						pos_in_seg += b_spacing
					b_accum = seg_len - (pos_in_seg - b_spacing)
					b_walked += seg_len

				if b_bounce != Vector2.INF:
					var bbp := _pitch_to_screen(b_bounce, 0.26)
					canvas.draw_arc(bbp, 12.0, 0.0, TAU, 24, PopUITheme.CORAL, 3.6, true)
					canvas.draw_circle(bbp, 4.4, PopUITheme.YELLOW)

	var shaft_w := lerpf(7.0, 12.2, power) if is_live_drag else lerpf(6.5, 9.8, power)
	var head_w := lerpf(15.0, 24.0, power) if is_live_drag else lerpf(14.0, 19.0, power)
	var head_l := lerpf(20.0, 36.0, power) if is_live_drag else lerpf(18.0, 30.0, power)
	_draw_pitch_arrow_poly(
		canvas, origin, dir,
		ath.body_radius + 6.0, arrow_len,
		shaft_w, head_w, head_l,
		fill_col, shade_col, alpha
	)

	var font: Font = PopUITheme.get_display_font()
	if is_live_drag:
		var tier_txt := _get_kick_power_label(power)
		var pill_pos := _pitch_to_screen(origin, 2.15)
		var pill_w := 118.0
		var pill_h := 42.0
		_draw_clay_pill(canvas, pill_pos, Vector2(pill_w, pill_h), PopUITheme.PANEL_BG)

		# 5-segment continuous clay kick-level bar
		var seg_count := 5
		var seg_gap := 3.5
		var total_bar_w := 86.0
		var seg_w := (total_bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
		var bar_left := pill_pos.x - total_bar_w * 0.5
		var bar_y := pill_pos.y + 9.5
		var seg_h := 6.5
		for si in range(seg_count):
			var sx := bar_left + float(si) * (seg_w + seg_gap)
			var seg_min := float(si) / float(seg_count)
			var seg_max := float(si + 1) / float(seg_count)
			var seg_fill := clampf((power - seg_min) / (seg_max - seg_min), 0.0, 1.0)
			canvas.draw_rect(Rect2(sx, bar_y - seg_h * 0.5, seg_w, seg_h), PopUITheme.CLAY_SAND, true)
			if seg_fill > 0.01:
				var seg_col := _get_kick_power_color((seg_min + seg_max) * 0.5)
				canvas.draw_rect(Rect2(sx, bar_y - seg_h * 0.5, seg_w * seg_fill, seg_h), seg_col, true)

		var label_txt := "%s %d%%" % [tier_txt, display_pct]
		canvas.draw_string(font, pill_pos + Vector2(-52.0, 1.5), label_txt, HORIZONTAL_ALIGNMENT_CENTER, 104.0, 15, PopUITheme.INK)
	else:
		# Compact power chip on locked manual aim so player can see each disc's kick level
		var chip_pos := _pitch_to_screen(origin, 1.92)
		_draw_clay_pill(canvas, chip_pos, Vector2(54.0, 24.0), Color(PopUITheme.PANEL_BG.r, PopUITheme.PANEL_BG.g, PopUITheme.PANEL_BG.b, 0.94))
		canvas.draw_string(font, chip_pos + Vector2(-24.0, 4.5), "%d%%" % display_pct, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 13, fill_col.darkened(0.28))


func _draw_ai_teammate_arrow(canvas: Control, ath: StreetAthlete, vel: Vector2, team_col: Color, react_pulse: float) -> void:
	var power := clampf(vel.length() / maxf(ath.max_launch_speed, 1.0), 0.0, 1.0)
	var dir := vel.normalized()
	var arrow_len := lerpf(50.0, 140.0, power)
	var intent_col := TacticalAIBrain.get_intent_color(ath.ai_intent, team_col)
	var col := intent_col.lerp(PopUITheme.YELLOW, clampf(react_pulse * 1.4, 0.0, 0.85))
	var fill_col := Color(col.r, col.g, col.b, 0.84)
	var shade_col := Color(col.darkened(0.28).r, col.darkened(0.28).g, col.darkened(0.28).b, 0.90)

	# Subtle target indicator for bank shots, smart passes, coordinated screens, and magical item pickups (keeps pitch uncluttered)
	if (ath.ai_intent == TacticalAIBrain.Intent.BANK_SHOT or ath.ai_intent == TacticalAIBrain.Intent.PASS or ath.ai_intent == TacticalAIBrain.Intent.COLLECT_ITEM or ath.ai_intent == TacticalAIBrain.Intent.SCREEN) and ath.ai_intent_target.length_squared() > 1.0:
		var t_sp := _pitch_to_screen(ath.ai_intent_target, 0.14)
		var ring_col := Color(col.r, col.g, col.b, 0.65)
		canvas.draw_arc(t_sp, 10.5, 0.0, TAU, 20, ring_col, 2.6, true)
		canvas.draw_circle(t_sp, 3.4, Color(PopUITheme.CREAM.r, PopUITheme.CREAM.g, PopUITheme.CREAM.b, 0.82))

	_draw_pitch_arrow_poly(
		canvas, ath.pos2d, dir,
		ath.body_radius + 6.0, arrow_len,
		7.0, 15.0, 24.0,
		fill_col, shade_col, 0.84
	)
