class_name CollectionView
extends Control

## Club Collection Screen backed by res://scenes/views/CollectionView.tscn.
## Continuous virtualized horizontal strip (auto 1 row or 2 rows by available height / GUI Scale).
## Only cards inside the visible window (+1 buffer column on each side) are instantiated.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")
const CARD_BASE_SIZE: Vector2 = Vector2(236.0, 324.0)
const COL_GAP: float = 16.0
const ROW_GAP: float = 12.0
const TWO_ROW_MIN_HEIGHT: float = 420.0
const BUFFER_COLS: int = 1

var _renderer_scene: PackedScene

@onready var _count_label: Label = %CountLabel
@onready var _pos_filter: OptionButton = %PosFilter
@onready var _rarity_filter: OptionButton = %RarityFilter
@onready var _sort_select: OptionButton = %SortSelect
@onready var _grid_scroll: ScrollContainer = %GridScroll
@onready var _track: Control = %VirtualTrack
@onready var _empty_label: Label = %EmptyLabel
@onready var _pagination_bar: HBoxContainer = %PaginationBar
@onready var _prev_page_btn: Button = %PrevPageButton
@onready var _next_page_btn: Button = %NextPageButton
@onready var _page_info_label: Label = %PageInfoLabel
@onready var _player_modal: PlayerDetailModal = %PlayerDetailModal

var _filtered: Array[CharacterData] = []
var _active_cards: Dictionary = {} # index (int) -> CardView
var _card_pool: Array[CardView] = []
var _dirty: bool = true

var _rows: int = 2
var _card_scale: float = 0.77
var _cell_w: float = 182.0
var _cell_h: float = 250.0
var _total_cols: int = 0
var _last_scroll_x: float = -1.0
var _last_vis_start_col: int = -1
var _last_vis_end_col: int = -1


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_pos_filter.item_selected.connect(func(_i: int) -> void: _reset_and_rebuild())
	_rarity_filter.item_selected.connect(func(_i: int) -> void: _reset_and_rebuild())
	_sort_select.item_selected.connect(func(_i: int) -> void: _reset_and_rebuild())

	_prev_page_btn.pressed.connect(func() -> void: _scroll_by_screen(-1.0))
	_next_page_btn.pressed.connect(func() -> void: _scroll_by_screen(1.0))

	_grid_scroll.get_h_scroll_bar().value_changed.connect(func(_v: float) -> void: _update_visible_window())
	_grid_scroll.gui_input.connect(_on_scroll_gui_input)
	_grid_scroll.resized.connect(_on_layout_resized)
	resized.connect(_on_layout_resized)
	CollectionManager.changed_detailed.connect(_on_collection_changed)
	_dirty = true


func _exit_tree() -> void:
	if CollectionManager.changed_detailed.is_connected(_on_collection_changed):
		CollectionManager.changed_detailed.disconnect(_on_collection_changed)


func _on_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP):
			var step: float = maxf(160.0, _cell_w + COL_GAP)
			var delta: float = step if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step
			_grid_scroll.scroll_horizontal = maxi(0, int(_grid_scroll.scroll_horizontal + delta))
			_grid_scroll.accept_event()


func _scroll_by_screen(dir: float) -> void:
	var stride: float = maxf(_cell_w + COL_GAP, _grid_scroll.size.x * 0.80)
	var max_scroll: int = maxi(0, int(_track.custom_minimum_size.x - _grid_scroll.size.x))
	var target: int = clampi(int(_grid_scroll.scroll_horizontal + dir * stride), 0, max_scroll)
	var tw: Tween = create_tween()
	tw.tween_property(_grid_scroll, "scroll_horizontal", target, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_layout_resized() -> void:
	if not is_visible_in_tree():
		return
	var prev_rows: int = _rows
	var prev_scale: float = _card_scale
	_recompute_metrics()
	if _rows != prev_rows or absf(_card_scale - prev_scale) > 0.015:
		_clear_active_cards()
		_update_track_size()
	_update_visible_window(true)


func _on_collection_changed(kind: int) -> void:
	if kind == CollectionManager.ChangeKind.CURRENCY:
		return
	_dirty = true
	if is_visible_in_tree():
		refresh_collection()


func ensure_fresh() -> void:
	if _dirty:
		refresh_collection()
	else:
		_recompute_metrics()
		_update_track_size()
		_update_visible_window(true)


func _reset_and_rebuild() -> void:
	_grid_scroll.scroll_horizontal = 0
	refresh_collection()


func refresh_collection() -> void:
	_dirty = false
	var all_owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	_count_label.text = "Club album · %d / %d" % [all_owned.size(), PackManager.TOTAL_COLLECTIBLE_ROSTER]

	_filtered.clear()
	for c in all_owned:
		if _pos_filter.selected > 0 and c.position != (_pos_filter.selected - 1):
			continue
		if _rarity_filter.selected > 0 and c.rarity != (_rarity_filter.selected - 1):
			continue
		_filtered.append(c)

	var sort_mode: int = _sort_select.selected
	_filtered.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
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

	_clear_active_cards()

	if _filtered.is_empty():
		_grid_scroll.visible = false
		_empty_label.visible = true
		_empty_label.text = "No players signed yet — open a pack to build your first squad" if all_owned.is_empty() else "No matching players — clear filters to view your album"
		_pagination_bar.visible = false
		return

	_grid_scroll.visible = true
	_empty_label.visible = false
	_pagination_bar.visible = true
	_recompute_metrics()
	_update_track_size()
	_update_visible_window(true)


func _recompute_metrics() -> void:
	var h: float = _grid_scroll.size.y
	if h <= 10.0:
		h = maxf(200.0, size.y - 110.0)
	_rows = 2 if h >= TWO_ROW_MIN_HEIGHT else 1
	if _rows == 2:
		_card_scale = clampf((h - ROW_GAP - 22.0) / (2.0 * CARD_BASE_SIZE.y), 0.58, 0.84)
	else:
		_card_scale = clampf((h - 22.0) / CARD_BASE_SIZE.y, 0.52, 1.0)
	_cell_w = CARD_BASE_SIZE.x * _card_scale
	_cell_h = CARD_BASE_SIZE.y * _card_scale
	_total_cols = int(ceil(float(_filtered.size()) / float(_rows)))


func _update_track_size() -> void:
	var total_w: float = float(maxi(0, _total_cols)) * _cell_w + float(maxi(0, _total_cols - 1)) * COL_GAP + 16.0
	var total_h: float = float(_rows) * _cell_h + float(_rows - 1) * ROW_GAP
	_track.custom_minimum_size = Vector2(total_w, total_h)


func _release_card_to_pool(card: CardView) -> void:
	if not is_instance_valid(card):
		return
	card.visible = false
	card.character = null
	_card_pool.append(card)


func _acquire_card_from_pool() -> CardView:
	while not _card_pool.is_empty():
		var pooled: CardView = _card_pool.pop_back() as CardView
		if is_instance_valid(pooled):
			pooled.visible = true
			return pooled
	var card := CARD_SCENE.instantiate() as CardView
	_track.add_child(card)
	card.pivot_offset = Vector2.ZERO
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.clicked.connect(_on_card_clicked)
	return card


func _on_card_clicked(cv: CardView) -> void:
	if cv.character != null:
		_player_modal.open_for_player(cv.character)


func _clear_active_cards() -> void:
	for k in _active_cards.keys():
		var card: CardView = _active_cards[k] as CardView
		_release_card_to_pool(card)
	_active_cards.clear()
	_last_vis_start_col = -1
	_last_vis_end_col = -1
	_last_scroll_x = -1.0


func _update_visible_window(force: bool = false) -> void:
	if _filtered.is_empty() or _total_cols <= 0:
		return
	var sx: float = float(_grid_scroll.scroll_horizontal)
	var vw: float = maxf(320.0, _grid_scroll.size.x)
	var stride: float = _cell_w + COL_GAP

	var vis_start_col: int = clampi(int(floor(sx / stride)), 0, _total_cols - 1)
	var vis_end_col: int = clampi(int(ceil((sx + vw) / stride)), 0, _total_cols - 1)
	var keep_start: int = maxi(0, vis_start_col - BUFFER_COLS)
	var keep_end: int = mini(_total_cols - 1, vis_end_col + BUFFER_COLS)

	if not force and vis_start_col == _last_vis_start_col and vis_end_col == _last_vis_end_col and absf(sx - _last_scroll_x) < 1.0:
		return
	_last_scroll_x = sx
	_last_vis_start_col = vis_start_col
	_last_vis_end_col = vis_end_col

	var keep_idx_min: int = keep_start * _rows
	var keep_idx_max: int = mini(_filtered.size() - 1, (keep_end + 1) * _rows - 1)

	# Recycle offscreen cards back into the pool (zero queue_free / instantiate hitches)
	var to_remove: Array = []
	for k in _active_cards.keys():
		var idx: int = int(k)
		if idx < keep_idx_min or idx > keep_idx_max:
			to_remove.append(k)
	for k in to_remove:
		_release_card_to_pool(_active_cards[k] as CardView)
		_active_cards.erase(k)

	# Bind visible + buffer cards from pool
	for idx in range(keep_idx_min, keep_idx_max + 1):
		if _active_cards.has(idx):
			continue
		var col: int = int(idx / _rows)
		var row: int = idx % _rows
		var c: CharacterData = _filtered[idx]
		var card: CardView = _acquire_card_from_pool()
		card.setup(c, _renderer_scene, false, "", Color(-1, -1, -1, -1), false, false)
		card.scale = Vector2(_card_scale, _card_scale)
		card.position = Vector2(8.0 + float(col) * stride, float(row) * (_cell_h + ROW_GAP))
		card.set_selected(false)
		_active_cards[idx] = card

	var first_shown: int = vis_start_col * _rows + 1
	var last_shown: int = mini(_filtered.size(), (vis_end_col + 1) * _rows)
	var max_scroll: float = maxf(0.0, _track.custom_minimum_size.x - vw)
	_prev_page_btn.disabled = sx <= 4.0
	_next_page_btn.disabled = sx >= max_scroll - 4.0
	_page_info_label.text = "%d–%d of %d · %d row%s" % [first_shown, last_shown, _filtered.size(), _rows, "s" if _rows > 1 else ""]
