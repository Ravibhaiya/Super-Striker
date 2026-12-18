extends RefCounted
class_name PopUITheme

## Cartoonish 3D Soft Clay (Claymorphism) UI Theme & StyleBox factory.
## Soft warm pastel matte clay palette, puffy rounded corners, blended 3D bevel
## shading (soft top-left inner highlight + soft bottom-right inner shade), and
## gentle diffused drop shadows — zero harsh black outlines.

const INK := Color("#4A3D36")           # Warm Cocoa Clay (soft high-contrast text)
const PANEL_BG := Color("#FBF5EB")      # Creamy Alabaster / Ivory Clay
const PANEL_ALT := Color("#EEF5F9")     # Soft Powder-Sky Clay
const SURFACE_WHITE := Color("#FFFDF8") # Warm Porcelain Clay
const CLAY_SAND := Color("#EFE3D1")     # Warm Sandstone Clay (wells & tracks)
const WHITE := Color("#FFFDF9")         # Soft Warm Cream White
const CREAM := Color("#FAF3E6")         # Matte Cream Clay
const CYAN := Color("#74BEE0")          # Soft Sky-Blue Clay
const CORAL := Color("#EE8D7D")         # Warm Coral-Peach Clay
const YELLOW := Color("#F6D472")        # Soft Butter-Yellow Clay
const LIME := Color("#7BC99F")          # Soft Sage-Mint Clay
const ORANGE := Color("#F0A970")        # Warm Apricot Clay
const MUTED_TEXT := Color("#7D6D63")    # Soft Taupe-Clay Secondary Text
const SOFT_SHADOW := Color(0.28, 0.21, 0.17, 0.22)

static var _display_font: FontVariation
static var _body_font: FontVariation
static var _cached_theme: Theme


static func get_display_font() -> FontVariation:
	if _display_font == null:
		_display_font = FontVariation.new()
		_display_font.base_font = load("res://assets/fonts/LilitaOne-Regular.ttf")
		_display_font.fallbacks = [
			load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
			load("res://assets/fonts/NotoEmoji-Regular.ttf"),
		]
	return _display_font


static func get_body_font() -> FontVariation:
	if _body_font == null:
		_body_font = FontVariation.new()
		_body_font.base_font = load("res://assets/fonts/VarelaRound-Regular.ttf")
		_body_font.fallbacks = [
			load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
			load("res://assets/fonts/NotoEmoji-Regular.ttf"),
		]
	return _body_font


## Builds a puffy 3D claymorphic card/panel style with soft inner bottom-right
## clay shading, blended edges, and a gentle diffused ambient drop shadow.
static func make_card_style(
	bg_color: Color = PANEL_BG,
	_unused_border_color: Color = INK,
	bevel_depth: int = 5,
	radius: int = 24,
	shadow_offset: Vector2 = Vector2(4, 8),
	pad_x: int = 20,
	pad_y: int = 16
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	# Soft matte 3D clay inner bevel: darker warm shade on bottom-right, blended smoothly
	sb.border_color = bg_color.darkened(0.18)
	sb.border_blend = true
	sb.border_width_left = maxi(1, bevel_depth / 3)
	sb.border_width_top = maxi(1, bevel_depth / 3)
	sb.border_width_right = maxi(2, bevel_depth - 1)
	sb.border_width_bottom = maxi(3, bevel_depth + 2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	# Gentle diffused clay drop shadow (no hard black offset)
	sb.shadow_color = SOFT_SHADOW
	sb.shadow_size = 14
	sb.shadow_offset = shadow_offset
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


## Builds a softly recessed 3D clay well/tray (pressed-in top-left bevel, no drop shadow).
static func make_inset_well_style(
	bg_color: Color = CLAY_SAND,
	radius: int = 18,
	pad_x: int = 14,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = bg_color.darkened(0.16)
	sb.border_blend = true
	sb.border_width_top = 4
	sb.border_width_left = 3
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


## Builds a tactile squishy 3D clay button style.
static func make_button_style(
	bg_color: Color,
	_unused_border_color: Color = INK,
	shadow_y: float = 6.0,
	radius: int = 20,
	pad_x: int = 18,
	pad_y: int = 11,
	bevel_depth: int = 5,
	is_pressed: bool = false
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_blend = true
	if is_pressed:
		# Squished inward when pressed
		sb.border_color = bg_color.darkened(0.20)
		sb.border_width_top = maxi(3, bevel_depth)
		sb.border_width_left = maxi(2, bevel_depth - 1)
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.shadow_color = Color(0.28, 0.21, 0.17, 0.14)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(1.0, 2.0)
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		sb.content_margin_top = pad_y + 2
		sb.content_margin_bottom = maxi(4, pad_y - 2)
	else:
		# Plump puffy clay cushion
		sb.border_color = bg_color.darkened(0.18)
		sb.border_width_top = 2
		sb.border_width_left = 2
		sb.border_width_right = maxi(3, bevel_depth - 1)
		sb.border_width_bottom = maxi(4, bevel_depth + 2)
		sb.shadow_color = SOFT_SHADOW
		sb.shadow_size = int(clampf(shadow_y * 1.8, 6.0, 14.0))
		sb.shadow_offset = Vector2(2.0, shadow_y)
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		sb.content_margin_top = pad_y
		sb.content_margin_bottom = pad_y + 1
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	return sb


static func style_button(
	btn: Button,
	fill_color: Color,
	text_color: Color = INK,
	font_size: int = 20,
	is_selected: bool = false
) -> void:
	var normal_bg := fill_color
	var hover_bg := fill_color.lightened(0.07)
	var pressed_bg := fill_color.darkened(0.06)
	var bevel := 6 if is_selected else 4
	var shadow_y := 6.5 if is_selected else 4.5

	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, INK, shadow_y, 20, 18, 10, bevel, false))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, INK, shadow_y + 1.5, 20, 18, 10, bevel, false))
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, INK, 2.0, 20, 18, 10, bevel, true))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color("#E5DDD2"), INK, 2.0, 20, 18, 10, 3, true))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, INK, shadow_y, 20, 18, 10, bevel, false))
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_disabled_color", MUTED_TEXT)
	btn.add_theme_color_override("font_focus_color", text_color)
	# Soft warm clay text drop shadow instead of harsh black ink outline
	if text_color == WHITE:
		btn.add_theme_constant_override("outline_size", 0)
		btn.add_theme_constant_override("shadow_offset_x", 0)
		btn.add_theme_constant_override("shadow_offset_y", 2)
		btn.add_theme_color_override("font_shadow_color", fill_color.darkened(0.34))
	else:
		btn.add_theme_constant_override("outline_size", 0)
		btn.add_theme_constant_override("shadow_offset_x", 0)
		btn.add_theme_constant_override("shadow_offset_y", 1)
		btn.add_theme_color_override("font_shadow_color", Color(1.0, 0.99, 0.96, 0.55))


static func style_pop_label(
	lbl: Label,
	font_size: int,
	color: Color = INK,
	use_display: bool = true,
	soft_shadow: int = 0
) -> void:
	lbl.add_theme_font_override("font", get_display_font() if use_display else get_body_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 0)
	if soft_shadow > 0:
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", clampi(soft_shadow, 2, 4))
		lbl.add_theme_constant_override("shadow_outline_size", 0)
		lbl.add_theme_color_override("font_shadow_color", Color(0.28, 0.21, 0.17, 0.28))
	else:
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 0)


static func style_line_edit(
	le: LineEdit,
	accent_color: Color = CYAN,
	font_size: int = 18
) -> void:
	var normal_sb := make_inset_well_style(SURFACE_WHITE, 16, 14, 9)
	normal_sb.border_color = accent_color.lerp(CLAY_SAND, 0.45).darkened(0.14)
	normal_sb.border_width_top = 3
	normal_sb.border_width_left = 3
	normal_sb.border_width_right = 2
	normal_sb.border_width_bottom = 2

	var focus_sb := make_inset_well_style(WHITE, 16, 14, 9)
	focus_sb.border_color = accent_color.darkened(0.16)
	focus_sb.border_width_top = 4
	focus_sb.border_width_left = 4
	focus_sb.border_width_right = 3
	focus_sb.border_width_bottom = 3

	le.add_theme_stylebox_override("normal", normal_sb)
	le.add_theme_stylebox_override("focus", focus_sb)
	le.add_theme_stylebox_override("read_only", normal_sb)
	le.add_theme_font_override("font", get_display_font())
	le.add_theme_font_size_override("font_size", font_size)
	le.add_theme_color_override("font_color", INK)
	le.add_theme_color_override("font_placeholder_color", MUTED_TEXT)
	le.add_theme_color_override("caret_color", accent_color.darkened(0.32))
	le.add_theme_color_override("selection_color", Color(accent_color.r, accent_color.g, accent_color.b, 0.35))
	le.add_theme_color_override("font_selected_color", INK)


static func build_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	t.default_font = get_body_font()
	t.default_font_size = 16

	t.set_stylebox("panel", "PanelContainer", make_card_style())
	t.set_stylebox("normal", "Button", make_button_style(SURFACE_WHITE))
	t.set_stylebox("hover", "Button", make_button_style(PANEL_ALT))
	t.set_stylebox("pressed", "Button", make_button_style(PANEL_ALT.darkened(0.06), INK, 2.0, 20, 18, 10, 4, true))
	t.set_font("font", "Button", get_display_font())
	t.set_font_size("font_size", "Button", 20)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)

	# Soft inset clay track + puffy butter-yellow clay fill for ProgressBar
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = CLAY_SAND
	bar_bg.border_color = CLAY_SAND.darkened(0.14)
	bar_bg.border_blend = true
	bar_bg.border_width_top = 3
	bar_bg.border_width_left = 2
	bar_bg.border_width_right = 1
	bar_bg.border_width_bottom = 1
	bar_bg.set_corner_radius_all(10)

	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = YELLOW
	bar_fill.border_color = YELLOW.darkened(0.18)
	bar_fill.border_blend = true
	bar_fill.border_width_bottom = 3
	bar_fill.border_width_right = 2
	bar_fill.border_width_top = 1
	bar_fill.border_width_left = 1
	bar_fill.set_corner_radius_all(8)

	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)

	_cached_theme = t
	return t
