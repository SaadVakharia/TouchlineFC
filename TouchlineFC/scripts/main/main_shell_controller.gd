class_name MainShellController
extends Control

## Top-level club navigation shell for Touchline FC (GDScript 2.0).
## Clean player-only navigation, collapsible Dev tools bar, procedural SFX toggle,
## responsive desktop top-bar / mobile bottom-bar (< 920px), and all CLI verification tools.

const GENERATOR_PREVIEW_SCENE_PATH: String = "res://scenes/character_preview/CharacterPreview.tscn"

var _coins_label: Label
var _tokens_label: Label
var _owned_label: Label

var _top_nav_tabs_host: HBoxContainer
var _bottom_nav_panel: PanelContainer
var _bottom_nav_tabs_host: HBoxContainer
var _dev_bar_panel: PanelContainer

var _packs_tab_btn: Button
var _collection_tab_btn: Button
var _squad_tab_btn: Button
var _match_tab_btn: Button
var _mute_btn: Button
var _dev_toggle_btn: Button

var _packs_view: PackOpeningView
var _collection_view: CollectionView
var _squad_view: SquadTacticsView
var _match_view: MatchView
var _lab_view: Control
var _club_designer: ClubDesignerModal
var _top_club_badge: ClubBadgeControl
var _top_club_name: Label

var _current_tab: int = 0
var _is_mobile_nav: bool = false


func _ready() -> void:
	theme = _build_global_theme()
	_build_layout()
	CollectionManager.changed.connect(_update_currency_hud)
	ClubIdentity.changed.connect(_update_club_brand_hud)
	resized.connect(_update_responsive_nav)
	_update_currency_hud()
	_update_club_brand_hud()
	show_tab(0)
	_update_responsive_nav()
	_check_cli_modes()


func _exit_tree() -> void:
	if CollectionManager.changed.is_connected(_update_currency_hud):
		CollectionManager.changed.disconnect(_update_currency_hud)
	if ClubIdentity.changed.is_connected(_update_club_brand_hud):
		ClubIdentity.changed.disconnect(_update_club_brand_hud)


static func _build_global_theme() -> Theme:
	var th := Theme.new()
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.075, 0.088, 0.082, 0.98)
	tip.border_color = UiTheme.HAIRLINE_STRONG
	tip.border_width_top = 2; tip.border_width_bottom = 1; tip.border_width_left = 1; tip.border_width_right = 1
	tip.corner_radius_top_left = 10; tip.corner_radius_top_right = 10
	tip.corner_radius_bottom_left = 10; tip.corner_radius_bottom_right = 10
	tip.content_margin_left = 12; tip.content_margin_right = 12
	tip.content_margin_top = 9; tip.content_margin_bottom = 9
	tip.shadow_color = Color(0, 0, 0, 0.65); tip.shadow_size = 12; tip.shadow_offset = Vector2(0, 4)
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_color("font_color", "TooltipLabel", UiTheme.TEXT_PRIMARY)
	th.set_font_size("font_size", "TooltipLabel", 15)
	return th


func _build_layout() -> void:
	var bg := ColorRect.new()
	bg.color = UiTheme.BG_CANVAS; bg.anchor_right = 1.0; bg.anchor_bottom = 1.0; add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.anchor_right = 1.0; root_vbox.anchor_bottom = 1.0
	root_vbox.add_theme_constant_override("separation", 0); add_child(root_vbox)

	var nav_panel := PanelContainer.new(); nav_panel.custom_minimum_size = Vector2(0, 60)
	var nav_sb := StyleBoxFlat.new()
	nav_sb.bg_color = UiTheme.BG_DEEP; nav_sb.border_color = UiTheme.HAIRLINE; nav_sb.border_width_bottom = 1
	nav_sb.content_margin_left = 20; nav_sb.content_margin_right = 20
	nav_sb.content_margin_top = 10; nav_sb.content_margin_bottom = 10
	nav_panel.add_theme_stylebox_override("panel", nav_sb); root_vbox.add_child(nav_panel)

	var nav_row := HBoxContainer.new(); nav_row.add_theme_constant_override("separation", 8); nav_panel.add_child(nav_row)

	var brand_wrap := MarginContainer.new(); brand_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var brand_row := HBoxContainer.new(); brand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE; brand_row.add_theme_constant_override("separation", 8)
	_top_club_badge = ClubBadgeControl.new(); _top_club_badge.custom_minimum_size = Vector2(30, 30); _top_club_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_row.add_child(_top_club_badge)
	_top_club_name = Label.new(); _top_club_name.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	_top_club_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER; UiTheme.apply_display_font(_top_club_name, 26)
	_top_club_name.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); brand_row.add_child(_top_club_name)
	var brand_btn := Button.new(); brand_btn.flat = true; brand_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	brand_btn.tooltip_text = "Customize club name, badge & team kit"; brand_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_btn.pressed.connect(func() -> void: AudioManager.play_click(); _club_designer.open())
	brand_wrap.add_child(brand_row); brand_wrap.add_child(brand_btn); nav_row.add_child(brand_wrap)

	var gap := Control.new(); gap.custom_minimum_size = Vector2(12, 0); nav_row.add_child(gap)

	_top_nav_tabs_host = HBoxContainer.new(); _top_nav_tabs_host.add_theme_constant_override("separation", 4); nav_row.add_child(_top_nav_tabs_host)
	_packs_tab_btn = _make_nav_btn("Open packs", "packs", 0)
	_collection_tab_btn = _make_nav_btn("My collection", "collection", 1)
	_squad_tab_btn = _make_nav_btn("Squad & tactics", "squad", 2)
	_match_tab_btn = _make_nav_btn("Matchday", "matchday", 3)
	for b in [_packs_tab_btn, _collection_tab_btn, _squad_tab_btn, _match_tab_btn]:
		_top_nav_tabs_host.add_child(b)

	var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nav_row.add_child(spacer)

	var a_pill: Dictionary = _make_hud_pill("album", "12/400", UiTheme.TEXT_SECONDARY, UiTheme.TEXT_MUTED)
	_owned_label = a_pill["label"] as Label; nav_row.add_child(a_pill["pill"] as Control)
	var t_pill: Dictionary = _make_hud_pill("tokens", "50", Color.html("#67E8F9"), Color.html("#67E8F9"))
	_tokens_label = t_pill["label"] as Label; nav_row.add_child(t_pill["pill"] as Control)
	var c_pill: Dictionary = _make_hud_pill("coins", "1,000", Color.html("#F2B738"), UiTheme.TEXT_PRIMARY)
	_coins_label = c_pill["label"] as Label; nav_row.add_child(c_pill["pill"] as Control)

	var g2 := Control.new(); g2.custom_minimum_size = Vector2(4, 0); nav_row.add_child(g2)

	_mute_btn = Button.new(); _mute_btn.text = "SFX"; _mute_btn.icon = _load_icon("sound_on"); _mute_btn.custom_minimum_size = Vector2(72, 36)
	UiTheme.style_secondary_button(_mute_btn, 36)
	_mute_btn.pressed.connect(func() -> void:
		AudioManager.toggle_mute()
		_mute_btn.icon = _load_icon("sound_off" if AudioManager.is_muted else "sound_on")
		_mute_btn.text = "Muted" if AudioManager.is_muted else "SFX"
	)
	nav_row.add_child(_mute_btn)

	_dev_toggle_btn = Button.new(); _dev_toggle_btn.text = "Dev"; _dev_toggle_btn.icon = _load_icon("dev"); _dev_toggle_btn.custom_minimum_size = Vector2(68, 36)
	UiTheme.style_secondary_button(_dev_toggle_btn, 36)
	_dev_toggle_btn.pressed.connect(func() -> void: AudioManager.play_click(); _dev_bar_panel.visible = not _dev_bar_panel.visible)
	nav_row.add_child(_dev_toggle_btn)

	_dev_bar_panel = PanelContainer.new(); _dev_bar_panel.visible = false
	var d_sb := StyleBoxFlat.new(); d_sb.bg_color = UiTheme.BG_CARD; d_sb.border_color = UiTheme.HAIRLINE; d_sb.border_width_bottom = 1
	d_sb.content_margin_left = 20; d_sb.content_margin_right = 20; d_sb.content_margin_top = 6; d_sb.content_margin_bottom = 6
	_dev_bar_panel.add_theme_stylebox_override("panel", d_sb); root_vbox.add_child(_dev_bar_panel)

	var dev_row := HBoxContainer.new(); dev_row.add_theme_constant_override("separation", 8); _dev_bar_panel.add_child(dev_row)
	var dev_tag := Label.new(); dev_tag.text = "Developer tools"; dev_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dev_tag.add_theme_font_size_override("font_size", 16); dev_tag.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); dev_row.add_child(dev_tag)
	var dsp := Control.new(); dsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dev_row.add_child(dsp)

	var lab_btn := Button.new(); lab_btn.text = "Generator lab"; UiTheme.style_secondary_button(lab_btn, 34)
	lab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(4)); dev_row.add_child(lab_btn)
	var dc_btn := Button.new(); dc_btn.text = "+500 coins"; UiTheme.style_secondary_button(dc_btn, 34)
	dc_btn.pressed.connect(func() -> void: AudioManager.play_click(); CollectionManager.add_coins(500)); dev_row.add_child(dc_btn)
	var dt_btn := Button.new(); dt_btn.text = "+100 tokens"; UiTheme.style_secondary_button(dt_btn, 34)
	dt_btn.pressed.connect(func() -> void: AudioManager.play_click(); CollectionManager.add_tokens(100)); dev_row.add_child(dt_btn)

	var content_margin := MarginContainer.new(); content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_left", 20); content_margin.add_theme_constant_override("margin_right", 20)
	content_margin.add_theme_constant_override("margin_top", 16); content_margin.add_theme_constant_override("margin_bottom", 16)
	root_vbox.add_child(content_margin)

	var content_host := Control.new(); content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL; content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.add_child(content_host)

	_packs_view = PackOpeningView.new(); _packs_view.anchor_right = 1.0; _packs_view.anchor_bottom = 1.0; content_host.add_child(_packs_view)
	_collection_view = CollectionView.new(); _collection_view.anchor_right = 1.0; _collection_view.anchor_bottom = 1.0; content_host.add_child(_collection_view)
	_squad_view = SquadTacticsView.new(); _squad_view.anchor_right = 1.0; _squad_view.anchor_bottom = 1.0
	_squad_view.open_club_designer_requested.connect(func() -> void: _club_designer.open())
	content_host.add_child(_squad_view)
	_match_view = MatchView.new(); _match_view.anchor_right = 1.0; _match_view.anchor_bottom = 1.0; content_host.add_child(_match_view)

	var lab_scene: PackedScene = ResourceLoader.load(GENERATOR_PREVIEW_SCENE_PATH) as PackedScene
	_lab_view = lab_scene.instantiate() as Control
	_lab_view.anchor_right = 1.0; _lab_view.anchor_bottom = 1.0; content_host.add_child(_lab_view)

	_bottom_nav_panel = PanelContainer.new(); _bottom_nav_panel.visible = false; _bottom_nav_panel.custom_minimum_size = Vector2(0, 56)
	var b_sb := StyleBoxFlat.new(); b_sb.bg_color = UiTheme.BG_DEEP; b_sb.border_color = UiTheme.HAIRLINE; b_sb.border_width_top = 1
	b_sb.content_margin_left = 12; b_sb.content_margin_right = 12; b_sb.content_margin_top = 6; b_sb.content_margin_bottom = 6
	_bottom_nav_panel.add_theme_stylebox_override("panel", b_sb); root_vbox.add_child(_bottom_nav_panel)
	_bottom_nav_tabs_host = HBoxContainer.new(); _bottom_nav_tabs_host.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_nav_tabs_host.add_theme_constant_override("separation", 6); _bottom_nav_panel.add_child(_bottom_nav_tabs_host)

	_club_designer = ClubDesignerModal.new(); add_child(_club_designer)


func _update_club_brand_hud() -> void:
	_top_club_badge.apply_from_club(ClubIdentity.data)
	_top_club_name.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))


static func _load_icon(icon_name: String) -> Texture2D:
	return ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D


static func _make_hud_pill(icon_name: String, initial: String, icon_tint: Color, text_col: Color) -> Dictionary:
	var pill := PanelContainer.new(); pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 8, 9, 5, UiTheme.HAIRLINE, 1))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 5); pill.add_child(row)
	var ico := TextureRect.new(); ico.texture = _load_icon(icon_name); ico.custom_minimum_size = Vector2(15, 15)
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; ico.modulate = icon_tint; ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(ico)
	var lbl := Label.new(); lbl.text = initial; lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 15); lbl.add_theme_color_override("font_color", text_col); row.add_child(lbl)
	return {"pill": pill, "label": lbl}


func _make_nav_btn(txt: String, icon_name: String, tab_idx: int) -> Button:
	var btn := Button.new(); btn.text = txt; btn.icon = _load_icon(icon_name)
	btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(tab_idx))
	return btn


func _update_responsive_nav() -> void:
	var want_mobile: bool = size.x < 920.0
	if want_mobile == _is_mobile_nav and _bottom_nav_panel.visible == want_mobile:
		return
	_is_mobile_nav = want_mobile
	var target: HBoxContainer = _bottom_nav_tabs_host if want_mobile else _top_nav_tabs_host
	for btn in [_packs_tab_btn, _collection_tab_btn, _squad_tab_btn, _match_tab_btn]:
		var p: Node = btn.get_parent()
		if p != null: p.remove_child(btn)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if want_mobile else Control.SIZE_SHRINK_CENTER
		target.add_child(btn)
	_top_nav_tabs_host.visible = not want_mobile
	_bottom_nav_panel.visible = want_mobile


func show_tab(index: int) -> void:
	_current_tab = index
	_packs_view.visible = index == 0
	_collection_view.visible = index == 1
	_squad_view.visible = index == 2
	_match_view.visible = index == 3
	_lab_view.visible = index == 4

	UiTheme.style_nav_tab(_packs_tab_btn, index == 0)
	UiTheme.style_nav_tab(_collection_tab_btn, index == 1)
	UiTheme.style_nav_tab(_squad_tab_btn, index == 2)
	UiTheme.style_nav_tab(_match_tab_btn, index == 3)

	if index != 3:
		AudioManager.set_match_crowd_ambience(false)
	if index == 1:
		_collection_view.ensure_fresh()
	elif index == 2:
		_squad_view.ensure_fresh()


func _update_currency_hud() -> void:
	_coins_label.text = _format_int(CollectionManager.coins)
	_tokens_label.text = _format_int(CollectionManager.tokens)
	_owned_label.text = "%d/%d" % [CollectionManager.owned_count, PackManager.TOTAL_COLLECTIBLE_ROSTER]


static func _format_int(v: int) -> String:
	var s: String = str(v)
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out


func _check_cli_modes() -> void:
	var out_dir: String = ""
	var match_frames_dir: String = ""
	var run_match_test: bool = false
	var run_fk_test: bool = false
	var run_perf: bool = false
	var mobile_capture: bool = false

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-screens="):
			out_dir = arg.substr("--capture-screens=".length())
		elif arg == "--mobile":
			mobile_capture = true
		elif arg.begins_with("--capture-match-frames="):
			match_frames_dir = arg.substr("--capture-match-frames=".length())
		elif arg == "--test-match-sim":
			run_match_test = true
		elif arg == "--test-freekicks":
			run_fk_test = true
		elif arg == "--profile-perf":
			run_perf = true

	if run_fk_test:
		_run_free_kick_sim()
		get_tree().quit(0)
		return
	if run_perf:
		await _run_perf_profile()
		get_tree().quit(0)
		return
	if run_match_test:
		_run_match_sim_soak_test()
		get_tree().quit(0)
		return
	if not match_frames_dir.is_empty():
		await _capture_match_frames(match_frames_dir)
		get_tree().quit(0)
		return
	if out_dir.is_empty():
		return

	if mobile_capture:
		get_window().size = Vector2i(430, 860)
		await get_tree().process_frame
		await get_tree().process_frame

	DirAccess.make_dir_recursive_absolute(out_dir)
	var names: Array[String] = ["01_open_packs.png", "02_my_collection.png", "03_squad_tactics.png", "04_matchday.png", "05_generator_lab.png"]
	for i in range(names.size()):
		show_tab(i)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(names[i]))
		if i == 3:
			_match_view.set_right_tab_for_capture(1)
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("04_matchday_ratings.png"))
			_match_view.set_right_tab_for_capture(2)
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("04_matchday_lineups.png"))
			_match_view.set_right_tab_for_capture(0)
	get_tree().quit(0)


func _capture_match_frames(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_match_view.toggle_kickoff_for_capture()
	for i in range(16):
		await get_tree().create_timer(0.35 if i == 0 else 1.0).timeout
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("match_%02d.png" % i))


func _run_perf_profile() -> void:
	var save_p: String = ProjectSettings.globalize_path(CollectionManager.SAVE_PATH)
	var squad_p: String = ProjectSettings.globalize_path(SquadManager.SAVE_PATH)
	var b_save: String = FileAccess.get_file_as_string(save_p) if FileAccess.file_exists(save_p) else ""
	var b_squad: String = FileAccess.get_file_as_string(squad_p) if FileAccess.file_exists(squad_p) else ""

	for _i in range(3):
		await get_tree().process_frame
	var sample_id: String = "FC-0001"
	var owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	if not owned.is_empty():
		sample_id = owned[0].player_id

	var t0: int = Time.get_ticks_usec(); CollectionManager.add_coins(500); var add_c: float = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec(); CollectionManager.add_tokens(50); var add_t: float = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec(); CollectionManager.record_goal(sample_id); var rec_g: float = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec(); show_tab(1); var tc1: float = (Time.get_ticks_usec() - t0) / 1000.0
	await get_tree().process_frame
	t0 = Time.get_ticks_usec(); show_tab(2); var tc2: float = (Time.get_ticks_usec() - t0) / 1000.0
	await get_tree().process_frame
	t0 = Time.get_ticks_usec(); show_tab(3); var tc3: float = (Time.get_ticks_usec() - t0) / 1000.0
	await get_tree().process_frame
	t0 = Time.get_ticks_usec(); show_tab(0); var tc0: float = (Time.get_ticks_usec() - t0) / 1000.0
	await get_tree().process_frame

	var pm := PackManager.new("L1")
	t0 = Time.get_ticks_usec()
	CollectionManager.add_coins(600)
	pm.try_open_pack(PackManager.get_packs()[2])
	var pack_ms: float = (Time.get_ticks_usec() - t0) / 1000.0

	show_tab(3)
	await get_tree().process_frame
	var fts: Array[float] = []
	var last: int = Time.get_ticks_usec()
	for _f in range(90):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		fts.append((now - last) / 1000.0)
		last = now
	fts.sort()

	print("=== PERF PROFILE (GDScript 2.0) ===")
	print("OwnedPlayers=%d" % CollectionManager.owned_count)
	print("AddCoins=%.2fms  AddTokens=%.2fms  RecordGoal=%.2fms" % [add_c, add_t, rec_g])
	print("TabCold: Col=%.2fms  Squad=%.2fms  Match=%.2fms  Packs=%.2fms" % [tc1, tc2, tc3, tc0])
	print("OpenGoldPack=%.2fms" % pack_ms)
	print("MatchFrames(90): p50=%.2fms  p95=%.2fms  max=%.2fms" % [fts[45], fts[85], fts[89]])
	print("===================================")

	if not b_save.is_empty():
		var fs := FileAccess.open(save_p, FileAccess.WRITE); fs.store_string(b_save); fs.close()
	if not b_squad.is_empty():
		var fq := FileAccess.open(squad_p, FileAccess.WRITE); fq.store_string(b_squad); fq.close()


static func _build_lineup(gen: CharacterGenerator, prefix: String, form: Dictionary, rarity: int) -> Array:
	var out: Array = []
	var slots: Array = form["slots"] as Array
	for i in range(slots.size()):
		var sl: Dictionary = slots[i] as Dictionary
		out.append({"player": gen.generate_by_id("%s-%d" % [prefix, i], int(sl["position"]), rarity), "slot": sl})
	return out


func _run_free_kick_sim() -> void:
	var gen := CharacterGenerator.new()
	var f: Dictionary = MatchFormatConfig.get_formation_or_default("7_231")
	var spots: Array = [
		["DEF-FK (Home @ 190)", true, 190.0, 280.0],
		["MID-FK (Home @ 460)", true, 460.0, 260.0],
		["ATT-FK (Home @ 710)", true, 710.0, 230.0],
		["DEF-FK (Away @ 770)", false, 770.0, 280.0],
		["MID-FK (Away @ 500)", false, 500.0, 260.0],
		["ATT-FK (Away @ 250)", false, 250.0, 230.0],
	]
	var LI := TacticsConfig.LineInstruction
	var cfgs: Array = [
		["Home=DropDeep vs Away=HoldPos", LI.DROP_DEEP, LI.HOLD_POSITION],
		["Home=HoldPos vs Away=HoldPos", LI.HOLD_POSITION, LI.HOLD_POSITION],
	]
	print("=== FREE KICK ONLY SIMULATION ===")
	for cfg in cfgs:
		print("\n--- %s ---" % str(cfg[0]))
		for sp in spots:
			var eng := MatchSimulationEngine.new()
			var ht := TacticsConfig.new(); ht.formation_id = str(f["id"]); ht.defense_line = int(cfg[1])
			var at := TacticsConfig.new(); at.formation_id = str(f["id"]); at.defense_line = int(cfg[2])
			eng.start_match("FK-%s-%s" % [str(cfg[0]), str(sp[0])], "Home", _build_lineup(gen, "FK-H", f, CharacterEnums.PlayerRarity.RARE), ht, "Away", _build_lineup(gen, "FK-A", f, CharacterEnums.PlayerRarity.RARE), at)

			var pre_hx: float = 0.0; var pre_ax: float = 0.0; var hc: int = 0; var ac: int = 0
			for a in eng.agents:
				if a.slot_role == CharacterEnums.PlayerPosition.GK: continue
				if a.is_home: pre_hx += a.position.x; hc += 1
				else: pre_ax += a.position.x; ac += 1
			pre_hx /= float(hc); pre_ax /= float(ac)

			var outcome: Array[String] = [""]
			eng.commentary_logged.connect(func(msg: String) -> void:
				if "short" in msg or "keeper" in msg or "wide" in msg or "long" in msg or "strikes" in msg:
					outcome[0] = msg
			)
			eng.debug_force_free_kick(bool(sp[1]), Vector2(float(sp[2]), float(sp[3])))

			var t_dist: float = 999.0; var att_fwd: float = 0.0; var def_fwd: float = 0.0
			for _s in range(240):
				eng.step(1.0 / 60.0)
				if eng.phase != MatchCommand.MatchPhase.SET_PIECE:
					var h_fwd: float = 0.0; var a_fwd: float = 0.0; var h2: int = 0; var a2: int = 0
					for a in eng.agents:
						if a.slot_role == CharacterEnums.PlayerPosition.GK: continue
						if a.is_home: h_fwd += (a.position.x - pre_hx); h2 += 1
						else: a_fwd += (pre_ax - a.position.x); a2 += 1
					att_fwd = (h_fwd / h2) if bool(sp[1]) else (a_fwd / a2)
					def_fwd = (a_fwd / a2) if bool(sp[1]) else (h_fwd / h2)
					t_dist = eng.debug_get_set_piece_taker_dist()
					break
			print("  %-22s | TakerDist=%4.0fpx | AttTeamFwd=%+5.1fpx | DefTeamFwd=%+5.1fpx | %s" % [str(sp[0]), t_dist, att_fwd, def_fwd, outcome[0]])
	print("=================================")


func _run_match_sim_soak_test() -> void:
	var gen := CharacterGenerator.new()
	var forms: Array[Dictionary] = MatchFormatConfig.get_formations()
	var R := CharacterEnums.PlayerRarity
	var P := CharacterEnums.PlayerPosition
	var worst_stall: float = 0.0
	var t_goals: int = 0; var t_passes: int = 0; var t_shots: int = 0; var t_on: int = 0; var t_saves: int = 0
	var t_tkl: int = 0; var t_fouls: int = 0; var t_def_gk: int = 0; var t_gk_long: int = 0; var t_var: int = 0; var t_var_ov: int = 0
	var t_offs: int = 0; var t_ft_stam: float = 0.0

	for m in range(1, 11):
		var eng := MatchSimulationEngine.new()
		var hf: Dictionary = forms[m % forms.size()]
		var af: Dictionary = forms[(m + 2) % forms.size()]
		var ht := TacticsConfig.new(); ht.formation_id = str(hf["id"]); ht.style = m % 5; ht.pressing = 55; ht.mentality = 55; ht.tempo = 55
		var at := TacticsConfig.new(); at.formation_id = str(af["id"]); at.style = (m + 1) % 5; at.pressing = 50; at.mentality = 50; at.tempo = 55
		eng.start_match("SOAK-%d" % m, "Touchline FC", _build_lineup(gen, "SOAK-H-%d" % m, hf, R.RARE), ht, "Bot %d" % m, _build_lineup(gen, "SOAK-A-%d" % m, af, R.RARE), at)
		var stall: float = 0.0; var max_stall: float = 0.0; var last_b: Vector2 = eng.ball_pos; var steps: int = 0
		while eng.is_running and steps < 10000:
			eng.step(1.0 / 60.0); steps += 1
			if eng.phase in [MatchCommand.MatchPhase.FIRST_HALF, MatchCommand.MatchPhase.SECOND_HALF] and eng.ball_owner == null and eng.ball_pos.distance_to(last_b) < 0.5:
				stall += 1.0 / 60.0
				if stall > max_stall: max_stall = stall
			else:
				stall = 0.0
			last_b = eng.ball_pos
		if max_stall > worst_stall: worst_stall = max_stall
		var s := eng.stats
		t_goals += s.home_goals + s.away_goals; t_passes += s.home_passes + s.away_passes
		t_shots += s.home_shots + s.away_shots; t_on += s.home_shots_on_target + s.away_shots_on_target
		t_saves += s.home_saves + s.away_saves; t_tkl += s.home_tackles + s.away_tackles
		t_fouls += s.home_fouls + s.away_fouls; t_def_gk += s.def_to_gk_passes; t_gk_long += s.gk_long_balls
		t_var += s.var_checks; t_var_ov += s.var_overturns; t_offs += s.home_offsides + s.away_offsides
		var fs: float = 0.0
		for a in eng.agents: fs += a.stamina
		t_ft_stam += fs / float(maxi(1, eng.agents.size()))
		print("[SOAK %02d %s] %d-%d | Poss %d%% | Shot %d+%d | Save %d+%d | DefToGk=%d | MaxStall=%.2fs" % [m, str(hf["id"]), s.home_goals, s.away_goals, s.get_home_possession_pct(), s.home_shots, s.away_shots, s.home_saves, s.away_saves, s.def_to_gk_passes, max_stall])

	print("[SOAK SUMMARY] 10m: AvgGoals=%.1f AvgPasses=%.1f AvgShots=%.1f (OnTgt=%.0f%%) AvgSaves=%.1f AvgTkl=%.1f AvgFouls=%.1f DefToGk=%d GkLong=%d Offsides=%d VAR=%d (Ov=%d) AvgFT=%.1f%% WorstStall=%.2fs" % [
		t_goals / 10.0, t_passes / 10.0, t_shots / 10.0, 100.0 * t_on / float(maxi(1, t_shots)),
		t_saves / 10.0, t_tkl / 10.0, t_fouls / 10.0, t_def_gk, t_gk_long, t_offs, t_var, t_var_ov, t_ft_stam / 10.0, worst_stall
	])

	for tier in [["BALANCED Rare vs Rare", R.RARE, R.RARE], ["MISMATCH Epic vs Rare", R.EPIC, R.RARE], ["GULF Leg vs Com", R.LEGENDARY, R.COMMON]]:
		var hg: int = 0; var ag: int = 0; var hw: int = 0; var dr: int = 0; var aw: int = 0
		for m in range(10):
			var eng := MatchSimulationEngine.new()
			var f: Dictionary = forms[m % forms.size()]
			eng.start_match("TIER-%d-%d-%d" % [int(tier[1]), int(tier[2]), m], "H", _build_lineup(gen, "TH-%d-%d" % [int(tier[1]), m], f, int(tier[1])), TacticsConfig.new(), "A", _build_lineup(gen, "TA-%d-%d" % [int(tier[2]), m], f, int(tier[2])), TacticsConfig.new())
			while eng.is_running: eng.step(1.0 / 60.0)
			hg += eng.stats.home_goals; ag += eng.stats.away_goals
			if eng.stats.home_goals > eng.stats.away_goals: hw += 1
			elif eng.stats.home_goals == eng.stats.away_goals: dr += 1
			else: aw += 1
		print("[TIER %s] W-D-L=%d-%d-%d | Avg=%.1f-%.1f" % [str(tier[0]), hw, dr, aw, hg / 10.0, ag / 10.0])

	var RS := PlayerRoleCatalog.Style
	for ks in [RS.SHOT_STOPPER, RS.SWEEPER_KEEPER, RS.BALL_PLAYING_GK]:
		var dgk: int = 0; var gl: int = 0; var goals: int = 0; var sum_d: float = 0.0; var smp: int = 0
		for m in range(6):
			var eng := MatchSimulationEngine.new()
			var f: Dictionary = forms[m % forms.size()]
			eng.start_match("KS-%d-%d" % [ks, m], "H", _build_lineup(gen, "KH-%d-%d" % [ks, m], f, R.RARE), TacticsConfig.new(), "A", _build_lineup(gen, "KA-%d-%d" % [ks, m], f, R.RARE), TacticsConfig.new())
			for ag in eng.agents:
				if ag.slot_role == P.GK: eng.debug_set_agent_role(ag.player.player_id, ks)
			var st: int = 0
			while eng.is_running:
				eng.step(1.0 / 60.0); st += 1
				if st % 15 == 0:
					for ag in eng.agents:
						if ag.slot_role == P.GK:
							sum_d += ag.position.x if ag.is_home else (MatchSimulationEngine.PITCH_WIDTH - ag.position.x); smp += 1
			dgk += eng.stats.def_to_gk_passes; gl += eng.stats.gk_long_balls; goals += eng.stats.home_goals + eng.stats.away_goals
		print("[KEEPER %s] AvgLine=%.1fpx | DefToGk=%2d | GkLong=%2d | AvgGoals=%.1f" % [PlayerRoleCatalog.get_info(ks).short_code, sum_d / float(maxi(1, smp)), dgk, gl, goals / 6.0])

	var role_tests: Array = [
		["DEF Stopper", P.DEF, RS.STOPPER], ["DEF Cover", P.DEF, RS.COVER_DEFENDER], ["DEF WingBack", P.DEF, RS.WING_BACK], ["DEF BallPlay", P.DEF, RS.BALL_PLAYING_DEF], ["DEF Libero", P.DEF, RS.LIBERO],
		["MID Anchor", P.MID, RS.ANCHOR_MID], ["MID BoxToBox", P.MID, RS.BOX_TO_BOX], ["MID Playmaker", P.MID, RS.DEEP_PLAYMAKER], ["MID Destroyer", P.MID, RS.BALL_WINNER], ["MID AttMid", P.MID, RS.ATTACKING_MID],
		["ATT Poacher", P.ATT, RS.POACHER], ["ATT TargetMan", P.ATT, RS.TARGET_MAN], ["ATT FalseNine", P.ATT, RS.FALSE_NINE], ["ATT InsideFwd", P.ATT, RS.INSIDE_FORWARD], ["ATT PressFwd", P.ATT, RS.PRESSING_FORWARD],
	]
	for rt in role_tests:
		var sx: float = 0.0; var s_st: float = 0.0; var sho: int = 0; var pas: int = 0; var tkl: int = 0; var fls: int = 0; var smp: int = 0; var cnt: int = 0
		for m in range(5):
			var eng := MatchSimulationEngine.new()
			var f: Dictionary = forms[0]
			eng.start_match("ROLE-%d-%d" % [int(rt[2]), m], "H", _build_lineup(gen, "RH-%d-%d" % [int(rt[2]), m], f, R.RARE), TacticsConfig.new(), "A", _build_lineup(gen, "RA-%d-%d" % [int(rt[2]), m], f, R.RARE), TacticsConfig.new())
			for ag in eng.agents:
				if ag.is_home and ag.slot_role == int(rt[1]): eng.debug_set_agent_role(ag.player.player_id, int(rt[2]))
			var st: int = 0
			while eng.is_running:
				eng.step(1.0 / 60.0); st += 1
				if st % 20 == 0:
					for ag in eng.agents:
						if ag.is_home and ag.slot_role == int(rt[1]): sx += ag.position.x; smp += 1
			for ag in eng.agents:
				if ag.is_home and ag.slot_role == int(rt[1]):
					cnt += 1; s_st += ag.stamina; sho += ag.match_shots; pas += ag.match_passes; tkl += ag.match_tackles; fls += ag.match_fouls
		var pc: float = float(maxi(1, cnt))
		print("[ROLE %-13s] AvgX=%3.0f | Stam=%4.1f%% | Sho=%.1f Pas=%.1f Tkl=%.1f F=%.2f" % [str(rt[0]), sx / float(maxi(1, smp)), s_st / pc, sho / pc, pas / pc, tkl / pc, fls / pc])
