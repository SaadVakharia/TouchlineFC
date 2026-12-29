class_name CollectionView
extends Control

## Club Collection Screen backed by res://scenes/views/CollectionView.tscn.
## Paginated 3x2 grid (6 cards/page), filter/sort, dual-scale inspector, and player training.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")
const PAGE_SIZE: int = 6

var _renderer_scene: PackedScene

@onready var _count_label: Label = %CountLabel
@onready var _pos_filter: OptionButton = %PosFilter
@onready var _rarity_filter: OptionButton = %RarityFilter
@onready var _sort_select: OptionButton = %SortSelect
@onready var _body_split: BoxContainer = %BodySplit
@onready var _grid_scroll: ScrollContainer = %GridScroll
@onready var _grid: GridContainer = %CardGrid
@onready var _pagination_bar: HBoxContainer = %PaginationBar
@onready var _prev_page_btn: Button = %PrevPageButton
@onready var _next_page_btn: Button = %NextPageButton
@onready var _page_info_label: Label = %PageInfoLabel

@onready var _inspector_card: CharacterRenderer = %InspectorCardRenderer
@onready var _inspector_pitch: CharacterRenderer = %InspectorPitchRenderer
@onready var _inspector_name: Label = %InspectorName
@onready var _inspector_meta: Label = %InspectorMeta
@onready var _inspector_stats: RichTextLabel = %InspectorStats
@onready var _train_btn: Button = %TrainButton
@onready var _train_feedback: Label = %TrainFeedback

var _cards: Array[CardView] = []
var _selected_player_id: String = ""
var _dirty: bool = true
var _current_page: int = 0
var _total_pages: int = 1
var _page_size: int = 4


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_pos_filter.item_selected.connect(func(_i: int) -> void: _current_page = 0; refresh_collection())
	_rarity_filter.item_selected.connect(func(_i: int) -> void: _current_page = 0; refresh_collection())
	_sort_select.item_selected.connect(func(_i: int) -> void: _current_page = 0; refresh_collection())
	_prev_page_btn.pressed.connect(func() -> void:
		if _current_page > 0:
			_current_page -= 1
			refresh_collection()
			_grid_scroll.scroll_vertical = 0
	)
	_next_page_btn.pressed.connect(func() -> void:
		if _current_page < _total_pages - 1:
			_current_page += 1
			refresh_collection()
			_grid_scroll.scroll_vertical = 0
	)
	_train_btn.pressed.connect(_on_train_pressed)
	resized.connect(func() -> void:
		_body_split.vertical = size.x < 920.0
		var want_cols: int = 2 if size.x < 620.0 else (4 if size.x >= 1380.0 else 3)
		var want_ps: int = want_cols
		if _grid.columns != want_cols or _page_size != want_ps:
			_grid.columns = want_cols
			_page_size = want_ps
			if is_visible_in_tree():
				refresh_collection()
	)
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

	_total_pages = maxi(1, int((filtered.size() + _page_size - 1) / _page_size))
	_current_page = clampi(_current_page, 0, _total_pages - 1)
	var start_idx: int = _current_page * _page_size
	var end_idx: int = mini(filtered.size(), start_idx + _page_size)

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
