extends Control
class_name MainMenu

## Cartoonish 3D Soft Clay (Claymorphism) Homescreen.
## Features a live 3D angled soft-clay stadium backdrop with uniform team showcase
## players, three clean primary actions (Play, Settings, Help), and clay modals.

const ATHLETE_SCENE: PackedScene = preload("res://scenes/athlete.tscn")
const BALL_SCENE: PackedScene = preload("res://scenes/ball.tscn")

@onready var safe_margin: MarginContainer = $SafeMargin
@onready var pitch_viewport: SubViewport = $Pitch3DContainer/PitchViewport
@onready var trophy_left: TextureRect = $SafeMargin/MainVBox/HeaderRow/TrophyLeft
@onready var title_lbl: Label = $SafeMargin/MainVBox/HeaderRow/TitleVBox/TitleLabel
@onready var subtitle_pill: PanelContainer = $SafeMargin/MainVBox/HeaderRow/TitleVBox/SubtitlePill
@onready var subtitle_lbl: Label = $SafeMargin/MainVBox/HeaderRow/TitleVBox/SubtitlePill/SubtitleLabel
@onready var menu_card: PanelContainer = $SafeMargin/MainVBox/MenuCenter/MenuCard
@onready var play_btn: Button = $SafeMargin/MainVBox/MenuCenter/MenuCard/MenuVBox/PlayBtn
@onready var settings_btn: Button = $SafeMargin/MainVBox/MenuCenter/MenuCard/MenuVBox/SettingsBtn
@onready var help_btn: Button = $SafeMargin/MainVBox/MenuCenter/MenuCard/MenuVBox/HelpBtn
@onready var summary_lbl: Label = $SafeMargin/MainVBox/MenuCenter/MenuCard/MenuVBox/SummaryLabel

@onready var settings_overlay: ColorRect = $SettingsOverlay
@onready var settings_card: PanelContainer = $SettingsOverlay/SettingsCenter/SettingsCard
@onready var settings_title: Label = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/SettingsTitle
@onready var teams_header: Label = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/TeamsSection/TeamsHeader
@onready var player_team_lbl: Label = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/TeamsSection/TeamsRow/PlayerTeamCol/PlayerTeamLabel
@onready var player_team_input: LineEdit = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/TeamsSection/TeamsRow/PlayerTeamCol/PlayerTeamInput
@onready var rival_team_lbl: Label = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/TeamsSection/TeamsRow/RivalTeamCol/RivalTeamLabel
@onready var rival_team_input: LineEdit = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/TeamsSection/TeamsRow/RivalTeamCol/RivalTeamInput
@onready var dur_header: Label = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/DurSection/DurHeader
@onready var dur_btn_0: Button = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/DurSection/DurRow/Dur0
@onready var dur_btn_1: Button = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/DurSection/DurRow/Dur1
@onready var dur_btn_2: Button = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/DurSection/DurRow/Dur2
@onready var settings_close_btn: Button = $SettingsOverlay/SettingsCenter/SettingsCard/SettingsVBox/SettingsCloseBtn

@onready var help_overlay: ColorRect = $HelpOverlay
@onready var help_card: PanelContainer = $HelpOverlay/HelpCenter/HelpCard
@onready var help_title: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpTitle
@onready var help_scroll: ScrollContainer = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll
@onready var help_well: PanelContainer = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell
@onready var controls_header: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/ControlsHeader
@onready var controls_body: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/ControlsBody
@onready var magic_header: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/MagicHeader
@onready var magic_intro: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/MagicIntro
@onready var magic_items_grid: GridContainer = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/MagicItemsGrid
@onready var rules_header: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/RulesHeader
@onready var rules_body: Label = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpScroll/HelpWell/HelpWellVBox/RulesBody
@onready var help_close_btn: Button = $HelpOverlay/HelpCenter/HelpCard/HelpVBox/HelpCloseBtn

var _dur_buttons: Array[Button] = []

var _bg_camera: Camera3D = null
var _bg_ball: StreetBall = null
var _bg_athletes: Array[StreetAthlete] = []
var _cam_time: float = 0.0
var _modal_tween: Tween = null


func _ready() -> void:
	PillowfortGamepad.clear_controls()
	theme = PopUITheme.build_theme()

	_dur_buttons = [dur_btn_0, dur_btn_1, dur_btn_2]

	settings_overlay.visible = false
	help_overlay.visible = false

	_build_3d_pitch_backdrop()
	_apply_static_styles()
	_connect_buttons()
	if not GameState.team_names_changed.is_connected(_refresh_settings_ui):
		GameState.team_names_changed.connect(_refresh_settings_ui)
	if not GameState.settings_changed.is_connected(_refresh_settings_ui):
		GameState.settings_changed.connect(_refresh_settings_ui)
	if not get_viewport().size_changed.is_connected(_update_responsive_layout):
		get_viewport().size_changed.connect(_update_responsive_layout)
	_refresh_settings_ui()
	_update_responsive_layout()
	_animate_entrance()


func _exit_tree() -> void:
	if _modal_tween != null and _modal_tween.is_valid():
		_modal_tween.kill()
	if GameState.team_names_changed.is_connected(_refresh_settings_ui):
		GameState.team_names_changed.disconnect(_refresh_settings_ui)
	if GameState.settings_changed.is_connected(_refresh_settings_ui):
		GameState.settings_changed.disconnect(_refresh_settings_ui)
	if get_viewport() != null and get_viewport().size_changed.is_connected(_update_responsive_layout):
		get_viewport().size_changed.disconnect(_update_responsive_layout)


func _update_responsive_layout() -> void:
	var vp_sz := get_viewport_rect().size
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return
	var is_touch := DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var is_narrow := vp_sz.x < 860.0

	var margin_x := 16 if is_narrow else 32
	var margin_y := 18 if is_narrow else 24
	safe_margin.add_theme_constant_override("margin_left", margin_x)
	safe_margin.add_theme_constant_override("margin_right", margin_x)
	safe_margin.add_theme_constant_override("margin_top", margin_y)
	safe_margin.add_theme_constant_override("margin_bottom", margin_y + 4)

	trophy_left.custom_minimum_size = Vector2(56, 56) if is_narrow else Vector2(76, 76)
	var title_sz := 44 if is_narrow else (50 if is_touch else 60)
	title_lbl.add_theme_font_size_override("font_size", title_sz)
	subtitle_lbl.add_theme_font_size_override("font_size", 15 if is_narrow else (20 if is_touch else 17))

	var target_menu_w := minf(420.0 if is_narrow else 360.0, vp_sz.x - 40.0)
	menu_card.custom_minimum_size = Vector2(maxf(280.0, target_menu_w), 0.0)

	var target_settings_w := minf(560.0, vp_sz.x - 36.0)
	settings_card.custom_minimum_size = Vector2(maxf(300.0, target_settings_w), 0.0)

	var target_help_w := minf(780.0, vp_sz.x - 32.0)
	help_card.custom_minimum_size = Vector2(maxf(300.0, target_help_w), 0.0)
	magic_items_grid.columns = 1 if is_narrow else 2
	var max_scroll_h := clampf(vp_sz.y - 220.0, 220.0, 620.0)
	help_scroll.custom_minimum_size = Vector2(0.0, max_scroll_h)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if settings_overlay != null and settings_overlay.visible:
			_commit_team_names()
			player_team_input.release_focus()
			rival_team_input.release_focus()
			_close_modal(settings_overlay)
		elif help_overlay != null and help_overlay.visible:
			_close_modal(help_overlay)
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		if settings_overlay != null and (settings_overlay.visible or (player_team_input != null and player_team_input.has_focus()) or (rival_team_input != null and rival_team_input.has_focus())):
			_save_team_inputs_live()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_overlay.visible:
			_commit_team_names()
			player_team_input.release_focus()
			rival_team_input.release_focus()
			_close_modal(settings_overlay)
			get_viewport().set_input_as_handled()
		elif help_overlay.visible:
			_close_modal(help_overlay)
			get_viewport().set_input_as_handled()


func _compute_menu_camera_pose(vp_sz: Vector2, sway_x: float, sway_z: float) -> Dictionary:
	var aspect := vp_sz.x / maxf(vp_sz.y, 1.0)
	if aspect < 1.15:
		# Portrait / narrow mobile framing: keep the updated 3D clay pitch bold and generous behind the card
		var t_narrow := clampf((1.15 - aspect) / 0.62, 0.0, 1.0)
		var look_p := Vector3(0.0, 0.10, -0.35)
		var base_p := Vector3(sway_x * 0.65, lerpf(15.6, 20.8, t_narrow), lerpf(10.6, 12.2, t_narrow) + sway_z * 0.45)
		return {"pos": base_p, "look": look_p, "fov": lerpf(36.0, 42.0, t_narrow)}
	# Landscape / desktop framing: heroic 3/4 showcase of the full updated 3D clay arena
	var look_l := Vector3(0.0, 0.12, -0.32)
	var base_l := Vector3(sway_x, 16.2, 11.4 + sway_z)
	var wide_scale := GameState.compute_camera_dist_scale(vp_sz, 16.0 / 9.0, 0.94)
	return {"pos": look_l + (base_l - look_l) * clampf(wide_scale, 1.0, 1.32), "look": look_l, "fov": 36.0}


func _process(delta: float) -> void:
	_cam_time += delta
	if _bg_camera != null:
		var sway_x := sin(_cam_time * 0.28) * 0.95
		var sway_z := cos(_cam_time * 0.22) * 0.45
		var vp_sz := Vector2(pitch_viewport.size)
		if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
			vp_sz = get_viewport_rect().size
		var pose := _compute_menu_camera_pose(vp_sz, sway_x, sway_z)
		_bg_camera.fov = float(pose["fov"])
		_bg_camera.position = pose["pos"] as Vector3
		_bg_camera.look_at(pose["look"] as Vector3, Vector3.UP)
	if _bg_ball != null:
		_bg_ball.update_visuals(delta)
	for ath in _bg_athletes:
		ath.update_visuals(delta, false)


func _make_clay_mat(col: Color, rough: float = 0.56, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.22
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _make_studio_env(bg_col: Color, ambient_energy: float = 0.42, exposure: float = 1.0) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg_col
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.98, 0.95, 1.0)
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = exposure
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 1.06
	return env


func _build_3d_pitch_backdrop() -> void:
	var root := Node3D.new()
	root.name = "MenuStadium3D"
	pitch_viewport.add_child(root)

	# Unified soft-clay sunlit sky-teal studio backdrop (replaces the harsh 50/50 split)
	var studio_bg_col := Color("#74BDD0")
	var we := WorldEnvironment.new()
	we.environment = _make_studio_env(studio_bg_col, 0.42, 1.0)
	root.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.position = Vector3(0.0, 18.0, 12.0)
	key_light.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	key_light.light_color = Color(1.0, 0.98, 0.93, 1.0)
	key_light.light_energy = 0.68
	key_light.shadow_enabled = false
	root.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.position = Vector3(-10.0, 12.0, -10.0)
	fill_light.rotation_degrees = Vector3(-30.0, -30.0, 0.0)
	fill_light.light_color = Color(0.86, 0.94, 1.0, 1.0)
	fill_light.light_energy = 0.18
	fill_light.shadow_enabled = false
	root.add_child(fill_light)

	_bg_camera = Camera3D.new()
	_bg_camera.near = 0.5
	_bg_camera.far = 260.0
	var init_pose := _compute_menu_camera_pose(get_viewport_rect().size, 0.0, 0.0)
	_bg_camera.fov = float(init_pose["fov"])
	_bg_camera.position = init_pose["pos"] as Vector3
	root.add_child(_bg_camera)
	_bg_camera.look_at(init_pose["look"] as Vector3, Vector3.UP)
	_bg_camera.current = true

	var pw := NeonArena.PITCH_RECT.size.x * NeonArena.WORLD_SCALE
	var pd := NeonArena.PITCH_RECT.size.y * NeonArena.WORLD_SCALE
	var half_w := pw * 0.5
	var half_d := pd * 0.5

	# Unified soft-clay studio floor + stepped warm clay podium surround
	var bg_plane := PlaneMesh.new()
	bg_plane.size = Vector2(280.0, 280.0)
	var studio_floor := MeshInstance3D.new()
	studio_floor.mesh = bg_plane
	studio_floor.material_override = _make_clay_mat(Color("#7DC4D6"), 0.88, false)
	studio_floor.position = Vector3(0.0, -0.62, 0.0)
	studio_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(studio_floor)

	# Soft stepped outer clay apron framing the stadium plinth
	var outer_apron := MeshInstance3D.new()
	var apron_box := BoxMesh.new()
	apron_box.size = Vector3(pw + 5.6, 0.24, pd + 5.0)
	outer_apron.mesh = apron_box
	outer_apron.material_override = _make_clay_mat(Color("#CFE6EC"), 0.80)
	outer_apron.position = Vector3(0.0, -0.50, 0.0)
	outer_apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outer_apron)

	# Stadium plinth (warm sandstone clay)
	var plinth := MeshInstance3D.new()
	var plinth_box := BoxMesh.new()
	plinth_box.size = Vector3(pw + 3.0, 0.50, pd + 2.6)
	plinth.mesh = plinth_box
	plinth.material_override = _make_clay_mat(Color("#DDD0B4"), 0.74)
	plinth.position = Vector3(0.0, -0.28, 0.0)
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plinth)

	# 3D Playable Turf Plane (matches updated arena pitch)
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
	pitch_inst.mesh = pitch_mesh
	pitch_inst.material_override = pitch_mat
	pitch_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pitch_inst)

	# Chunky cream clay perimeter walls + warm golden curb trim (matching arena.gd)
	var mat_wall := _make_clay_mat(Color("#FBF0DA"), 0.66)
	var mat_trim := _make_clay_mat(Color("#F6A84A"), 0.52)
	var mat_coral_accent := _make_clay_mat(Color("#F0687C"), 0.50)
	var wall_h := 0.85
	var wall_t := 0.95
	var corner_r := NeonArena.CORNER_PAD * NeonArena.WORLD_SCALE + 0.10

	for sz: float in [-1.0, 1.0]:
		var wall_box := BoxMesh.new()
		wall_box.size = Vector3(pw - corner_r * 1.1, wall_h, wall_t)
		var w_inst := MeshInstance3D.new()
		w_inst.mesh = wall_box
		w_inst.material_override = mat_wall
		w_inst.position = Vector3(0.0, wall_h * 0.42, sz * (half_d + wall_t * 0.5))
		root.add_child(w_inst)

		var trim_box := BoxMesh.new()
		trim_box.size = Vector3(pw - corner_r * 1.4, 0.18, 0.20)
		var t_inst := MeshInstance3D.new()
		t_inst.mesh = trim_box
		t_inst.material_override = mat_trim
		t_inst.position = Vector3(0.0, 0.09, sz * (half_d + 0.08))
		root.add_child(t_inst)

	var goal_half_w := (NeonArena.GOAL_Y_MAX - NeonArena.GOAL_Y_MIN) * 0.5 * NeonArena.WORLD_SCALE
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
				root.add_child(e_inst)

				var et_box := BoxMesh.new()
				et_box.size = Vector3(0.20, 0.18, end_seg_len)
				var et_inst := MeshInstance3D.new()
				et_inst.mesh = et_box
				et_inst.material_override = mat_trim
				et_inst.position = Vector3(sx * (half_w + 0.08), 0.09, seg_z)
				root.add_child(et_inst)

	# 4 Updated Corner Drums & Ground-Level Coiled Spring Target Bumpers (matching arena.gd)
	var ring_mat := _make_clay_mat(Color("#F26076"), 0.46)
	var cream_mat := _make_clay_mat(Color("#FBF5EA"), 0.50)
	var rim_dark_mat := _make_clay_mat(Color("#CC465C"), 0.50)
	var spring_metal_mat := _make_clay_mat(Color("#9AA6B2"), 0.40)
	var spring_base_mat := _make_clay_mat(Color("#B84256"), 0.52)
	var bumper_depth_world := NeonArena.CORNER_BUMPER_DEPTH * NeonArena.WORLD_SCALE

	for cs: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var c_cyl := CylinderMesh.new()
		c_cyl.top_radius = corner_r + 0.12
		c_cyl.bottom_radius = corner_r + 0.18
		c_cyl.height = wall_h
		c_cyl.radial_segments = 24
		var c_inst := MeshInstance3D.new()
		c_inst.mesh = c_cyl
		c_inst.material_override = mat_wall
		c_inst.position = Vector3(cs.x * (half_w + 0.44), wall_h * 0.42, cs.y * (half_d + 0.44))
		root.add_child(c_inst)

		var inward_3d := Vector3(-cs.x, 0.0, -cs.y).normalized()
		var corner_vertex_3d := Vector3(cs.x * half_w, 0.0, cs.y * half_d)
		var front_c := corner_vertex_3d + inward_3d * bumper_depth_world

		var bevel_box := BoxMesh.new()
		bevel_box.size = Vector3(1.85, 0.10, 0.60)
		var b_inst := MeshInstance3D.new()
		b_inst.mesh = bevel_box
		b_inst.material_override = mat_coral_accent
		var curb_pos := corner_vertex_3d + inward_3d * (bumper_depth_world * 0.52)
		b_inst.position = Vector3(curb_pos.x, 0.05, curb_pos.z)
		b_inst.rotation.y = atan2(-cs.x, -cs.y)
		root.add_child(b_inst)

		var pad := Node3D.new()
		root.add_child(pad)
		var pad_pos := Vector3(front_c.x - inward_3d.x * 0.16, 0.46, front_c.z - inward_3d.z * 0.16)
		pad.look_at_from_position(pad_pos, pad_pos + inward_3d, Vector3.UP)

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
		pad.add_child(shaft_inst)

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
			pad.add_child(coil_inst)

		var pad_face := Node3D.new()
		pad_face.scale = Vector3(1.42, 0.86, 1.0)
		pad.add_child(pad_face)
		var layers := [
			{"r": 0.56, "h": 0.26, "z": 0.06, "mat": rim_dark_mat},
			{"r": 0.53, "h": 0.22, "z": -0.02, "mat": ring_mat},
			{"r": 0.37, "h": 0.24, "z": -0.06, "mat": cream_mat},
			{"r": 0.22, "h": 0.26, "z": -0.09, "mat": ring_mat},
			{"r": 0.10, "h": 0.28, "z": -0.11, "mat": cream_mat},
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

	# Full Updated 3D Arched Goals with 3D Woven Nets on left & right
	_build_bg_goal(root, -1.0, half_w, GameState.PLAYER_TEAM["primary"])
	_build_bg_goal(root, 1.0, half_w, GameState.RIVAL_TEAM["primary"])

	# Classic 3D black-and-white clay football at centre spot
	_bg_ball = BALL_SCENE.instantiate() as StreetBall
	root.add_child(_bg_ball)
	_bg_ball.reset_to(NeonArena.PITCH_CENTER)

	# Decorative uniform 4v4 squads lined up cleanly on the wings flanking the menu card
	_bg_athletes.clear()
	var p_offsets := [
		Vector2(-225.0, -118.0),
		Vector2(-252.0, 114.0),
		Vector2(-340.0, -44.0),
		Vector2(-374.0, 74.0),
	]
	var r_offsets := [
		Vector2(225.0, 118.0),
		Vector2(252.0, -114.0),
		Vector2(340.0, 44.0),
		Vector2(374.0, -74.0),
	]
	for i in range(4):
		var pa := ATHLETE_SCENE.instantiate() as StreetAthlete
		pa.team_id = 0
		pa.squad_index = i
		root.add_child(pa)
		pa.reset_to(NeonArena.PITCH_CENTER + p_offsets[i])
		_bg_athletes.append(pa)

		var ra := ATHLETE_SCENE.instantiate() as StreetAthlete
		ra.team_id = 1
		ra.squad_index = i
		root.add_child(ra)
		ra.reset_to(NeonArena.PITCH_CENTER + r_offsets[i])
		_bg_athletes.append(ra)

	# Showcase 2 gently floating magical pickups on the upper/lower midfield flanks
	var showcase_pickups := [
		{"type": MagicItems.ItemType.POWER_SURGE, "offset": Vector2(-215.0, 22.0)},
		{"type": MagicItems.ItemType.TURBO_BOOST, "offset": Vector2(215.0, -22.0)},
	]
	for sp_cfg in showcase_pickups:
		var pickup_node: MagicalPickup = NeonArena.PICKUP_SCENE.instantiate() as MagicalPickup
		pickup_node.item_type = int(sp_cfg["type"])
		pickup_node.pos2d = NeonArena.PITCH_CENTER + (sp_cfg["offset"] as Vector2)
		root.add_child(pickup_node)

	NeonArena._disable_shadows_recursive(root)


func _build_bg_goal(root: Node3D, side_sign: float, half_w: float, team_col: Color) -> void:
	var goal_w := (NeonArena.GOAL_Y_MAX - NeonArena.GOAL_Y_MIN) * NeonArena.WORLD_SCALE
	var goal_d := NeonArena.GOAL_DEPTH * NeonArena.WORLD_SCALE
	var goal_h := 2.20
	var post_r := NeonArena.GOALPOST_RADIUS * NeonArena.WORLD_SCALE

	var g_pivot := Node3D.new()
	g_pivot.position = Vector3(side_sign * half_w, 0.0, 0.0)
	root.add_child(g_pivot)

	var floor_mat := _make_clay_mat(team_col.lerp(Color("#F6F4EC"), 0.14), 0.68)
	var f_box := BoxMesh.new()
	f_box.size = Vector3(goal_d, 0.06, goal_w)
	var f_inst := MeshInstance3D.new()
	f_inst.mesh = f_box
	f_inst.material_override = floor_mat
	f_inst.position = Vector3(side_sign * goal_d * 0.5, 0.01, 0.0)
	g_pivot.add_child(f_inst)

	var arch_mat := _make_clay_mat(Color("#F2667B"), 0.36)
	var post_mat := _make_clay_mat(PopUITheme.CREAM, 0.44)
	for sz: float in [-1.0, 1.0]:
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

	var arch_segs := 12
	for k in range(arch_segs):
		var t0 := float(k) / float(arch_segs)
		var t1 := float(k + 1) / float(arch_segs)
		var z0 := lerpf(-goal_w * 0.5, goal_w * 0.5, t0)
		var z1 := lerpf(-goal_w * 0.5, goal_w * 0.5, t1)
		var y0 := goal_h * 0.76 + sin(t0 * PI) * 0.78
		var y1 := goal_h * 0.76 + sin(t1 * PI) * 0.78
		var seg_vec := Vector3(0.0, y1 - y0, z1 - z0)
		var seg_cyl := CylinderMesh.new()
		seg_cyl.top_radius = post_r * 0.68
		seg_cyl.bottom_radius = post_r * 0.68
		seg_cyl.height = seg_vec.length() + 0.08
		seg_cyl.radial_segments = 12
		var seg_inst := MeshInstance3D.new()
		seg_inst.mesh = seg_cyl
		seg_inst.material_override = arch_mat
		seg_inst.position = Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
		seg_inst.rotation.x = atan2(seg_vec.z, seg_vec.y)
		g_pivot.add_child(seg_inst)

	# Ground curb & side bars framing the 3D woven net
	var curb_mat := _make_clay_mat(Color("#F7F0DE"), 0.50)
	var back_wall := BoxMesh.new()
	back_wall.size = Vector3(0.28, 0.30, goal_w + 0.36)
	var bw_inst := MeshInstance3D.new()
	bw_inst.mesh = back_wall
	bw_inst.material_override = curb_mat
	bw_inst.position = Vector3(side_sign * (goal_d + 0.08), 0.15, 0.0)
	g_pivot.add_child(bw_inst)

	for sz: float in [-1.0, 1.0]:
		var side_bar := BoxMesh.new()
		side_bar.size = Vector3(goal_d + 0.12, 0.18, 0.16)
		var sb_inst := MeshInstance3D.new()
		sb_inst.mesh = side_bar
		sb_inst.material_override = curb_mat
		sb_inst.position = Vector3(side_sign * (goal_d * 0.5), 0.09, sz * goal_w * 0.5)
		g_pivot.add_child(sb_inst)

	var back_post_h := goal_h * 0.62
	var stanchion_r := post_r * 0.38
	for sz: float in [-1.0, 1.0]:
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
		s_inst.basis = NeonArena._basis_align_y(s_vec.normalized())
		g_pivot.add_child(s_inst)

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
		rc_inst.basis = NeonArena._basis_align_y(sv.normalized())
		g_pivot.add_child(rc_inst)

	# 3D Woven Net Cords & Translucent Volume Shell (shared exact geometry with NeonArena)
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color("#FCF8F0")
	cord_mat.roughness = 0.58
	cord_mat.metallic = 0.0

	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(1.0, 0.98, 0.93, 0.16)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_mat.roughness = 0.86

	var net_meshes := NeonArena._build_3d_goal_net_meshes(side_sign, goal_w, goal_d, goal_h, back_post_h)
	var cord_inst := MeshInstance3D.new()
	cord_inst.mesh = net_meshes["cords"]
	cord_inst.material_override = cord_mat
	g_pivot.add_child(cord_inst)

	var shell_inst := MeshInstance3D.new()
	shell_inst.mesh = net_meshes["shell"]
	shell_inst.material_override = net_mat
	g_pivot.add_child(shell_inst)


func _animate_entrance() -> void:
	menu_card.modulate = Color(1, 1, 1, 0)
	menu_card.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(menu_card, "modulate", Color.WHITE, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(menu_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _open_modal(overlay: ColorRect, card: PanelContainer) -> void:
	overlay.visible = true
	overlay.modulate = Color(1, 1, 1, 0)
	card.reset_size()
	var card_sz := card.size if card.size.x > 1.0 and card.size.y > 1.0 else card.get_combined_minimum_size()
	card.pivot_offset = card_sz * 0.5
	card.scale = Vector2(0.86, 0.86)
	if _modal_tween != null and _modal_tween.is_valid():
		_modal_tween.kill()
	_modal_tween = create_tween()
	_modal_tween.set_parallel(true)
	_modal_tween.tween_property(overlay, "modulate", Color.WHITE, 0.16)
	_modal_tween.tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_modal(overlay: ColorRect) -> void:
	overlay.visible = false


func _populate_magic_items_help(is_touch: bool) -> void:
	for child in magic_items_grid.get_children():
		child.queue_free()

	var item_entries: Array[Dictionary] = [
		{"type": MagicItems.ItemType.POWER_SURGE, "name": "Power Surge", "desc": "Boosts strike power & ball speed this turn."},
		{"type": MagicItems.ItemType.TITAN_SIZE, "name": "Titan Size", "desc": "Grows your squad into giant heavyweights."},
		{"type": MagicItems.ItemType.GOAL_SHIELD, "name": "Goal Shield", "desc": "Raises a bouncy crystal wall across your goal."},
		{"type": MagicItems.ItemType.BALL_MAGNET, "name": "Ball Magnet", "desc": "Pulls the ball towards your nearest player."},
		{"type": MagicItems.ItemType.TURBO_BOOST, "name": "Turbo Boost", "desc": "Boosts squad launch speed & glide distance."},
		{"type": MagicItems.ItemType.FROST_TRAP, "name": "Frost Trap", "desc": "Chills rivals, slashing their launch speed."},
		{"type": MagicItems.ItemType.SHOCKWAVE, "name": "Shockwave", "desc": "First hit blasts nearby rivals away."},
	]

	var name_sz := 16 if is_touch else 14
	var desc_sz := 14 if is_touch else 13
	var icon_sz := Vector2(26, 26) if is_touch else Vector2(22, 22)

	for entry in item_entries:
		var itype: int = int(entry["type"])
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN

		var icon := TextureRect.new()
		icon.custom_minimum_size = icon_sz
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.texture = MagicItems.get_icon_texture(itype)
		row.add_child(icon)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.add_theme_constant_override("separation", 1)

		var name_lbl := Label.new()
		name_lbl.text = str(entry["name"])
		var tint_col := MagicItems.get_primary_color(itype).darkened(0.28)
		PopUITheme.style_pop_label(name_lbl, name_sz, tint_col, true, 0)
		text_col.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(entry["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PopUITheme.style_pop_label(desc_lbl, desc_sz, PopUITheme.INK, false, 0)
		text_col.add_child(desc_lbl)

		row.add_child(text_col)
		magic_items_grid.add_child(row)


func _apply_static_styles() -> void:
	var is_touch := DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")

	# Soft sculpted clay title floating over the live 3D clay stadium backdrop
	PopUITheme.style_pop_label(title_lbl, 60 if not is_touch else 50, PopUITheme.CREAM, true, 4)
	title_lbl.add_theme_constant_override("outline_size", 5)
	title_lbl.add_theme_color_override("font_outline_color", Color("#6B4E3D"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 2)
	title_lbl.add_theme_constant_override("shadow_offset_y", 5)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.20, 0.15, 0.12, 0.42))

	subtitle_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 4, 16, Vector2(2, 5), 18, 6))
	PopUITheme.style_pop_label(subtitle_lbl, 17 if not is_touch else 20, PopUITheme.INK, true, 0)

	# Clean puffy central 3-button menu card
	var card_bg := Color(PopUITheme.PANEL_BG.r, PopUITheme.PANEL_BG.g, PopUITheme.PANEL_BG.b, 0.95)
	menu_card.add_theme_stylebox_override("panel", PopUITheme.make_card_style(card_bg, PopUITheme.INK, 7, 28, Vector2(6, 12), 28, 24))
	PopUITheme.style_pop_label(summary_lbl, 16 if not is_touch else 20, PopUITheme.MUTED_TEXT, false, 0)

	var play_h := 84 if is_touch else 66
	var sub_h := 74 if is_touch else 56
	play_btn.custom_minimum_size = Vector2(290, play_h)
	settings_btn.custom_minimum_size = Vector2(290, sub_h)
	help_btn.custom_minimum_size = Vector2(290, sub_h)
	PopUITheme.style_button(play_btn, PopUITheme.LIME, PopUITheme.WHITE, 30 if not is_touch else 32, true)
	PopUITheme.style_button(settings_btn, PopUITheme.YELLOW, PopUITheme.INK, 24 if not is_touch else 26)
	PopUITheme.style_button(help_btn, PopUITheme.CYAN, PopUITheme.WHITE, 24 if not is_touch else 26)

	# Settings modal styling
	settings_card.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 7, 28, Vector2(6, 12), 34, 26))
	PopUITheme.style_pop_label(settings_title, 38, PopUITheme.CYAN.darkened(0.24), true, 2)
	PopUITheme.style_pop_label(teams_header, 20 if not is_touch else 24, PopUITheme.INK, true, 0)
	PopUITheme.style_pop_label(player_team_lbl, 15 if not is_touch else 18, PopUITheme.CYAN.darkened(0.34), true, 0)
	PopUITheme.style_pop_label(rival_team_lbl, 15 if not is_touch else 18, PopUITheme.CORAL.darkened(0.30), true, 0)
	var input_font_sz := 20 if is_touch else 18
	PopUITheme.style_line_edit(player_team_input, PopUITheme.CYAN, input_font_sz)
	PopUITheme.style_line_edit(rival_team_input, PopUITheme.CORAL, input_font_sz)
	player_team_input.max_length = GameState.MAX_TEAM_NAME_LENGTH
	rival_team_input.max_length = GameState.MAX_TEAM_NAME_LENGTH
	player_team_input.placeholder_text = GameState.DEFAULT_PLAYER_TEAM_NAME
	rival_team_input.placeholder_text = GameState.DEFAULT_RIVAL_TEAM_NAME
	player_team_input.custom_minimum_size = Vector2(0, 56 if is_touch else 44)
	rival_team_input.custom_minimum_size = Vector2(0, 56 if is_touch else 44)

	PopUITheme.style_pop_label(dur_header, 20 if not is_touch else 24, PopUITheme.INK, true, 0)
	PopUITheme.style_button(settings_close_btn, PopUITheme.LIME, PopUITheme.WHITE, 24 if not is_touch else 26, true)
	if is_touch:
		settings_close_btn.custom_minimum_size = Vector2(220, 74)
		for b in _dur_buttons:
			b.custom_minimum_size = Vector2(110, 68)

	# Help modal styling
	help_card.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 7, 28, Vector2(6, 12), 26, 16))
	help_well.add_theme_stylebox_override("panel", PopUITheme.make_inset_well_style(PopUITheme.PANEL_ALT, 20, 16, 10))
	PopUITheme.style_pop_label(help_title, 30, PopUITheme.CYAN.darkened(0.24), true, 2)
	PopUITheme.style_pop_label(controls_header, 17 if not is_touch else 20, PopUITheme.INK, true, 0)
	PopUITheme.style_pop_label(magic_header, 17 if not is_touch else 20, PopUITheme.INK, true, 0)
	PopUITheme.style_pop_label(rules_header, 17 if not is_touch else 20, PopUITheme.INK, true, 0)
	PopUITheme.style_pop_label(controls_body, 14 if not is_touch else 16, PopUITheme.INK, false, 0)
	PopUITheme.style_pop_label(magic_intro, 14 if not is_touch else 16, PopUITheme.INK, false, 0)
	PopUITheme.style_pop_label(rules_body, 14 if not is_touch else 16, PopUITheme.INK, false, 0)
	PopUITheme.style_button(help_close_btn, PopUITheme.CYAN, PopUITheme.WHITE, 21 if not is_touch else 24, true)
	if is_touch:
		help_close_btn.custom_minimum_size = Vector2(220, 68)
		controls_body.text = "• Tap and drag back on any of your 4 blue players to aim — drag further for a stronger kick, or keep it short for a gentle pass.\n• Drag back to centre to cancel. All players launch automatically when the 6s timer ends."
		magic_intro.text = "• Glowing pickups spawn on the pitch — touch one to collect it (hold up to 4 at a time; use one at 4/4 to pick up more).\n• Tap a bottom HUD slot during the 6s planning phase to activate 1 item per turn."
	else:
		controls_body.text = "• Click and drag back on any of your 4 blue players to aim — drag further for a stronger kick, or keep it short for a gentle pass.\n• Right-click a player (or drag back to centre) to cancel. Launch when the 6s timer ends (or press Space)."
		magic_intro.text = "• Glowing pickups spawn on the pitch — touch one to collect it (hold up to 4 at a time; use one at 4/4 to pick up more).\n• Activate 1 item per turn during the 6s planning phase via the bottom HUD slots or keys 1–4 / E."
	_populate_magic_items_help(is_touch)


func _connect_buttons() -> void:
	play_btn.pressed.connect(func():
		if settings_overlay.visible:
			_commit_team_names()
		AudioManager.play_sfx("whistle", 0.02, -2.0)
		get_tree().change_scene_to_file("res://scenes/arena.tscn")
	)

	settings_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.06, -4.0)
		_refresh_settings_ui()
		_open_modal(settings_overlay, settings_card)
	)

	help_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.06, -4.0)
		_refresh_settings_ui()
		_open_modal(help_overlay, help_card)
	)

	settings_close_btn.pressed.connect(func():
		_commit_team_names()
		player_team_input.release_focus()
		rival_team_input.release_focus()
		AudioManager.play_sfx("click", 0.06, -4.0)
		_close_modal(settings_overlay)
	)

	help_close_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.06, -4.0)
		_close_modal(help_overlay)
	)

	player_team_input.text_changed.connect(_on_team_input_changed)
	rival_team_input.text_changed.connect(_on_team_input_changed)
	player_team_input.text_submitted.connect(func(_new_text: String):
		_commit_team_names()
		rival_team_input.grab_focus()
	)
	rival_team_input.text_submitted.connect(func(_new_text: String):
		_commit_team_names()
		rival_team_input.release_focus()
	)
	player_team_input.focus_exited.connect(_commit_team_names)
	rival_team_input.focus_exited.connect(_commit_team_names)

	for i in range(_dur_buttons.size()):
		var idx := i
		_dur_buttons[i].pressed.connect(func():
			GameState.set_match_duration(GameState.DURATIONS[idx])
			AudioManager.play_sfx("click", 0.06, -4.0)
			_refresh_settings_ui()
		)


func _on_team_input_changed(_new_text: String) -> void:
	_save_team_inputs_live()


func _save_team_inputs_live() -> void:
	if player_team_input == null or rival_team_input == null:
		return
	# Persist immediately on every edit without overwriting focused LineEdit text (preserves Android IME & cursor)
	GameState.set_team_names(player_team_input.text, rival_team_input.text, true)
	var clean_p := GameState.get_player_team_name()
	var clean_r := GameState.get_rival_team_name()
	summary_lbl.text = "%s vs %s\nMatch: %s" % [clean_p, clean_r, GameState.get_duration_label()]
	rules_body.text = "• Any teammate you don't manually aim is controlled by smart AI.\n• Score in the right-hand goal and stop %s scoring in yours. Level at full time? Golden Goal!" % clean_r


func _commit_team_names() -> void:
	if player_team_input == null or rival_team_input == null:
		return
	GameState.set_team_names(player_team_input.text, rival_team_input.text, true)
	var clean_p := GameState.get_player_team_name()
	var clean_r := GameState.get_rival_team_name()
	if player_team_input.text != clean_p:
		player_team_input.text = clean_p
	if rival_team_input.text != clean_r:
		rival_team_input.text = clean_r
	summary_lbl.text = "%s vs %s\nMatch: %s" % [clean_p, clean_r, GameState.get_duration_label()]
	rules_body.text = "• Any teammate you don't manually aim is controlled by smart AI.\n• Score in the right-hand goal and stop %s scoring in yours. Level at full time? Golden Goal!" % clean_r


func _refresh_settings_ui() -> void:
	var is_touch := DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var btn_sz := 21 if is_touch else 18

	var p_name := GameState.get_player_team_name()
	var r_name := GameState.get_rival_team_name()
	if not player_team_input.has_focus():
		player_team_input.text = p_name
	if not rival_team_input.has_focus():
		rival_team_input.text = r_name

	for i in range(_dur_buttons.size()):
		var sel := (GameState.match_duration == GameState.DURATIONS[i])
		PopUITheme.style_button(_dur_buttons[i], PopUITheme.YELLOW if sel else PopUITheme.SURFACE_WHITE, PopUITheme.INK, btn_sz, sel)

	summary_lbl.text = "%s vs %s\nMatch: %s" % [p_name, r_name, GameState.get_duration_label()]
	rules_body.text = "• Any teammate you don't manually aim is controlled by smart AI.\n• Score in the right-hand goal and stop %s scoring in yours. Level at full time? Golden Goal!" % r_name
