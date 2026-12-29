class_name PlayerDetailModal
extends Control

## Modal player profile overlay showing a large 48x48 pixel portrait, full 6-stat breakdown,
## permanent play style, live league stats, jersey number editor, and quick training.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"

var _renderer_scene: PackedScene
var _player: CharacterData = null

var _portrait_renderer: CharacterRenderer
var _name_label: Label
var _meta_label: Label
var _flag_host: HBoxContainer
var _attr_grid: GridContainer
var _ability_title: Label
var _ability_desc: Label
var _league_stats_grid: GridContainer
var _jersey_spin: SpinBox
var _save_num_btn: Button
var _train_btn: Button
var _train_msg: Label
var _read_only_mode: bool = false
var _override_shirt_num: int = 0


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	anchor_right = 1.0
	anchor_bottom = 1.0
	z_index = 50
	visible = false
	_build_layout()


func _build_layout() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.035, 0.78)
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				visible = false
	)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 20, 18, UiTheme.HAIRLINE_STRONG, 1))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	_flag_host = HBoxContainer.new()
	_flag_host.add_theme_constant_override("separation", 8)
	header.add_child(_flag_host)

	_name_label = Label.new()
	_name_label.text = "Player Name"
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(_name_label, 30)
	_name_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	header.add_child(_name_label)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(84, 36)
	UiTheme.style_secondary_button(close_btn, 36)
	close_btn.pressed.connect(func() -> void: visible = false)
	header.add_child(close_btn)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	vbox.add_child(meta_row)

	_meta_label = Label.new()
	_meta_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meta_label.add_theme_font_size_override("font_size", 15)
	_meta_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	meta_row.add_child(_meta_label)

	var num_tag := Label.new()
	num_tag.text = "Shirt #"
	num_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	num_tag.add_theme_font_size_override("font_size", 14)
	num_tag.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	meta_row.add_child(num_tag)

	_jersey_spin = SpinBox.new()
	_jersey_spin.min_value = 1
	_jersey_spin.max_value = 99
	_jersey_spin.step = 1
	_jersey_spin.custom_minimum_size = Vector2(80, 32)
	meta_row.add_child(_jersey_spin)

	_save_num_btn = Button.new()
	_save_num_btn.text = "Save #"
	_save_num_btn.custom_minimum_size = Vector2(68, 32)
	UiTheme.style_secondary_button(_save_num_btn, 32)
	_save_num_btn.pressed.connect(func() -> void:
		if _player == null:
			return
		var res: Dictionary = SquadManager.set_jersey_number(_player.player_id, int(_jersey_spin.value))
		_train_msg.add_theme_color_override("font_color", UiTheme.POSITIVE)
		_train_msg.text = str(res.get("note", ""))
		_refresh_display()
	)
	meta_row.add_child(_save_num_btn)

	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 16)
	vbox.add_child(body_row)

	var portrait_panel := PanelContainer.new()
	portrait_panel.custom_minimum_size = Vector2(200, 204)
	portrait_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 12, 4, 4))
	body_row.add_child(portrait_panel)

	var p_center := CenterContainer.new()
	p_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_panel.add_child(p_center)

	var vpc := SubViewportContainer.new()
	vpc.custom_minimum_size = Vector2(192, 192)
	vpc.stretch = false
	vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_center.add_child(vpc)

	var vp := SubViewport.new()
	vp.size = Vector2i(192, 192)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	vpc.add_child(vp)

	_portrait_renderer = _renderer_scene.instantiate() as CharacterRenderer
	_portrait_renderer.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	_portrait_renderer.position = Vector2(96, 178)
	_portrait_renderer.scale = Vector2(4.0, 4.0)
	_portrait_renderer.enable_idle_animation = true
	vp.add_child(_portrait_renderer)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	body_row.add_child(right_col)

	var attr_head := Label.new()
	attr_head.text = "Attributes"
	attr_head.add_theme_font_size_override("font_size", 18)
	attr_head.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	right_col.add_child(attr_head)

	_attr_grid = GridContainer.new()
	_attr_grid.columns = 3
	_attr_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attr_grid.add_theme_constant_override("h_separation", 8)
	_attr_grid.add_theme_constant_override("v_separation", 6)
	right_col.add_child(_attr_grid)

	right_col.add_child(UiTheme.make_chalk_rule())

	_ability_title = Label.new()
	_ability_title.text = "Play style"
	_ability_title.add_theme_font_size_override("font_size", 18)
	_ability_title.add_theme_color_override("font_color", UiTheme.ACCENT)
	right_col.add_child(_ability_title)

	_ability_desc = Label.new()
	_ability_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_desc.add_theme_font_size_override("font_size", 14)
	_ability_desc.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	right_col.add_child(_ability_desc)

	vbox.add_child(UiTheme.make_chalk_rule())

	var league_head := Label.new()
	league_head.text = "Live league stats"
	league_head.add_theme_font_size_override("font_size", 20)
	league_head.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	vbox.add_child(league_head)

	_league_stats_grid = GridContainer.new()
	_league_stats_grid.columns = 5
	_league_stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_league_stats_grid.add_theme_constant_override("h_separation", 8)
	_league_stats_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(_league_stats_grid)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	vbox.add_child(footer_row)

	_train_btn = Button.new()
	_train_btn.text = "Train player"
	_train_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_primary_button(_train_btn, 42)
	_train_btn.pressed.connect(_on_train_clicked)
	footer_row.add_child(_train_btn)

	_train_msg = Label.new()
	_train_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_train_msg.add_theme_font_size_override("font_size", 15)
	_train_msg.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	vbox.add_child(_train_msg)


func open_for_player(player: CharacterData) -> void:
	_read_only_mode = false
	_player = player
	_train_msg.text = ""
	_refresh_display()
	visible = true


func open_for_match_scout(player: CharacterData, shirt_num: int, editable_home: bool) -> void:
	_read_only_mode = not editable_home
	_override_shirt_num = shirt_num
	_player = player
	_train_msg.text = "" if editable_home else "Opposition scouting report (read-only)"
	_refresh_display()
	visible = true


func _refresh_display() -> void:
	if _player == null:
		return
	var rec: Dictionary = {} if _read_only_mode else CollectionManager.get_record(_player.player_id)
	var fresh: CharacterData = _player
	if not _read_only_mode and not rec.is_empty():
		fresh = CharacterGenerator.new().generate_by_id(_player.player_id)
		fresh.apply_level_boost(int(rec.get("Level", 1)))
	_player = fresh

	var shirt_num: int = _override_shirt_num if _read_only_mode else SquadManager.get_jersey_number(fresh)
	_jersey_spin.editable = not _read_only_mode
	_save_num_btn.disabled = _read_only_mode
	_portrait_renderer.apply_character(fresh)
	_name_label.text = "#%d  %s" % [shirt_num, fresh.display_name]
	_jersey_spin.value = shirt_num
	_meta_label.text = "%s · OVR %d · %s · %s (%s) · Age %d (%s) · Lv.%d" % [
		CharacterEnums.position_to_str(fresh.position), fresh.overall, CharacterEnums.rarity_to_str(fresh.rarity),
		fresh.nationality, fresh.nationality_code, fresh.age, fresh.get_age_growth_label(), fresh.level
	]

	for n in _flag_host.get_children():
		n.queue_free()
	_flag_host.add_child(UiTheme.make_flag_icon(fresh.nationality_code))

	for n in _attr_grid.get_children():
		n.queue_free()
	for s in fresh.get_display_stats():
		var val: int = int(s["value"])
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 8, 8, 6))
		var p_lbl := Label.new()
		p_lbl.text = "%s  %d" % [str(s["label"]), val]
		p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_lbl.add_theme_font_size_override("font_size", 17)
		p_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if val >= 85 else UiTheme.TEXT_SECONDARY)
		pill.add_child(p_lbl)
		_attr_grid.add_child(pill)

	var role_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(fresh.role_style)
	_ability_title.text = "%s [%s]" % [role_info.name, role_info.short_code]
	_ability_title.add_theme_color_override("font_color", Color.html(role_info.accent_hex))
	var plus_prefix: String = "" if role_info.strength.begins_with("+") else "+ "
	_ability_desc.text = "%s%s\n− %s" % [plus_prefix, role_info.strength, role_info.trade_off]

	for n in _league_stats_grid.get_children():
		n.queue_free()
	_add_league_stat_tile("Matches", int(rec.get("MatchesPlayed", 0)))
	_add_league_stat_tile("Goals", int(rec.get("Goals", 0)))
	_add_league_stat_tile("Assists", int(rec.get("Assists", 0)))
	_add_league_stat_tile("Saves", int(rec.get("Saves", 0)))
	_add_league_stat_tile("Cards", int(rec.get("YellowCards", 0)))

	if _read_only_mode:
		_train_btn.disabled = true
		_train_btn.text = "Opposition player (scouting)"
	elif fresh.level >= CollectionManager.MAX_PLAYER_LEVEL:
		_train_btn.disabled = true
		_train_btn.text = "Max level reached (Lv.10)"
	else:
		var cost: Vector2i = CollectionManager.get_upgrade_cost(fresh.level, fresh.rarity, fresh.age)
		var can_afford: bool = CollectionManager.coins >= cost.x and CollectionManager.tokens >= cost.y
		_train_btn.disabled = not can_afford
		_train_btn.text = "Train to Lv.%d · %d coins, %d tokens" % [fresh.level + 1, cost.x, cost.y]


func _add_league_stat_tile(title_text: String, val: int) -> void:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 8, 6, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)

	var num := Label.new()
	num.text = str(val)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_display_font(num, 26)
	num.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if val > 0 else UiTheme.TEXT_MUTED)
	v.add_child(num)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	v.add_child(lbl)

	_league_stats_grid.add_child(box)


func _on_train_clicked() -> void:
	if _player == null:
		return
	var res: Dictionary = CollectionManager.try_train_player(_player.player_id)
	var ok: bool = bool(res.get("ok", false))
	_train_msg.add_theme_color_override("font_color", UiTheme.POSITIVE if ok else UiTheme.NEGATIVE)
	_train_msg.text = str(res.get("message", ""))
	_refresh_display()
