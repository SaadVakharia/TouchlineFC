class_name UiTheme
extends RefCounted

## Centralized Dugout Graphite design system for Touchline FC.
## Neutral stadium-slate graphite ramp + restrained pitch-emerald accent + 4px spacing grid.

const DISPLAY_FONT_PATH: String = "res://assets/fonts/Jersey15-Regular.ttf"
const BODY_FONT_PATH: String = "res://assets/fonts/Jersey15-Regular.ttf"

static var _display_font: Font = null
static var _body_font: Font = null

# Neutral ramp (ultra-low saturation stadium-slate graphite)
static var BG_DEEP: Color = Color.html("#0E100F")
static var BG_CANVAS: Color = Color.html("#141716")
static var BG_CARD: Color = Color.html("#1A1E1C")
static var BG_RAISED: Color = Color.html("#232825")
static var BG_HOVER: Color = Color.html("#2B312E")

static var HAIRLINE: Color = Color(0.933, 0.945, 0.937, 0.08)
static var HAIRLINE_STRONG: Color = Color(0.933, 0.945, 0.937, 0.18)

# Three text roles
static var TEXT_PRIMARY: Color = Color.html("#EEF1EF")
static var TEXT_SECONDARY: Color = Color.html("#A3ACA7")
static var TEXT_MUTED: Color = Color.html("#76807B")

# Restrained chrome accent + semantics
static var ACCENT: Color = Color.html("#34B36E")
static var ACCENT_DARK: Color = Color.html("#248550")
static var DARK_INK: Color = Color.html("#0E100F")
static var POSITIVE: Color = Color.html("#4CC38A")
static var NEGATIVE: Color = Color.html("#E5484D")
static var WARNING: Color = Color.html("#D9A441")

# Turf surface
static var TURF_BG: Color = Color.html("#1F4E32")
static var TURF_LINE: Color = Color(0.933, 0.945, 0.937, 0.14)


static func get_display_font() -> Font:
	if _display_font == null:
		_display_font = ResourceLoader.load(DISPLAY_FONT_PATH) as Font
	return _display_font


static func get_body_font() -> Font:
	if _body_font == null:
		_body_font = ResourceLoader.load(BODY_FONT_PATH) as Font
	return _body_font


static func apply_display_font(label: Label, font_size: int) -> void:
	var f: Font = get_display_font()
	if f != null:
		label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", font_size)


static func get_rarity_accent(rarity: int) -> Color:
	match rarity:
		CharacterEnums.PlayerRarity.COMMON: return Color.html("#8A9490")
		CharacterEnums.PlayerRarity.RARE: return Color.html("#22D3EE")
		CharacterEnums.PlayerRarity.EPIC: return Color.html("#E845A8")
		CharacterEnums.PlayerRarity.LEGENDARY: return Color.html("#F2B738")
		_: return Color.html("#8A9490")


static func get_rarity_card_surface(rarity: int) -> Color:
	match rarity:
		CharacterEnums.PlayerRarity.COMMON: return Color.html("#1A1E1C")
		CharacterEnums.PlayerRarity.RARE: return Color.html("#132329")
		CharacterEnums.PlayerRarity.EPIC: return Color.html("#281623")
		CharacterEnums.PlayerRarity.LEGENDARY: return Color.html("#261F13")
		_: return Color.html("#1A1E1C")


static func make_panel(
	bg: Color,
	radius: int = 12,
	pad_h: int = 16,
	pad_v: int = 16,
	border: Color = Color(-1, -1, -1, -1),
	border_width: int = 1
) -> StyleBoxFlat:
	var b: Color = HAIRLINE if border.r < 0.0 else border
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = b
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_top_accent_card(
	bg: Color,
	_top_accent: Color,
	radius: int = 12,
	pad_h: int = 12,
	pad_v: int = 12,
	selected: bool = false
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ACCENT if selected else HAIRLINE
	var bw: int = 2 if selected else 1
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func style_primary_button(btn: Button, height: int = 44) -> void:
	btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, height)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_constant_override("icon_max_width", 22)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.add_theme_font_size_override("font_size", 21)
	btn.add_theme_color_override("font_color", DARK_INK)
	btn.add_theme_color_override("font_hover_color", DARK_INK)
	btn.add_theme_color_override("font_pressed_color", DARK_INK)
	btn.add_theme_color_override("font_focus_color", DARK_INK)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)

	btn.add_theme_stylebox_override("normal", make_panel(TEXT_PRIMARY, 8, 16, 8, Color.TRANSPARENT, 0))
	btn.add_theme_stylebox_override("hover", make_panel(Color.html("#DCE2DF"), 8, 16, 8, Color.TRANSPARENT, 0))
	btn.add_theme_stylebox_override("pressed", make_panel(Color.html("#C8D0CC"), 8, 16, 8, Color.TRANSPARENT, 0))
	btn.add_theme_stylebox_override("focus", make_panel(TEXT_PRIMARY, 8, 16, 8, ACCENT, 2))
	btn.add_theme_stylebox_override("disabled", make_panel(BG_RAISED, 8, 16, 8, HAIRLINE, 1))


static func style_secondary_button(btn: Button, height: int = 40) -> void:
	btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, height)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_constant_override("icon_max_width", 22)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.add_theme_font_size_override("font_size", 19)
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_focus_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)

	btn.add_theme_stylebox_override("normal", make_panel(BG_RAISED, 8, 16, 8, HAIRLINE, 1))
	btn.add_theme_stylebox_override("hover", make_panel(BG_HOVER, 8, 16, 8, HAIRLINE_STRONG, 1))
	btn.add_theme_stylebox_override("pressed", make_panel(BG_CARD, 8, 16, 8, HAIRLINE_STRONG, 1))
	btn.add_theme_stylebox_override("focus", make_panel(BG_RAISED, 8, 16, 8, ACCENT, 1))
	btn.add_theme_stylebox_override("disabled", make_panel(BG_CARD, 8, 16, 8, HAIRLINE, 1))


static func style_nav_tab(btn: Button, active: bool) -> void:
	btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, 40)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_constant_override("icon_max_width", 22)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.add_theme_font_size_override("font_size", 21)
	btn.add_theme_color_override("font_color", TEXT_PRIMARY if active else TEXT_SECONDARY)
	btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", TEXT_PRIMARY)

	var active_box := StyleBoxFlat.new()
	active_box.bg_color = BG_RAISED
	active_box.border_color = ACCENT
	active_box.border_width_bottom = 2
	active_box.corner_radius_top_left = 8
	active_box.corner_radius_top_right = 8
	active_box.content_margin_left = 16
	active_box.content_margin_right = 16
	active_box.content_margin_top = 8
	active_box.content_margin_bottom = 8

	var idle_box: StyleBoxFlat = make_panel(Color.TRANSPARENT, 8, 16, 8, Color.TRANSPARENT, 0)
	var hover_box: StyleBoxFlat = make_panel(BG_CARD, 8, 16, 8, Color.TRANSPARENT, 0)

	btn.add_theme_stylebox_override("normal", active_box if active else idle_box)
	btn.add_theme_stylebox_override("hover", active_box if active else hover_box)
	btn.add_theme_stylebox_override("pressed", active_box)
	btn.add_theme_stylebox_override("disabled", active_box)
	btn.add_theme_stylebox_override("focus", active_box if active else hover_box)


static func style_input(input: LineEdit, height: int = 40) -> void:
	input.custom_minimum_size = Vector2(input.custom_minimum_size.x, height)
	input.add_theme_font_size_override("font_size", 19)
	input.add_theme_color_override("font_color", TEXT_PRIMARY)
	input.add_theme_color_override("font_placeholder_color", TEXT_MUTED)
	input.add_theme_stylebox_override("normal", make_panel(BG_RAISED, 8, 12, 6, HAIRLINE, 1))
	input.add_theme_stylebox_override("focus", make_panel(BG_RAISED, 8, 12, 6, ACCENT, 1))


static func style_dropdown(opt: OptionButton, height: int = 40) -> void:
	opt.custom_minimum_size = Vector2(opt.custom_minimum_size.x, height)
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.add_theme_font_size_override("font_size", 19)
	opt.add_theme_color_override("font_color", TEXT_PRIMARY)
	opt.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	opt.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)
	opt.add_theme_stylebox_override("normal", make_panel(BG_RAISED, 8, 12, 6, HAIRLINE, 1))
	opt.add_theme_stylebox_override("hover", make_panel(BG_HOVER, 8, 12, 6, HAIRLINE_STRONG, 1))
	opt.add_theme_stylebox_override("pressed", make_panel(BG_CARD, 8, 12, 6, HAIRLINE_STRONG, 1))
	opt.add_theme_stylebox_override("focus", make_panel(BG_RAISED, 8, 12, 6, ACCENT, 1))


static func make_chalk_rule(color: Color = Color(-1, -1, -1, -1), thickness: int = 1) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = HAIRLINE if color.r < 0.0 else color
	cr.custom_minimum_size = Vector2(0, thickness)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


static func make_flag_icon(nation_code: String) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(26, 18)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", make_panel(BG_DEEP, 2, 1, 1, HAIRLINE_STRONG, 1))

	var tex_rect := TextureRect.new()
	tex_rect.texture = CharacterComponentLibrary.get_flag_texture(nation_code)
	tex_rect.custom_minimum_size = Vector2(24, 16)
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex_rect)
	return frame


static func enable_touch_scroll(scroll: ScrollContainer, relax_children: bool = true) -> void:
	if scroll == null or scroll.has_meta("_touch_scroll_ready"):
		return
	scroll.set_meta("_touch_scroll_ready", true)
	scroll.scroll_deadzone = 12
	scroll.follow_focus = false
	if relax_children:
		_hook_scroll_subtree(scroll)


static func _hook_scroll_subtree(root_node: Node) -> void:
	for ch in root_node.get_children():
		_apply_touch_pass(ch)
	if not root_node.has_meta("_touch_hook"):
		root_node.set_meta("_touch_hook", true)
		root_node.child_entered_tree.connect(func(child: Node) -> void:
			_apply_touch_pass.call_deferred(child)
		)


static func _apply_touch_pass(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Control:
		var ctrl: Control = node as Control
		var keep_stop: bool = (ctrl is Range) or (ctrl is SpinBox) or (ctrl is LineEdit) or (ctrl is TextEdit) or (ctrl is ScrollContainer)
		if not keep_stop and ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	if not (node is ScrollContainer):
		_hook_scroll_subtree(node)

