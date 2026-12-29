class_name SquadTacticsView
extends Control

## Milestone 3A: Interactive 7v7 Squad Builder on a mowed 16-bit pixel turf pitch
## paired with paginated Reserves (8/page), drag-and-drop custom formations,
## and the deep anti-meta OSM Tactical Clipboard.

signal open_club_designer_requested

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const RESERVES_PAGE_SIZE: int = 8
const SQUAD_CARD_SIZE: Vector2 = Vector2(118.0, 98.0)


class TacticalPitchBackdrop extends Control:
	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 64.0 or sz.y < 64.0:
			return
		var turf_a: Color = Color.html("#1F5A36")
		var turf_b: Color = Color.html("#24663E")
		var stripes: int = 10
		var sh: float = sz.y / float(stripes)
		for i in range(stripes):
			draw_rect(Rect2(0.0, float(i) * sh, sz.x, sh + 1.0), turf_a if i % 2 == 0 else turf_b)
		var chalk := Color(0.94, 0.96, 0.94, 0.34)
		var pad: float = 10.0
		draw_rect(Rect2(pad, pad, sz.x - pad * 2.0, sz.y - pad * 2.0), chalk, false, 2.0)
		draw_line(Vector2(pad, sz.y * 0.5), Vector2(sz.x - pad, sz.y * 0.5), chalk, 2.0)
		draw_arc(sz * 0.5, minf(sz.x, sz.y) * 0.14, 0.0, TAU, 36, chalk, 2.0)
		draw_circle(sz * 0.5, 3.0, chalk)
		var box_w: float = sz.x * 0.44
		var box_h: float = sz.y * 0.16
		var box_x: float = (sz.x - box_w) * 0.5
		draw_rect(Rect2(box_x, pad, box_w, box_h), chalk, false, 2.0)
		draw_rect(Rect2(box_x, sz.y - pad - box_h, box_w, box_h), chalk, false, 2.0)


class BenchPlayerCard extends PanelContainer:
	var player: CharacterData
	var build_drag_preview: Callable
	var clicked: Callable
	var _was_dragged: bool = false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_was_dragged = false
				elif not _was_dragged and not get_viewport().gui_is_dragging():
					if clicked.is_valid():
						clicked.call(player)

	func _get_drag_data(_at_position: Vector2) -> Variant:
		_was_dragged = true
		if build_drag_preview.is_valid():
			var wrap := Control.new()
			wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var preview_card: Control = build_drag_preview.call(player) as Control
			var sz: Vector2 = preview_card.custom_minimum_size
			if sz == Vector2.ZERO:
				sz = Vector2(118.0, 98.0)
			preview_card.size = sz
			preview_card.position = -sz * 0.5
			preview_card.modulate = Color(1.0, 1.0, 1.0, 0.92)
			wrap.add_child(preview_card)
			set_drag_preview(wrap)
		modulate = Color(1.0, 1.0, 1.0, 0.35)
		return player.player_id

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			modulate = Color.WHITE


class PitchSlotChip extends PanelContainer:
	var slot_index: int = 0
	var normal_style: StyleBoxFlat
	var drop_hover_style: StyleBoxFlat
	var _drop_hovering: bool = false

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		var valid: bool = typeof(data) == TYPE_STRING and not str(data).is_empty()
		if valid and not _drop_hovering and drop_hover_style != null:
			_drop_hovering = true
			add_theme_stylebox_override("panel", drop_hover_style)
		return valid

	func _process(_delta: float) -> void:
		if _drop_hovering and (not get_viewport().gui_is_dragging() or not get_global_rect().has_point(get_global_mouse_position())):
			_clear_hover()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			_clear_hover()

	func _clear_hover() -> void:
		if not _drop_hovering:
			return
		_drop_hovering = false
		if normal_style != null:
			add_theme_stylebox_override("panel", normal_style)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		_clear_hover()
		var pid: String = str(data)
		if not pid.is_empty():
			SquadManager.assign_player_to_slot(slot_index, pid)


class InfoPopoverBadge extends CenterContainer:
	var title_text: String = ""
	var body_bbcode: String = ""

	func _make_custom_tooltip(_for_text: String) -> Object:
		var vbox := VBoxContainer.new()
		vbox.custom_minimum_size = Vector2(272, 0)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 6)
		if not title_text.is_empty():
			var t_lbl := Label.new()
			t_lbl.text = title_text
			t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t_lbl.add_theme_font_size_override("font_size", 17)
			t_lbl.add_theme_color_override("font_color", UiTheme.ACCENT)
			vbox.add_child(t_lbl)
			vbox.add_child(UiTheme.make_chalk_rule())
		var body := RichTextLabel.new()
		body.bbcode_enabled = true
		body.fit_content = true
		body.scroll_active = false
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(272, 0)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_theme_font_size_override("normal_font_size", 15)
		body.add_theme_color_override("default_color", UiTheme.TEXT_SECONDARY)
		body.add_theme_constant_override("line_separation", 4)
		body.text = body_bbcode
		vbox.add_child(body)
		return vbox


class BenchTabButton extends Button:
	var target_reserves: bool = false
	var _drop_hovering: bool = false

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		var valid: bool = typeof(data) == TYPE_STRING and not str(data).is_empty()
		if valid and not _drop_hovering:
			_drop_hovering = true
			modulate = Color(0.75, 1.15, 0.92, 1.0)
		return valid

	func _process(_delta: float) -> void:
		if _drop_hovering and (not get_viewport().gui_is_dragging() or not get_global_rect().has_point(get_global_mouse_position())):
			_drop_hovering = false
			modulate = Color.WHITE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END and _drop_hovering:
			_drop_hovering = false
			modulate = Color.WHITE

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		_drop_hovering = false
		modulate = Color.WHITE
		var pid: String = str(data)
		if pid.is_empty():
			return
		var is_sub: bool = SquadManager.sub_player_ids.has(pid)
		if target_reserves and is_sub:
			SquadManager.toggle_sub_reserve(pid)
		elif not target_reserves and not is_sub:
			SquadManager.toggle_sub_reserve(pid)


var _renderer_scene: PackedScene
var _formation_select: OptionButton
var _team_summary_label: Label
var _split: BoxContainer
var _pitch_canvas: Control
var _bench_list: GridContainer
var _subs_tab_btn: BenchTabButton
var _reserves_tab_btn: BenchTabButton
var _showing_reserves: bool = false
var _reserves_page: int = 0
var _reserves_total_pages: int = 1
var _bench_scroll: ScrollContainer
var _reserves_pager: HBoxContainer
var _res_prev_btn: Button
var _res_next_btn: Button
var _res_page_lbl: Label
var _player_modal: PlayerDetailModal

var _style_select: OptionButton
var _att_line_select: OptionButton
var _mid_line_select: OptionButton
var _def_line_select: OptionButton
var _marking_select: OptionButton
var _tackling_select: OptionButton

var _pressing_slider: HSlider
var _pressing_val: Label
var _mentality_slider: HSlider
var _mentality_val: Label
var _tempo_slider: HSlider
var _tempo_val: Label
var _trade_off_box: RichTextLabel

var _selected_slot_index: int = -1
var _dragging_slot_index: int = -1
var _dragging_chip: Control = null
var _drag_pointer_start: Vector2 = Vector2.ZERO
var _drag_chip_start: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _reset_shape_btn: Button
var _suppress_callbacks: bool = false
var _dirty: bool = true


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_build_layout()
	SquadManager.changed.connect(_on_squad_changed)
	CollectionManager.changed_detailed.connect(_on_collection_changed)
	_dirty = true


func _exit_tree() -> void:
	if SquadManager.changed.is_connected(_on_squad_changed):
		SquadManager.changed.disconnect(_on_squad_changed)
	if CollectionManager.changed_detailed.is_connected(_on_collection_changed):
		CollectionManager.changed_detailed.disconnect(_on_collection_changed)


func _on_squad_changed() -> void:
	_dirty = true
	if is_visible_in_tree():
		refresh_all()


func _on_collection_changed(kind: int) -> void:
	if kind != CollectionManager.ChangeKind.ROSTER:
		return
	SquadManager.ensure_valid_lineup()
	_dirty = true
	if is_visible_in_tree():
		refresh_all()


func ensure_fresh() -> void:
	if _dirty:
		refresh_all()


func _build_layout() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.anchor_right = 1.0
	root_vbox.anchor_bottom = 1.0
	root_vbox.add_theme_constant_override("separation", 12)
	add_child(root_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_vbox.add_child(top_bar)

	var title := Label.new()
	title.text = "Squad & tactics"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(title, 32)
	title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	top_bar.add_child(title)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(12, 0)
	top_bar.add_child(sp)

	_formation_select = OptionButton.new()
	_formation_select.custom_minimum_size = Vector2(216, 40)
	UiTheme.style_dropdown(_formation_select)
	_formation_select.item_selected.connect(_on_formation_selected)
	top_bar.add_child(_formation_select)

	var auto_btn := Button.new()
	auto_btn.text = "Auto-pick best"
	UiTheme.style_secondary_button(auto_btn, 40)
	auto_btn.pressed.connect(func() -> void: SquadManager.auto_pick_best_lineup())
	top_bar.add_child(auto_btn)

	var kit_btn := Button.new()
	kit_btn.text = "Kit & badge"
	kit_btn.icon = ResourceLoader.load("res://assets/icons/icon_squad.png") as Texture2D
	UiTheme.style_secondary_button(kit_btn, 40)
	kit_btn.pressed.connect(func() -> void: open_club_designer_requested.emit())
	top_bar.add_child(kit_btn)

	_reset_shape_btn = Button.new()
	_reset_shape_btn.text = "Reset shape"
	_reset_shape_btn.visible = false
	UiTheme.style_secondary_button(_reset_shape_btn, 40)
	_reset_shape_btn.pressed.connect(func() -> void: SquadManager.reset_custom_formation())
	top_bar.add_child(_reset_shape_btn)

	_team_summary_label = Label.new()
	_team_summary_label.text = "Team OVR 0 · 0/7 fit"
	_team_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_summary_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_team_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_team_summary_label.add_theme_font_size_override("font_size", 18)
	_team_summary_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	top_bar.add_child(_team_summary_label)

	_split = BoxContainer.new()
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split.add_theme_constant_override("separation", 14)
	root_vbox.add_child(_split)
	resized.connect(func() -> void:
		if _split != null:
			_split.vertical = size.x < 980.0
	)

	# LEFT: SUBS & RESERVES
	var subs_panel := PanelContainer.new()
	subs_panel.custom_minimum_size = Vector2(264, 0)
	subs_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subs_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	subs_panel.size_flags_stretch_ratio = 0.85
	subs_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 12, 14))
	_split.add_child(subs_panel)

	var subs_vbox := VBoxContainer.new()
	subs_vbox.add_theme_constant_override("separation", 8)
	subs_panel.add_child(subs_vbox)

	var subs_head := HBoxContainer.new()
	subs_head.add_theme_constant_override("separation", 6)
	subs_vbox.add_child(subs_head)

	_subs_tab_btn = BenchTabButton.new()
	_subs_tab_btn.target_reserves = false
	_subs_tab_btn.text = "Subs"
	_subs_tab_btn.icon = ResourceLoader.load("res://assets/icons/icon_subs.png") as Texture2D
	_subs_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subs_tab_btn.pressed.connect(func() -> void: _showing_reserves = false; _refresh_bench())
	subs_head.add_child(_subs_tab_btn)

	_reserves_tab_btn = BenchTabButton.new()
	_reserves_tab_btn.target_reserves = true
	_reserves_tab_btn.text = "Reserves"
	_reserves_tab_btn.icon = ResourceLoader.load("res://assets/icons/icon_reserves.png") as Texture2D
	_reserves_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reserves_tab_btn.pressed.connect(func() -> void: _showing_reserves = true; _refresh_bench())
	subs_head.add_child(_reserves_tab_btn)

	subs_head.add_child(_make_info_icon(
		"Squad & bench controls",
		"[color=#EEF1EF]Drag to pitch:[/color] Drop any Sub or Reserve onto a pitch slot to start them.\n" +
		"[color=#EEF1EF]Manage subs:[/color] Drag a player onto the [color=#4CC38A]Subs[/color] or [color=#4CC38A]Reserves[/color] tab to swap lists.\n" +
		"[color=#EEF1EF]Inspect player:[/color] Click any card to view full stats & live league record."
	))

	_bench_scroll = ScrollContainer.new()
	_bench_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bench_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bench_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	subs_vbox.add_child(_bench_scroll)

	var subs_margin := MarginContainer.new()
	subs_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subs_margin.add_theme_constant_override("margin_right", 8)
	_bench_scroll.add_child(subs_margin)

	_bench_list = GridContainer.new()
	_bench_list.columns = 2
	_bench_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bench_list.add_theme_constant_override("h_separation", 8)
	_bench_list.add_theme_constant_override("v_separation", 8)
	subs_margin.add_child(_bench_list)

	_reserves_pager = HBoxContainer.new()
	_reserves_pager.visible = false
	_reserves_pager.alignment = BoxContainer.ALIGNMENT_CENTER
	_reserves_pager.add_theme_constant_override("separation", 8)
	subs_vbox.add_child(_reserves_pager)

	_res_prev_btn = Button.new()
	_res_prev_btn.text = "<"
	_res_prev_btn.custom_minimum_size = Vector2(36, 30)
	UiTheme.style_secondary_button(_res_prev_btn, 30)
	_res_prev_btn.pressed.connect(func() -> void:
		if _reserves_page > 0:
			_reserves_page -= 1
			_refresh_bench()
			_bench_scroll.scroll_vertical = 0
	)
	_reserves_pager.add_child(_res_prev_btn)

	_res_page_lbl = Label.new()
	_res_page_lbl.text = "1 / 1"
	_res_page_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_res_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_page_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_res_page_lbl.add_theme_font_size_override("font_size", 14)
	_res_page_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	_reserves_pager.add_child(_res_page_lbl)

	_res_next_btn = Button.new()
	_res_next_btn.text = ">"
	_res_next_btn.custom_minimum_size = Vector2(36, 30)
	UiTheme.style_secondary_button(_res_next_btn, 30)
	_res_next_btn.pressed.connect(func() -> void:
		if _reserves_page < _reserves_total_pages - 1:
			_reserves_page += 1
			_refresh_bench()
			_bench_scroll.scroll_vertical = 0
	)
	_reserves_pager.add_child(_res_next_btn)

	# MIDDLE: 7v7 PITCH
	var pitch_frame := PanelContainer.new()
	pitch_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch_frame.size_flags_stretch_ratio = 1.45
	pitch_frame.clip_contents = true
	pitch_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.TURF_BG, 16, 0, 0, UiTheme.TURF_LINE, 1))
	_split.add_child(pitch_frame)

	var pitch_host := Control.new()
	pitch_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch_frame.add_child(pitch_host)

	var backdrop := TacticalPitchBackdrop.new()
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch_host.add_child(backdrop)

	_pitch_canvas = Control.new()
	_pitch_canvas.anchor_right = 1.0
	_pitch_canvas.anchor_bottom = 1.0
	_pitch_canvas.clip_contents = true
	_pitch_canvas.resized.connect(func() -> void:
		backdrop.queue_redraw()
		_refresh_pitch_nodes()
	)
	pitch_host.add_child(_pitch_canvas)

	# RIGHT: TACTICAL CLIPBOARD
	var tactics_panel := PanelContainer.new()
	tactics_panel.custom_minimum_size = Vector2(360, 0)
	tactics_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tactics_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tactics_panel.size_flags_stretch_ratio = 1.1
	tactics_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 16, 16))
	_split.add_child(tactics_panel)

	var t_scroll := ScrollContainer.new()
	t_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tactics_panel.add_child(t_scroll)

	var t_margin := MarginContainer.new()
	t_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_margin.add_theme_constant_override("margin_right", 12)
	t_scroll.add_child(t_margin)

	var t_vbox := VBoxContainer.new()
	t_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_vbox.add_theme_constant_override("separation", 6)
	t_margin.add_child(t_vbox)

	var t_head_row := HBoxContainer.new()
	t_head_row.add_theme_constant_override("separation", 8)
	t_vbox.add_child(t_head_row)

	var t_head := Label.new()
	t_head.text = "Tactical clipboard"
	t_head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_head.add_theme_font_size_override("font_size", 22)
	t_head.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	t_head_row.add_child(t_head)

	t_head_row.add_child(_make_info_icon(
		"Anti-meta tactics",
		"Every tactical lever has both a [color=#4CC38A]counter[/color] and a [color=#D9A441]physical trade-off[/color].\n\nScout your opponent and adjust before kick-off — there is no single unbeatable meta."
	))

	_style_select = _add_dropdown_row(t_vbox, "style", "Play style",
		["Passing game", "Counter attack", "Wing play", "Long ball", "Shoot on sight"],
		"[color=#EEF1EF]Passing game:[/color] Beats Deep blocks & Long ball.\n[color=#EEF1EF]Counter attack:[/color] Punishes High lines & Wing play.\n[color=#EEF1EF]Wing play:[/color] Stretches narrow central formations.\n[color=#EEF1EF]Long ball:[/color] Bypasses High Pressing traps.\n[color=#EEF1EF]Shoot on sight:[/color] Tests weaker GKs from range.")
	_att_line_select = _add_dropdown_row(t_vbox, "attack", "Attack line",
		["Hold position", "Push forward", "Drop deep"],
		"Controls where forwards position out of possession.\n\n[color=#4CC38A]Push forward:[/color] Higher goal threat.\n[color=#D9A441]Drop deep:[/color] Helps midfield, extra stamina drain.")
	_mid_line_select = _add_dropdown_row(t_vbox, "midfield", "Midfield line",
		["Hold position", "Push forward", "Drop deep"],
		"[color=#4CC38A]Push forward:[/color] Supports attacks (+stamina).\n[color=#4CC38A]Drop deep:[/color] Shields defense against counters.")
	_def_line_select = _add_dropdown_row(t_vbox, "defense", "Defense line",
		["Hold position", "Push forward", "Drop deep"],
		"[color=#4CC38A]Push forward:[/color] Midfield overloads.\n[color=#E5484D]Risk:[/color] Space behind for Counter & Long Ball.")
	_marking_select = _add_dropdown_row(t_vbox, "marking", "Marking",
		["Zonal marking", "Man marking"],
		"[color=#EEF1EF]Zonal:[/color] Compact shape vs Passing.\n[color=#EEF1EF]Man:[/color] Shuts down stars, pulled out of shape by movement.")
	_tackling_select = _add_dropdown_row(t_vbox, "tackling", "Tackling",
		["Careful", "Normal", "Aggressive", "Reckless"],
		"Higher tackling wins more duels but raises foul & card risk vs Referee Strictness (1–5).")

	t_vbox.add_child(UiTheme.make_chalk_rule())

	var p_res: Dictionary = _add_slider_row(t_vbox, "pressing", "Pressing", "How aggressively defenders close down the carrier.")
	_pressing_slider = p_res["slider"] as HSlider; _pressing_val = p_res["label"] as Label
	var m_res: Dictionary = _add_slider_row(t_vbox, "mentality", "Mentality", "0 Park bus · 50 Balanced · 100 All-out attack.")
	_mentality_slider = m_res["slider"] as HSlider; _mentality_val = m_res["label"] as Label
	var t_res: Dictionary = _add_slider_row(t_vbox, "tempo", "Tempo", "Controls pass speed and transition urgency.")
	_tempo_slider = t_res["slider"] as HSlider; _tempo_val = t_res["label"] as Label

	t_vbox.add_child(UiTheme.make_chalk_rule())

	var analyzer_row := HBoxContainer.new()
	analyzer_row.add_theme_constant_override("separation", 6)
	t_vbox.add_child(analyzer_row)
	var analyzer_title := Label.new()
	analyzer_title.text = "Trade-off analyzer"
	analyzer_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	analyzer_title.add_theme_font_size_override("font_size", 18)
	analyzer_title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	analyzer_row.add_child(analyzer_title)
	analyzer_row.add_child(_make_info_icon("Trade-off analyzer", "Live breakdown of strengths, vulnerabilities, stamina drain, and card risk."))

	_trade_off_box = RichTextLabel.new()
	_trade_off_box.bbcode_enabled = true
	_trade_off_box.fit_content = true
	_trade_off_box.scroll_active = false
	_trade_off_box.add_theme_font_size_override("normal_font_size", 16)
	_trade_off_box.add_theme_color_override("default_color", UiTheme.TEXT_SECONDARY)
	t_vbox.add_child(_trade_off_box)

	_player_modal = PlayerDetailModal.new()
	add_child(_player_modal)


static func _make_icon(icon_name: String, tint: Color, px_size: int = 16) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D
	tr.custom_minimum_size = Vector2(px_size, px_size)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func _make_info_icon(title_text: String, body_bbcode: String) -> Control:
	var wrap := InfoPopoverBadge.new()
	wrap.title_text = title_text
	wrap.body_bbcode = body_bbcode
	wrap.custom_minimum_size = Vector2(20, 20)
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.tooltip_text = title_text
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.mouse_default_cursor_shape = Control.CURSOR_HELP
	var icon := _make_icon("info", UiTheme.TEXT_MUTED, 14)
	wrap.add_child(icon)
	wrap.mouse_entered.connect(func() -> void: icon.modulate = UiTheme.ACCENT)
	wrap.mouse_exited.connect(func() -> void: icon.modulate = UiTheme.TEXT_MUTED)
	return wrap


func _add_dropdown_row(parent: VBoxContainer, icon_name: String, label_text: String, items: Array[String], tooltip_bbcode: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	row.add_child(_make_icon(icon_name, UiTheme.TEXT_SECONDARY, 16))
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(96, 0)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	row.add_child(lbl)
	row.add_child(_make_info_icon(label_text, tooltip_bbcode))
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		opt.add_item(item)
	UiTheme.style_dropdown(opt, 32)
	opt.item_selected.connect(func(_i: int) -> void: _push_tactics_from_ui())
	row.add_child(opt)
	return opt


func _add_slider_row(parent: VBoxContainer, icon_name: String, label_text: String, tooltip_bbcode: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	row.add_child(_make_icon(icon_name, UiTheme.TEXT_SECONDARY, 16))
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(72, 0)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	row.add_child(lbl)
	row.add_child(_make_info_icon(label_text, tooltip_bbcode))

	var minus_btn := Button.new()
	minus_btn.text = "-"
	minus_btn.custom_minimum_size = Vector2(28, 28)
	UiTheme.style_secondary_button(minus_btn, 28)
	row.add_child(minus_btn)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(_v: float) -> void: _push_tactics_from_ui())
	row.add_child(slider)

	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(28, 28)
	UiTheme.style_secondary_button(plus_btn, 28)
	row.add_child(plus_btn)

	minus_btn.pressed.connect(func() -> void: slider.value = maxf(0.0, slider.value - 10.0))
	plus_btn.pressed.connect(func() -> void: slider.value = minf(100.0, slider.value + 10.0))

	var val := Label.new()
	val.text = "55"
	val.custom_minimum_size = Vector2(32, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val.add_theme_font_size_override("font_size", 16)
	val.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	row.add_child(val)
	return {"slider": slider, "label": val}


func _on_formation_selected(idx: int) -> void:
	if _suppress_callbacks:
		return
	var formations: Array[Dictionary] = MatchFormatConfig.get_formations()
	if idx >= 0 and idx < formations.size():
		SquadManager.set_formation(str(formations[idx]["id"]))


func _push_tactics_from_ui() -> void:
	if _suppress_callbacks:
		return
	var t: TacticsConfig = SquadManager.tactics
	t.style = _style_select.selected
	t.attack_line = _att_line_select.selected
	t.midfield_line = _mid_line_select.selected
	t.defense_line = _def_line_select.selected
	t.marking = _marking_select.selected
	t.tackling = _tackling_select.selected
	t.pressing = int(_pressing_slider.value)
	t.mentality = int(_mentality_slider.value)
	t.tempo = int(_tempo_slider.value)
	SquadManager.notify_tactics_changed()


func refresh_all() -> void:
	_dirty = false
	var t: TacticsConfig = SquadManager.tactics
	var form: Dictionary = SquadManager.get_current_formation()

	_suppress_callbacks = true
	_formation_select.clear()
	var formations: Array[Dictionary] = MatchFormatConfig.get_formations()
	var form_idx: int = 0
	for i in range(formations.size()):
		_formation_select.add_item(str(formations[i]["name"]))
		if str(formations[i]["id"]) == str(form["id"]):
			form_idx = i
	_formation_select.selected = form_idx

	_style_select.selected = t.style
	_att_line_select.selected = t.attack_line
	_mid_line_select.selected = t.midfield_line
	_def_line_select.selected = t.defense_line
	_marking_select.selected = t.marking
	_tackling_select.selected = t.tackling

	_pressing_slider.value = t.pressing
	_mentality_slider.value = t.mentality
	_tempo_slider.value = t.tempo
	_pressing_val.text = str(t.pressing)
	_mentality_val.text = str(t.mentality)
	_tempo_val.text = str(t.tempo)
	_suppress_callbacks = false

	var summary_data: Dictionary = SquadManager.compute_team_summary()
	var slot_count: int = (form["slots"] as Array).size()
	var shape_tag: String = "Custom" if SquadManager.has_custom_shape else str(form["name"])
	_reset_shape_btn.visible = SquadManager.has_custom_shape
	_team_summary_label.text = "Team OVR %d · %d/%d fit · %s" % [
		int(summary_data["team_ovr"]), int(summary_data["natural_fits"]), slot_count, shape_tag
	]

	var trade: Dictionary = t.evaluate_trade_offs()
	_trade_off_box.text = (
		"[color=#4CC38A]Strong vs:[/color] %s\n" % str(trade["strong_against"]) +
		"[color=#E5484D]Vulnerable to:[/color] %s\n" % str(trade["vulnerable_to"]) +
		"[color=#EEF1EF]Stamina drain:[/color] ~%d%% per match\n" % int(trade["stamina_drain"]) +
		"[color=#EEF1EF]Discipline:[/color] %s\n\n" % str(trade["card_risk"]) +
		"[color=#A3ACA7]%s[/color]" % str(trade["balance_note"])
	)
	_refresh_pitch_nodes()
	_refresh_bench()


func _create_mini_card_drag_preview(player: CharacterData) -> Control:
	var rarity_col: Color = UiTheme.get_rarity_accent(player.rarity)
	var surface_col: Color = UiTheme.get_rarity_card_surface(player.rarity)
	var preview := PanelContainer.new()
	preview.custom_minimum_size = SQUAD_CARD_SIZE
	preview.size = SQUAD_CARD_SIZE
	preview.clip_contents = true
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_theme_stylebox_override("panel", UiTheme.make_panel(surface_col, 12, 0, 0, rarity_col, 2))
	_populate_efootball_card(preview, player, CharacterEnums.position_to_str(player.position), player.overall, rarity_col.lightened(0.22), false, false, -1)
	return preview


func _populate_efootball_card(
	container: PanelContainer,
	player: CharacterData,
	pos_label_text: String,
	display_ovr: int,
	pos_color: Color,
	out_of_pos: bool,
	animate_sprite: bool,
	role_style_badge: int = -1
) -> void:
	var root := Control.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(root)

	if player == null:
		var empty_lbl := Label.new()
		empty_lbl.text = "%s\nEmpty" % pos_label_text
		empty_lbl.anchor_right = 1.0
		empty_lbl.anchor_bottom = 1.0
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		root.add_child(empty_lbl)
		return

	var body := HBoxContainer.new()
	body.anchor_right = 1.0
	body.anchor_bottom = 1.0
	body.offset_left = 6
	body.offset_top = 4
	body.offset_right = -2
	body.offset_bottom = -19
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)

	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(38, 0)
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_theme_constant_override("separation", -3)
	body.add_child(rail)

	var shirt_num: int = SquadManager.get_jersey_number(player)
	var pos_lbl := Label.new()
	pos_lbl.text = "%s #%d" % [pos_label_text, shirt_num]
	pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pos_lbl.add_theme_font_size_override("font_size", 13)
	pos_lbl.add_theme_color_override("font_color", pos_color)
	rail.add_child(pos_lbl)

	var ovr_lbl := Label.new()
	ovr_lbl.text = str(display_ovr)
	ovr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_display_font(ovr_lbl, 27)
	ovr_lbl.add_theme_color_override("font_color", UiTheme.WARNING if out_of_pos else UiTheme.TEXT_PRIMARY)
	rail.add_child(ovr_lbl)

	var flag_wrap := CenterContainer.new()
	flag_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag_wrap.add_child(UiTheme.make_flag_icon(player.nationality_code))
	rail.add_child(flag_wrap)

	var portrait_wrap := CenterContainer.new()
	portrait_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_wrap.clip_contents = true
	portrait_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(portrait_wrap)

	var vpc := SubViewportContainer.new()
	vpc.custom_minimum_size = Vector2(68, 74)
	vpc.stretch = false
	vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_wrap.add_child(vpc)

	var vp := SubViewport.new()
	vp.size = Vector2i(68, 74)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	vpc.add_child(vp)

	var rend := _renderer_scene.instantiate() as CharacterRenderer
	rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	rend.position = Vector2(34.0, 96.0)
	rend.scale = Vector2(2.0, 2.0)
	rend.enable_idle_animation = animate_sprite
	vp.add_child(rend)
	rend.apply_character(player)

	var name_bg := Panel.new()
	name_bg.anchor_top = 1.0
	name_bg.anchor_right = 1.0
	name_bg.anchor_bottom = 1.0
	name_bg.offset_left = 2
	name_bg.offset_right = -2
	name_bg.offset_top = -21
	name_bg.offset_bottom = -2
	name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ns := StyleBoxFlat.new()
	ns.bg_color = Color(0.04, 0.047, 0.043, 0.88)
	ns.corner_radius_bottom_left = 10
	ns.corner_radius_bottom_right = 10
	name_bg.add_theme_stylebox_override("panel", ns)
	root.add_child(name_bg)

	var parts: PackedStringArray = player.display_name.split(" ")
	var surname: String = parts[parts.size() - 1]
	var name_lbl := Label.new()
	name_lbl.text = (surname + " *") if out_of_pos else surname
	name_lbl.anchor_top = 1.0
	name_lbl.anchor_right = 1.0
	name_lbl.anchor_bottom = 1.0
	name_lbl.offset_left = 6
	name_lbl.offset_right = -6
	name_lbl.offset_top = -21
	name_lbl.offset_bottom = -2
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", UiTheme.WARNING if out_of_pos else UiTheme.TEXT_PRIMARY)
	root.add_child(name_lbl)

	if role_style_badge >= 0:
		var r_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(role_style_badge)
		var r_col: Color = Color.html(r_info.accent_hex)
		var role_pill := PanelContainer.new()
		role_pill.anchor_left = 1.0
		role_pill.anchor_right = 1.0
		role_pill.offset_left = -34
		role_pill.offset_top = 3
		role_pill.offset_right = -3
		role_pill.offset_bottom = 18
		role_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		role_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.03, 0.04, 0.04, 0.88), 4, 3, 0, r_col * Color(1.0, 1.0, 1.0, 0.75), 1))
		var r_lbl := Label.new()
		r_lbl.text = r_info.short_code
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_lbl.add_theme_font_size_override("font_size", 10)
		r_lbl.add_theme_color_override("font_color", r_col)
		role_pill.add_child(r_lbl)
		root.add_child(role_pill)


func _refresh_pitch_nodes() -> void:
	for child in _pitch_canvas.get_children():
		child.queue_free()
	var sz: Vector2 = _pitch_canvas.size
	if sz.x < 64.0 or sz.y < 64.0:
		return

	var active_slots: Array[Dictionary] = SquadManager.get_active_slots()
	var owned_map: Dictionary = {}
	for c in CollectionManager.get_owned_characters():
		owned_map[c.player_id] = c

	for i in range(active_slots.size()):
		var slot_idx: int = i
		var slot: Dictionary = active_slots[i]
		var slot_pos: int = int(slot["position"])
		var slot_label: String = str(slot["label"])
		var norm: Vector2 = slot["normalized_pos"] as Vector2
		var pid: String = SquadManager.starting_slot_player_ids[i] if i < SquadManager.starting_slot_player_ids.size() else ""
		var player: CharacterData = owned_map.get(pid, null) as CharacterData

		var selected: bool = _selected_slot_index == slot_idx
		var natural: bool = player != null and player.position == slot_pos
		var rarity_col: Color = UiTheme.get_rarity_accent(player.rarity) if player != null else UiTheme.TEXT_MUTED
		var surface_col: Color = UiTheme.get_rarity_card_surface(player.rarity) if player != null else UiTheme.BG_DEEP
		var pos_col: Color = UiTheme.TEXT_MUTED if player == null else (UiTheme.ACCENT if natural else UiTheme.WARNING)
		var eff_ovr: int = SquadManager.get_effective_ovr(player, slot_pos) if player != null else 0
		var role_style: int = player.role_style if player != null else -1

		var normal_style: StyleBoxFlat = UiTheme.make_panel(UiTheme.BG_HOVER if selected else surface_col, 12, 0, 0, UiTheme.TEXT_PRIMARY if selected else rarity_col, 2)
		var drop_style: StyleBoxFlat = UiTheme.make_panel(UiTheme.BG_HOVER, 12, 0, 0, UiTheme.ACCENT, 3)

		var chip := PitchSlotChip.new()
		chip.slot_index = slot_idx
		chip.normal_style = normal_style
		chip.drop_hover_style = drop_style
		chip.custom_minimum_size = SQUAD_CARD_SIZE
		chip.size = SQUAD_CARD_SIZE
		chip.clip_contents = true
		chip.position = Vector2(norm.x * sz.x - SQUAD_CARD_SIZE.x * 0.5, norm.y * sz.y - SQUAD_CARD_SIZE.y * 0.5)
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.add_theme_stylebox_override("panel", normal_style)
		if player != null:
			var r_name: String = PlayerRoleCatalog.get_info(player.role_style).name
			chip.tooltip_text = "%s (%s · %s · %s · Age %d)\nEffective OVR in %s: %d\nClick to inspect · Drag to reposition or swap" % [
				player.display_name, CharacterEnums.position_to_str(player.position), r_name,
				CharacterEnums.rarity_to_str(player.rarity), player.age, slot_label, eff_ovr
			]
		else:
			chip.tooltip_text = "Empty %s slot — drag a player from Subs or Reserves here" % slot_label

		_populate_efootball_card(chip, player, slot_label, eff_ovr, pos_col, player != null and not natural, true, role_style)

		chip.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT:
					if mb.pressed:
						_dragging_slot_index = slot_idx
						_dragging_chip = chip
						_drag_pointer_start = _pitch_canvas.get_local_mouse_position()
						_drag_chip_start = chip.position
						_drag_moved = false
						chip.z_index = 10
					elif _dragging_slot_index == slot_idx:
						_finish_chip_drag(slot_idx, chip, sz)
			elif ev is InputEventMouseMotion and _dragging_slot_index == slot_idx and _dragging_chip == chip:
				var delta_pos: Vector2 = _pitch_canvas.get_local_mouse_position() - _drag_pointer_start
				if delta_pos.length() > 6.0:
					_drag_moved = true
				if _drag_moved and slot_idx > 0:
					var next: Vector2 = _drag_chip_start + delta_pos
					chip.position = Vector2(
						clampf(next.x, sz.x * 0.12 - SQUAD_CARD_SIZE.x * 0.5, sz.x * 0.88 - SQUAD_CARD_SIZE.x * 0.5),
						clampf(next.y, sz.y * 0.16 - SQUAD_CARD_SIZE.y * 0.5, sz.y * 0.76 - SQUAD_CARD_SIZE.y * 0.5)
					)
		)
		_pitch_canvas.add_child(chip)


func _finish_chip_drag(slot_idx: int, chip: Control, pitch_size: Vector2) -> void:
	chip.z_index = 0
	var moved: bool = _drag_moved
	_dragging_slot_index = -1
	_dragging_chip = null
	_drag_moved = false

	if not moved:
		if slot_idx >= 0 and slot_idx < SquadManager.starting_slot_player_ids.size():
			var pid: String = SquadManager.starting_slot_player_ids[slot_idx]
			for c in CollectionManager.get_owned_characters():
				if c.player_id == pid:
					_player_modal.open_for_player(c)
					break
		return

	var drop_center: Vector2 = chip.position + SQUAD_CARD_SIZE * 0.5
	var active_slots: Array[Dictionary] = SquadManager.get_active_slots()
	for i in range(active_slots.size()):
		if i == slot_idx:
			continue
		var norm: Vector2 = active_slots[i]["normalized_pos"] as Vector2
		var other_center := Vector2(norm.x * pitch_size.x, norm.y * pitch_size.y)
		if drop_center.distance_to(other_center) < 46.0:
			SquadManager.swap_slots(slot_idx, i)
			return
	if slot_idx > 0 and pitch_size.x > 0.0 and pitch_size.y > 0.0:
		SquadManager.move_slot_position(slot_idx, Vector2(drop_center.x / pitch_size.x, drop_center.y / pitch_size.y))


func _refresh_bench() -> void:
	for child in _bench_list.get_children():
		child.queue_free()

	var starters: Dictionary = {}
	for sid in SquadManager.starting_slot_player_ids:
		starters[sid] = true
	var sub_set: Dictionary = {}
	for sid in SquadManager.sub_player_ids:
		sub_set[sid] = true

	var all_non_starters: Array[CharacterData] = []
	for c in CollectionManager.get_owned_characters():
		if not starters.has(c.player_id):
			all_non_starters.append(c)
	all_non_starters.sort_custom(func(a: CharacterData, b: CharacterData) -> bool: return a.overall > b.overall)

	var subs_list: Array[CharacterData] = []
	var reserves_list: Array[CharacterData] = []
	for c in all_non_starters:
		if sub_set.has(c.player_id):
			subs_list.append(c)
		else:
			reserves_list.append(c)

	_subs_tab_btn.text = "Subs (%d/%d)" % [subs_list.size(), SquadManager.MAX_MATCHDAY_SUBS]
	_reserves_tab_btn.text = "Reserves (%d)" % reserves_list.size()
	UiTheme.style_nav_tab(_subs_tab_btn, not _showing_reserves)
	UiTheme.style_nav_tab(_reserves_tab_btn, _showing_reserves)

	var bench_players: Array[CharacterData] = reserves_list if _showing_reserves else subs_list
	if _showing_reserves and not reserves_list.is_empty():
		_reserves_total_pages = maxi(1, int((reserves_list.size() + RESERVES_PAGE_SIZE - 1) / RESERVES_PAGE_SIZE))
		_reserves_page = clampi(_reserves_page, 0, _reserves_total_pages - 1)
		var s_idx: int = _reserves_page * RESERVES_PAGE_SIZE
		var e_idx: int = mini(reserves_list.size(), s_idx + RESERVES_PAGE_SIZE)
		bench_players = reserves_list.slice(s_idx, e_idx)
		_reserves_pager.visible = _reserves_total_pages > 1
		_res_prev_btn.disabled = _reserves_page <= 0
		_res_next_btn.disabled = _reserves_page >= _reserves_total_pages - 1
		_res_page_lbl.text = "Page %d / %d · %d–%d" % [_reserves_page + 1, _reserves_total_pages, s_idx + 1, e_idx]
	else:
		_reserves_pager.visible = false

	if bench_players.is_empty():
		var empty := Label.new()
		empty.text = "No reserve players yet" if _showing_reserves else "No subs yet — open packs to add bench depth"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 15)
		empty.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		_bench_list.add_child(empty)
		return

	for player in bench_players:
		var rarity_col: Color = UiTheme.get_rarity_accent(player.rarity)
		var surface_col: Color = UiTheme.get_rarity_card_surface(player.rarity)
		var card := BenchPlayerCard.new()
		card.player = player
		card.build_drag_preview = _create_mini_card_drag_preview
		card.clicked = func(p_clicked: CharacterData) -> void: _player_modal.open_for_player(p_clicked)
		card.custom_minimum_size = SQUAD_CARD_SIZE
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.clip_contents = true
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.tooltip_text = "%s (%s · %s · Age %d)\nClick to inspect · Drag onto a pitch slot or Subs/Reserves tab" % [
			player.display_name, CharacterEnums.position_to_str(player.position),
			CharacterEnums.rarity_to_str(player.rarity), player.age
		]
		card.add_theme_stylebox_override("panel", UiTheme.make_panel(surface_col, 12, 0, 0, rarity_col, 2))
		_populate_efootball_card(card, player, CharacterEnums.position_to_str(player.position), player.overall, rarity_col.lightened(0.22), false, false, player.role_style)
		_bench_list.add_child(card)
