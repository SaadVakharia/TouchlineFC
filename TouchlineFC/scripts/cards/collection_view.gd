class_name CollectionView
extends Control

## Club Collection Screen: paginated 3x2 grid (6 cards/page), filter/sort,
## dual-scale inspector (no scrollbar on 1280x720), and player training.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const PAGE_SIZE: int = 6

const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")

var _renderer_scene: PackedScene
var _pos_filter: OptionButton
var _rarity_filter: OptionButton
var _sort_select: OptionButton
var _count_label: Label
var _grid: GridContainer
var _grid_scroll: ScrollContainer

var _inspector_card: CharacterRenderer
var _inspector_pitch: CharacterRenderer
var _inspector_name: Label
var _inspector_meta: Label
var _inspector_stats: RichTextLabel
var _train_btn: Button
var _train_feedback: Label

var _cards: Array[CardView] = []
var _selected_player_id: String = ""
var _dirty: bool = true
var _current_page: int = 0
var _total_pages: int = 1
var _pagination_bar: HBoxContainer
var _prev_page_btn: Button
var _next_page_btn: Button
var _page_info_label: Label


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_build_layout()
	CollectionManager.changed_detailed.connect(_on_collection_changed)
	_dirty = true


func _exit_tree() -> void:
	if CollectionManager.changed_detailed.is_connected(_on_collection_changed):
		CollectionManager.changed_detailed.disconnect(_on_collection_changed)


func _on_collection_changed(kind: int) -> void:
	if kind == CollectionManager.ChangeKind.CURRENCY:
		return
	_dirty = true
	if is_visible_in_tree():
		refresh_collection()


func ensure_fresh() -> void:
	if _dirty:
		refresh_collection()


func _build_layout() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.anchor_right = 1.0
	root_vbox.anchor_bottom = 1.0
	root_vbox.add_theme_constant_override("separation", 16)
	add_child(root_vbox)

	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 8)
	root_vbox.add_child(filter_bar)

	_count_label = Label.new()
	_count_label.text = "Club album · 0 / %d" % PackManager.TOTAL_COLLECTIBLE_ROSTER
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(_count_label, 32)
	_count_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	filter_bar.add_child(_count_label)

	_pos_filter = OptionButton.new()
	_pos_filter.custom_minimum_size = Vector2(124, 36)
	for lbl in ["All positions", "GK", "DEF", "MID", "ATT"]:
		_pos_filter.add_item(lbl)
	UiTheme.style_dropdown(_pos_filter)
	_pos_filter.item_selected.connect(func(_i: int) -> void: _current_page = 0; refresh_collection())
	filter_bar.add_child(_pos_filter)

	_rarity_filter = OptionButton.new()
	_rarity_filter.custom_minimum_size = Vector2(132, 36)
	for lbl in ["All rarities", "Common", "Rare", "Epic", "Legendary"]:
		_rarity_filter.add_item(lbl)
	UiTheme.style_dropdown(_rarity_filter)
	_rarity_filter.item_selected.connect(func(_i: int) -> void: _current_page = 0; refresh_collection())
	filter_bar.add_child(_rarity_filter)

	_sort_select = OptionButton.new()
	_sort_select.custom_minimum_size = Vector2(148, 36)
	for lbl in ["Sort: OVR", "Sort: Rarity", "Sort: Level", "Sort: Name"]:
		_sort_select.add_item(lbl)
	UiTheme.style_dropdown(_sort_select)
	_sort_select.item_selected.connect(func(_i: int) -> void: _current_page = 0; refresh_collection())
	filter_bar.add_child(_sort_select)

	var body_split := BoxContainer.new()
	body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_split.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body_split)
	resized.connect(func() -> void:
		body_split.vertical = size.x < 920.0
		_grid.columns = 2 if size.x < 620.0 else 3
	)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.95
	left_col.add_theme_constant_override("separation", 10)
	body_split.add_child(left_col)

	_grid_scroll = ScrollContainer.new()
	_grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(_grid_scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid_scroll.add_child(_grid)

	_pagination_bar = HBoxContainer.new()
	_pagination_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_pagination_bar.add_theme_constant_override("separation", 12)
	left_col.add_child(_pagination_bar)

	_prev_page_btn = Button.new()
	_prev_page_btn.text = "Prev"
	_prev_page_btn.custom_minimum_size = Vector2(84, 34)
	UiTheme.style_secondary_button(_prev_page_btn, 34)
	_prev_page_btn.pressed.connect(func() -> void:
		if _current_page > 0:
			_current_page -= 1
			refresh_collection()
			_grid_scroll.scroll_vertical = 0
	)
	_pagination_bar.add_child(_prev_page_btn)

	_page_info_label = Label.new()
	_page_info_label.text = "Page 1 / 1"
	_page_info_label.custom_minimum_size = Vector2(148, 0)
	_page_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_info_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_info_label.add_theme_font_size_override("font_size", 16)
	_page_info_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	_pagination_bar.add_child(_page_info_label)

	_next_page_btn = Button.new()
	_next_page_btn.text = "Next"
	_next_page_btn.custom_minimum_size = Vector2(84, 34)
	UiTheme.style_secondary_button(_next_page_btn, 34)
	_next_page_btn.pressed.connect(func() -> void:
		if _current_page < _total_pages - 1:
			_current_page += 1
			refresh_collection()
			_grid_scroll.scroll_vertical = 0
	)
	_pagination_bar.add_child(_next_page_btn)

	var inspector := PanelContainer.new()
	inspector.custom_minimum_size = Vector2(360, 0)
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector.size_flags_stretch_ratio = 1.0
	inspector.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 16, 16))
	body_split.add_child(inspector)

	var ivbox := VBoxContainer.new()
	ivbox.add_theme_constant_override("separation", 8)
	inspector.add_child(ivbox)

	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 8)
	ivbox.add_child(preview_row)

	var card_res: Dictionary = _build_preview_box("Card · 48×48", UiTheme.BG_DEEP, UiTheme.HAIRLINE, 168, 164, CharacterEnums.CharacterScaleMode.CARD48)
	var card_frame: PanelContainer = card_res["panel"] as PanelContainer
	_inspector_card = card_res["renderer"] as CharacterRenderer
	card_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.add_child(card_frame)

	var pitch_res: Dictionary = _build_preview_box("Pitch · 24×24", UiTheme.TURF_BG, UiTheme.TURF_LINE, 104, 164, CharacterEnums.CharacterScaleMode.PITCH24)
	_inspector_pitch = pitch_res["renderer"] as CharacterRenderer
	preview_row.add_child(pitch_res["panel"] as PanelContainer)

	_inspector_name = Label.new()
	_inspector_name.text = "No player selected"
	_inspector_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_display_font(_inspector_name, 28)
	_inspector_name.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	ivbox.add_child(_inspector_name)

	_inspector_meta = Label.new()
	_inspector_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspector_meta.add_theme_font_size_override("font_size", 16)
	_inspector_meta.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	ivbox.add_child(_inspector_meta)

	ivbox.add_child(UiTheme.make_chalk_rule())

	_inspector_stats = RichTextLabel.new()
	_inspector_stats.bbcode_enabled = true
	_inspector_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_stats.scroll_active = false
	_inspector_stats.add_theme_font_size_override("normal_font_size", 16)
	_inspector_stats.add_theme_color_override("default_color", UiTheme.TEXT_SECONDARY)
	ivbox.add_child(_inspector_stats)

	_train_btn = Button.new()
	_train_btn.text = "Train player"
	_train_btn.disabled = true
	UiTheme.style_primary_button(_train_btn, 40)
	_train_btn.pressed.connect(_on_train_pressed)
	ivbox.add_child(_train_btn)

	_train_feedback = Label.new()
	_train_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_train_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_train_feedback.add_theme_font_size_override("font_size", 15)
	_train_feedback.add_theme_color_override("font_color", UiTheme.POSITIVE)
	ivbox.add_child(_train_feedback)


func _build_preview_box(header: String, bg: Color, border: Color, vp_w: int, vp_h: int, mode: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 8, 4, 8, border))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var tag := Label.new()
	tag.text = header
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	vbox.add_child(tag)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(center)

	var vp_container := SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(vp_w, vp_h)
	vp_container.stretch = false
	vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(vp_container)

	var vp := SubViewport.new()
	vp.size = Vector2i(vp_w, vp_h)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	vp_container.add_child(vp)

	var renderer := _renderer_scene.instantiate() as CharacterRenderer
	renderer.scale_mode = mode
	renderer.position = Vector2(vp_w * 0.5, vp_h - 14.0) if mode == CharacterEnums.CharacterScaleMode.CARD48 else Vector2(vp_w * 0.5, vp_h * 0.72)
	renderer.scale = Vector2(3.5, 3.5)
	renderer.enable_idle_animation = true
	vp.add_child(renderer)
	return {"panel": panel, "renderer": renderer}


func refresh_collection() -> void:
	_dirty = false
	var all_owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	_count_label.text = "Club album · %d / %d" % [all_owned.size(), PackManager.TOTAL_COLLECTIBLE_ROSTER]

	var filtered: Array[CharacterData] = []
	for c in all_owned:
		if _pos_filter.selected > 0 and c.position != (_pos_filter.selected - 1):
			continue
		if _rarity_filter.selected > 0 and c.rarity != (_rarity_filter.selected - 1):
			continue
		filtered.append(c)

	var sort_mode: int = _sort_select.selected
	filtered.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		match sort_mode:
			1:
				if a.rarity != b.rarity: return a.rarity > b.rarity
				return a.overall > b.overall
			2:
				if a.level != b.level: return a.level > b.level
				return a.overall > b.overall
			3:
				return a.display_name.naturalnocasecmp_to(b.display_name) < 0
			_:
				if a.overall != b.overall: return a.overall > b.overall
				return a.rarity > b.rarity
	)

	for child in _grid.get_children():
		child.queue_free()
	_cards.clear()

	if filtered.is_empty():
		_total_pages = 1
		_current_page = 0
		_pagination_bar.visible = false
		_selected_player_id = ""
		_inspector_name.text = "No players signed yet" if all_owned.is_empty() else "No matching players"
		_inspector_meta.text = "Open a pack to build your first squad" if all_owned.is_empty() else "Clear filters to view your album"
		_inspector_stats.text = ""
		_train_btn.disabled = true
		_train_btn.text = "Train player"
		return

	_total_pages = maxi(1, int((filtered.size() + PAGE_SIZE - 1) / PAGE_SIZE))
	_current_page = clampi(_current_page, 0, _total_pages - 1)
	var start_idx: int = _current_page * PAGE_SIZE
	var end_idx: int = mini(filtered.size(), start_idx + PAGE_SIZE)

	var selected: CharacterData = filtered[start_idx]
	for c in filtered:
		if c.player_id == _selected_player_id:
			selected = c
			break
	_selected_player_id = selected.player_id

	for i in range(start_idx, end_idx):
		var c: CharacterData = filtered[i]
		var card := CARD_SCENE.instantiate() as CardView
		_grid.add_child(card)
		card.setup(c, _renderer_scene, false)
		card.clicked.connect(func(cv: CardView) -> void:
			if cv.character != null:
				_select_player(cv.character)
		)
		card.set_selected(c.player_id == _selected_player_id)
		_cards.append(card)

	_pagination_bar.visible = _total_pages > 1
	_prev_page_btn.disabled = _current_page <= 0
	_next_page_btn.disabled = _current_page >= _total_pages - 1
	_page_info_label.text = "Page %d / %d  ·  %d–%d of %d" % [_current_page + 1, _total_pages, start_idx + 1, end_idx, filtered.size()]
	_select_player(selected)


func _select_player(c: CharacterData) -> void:
	_selected_player_id = c.player_id
	for card in _cards:
		card.set_selected(card.character != null and card.character.player_id == c.player_id)

	_inspector_card.apply_character(c)
	_inspector_pitch.apply_character(c)

	_inspector_name.text = c.display_name
	_inspector_meta.text = "%s · %s · %s · %s (%s) · Age %d · Lv.%d" % [
		c.player_id, CharacterEnums.position_to_str(c.position), CharacterEnums.rarity_to_str(c.rarity),
		c.nationality, c.nationality_code, c.age, c.level
	]

	var rec: Dictionary = CollectionManager.get_record(c.player_id)
	var dupes: int = int(rec.get("DuplicatesPulled", 0))
	var stat_parts: PackedStringArray = PackedStringArray()
	for s in c.get_display_stats():
		stat_parts.append("%s %d" % [str(s["label"]), int(s["value"])])

	var role_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(c.role_style)
	var plus_prefix: String = "" if role_info.strength.begins_with("+") else "+ "
	var pat_label: String = _format_sentence(c.appearance.jersey_pattern_id)
	var build_label: String = _format_sentence(CharacterEnums.build_to_str(c.appearance.build))
	_inspector_stats.text = (
		"[color=#EEF1EF]OVR %d[/color]  ·  Lv.%d/%d  ·  %s\n%s\n\n" % [
			c.overall, c.level, CollectionManager.MAX_PLAYER_LEVEL, c.get_age_growth_label(), "  ·  ".join(stat_parts)
		] +
		"[color=%s]%s (%s)[/color]\n[color=#86EFAC]%s%s[/color]\n[color=#FCA5A5]− %s[/color]\n\n" % [
			role_info.accent_hex, role_info.name, role_info.short_code, plus_prefix, role_info.strength, role_info.trade_off
		] +
		"[color=#76807B]Duplicates %d · Kit: %s (%s) · Build: %s[/color]" % [dupes, c.appearance.kit_name, pat_label, build_label]
	)

	if c.level >= CollectionManager.MAX_PLAYER_LEVEL:
		_train_btn.disabled = true
		_train_btn.text = "Max level reached (Lv.10)"
		_train_feedback.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		_train_feedback.text = "Player is at maximum training level"
	else:
		var cost: Vector2i = CollectionManager.get_upgrade_cost(c.level, c.rarity, c.age)
		var missing_c: int = maxi(0, cost.x - CollectionManager.coins)
		var missing_t: int = maxi(0, cost.y - CollectionManager.tokens)
		var can_afford: bool = missing_c == 0 and missing_t == 0
		_train_btn.disabled = not can_afford
		_train_btn.text = "Train to Lv.%d · %d coins, %d tokens" % [c.level + 1, cost.x, cost.y]
		if not can_afford:
			var parts: PackedStringArray = PackedStringArray()
			if missing_c > 0: parts.append("%d coins" % missing_c)
			if missing_t > 0: parts.append("%d tokens" % missing_t)
			_train_feedback.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
			_train_feedback.text = "Need %s more (tokens come from duplicate pulls)" % " and ".join(parts)
		elif _train_feedback.text.begins_with("Need "):
			_train_feedback.text = ""


static func _format_sentence(raw: String) -> String:
	var spaced: String = raw.replace("_", " ").strip_edges()
	if spaced.is_empty():
		return ""
	return spaced[0].to_upper() + spaced.substr(1)


func _on_train_pressed() -> void:
	if _selected_player_id.is_empty():
		return
	var res: Dictionary = CollectionManager.try_train_player(_selected_player_id)
	var ok: bool = bool(res.get("ok", false))
	_train_feedback.add_theme_color_override("font_color", UiTheme.POSITIVE if ok else UiTheme.NEGATIVE)
	_train_feedback.text = str(res.get("message", ""))
