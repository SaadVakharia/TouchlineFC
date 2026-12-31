class_name LeagueView
extends Control

## Full-screen 8-Club 7v7 League Hub with 5 richly styled tabs:
## Table | Fixtures | Players | Club stats | History
## Uses live ClubBadgeControl crests & 16-bit pixel CharacterRenderer portraits everywhere.

signal kickoff_requested

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"

@onready var _season_title: Label = %LeagueSeasonTitle
@onready var _season_sub: Label = %LeagueSeasonSub
@onready var _next_badge: ClubBadgeControl = %LeagueNextBadge
@onready var _next_lbl: Label = %LeagueNextLabel
@onready var _kickoff_btn: Button = %LeagueKickoffButton
@onready var _tab_table_btn: Button = %TabTableBtn
@onready var _tab_fixtures_btn: Button = %TabFixturesBtn
@onready var _tab_players_btn: Button = %TabPlayersBtn
@onready var _tab_clubs_btn: Button = %TabClubsBtn
@onready var _tab_history_btn: Button = %TabHistoryBtn
@onready var _content_scroll: ScrollContainer = %LeagueContentScroll
@onready var _content_box: VBoxContainer = %LeagueContentBox

var _renderer_scene: PackedScene
var _active_tab: int = 0
var _fixtures_my_club_only: bool = false
var _player_stat_key: String = "goals"


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_kickoff_btn.pressed.connect(func() -> void: AudioManager.play_click(); kickoff_requested.emit())
	_tab_table_btn.pressed.connect(func() -> void: AudioManager.play_click(); _select_tab(0))
	_tab_fixtures_btn.pressed.connect(func() -> void: AudioManager.play_click(); _select_tab(1))
	_tab_players_btn.pressed.connect(func() -> void: AudioManager.play_click(); _select_tab(2))
	_tab_clubs_btn.pressed.connect(func() -> void: AudioManager.play_click(); _select_tab(3))
	_tab_history_btn.pressed.connect(func() -> void: AudioManager.play_click(); _select_tab(4))
	LeagueManager.changed.connect(_on_data_changed)
	CollectionManager.changed.connect(_on_data_changed)
	ClubIdentity.changed.connect(_on_data_changed)
	resized.connect(_on_resized)
	UiTheme.enable_touch_scroll(_content_scroll, true)
	refresh()


func _exit_tree() -> void:
	if LeagueManager.changed.is_connected(_on_data_changed):
		LeagueManager.changed.disconnect(_on_data_changed)
	if CollectionManager.changed.is_connected(_on_data_changed):
		CollectionManager.changed.disconnect(_on_data_changed)
	if ClubIdentity.changed.is_connected(_on_data_changed):
		ClubIdentity.changed.disconnect(_on_data_changed)


func _on_data_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _on_resized() -> void:
	if is_visible_in_tree():
		_render_active_tab()


func _select_tab(idx: int) -> void:
	_active_tab = idx
	_content_scroll.scroll_vertical = 0
	refresh()


func refresh() -> void:
	if _season_title == null:
		return
	var fx: Dictionary = LeagueManager.get_next_user_fixture()
	_season_title.text = "Season %d · 8-Club League" % int(fx["season"])
	_season_sub.text = "Matchday %d / %d  ·  %s  ·  %d pts  ·  Trophies: %d" % [
		int(fx["matchday"]), int(fx["total_matchdays"]),
		LeagueManager.format_ordinal(int(fx["user_rank"])),
		int(fx["user_pts"]),
		LeagueManager.trophies_won,
	]
	_next_badge.apply(int(fx["badge_shape"]), int(fx["badge_emblem"]), str(fx["kit_hex"]), "#F8FAFC")
	_next_lbl.text = "Next: %s (%s)" % [str(fx["name"]), LeagueManager.format_ordinal(int(fx["rank"]))]

	var btns: Array[Button] = [_tab_table_btn, _tab_fixtures_btn, _tab_players_btn, _tab_clubs_btn, _tab_history_btn]
	for i in range(btns.size()):
		btns[i].theme_type_variation = &"NavTabActiveButton" if i == _active_tab else &"NavTabButton"

	_render_active_tab()


func _render_active_tab() -> void:
	for ch in _content_box.get_children():
		ch.queue_free()
	match _active_tab:
		0: _build_table_tab()
		1: _build_fixtures_tab()
		2: _build_players_tab()
		3: _build_club_stats_tab()
		4: _build_history_tab()


# ---------- TAB 0: TABLE ----------
func _build_table_tab() -> void:
	var compact: bool = size.x < 920.0
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 14, 12, UiTheme.HAIRLINE, 1))
	_content_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	hdr.add_child(_col_lbl("", 4, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("#", 32, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("Club", 0, HORIZONTAL_ALIGNMENT_LEFT, true))
	hdr.add_child(_col_lbl("P", 34, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("W", 34, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("D", 34, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("L", 34, HORIZONTAL_ALIGNMENT_CENTER))
	if not compact:
		hdr.add_child(_col_lbl("GF", 38, HORIZONTAL_ALIGNMENT_CENTER))
		hdr.add_child(_col_lbl("GA", 38, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("GD", 44, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("Pts", 50, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("Form", 136 if not compact else 112, HORIZONTAL_ALIGNMENT_CENTER))

	for row in LeagueManager.get_standings():
		var is_user: bool = bool(row.get("is_user", false))
		var rk: int = int(row["rank"])
		var bg: Color = Color(0.10, 0.22, 0.15, 0.96) if is_user else (Color(0.14, 0.13, 0.08, 0.95) if rk == 1 else UiTheme.BG_DEEP)
		var border: Color = UiTheme.ACCENT if is_user else (Color(0.95, 0.72, 0.22, 0.45) if rk == 1 else UiTheme.HAIRLINE)
		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 10, 10, 7, border, 1))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		rp.add_child(h)

		# Zone accent rail
		var zone := ColorRect.new()
		zone.custom_minimum_size = Vector2(4, 26)
		zone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		zone.color = Color.html("#F2B738") if rk == 1 else (Color.html("#34B36E") if rk <= 3 else Color(1, 1, 1, 0.10))
		h.add_child(zone)

		var rk_col: Color = Color.html("#F2B738") if rk == 1 else (Color.html("#4ADE80") if (rk <= 3 or is_user) else UiTheme.TEXT_SECONDARY)
		var rk_l := Label.new()
		rk_l.text = str(rk)
		rk_l.custom_minimum_size = Vector2(32, 0)
		rk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(rk_l, 22)
		rk_l.add_theme_color_override("font_color", rk_col)
		h.add_child(rk_l)

		var club_cell := HBoxContainer.new()
		club_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		club_cell.add_theme_constant_override("separation", 9)
		club_cell.add_child(_make_club_badge(int(row["id"]), 26))
		var nm := Label.new()
		nm.text = str(row["name"])
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.add_theme_font_size_override("font_size", 20)
		nm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		club_cell.add_child(nm)
		h.add_child(club_cell)

		for val in [[int(row["p"]), 34], [int(row["w"]), 34], [int(row["d"]), 34], [int(row["l"]), 34]]:
			var l := Label.new()
			l.text = str(val[0])
			l.custom_minimum_size = Vector2(float(val[1]), 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 18)
			l.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
			h.add_child(l)
		if not compact:
			for val2 in [int(row["gf"]), int(row["ga"])]:
				var l2 := Label.new()
				l2.text = str(val2)
				l2.custom_minimum_size = Vector2(38, 0)
				l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l2.add_theme_font_size_override("font_size", 18)
				l2.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
				h.add_child(l2)

		var gd: int = int(row["gd"])
		var gd_l := Label.new()
		gd_l.text = ("%+d" % gd) if gd != 0 else "0"
		gd_l.custom_minimum_size = Vector2(44, 0)
		gd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gd_l.add_theme_font_size_override("font_size", 18)
		gd_l.add_theme_color_override("font_color", UiTheme.POSITIVE if gd > 0 else (UiTheme.NEGATIVE if gd < 0 else UiTheme.TEXT_MUTED))
		h.add_child(gd_l)

		var pts_pill := PanelContainer.new()
		pts_pill.custom_minimum_size = Vector2(50, 30)
		pts_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pts_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.14, 0.28, 0.19, 0.9) if is_user else UiTheme.BG_RAISED, 7, 4, 1, (UiTheme.ACCENT if is_user else UiTheme.HAIRLINE), 1))
		var pts_l := Label.new()
		pts_l.text = str(int(row["pts"]))
		pts_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pts_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(pts_l, 22)
		pts_l.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		pts_pill.add_child(pts_l)
		h.add_child(pts_pill)

		h.add_child(_make_form_pills(row.get("form", []) as Array, 136 if not compact else 112))
		v.add_child(rp)

	var leg := Label.new()
	leg.text = "Gold rail: 1st Champion (+1,000 coins & Trophy)   ·   Emerald rail: 2nd–3rd Podium (+500 coins)   ·   4th–8th: +200 coins"
	leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leg.add_theme_font_size_override("font_size", 15)
	leg.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_content_box.add_child(leg)


# ---------- TAB 1: FIXTURES ----------
func _build_fixtures_tab() -> void:
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(filter_row)
	var all_b := Button.new()
	all_b.text = "All rounds (14)"
	all_b.custom_minimum_size = Vector2(142, 38)
	all_b.theme_type_variation = &"NavTabActiveButton" if not _fixtures_my_club_only else &"NavTabButton"
	all_b.pressed.connect(func() -> void: AudioManager.play_click(); _fixtures_my_club_only = false; _render_active_tab())
	filter_row.add_child(all_b)
	var mine_b := Button.new()
	mine_b.text = "My club only"
	mine_b.custom_minimum_size = Vector2(134, 38)
	mine_b.theme_type_variation = &"NavTabActiveButton" if _fixtures_my_club_only else &"NavTabButton"
	mine_b.pressed.connect(func() -> void: AudioManager.play_click(); _fixtures_my_club_only = true; _render_active_tab())
	filter_row.add_child(mine_b)

	var sched: Array[Dictionary] = LeagueManager.get_full_schedule_view()
	var grid := GridContainer.new()
	grid.columns = 1 if size.x < 980.0 else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content_box.add_child(grid)

	for rd in sched:
		var is_cur: bool = bool(rd["is_current"])
		var played: bool = bool(rd["played"])
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border: Color = UiTheme.ACCENT if is_cur else UiTheme.HAIRLINE
		p.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 14, 12, 10, border, 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)

		var rh := HBoxContainer.new()
		var rt := Label.new()
		rt.text = "Matchday %d" % int(rd["round"])
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.add_theme_font_size_override("font_size", 20)
		rt.add_theme_color_override("font_color", UiTheme.POSITIVE if is_cur else UiTheme.TEXT_PRIMARY)
		rh.add_child(rt)
		var st_pill := PanelContainer.new()
		var st_bg: Color = Color(0.08, 0.30, 0.16, 1.0) if is_cur else (UiTheme.BG_RAISED if played else Color(0.10, 0.11, 0.11, 0.8))
		var st_col: Color = Color.html("#4ADE80") if is_cur else (UiTheme.TEXT_SECONDARY if played else UiTheme.TEXT_MUTED)
		st_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(st_bg, 6, 8, 2, st_col * Color(1, 1, 1, 0.45), 1))
		var st := Label.new()
		st.text = "NEXT" if is_cur else ("FT" if played else "UPCOMING")
		st.add_theme_font_size_override("font_size", 13)
		st.add_theme_color_override("font_color", st_col)
		st_pill.add_child(st)
		rh.add_child(st_pill)
		v.add_child(rh)

		for raw_m in (rd["matches"] as Array):
			var m: Dictionary = raw_m as Dictionary
			var is_u: bool = bool(m.get("is_user", false))
			if _fixtures_my_club_only and not is_u:
				continue
			v.add_child(_make_fixture_match_row(m, is_u))

		grid.add_child(p)


func _make_fixture_match_row(m: Dictionary, is_u: bool) -> PanelContainer:
	var h_id: int = int(m.get("home_id", 0))
	var a_id: int = int(m.get("away_id", 1))
	var hg: int = int(m.get("hg", -1))
	var ag: int = int(m.get("ag", -1))
	var mr := PanelContainer.new()
	mr.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.10, 0.21, 0.15, 0.92) if is_u else UiTheme.BG_DEEP, 9, 9, 6, UiTheme.ACCENT * Color(1, 1, 1, 0.55) if is_u else UiTheme.HAIRLINE, 1))
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 8)
	mr.add_child(mh)

	var hn := Label.new()
	hn.text = str(m["home"])
	hn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hn.clip_text = true
	hn.add_theme_font_size_override("font_size", 16)
	hn.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if h_id == 0 else UiTheme.TEXT_SECONDARY)
	mh.add_child(hn)
	mh.add_child(_make_club_badge(h_id, 22))

	var sc_pill := PanelContainer.new()
	sc_pill.custom_minimum_size = Vector2(64, 28)
	var sc_bg: Color = UiTheme.BG_RAISED
	var sc_fg: Color = UiTheme.TEXT_MUTED
	if hg >= 0:
		if is_u:
			var u_hg: int = hg if h_id == 0 else ag
			var u_ag: int = ag if h_id == 0 else hg
			if u_hg > u_ag: sc_bg = Color(0.08, 0.30, 0.16, 1.0); sc_fg = Color.html("#4ADE80")
			elif u_hg == u_ag: sc_bg = Color(0.30, 0.23, 0.06, 1.0); sc_fg = Color.html("#FACC15")
			else: sc_bg = Color(0.32, 0.10, 0.12, 1.0); sc_fg = Color.html("#FB7185")
		else:
			sc_fg = UiTheme.TEXT_PRIMARY
	sc_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(sc_bg, 6, 6, 2, sc_fg * Color(1, 1, 1, 0.38), 1))
	var sc_l := Label.new()
	sc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sc_l.text = ("%d – %d" % [hg, ag]) if hg >= 0 else "VS"
	sc_l.add_theme_font_size_override("font_size", 16 if hg >= 0 else 13)
	sc_l.add_theme_color_override("font_color", sc_fg)
	sc_pill.add_child(sc_l)
	mh.add_child(sc_pill)

	mh.add_child(_make_club_badge(a_id, 22))
	var an := Label.new()
	an.text = str(m["away"])
	an.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	an.clip_text = true
	an.add_theme_font_size_override("font_size", 16)
	an.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if a_id == 0 else UiTheme.TEXT_SECONDARY)
	mh.add_child(an)
	return mr


# ---------- TAB 2: PLAYERS ----------
func _build_players_tab() -> void:
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(sub_row)
	for spec in [["goals", "Top scorers"], ["assists", "Assists"], ["saves", "GK saves"], ["cards", "Discipline"]]:
		var key: String = str(spec[0])
		var b := Button.new()
		b.text = str(spec[1])
		b.custom_minimum_size = Vector2(122, 38)
		b.theme_type_variation = &"NavTabActiveButton" if _player_stat_key == key else &"NavTabButton"
		b.pressed.connect(func() -> void: AudioManager.play_click(); _player_stat_key = key; _render_active_tab())
		sub_row.add_child(b)

	var rows: Array[Dictionary] = LeagueManager.get_player_leaderboard(_player_stat_key)
	var val_title: String = "Goals" if _player_stat_key == "goals" else ("Assists" if _player_stat_key == "assists" else ("Saves" if _player_stat_key == "saves" else "Cards"))
	var leader_title: String = "GOLDEN BOOT LEADER" if _player_stat_key == "goals" else ("TOP PLAYMAKER" if _player_stat_key == "assists" else ("GOLDEN GLOVE LEADER" if _player_stat_key == "saves" else "MOST BOOKED"))
	var accent_col: Color = Color.html("#F2B738") if _player_stat_key == "goals" else (Color.html("#38BDF8") if _player_stat_key == "assists" else (Color.html("#4ADE80") if _player_stat_key == "saves" else Color.html("#FACC15")))

	if rows.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 14, 18, 18, UiTheme.HAIRLINE, 1))
		var em := Label.new()
		em.text = "No stats recorded yet — play matches to climb the league leaderboard!"
		em.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		em.add_theme_font_size_override("font_size", 18)
		em.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		empty_card.add_child(em)
		_content_box.add_child(empty_card)
		return

	# #1 Leader Spotlight Hero Card
	var lead: Dictionary = rows[0]
	var spot := PanelContainer.new()
	spot.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.11, 0.14, 0.11, 0.96), 16, 16, 12, accent_col * Color(1, 1, 1, 0.72), 1))
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 14)
	spot.add_child(sh)
	var lead_cd: CharacterData = lead.get("char_data") as CharacterData
	sh.add_child(_make_player_portrait(lead_cd, int(lead["club_id"]), bool(lead.get("is_gk", false)), 66, accent_col))
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sv.add_theme_constant_override("separation", 3)
	var st_tag := Label.new(); st_tag.text = leader_title; st_tag.add_theme_font_size_override("font_size", 13); st_tag.add_theme_color_override("font_color", accent_col); sv.add_child(st_tag)
	var sn_row := HBoxContainer.new(); sn_row.add_theme_constant_override("separation", 8); sv.add_child(sn_row)
	var s_name := Label.new(); s_name.text = str(lead["name"]); UiTheme.apply_display_font(s_name, 28); s_name.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); sn_row.add_child(s_name)
	if lead_cd != null:
		var fl := UiTheme.make_flag_icon(lead_cd.nationality_code); fl.custom_minimum_size = Vector2(20, 14); fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; sn_row.add_child(fl)
	var sc_row := HBoxContainer.new(); sc_row.add_theme_constant_override("separation", 6); sv.add_child(sc_row)
	sc_row.add_child(_make_club_badge(int(lead["club_id"]), 20))
	var s_meta := Label.new(); s_meta.text = "%s  ·  %s  ·  %d apps" % [str(lead["club"]), str(lead["pos"]), int(lead["apps"])]; s_meta.add_theme_font_size_override("font_size", 16); s_meta.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); sc_row.add_child(s_meta)
	sh.add_child(sv)
	var big_stat := VBoxContainer.new()
	big_stat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	big_stat.alignment = BoxContainer.ALIGNMENT_CENTER
	var bv := Label.new(); bv.text = str(int(lead["value"])); bv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; UiTheme.apply_display_font(bv, 42); bv.add_theme_color_override("font_color", accent_col); big_stat.add_child(bv)
	var bl := Label.new(); bl.text = val_title; bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bl.add_theme_font_size_override("font_size", 14); bl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); big_stat.add_child(bl)
	sh.add_child(big_stat)
	_content_box.add_child(spot)

	# Full Ranked Table with Faces & Club Crests
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 14, 12, UiTheme.HAIRLINE, 1))
	_content_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	hdr.add_child(_col_lbl("#", 32, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("", 46, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl("Player", 0, HORIZONTAL_ALIGNMENT_LEFT, true))
	hdr.add_child(_col_lbl("Club", 172, HORIZONTAL_ALIGNMENT_LEFT))
	hdr.add_child(_col_lbl("Apps", 52, HORIZONTAL_ALIGNMENT_CENTER))
	hdr.add_child(_col_lbl(val_title, 62, HORIZONTAL_ALIGNMENT_CENTER))

	for i in range(rows.size()):
		var r: Dictionary = rows[i]
		var is_u: bool = bool(r.get("is_user", false))
		var cd: CharacterData = r.get("char_data") as CharacterData
		var cid: int = int(r["club_id"])
		var row_accent: Color = accent_col if i == 0 else (UiTheme.ACCENT if is_u else UiTheme.HAIRLINE)
		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.10, 0.22, 0.15, 0.94) if is_u else UiTheme.BG_DEEP, 10, 10, 6, row_accent, 1))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		rp.add_child(h)

		var rk := Label.new()
		rk.text = str(i + 1)
		rk.custom_minimum_size = Vector2(32, 0)
		rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(rk, 22)
		rk.add_theme_color_override("font_color", accent_col if i == 0 else UiTheme.TEXT_SECONDARY)
		h.add_child(rk)

		h.add_child(_make_player_portrait(cd, cid, bool(r.get("is_gk", false)), 42, row_accent))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 1)
		var nm_r := HBoxContainer.new(); nm_r.add_theme_constant_override("separation", 6); info.add_child(nm_r)
		var nm := Label.new(); nm.text = str(r["name"]); nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; nm.add_theme_font_size_override("font_size", 19); nm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); nm_r.add_child(nm)
		if cd != null:
			var fl2 := UiTheme.make_flag_icon(cd.nationality_code); fl2.custom_minimum_size = Vector2(18, 12); fl2.size_flags_vertical = Control.SIZE_SHRINK_CENTER; nm_r.add_child(fl2)
		var sub_r := HBoxContainer.new(); sub_r.add_theme_constant_override("separation", 5); info.add_child(sub_r)
		var pos_l := Label.new(); pos_l.text = str(r["pos"]); pos_l.add_theme_font_size_override("font_size", 14); pos_l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); sub_r.add_child(pos_l)
		if cd != null:
			var ri: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(cd.role_style)
			var r_lbl := Label.new(); r_lbl.text = "· %s" % ri.name; r_lbl.add_theme_font_size_override("font_size", 14); r_lbl.add_theme_color_override("font_color", Color.html(ri.accent_hex)); sub_r.add_child(r_lbl)
		h.add_child(info)

		var cl_box := HBoxContainer.new()
		cl_box.custom_minimum_size = Vector2(172, 0)
		cl_box.add_theme_constant_override("separation", 6)
		cl_box.add_child(_make_club_badge(cid, 22))
		var cl := Label.new(); cl.text = str(r["club"]); cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cl.clip_text = true; cl.add_theme_font_size_override("font_size", 16); cl.add_theme_color_override("font_color", UiTheme.POSITIVE if is_u else UiTheme.TEXT_SECONDARY); cl_box.add_child(cl)
		h.add_child(cl_box)

		var ap := Label.new()
		ap.text = str(int(r["apps"]))
		ap.custom_minimum_size = Vector2(52, 0)
		ap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ap.add_theme_font_size_override("font_size", 18)
		ap.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		h.add_child(ap)

		var v_pill := PanelContainer.new()
		v_pill.custom_minimum_size = Vector2(58, 32)
		v_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.10, 0.24, 0.16, 0.92) if is_u else UiTheme.BG_RAISED, 7, 4, 2, row_accent * Color(1, 1, 1, 0.55), 1))
		var vl := Label.new(); vl.text = str(int(r["value"])); vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; UiTheme.apply_display_font(vl, 23); vl.add_theme_color_override("font_color", accent_col if i == 0 else (UiTheme.POSITIVE if is_u else UiTheme.TEXT_PRIMARY)); v_pill.add_child(vl)
		h.add_child(v_pill)
		v.add_child(rp)


# ---------- TAB 3: CLUB STATS ----------
func _build_club_stats_tab() -> void:
	var mine: Dictionary = LeagueManager.get_club_row(0)
	var played: int = maxi(1, int(mine.get("p", 0)))
	var has_p: bool = int(mine.get("p", 0)) > 0
	var kpi_grid := GridContainer.new()
	kpi_grid.columns = 2 if size.x < 920.0 else 4
	kpi_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_grid.add_theme_constant_override("h_separation", 10)
	kpi_grid.add_theme_constant_override("v_separation", 10)
	_content_box.add_child(kpi_grid)

	kpi_grid.add_child(_make_kpi_card("Season record", "%dW · %dD · %dL" % [int(mine.get("w", 0)), int(mine.get("d", 0)), int(mine.get("l", 0))], "League rank %s · %d pts" % [LeagueManager.format_ordinal(int(mine.get("rank", 1))), int(mine.get("pts", 0))], UiTheme.POSITIVE, "matchday"))
	kpi_grid.add_child(_make_kpi_card("Goals scored", str(int(mine.get("gf", 0))), ("%.1f / match" % (float(mine.get("gf", 0)) / float(played))) if has_p else "0.0 / match", Color.html("#4ADE80"), "shot"))
	kpi_grid.add_child(_make_kpi_card("Goals conceded", str(int(mine.get("ga", 0))), ("%.1f / match" % (float(mine.get("ga", 0)) / float(played))) if has_p else "0.0 / match", Color.html("#FB7185"), "foul"))
	kpi_grid.add_child(_make_kpi_card("Clean sheets", str(int(mine.get("cs", 0))), "Trophies won: %d" % LeagueManager.trophies_won, Color.html("#67E8F9"), "save"))

	var bars_grid := GridContainer.new()
	bars_grid.columns = 1 if size.x < 980.0 else 2
	bars_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_grid.add_theme_constant_override("h_separation", 12)
	bars_grid.add_theme_constant_override("v_separation", 12)
	_content_box.add_child(bars_grid)

	var clubs: Array[Dictionary] = LeagueManager.get_standings()
	bars_grid.add_child(_make_rank_bars_card("Best attack (GF)", clubs, "gf", true, Color.html("#34B36E")))
	bars_grid.add_child(_make_rank_bars_card("Tightest defense (GA)", clubs, "ga", false, Color.html("#38BDF8")))
	bars_grid.add_child(_make_rank_bars_card("Clean sheets (CS)", clubs, "cs", true, Color.html("#67E8F9")))
	bars_grid.add_child(_make_rank_bars_card("Goal difference (GD)", clubs, "gd", true, Color.html("#F2B738"), true))


func _make_kpi_card(title: String, big_val: String, sub: String, col: Color, icon_name: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 14, 16, 12, col * Color(1, 1, 1, 0.35), 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var th := HBoxContainer.new(); th.add_theme_constant_override("separation", 7); v.add_child(th)
	var ico := TextureRect.new(); ico.texture = ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D
	ico.custom_minimum_size = Vector2(18, 18); ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; ico.modulate = col; th.add_child(ico)
	var t := Label.new(); t.text = title; t.add_theme_font_size_override("font_size", 15); t.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); th.add_child(t)
	var bv := Label.new(); bv.text = big_val; UiTheme.apply_display_font(bv, 30); bv.add_theme_color_override("font_color", col); v.add_child(bv)
	var sb := Label.new(); sb.text = sub; sb.add_theme_font_size_override("font_size", 14); sb.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); v.add_child(sb)
	return p


func _make_rank_bars_card(title: String, clubs: Array[Dictionary], key: String, desc: bool, bar_col: Color, signed: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 14, 14, 12, UiTheme.HAIRLINE, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	p.add_child(v)
	var t := Label.new(); t.text = title; t.add_theme_font_size_override("font_size", 20); t.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); v.add_child(t)

	var list: Array[Dictionary] = clubs.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: int = int(a.get(key, 0)); var vb: int = int(b.get(key, 0))
		return va > vb if desc else va < vb
	)
	var max_v: float = 1.0
	for c in list:
		max_v = maxf(max_v, absf(float(c.get(key, 0))))

	for c in list:
		var is_u: bool = bool(c.get("is_user", false))
		var val: int = int(c.get(key, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_make_club_badge(int(c["id"]), 22))
		var nm := Label.new()
		nm.text = str(c["name"])
		nm.custom_minimum_size = Vector2(142, 0)
		nm.clip_text = true
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", UiTheme.POSITIVE if is_u else UiTheme.TEXT_SECONDARY)
		row.add_child(nm)

		var track := ColorRect.new()
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.custom_minimum_size = Vector2(0, 11)
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.color = Color(1, 1, 1, 0.08)
		var fill := ColorRect.new()
		var mag: float = absf(float(val)) / max_v
		fill.anchor_right = clampf(mag, 0.03 if val != 0 else 0.0, 1.0)
		fill.anchor_bottom = 1.0
		fill.color = (Color.html("#FB7185") if val < 0 else (UiTheme.ACCENT if is_u else bar_col * Color(1, 1, 1, 0.78)))
		track.add_child(fill)
		row.add_child(track)

		var vl := Label.new()
		vl.text = ("%+d" % val) if (signed and val != 0) else str(val)
		vl.custom_minimum_size = Vector2(36, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 17)
		vl.add_theme_color_override("font_color", UiTheme.NEGATIVE if val < 0 else UiTheme.TEXT_PRIMARY)
		row.add_child(vl)
		v.add_child(row)
	return p


# ---------- TAB 4: HISTORY ----------
func _build_history_tab() -> void:
	var latest_card := PanelContainer.new()
	latest_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 14, 12, UiTheme.HAIRLINE, 1))
	_content_box.add_child(latest_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 7)
	latest_card.add_child(lv)
	var lt := Label.new(); lt.text = "Latest matchday results"; lt.add_theme_font_size_override("font_size", 21); lt.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); lv.add_child(lt)
	if LeagueManager.recent_round_results.is_empty():
		var e1 := Label.new(); e1.text = "No matches played yet this season — kick off Matchday 1!"; e1.add_theme_font_size_override("font_size", 16); e1.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); lv.add_child(e1)
	else:
		for raw_res in LeagueManager.recent_round_results:
			var d: Dictionary = (raw_res as Dictionary).duplicate(true)
			if not d.has("home_id"):
				d["home_id"] = LeagueManager._find_club_id_by_name(str(d.get("home", "")))
			if not d.has("away_id"):
				d["away_id"] = LeagueManager._find_club_id_by_name(str(d.get("away", "")))
			lv.add_child(_make_fixture_match_row(d, bool(d.get("is_user", false))))

	var hist_card := PanelContainer.new()
	hist_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 14, 12, UiTheme.HAIRLINE, 1))
	_content_box.add_child(hist_card)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 7)
	hist_card.add_child(hv)
	var hh := HBoxContainer.new(); hh.add_theme_constant_override("separation", 8); hv.add_child(hh)
	hh.add_child(_make_club_badge(0, 24))
	var ht := Label.new(); ht.text = "Past seasons · Trophies won: %d" % LeagueManager.trophies_won; ht.add_theme_font_size_override("font_size", 21); ht.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); hh.add_child(ht)
	if LeagueManager.season_history.is_empty():
		var e2 := Label.new(); e2.text = "Complete all 14 matchdays to record your first season trophy & history entry."; e2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; e2.add_theme_font_size_override("font_size", 16); e2.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); hv.add_child(e2)
	else:
		for sh in LeagueManager.season_history:
			var row_p := PanelContainer.new()
			var champ: bool = bool(sh.get("champion", false))
			row_p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.18, 0.14, 0.05, 0.90) if champ else UiTheme.BG_DEEP, 10, 12, 8, Color.html("#F2B738") if champ else UiTheme.HAIRLINE, 1))
			var rh := HBoxContainer.new(); rh.add_theme_constant_override("separation", 10); row_p.add_child(rh)
			rh.add_child(_make_club_badge(0, 26))
			var rl2 := Label.new()
			rl2.text = "Season %d  ·  %s%s  ·  %d pts (%dW-%dD-%dL, %d–%d)  ·  +%d coins" % [
				int(sh.get("season", 1)),
				LeagueManager.format_ordinal(int(sh.get("final_rank", 1))),
				" [CHAMPION]" if champ else "",
				int(sh.get("pts", 0)),
				int(sh.get("w", 0)), int(sh.get("d", 0)), int(sh.get("l", 0)),
				int(sh.get("gf", 0)), int(sh.get("ga", 0)),
				int(sh.get("bonus_coins", 0)),
			]
			rl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl2.add_theme_font_size_override("font_size", 16)
			rl2.add_theme_color_override("font_color", Color.html("#F2B738") if champ else UiTheme.TEXT_PRIMARY)
			rh.add_child(rl2)
			hv.add_child(row_p)


# ---------- VISUAL HELPERS ----------
func _make_club_badge(club_id: int, px: int) -> ClubBadgeControl:
	var badge := ClubBadgeControl.new()
	badge.custom_minimum_size = Vector2(px, px)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if club_id == 0:
		badge.apply_from_club(ClubIdentity.data)
	else:
		var meta: Dictionary = LeagueManager.get_club_meta(club_id)
		badge.apply(int(meta["shape"]), int(meta["emblem"]), str(meta["hex"]), "#F8FAFC")
	return badge


func _make_player_portrait(char_data: CharacterData, club_id: int, is_gk: bool, px: int, border_col: Color) -> PanelContainer:
	var pf := PanelContainer.new()
	pf.custom_minimum_size = Vector2(px, px)
	pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pf.clip_contents = true
	pf.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 9, 1, 1, border_col * Color(1, 1, 1, 0.72), 1))
	if char_data == null or _renderer_scene == null:
		return pf
	var inner: int = px - 4
	var vpc := SubViewportContainer.new()
	vpc.custom_minimum_size = Vector2(inner, inner)
	vpc.stretch = false
	vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = Vector2i(inner, inner)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rend := _renderer_scene.instantiate() as CharacterRenderer
	rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	var sc: float = float(inner) / 36.0
	rend.position = Vector2(float(inner) * 0.5, float(inner) * 1.28)
	rend.scale = Vector2(sc, sc)
	rend.enable_idle_animation = false
	vp.add_child(rend)
	var kit: AppearanceConfig
	if club_id == 0:
		kit = ClubIdentity.apply_home_kit(char_data.appearance, is_gk)
	else:
		var meta: Dictionary = LeagueManager.get_club_meta(club_id)
		kit = ClubIdentity.apply_away_kit(char_data.appearance, is_gk, str(meta["hex"]), str(meta["pat"]))
	rend.apply_appearance(kit)
	vpc.add_child(vp)
	pf.add_child(vpc)
	return pf


static func _col_lbl(txt: String, width: float, align: int, expand: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	return l


static func _make_form_pills(form_arr: Array, min_w: float) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(min_w, 0)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	if form_arr.is_empty():
		var dash := Label.new()
		dash.text = "-"
		dash.add_theme_font_size_override("font_size", 16)
		dash.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		h.add_child(dash)
		return h
	for raw in form_arr:
		var ch: String = str(raw)
		var bg: Color = Color(0.08, 0.30, 0.16, 1.0) if ch == "W" else (Color(0.30, 0.23, 0.06, 1.0) if ch == "D" else Color(0.32, 0.10, 0.12, 1.0))
		var fg: Color = Color.html("#4ADE80") if ch == "W" else (Color.html("#FACC15") if ch == "D" else Color.html("#FB7185"))
		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(22, 22)
		pill.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 5, 2, 0, fg * Color(1, 1, 1, 0.55), 1))
		var l := Label.new()
		l.text = ch
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", fg)
		pill.add_child(l)
		h.add_child(pill)
	return h
