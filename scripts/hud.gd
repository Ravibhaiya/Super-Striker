extends CanvasLayer
class_name MatchHUD

## Cartoonish 3D Soft Clay (Claymorphism) Match HUD for Turn-Based Slingshot Football:
## Puffy Top Scoreboard + Match Timer, Distinct Top 6-Second Aim Countdown Pill
## (completely separate from match timer, zero bottom banner), Bouncy Goal/Kickoff
## Banner, Pause & Full-Time Clay Modals.

signal pause_requested()
signal resume_requested()
signal rematch_requested()
signal menu_requested()
signal magic_item_requested(slot_index: int)

@onready var root_margin: MarginContainer = $RootMargin
@onready var compact_util_row: HBoxContainer = $RootMargin/MainVBox/CompactUtilRow
@onready var left_spacer: Control = $RootMargin/MainVBox/TopRow/LeftSpacer
@onready var right_buttons: HBoxContainer = $RootMargin/MainVBox/TopRow/RightButtons
@onready var score_hbox: HBoxContainer = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox
@onready var team1_panel: PanelContainer = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/Team1Panel
@onready var team2_panel: PanelContainer = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/Team2Panel
@onready var timer_panel: PanelContainer = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/TimerPanel
@onready var team1_name_lbl: Label = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/Team1Panel/Team1HBox/Team1Name
@onready var team1_score_lbl: Label = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/Team1Panel/Team1HBox/Team1Score
@onready var team2_name_lbl: Label = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/Team2Panel/Team2HBox/Team2Name
@onready var team2_score_lbl: Label = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/Team2Panel/Team2HBox/Team2Score
@onready var timer_lbl: Label = $RootMargin/MainVBox/TopRow/ScoreboardCenter/ScoreHBox/TimerPanel/TimerLabel
@onready var mute_btn: Button = $RootMargin/MainVBox/TopRow/RightButtons/MuteBtn
@onready var pause_btn: Button = $RootMargin/MainVBox/TopRow/RightButtons/PauseBtn

@onready var aim_timer_panel: PanelContainer = $RootMargin/MainVBox/AimTimerRow/AimTimerPanel
@onready var aim_timer_lbl: Label = $RootMargin/MainVBox/AimTimerRow/AimTimerPanel/AimTimerHBox/AimTimerLabel
@onready var aim_timer_bar: ProgressBar = $RootMargin/MainVBox/AimTimerRow/AimTimerPanel/AimTimerHBox/AimTimerBar
@onready var rival_magic_pill: PanelContainer = $RootMargin/MainVBox/AimTimerRow/RivalMagicPill
@onready var rival_magic_icon: TextureRect = $RootMargin/MainVBox/AimTimerRow/RivalMagicPill/RivalMagicHBox/RivalMagicIcon
@onready var rival_magic_lbl: Label = $RootMargin/MainVBox/AimTimerRow/RivalMagicPill/RivalMagicHBox/RivalMagicLabel
@onready var magic_tooltip_pill: PanelContainer = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicTooltipPill
@onready var magic_tooltip_lbl: Label = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicTooltipPill/MagicTooltipLabel
@onready var active_magic_pill: PanelContainer = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/ActiveMagicPill
@onready var active_magic_icon: TextureRect = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/ActiveMagicPill/ActiveMagicHBox/ActiveMagicIcon
@onready var active_magic_lbl: Label = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/ActiveMagicPill/ActiveMagicHBox/ActiveMagicLabel
@onready var magic_bar_hbox: BoxContainer = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox
@onready var magic_slots_grid: GridContainer = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicSlotsGrid
@onready var magic_slot_0: Button = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicSlotsGrid/MagicSlot0
@onready var magic_slot_1: Button = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicSlotsGrid/MagicSlot1
@onready var magic_slot_2: Button = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicSlotsGrid/MagicSlot2
@onready var magic_slot_3: Button = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicSlotsGrid/MagicSlot3
@onready var magic_count_pill: PanelContainer = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicCountPill
@onready var magic_count_lbl: Label = $RootMargin/MainVBox/BottomMagicRow/MagicVBox/MagicBarHBox/MagicCountPill/MagicCountLabel

@onready var goal_flash: ColorRect = $GoalFlash
@onready var banner_panel: PanelContainer = $BannerCenter/BannerPanel
@onready var banner_title_lbl: Label = $BannerCenter/BannerPanel/BannerVBox/BannerTitle
@onready var banner_sub_lbl: Label = $BannerCenter/BannerPanel/BannerVBox/BannerSub
@onready var banner_score_lbl: Label = $BannerCenter/BannerPanel/BannerVBox/BannerScore

@onready var pause_overlay: ColorRect = $PauseOverlay
@onready var pause_card: PanelContainer = $PauseOverlay/PauseCenter/PauseCard
@onready var pause_title: Label = $PauseOverlay/PauseCenter/PauseCard/PauseVBox/PauseTitle
@onready var resume_btn: Button = $PauseOverlay/PauseCenter/PauseCard/PauseVBox/ResumeBtn
@onready var restart_btn: Button = $PauseOverlay/PauseCenter/PauseCard/PauseVBox/RestartBtn
@onready var quit_btn: Button = $PauseOverlay/PauseCenter/PauseCard/PauseVBox/QuitBtn

const TEX_STICKER_TROPHY: Texture2D = preload("res://assets/sprites/icon_trophy.png")
const TEX_STICKER_STAR: Texture2D = preload("res://assets/sprites/sticker_star.png")
const TEX_STICKER_CHEER: Texture2D = preload("res://assets/sprites/sticker_cheer_badge.png")
const TEX_STICKER_SWEAT: Texture2D = preload("res://assets/sprites/sticker_sweat_drop.png")
const TEX_STICKER_CRACKED_MEDAL: Texture2D = preload("res://assets/sprites/sticker_cracked_medal.png")
const TEX_STICKER_WHISTLE: Texture2D = preload("res://assets/sprites/sticker_draw_whistle.png")

enum EndOutcome { VICTORY, DEFEAT, DRAW }

@onready var end_overlay: ColorRect = $EndOverlay
@onready var end_card: PanelContainer = $EndOverlay/EndCenter/EndCard
@onready var sticker_fx_layer: Control = $EndOverlay/EndCenter/EndCard/EndVBox/StickerStage/StickerFxLayer
@onready var sticker_hero: TextureRect = $EndOverlay/EndCenter/EndCard/EndVBox/StickerStage/StickerHero
@onready var sticker_left: TextureRect = $EndOverlay/EndCenter/EndCard/EndVBox/StickerStage/StickerLeft
@onready var sticker_right: TextureRect = $EndOverlay/EndCenter/EndCard/EndVBox/StickerStage/StickerRight
@onready var sticker_mini_left: TextureRect = $EndOverlay/EndCenter/EndCard/EndVBox/StickerStage/StickerMiniLeft
@onready var sticker_mini_right: TextureRect = $EndOverlay/EndCenter/EndCard/EndVBox/StickerStage/StickerMiniRight
@onready var outcome_badge_panel: PanelContainer = $EndOverlay/EndCenter/EndCard/EndVBox/OutcomeBadgePanel
@onready var end_outcome_badge: Label = $EndOverlay/EndCenter/EndCard/EndVBox/OutcomeBadgePanel/EndOutcomeBadge
@onready var end_title: Label = $EndOverlay/EndCenter/EndCard/EndVBox/EndTitle
@onready var score_well: PanelContainer = $EndOverlay/EndCenter/EndCard/EndVBox/ScoreWell
@onready var end_score_lbl: Label = $EndOverlay/EndCenter/EndCard/EndVBox/ScoreWell/EndScore
@onready var end_stats_lbl: Label = $EndOverlay/EndCenter/EndCard/EndVBox/EndStats
@onready var rematch_btn: Button = $EndOverlay/EndCenter/EndCard/EndVBox/EndBtnRow/RematchBtn
@onready var end_menu_btn: Button = $EndOverlay/EndCenter/EndCard/EndVBox/EndBtnRow/EndMenuBtn

var _magic_slot_buttons: Array[Button] = []
var _empty_slot_style: StyleBoxFlat = null
var _cached_player_items: Array[int] = []
var _cached_player_active: int = MagicItems.ItemType.NONE
var _cached_is_aiming: bool = false
var _hovered_slot: int = -1

var _banner_tween: Tween
var _flash_tween: Tween
var _modal_tween: Tween
var _sticker_pop_tween: Tween
var _is_touch: bool = false
var _is_compact: bool = false
var _last_bar_state: int = -1
var _last_p_score: int = 0
var _last_r_score: int = 0
var _is_overtime_styled: bool = false
var _last_timer_secs: int = -1
var _last_timer_urgent: bool = false
var _last_aim_text: String = ""
var _last_aim_urgent: int = -1
var _last_player_magic_sig: String = ""
var _last_rival_magic_sig: String = ""

var _end_outcome: int = EndOutcome.VICTORY
var _end_anim_time: float = 0.0
var _sticker_intro_blend: float = 0.0
var _sticker_base_pos: Dictionary = {}
var _fx_particles: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_magic_slot_buttons = [magic_slot_0, magic_slot_1, magic_slot_2, magic_slot_3]
	_cache_sticker_layout()
	_build_sticker_fx_pool()
	_apply_clay_styles()
	_connect_signals()
	if not GameState.team_names_changed.is_connected(_refresh_team_names):
		GameState.team_names_changed.connect(_refresh_team_names)
	if not get_viewport().size_changed.is_connected(_update_responsive_layout):
		get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()
	goal_flash.visible = false
	banner_panel.visible = false
	pause_overlay.visible = false
	end_overlay.visible = false


func _exit_tree() -> void:
	for tw in [_banner_tween, _flash_tween, _modal_tween, _sticker_pop_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	if GameState.team_names_changed.is_connected(_refresh_team_names):
		GameState.team_names_changed.disconnect(_refresh_team_names)
	if get_viewport() != null and get_viewport().size_changed.is_connected(_update_responsive_layout):
		get_viewport().size_changed.disconnect(_update_responsive_layout)


func _update_responsive_layout() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_sz := vp.get_visible_rect().size
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return
	var compact := vp_sz.x < 960.0
	_is_compact = compact

	# Move utility buttons into a dedicated right-aligned top strip on portrait/narrow screens
	# so the top-left host Play menu stays clear and the scoreboard gets full centered width.
	var target_util_parent: Node = compact_util_row if compact else right_buttons
	if mute_btn.get_parent() != target_util_parent:
		mute_btn.reparent(target_util_parent, false)
	if pause_btn.get_parent() != target_util_parent:
		pause_btn.reparent(target_util_parent, false)
	compact_util_row.visible = compact
	left_spacer.visible = not compact
	right_buttons.visible = not compact

	# Safe outer margins
	var mx := 12 if compact else 18
	var my := 10
	root_margin.add_theme_constant_override("margin_left", mx)
	root_margin.add_theme_constant_override("margin_right", mx)
	root_margin.add_theme_constant_override("margin_top", my)
	root_margin.add_theme_constant_override("margin_bottom", 14 if compact else 12)

	# Scoreboard sizing so even long team names fit comfortably inside 720px portrait width
	var team1_col: Color = GameState.PLAYER_TEAM["primary"]
	var team2_col: Color = GameState.RIVAL_TEAM["primary"]
	var sb_pad_x := 12 if compact else 18
	var tm_pad_x := 14 if compact else 20
	team1_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(team1_col, PopUITheme.INK, 5, 20, Vector2(3, 6), sb_pad_x, 6 if compact else 7))
	team2_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(team2_col, PopUITheme.INK, 5, 20, Vector2(3, 6), sb_pad_x, 6 if compact else 7))
	var timer_bg := PopUITheme.YELLOW if _is_overtime_styled else PopUITheme.PANEL_BG
	timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(timer_bg, PopUITheme.INK, 5, 20, Vector2(3, 6), tm_pad_x, 6 if compact else 7))
	timer_panel.custom_minimum_size = Vector2(86.0 if compact else 106.0, 0.0)
	score_hbox.add_theme_constant_override("separation", 6 if compact else 10)

	var name_sz := 16 if compact else (24 if _is_touch else 18)
	var score_sz := 24 if compact else (32 if _is_touch else 28)
	var timer_sz := 22 if compact else (30 if _is_touch else 26)
	team1_name_lbl.add_theme_font_size_override("font_size", name_sz)
	team2_name_lbl.add_theme_font_size_override("font_size", name_sz)
	team1_score_lbl.add_theme_font_size_override("font_size", score_sz)
	team2_score_lbl.add_theme_font_size_override("font_size", score_sz)
	timer_lbl.add_theme_font_size_override("font_size", timer_sz)

	# Bottom 4-slot magic item bar: 2x2 grid in portrait/compact, 1x4 row in landscape
	magic_bar_hbox.vertical = compact
	magic_slots_grid.columns = 2 if compact else 4
	var slot_w := minf(240.0, (vp_sz.x - 56.0) * 0.5) if compact else (146.0 if _is_touch else 162.0)
	var slot_h := 68.0 if (compact and _is_touch) else (58.0 if compact else (82.0 if _is_touch else 50.0))
	for slot_btn in _magic_slot_buttons:
		slot_btn.custom_minimum_size = Vector2(maxf(120.0, slot_w), slot_h)

	# Clamp modal cards to always stay inside viewport edges
	pause_card.custom_minimum_size = Vector2(minf(360.0, vp_sz.x - 36.0), 0.0)
	end_card.custom_minimum_size = Vector2(minf(560.0, vp_sz.x - 32.0), 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and pause_overlay.visible:
		AudioManager.play_sfx("click", 0.05, -4.0)
		resume_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if pause_overlay.visible and event.is_action_pressed("pause_game"):
		AudioManager.play_sfx("click", 0.05, -4.0)
		resume_requested.emit()
		get_viewport().set_input_as_handled()


func _refresh_team_names() -> void:
	team1_name_lbl.text = GameState.get_player_team_name()
	team2_name_lbl.text = GameState.get_rival_team_name()


func _make_bar_fill(col: Color) -> StyleBoxFlat:
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = col
	bar_fill.border_color = col.darkened(0.18)
	bar_fill.border_blend = true
	bar_fill.border_width_bottom = 3
	bar_fill.border_width_right = 2
	bar_fill.border_width_top = 1
	bar_fill.border_width_left = 1
	bar_fill.set_corner_radius_all(8)
	return bar_fill


func _apply_clay_styles() -> void:
	_is_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var team1_col: Color = GameState.PLAYER_TEAM["primary"]
	var team2_col: Color = GameState.RIVAL_TEAM["primary"]
	var team1_light_text := team1_col.get_luminance() < 0.72

	root_margin.theme = PopUITheme.build_theme()

	# Puffy claymorphic scoreboard badges (Top Row)
	team1_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(team1_col, PopUITheme.INK, 5, 20, Vector2(3, 6), 18, 7))
	team2_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(team2_col, PopUITheme.INK, 5, 20, Vector2(3, 6), 18, 7))
	timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 5, 20, Vector2(3, 6), 20, 7))

	team1_name_lbl.text = GameState.get_player_team_name()
	team2_name_lbl.text = GameState.get_rival_team_name()

	var name_sz := 24 if _is_touch else 18
	var score_sz := 32 if _is_touch else 28
	PopUITheme.style_pop_label(team1_name_lbl, name_sz, PopUITheme.WHITE if team1_light_text else PopUITheme.INK, true, 2 if team1_light_text else 0)
	PopUITheme.style_pop_label(team1_score_lbl, score_sz, PopUITheme.CREAM if team1_light_text else PopUITheme.INK, true, 3)
	PopUITheme.style_pop_label(team2_name_lbl, name_sz, PopUITheme.WHITE, true, 2)
	PopUITheme.style_pop_label(team2_score_lbl, score_sz, PopUITheme.CREAM, true, 3)
	PopUITheme.style_pop_label(timer_lbl, 30 if _is_touch else 26, PopUITheme.INK, true, 0)

	# Distinct Top 6-Second Aim Countdown Pill (cleanly below scoreboard, never colliding with match timer)
	aim_timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 4, 16, Vector2(2, 4), 16, 5))
	PopUITheme.style_pop_label(aim_timer_lbl, 20 if _is_touch else 16, PopUITheme.INK, true, 0)
	if _is_touch:
		aim_timer_lbl.custom_minimum_size = Vector2(148, 0)
		aim_timer_bar.custom_minimum_size = Vector2(136, 15)
	else:
		aim_timer_lbl.custom_minimum_size = Vector2(124, 0)
		aim_timer_bar.custom_minimum_size = Vector2(116, 12)

	# Top-right squishy clay buttons + 4-slot magical item inventory bar
	for b in [mute_btn, pause_btn, resume_btn, restart_btn, quit_btn, rematch_btn, end_menu_btn]:
		b.focus_mode = Control.FOCUS_NONE
	if _is_touch:
		mute_btn.custom_minimum_size = Vector2(96, 64)
		pause_btn.custom_minimum_size = Vector2(96, 64)

	_empty_slot_style = PopUITheme.make_inset_well_style(Color(0.94, 0.89, 0.82, 0.78), 16, 10, 6)
	var slot_min := Vector2(146, 82) if _is_touch else Vector2(162, 50)
	var icon_max_w := 34 if _is_touch else 28
	for slot_btn in _magic_slot_buttons:
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.custom_minimum_size = slot_min
		slot_btn.add_theme_constant_override("icon_max_width", icon_max_w)
		slot_btn.add_theme_constant_override("h_separation", 6)
		slot_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	magic_bar_hbox.visible = false

	magic_count_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 4, 14, Vector2(2, 3), 12, 5))
	PopUITheme.style_pop_label(magic_count_lbl, 18 if _is_touch else 15, PopUITheme.INK, true, 0)

	active_magic_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.YELLOW, PopUITheme.INK, 4, 16, Vector2(2, 4), 16, 5))
	PopUITheme.style_pop_label(active_magic_lbl, 19 if _is_touch else 16, PopUITheme.INK, true, 0)
	active_magic_pill.visible = false

	magic_tooltip_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 3, 14, Vector2(2, 3), 14, 4))
	PopUITheme.style_pop_label(magic_tooltip_lbl, 15 if _is_touch else 13, PopUITheme.INK, false, 0)
	magic_tooltip_pill.visible = false

	rival_magic_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 4, 16, Vector2(2, 4), 14, 5))
	PopUITheme.style_pop_label(rival_magic_lbl, 18 if _is_touch else 15, PopUITheme.INK, true, 0)
	rival_magic_pill.visible = false

	PopUITheme.style_button(mute_btn, PopUITheme.SURFACE_WHITE, PopUITheme.INK, 20 if _is_touch else 16)
	PopUITheme.style_button(pause_btn, PopUITheme.YELLOW, PopUITheme.INK, 20 if _is_touch else 16)
	_update_mute_label()

	# Centre Clay Banner
	banner_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.YELLOW, PopUITheme.INK, 7, 28, Vector2(5, 11), 38, 20))
	PopUITheme.style_pop_label(banner_title_lbl, 52, PopUITheme.INK, true, 2)
	PopUITheme.style_pop_label(banner_sub_lbl, 22, PopUITheme.INK, true, 1)

	# Pause Overlay (warm translucent cocoa-cream scrim + puffy ivory modal)
	pause_overlay.color = Color(0.24, 0.19, 0.16, 0.44)
	pause_card.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 7, 28, Vector2(6, 12), 34, 28))
	PopUITheme.style_pop_label(pause_title, 40, PopUITheme.CYAN.darkened(0.24), true, 2)
	PopUITheme.style_button(resume_btn, PopUITheme.LIME, PopUITheme.WHITE, 24 if _is_touch else 22, true)
	PopUITheme.style_button(restart_btn, PopUITheme.YELLOW, PopUITheme.INK, 24 if _is_touch else 22)
	PopUITheme.style_button(quit_btn, PopUITheme.CORAL, PopUITheme.WHITE, 24 if _is_touch else 22)

	# Full-Time Overlay (puffy ivory clay modal with animated sticker stage)
	end_overlay.color = Color(0.24, 0.19, 0.16, 0.50)
	end_card.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 7, 28, Vector2(6, 12), 36, 26))
	outcome_badge_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.YELLOW, PopUITheme.INK, 4, 16, Vector2(2, 4), 18, 6))
	PopUITheme.style_pop_label(end_outcome_badge, 18 if _is_touch else 15, PopUITheme.INK, true, 0)
	PopUITheme.style_pop_label(end_title, 50, PopUITheme.LIME.darkened(0.24), true, 3)
	score_well.add_theme_stylebox_override("panel", PopUITheme.make_inset_well_style(PopUITheme.CLAY_SAND, 18, 22, 10))
	PopUITheme.style_pop_label(end_score_lbl, 34, PopUITheme.INK, true, 0)
	PopUITheme.style_pop_label(end_stats_lbl, 17, PopUITheme.MUTED_TEXT, false, 0)
	PopUITheme.style_button(rematch_btn, PopUITheme.LIME, PopUITheme.WHITE, 24 if _is_touch else 22, true)
	PopUITheme.style_button(end_menu_btn, PopUITheme.CYAN, PopUITheme.WHITE, 24 if _is_touch else 22)

	if _is_touch:
		for b in [resume_btn, restart_btn, quit_btn, rematch_btn, end_menu_btn]:
			b.custom_minimum_size = Vector2(210, 74)


func _connect_signals() -> void:
	mute_btn.pressed.connect(func():
		AudioManager.set_muted(not GameState.is_muted)
		_update_mute_label()
		AudioManager.play_sfx("click", 0.05, -4.0)
	)
	pause_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.05, -4.0)
		pause_requested.emit()
	)
	for i in range(_magic_slot_buttons.size()):
		var slot_idx := i
		var btn := _magic_slot_buttons[i]
		btn.pressed.connect(func():
			magic_item_requested.emit(slot_idx)
		)
		btn.mouse_entered.connect(func():
			_hovered_slot = slot_idx
			_refresh_magic_tooltip()
		)
		btn.mouse_exited.connect(func():
			if _hovered_slot == slot_idx:
				_hovered_slot = -1
				_refresh_magic_tooltip()
		)
	resume_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.05, -4.0)
		resume_requested.emit()
	)
	restart_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.05, -4.0)
		rematch_requested.emit()
	)
	quit_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.05, -4.0)
		menu_requested.emit()
	)
	rematch_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.05, -4.0)
		rematch_requested.emit()
	)
	end_menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click", 0.05, -4.0)
		menu_requested.emit()
	)


func _refresh_magic_tooltip() -> void:
	if not _cached_is_aiming:
		magic_tooltip_pill.visible = false
		return
	var tip_txt := ""
	if _hovered_slot >= 0 and _hovered_slot < _cached_player_items.size():
		tip_txt = MagicItems.get_tooltip(_cached_player_items[_hovered_slot])
	elif _cached_player_active != MagicItems.ItemType.NONE:
		tip_txt = MagicItems.get_tooltip(_cached_player_active)
	elif not _cached_player_items.is_empty():
		if _cached_player_items.size() >= MagicItems.MAX_INVENTORY_SIZE:
			tip_txt = "Inventory full (4/4) — use an item to collect more!"
		else:
			tip_txt = MagicItems.get_tooltip(_cached_player_items[0])
	magic_tooltip_lbl.text = tip_txt
	magic_tooltip_pill.visible = not tip_txt.is_empty()


func _style_empty_slot(btn: Button, slot_idx: int) -> void:
	btn.icon = null
	btn.text = ("SLOT %d" % (slot_idx + 1)) if _is_touch else ("[%d] EMPTY" % (slot_idx + 1))
	btn.tooltip_text = ""
	btn.disabled = true
	btn.modulate = Color(1.0, 1.0, 1.0, 0.72)
	btn.add_theme_stylebox_override("normal", _empty_slot_style)
	btn.add_theme_stylebox_override("disabled", _empty_slot_style)
	btn.add_theme_stylebox_override("hover", _empty_slot_style)
	btn.add_theme_stylebox_override("pressed", _empty_slot_style)
	btn.add_theme_font_override("font", PopUITheme.get_display_font())
	btn.add_theme_font_size_override("font_size", 15 if _is_touch else 13)
	btn.add_theme_color_override("font_disabled_color", PopUITheme.MUTED_TEXT)
	btn.add_theme_constant_override("outline_size", 0)
	btn.add_theme_constant_override("shadow_offset_y", 0)


func update_magic_items(player_held: Array[int], player_active: int, rival_held: Array[int], rival_active: int, is_aiming: bool) -> void:
	# 1. Player Team 4-slot tactile clay bar + active item pill + tooltip
	var p_sig := "%s|%d|%s" % [str(player_held), player_active, str(is_aiming)]
	if p_sig != _last_player_magic_sig:
		var prev_count := _cached_player_items.size()
		var prev_active := _cached_player_active
		_last_player_magic_sig = p_sig
		_cached_player_items = player_held.duplicate()
		_cached_player_active = player_active
		_cached_is_aiming = is_aiming

		var has_any := (not player_held.is_empty()) or (player_active != MagicItems.ItemType.NONE)
		magic_bar_hbox.visible = has_any

		# Active item pill above the 4-slot bar
		if player_active != MagicItems.ItemType.NONE:
			active_magic_pill.visible = true
			active_magic_icon.texture = MagicItems.get_icon_texture(player_active)
			var a_col := MagicItems.get_primary_color(player_active)
			var a_light_txt := a_col.get_luminance() < 0.68
			var a_name := MagicItems.get_short_name(player_active)
			active_magic_lbl.text = ("★ %s ARMED!" % a_name) if is_aiming else ("★ %s ACTIVE!" % a_name)
			active_magic_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(a_col.lightened(0.06), PopUITheme.INK, 4, 16, Vector2(2, 4), 16, 5))
			PopUITheme.style_pop_label(active_magic_lbl, 19 if _is_touch else 16, PopUITheme.WHITE if a_light_txt else PopUITheme.INK, true, 1 if a_light_txt else 0)
			if prev_active != player_active:
				_pop_control(active_magic_pill, 1.15)
		else:
			active_magic_pill.visible = false

		# Update the 4 inventory slot buttons
		var can_use := is_aiming and player_active == MagicItems.ItemType.NONE
		var slot_font_sz := 16 if _is_touch else 14
		for i in range(_magic_slot_buttons.size()):
			var btn := _magic_slot_buttons[i]
			if i < player_held.size():
				var itype := player_held[i]
				var item_col := MagicItems.get_primary_color(itype)
				var use_white := item_col.get_luminance() < 0.68
				var txt_col := PopUITheme.WHITE if use_white else PopUITheme.INK
				var item_name := MagicItems.get_short_name(itype)
				btn.icon = MagicItems.get_icon_texture(itype)
				btn.tooltip_text = MagicItems.get_tooltip(itype)
				btn.text = item_name if _is_touch else ("[%d] %s" % [i + 1, item_name])
				btn.disabled = not can_use
				if can_use:
					PopUITheme.style_button(btn, item_col, txt_col, slot_font_sz, true)
					btn.modulate = Color.WHITE
				else:
					PopUITheme.style_button(btn, item_col.lerp(PopUITheme.PANEL_BG, 0.35), PopUITheme.INK, slot_font_sz, false)
					btn.add_theme_stylebox_override("disabled", PopUITheme.make_button_style(item_col.lerp(PopUITheme.PANEL_BG, 0.38), PopUITheme.INK, 2.0, 18, 12, 8, 3, false))
					btn.add_theme_color_override("font_disabled_color", PopUITheme.INK)
					btn.modulate = Color(1.0, 1.0, 1.0, 0.86)
				if i >= prev_count:
					_pop_control(btn, 1.14)
			else:
				_style_empty_slot(btn, i)

		# Capacity badge (e.g. 2/4 or 4/4 FULL)
		var count := player_held.size()
		var is_full := count >= MagicItems.MAX_INVENTORY_SIZE
		magic_count_lbl.text = ("%d/%d FULL" % [count, MagicItems.MAX_INVENTORY_SIZE]) if is_full else ("%d/%d" % [count, MagicItems.MAX_INVENTORY_SIZE])
		var count_bg := PopUITheme.CORAL if is_full else PopUITheme.PANEL_BG
		var count_txt := PopUITheme.WHITE if is_full else PopUITheme.INK
		magic_count_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(count_bg, PopUITheme.INK, 4, 14, Vector2(2, 3), 12, 5))
		PopUITheme.style_pop_label(magic_count_lbl, 17 if _is_touch else 14, count_txt, true, 1 if is_full else 0)
		if is_full and prev_count < MagicItems.MAX_INVENTORY_SIZE:
			_pop_control(magic_count_pill, 1.18)

		_refresh_magic_tooltip()

	# 2. Rival Team compact top status pill (only visible when rival holds or activates an item)
	var r_sig := "%s|%d" % [str(rival_held), rival_active]
	if r_sig != _last_rival_magic_sig:
		var was_r_vis := rival_magic_pill.visible
		_last_rival_magic_sig = r_sig
		var r_type := rival_active if rival_active != MagicItems.ItemType.NONE else (rival_held[0] if not rival_held.is_empty() else MagicItems.ItemType.NONE)
		if r_type == MagicItems.ItemType.NONE:
			rival_magic_pill.visible = false
			rival_magic_pill.tooltip_text = ""
		else:
			rival_magic_pill.visible = true
			rival_magic_icon.texture = MagicItems.get_icon_texture(r_type)
			var r_col := MagicItems.get_primary_color(r_type)
			var r_name := MagicItems.get_short_name(r_type)
			rival_magic_pill.tooltip_text = MagicItems.get_tooltip(r_type)
			if rival_active != MagicItems.ItemType.NONE:
				var extra := (" (+%d)" % rival_held.size()) if not rival_held.is_empty() else ""
				rival_magic_lbl.text = "RIVAL ★ %s!%s" % [r_name, extra]
				var light_txt := r_col.get_luminance() < 0.68
				rival_magic_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(r_col, PopUITheme.INK, 4, 16, Vector2(2, 4), 14, 5))
				PopUITheme.style_pop_label(rival_magic_lbl, 18 if _is_touch else 15, PopUITheme.WHITE if light_txt else PopUITheme.INK, true, 1 if light_txt else 0)
				_pop_control(rival_magic_pill, 1.16)
			else:
				rival_magic_lbl.text = "RIVAL ITEMS: %d/%d" % [rival_held.size(), MagicItems.MAX_INVENTORY_SIZE] if rival_held.size() > 1 else ("RIVAL: %s (1/%d)" % [r_name, MagicItems.MAX_INVENTORY_SIZE])
				rival_magic_pill.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 4, 16, Vector2(2, 4), 14, 5))
				PopUITheme.style_pop_label(rival_magic_lbl, 18 if _is_touch else 15, PopUITheme.INK, true, 0)
				if not was_r_vis:
					_pop_control(rival_magic_pill, 1.10)


func _update_mute_label() -> void:
	mute_btn.text = "SFX OFF" if GameState.is_muted else "SFX ON"


func _pop_control(ctrl: Control, peak_scale: float = 1.24) -> void:
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := create_tween()
	tw.tween_property(ctrl, "scale", Vector2(peak_scale, peak_scale), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func update_scores(p_score: int, r_score: int) -> void:
	var p_changed := p_score != _last_p_score
	var r_changed := r_score != _last_r_score
	_last_p_score = p_score
	_last_r_score = r_score
	team1_score_lbl.text = str(p_score)
	team2_score_lbl.text = str(r_score)
	if p_changed:
		_pop_control(team1_panel, 1.12)
	if r_changed:
		_pop_control(team2_panel, 1.12)


func update_timer(seconds_left: float, is_overtime: bool = false) -> void:
	if is_overtime:
		if not _is_overtime_styled:
			_is_overtime_styled = true
			_last_timer_secs = -2
			timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.YELLOW, PopUITheme.INK, 5, 20, Vector2(3, 6), 20, 7))
			_pop_control(timer_panel, 1.16)
			timer_lbl.text = "GOLDEN GOAL"
			timer_lbl.add_theme_color_override("font_color", PopUITheme.CORAL.darkened(0.28))
		return
	if _is_overtime_styled:
		_is_overtime_styled = false
		_last_timer_secs = -1
		timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_BG, PopUITheme.INK, 5, 20, Vector2(3, 6), 20, 7))
	var s := maxi(0, int(ceilf(seconds_left)))
	if s != _last_timer_secs:
		_last_timer_secs = s
		var mins := s / 60
		var secs := s % 60
		timer_lbl.text = "%d:%02d" % [mins, secs]
		var is_urg := s <= 15
		if is_urg != _last_timer_urgent or s == 0:
			_last_timer_urgent = is_urg
			timer_lbl.add_theme_color_override("font_color", PopUITheme.CORAL.darkened(0.20) if is_urg else PopUITheme.INK)


func set_phase_state(is_aiming: bool, time_left: float, max_time: float) -> void:
	if is_aiming:
		var s := maxi(0, int(ceilf(time_left)))
		var urgent := (time_left <= 2.2)
		var next_txt := ("SHOT IN %ds!" % s) if urgent else ("AIM: %ds" % s)
		if next_txt != _last_aim_text:
			_last_aim_text = next_txt
			aim_timer_lbl.text = next_txt
		var urg_code := 2 if urgent else 1
		if _last_aim_urgent != urg_code:
			_last_aim_urgent = urg_code
			aim_timer_lbl.add_theme_color_override("font_color", PopUITheme.CORAL.darkened(0.24) if urgent else PopUITheme.INK)
		aim_timer_bar.value = clampf((time_left / maxf(max_time, 0.1)) * 100.0, 0.0, 100.0)
		if _last_bar_state != urg_code:
			_last_bar_state = urg_code
			aim_timer_bar.add_theme_stylebox_override("fill", _make_bar_fill(PopUITheme.CORAL if urgent else PopUITheme.YELLOW))
			var pill_bg := Color("#FFF0EC") if urgent else PopUITheme.PANEL_BG
			aim_timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(pill_bg, PopUITheme.INK, 4, 16, Vector2(2, 4), 16, 5))
			if urgent:
				_pop_control(aim_timer_panel, 1.07)
	else:
		if _last_aim_text != "IN PLAY":
			_last_aim_text = "IN PLAY"
			aim_timer_lbl.text = "IN PLAY"
		if _last_aim_urgent != 0:
			_last_aim_urgent = 0
			aim_timer_lbl.add_theme_color_override("font_color", PopUITheme.CYAN.darkened(0.28))
		if aim_timer_bar.value != 0.0:
			aim_timer_bar.value = 0.0
		if _last_bar_state != 0:
			_last_bar_state = 0
			aim_timer_bar.add_theme_stylebox_override("fill", _make_bar_fill(PopUITheme.CYAN))
			aim_timer_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.PANEL_ALT, PopUITheme.INK, 4, 16, Vector2(2, 4), 16, 5))


func show_banner(title: String, subtitle: String, bg_color: Color = PopUITheme.YELLOW, duration: float = 1.6) -> void:
	var pad_x := 26 if _is_compact else 38
	var pad_y := 14 if _is_compact else 18
	banner_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(bg_color, PopUITheme.INK, 7, 28, Vector2(5, 11), pad_x, pad_y))
	var use_white := bg_color.get_luminance() < 0.72
	var text_col := PopUITheme.WHITE if use_white else PopUITheme.INK
	PopUITheme.style_pop_label(banner_title_lbl, 40 if _is_compact else 52, text_col, true, 3 if use_white else 1)
	PopUITheme.style_pop_label(banner_sub_lbl, 19 if _is_compact else 22, text_col, true, 2 if use_white else 0)
	banner_title_lbl.text = title
	banner_sub_lbl.text = subtitle
	banner_sub_lbl.visible = not subtitle.is_empty()
	banner_score_lbl.visible = false
	banner_panel.visible = true
	banner_panel.rotation = 0.0
	banner_panel.reset_size()
	banner_panel.pivot_offset = banner_panel.size * 0.5
	banner_panel.scale = Vector2(0.58, 0.58)
	banner_panel.modulate = Color(1, 1, 1, 0)

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner_panel, "modulate", Color.WHITE, 0.16)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(banner_panel, "modulate", Color(1, 1, 1, 0), 0.24)
	_banner_tween.tween_callback(func(): banner_panel.visible = false)


func show_goal_banner(scoring_team: int, is_overtime: bool, p_score: int, r_score: int, duration: float = 1.95) -> void:
	var is_player := (scoring_team == 0)
	var team_col: Color = GameState.PLAYER_TEAM["primary"] if is_player else GameState.RIVAL_TEAM["primary"]
	var team_name: String = GameState.get_player_team_name() if is_player else GameState.get_rival_team_name()

	# Puffy 3D clay goal celebration card with warm butter-yellow bevel glow & deep soft shadow
	var card := PopUITheme.make_card_style(team_col, PopUITheme.INK, 9, 34, Vector2(6, 14), 28 if _is_compact else 48, 18 if _is_compact else 24)
	card.border_color = PopUITheme.YELLOW.lerp(team_col.darkened(0.22), 0.35)
	card.border_width_top = 4
	card.border_width_left = 4
	card.border_width_right = 7
	card.border_width_bottom = 11
	card.shadow_size = 22
	card.shadow_color = Color(0.22, 0.16, 0.12, 0.34)
	banner_panel.add_theme_stylebox_override("panel", card)

	var title_sz := 48 if _is_compact else (62 if _is_touch else 72)
	PopUITheme.style_pop_label(banner_title_lbl, title_sz, PopUITheme.CREAM, true, 4)
	banner_title_lbl.add_theme_constant_override("outline_size", 6)
	banner_title_lbl.add_theme_color_override("font_outline_color", team_col.darkened(0.42))
	banner_title_lbl.add_theme_constant_override("shadow_offset_x", 2)
	banner_title_lbl.add_theme_constant_override("shadow_offset_y", 6)
	banner_title_lbl.add_theme_color_override("font_shadow_color", Color(0.18, 0.12, 0.10, 0.42))

	PopUITheme.style_pop_label(banner_sub_lbl, 24 if not _is_touch else 26, PopUITheme.YELLOW.lightened(0.16), true, 2)
	banner_sub_lbl.add_theme_constant_override("outline_size", 3)
	banner_sub_lbl.add_theme_color_override("font_outline_color", team_col.darkened(0.40))

	PopUITheme.style_pop_label(banner_score_lbl, 28 if not _is_touch else 30, PopUITheme.WHITE, true, 2)
	banner_score_lbl.add_theme_constant_override("outline_size", 3)
	banner_score_lbl.add_theme_color_override("font_outline_color", team_col.darkened(0.38))

	banner_title_lbl.text = "★ GOAL!! ★" if is_player else "★ RIVAL GOAL! ★"
	if is_overtime:
		banner_sub_lbl.text = "%s — GOLDEN GOAL!" % team_name
	else:
		banner_sub_lbl.text = "%s SCORE!" % team_name
	banner_score_lbl.text = "%d  -  %d" % [p_score, r_score]
	banner_sub_lbl.visible = true
	banner_score_lbl.visible = true

	banner_panel.visible = true
	banner_panel.reset_size()
	banner_panel.pivot_offset = banner_panel.size * 0.5
	var tilt_sign := -1.0 if is_player else 1.0
	banner_panel.rotation = deg_to_rad(8.5 * tilt_sign)
	banner_panel.scale = Vector2(0.24, 0.24)
	banner_panel.modulate = Color(1, 1, 1, 0)

	# Warm team-tinted celebratory screen flash
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	goal_flash.visible = true
	goal_flash.color = Color(team_col.lerp(PopUITheme.YELLOW, 0.45).r, team_col.lerp(PopUITheme.YELLOW, 0.45).g, team_col.lerp(PopUITheme.YELLOW, 0.45).b, 0.30)
	_flash_tween = create_tween()
	_flash_tween.tween_property(goal_flash, "color:a", 0.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_callback(func(): goal_flash.visible = false)

	# Multi-stage clay squash-and-stretch bouncy pop-in, celebratory pulse, and pop-out
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_panel, "modulate", Color.WHITE, 0.14)
	_banner_tween.tween_property(banner_panel, "scale", Vector2(1.18, 0.88), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner_panel, "rotation", deg_to_rad(-3.2 * tilt_sign), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.set_parallel(false)

	# Clay bounce settle
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_panel, "scale", Vector2(0.95, 1.07), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_banner_tween.tween_property(banner_panel, "rotation", deg_to_rad(1.4 * tilt_sign), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_banner_tween.set_parallel(false)

	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner_panel, "rotation", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_banner_tween.set_parallel(false)

	# Joyful breathing pulse while held
	var hold := maxf(0.45, duration - 0.85)
	_banner_tween.tween_property(banner_panel, "scale", Vector2(1.045, 1.045), hold * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_banner_tween.tween_property(banner_panel, "scale", Vector2.ONE, hold * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Smooth springy pop-out
	_banner_tween.tween_property(banner_panel, "scale", Vector2(1.07, 1.07), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_panel, "scale", Vector2(0.68, 0.68), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_banner_tween.tween_property(banner_panel, "modulate", Color(1, 1, 1, 0), 0.20)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_callback(func():
		banner_panel.visible = false
		banner_panel.rotation = 0.0
	)

	# Extra celebratory pop on the scoring team's scoreboard pill
	if is_player:
		_pop_control(team1_panel, 1.24)
	else:
		_pop_control(team2_panel, 1.24)


func _animate_modal_in(overlay: ColorRect, card: PanelContainer) -> void:
	overlay.visible = true
	overlay.modulate = Color(1, 1, 1, 0)
	card.reset_size()
	var card_sz := card.size if card.size.x > 1.0 and card.size.y > 1.0 else card.get_combined_minimum_size()
	card.pivot_offset = card_sz * 0.5
	card.scale = Vector2(0.84, 0.84)
	if _modal_tween != null and _modal_tween.is_valid():
		_modal_tween.kill()
	_modal_tween = create_tween()
	_modal_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_modal_tween.set_parallel(true)
	_modal_tween.tween_property(overlay, "modulate", Color.WHITE, 0.18)
	_modal_tween.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_pause_visible(show_pause: bool) -> void:
	if show_pause:
		_animate_modal_in(pause_overlay, pause_card)
	else:
		pause_overlay.visible = false


func _cache_sticker_layout() -> void:
	for s: TextureRect in [sticker_hero, sticker_left, sticker_right, sticker_mini_left, sticker_mini_right]:
		_sticker_base_pos[s] = s.position
		s.pivot_offset = s.size * 0.5


func _build_sticker_fx_pool() -> void:
	_fx_particles.clear()
	for child in sticker_fx_layer.get_children():
		child.queue_free()
	var specs: Array[Array] = [
		[Vector2(54.0, 26.0), Vector2(12.0, 12.0), 0.0],
		[Vector2(118.0, 14.0), Vector2(14.0, 8.0), 0.9],
		[Vector2(158.0, 22.0), Vector2(10.0, 10.0), 1.7],
		[Vector2(282.0, 18.0), Vector2(14.0, 8.0), 2.3],
		[Vector2(326.0, 16.0), Vector2(11.0, 11.0), 3.1],
		[Vector2(378.0, 74.0), Vector2(12.0, 8.0), 3.8],
		[Vector2(44.0, 84.0), Vector2(11.0, 11.0), 4.5],
		[Vector2(144.0, 104.0), Vector2(13.0, 8.0), 5.2],
		[Vector2(292.0, 102.0), Vector2(10.0, 10.0), 0.4],
		[Vector2(220.0, 8.0), Vector2(12.0, 12.0), 2.7],
	]
	for i in range(specs.size()):
		var spec: Array = specs[i]
		var pos: Vector2 = spec[0]
		var sz: Vector2 = spec[1]
		var phase: float = spec[2]
		var pill := Panel.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.position = pos
		pill.size = sz
		pill.pivot_offset = sz * 0.5
		sticker_fx_layer.add_child(pill)
		_fx_particles.append({
			"node": pill,
			"base_pos": pos,
			"size": sz,
			"phase": phase,
			"speed": 2.4 + float(i % 4) * 0.45,
			"amp": 6.0 + float(i % 3) * 3.0,
		})


func _configure_fx_particles(outcome: int) -> void:
	var palette: Array[Color] = []
	if outcome == EndOutcome.VICTORY:
		palette = [PopUITheme.YELLOW, PopUITheme.LIME, PopUITheme.CYAN, PopUITheme.CORAL, PopUITheme.ORANGE]
	elif outcome == EndOutcome.DEFEAT:
		palette = [PopUITheme.CYAN.lerp(Color("#9AB6CC"), 0.45), PopUITheme.CORAL.lightened(0.15), Color("#B8C8D8")]
	else:
		palette = [PopUITheme.CYAN, PopUITheme.YELLOW, PopUITheme.LIME.lightened(0.10)]

	for i in range(_fx_particles.size()):
		var entry: Dictionary = _fx_particles[i]
		var pill: Panel = entry["node"]
		var sz: Vector2 = entry["size"]
		var col: Color = palette[i % palette.size()]
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_color = col.darkened(0.16)
		sb.border_blend = true
		sb.border_width_bottom = 2
		sb.border_width_right = 1
		sb.set_corner_radius_all(int(minf(sz.x, sz.y) * 0.5))
		sb.anti_aliasing = true
		pill.add_theme_stylebox_override("panel", sb)
		pill.visible = (outcome == EndOutcome.VICTORY) or (i < 6)


func _start_sticker_pop_in() -> void:
	_end_anim_time = 0.0
	_sticker_intro_blend = 0.0
	if _sticker_pop_tween != null and _sticker_pop_tween.is_valid():
		_sticker_pop_tween.kill()
	for s: TextureRect in [sticker_hero, sticker_left, sticker_right, sticker_mini_left, sticker_mini_right]:
		s.pivot_offset = s.size * 0.5
		s.scale = Vector2(0.01, 0.01)
		s.rotation = 0.0
		var base_pos: Vector2 = _sticker_base_pos.get(s, s.position)
		s.position = base_pos
	_sticker_pop_tween = create_tween()
	_sticker_pop_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_sticker_pop_tween.set_parallel(true)
	_sticker_pop_tween.tween_property(sticker_hero, "scale", Vector2.ONE, 0.36).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sticker_pop_tween.tween_property(sticker_left, "scale", Vector2.ONE, 0.34).set_delay(0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sticker_pop_tween.tween_property(sticker_right, "scale", Vector2.ONE, 0.34).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sticker_pop_tween.tween_property(sticker_mini_left, "scale", Vector2.ONE, 0.30).set_delay(0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sticker_pop_tween.tween_property(sticker_mini_right, "scale", Vector2.ONE, 0.30).set_delay(0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sticker_pop_tween.tween_property(self, "_sticker_intro_blend", 1.0, 0.32).set_delay(0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not end_overlay.visible:
		return
	_end_anim_time += delta
	var t := _end_anim_time
	var blend := _sticker_intro_blend
	if blend <= 0.001:
		return

	var hero_base: Vector2 = _sticker_base_pos.get(sticker_hero, sticker_hero.position)
	var left_base: Vector2 = _sticker_base_pos.get(sticker_left, sticker_left.position)
	var right_base: Vector2 = _sticker_base_pos.get(sticker_right, sticker_right.position)
	var mini_l_base: Vector2 = _sticker_base_pos.get(sticker_mini_left, sticker_mini_left.position)
	var mini_r_base: Vector2 = _sticker_base_pos.get(sticker_mini_right, sticker_mini_right.position)

	if _end_outcome == EndOutcome.VICTORY:
		# Energetic clay trophy hop + squash-and-stretch + celebratory tilt
		var hop := absf(sin(t * 4.2))
		var squash := (1.0 - hop) * 0.11 * blend
		sticker_hero.position = hero_base + Vector2(0.0, -hop * 12.0 * blend)
		sticker_hero.scale = Vector2(1.0 + squash, 1.0 - squash * 0.85)
		sticker_hero.rotation = sin(t * 2.1) * 0.09 * blend

		# Party popper joyful rock + pop pulse
		var pop_wave := maxf(0.0, sin(t * 4.8))
		sticker_left.position = left_base + Vector2(-pop_wave * 4.0 * blend, -pop_wave * 7.0 * blend)
		sticker_left.scale = Vector2.ONE * (1.0 + pop_wave * 0.12 * blend)
		sticker_left.rotation = (-0.12 + sin(t * 4.8) * 0.14) * blend

		# Smiling star upbeat bounce + wiggle
		var star_hop := absf(sin(t * 4.2 + 1.1))
		sticker_right.position = right_base + Vector2(0.0, -star_hop * 9.0 * blend)
		sticker_right.scale = Vector2(1.0 + (1.0 - star_hop) * 0.07 * blend, 1.0 - (1.0 - star_hop) * 0.06 * blend)
		sticker_right.rotation = sin(t * 3.6 + 0.5) * 0.15 * blend

		# Twinkling mini stars
		var tw_l := 0.82 + 0.26 * (0.5 + 0.5 * sin(t * 5.2))
		sticker_mini_left.position = mini_l_base + Vector2(0.0, sin(t * 3.4) * 5.0 * blend)
		sticker_mini_left.scale = Vector2.ONE * lerpf(1.0, tw_l, blend)
		sticker_mini_left.rotation = sin(t * 2.8) * 0.24 * blend

		var tw_r := 0.82 + 0.26 * (0.5 + 0.5 * sin(t * 5.2 + PI))
		sticker_mini_right.position = mini_r_base + Vector2(0.0, sin(t * 3.4 + 1.8) * 5.0 * blend)
		sticker_mini_right.scale = Vector2.ONE * lerpf(1.0, tw_r, blend)
		sticker_mini_right.rotation = -sin(t * 2.8 + 0.7) * 0.24 * blend

	elif _end_outcome == EndOutcome.DEFEAT:
		# Comical deflated cracked medal wobble + gentle sigh squash
		var sigh := 0.5 + 0.5 * sin(t * 2.3)
		sticker_hero.position = hero_base + Vector2(0.0, sigh * 5.0 * blend)
		sticker_hero.scale = Vector2(1.0 + sigh * 0.06 * blend, 1.0 - sigh * 0.06 * blend)
		sticker_hero.rotation = sin(t * 2.8) * 0.11 * blend

		# Nervous wobbling & bobbing sweat-drop stickers
		var quiver_l := sin(t * 14.0) * 1.6 * blend
		var drip_l := fmod(t * 0.85, 1.0)
		sticker_left.position = left_base + Vector2(quiver_l, drip_l * 7.0 * blend)
		sticker_left.scale = Vector2(1.0 - drip_l * 0.05 * blend, 1.0 + drip_l * 0.06 * blend)
		sticker_left.rotation = (-0.08 + sin(t * 6.0) * 0.10) * blend

		var quiver_r := sin(t * 13.5 + 1.2) * 1.6 * blend
		var drip_r := fmod(t * 0.85 + 0.5, 1.0)
		sticker_right.position = right_base + Vector2(quiver_r, drip_r * 7.0 * blend)
		sticker_right.scale = Vector2(1.0 - drip_r * 0.05 * blend, 1.0 + drip_r * 0.06 * blend)
		sticker_right.rotation = (0.08 + sin(t * 6.0 + 1.0) * 0.10) * blend

		# Small subtle sweat droplet on upper left
		sticker_mini_left.position = mini_l_base + Vector2(0.0, sin(t * 3.0) * 4.0 * blend)
		sticker_mini_left.rotation = (-0.14 + sin(t * 4.0) * 0.08) * blend
		sticker_mini_left.scale = Vector2.ONE * (0.92 + 0.08 * sin(t * 3.5))

	else:
		# Balanced lively referee whistle rock + twin bobbing stars for Draw
		var bounce := absf(sin(t * 3.6))
		sticker_hero.position = hero_base + Vector2(0.0, -bounce * 7.0 * blend)
		sticker_hero.scale = Vector2(1.0 + (1.0 - bounce) * 0.06 * blend, 1.0 - (1.0 - bounce) * 0.05 * blend)
		sticker_hero.rotation = sin(t * 4.2) * 0.13 * blend

		sticker_left.position = left_base + Vector2(0.0, sin(t * 3.0) * 6.0 * blend)
		sticker_left.scale = Vector2.ONE * (1.0 + 0.05 * sin(t * 3.0) * blend)
		sticker_left.rotation = sin(t * 2.4) * 0.10 * blend

		sticker_right.position = right_base + Vector2(0.0, sin(t * 3.0 + PI) * 6.0 * blend)
		sticker_right.scale = Vector2.ONE * (1.0 + 0.05 * sin(t * 3.0 + PI) * blend)
		sticker_right.rotation = -sin(t * 2.4) * 0.10 * blend

	# Animate background clay confetti / sparkle / droplet pills
	for i in range(_fx_particles.size()):
		var entry: Dictionary = _fx_particles[i]
		var pill: Panel = entry["node"]
		if not pill.visible:
			continue
		var base_p: Vector2 = entry["base_pos"]
		var phase: float = entry["phase"]
		var spd: float = entry["speed"]
		var amp: float = entry["amp"]
		if _end_outcome == EndOutcome.VICTORY:
			pill.position = base_p + Vector2(sin(t * spd * 0.7 + phase) * amp * 0.8, cos(t * spd + phase) * amp)
			pill.rotation = t * (1.6 if i % 2 == 0 else -1.6) + phase
			var pulse := 0.75 + 0.35 * (0.5 + 0.5 * sin(t * 4.5 + phase))
			pill.scale = Vector2.ONE * pulse
			pill.modulate.a = 0.88 * blend
		elif _end_outcome == EndOutcome.DEFEAT:
			var fall := fmod(t * 0.45 + phase * 0.15, 1.0)
			pill.position = base_p + Vector2(sin(t * 1.8 + phase) * 3.0, fall * 16.0)
			pill.rotation = 0.0
			pill.scale = Vector2(0.85, 1.15)
			pill.modulate.a = sin(fall * PI) * 0.65 * blend
		else:
			pill.position = base_p + Vector2(sin(t * 2.0 + phase) * 5.0, cos(t * 2.2 + phase) * 5.0)
			pill.rotation = sin(t * 2.0 + phase) * 0.5
			pill.scale = Vector2.ONE * (0.85 + 0.20 * sin(t * 3.2 + phase))
			pill.modulate.a = 0.75 * blend


func show_full_time(p_score: int, r_score: int, was_overtime: bool = false) -> void:
	if p_score > r_score:
		_end_outcome = EndOutcome.VICTORY
	elif p_score < r_score:
		_end_outcome = EndOutcome.DEFEAT
	else:
		_end_outcome = EndOutcome.DRAW

	if _end_outcome == EndOutcome.VICTORY:
		# Celebratory warm ivory-butter clay card with sage-mint & gold accents
		var v_card := PopUITheme.make_card_style(Color("#FFFBF0"), PopUITheme.INK, 8, 30, Vector2(6, 12), 36, 26)
		v_card.border_color = PopUITheme.LIME.lerp(PopUITheme.YELLOW, 0.45).darkened(0.14)
		end_card.add_theme_stylebox_override("panel", v_card)
		outcome_badge_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.YELLOW, PopUITheme.INK, 4, 16, Vector2(2, 4), 18, 6))
		PopUITheme.style_pop_label(end_outcome_badge, 18 if _is_touch else 15, PopUITheme.INK, true, 0)
		end_outcome_badge.text = "★ GOLDEN GOAL CHAMPIONS ★" if was_overtime else "★ MATCH CHAMPIONS ★"

		end_title.text = "VICTORY!"
		PopUITheme.style_pop_label(end_title, 54 if not _is_touch else 50, Color("#3B9E68"), true, 3)
		score_well.add_theme_stylebox_override("panel", PopUITheme.make_inset_well_style(Color("#ECF7EF"), 18, 22, 10))
		PopUITheme.style_button(rematch_btn, PopUITheme.LIME, PopUITheme.WHITE, 24 if _is_touch else 22, true)
		PopUITheme.style_button(end_menu_btn, PopUITheme.CYAN, PopUITheme.WHITE, 24 if _is_touch else 22)

		sticker_hero.texture = TEX_STICKER_TROPHY
		sticker_left.texture = TEX_STICKER_CHEER
		sticker_left.flip_h = false
		sticker_right.texture = TEX_STICKER_STAR
		sticker_right.flip_h = false
		sticker_mini_left.texture = TEX_STICKER_STAR
		sticker_mini_left.visible = true
		sticker_mini_right.texture = TEX_STICKER_STAR
		sticker_mini_right.visible = true

	elif _end_outcome == EndOutcome.DEFEAT:
		# Distinct cool porcelain-slate & warm coral clay accent
		var d_card := PopUITheme.make_card_style(Color("#F6F3F6"), PopUITheme.INK, 8, 30, Vector2(6, 12), 36, 26)
		d_card.border_color = PopUITheme.CORAL.darkened(0.12)
		end_card.add_theme_stylebox_override("panel", d_card)
		outcome_badge_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.CORAL, PopUITheme.INK, 4, 16, Vector2(2, 4), 18, 6))
		PopUITheme.style_pop_label(end_outcome_badge, 18 if _is_touch else 15, PopUITheme.WHITE, true, 1)
		end_outcome_badge.text = "SO CLOSE IN GOLDEN GOAL!" if was_overtime else "HARD LUCK — READY FOR A REMATCH?"

		end_title.text = "DEFEAT!"
		PopUITheme.style_pop_label(end_title, 54 if not _is_touch else 50, Color("#D45A4D"), true, 3)
		score_well.add_theme_stylebox_override("panel", PopUITheme.make_inset_well_style(Color("#EAEBF2"), 18, 22, 10))
		PopUITheme.style_button(rematch_btn, PopUITheme.YELLOW, PopUITheme.INK, 24 if _is_touch else 22, true)
		PopUITheme.style_button(end_menu_btn, PopUITheme.CYAN, PopUITheme.WHITE, 24 if _is_touch else 22)

		sticker_hero.texture = TEX_STICKER_CRACKED_MEDAL
		sticker_left.texture = TEX_STICKER_SWEAT
		sticker_left.flip_h = false
		sticker_right.texture = TEX_STICKER_SWEAT
		sticker_right.flip_h = true
		sticker_mini_left.texture = TEX_STICKER_SWEAT
		sticker_mini_left.visible = true
		sticker_mini_right.visible = false

	else:
		# Balanced sky-blue & butter-yellow clay accent for Draw
		var t_card := PopUITheme.make_card_style(Color("#F3F9FC"), PopUITheme.INK, 8, 30, Vector2(6, 12), 36, 26)
		t_card.border_color = PopUITheme.CYAN.darkened(0.14)
		end_card.add_theme_stylebox_override("panel", t_card)
		outcome_badge_panel.add_theme_stylebox_override("panel", PopUITheme.make_card_style(PopUITheme.CYAN, PopUITheme.INK, 4, 16, Vector2(2, 4), 18, 6))
		PopUITheme.style_pop_label(end_outcome_badge, 18 if _is_touch else 15, PopUITheme.WHITE, true, 1)
		end_outcome_badge.text = "ALL SQUARE — NECK AND NECK!"

		end_title.text = "DRAW!"
		PopUITheme.style_pop_label(end_title, 54 if not _is_touch else 50, Color("#3B8EB8"), true, 3)
		score_well.add_theme_stylebox_override("panel", PopUITheme.make_inset_well_style(Color("#E6F1F8"), 18, 22, 10))
		PopUITheme.style_button(rematch_btn, PopUITheme.LIME, PopUITheme.WHITE, 24 if _is_touch else 22, true)
		PopUITheme.style_button(end_menu_btn, PopUITheme.CYAN, PopUITheme.WHITE, 24 if _is_touch else 22)

		sticker_hero.texture = TEX_STICKER_WHISTLE
		sticker_left.texture = TEX_STICKER_STAR
		sticker_left.flip_h = false
		sticker_right.texture = TEX_STICKER_STAR
		sticker_right.flip_h = false
		sticker_mini_left.visible = false
		sticker_mini_right.visible = false

	var score_line := "%s  %d - %d  %s" % [GameState.get_player_team_name(), p_score, r_score, GameState.get_rival_team_name()]
	end_score_lbl.text = score_line
	var score_sz := 34 if score_line.length() <= 26 else (28 if score_line.length() <= 33 else 24)
	end_score_lbl.add_theme_font_size_override("font_size", score_sz)
	end_stats_lbl.text = "Team Goals: %d   |   Big Hits: %d" % [
		GameState.player_goals,
		GameState.player_tackles,
	]

	_configure_fx_particles(_end_outcome)
	_animate_modal_in(end_overlay, end_card)
	_start_sticker_pop_in()

