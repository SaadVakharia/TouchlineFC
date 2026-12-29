class_name CharacterCardTile
extends PanelContainer

## Touch-friendly grid tile displaying one procedurally generated footballer using CharacterRenderer.

signal selected(character: CharacterData)

var character: CharacterData = null

var _normal_style: StyleBoxFlat
var _selected_style: StyleBoxFlat
var _renderer: CharacterRenderer
var _name_label: Label
var _meta_label: Label
var _id_label: Label


func setup(p_character: CharacterData, renderer_scene: PackedScene) -> void:
	character = p_character
	custom_minimum_size = Vector2(160, 212)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var rarity_accent: Color = UiTheme.get_rarity_accent(character.rarity)
	var rarity_bg: Color = UiTheme.get_rarity_card_surface(character.rarity)

	_normal_style = UiTheme.make_top_accent_card(rarity_bg, rarity_accent, 12, 12, 8, false)
	_selected_style = UiTheme.make_top_accent_card(rarity_bg, rarity_accent, 12, 12, 8, true)
	add_theme_stylebox_override("panel", _normal_style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	var strip := ColorRect.new()
	strip.color = rarity_accent
	strip.custom_minimum_size = Vector2(0, 2)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(strip)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 6)
	vbox.add_child(top_row)

	_meta_label = Label.new()
	_meta_label.text = "%s · OVR %d" % [CharacterEnums.position_to_str(character.position), character.overall]
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_meta_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meta_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meta_label.add_theme_font_size_override("font_size", 16)
	_meta_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	top_row.add_child(_meta_label)

	top_row.add_child(UiTheme.make_flag_icon(character.nationality_code))

	var center_wrap := CenterContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(center_wrap)

	var vp_container := SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(144, 144)
	vp_container.stretch = false
	vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_wrap.add_child(vp_container)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(144, 144)
	viewport.transparent_bg = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	vp_container.add_child(viewport)

	_renderer = renderer_scene.instantiate() as CharacterRenderer
	_renderer.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	_renderer.position = Vector2(72, 134)
	_renderer.scale = Vector2(3.0, 3.0)
	_renderer.enable_idle_animation = true
	viewport.add_child(_renderer)
	_renderer.apply_character(character)

	_name_label = Label.new()
	_name_label.text = character.display_name
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", 18)
	_name_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	vbox.add_child(_name_label)

	_id_label = Label.new()
	_id_label.text = "%s · %s" % [character.player_id, CharacterEnums.rarity_to_str(character.rarity)]
	_id_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_id_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_id_label.add_theme_font_size_override("font_size", 15)
	_id_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	vbox.add_child(_id_label)


func set_selected(is_sel: bool) -> void:
	add_theme_stylebox_override("panel", _selected_style if is_sel else _normal_style)


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if pressed and character != null:
		selected.emit(character)
		accept_event()
