class_name MainShellController
extends Control

## Top-level club navigation shell backed by res://scenes/main/MainShell.tscn.
## All 5 views and ClubDesignerModal are mounted directly inside MainShell.tscn.

const MOBILE_NAV_BREAKPOINT: float = 1180.0

@onready var _coins_label: Label = %CoinsLabel
@onready var _tokens_label: Label = %TokensLabel
@onready var _owned_label: Label = %OwnedLabel

@onready var _safe_area_margin: MarginContainer = %SafeAreaMargin
@onready var _content_margin: MarginContainer = %ContentMargin
@onready var _top_nav_tabs_host: HBoxContainer = %TopNavTabsHost
@onready var _bottom_nav_panel: PanelContainer = %MobileBottomNav
@onready var _bottom_nav_tabs_host: HBoxContainer = %BottomNavTabsHost
@onready var _dev_bar_panel: PanelContainer = %DevBarPanel

@onready var _packs_tab_btn: Button = %PacksTabButton
@onready var _collection_tab_btn: Button = %CollectionTabButton
@onready var _squad_tab_btn: Button = %SquadTabButton
@onready var _match_tab_btn: Button = %MatchTabButton
@onready var _mute_btn: Button = %MuteButton
@onready var _dev_toggle_btn: Button = %DevToggleButton
@onready var _brand_btn: Button = %BrandButton
@onready var _lab_btn: Button = %LabButton
@onready var _dev_coins_btn: Button = %DevCoinsButton
@onready var _dev_tokens_btn: Button = %DevTokensButton
@onready var _content_host: Control = %ContentHost

@onready var _top_club_badge: ClubBadgeControl = %ClubBadge
@onready var _top_club_name: Label = %ClubNameLabel

@onready var _packs_view: PackOpeningView = %PackOpeningView
@onready var _collection_view: CollectionView = %CollectionView
@onready var _squad_view: SquadTacticsView = %SquadTacticsView
@onready var _match_view: MatchView = %MatchdayView
@onready var _lab_view: Control = %CharacterPreview
@onready var _club_designer: ClubDesignerModal = %ClubDesignerModal

var _current_tab: int = 0
var _is_mobile_nav: bool = false
var _sim_safe_area: Array[int] = []


func _ready() -> void:
	_parse_sim_safe_area()
	_wire_shell_controls()
	_mount_views()
	CollectionManager.changed.connect(_update_currency_hud)
	ClubIdentity.changed.connect(_update_club_brand_hud)
	resized.connect(_update_responsive_nav)
	resized.connect(_apply_safe_area)
	_update_currency_hud()
	_update_club_brand_hud()
	show_tab(0)
	_update_responsive_nav()
	_apply_safe_area.call_deferred()
	_check_cli_modes()


func _parse_sim_safe_area() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--simulate-safe-area="):
			var parts: PackedStringArray = arg.substr("--simulate-safe-area=".length()).split(",")
			if parts.size() == 4:
				_sim_safe_area = [parts[0].to_int(), parts[1].to_int(), parts[2].to_int(), parts[3].to_int()]


func _apply_safe_area() -> void:
	var ml: int = 0; var mt: int = 0; var mr: int = 0; var mb: int = 0
	if _sim_safe_area.size() == 4:
		ml = _sim_safe_area[0]; mt = _sim_safe_area[1]; mr = _sim_safe_area[2]; mb = _sim_safe_area[3]
	elif OS.has_feature("mobile"):
		var win_sz: Vector2i = DisplayServer.window_get_size()
		var ui_sz: Vector2 = get_viewport_rect().size
		if win_sz.x > 0 and win_sz.y > 0 and ui_sz.x > 0.0 and ui_sz.y > 0.0:
			var win := Rect2(Vector2(DisplayServer.window_get_position()), Vector2(win_sz))
			var safe := Rect2(DisplayServer.get_display_safe_area())
			var inner: Rect2 = safe.intersection(win)
			if inner.has_area():
				var units: Vector2 = ui_sz / win.size
				var first: Vector2 = (inner.position - win.position) * units
				var last: Vector2 = (win.end - inner.end) * units
				ml = ceili(first.x); mt = ceili(first.y)
				mr = ceili(last.x); mb = ceili(last.y)
		# Keep shield badge, buttons & cards clear of phone rounded corners & Game Turbo edge
		ml = maxi(ml, 28)
		mr = maxi(mr, 28)
		mt = maxi(mt, 4)
		mb = maxi(mb, 6)
	_safe_area_margin.add_theme_constant_override("margin_left", ml)
	_safe_area_margin.add_theme_constant_override("margin_top", mt)
	_safe_area_margin.add_theme_constant_override("margin_right", mr)
	_safe_area_margin.add_theme_constant_override("margin_bottom", mb)
	if OS.has_feature("mobile") or not _sim_safe_area.is_empty():
		_content_margin.add_theme_constant_override("margin_left", 10)
		_content_margin.add_theme_constant_override("margin_right", 10)
		_content_margin.add_theme_constant_override("margin_top", 8)
		_content_margin.add_theme_constant_override("margin_bottom", 8)


func _exit_tree() -> void:
	if CollectionManager.changed.is_connected(_update_currency_hud):
		CollectionManager.changed.disconnect(_update_currency_hud)
	if ClubIdentity.changed.is_connected(_update_club_brand_hud):
		ClubIdentity.changed.disconnect(_update_club_brand_hud)


func _wire_shell_controls() -> void:
	_brand_btn.pressed.connect(func() -> void: AudioManager.play_click(); _club_designer.open())
	_packs_tab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(0))
	_collection_tab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(1))
	_squad_tab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(2))
	_match_tab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(3))

	_mute_btn.pressed.connect(func() -> void:
		AudioManager.toggle_mute()
		_mute_btn.icon = _load_icon("sound_off" if AudioManager.is_muted else "sound_on")
		_mute_btn.text = "Muted" if AudioManager.is_muted else "SFX"
	)
	_dev_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_dev_bar_panel.visible = not _dev_bar_panel.visible
	)
	_lab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(4))
	_dev_coins_btn.pressed.connect(func() -> void: AudioManager.play_click(); CollectionManager.add_coins(500))
	_dev_tokens_btn.pressed.connect(func() -> void: AudioManager.play_click(); CollectionManager.add_tokens(100))


func _mount_views() -> void:
	_squad_view.open_club_designer_requested.connect(func() -> void: _club_designer.open())


func _update_club_brand_hud() -> void:
	_top_club_badge.apply_from_club(ClubIdentity.data)
	_top_club_name.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))


static func _load_icon(icon_name: String) -> Texture2D:
	return ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D


func _update_responsive_nav() -> void:
	var want_mobile: bool = size.x < MOBILE_NAV_BREAKPOINT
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

	_packs_tab_btn.theme_type_variation = &"NavTabActiveButton" if index == 0 else &"NavTabButton"
	_collection_tab_btn.theme_type_variation = &"NavTabActiveButton" if index == 1 else &"NavTabButton"
	_squad_tab_btn.theme_type_variation = &"NavTabActiveButton" if index == 2 else &"NavTabButton"
	_match_tab_btn.theme_type_variation = &"NavTabActiveButton" if index == 3 else &"NavTabButton"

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
