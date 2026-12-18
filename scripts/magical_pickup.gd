extends Node3D
class_name MagicalPickup

## Floating, gently bobbing 3D soft-clay magical item pickup on the pitch.
## Each of the 7 magical items has its own chunky 3D clay sculpt and ground glow ring.

const PITCH_CENTER := Vector2(640.0, 368.0)
const WORLD_SCALE := 0.02

static var _shared_base_meshes: Dictionary = {}
static var _shared_base_mats: Dictionary = {}
static var _shared_item_mats: Dictionary = {}

@export var item_type: int = MagicItems.ItemType.POWER_SURGE
@export var pickup_radius: float = 28.0

var pos2d: Vector2 = PITCH_CENTER
var is_collected: bool = false

var _bob_time: float = 0.0
var _spawn_scale: float = 0.01
var _item_pivot: Node3D = null
var _ring_mesh: MeshInstance3D = null
var _active_tween: Tween = null


func _ready() -> void:
	_bob_time = randf() * TAU
	_build_visuals()
	_sync_3d_transform()
	_animate_spawn_in()


func _exit_tree() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()


static func _make_clay_mat(col: Color, rough: float = 0.42, emission_strength: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	if emission_strength > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission_strength
	return m


static func _ensure_shared_base_resources() -> void:
	if not _shared_base_meshes.is_empty():
		return
	var pad_cyl := CylinderMesh.new()
	pad_cyl.top_radius = 0.62
	pad_cyl.bottom_radius = 0.66
	pad_cyl.height = 0.018
	pad_cyl.radial_segments = 18
	_shared_base_meshes["pad"] = pad_cyl

	var ring_torus := TorusMesh.new()
	ring_torus.inner_radius = 0.54
	ring_torus.outer_radius = 0.68
	ring_torus.rings = 20
	ring_torus.ring_segments = 8
	_shared_base_meshes["ring"] = ring_torus

	_shared_base_mats["cream"] = _make_clay_mat(PopUITheme.CREAM, 0.44, 0.05)
	_shared_base_mats["flame"] = _make_clay_mat(Color("#FFE066"), 0.30, 0.35)


static func _get_item_mats(itype: int) -> Dictionary:
	if _shared_item_mats.has(itype):
		return _shared_item_mats[itype]
	var primary := MagicItems.get_primary_color(itype)
	var accent := MagicItems.get_accent_color(itype)
	var info := MagicItems.get_info(itype)
	var dark_col: Color = info.get("dark", primary.darkened(0.28))

	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(primary.r, primary.g, primary.b, 0.24)
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.88)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var bundle := {
		"pad": pad_mat,
		"ring": ring_mat,
		"primary": _make_clay_mat(primary, 0.38, 0.14),
		"accent": _make_clay_mat(accent, 0.34, 0.22),
		"dark": _make_clay_mat(dark_col, 0.48, 0.0),
	}
	_shared_item_mats[itype] = bundle
	return bundle


func _build_visuals() -> void:
	for child in get_children():
		child.queue_free()

	_ensure_shared_base_resources()
	var mats := _get_item_mats(item_type)

	# 1. Subtle translucent ground glow pad
	var pad_inst := MeshInstance3D.new()
	pad_inst.mesh = _shared_base_meshes["pad"]
	pad_inst.material_override = mats["pad"]
	pad_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad_inst.position = Vector3(0.0, 0.022, 0.0)
	add_child(pad_inst)

	# 3. Glowing clay ground halo ring
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = _shared_base_meshes["ring"]
	_ring_mesh.material_override = mats["ring"]
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mesh.position = Vector3(0.0, 0.045, 0.0)
	_ring_mesh.scale = Vector3(1.0, 0.32, 1.0)
	add_child(_ring_mesh)

	# 4. Floating sculpted 3D soft-clay item pivot
	_item_pivot = Node3D.new()
	_item_pivot.name = "ItemPivot"
	_item_pivot.position = Vector3(0.0, 0.82, 0.0)
	add_child(_item_pivot)

	var mat_primary: StandardMaterial3D = mats["primary"]
	var mat_accent: StandardMaterial3D = mats["accent"]
	var mat_dark: StandardMaterial3D = mats["dark"]
	var mat_cream: StandardMaterial3D = _shared_base_mats["cream"]

	match item_type:
		MagicItems.ItemType.POWER_SURGE:
			_build_power_surge_sculpt(mat_primary, mat_accent, mat_dark)
		MagicItems.ItemType.TITAN_SIZE:
			_build_titan_size_sculpt(mat_primary, mat_accent, mat_dark, mat_cream)
		MagicItems.ItemType.GOAL_SHIELD:
			_build_goal_shield_sculpt(mat_primary, mat_accent, mat_dark, mat_cream)
		MagicItems.ItemType.BALL_MAGNET:
			_build_ball_magnet_sculpt(mat_primary, mat_accent, mat_cream)
		MagicItems.ItemType.TURBO_BOOST:
			_build_turbo_boost_sculpt(mat_primary, mat_accent, mat_dark, mat_cream)
		MagicItems.ItemType.FROST_TRAP:
			_build_frost_trap_sculpt(mat_primary, mat_accent, mat_dark, mat_cream)
		MagicItems.ItemType.SHOCKWAVE:
			_build_shockwave_sculpt(mat_primary, mat_accent, mat_dark, mat_cream)
		_:
			_build_power_surge_sculpt(mat_primary, mat_accent, mat_dark)

	NeonArena._disable_shadows_recursive(self)


func _build_power_surge_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_dark: StandardMaterial3D) -> void:
	# Plump fiery golden clay orb with sculpted flame crown & lightning core
	var core := SphereMesh.new()
	core.radius = 0.34
	core.height = 0.68
	core.radial_segments = 20
	core.rings = 10
	var core_inst := MeshInstance3D.new()
	core_inst.mesh = core
	core_inst.material_override = mat_primary
	_item_pivot.add_child(core_inst)

	# Upper flame tip
	var tip := CapsuleMesh.new()
	tip.radius = 0.17
	tip.height = 0.50
	var tip_inst := MeshInstance3D.new()
	tip_inst.mesh = tip
	tip_inst.material_override = mat_accent
	tip_inst.position = Vector3(0.0, 0.24, 0.0)
	_item_pivot.add_child(tip_inst)

	# Three surrounding clay flame petals
	for i in range(3):
		var ang := float(i) * (TAU / 3.0)
		var petal := CapsuleMesh.new()
		petal.radius = 0.12
		petal.height = 0.36
		var p_inst := MeshInstance3D.new()
		p_inst.mesh = petal
		p_inst.material_override = mat_dark if i == 0 else mat_accent
		p_inst.position = Vector3(cos(ang) * 0.22, 0.06, sin(ang) * 0.22)
		p_inst.rotation = Vector3(sin(ang) * 0.35, 0.0, -cos(ang) * 0.35)
		_item_pivot.add_child(p_inst)

	# Orbiting golden ring
	var halo := TorusMesh.new()
	halo.inner_radius = 0.38
	halo.outer_radius = 0.45
	halo.rings = 20
	halo.ring_segments = 8
	var h_inst := MeshInstance3D.new()
	h_inst.mesh = halo
	h_inst.material_override = mat_accent
	h_inst.rotation_degrees = Vector3(68.0, 0.0, 22.0)
	_item_pivot.add_child(h_inst)


func _build_titan_size_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_dark: StandardMaterial3D, mat_cream: StandardMaterial3D) -> void:
	# Chunky faceted royal purple-blue power gem with cream clay collar & orbiting pips
	var top_cone := CylinderMesh.new()
	top_cone.top_radius = 0.04
	top_cone.bottom_radius = 0.36
	top_cone.height = 0.36
	top_cone.radial_segments = 6
	var top_inst := MeshInstance3D.new()
	top_inst.mesh = top_cone
	top_inst.material_override = mat_accent
	top_inst.position = Vector3(0.0, 0.18, 0.0)
	_item_pivot.add_child(top_inst)

	var bot_cone := CylinderMesh.new()
	bot_cone.top_radius = 0.36
	bot_cone.bottom_radius = 0.04
	bot_cone.height = 0.34
	bot_cone.radial_segments = 6
	var bot_inst := MeshInstance3D.new()
	bot_inst.mesh = bot_cone
	bot_inst.material_override = mat_primary
	bot_inst.position = Vector3(0.0, -0.17, 0.0)
	_item_pivot.add_child(bot_inst)

	var belt := TorusMesh.new()
	belt.inner_radius = 0.31
	belt.outer_radius = 0.40
	belt.rings = 18
	belt.ring_segments = 8
	var b_inst := MeshInstance3D.new()
	b_inst.mesh = belt
	b_inst.material_override = mat_cream
	_item_pivot.add_child(b_inst)

	for sx: float in [-1.0, 1.0]:
		var orb := SphereMesh.new()
		orb.radius = 0.11
		orb.height = 0.22
		var o_inst := MeshInstance3D.new()
		o_inst.mesh = orb
		o_inst.material_override = mat_dark
		o_inst.position = Vector3(sx * 0.44, 0.0, 0.0)
		_item_pivot.add_child(o_inst)


func _build_goal_shield_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_dark: StandardMaterial3D, mat_cream: StandardMaterial3D) -> void:
	# Chunky rounded 3D clay kite-shield with frosty cyan crystal emblem
	var body := BoxMesh.new()
	body.size = Vector3(0.58, 0.52, 0.18)
	var b_inst := MeshInstance3D.new()
	b_inst.mesh = body
	b_inst.material_override = mat_primary
	b_inst.position = Vector3(0.0, 0.08, 0.0)
	_item_pivot.add_child(b_inst)

	# Rounded bottom point of shield
	var tip := CylinderMesh.new()
	tip.top_radius = 0.29
	tip.bottom_radius = 0.05
	tip.height = 0.28
	tip.radial_segments = 12
	var t_inst := MeshInstance3D.new()
	t_inst.mesh = tip
	t_inst.material_override = mat_primary
	t_inst.scale = Vector3(1.0, 1.0, 0.36)
	t_inst.position = Vector3(0.0, -0.28, 0.0)
	_item_pivot.add_child(t_inst)

	# Cream clay protective rim
	var rim := TorusMesh.new()
	rim.inner_radius = 0.30
	rim.outer_radius = 0.37
	rim.rings = 18
	rim.ring_segments = 8
	var r_inst := MeshInstance3D.new()
	r_inst.mesh = rim
	r_inst.material_override = mat_cream
	r_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	r_inst.scale = Vector3(1.0, 1.0, 1.10)
	r_inst.position = Vector3(0.0, 0.02, 0.0)
	_item_pivot.add_child(r_inst)

	# Central ice crystal gem on both faces
	for sz: float in [-1.0, 1.0]:
		var gem := SphereMesh.new()
		gem.radius = 0.14
		gem.height = 0.28
		var g_inst := MeshInstance3D.new()
		g_inst.mesh = gem
		g_inst.material_override = mat_accent if sz > 0.0 else mat_dark
		g_inst.scale = Vector3(1.0, 1.25, 0.55)
		g_inst.position = Vector3(0.0, 0.05, sz * 0.10)
		_item_pivot.add_child(g_inst)


func _build_ball_magnet_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_cream: StandardMaterial3D) -> void:
	# Chunky 3D soft-clay horseshoe magnet (U-shape with cream tips!)
	var arc_segs := 7
	var u_rad := 0.24
	for i in range(arc_segs):
		var a0 := lerpf(PI, TAU, float(i) / float(arc_segs))
		var a1 := lerpf(PI, TAU, float(i + 1) / float(arc_segs))
		var am := (a0 + a1) * 0.5
		var seg := SphereMesh.new()
		seg.radius = 0.125
		seg.height = 0.25
		var s_inst := MeshInstance3D.new()
		s_inst.mesh = seg
		s_inst.material_override = mat_primary
		s_inst.position = Vector3(cos(am) * u_rad, sin(am) * u_rad - 0.06, 0.0)
		_item_pivot.add_child(s_inst)

	# Two vertical arms + cream magnetic tips
	for sx: float in [-1.0, 1.0]:
		var arm := CylinderMesh.new()
		arm.top_radius = 0.12
		arm.bottom_radius = 0.12
		arm.height = 0.28
		arm.radial_segments = 14
		var a_inst := MeshInstance3D.new()
		a_inst.mesh = arm
		a_inst.material_override = mat_primary
		a_inst.position = Vector3(sx * u_rad, 0.08, 0.0)
		_item_pivot.add_child(a_inst)

		var tip := CylinderMesh.new()
		tip.top_radius = 0.125
		tip.bottom_radius = 0.125
		tip.height = 0.14
		tip.radial_segments = 14
		var tip_inst := MeshInstance3D.new()
		tip_inst.mesh = tip
		tip_inst.material_override = mat_cream
		tip_inst.position = Vector3(sx * u_rad, 0.28, 0.0)
		_item_pivot.add_child(tip_inst)

	# Tiny floating pink energy bead between the magnet poles
	var spark := SphereMesh.new()
	spark.radius = 0.085
	spark.height = 0.17
	var sp_inst := MeshInstance3D.new()
	sp_inst.mesh = spark
	sp_inst.material_override = mat_accent
	sp_inst.position = Vector3(0.0, 0.28, 0.0)
	_item_pivot.add_child(sp_inst)


func _build_turbo_boost_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_dark: StandardMaterial3D, mat_cream: StandardMaterial3D) -> void:
	# Chunky 3D soft-clay turbo rocket jet booster angled upward with fiery-cyan exhaust
	var rocket := Node3D.new()
	rocket.rotation_degrees = Vector3(0.0, 0.0, -24.0)
	_item_pivot.add_child(rocket)

	var body := CapsuleMesh.new()
	body.radius = 0.20
	body.height = 0.68
	body.radial_segments = 18
	var b_inst := MeshInstance3D.new()
	b_inst.mesh = body
	b_inst.material_override = mat_primary
	b_inst.position = Vector3(0.0, 0.06, 0.0)
	rocket.add_child(b_inst)

	# Cream aerodynamic collar band
	var collar := TorusMesh.new()
	collar.inner_radius = 0.16
	collar.outer_radius = 0.23
	collar.rings = 18
	collar.ring_segments = 8
	var c_inst := MeshInstance3D.new()
	c_inst.mesh = collar
	c_inst.material_override = mat_cream
	c_inst.position = Vector3(0.0, 0.19, 0.0)
	rocket.add_child(c_inst)

	# Glowing porthole window
	var win := SphereMesh.new()
	win.radius = 0.09
	win.height = 0.18
	var w_inst := MeshInstance3D.new()
	w_inst.mesh = win
	w_inst.material_override = mat_accent
	w_inst.position = Vector3(0.0, 0.06, 0.16)
	rocket.add_child(w_inst)

	# Three chunky rounded tail fins
	for i in range(3):
		var ang := float(i) * (TAU / 3.0)
		var fin := CapsuleMesh.new()
		fin.radius = 0.085
		fin.height = 0.30
		var f_inst := MeshInstance3D.new()
		f_inst.mesh = fin
		f_inst.material_override = mat_dark
		f_inst.position = Vector3(cos(ang) * 0.20, -0.18, sin(ang) * 0.20)
		f_inst.rotation = Vector3(sin(ang) * 0.42, 0.0, -cos(ang) * 0.42)
		rocket.add_child(f_inst)

	# Fiery-cyan turbo exhaust flame puff
	var flame_mat: StandardMaterial3D = _shared_base_mats["flame"]
	var flame := CapsuleMesh.new()
	flame.radius = 0.13
	flame.height = 0.34
	var fl_inst := MeshInstance3D.new()
	fl_inst.mesh = flame
	fl_inst.material_override = mat_accent
	fl_inst.position = Vector3(0.0, -0.36, 0.0)
	rocket.add_child(fl_inst)

	var inner_fl := SphereMesh.new()
	inner_fl.radius = 0.09
	inner_fl.height = 0.18
	var if_inst := MeshInstance3D.new()
	if_inst.mesh = inner_fl
	if_inst.material_override = flame_mat
	if_inst.position = Vector3(0.0, -0.32, 0.0)
	rocket.add_child(if_inst)


func _build_frost_trap_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_dark: StandardMaterial3D, mat_cream: StandardMaterial3D) -> void:
	# Chunky 3D soft-clay six-pointed glacier snowflake crystal
	var core := CylinderMesh.new()
	core.top_radius = 0.20
	core.bottom_radius = 0.20
	core.height = 0.18
	core.radial_segments = 6
	var c_inst := MeshInstance3D.new()
	c_inst.mesh = core
	c_inst.material_override = mat_primary
	c_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_item_pivot.add_child(c_inst)

	# Three crossing chunky ice crystal bars forming 6 arms
	for i in range(3):
		var ang := float(i) * (PI / 3.0)
		var bar := CapsuleMesh.new()
		bar.radius = 0.075
		bar.height = 0.84
		var b_inst := MeshInstance3D.new()
		b_inst.mesh = bar
		b_inst.material_override = mat_primary if i != 1 else mat_dark
		b_inst.rotation = Vector3(0.0, 0.0, ang)
		_item_pivot.add_child(b_inst)

	# Six frosted crystal tip beads
	for i in range(6):
		var ang := float(i) * (TAU / 6.0)
		var tip := SphereMesh.new()
		tip.radius = 0.10
		tip.height = 0.20
		var t_inst := MeshInstance3D.new()
		t_inst.mesh = tip
		t_inst.material_override = mat_accent if (i % 2 == 0) else mat_cream
		t_inst.position = Vector3(cos(ang) * 0.42, sin(ang) * 0.42, 0.0)
		_item_pivot.add_child(t_inst)

	# Central frosty gem on front & back
	for sz: float in [-1.0, 1.0]:
		var gem := SphereMesh.new()
		gem.radius = 0.12
		gem.height = 0.24
		var g_inst := MeshInstance3D.new()
		g_inst.mesh = gem
		g_inst.material_override = mat_accent
		g_inst.position = Vector3(0.0, 0.0, sz * 0.08)
		_item_pivot.add_child(g_inst)


func _build_shockwave_sculpt(mat_primary: StandardMaterial3D, mat_accent: StandardMaterial3D, mat_dark: StandardMaterial3D, mat_cream: StandardMaterial3D) -> void:
	# Chunky 3D soft-clay kinetic pulse orb with twin tilted concentric shock rings
	var core := SphereMesh.new()
	core.radius = 0.25
	core.height = 0.50
	core.radial_segments = 20
	core.rings = 10
	var c_inst := MeshInstance3D.new()
	c_inst.mesh = core
	c_inst.material_override = mat_primary
	_item_pivot.add_child(c_inst)

	var ring1 := TorusMesh.new()
	ring1.inner_radius = 0.30
	ring1.outer_radius = 0.38
	ring1.rings = 22
	ring1.ring_segments = 8
	var r1_inst := MeshInstance3D.new()
	r1_inst.mesh = ring1
	r1_inst.material_override = mat_accent
	r1_inst.rotation_degrees = Vector3(58.0, 0.0, 26.0)
	_item_pivot.add_child(r1_inst)

	var ring2 := TorusMesh.new()
	ring2.inner_radius = 0.39
	ring2.outer_radius = 0.46
	ring2.rings = 22
	ring2.ring_segments = 8
	var r2_inst := MeshInstance3D.new()
	r2_inst.mesh = ring2
	r2_inst.material_override = mat_dark
	r2_inst.rotation_degrees = Vector3(-54.0, 0.0, -28.0)
	_item_pivot.add_child(r2_inst)

	# Four cream kinetic node pips around the core
	for i in range(4):
		var ang := float(i) * (TAU / 4.0)
		var pip := SphereMesh.new()
		pip.radius = 0.095
		pip.height = 0.19
		var p_inst := MeshInstance3D.new()
		p_inst.mesh = pip
		p_inst.material_override = mat_cream
		p_inst.position = Vector3(cos(ang) * 0.27, 0.0, sin(ang) * 0.27)
		_item_pivot.add_child(p_inst)


func _animate_spawn_in() -> void:
	_spawn_scale = 0.01
	scale = Vector3(0.01, 0.01, 0.01)
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	_active_tween.tween_property(self, "_spawn_scale", 1.0, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sync_3d_transform() -> void:
	position = Vector3(
		(pos2d.x - PITCH_CENTER.x) * WORLD_SCALE,
		0.0,
		(pos2d.y - PITCH_CENTER.y) * WORLD_SCALE
	)


func _process(delta: float) -> void:
	if is_collected:
		return
	_bob_time += delta
	var s := maxf(_spawn_scale, 0.01)
	scale = Vector3(s, s, s)

	var bob_y := sin(_bob_time * 3.1) * 0.14
	if _item_pivot != null:
		_item_pivot.position = Vector3(0.0, 0.84 + bob_y, 0.0)
		_item_pivot.rotation.y = _bob_time * 1.65
		_item_pivot.rotation.z = sin(_bob_time * 2.2) * 0.10

	var pulse := 0.5 + 0.5 * sin(_bob_time * 4.4)
	if _ring_mesh != null:
		var rs := 0.96 + pulse * 0.12
		_ring_mesh.scale = Vector3(rs, 0.32, rs)


func collect_and_pop() -> void:
	if is_collected:
		return
	is_collected = true
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(self, "scale", Vector3(1.55, 1.55, 1.55), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _item_pivot != null:
		_active_tween.tween_property(_item_pivot, "position:y", 1.85, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.set_parallel(false)
	_active_tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_active_tween.tween_callback(queue_free)
