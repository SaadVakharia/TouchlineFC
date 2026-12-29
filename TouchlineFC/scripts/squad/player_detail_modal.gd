class_name PlayerDetailModal
extends Control

## Modal player profile overlay backed by res://scenes/modals/PlayerDetailModal.tscn.
## Shows large 48x48 portrait, attributes, permanent play style, live league stats, jersey editor, and training.

var _player: CharacterData = null
var _read_only_mode: bool = false
var _override_shirt_num: int = 0

@onready var _backdrop: ColorRect = %Backdrop
@onready var _card: PanelContainer = %Card
@onready var _portrait_renderer: CharacterRenderer = %PortraitRenderer
@onready var _name_label: Label = %NameLabel
@onready var _meta_label: Label = %MetaLabel
@onready var _flag_host: HBoxContainer = %FlagHost
@onready var _attr_grid: GridContainer = %AttrGrid
@onready var _ability_title: Label = %AbilityTitle
@onready var _ability_desc: Label = %AbilityDesc
@onready var _league_stats_grid: GridContainer = %LeagueStatsGrid
@onready var _jersey_spin: SpinBox = %JerseySpin
@onready var _save_num_btn: Button = %SaveNumButton
@onready var _close_btn: Button = %CloseButton
@onready var _train_btn: Button = %TrainButton
@onready var _train_msg: Label = %TrainMsg


func _ready() -> void:
	_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				visible = false
	)
	_close_btn.pressed.connect(func() -> void: visible = false)
	_save_num_btn.pressed.connect(func() -> void:
		if _player == null:
			return
		var res: Dictionary = SquadManager.set_jersey_number(_player.player_id, int(_jersey_spin.value))
		_train_msg.add_theme_color_override("font_color", UiTheme.POSITIVE)
		_train_msg.text = str(res.get("note", ""))
		_refresh_display()
	)
	_train_btn.pressed.connect(_on_train_clicked)
	resized.connect(_fit_card)
	_fit_card.call_deferred()


func _fit_card() -> void:
	if _card == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var cw: float = minf(690.0, vp.x - 36.0)
	var ch: float = minf(520.0, vp.y - 44.0)
	_card.custom_minimum_size = Vector2(cw, ch)


func open_for_player(player: CharacterData) -> void:
	_read_only_mode = false
	_player = player
	_train_msg.text = ""
	_fit_card()
	_refresh_display()
	visible = true


func open_for_match_scout(player: CharacterData, shirt_num: int, editable_home: bool) -> void:
	_read_only_mode = not editable_home
	_override_shirt_num = shirt_num
	_player = player
	_train_msg.text = "" if editable_home else "Opposition scouting report (read-only)"
	_fit_card()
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
		pill.theme_type_variation = &"DeepPanel"
		var p_lbl := Label.new()
		p_lbl.text = "%s  %d" % [str(s["label"]), val]
		p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_lbl.add_theme_font_size_override("font_size", 20)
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
		var missing_c: int = maxi(0, cost.x - CollectionManager.coins)
		var missing_t: int = maxi(0, cost.y - CollectionManager.tokens)
		var can_afford: bool = missing_c == 0 and missing_t == 0
		_train_btn.disabled = not can_afford
		_train_btn.text = "Train to Lv.%d · %d coins, %d tokens" % [fresh.level + 1, cost.x, cost.y]
		if not can_afford:
			var parts: PackedStringArray = PackedStringArray()
			if missing_c > 0: parts.append("%d coins" % missing_c)
			if missing_t > 0: parts.append("%d tokens" % missing_t)
			_train_msg.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
			_train_msg.text = "Need %s more (tokens come from duplicate pulls)" % " and ".join(parts)
		elif _train_msg.text.begins_with("Need "):
			_train_msg.text = ""


func _add_league_stat_tile(title_text: String, val: int) -> void:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.theme_type_variation = &"DeepPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)

	var num := Label.new()
	num.text = str(val)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.add_theme_font_size_override("font_size", 22)
	num.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if val > 0 else UiTheme.TEXT_MUTED)
	v.add_child(num)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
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
