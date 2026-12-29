class_name CardView
extends PanelContainer

## Iconic 16-bit football trading card UI with rarity-tiered foil sheen shader,
## clean nameplate band, and centered 2-column attribute sheet.

signal clicked(card: CardView)
signal revealed(card: CardView)

const SHINE_SHADER_PATH: String = "res://assets/shaders/card_shine.gdshader"
static var _cached_shine_shader: Shader = null

var character: CharacterData = null
var is_revealed: bool = true

var _reduce_motion: bool = false
var reduce_motion: bool:
	get: return _reduce_motion
	set(value):
		_reduce_motion = value
		if _shine_overlay != null:
			_shine_overlay.visible = is_revealed and not _reduce_motion

var _front_style: StyleBoxFlat
var _selected_style: StyleBoxFlat
var _back_style: StyleBoxFlat
var _front_root: Control
var _back_root: Control
var _shine_overlay: ColorRect = null
var _active_tween: Tween = null
var _is_animating: bool = false


func setup(
	p_character: CharacterData,
	renderer_scene: PackedScene,
	start_face_down: bool = false,
	status_badge_text: String = "",
	status_badge_color: Color = Color(-1, -1, -1, -1)
) -> void:
	character = p_character
	is_revealed = not start_face_down

	custom_minimum_size = Vector2(236, 324)
	pivot_offset = custom_minimum_size * 0.5
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var rarity_accent: Color = UiTheme.get_rarity_accent(character.rarity)
	var rarity_bg: Color = UiTheme.get_rarity_card_surface(character.rarity)

	_front_style = UiTheme.make_top_accent_card(rarity_bg, rarity_accent, 12, 0, 0, false)
	_selected_style = UiTheme.make_top_accent_card(rarity_bg, rarity_accent, 12, 0, 0, true)
	_back_style = UiTheme.make_panel(UiTheme.BG_DEEP, 12, 16, 16, rarity_accent, 1)

	_build_front(character, renderer_scene, rarity_accent, status_badge_text, status_badge_color)
	_build_back(character.rarity, rarity_accent)
	_build_rarity_shine(character)
	_apply_face_state()


func _build_rarity_shine(c: CharacterData) -> void:
	if c.rarity == CharacterEnums.PlayerRarity.COMMON:
		return
	if _cached_shine_shader == null:
		_cached_shine_shader = ResourceLoader.load(SHINE_SHADER_PATH) as Shader
	if _cached_shine_shader == null:
		return

	var col: Color = Color.WHITE
	var intensity: float = 0.0
	var spd: float = 0.15
	var bw: float = 0.12
	var double_band: bool = false
	match c.rarity:
		CharacterEnums.PlayerRarity.RARE:
			col = Color.html("#38BDF8"); intensity = 0.06; spd = 0.14; bw = 0.13; double_band = false
		CharacterEnums.PlayerRarity.EPIC:
			col = Color.html("#F472B6"); intensity = 0.11; spd = 0.18; bw = 0.14; double_band = true
		CharacterEnums.PlayerRarity.LEGENDARY:
			col = Color.html("#FDE047"); intensity = 0.16; spd = 0.22; bw = 0.16; double_band = true

	var mat := ShaderMaterial.new()
	mat.shader = _cached_shine_shader
	mat.set_shader_parameter("shine_color", col)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("speed", spd)
	mat.set_shader_parameter("band_width", bw)
	mat.set_shader_parameter("double_band", double_band)
	mat.set_shader_parameter("phase_offset", float(absi(c.seed_val % 100)) * 0.01)

	_shine_overlay = ColorRect.new()
	_shine_overlay.material = mat
	_shine_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shine_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_shine_overlay)


func _build_front(c: CharacterData, renderer_scene: PackedScene, rarity_accent: Color, badge_text: String, badge_color: Color) -> void:
	var front_margin := MarginContainer.new()
	front_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front_margin.add_theme_constant_override("margin_left", 12)
	front_margin.add_theme_constant_override("margin_right", 12)
	front_margin.add_theme_constant_override("margin_top", 10)
	front_margin.add_theme_constant_override("margin_bottom", 10)
	_front_root = front_margin
	add_child(front_margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 6)
	front_margin.add_child(vbox)

	var rarity_strip := ColorRect.new()
	rarity_strip.color = rarity_accent
	rarity_strip.custom_minimum_size = Vector2(0, 3)
	rarity_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rarity_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(rarity_strip)

	if not badge_text.is_empty():
		var badge := Label.new()
		badge.text = badge_text
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_font_size_override("font_size", 15)
		badge.add_theme_color_override("font_color", UiTheme.POSITIVE if badge_color.r < 0.0 else badge_color)
		vbox.add_child(badge)

	var hero_row := HBoxContainer.new()
	hero_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row.add_theme_constant_override("separation", 4)
	vbox.add_child(hero_row)

	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(56, 0)
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_theme_constant_override("separation", 3)
	hero_row.add_child(rail)

	var ovr_lbl := Label.new()
	ovr_lbl.text = str(c.overall)
	ovr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_display_font(ovr_lbl, 40)
	ovr_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	rail.add_child(ovr_lbl)

	var pos_lbl := Label.new()
	pos_lbl.text = CharacterEnums.position_to_str(c.position)
	pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pos_lbl.add_theme_font_size_override("font_size", 17)
	pos_lbl.add_theme_color_override("font_color", rarity_accent.lightened(0.22))
	rail.add_child(pos_lbl)

	var rail_rule := ColorRect.new()
	rail_rule.color = UiTheme.HAIRLINE_STRONG
	rail_rule.custom_minimum_size = Vector2(28, 1)
	rail_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rail_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_child(rail_rule)

	var flag_center := CenterContainer.new()
	flag_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag_center.add_child(UiTheme.make_flag_icon(c.nationality_code))
	rail.add_child(flag_center)

	var nation_lbl := Label.new()
	nation_lbl.text = c.nationality_code
	nation_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nation_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nation_lbl.add_theme_font_size_override("font_size", 15)
	nation_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	rail.add_child(nation_lbl)

	var lv_lbl := Label.new()
	lv_lbl.text = "%dy · Lv.%d" % [c.age, c.level]
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_lbl.add_theme_font_size_override("font_size", 14)
	lv_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	rail.add_child(lv_lbl)

	var sprite_center := CenterContainer.new()
	sprite_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row.add_child(sprite_center)

	var vp_container := SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(140, 140)
	vp_container.stretch = false
	vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite_center.add_child(vp_container)

	var vp := SubViewport.new()
	vp.size = Vector2i(140, 140)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	vp_container.add_child(vp)

	var renderer := renderer_scene.instantiate() as CharacterRenderer
	renderer.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	renderer.position = Vector2(70, 132)
	renderer.scale = Vector2(3.0, 3.0)
	renderer.enable_idle_animation = true
	vp.add_child(renderer)
	renderer.apply_character(c)

	var role_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(c.role_style)
	var nameplate := PanelContainer.new()
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nameplate.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.063, 0.059, 0.62), 6, 8, 6, UiTheme.HAIRLINE, 1))
	vbox.add_child(nameplate)

	var name_vbox := VBoxContainer.new()
	name_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_vbox.add_theme_constant_override("separation", 3)
	nameplate.add_child(name_vbox)

	var name_lbl := Label.new()
	name_lbl.text = c.display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_display_font(name_lbl, 20)
	name_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	name_vbox.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "%s · %s" % [role_info.name, role_info.short_code]
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.clip_text = true
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color.html(role_info.accent_hex))
	name_vbox.add_child(sub_lbl)

	var stats: Array[Dictionary] = c.get_display_stats()
	var stats_center := CenterContainer.new()
	stats_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(stats_center)

	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.add_theme_constant_override("separation", 28)
	stats_center.add_child(stats_row)

	var left_col := VBoxContainer.new()
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_theme_constant_override("separation", 3)
	stats_row.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_theme_constant_override("separation", 3)
	stats_row.add_child(right_col)

	for i in range(mini(3, stats.size())):
		_add_stat_pair(left_col, str(stats[i]["label"]), int(stats[i]["value"]))
	for i in range(3, mini(6, stats.size())):
		_add_stat_pair(right_col, str(stats[i]["label"]), int(stats[i]["value"]))


static func _add_stat_pair(col: VBoxContainer, label_text: String, value: int) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)

	var val_lbl := Label.new()
	val_lbl.text = str(value)
	val_lbl.custom_minimum_size = Vector2(24, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_lbl.add_theme_font_size_override("font_size", 17)
	val_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if value >= 85 else UiTheme.TEXT_SECONDARY)
	row.add_child(val_lbl)

	var key_lbl := Label.new()
	key_lbl.text = label_text
	key_lbl.custom_minimum_size = Vector2(32, 0)
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_lbl.add_theme_font_size_override("font_size", 16)
	key_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	row.add_child(key_lbl)


func _build_back(rarity: int, rarity_accent: Color) -> void:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root = center
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	center.add_child(vbox)

	var bar := ColorRect.new()
	bar.color = rarity_accent
	bar.custom_minimum_size = Vector2(40, 3)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bar)

	var hint := Label.new()
	hint.text = CharacterEnums.rarity_to_str(rarity)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_display_font(hint, 26)
	hint.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	vbox.add_child(hint)

	var tap := Label.new()
	tap.text = "Tap to reveal"
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tap.add_theme_font_size_override("font_size", 16)
	tap.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	vbox.add_child(tap)


func set_selected(is_sel: bool) -> void:
	if not is_revealed:
		return
	add_theme_stylebox_override("panel", _selected_style if is_sel else _front_style)


func reveal_animated(p_reduce_motion: bool = false) -> void:
	if is_revealed or _is_animating:
		return
	_is_animating = true
	pivot_offset = size * 0.5
	if _active_tween != null:
		_active_tween.kill()

	var rarity: int = character.rarity if character != null else CharacterEnums.PlayerRarity.COMMON
	var anticipation: float = 0.0
	if not p_reduce_motion:
		if rarity == CharacterEnums.PlayerRarity.LEGENDARY:
			anticipation = 0.11
		elif rarity == CharacterEnums.PlayerRarity.EPIC:
			anticipation = 0.06

	_active_tween = create_tween()
	_active_tween.set_ignore_time_scale(true)

	if anticipation > 0.0:
		_active_tween.tween_property(self, "scale", Vector2(0.93, 1.05), anticipation).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	_active_tween.tween_property(self, "scale:x", 0.02, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_active_tween.tween_callback(func() -> void:
		is_revealed = true
		_apply_face_state()
		if not p_reduce_motion and character != null and character.rarity >= CharacterEnums.PlayerRarity.RARE:
			_play_rarity_gleam(UiTheme.get_rarity_accent(character.rarity))
		revealed.emit(self)
	)

	if p_reduce_motion:
		_active_tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		var pop_x: float = 1.10 if rarity >= CharacterEnums.PlayerRarity.LEGENDARY else (1.07 if rarity >= CharacterEnums.PlayerRarity.EPIC else 1.04)
		var pop_y: float = 0.93 if rarity >= CharacterEnums.PlayerRarity.LEGENDARY else 0.96
		_active_tween.tween_property(self, "scale", Vector2(pop_x, pop_y), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_active_tween.tween_callback(func() -> void:
		scale = Vector2.ONE
		_is_animating = false
	)


func _play_rarity_gleam(accent: Color) -> void:
	var gleam := _front_style.duplicate() as StyleBoxFlat
	gleam.border_color = accent
	gleam.border_width_top = 2
	gleam.border_width_bottom = 2
	gleam.border_width_left = 2
	gleam.border_width_right = 2
	add_theme_stylebox_override("panel", gleam)

	var t := create_tween()
	t.tween_property(gleam, "border_color", UiTheme.HAIRLINE, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		if is_instance_valid(self):
			add_theme_stylebox_override("panel", _front_style)
	)


func reveal_immediate() -> void:
	if is_revealed:
		return
	if _active_tween != null:
		_active_tween.kill()
	_is_animating = false
	scale = Vector2.ONE
	is_revealed = true
	_apply_face_state()
	revealed.emit(self)


func _exit_tree() -> void:
	if _active_tween != null:
		_active_tween.kill()
	scale = Vector2.ONE


func _apply_face_state() -> void:
	_front_root.visible = is_revealed
	_back_root.visible = not is_revealed
	if _shine_overlay != null:
		_shine_overlay.visible = is_revealed and not _reduce_motion
	add_theme_stylebox_override("panel", _front_style if is_revealed else _back_style)


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	if not is_revealed:
		reveal_animated(_reduce_motion)
	else:
		clicked.emit(self)
	accept_event()
