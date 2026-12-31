class_name LeagueTableModal
extends Control

## Compact scrollable 8-club 7v7 league standings & latest matchday results modal.

var _card: PanelContainer
var _title_lbl: Label
var _sub_lbl: Label
var _table_rows: VBoxContainer
var _results_box: VBoxContainer


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	visible = false
	z_index = 80
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			visible = false
	)
	add_child(dim)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(640, 420)
	_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 18, 14, UiTheme.ACCENT * Color(1, 1, 1, 0.55), 1))
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_card.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 1)
	hdr.add_child(hv)

	_title_lbl = Label.new()
	_title_lbl.text = "8-Club 7v7 League"
	UiTheme.apply_display_font(_title_lbl, 28)
	_title_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	hv.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 16)
	_sub_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	hv.add_child(_sub_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(82, 40)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiTheme.style_secondary_button(close_btn, 40)
	close_btn.pressed.connect(func() -> void: AudioManager.play_click(); visible = false)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.enable_touch_scroll(scroll, true)
	vbox.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)

	# Column header
	var col_hdr := HBoxContainer.new()
	col_hdr.add_theme_constant_override("separation", 6)
	body.add_child(col_hdr)
	for spec in [["#", 28, HORIZONTAL_ALIGNMENT_CENTER], ["Club", 0, HORIZONTAL_ALIGNMENT_LEFT], ["P", 30, HORIZONTAL_ALIGNMENT_CENTER], ["W", 30, HORIZONTAL_ALIGNMENT_CENTER], ["D", 30, HORIZONTAL_ALIGNMENT_CENTER], ["L", 30, HORIZONTAL_ALIGNMENT_CENTER], ["GD", 40, HORIZONTAL_ALIGNMENT_CENTER], ["Pts", 38, HORIZONTAL_ALIGNMENT_CENTER], ["Form", 88, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var l := Label.new()
		l.text = str(spec[0])
		l.horizontal_alignment = int(spec[2])
		if int(spec[1]) > 0:
			l.custom_minimum_size = Vector2(float(spec[1]), 0)
		else:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		col_hdr.add_child(l)

	_table_rows = VBoxContainer.new()
	_table_rows.add_theme_constant_override("separation", 4)
	body.add_child(_table_rows)

	body.add_child(UiTheme.make_chalk_rule())

	var r_title := Label.new()
	r_title.text = "Latest matchday results"
	r_title.add_theme_font_size_override("font_size", 17)
	r_title.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	body.add_child(r_title)

	_results_box = VBoxContainer.new()
	_results_box.add_theme_constant_override("separation", 3)
	body.add_child(_results_box)


func open() -> void:
	_fit_viewport()
	refresh()
	visible = true


func _fit_viewport() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0: return
	_card.custom_minimum_size = Vector2(minf(680.0, vp.x - 36.0), minf(480.0, vp.y - 44.0))


func refresh() -> void:
	var fx: Dictionary = LeagueManager.get_next_user_fixture()
	_title_lbl.text = "Season %d · 8-Club League" % LeagueManager.season_number
	_sub_lbl.text = "Matchday %d / %d  ·  Trophies won: %d" % [int(fx["matchday"]), int(fx["total_matchdays"]), LeagueManager.trophies_won]

	for ch in _table_rows.get_children():
		ch.queue_free()
	var table: Array[Dictionary] = LeagueManager.get_standings()
	for row in table:
		var is_user: bool = bool(row.get("is_user", false))
		var rk: int = int(row["rank"])
		var panel := PanelContainer.new()
		var bg: Color = Color(0.11, 0.22, 0.16, 0.92) if is_user else UiTheme.BG_DEEP
		var border: Color = UiTheme.ACCENT if is_user else UiTheme.HAIRLINE
		panel.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 8, 8, 5, border, 1))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		panel.add_child(h)

		var rk_lbl := Label.new()
		rk_lbl.text = str(rk)
		rk_lbl.custom_minimum_size = Vector2(28, 0)
		rk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rk_lbl.add_theme_font_size_override("font_size", 17)
		rk_lbl.add_theme_color_override("font_color", Color.html("#F2B738") if rk == 1 else (UiTheme.POSITIVE if is_user else UiTheme.TEXT_SECONDARY))
		h.add_child(rk_lbl)

		var meta: Dictionary = LeagueManager.get_club_meta(int(row["id"]))
		var badge := ClubBadgeControl.new()
		badge.custom_minimum_size = Vector2(20, 20)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if is_user:
			badge.apply_from_club(ClubIdentity.data)
		else:
			badge.apply(int(meta["shape"]), int(meta["emblem"]), str(meta["hex"]), "#F8FAFC")
		h.add_child(badge)

		var nm := Label.new()
		nm.text = str(row["name"])
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		h.add_child(nm)

		for val in [[row["p"], 30], [row["w"], 30], [row["d"], 30], [row["l"], 30]]:
			var l := Label.new()
			l.text = str(val[0])
			l.custom_minimum_size = Vector2(float(val[1]), 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 16)
			l.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
			h.add_child(l)

		var gd: int = int(row["gd"])
		var gd_l := Label.new()
		gd_l.text = ("%+d" % gd) if gd != 0 else "0"
		gd_l.custom_minimum_size = Vector2(40, 0)
		gd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gd_l.add_theme_font_size_override("font_size", 16)
		gd_l.add_theme_color_override("font_color", UiTheme.POSITIVE if gd > 0 else (UiTheme.NEGATIVE if gd < 0 else UiTheme.TEXT_MUTED))
		h.add_child(gd_l)

		var pts_l := Label.new()
		pts_l.text = str(row["pts"])
		pts_l.custom_minimum_size = Vector2(38, 0)
		pts_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(pts_l, 20)
		pts_l.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		h.add_child(pts_l)

		var form_rt := RichTextLabel.new()
		form_rt.bbcode_enabled = true
		form_rt.fit_content = true
		form_rt.scroll_active = false
		form_rt.custom_minimum_size = Vector2(88, 0)
		form_rt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		form_rt.add_theme_font_size_override("normal_font_size", 14)
		form_rt.text = "[right]%s[/right]" % LeagueManager.format_form_bbcode(row.get("form", []) as Array)
		h.add_child(form_rt)

		_table_rows.add_child(panel)

	for ch in _results_box.get_children():
		ch.queue_free()
	var results: Array[Dictionary] = LeagueManager.recent_round_results
	if results.is_empty():
		var empty := Label.new()
		empty.text = "No matches played yet — kick off Matchday 1!"
		empty.add_theme_font_size_override("font_size", 15)
		empty.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		_results_box.add_child(empty)
	else:
		for res in results:
			var rl := Label.new()
			rl.text = "%s  %d – %d  %s" % [str(res["home"]), int(res["hg"]), int(res["ag"]), str(res["away"])]
			rl.add_theme_font_size_override("font_size", 15)
			rl.add_theme_color_override("font_color", UiTheme.POSITIVE if bool(res.get("is_user", false)) else UiTheme.TEXT_SECONDARY)
			_results_box.add_child(rl)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		visible = false
		get_viewport().set_input_as_handled()
