class_name SquadTacticsView
extends Control

## Interactive 7v7 Squad Builder backed by res://scenes/views/SquadTacticsView.tscn.
## Preserves drag-and-drop custom formations, bench-to-pitch swaps, paginated Reserves,
## eFootball bust cards, and live OSM Tactical Clipboard.

signal open_club_designer_requested

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const RESERVES_PAGE_SIZE: int = 8
const SQUAD_CARD_SIZE: Vector2 = Vector2(118.0, 98.0)


class BenchPlayerCard extends PanelContainer:
	const HOLD_TO_DRAG_MS: int = 180
	const MOVE_CANCEL_PX: float = 14.0
	var player: CharacterData
	var build_drag_preview: Callable
	var clicked: Callable
	var on_drag_begin: Callable
	var _was_dragged: bool = false
	var _press_down: bool = false
	var _hold_armed: bool = false
	var _press_time_ms: int = 0
	var _press_pos: Vector2 = Vector2.ZERO

	func _ready() -> void:
		set_process(false)

	func _process(_delta: float) -> void:
		if not _press_down:
			set_process(false)
			return
		if not _hold_armed and (Time.get_ticks_msec() - _press_time_ms) >= HOLD_TO_DRAG_MS:
			_hold_armed = true
			pivot_offset = size * 0.5
			scale = Vector2(1.05, 1.05)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_was_dragged = false
					_press_down = true
					_hold_armed = false
					_press_time_ms = Time.get_ticks_msec()
					_press_pos = mb.global_position
					set_process(true)
				else:
					var dist: float = mb.global_position.distance_to(_press_pos)
					_press_down = false
					_hold_armed = false
					set_process(false)
					scale = Vector2.ONE
					if not _was_dragged and not get_viewport().gui_is_dragging() and dist < MOVE_CANCEL_PX:
						if clicked.is_valid():
							clicked.call(player)
		elif event is InputEventMouseMotion and _press_down and not _was_dragged:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			var moved: float = mm.global_position.distance_to(_press_pos)
			if not _hold_armed:
				if moved > MOVE_CANCEL_PX:
					_press_down = false
					set_process(false)
			elif moved > 6.0:
				_begin_force_drag()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		return null

	func _begin_force_drag() -> void:
		_was_dragged = true
		_press_down = false
		_hold_armed = false
		set_process(false)
		scale = Vector2.ONE
		if on_drag_begin.is_valid():
			on_drag_begin.call()
		var wrap := Control.new()
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if build_drag_preview.is_valid():
			var preview_card: Control = build_drag_preview.call(player) as Control
			var sz: Vector2 = preview_card.custom_minimum_size
			if sz == Vector2.ZERO:
				sz = Vector2(118.0, 98.0)
			preview_card.size = sz
			preview_card.position = -sz * 0.5
			preview_card.modulate = Color(1.0, 1.0, 1.0, 0.92)
			wrap.add_child(preview_card)
		modulate = Color(1.0, 1.0, 1.0, 0.35)
		force_drag(player.player_id, wrap)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			modulate = Color.WHITE
			scale = Vector2.ONE
			_press_down = false
			_hold_armed = false
			set_process(false)


class PitchSlotChip extends PanelContainer:
	var slot_index: int = 0
	var normal_style: StyleBoxFlat
	var drop_hover_style: StyleBoxFlat
	var _drop_hovering: bool = false

	func _ready() -> void:
		set_process(false)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		var valid: bool = typeof(data) == TYPE_STRING and not str(data).is_empty()
		if valid and not _drop_hovering and drop_hover_style != null:
			_drop_hovering = true
			add_theme_stylebox_override("panel", drop_hover_style)
			set_process(true)
		return valid

	func _process(_delta: float) -> void:
		if not _drop_hovering:
			set_process(false)
			return
		if not get_viewport().gui_is_dragging() or not get_global_rect().has_point(get_global_mouse_position()):
			_clear_hover()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			_clear_hover()

	func _clear_hover() -> void:
		if not _drop_hovering:
			return
		_drop_hovering = false
		set_process(false)
		if normal_style != null:
			add_theme_stylebox_override("panel", normal_style)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		_clear_hover()
		var pid: String = str(data)
		if not pid.is_empty():
			SquadManager.assign_player_to_slot(slot_index, pid)


var _renderer_scene: PackedScene

@onready var _formation_select: OptionButton = %FormationSelect
@onready var _auto_pick_btn: Button = %AutoPickButton
@onready var _kit_badge_btn: Button = %KitBadgeButton
@onready var _reset_shape_btn: Button = %ResetShapeButton
@onready var _team_summary_label: Label = %TeamSummaryLabel
@onready var _subs_drawer: PanelContainer = %SubsPanel
@onready var _tactics_drawer: PanelContainer = %TacticsPanel
@onready var _toggle_bench_btn: Button = %ToggleBenchButton
@onready var _toggle_tactics_btn: Button = %ToggleTacticsButton
@onready var _close_bench_btn: Button = %CloseBenchButton
@onready var _close_tactics_btn: Button = %CloseTacticsButton
@onready var _pitch_aspect: AspectRatioContainer = %PitchAspect
@onready var _pitch_backdrop: TacticalPitchBackdrop = %TacticalPitchBackdrop
@onready var _pitch_canvas: Control = %PitchCanvas
@onready var _bench_list: GridContainer = %BenchList
@onready var _bench_info: Control = $RootVBox/StageHost/SubsPanel/SubsVBox/SubsHead/BenchInfo
@onready var _bench_margin: MarginContainer = $RootVBox/StageHost/SubsPanel/SubsVBox/BenchScroll/BenchMargin
@onready var _subs_tab_btn: BenchTabButton = %SubsTabButton
@onready var _reserves_tab_btn: BenchTabButton = %ReservesTabButton
@onready var _bench_scroll: ScrollContainer = %BenchScroll
@onready var _reserves_pager: HBoxContainer = %ReservesPager
@onready var _res_prev_btn: Button = %ResPrevButton
@onready var _res_next_btn: Button = %ResNextButton
@onready var _res_page_lbl: Label = %ResPageLabel
@onready var _player_modal: PlayerDetailModal = %PlayerDetailModal

@onready var _style_select: OptionButton = %StyleSelect
@onready var _att_line_select: OptionButton = %AttLineSelect
@onready var _mid_line_select: OptionButton = %MidLineSelect
@onready var _def_line_select: OptionButton = %DefLineSelect
@onready var _marking_select: OptionButton = %MarkingSelect
@onready var _tackling_select: OptionButton = %TacklingSelect

@onready var _pressing_slider: HSlider = %PressingSlider
@onready var _pressing_val: Label = %PressingVal
@onready var _press_minus: Button = %PressMinus
@onready var _press_plus: Button = %PressPlus

@onready var _mentality_slider: HSlider = %MentalitySlider
@onready var _mentality_val: Label = %MentalityVal
@onready var _ment_minus: Button = %MentMinus
@onready var _ment_plus: Button = %MentPlus

@onready var _tempo_slider: HSlider = %TempoSlider
@onready var _tempo_val: Label = %TempoVal
@onready var _tempo_minus: Button = %TempoMinus
@onready var _tempo_plus: Button = %TempoPlus

@onready var _trade_off_box: RichTextLabel = %TradeOffBox

var _showing_reserves: bool = false
var _reserves_page: int = 0
var _reserves_total_pages: int = 1
var _selected_slot_index: int = -1
var _dragging_slot_index: int = -1
var _dragging_chip: Control = null
var _drag_pointer_start: Vector2 = Vector2.ZERO
var _drag_chip_start: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _suppress_callbacks: bool = false
var _dirty: bool = true
var _is_docked: bool = false
var _dock_mode_init: bool = false
var _showing_roles_tab: bool = false
var _tac_tab_btn: Button
var _roles_tab_btn: Button
var _tactics_content_rows: Array[Control] = []
var _roles_section: VBoxContainer
var _role_selects: Dictionary = {} # role_key -> OptionButton
var _role_option_ids: Dictionary = {} # role_key -> Array[String]


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_wire_controls()
	SquadManager.changed.connect(_on_squad_changed)
	CollectionManager.changed_detailed.connect(_on_collection_changed)
	_dirty = true


func _exit_tree() -> void:
	if SquadManager.changed.is_connected(_on_squad_changed):
		SquadManager.changed.disconnect(_on_squad_changed)
	if CollectionManager.changed_detailed.is_connected(_on_collection_changed):
		CollectionManager.changed_detailed.disconnect(_on_collection_changed)


func _wire_controls() -> void:
	_formation_select.item_selected.connect(_on_formation_selected)
	_auto_pick_btn.pressed.connect(func() -> void: AudioManager.play_click(); SquadManager.auto_pick_best_lineup())
	_toggle_bench_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_subs_drawer.visible = not _subs_drawer.visible
		if _subs_drawer.visible: _tactics_drawer.visible = false
	)
	_toggle_tactics_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_tactics_drawer.visible = not _tactics_drawer.visible
		if _tactics_drawer.visible: _subs_drawer.visible = false
	)
	_close_bench_btn.pressed.connect(func() -> void: AudioManager.play_click(); _subs_drawer.visible = false)
	_close_tactics_btn.pressed.connect(func() -> void: AudioManager.play_click(); _tactics_drawer.visible = false)
	_kit_badge_btn.pressed.connect(func() -> void: open_club_designer_requested.emit())
	_reset_shape_btn.pressed.connect(func() -> void: SquadManager.reset_custom_formation())

	resized.connect(_apply_dock_layout)
	_apply_dock_layout.call_deferred()
	_pitch_canvas.resized.connect(func() -> void:
		_pitch_backdrop.queue_redraw()
		_refresh_pitch_nodes()
	)

	_subs_tab_btn.pressed.connect(func() -> void: _showing_reserves = false; _refresh_bench())
	_reserves_tab_btn.pressed.connect(func() -> void: _showing_reserves = true; _refresh_bench())
	_res_prev_btn.pressed.connect(func() -> void:
		if _reserves_page > 0:
			_reserves_page -= 1
			_refresh_bench()
			_bench_scroll.scroll_vertical = 0
	)
	_res_next_btn.pressed.connect(func() -> void:
		if _reserves_page < _reserves_total_pages - 1:
			_reserves_page += 1
			_refresh_bench()
			_bench_scroll.scroll_vertical = 0
	)

	for opt in [_style_select, _att_line_select, _mid_line_select, _def_line_select, _marking_select, _tackling_select]:
		opt.item_selected.connect(func(_i: int) -> void: _push_tactics_from_ui())

	for sl in [_pressing_slider, _mentality_slider, _tempo_slider]:
		sl.value_changed.connect(func(_v: float) -> void: _push_tactics_from_ui())

	_press_minus.pressed.connect(func() -> void: _pressing_slider.value = maxf(0.0, _pressing_slider.value - 10.0))
	_press_plus.pressed.connect(func() -> void: _pressing_slider.value = minf(100.0, _pressing_slider.value + 10.0))
	_ment_minus.pressed.connect(func() -> void: _mentality_slider.value = maxf(0.0, _mentality_slider.value - 10.0))
	_ment_plus.pressed.connect(func() -> void: _mentality_slider.value = minf(100.0, _mentality_slider.value + 10.0))
	_tempo_minus.pressed.connect(func() -> void: _tempo_slider.value = maxf(0.0, _tempo_slider.value - 10.0))
	_tempo_plus.pressed.connect(func() -> void: _tempo_slider.value = minf(100.0, _tempo_slider.value + 10.0))

	_build_roles_tab_ui()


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
	_refresh_roles_ui()


func _build_roles_tab_ui() -> void:
	var tac_vbox: VBoxContainer = _style_select.get_parent().get_parent() as VBoxContainer
	if tac_vbox == null or _roles_section != null:
		return
	# Collect existing tactics rows (everything after HeadRow)
	for i in range(1, tac_vbox.get_child_count()):
		var ch: Control = tac_vbox.get_child(i) as Control
		if ch != null:
			_tactics_content_rows.append(ch)

	# Insert sleek Tactics | Set pieces & roles tab switcher right below HeadRow
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	_tac_tab_btn = Button.new()
	_tac_tab_btn.text = "Tactics"
	_tac_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tac_tab_btn.custom_minimum_size = Vector2(0, 38)
	_tac_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tac_tab_btn.pressed.connect(func() -> void: AudioManager.play_click(); _set_right_panel_tab(false))
	tab_row.add_child(_tac_tab_btn)

	_roles_tab_btn = Button.new()
	_roles_tab_btn.text = "Roles & SP"
	_roles_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roles_tab_btn.custom_minimum_size = Vector2(0, 38)
	_roles_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_roles_tab_btn.pressed.connect(func() -> void: AudioManager.play_click(); _set_right_panel_tab(true))
	tab_row.add_child(_roles_tab_btn)
	tac_vbox.add_child(tab_row)
	tac_vbox.move_child(tab_row, 1)

	# Build 8 specialist role rows + Auto-assign button
	_roles_section = VBoxContainer.new()
	_roles_section.visible = false
	_roles_section.add_theme_constant_override("separation", 6)
	tac_vbox.add_child(_roles_section)

	var top_note := HBoxContainer.new()
	top_note.add_theme_constant_override("separation", 6)
	var note_lbl := Label.new()
	note_lbl.text = "8 specialist takers"
	note_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_lbl.add_theme_font_size_override("font_size", 16)
	note_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	top_note.add_child(note_lbl)
	var auto_btn := Button.new()
	auto_btn.text = "Auto-assign"
	auto_btn.custom_minimum_size = Vector2(96, 34)
	auto_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiTheme.style_secondary_button(auto_btn, 34)
	auto_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		SquadManager.auto_assign_specialist_roles(true)
	)
	top_note.add_child(auto_btn)
	_roles_section.add_child(top_note)

	for rkey in SquadManager.SPECIALIST_ROLE_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.text = str(SquadManager.SPECIALIST_ROLE_LABELS[rkey])
		lbl.custom_minimum_size = Vector2(124, 0)
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		row.add_child(lbl)

		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.custom_minimum_size = Vector2(0, 38)
		opt.clip_text = true
		opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cap_key: String = rkey
		opt.item_selected.connect(func(idx: int) -> void:
			if _suppress_callbacks: return
			var ids: Array = _role_option_ids.get(cap_key, [])
			if idx >= 0 and idx < ids.size():
				SquadManager.set_specialist_role(cap_key, str(ids[idx]))
		)
		row.add_child(opt)
		_role_selects[rkey] = opt
		_roles_section.add_child(row)

	var gk_rule := Label.new()
	gk_rule.text = "Smart GK override: GK auto-takes own-half FKs when spot is close to goal, late while trailing (75'+), high mentality (75+), or slow passing buildup."
	gk_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gk_rule.add_theme_font_size_override("font_size", 14)
	gk_rule.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_roles_section.add_child(gk_rule)

	_set_right_panel_tab(false)


func _set_right_panel_tab(show_roles: bool) -> void:
	_showing_roles_tab = show_roles
	for c in _tactics_content_rows:
		c.visible = not show_roles
	if _roles_section != null:
		_roles_section.visible = show_roles
	if _tac_tab_btn != null:
		_tac_tab_btn.theme_type_variation = &"NavTabActiveButton" if not show_roles else &"NavTabButton"
	if _roles_tab_btn != null:
		_roles_tab_btn.theme_type_variation = &"NavTabActiveButton" if show_roles else &"NavTabButton"
	if show_roles:
		_refresh_roles_ui()


func _refresh_roles_ui() -> void:
	if _role_selects.is_empty():
		return
	var owned_map: Dictionary = {}
	for c in CollectionManager.get_owned_characters():
		owned_map[c.player_id] = c
	var slots: Array[Dictionary] = SquadManager.get_active_slots()
	var starters: Array[Dictionary] = []
	for i in range(mini(slots.size(), SquadManager.starting_slot_player_ids.size())):
		var pid: String = SquadManager.starting_slot_player_ids[i]
		if owned_map.has(pid):
			starters.append({"id": pid, "player": owned_map[pid] as CharacterData, "slot": slots[i]})

	_suppress_callbacks = true
	for rkey in SquadManager.SPECIALIST_ROLE_KEYS:
		var opt: OptionButton = _role_selects[rkey] as OptionButton
		if opt == null: continue
		opt.clear()
		var ids: Array[String] = []
		var cur_id: String = SquadManager.get_specialist_role(rkey)
		var sel_idx: int = 0
		for e in starters:
			var p: CharacterData = e["player"] as CharacterData
			var sp: int = int((e["slot"] as Dictionary)["position"])
			# Restrict outfield roles away from GK except captain
			if rkey != "captain" and sp == CharacterEnums.PlayerPosition.GK and starters.size() > 1:
				continue
			var num: int = SquadManager.get_jersey_number(p)
			var parts: PackedStringArray = p.display_name.split(" ")
			var sur: String = parts[parts.size() - 1]
			var stat_tag: String = ("SHO %d" % p.shooting) if rkey in ["penalty", "fk_short"] else (("OVR %d" % p.overall) if rkey == "captain" else ("PAS %d" % p.passing))
			opt.add_item("#%d %s (%s)" % [num, sur, stat_tag])
			ids.append(str(e["id"]))
			if str(e["id"]) == cur_id:
				sel_idx = ids.size() - 1
		_role_option_ids[rkey] = ids
		if not ids.is_empty():
			opt.selected = sel_idx
	_suppress_callbacks = false


func _apply_dock_layout() -> void:
	if _pitch_aspect == null or _subs_drawer == null or _tactics_drawer == null:
		return
	var w: float = size.x
	if w <= 0.0:
		return
	var want_docked: bool = w >= 1120.0
	var mode_changed: bool = (not _dock_mode_init) or (want_docked != _is_docked)
	_dock_mode_init = true
	_is_docked = want_docked

	_toggle_bench_btn.visible = not _is_docked
	_toggle_tactics_btn.visible = not _is_docked
	_close_bench_btn.visible = not _is_docked
	_close_tactics_btn.visible = not _is_docked

	if _is_docked:
		var left_w: float = clampf(w * 0.135, 166.0, 192.0)
		var right_w: float = clampf(w * 0.265, 342.0, 396.0)
		_subs_drawer.anchor_left = 0.0; _subs_drawer.anchor_right = 0.0
		_subs_drawer.offset_left = 0.0; _subs_drawer.offset_right = left_w
		_subs_drawer.offset_top = 0.0; _subs_drawer.offset_bottom = 0.0
		_subs_drawer.z_index = 10
		_subs_drawer.visible = true
		_subs_drawer.modulate = Color.WHITE
		_subs_drawer.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		if _bench_list != null:
			_bench_list.columns = 1
		if _bench_info != null:
			_bench_info.visible = false
		if _bench_margin != null:
			_bench_margin.add_theme_constant_override("margin_right", 4)
		_subs_tab_btn.icon = null
		_reserves_tab_btn.icon = null

		_tactics_drawer.anchor_left = 1.0; _tactics_drawer.anchor_right = 1.0
		_tactics_drawer.offset_left = -right_w; _tactics_drawer.offset_right = 0.0
		_tactics_drawer.offset_top = 0.0; _tactics_drawer.offset_bottom = 0.0
		_tactics_drawer.z_index = 10
		_tactics_drawer.visible = true

		_pitch_aspect.offset_left = left_w + 12.0
		_pitch_aspect.offset_right = -right_w - 12.0
		if mode_changed:
			_refresh_bench()
	else:
		var tw: float = minf(436.0, maxf(280.0, w - 16.0))
		_subs_drawer.anchor_left = 0.0; _subs_drawer.anchor_right = 0.0
		_subs_drawer.offset_left = 8.0; _subs_drawer.offset_right = minf(304.0, maxf(240.0, w - 16.0))
		_subs_drawer.offset_top = 8.0; _subs_drawer.offset_bottom = -8.0
		_subs_drawer.z_index = 40
		if _bench_list != null:
			_bench_list.columns = 2
		if _bench_info != null:
			_bench_info.visible = true
		if _bench_margin != null:
			_bench_margin.add_theme_constant_override("margin_right", 8)
		_subs_tab_btn.icon = ResourceLoader.load("res://assets/icons/icon_subs.png") as Texture2D
		_reserves_tab_btn.icon = ResourceLoader.load("res://assets/icons/icon_reserves.png") as Texture2D

		_tactics_drawer.anchor_left = 1.0; _tactics_drawer.anchor_right = 1.0
		_tactics_drawer.offset_left = -tw; _tactics_drawer.offset_right = -8.0
		_tactics_drawer.offset_top = 8.0; _tactics_drawer.offset_bottom = -8.0
		_tactics_drawer.z_index = 40

		_pitch_aspect.offset_left = 0.0
		_pitch_aspect.offset_right = 0.0
		if mode_changed:
			_subs_drawer.visible = false
			_tactics_drawer.visible = false
			_refresh_bench()


func _on_bench_drag_begin() -> void:
	if not _is_docked and _subs_drawer != null and _subs_drawer.visible:
		_subs_drawer.modulate = Color(1.0, 1.0, 1.0, 0.12)
		_subs_drawer.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _subs_drawer != null:
		_subs_drawer.modulate = Color.WHITE
		_subs_drawer.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED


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
		empty_lbl.add_theme_font_size_override("font_size", 18)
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
	pos_lbl.add_theme_font_size_override("font_size", 16)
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
	name_lbl.add_theme_font_size_override("font_size", 17)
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
		r_lbl.add_theme_font_size_override("font_size", 13)
		r_lbl.add_theme_color_override("font_color", r_col)
		role_pill.add_child(r_lbl)
		root.add_child(role_pill)

	if player != null and SquadManager.get_specialist_role("captain") == player.player_id:
		var cap_pill := PanelContainer.new()
		cap_pill.anchor_left = 1.0
		cap_pill.anchor_right = 1.0
		cap_pill.offset_left = -22
		cap_pill.offset_top = 20
		cap_pill.offset_right = -3
		cap_pill.offset_bottom = 35
		cap_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(Color.html("#FACC15"), 4, 2, 0, Color.html("#713F12"), 1))
		var cap_lbl := Label.new()
		cap_lbl.text = "C"
		cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap_lbl.add_theme_font_size_override("font_size", 12)
		cap_lbl.add_theme_color_override("font_color", Color.html("#111827"))
		cap_pill.add_child(cap_lbl)
		root.add_child(cap_pill)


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

		var chip_scale: float = clampf(minf(sz.y / 480.0, sz.x / 540.0), 0.62, 1.06)
		var chip := PitchSlotChip.new()
		chip.slot_index = slot_idx
		chip.normal_style = normal_style
		chip.drop_hover_style = drop_style
		chip.custom_minimum_size = SQUAD_CARD_SIZE
		chip.size = SQUAD_CARD_SIZE
		chip.pivot_offset = SQUAD_CARD_SIZE * 0.5
		chip.scale = Vector2(chip_scale, chip_scale)
		chip.clip_contents = true
		chip.position = Vector2(norm.x * sz.x - SQUAD_CARD_SIZE.x * 0.5, norm.y * sz.y - SQUAD_CARD_SIZE.y * 0.5)
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.add_theme_stylebox_override("panel", normal_style)
		if player != null:
			var r_name: String = PlayerRoleCatalog.get_info(player.role_style).name
			chip.tooltip_text = "%s (%s · %s · %s · Age %d)\nEffective OVR in %s: %d\nTap to inspect · Hold & drag onto another slot" % [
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

	_subs_tab_btn.text = ("Subs %d" % subs_list.size()) if _is_docked else ("Subs (%d/%d)" % [subs_list.size(), SquadManager.MAX_MATCHDAY_SUBS])
	_reserves_tab_btn.text = ("Res %d" % reserves_list.size()) if _is_docked else ("Reserves (%d)" % reserves_list.size())
	_subs_tab_btn.theme_type_variation = &"NavTabActiveButton" if not _showing_reserves else &"NavTabButton"
	_reserves_tab_btn.theme_type_variation = &"NavTabActiveButton" if _showing_reserves else &"NavTabButton"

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
		empty.add_theme_font_size_override("font_size", 18)
		empty.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		_bench_list.add_child(empty)
		return

	for player in bench_players:
		var rarity_col: Color = UiTheme.get_rarity_accent(player.rarity)
		var surface_col: Color = UiTheme.get_rarity_card_surface(player.rarity)
		var card := BenchPlayerCard.new()
		card.player = player
		card.build_drag_preview = _create_mini_card_drag_preview
		card.on_drag_begin = _on_bench_drag_begin
		card.clicked = func(p_clicked: CharacterData) -> void: _player_modal.open_for_player(p_clicked)
		card.custom_minimum_size = Vector2(114.0, 90.0) if _is_docked else SQUAD_CARD_SIZE
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.clip_contents = true
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.tooltip_text = "%s (%s · %s · Age %d)\nTap to inspect · Hold & drag onto pitch or Subs/Res tabs" % [
			player.display_name, CharacterEnums.position_to_str(player.position),
			CharacterEnums.rarity_to_str(player.rarity), player.age
		]
		card.add_theme_stylebox_override("panel", UiTheme.make_panel(surface_col, 12, 0, 0, rarity_col, 2))
		_populate_efootball_card(card, player, CharacterEnums.position_to_str(player.position), player.overall, rarity_col.lightened(0.22), false, false, player.role_style)
		_bench_list.add_child(card)
