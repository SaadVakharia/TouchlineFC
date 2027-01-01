class_name MainShellController
extends Control

## Top-level club navigation shell backed by res://scenes/main/MainShell.tscn.
## All 5 views and ClubDesignerModal are mounted directly inside MainShell.tscn.

const MOBILE_NAV_BREAKPOINT: float = 1180.0

@onready var _coins_label: Label = %CoinsLabel
@onready var _tokens_label: Label = %TokensLabel
@onready var _owned_label: Label = %OwnedLabel

@onready var _safe_area_margin: MarginContainer = %SafeAreaMargin
@onready var _top_nav_panel: PanelContainer = %TopNavPanel
@onready var _content_margin: MarginContainer = %ContentMargin
@onready var _home_btn: Button = %HomeButton
@onready var _section_crumb: Label = %SectionCrumb
@onready var _dev_bar_panel: PanelContainer = %DevBarPanel

@onready var _mute_btn: Button = %MuteButton
@onready var _settings_btn: Button = %SettingsButton
@onready var _dev_toggle_btn: Button = %DevToggleButton
@onready var _brand_btn: Button = %BrandButton
@onready var _lab_btn: Button = %LabButton
@onready var _dev_coins_btn: Button = %DevCoinsButton
@onready var _dev_tokens_btn: Button = %DevTokensButton
@onready var _content_host: Control = %ContentHost

@onready var _top_club_badge: ClubBadgeControl = %ClubBadge
@onready var _top_club_name: Label = %ClubNameLabel
@onready var _album_pill: PanelContainer = %AlbumPill

@onready var _hub_view: HomeHubView = %HomeHubView
@onready var _packs_view: PackOpeningView = %PackOpeningView
@onready var _collection_view: CollectionView = %CollectionView
@onready var _squad_view: SquadTacticsView = %SquadTacticsView
@onready var _match_view: MatchView = %MatchdayView
@onready var _lab_view: Control = %CharacterPreview
@onready var _settings_view: SettingsView = %SettingsView
@onready var _league_view: LeagueView = %LeagueView
@onready var _club_designer: ClubDesignerModal = %ClubDesignerModal

var _current_tab: int = 5
var _sim_safe_area: Array[int] = []
var _mp_lobby: MultiplayerLobbyModal = null


func _ready() -> void:
	_parse_sim_safe_area()
	_wire_shell_controls()
	_mount_views()
	CollectionManager.changed.connect(_update_currency_hud)
	ClubIdentity.changed.connect(_update_club_brand_hud)
	GameSettings.changed.connect(_on_settings_changed)
	resized.connect(_apply_safe_area)
	_update_currency_hud()
	_update_club_brand_hud()
	_sync_mute_button()
	_enable_mobile_touch_scrolling()
	show_tab(5)
	_apply_safe_area.call_deferred()
	_check_cli_modes()


class SplashPitchBackdrop extends Control:
	func _draw() -> void:
		var sz: Vector2 = size
		draw_rect(Rect2(Vector2.ZERO, sz), UiTheme.BG_DEEP)
		var stripe_w: float = maxf(64.0, sz.x / 14.0)
		var idx: int = 0
		var x: float = 0.0
		while x < sz.x:
			var col: Color = Color(0.075, 0.115, 0.090, 0.72) if idx % 2 == 0 else Color(0.058, 0.090, 0.072, 0.72)
			draw_rect(Rect2(x, 0.0, stripe_w + 1.0, sz.y), col)
			x += stripe_w
			idx += 1
		# Subtle dark stadium vignette + chalk pitch markings watermark
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.055, 0.063, 0.059, 0.42))
		var chalk := Color(0.93, 0.95, 0.94, 0.09)
		var pad: float = 28.0
		draw_rect(Rect2(pad, pad, sz.x - pad * 2.0, sz.y - pad * 2.0), chalk, false, 2.0)
		draw_line(Vector2(sz.x * 0.5, pad), Vector2(sz.x * 0.5, sz.y - pad), chalk, 2.0)
		draw_arc(sz * 0.5, minf(sz.x, sz.y) * 0.24, 0.0, TAU, 48, chalk, 2.0)
		# Soft emerald radial glow behind crest
		var glow_c := Vector2(sz.x * 0.5, sz.y * 0.40)
		for g in range(4):
			var gr: float = lerpf(160.0, 56.0, float(g) / 3.0)
			draw_circle(glow_c, gr, Color(0.20, 0.70, 0.43, 0.045))


func _build_boot_splash(auto_dismiss: bool = true) -> Control:
	var overlay := Control.new()
	overlay.name = "BootSplashOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 200
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var bg := SplashPitchBackdrop.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(380, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	var crest := TextureRect.new()
	crest.texture = ResourceLoader.load("res://assets/branding/touchline_crest.png") as Texture2D
	crest.custom_minimum_size = Vector2(116, 116)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(crest)

	var title := Label.new()
	title.text = "TOUCHLINE FC"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_display_font(title, 48)
	title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 3)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "7v7 Football Manager · Card Collector"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color.html("#8CE0B0"))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	var bar_bg := PanelContainer.new()
	bar_bg.custom_minimum_size = Vector2(340, 12)
	bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar_bg.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 6, 2, 2, Color(1, 1, 1, 0.14), 1))
	vbox.add_child(bar_bg)

	var bar_track := Control.new()
	bar_track.custom_minimum_size = Vector2(334, 6)
	bar_bg.add_child(bar_track)
	var bar_fill := ColorRect.new()
	bar_fill.color = UiTheme.ACCENT
	bar_fill.anchor_bottom = 1.0
	bar_fill.anchor_right = 0.18 if auto_dismiss else 0.72
	bar_track.add_child(bar_fill)

	var status_lbl := Label.new()
	status_lbl.text = "Preparing 7v7 match engine..." if not auto_dismiss else "Loading club roster..."
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 15)
	status_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	vbox.add_child(status_lbl)

	# Bottom version & platform footer
	var footer_margin := MarginContainer.new()
	footer_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer_margin.offset_top = -54
	footer_margin.add_theme_constant_override("margin_left", 24)
	footer_margin.add_theme_constant_override("margin_right", 24)
	footer_margin.add_theme_constant_override("margin_bottom", 14)
	footer_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(footer_margin)

	var frow := HBoxContainer.new()
	frow.alignment = BoxContainer.ALIGNMENT_CENTER
	frow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_margin.add_child(frow)

	var ver_str: String = str(ProjectSettings.get_setting("application/config/version", "0.5.1-prototype"))
	var ver_pill := PanelContainer.new()
	ver_pill.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.08, 0.16, 0.11, 0.90), 6, 10, 3, Color(0.20, 0.70, 0.43, 0.48), 1))
	var ver_lbl := Label.new()
	ver_lbl.text = "v%s" % ver_str
	ver_lbl.add_theme_font_size_override("font_size", 15)
	ver_lbl.add_theme_color_override("font_color", Color.html("#86EFAC"))
	ver_pill.add_child(ver_lbl)
	frow.add_child(ver_pill)

	var mid_hint := Label.new()
	mid_hint.text = "Tap anywhere to continue"
	mid_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_hint.add_theme_font_size_override("font_size", 14)
	mid_hint.add_theme_color_override("font_color", Color(0.64, 0.68, 0.66, 0.55))
	frow.add_child(mid_hint)

	var right_meta := Label.new()
	right_meta.text = "Godot 4.8 · 7v7 · Free to Play"
	right_meta.add_theme_font_size_override("font_size", 14)
	right_meta.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	frow.add_child(right_meta)

	var dismissed := [false]
	var dismiss_fn := func() -> void:
		if dismissed[0] or not is_instance_valid(overlay):
			return
		dismissed[0] = true
		var ft := overlay.create_tween()
		ft.tween_property(overlay, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ft.tween_callback(overlay.queue_free)

	overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			dismiss_fn.call()
	)

	if auto_dismiss:
		var tw := overlay.create_tween()
		tw.tween_property(bar_fill, "anchor_right", 0.56, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(status_lbl): status_lbl.text = "Preparing 7v7 match engine..."
		)
		tw.tween_property(bar_fill, "anchor_right", 0.90, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(status_lbl): status_lbl.text = "Ready for kickoff!"
		)
		tw.tween_property(bar_fill, "anchor_right", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.18)
		tw.tween_callback(dismiss_fn)

	return overlay


func _enable_mobile_touch_scrolling() -> void:
	for n in find_children("*", "ScrollContainer", true, false):
		var sc: ScrollContainer = n as ScrollContainer
		if sc == null:
			continue
		UiTheme.enable_touch_scroll(sc, true)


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
	_apply_content_margins()
	_apply_responsive_nav()


func _apply_responsive_nav() -> void:
	var w: float = get_viewport_rect().size.x
	var compact: bool = w < 980.0
	var ultra: bool = w < 780.0
	if _album_pill != null:
		_album_pill.visible = not compact
	if _top_club_name != null:
		_top_club_name.visible = not compact
	if _section_crumb != null:
		_section_crumb.visible = (_current_tab != 5 and _current_tab != 3) and not compact
	if _mute_btn != null:
		_mute_btn.text = "" if ultra else ("Muted" if AudioManager.is_muted else "SFX")
		_mute_btn.custom_minimum_size = Vector2(44 if ultra else 72, 38)
	if _dev_toggle_btn != null:
		_dev_toggle_btn.text = "" if ultra else "Dev"
		_dev_toggle_btn.custom_minimum_size = Vector2(44 if ultra else 68, 38)


func _exit_tree() -> void:
	if CollectionManager.changed.is_connected(_update_currency_hud):
		CollectionManager.changed.disconnect(_update_currency_hud)
	if ClubIdentity.changed.is_connected(_update_club_brand_hud):
		ClubIdentity.changed.disconnect(_update_club_brand_hud)
	if GameSettings.changed.is_connected(_on_settings_changed):
		GameSettings.changed.disconnect(_on_settings_changed)


func _on_settings_changed() -> void:
	_sync_mute_button()
	_apply_safe_area.call_deferred()


func _sync_mute_button() -> void:
	_mute_btn.icon = _load_icon("sound_off" if AudioManager.is_muted else "sound_on")
	_apply_responsive_nav()


func _wire_shell_controls() -> void:
	_home_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(5))
	_brand_btn.pressed.connect(func() -> void: AudioManager.play_click(); _club_designer.open())

	_mute_btn.pressed.connect(func() -> void:
		GameSettings.set_master_muted(not AudioManager.is_muted)
	)
	_settings_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		show_tab(6)
	)
	_dev_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_dev_bar_panel.visible = not _dev_bar_panel.visible
	)
	_lab_btn.pressed.connect(func() -> void: AudioManager.play_click(); show_tab(4))
	_dev_coins_btn.pressed.connect(func() -> void: AudioManager.play_click(); CollectionManager.add_coins(500))
	_dev_tokens_btn.pressed.connect(func() -> void: AudioManager.play_click(); CollectionManager.add_tokens(100))


func _mount_views() -> void:
	_hub_view.navigate_requested.connect(show_tab)
	_hub_view.open_multiplayer_requested.connect(func() -> void:
		if _mp_lobby != null:
			_mp_lobby.open()
	)
	_squad_view.open_club_designer_requested.connect(func() -> void: _club_designer.open())
	_settings_view.open_club_designer_requested.connect(func() -> void: _club_designer.open())
	_league_view.kickoff_requested.connect(func() -> void: show_tab(3))
	_match_view.home_requested.connect(func() -> void:
		if MultiplayerClient.conn_state != MultiplayerClient.ConnState.DISCONNECTED:
			MultiplayerClient.leave_room()
		show_tab(5)
	)
	_mp_lobby = MultiplayerLobbyModal.new()
	add_child(_mp_lobby)
	_mp_lobby.online_match_ready.connect(func(seed_val: int, local_role: int) -> void:
		_match_view.start_online_match(seed_val, local_role)
		show_tab(3)
	)


func _update_club_brand_hud() -> void:
	_top_club_badge.apply_from_club(ClubIdentity.data)
	_top_club_name.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))


static func _load_icon(icon_name: String) -> Texture2D:
	return ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D


func _apply_content_margins() -> void:
	if _current_tab == 3:
		_content_margin.add_theme_constant_override("margin_left", 0)
		_content_margin.add_theme_constant_override("margin_right", 0)
		_content_margin.add_theme_constant_override("margin_top", 0)
		_content_margin.add_theme_constant_override("margin_bottom", 0)
	elif OS.has_feature("mobile") or not _sim_safe_area.is_empty():
		_content_margin.add_theme_constant_override("margin_left", 10)
		_content_margin.add_theme_constant_override("margin_right", 10)
		_content_margin.add_theme_constant_override("margin_top", 8)
		_content_margin.add_theme_constant_override("margin_bottom", 8)
	else:
		_content_margin.add_theme_constant_override("margin_left", 14)
		_content_margin.add_theme_constant_override("margin_right", 14)
		_content_margin.add_theme_constant_override("margin_top", 10)
		_content_margin.add_theme_constant_override("margin_bottom", 10)


func show_tab(index: int) -> void:
	_current_tab = index
	_hub_view.visible = index == 5
	_packs_view.visible = index == 0
	_collection_view.visible = index == 1
	_squad_view.visible = index == 2
	_match_view.visible = index == 3
	_lab_view.visible = index == 4
	_settings_view.visible = index == 6
	_league_view.visible = index == 7
	if index == 7 and _league_view != null:
		_league_view.refresh()

	var is_match: bool = index == 3
	_top_nav_panel.visible = not is_match
	if is_match:
		_dev_bar_panel.visible = false
	_home_btn.visible = index != 5 and not is_match
	match index:
		0: _section_crumb.text = "· Scout packs"
		1: _section_crumb.text = "· Club album"
		2: _section_crumb.text = "· Squad & tactics"
		4: _section_crumb.text = "· Generator lab"
		6: _section_crumb.text = "· Settings"
		7: _section_crumb.text = "· 8-Club League"
	_apply_content_margins()
	_apply_responsive_nav()

	if index != 3:
		AudioManager.set_match_crowd_ambience(false)
	if index == 5:
		_hub_view.refresh()
	elif index == 1:
		_collection_view.ensure_fresh()
	elif index == 2:
		_squad_view.ensure_fresh()
	elif index == 6:
		_settings_view.refresh()
	elif index == 7:
		_league_view.refresh()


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
	var audit_scales_dir: String = ""
	var audit_modals_dir: String = ""
	var match_frames_dir: String = ""
	var record_corners_dir: String = ""
	var record_gk_dir: String = ""
	var record_shots_dir: String = ""
	var record_pen_dir: String = ""
	var record_throw_dir: String = ""
	var capture_splash_path: String = ""
	var run_match_test: bool = false
	var run_touch_test: bool = false
	var run_fk_test: bool = false
	var run_sp_test: bool = false
	var run_perf: bool = false
	var mobile_capture: bool = false
	var mp_server_match: bool = false
	var mp_ws_url: String = "ws://127.0.0.1:8787"
	var mp_room_code: String = ""
	var mp_seed: int = 1337

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-screens="):
			out_dir = arg.substr("--capture-screens=".length())
		elif arg.begins_with("--audit-scales="):
			audit_scales_dir = arg.substr("--audit-scales=".length())
		elif arg.begins_with("--audit-modals="):
			audit_modals_dir = arg.substr("--audit-modals=".length())
		elif arg == "--mobile":
			mobile_capture = true
		elif arg.begins_with("--capture-match-frames="):
			match_frames_dir = arg.substr("--capture-match-frames=".length())
		elif arg.begins_with("--record-corners="):
			record_corners_dir = arg.substr("--record-corners=".length())
		elif arg.begins_with("--record-gk-hands="):
			record_gk_dir = arg.substr("--record-gk-hands=".length())
		elif arg.begins_with("--record-shots="):
			record_shots_dir = arg.substr("--record-shots=".length())
		elif arg.begins_with("--record-penalties="):
			record_pen_dir = arg.substr("--record-penalties=".length())
		elif arg.begins_with("--record-throwins="):
			record_throw_dir = arg.substr("--record-throwins=".length())
		elif arg.begins_with("--capture-splash="):
			capture_splash_path = arg.substr("--capture-splash=".length())
		elif arg == "--test-match-sim":
			run_match_test = true
		elif arg == "--test-touch":
			run_touch_test = true
		elif arg == "--test-freekicks":
			run_fk_test = true
		elif arg == "--test-setpieces":
			run_sp_test = true
		elif arg == "--profile-perf":
			run_perf = true
		elif arg == "--mp-server-match":
			mp_server_match = true
		elif arg.begins_with("--ws-url="):
			mp_ws_url = arg.substr("--ws-url=".length())
		elif arg.begins_with("--room="):
			mp_room_code = arg.substr("--room=".length())
		elif arg.begins_with("--seed="):
			mp_seed = arg.substr("--seed=".length()).to_int()

	if mp_server_match:
		var runner_script: GDScript = load("res://scripts/multiplayer/headless_match_runner.gd") as GDScript
		var runner: Node = runner_script.new()
		add_child(runner)
		runner.call("start_runner", mp_ws_url, mp_room_code, mp_seed)
		return

	if run_sp_test:
		var sp_ok: bool = _run_set_pieces_and_roles_test()
		get_tree().quit(0 if sp_ok else 1)
		return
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
	if run_touch_test:
		var ok: bool = await _run_touch_tap_regression_test()
		get_tree().quit(0 if ok else 1)
		return
	if not audit_scales_dir.is_empty():
		await _audit_all_scales(audit_scales_dir)
		get_tree().quit(0)
		return
	if not audit_modals_dir.is_empty():
		await _audit_modals(audit_modals_dir)
		get_tree().quit(0)
		return
	if not match_frames_dir.is_empty():
		await _capture_match_frames(match_frames_dir)
		get_tree().quit(0)
		return
	if not record_corners_dir.is_empty():
		await _record_corner_scenarios(record_corners_dir)
		get_tree().quit(0)
		return
	if not record_gk_dir.is_empty():
		await _record_gk_hand_scenarios(record_gk_dir)
		get_tree().quit(0)
		return
	if not record_shots_dir.is_empty():
		await _record_shot_scenarios(record_shots_dir)
		get_tree().quit(0)
		return
	if not record_pen_dir.is_empty():
		await _record_penalty_scenarios(record_pen_dir)
		get_tree().quit(0)
		return
	if not record_throw_dir.is_empty():
		await _record_throwin_scenarios(record_throw_dir)
		get_tree().quit(0)
		return
	if not capture_splash_path.is_empty():
		_build_boot_splash(false)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(capture_splash_path)
		get_tree().quit(0)
		return
	if out_dir.is_empty():
		if OS.has_feature("web"):
			# Web already displays the unified HTML splash shell; wait 2 frames so HomeHubView
			# is fully painted on the WebGL canvas, then fade the HTML overlay out once (zero FOUC).
			await get_tree().process_frame
			await get_tree().process_frame
			JavaScriptBridge.eval("window.__tfcReady && window.__tfcReady()")
		else:
			_build_boot_splash(true)
		return

	if mobile_capture:
		get_window().size = Vector2i(430, 860)
		await get_tree().process_frame
		await get_tree().process_frame

	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(5)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("00_home_hub.png"))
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
	show_tab(7)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("07_league_table.png"))
	for pair in [[1, "07_league_fixtures.png"], [2, "07_league_players.png"], [3, "07_league_clubs.png"], [4, "07_league_history.png"]]:
		_league_view._select_tab(int(pair[0]))
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(str(pair[1])))
	_league_view._select_tab(0)
	show_tab(6)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("06_settings.png"))
	var prev_scale: float = get_tree().root.content_scale_factor
	get_tree().root.content_scale_factor = 2.0
	await get_tree().process_frame
	await get_tree().process_frame
	_apply_safe_area()
	_settings_view.refresh()
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("06_settings_200.png"))
	get_tree().root.content_scale_factor = prev_scale
	get_tree().quit(0)


func _run_touch_tap_regression_test() -> bool:
	var all_ok: bool = true
	# 1. Club Album: Android emulated tap opens PlayerDetailModal; swipe does not
	show_tab(1)
	await get_tree().process_frame
	await get_tree().process_frame
	var col_track: Control = _collection_view.get_node("%VirtualTrack") as Control
	var col_modal: PlayerDetailModal = _collection_view.get_node("%PlayerDetailModal") as PlayerDetailModal
	var first_card: CardView = col_track.get_child(0) as CardView
	var st_down := InputEventScreenTouch.new(); st_down.pressed = true; st_down.position = Vector2(20, 20)
	var mb_down := InputEventMouseButton.new(); mb_down.button_index = MOUSE_BUTTON_LEFT; mb_down.pressed = true; mb_down.global_position = Vector2(300, 300)
	var mb_up_swipe := InputEventMouseButton.new(); mb_up_swipe.button_index = MOUSE_BUTTON_LEFT; mb_up_swipe.pressed = false; mb_up_swipe.global_position = Vector2(300, 360)
	var st_up_swipe := InputEventScreenTouch.new(); st_up_swipe.pressed = false; st_up_swipe.position = Vector2(20, 80)
	first_card._gui_input(st_down); first_card._gui_input(mb_down); first_card._gui_input(st_up_swipe); first_card._gui_input(mb_up_swipe)
	var swipe_blocked: bool = not col_modal.visible
	var mb_up_tap := InputEventMouseButton.new(); mb_up_tap.button_index = MOUSE_BUTTON_LEFT; mb_up_tap.pressed = false; mb_up_tap.global_position = Vector2(304, 302)
	var st_up_tap := InputEventScreenTouch.new(); st_up_tap.pressed = false; st_up_tap.position = Vector2(24, 22)
	first_card._gui_input(st_down); first_card._gui_input(mb_down); first_card._gui_input(st_up_tap); first_card._gui_input(mb_up_tap)
	var album_opened: bool = col_modal.visible
	col_modal.visible = false
	print("[TOUCH] album_swipe_ignored=", swipe_blocked, " album_tap_opens_modal=", album_opened)
	all_ok = all_ok and swipe_blocked and album_opened

	# 2. Pack Opening: Open pack + tap each face-down card to reveal all 3
	var prev_coins: int = CollectionManager.coins
	if CollectionManager.coins < 200:
		CollectionManager.add_coins(200)
	show_tab(0)
	await get_tree().process_frame
	await get_tree().process_frame
	var bronze_btn: Button = _packs_view.get_node("%BronzePackCard").get_node("%OpenButton") as Button
	bronze_btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var reveal_row: HBoxContainer = _packs_view.get_node("%RevealRow") as HBoxContainer
	var revealed_count: int = 0
	for ch in reveal_row.get_children():
		if ch is CardView:
			var pc: CardView = ch as CardView
			pc._gui_input(st_down); pc._gui_input(mb_down); pc._gui_input(st_up_tap); pc._gui_input(mb_up_tap)
			await get_tree().create_timer(0.55).timeout
			if pc.is_revealed:
				revealed_count += 1
	print("[TOUCH] pack_cards_flipped=", revealed_count, "/3")
	all_ok = all_ok and revealed_count == 3
	CollectionManager.coins = prev_coins
	return all_ok


func _audit_modals(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(2)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("squad_thinner.png"))
	_club_designer.open()
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("modal_club_designer.png"))
	_club_designer.visible = false
	var owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	if not owned.is_empty():
		var p_modal: PlayerDetailModal = _squad_view.get_node("%PlayerDetailModal") as PlayerDetailModal
		p_modal.open_for_player(owned[0])
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("modal_player_detail.png"))
		p_modal.visible = false


func _audit_all_scales(base_dir: String) -> void:
	var scales: Array[float] = [1.0, 1.25, 1.5, 1.75, 2.0]
	var tabs: Array[Array] = [
		[5, "hub"],
		[0, "packs"],
		[1, "album"],
		[2, "squad"],
		[3, "matchday"],
		[6, "settings"],
	]
	var prev_scale: float = get_tree().root.content_scale_factor
	for sc in scales:
		var tag: String = "s_%03d" % int(roundf(sc * 100.0))
		var sdir: String = base_dir.path_join(tag)
		DirAccess.make_dir_recursive_absolute(sdir)
		get_tree().root.content_scale_factor = sc
		await get_tree().process_frame
		await get_tree().process_frame
		_apply_safe_area()
		var vp_sz: Vector2 = get_viewport_rect().size
		print("=== SCALE %.2fx  canvas=%.0fx%.0f ===" % [sc, vp_sz.x, vp_sz.y])
		for t in tabs:
			show_tab(int(t[0]))
			await get_tree().process_frame
			await get_tree().process_frame
			await get_tree().process_frame
			var off: Array[String] = _find_offscreen_controls(Rect2(Vector2.ZERO, vp_sz).grow(2.0))
			print("  [%s] offscreen=%d %s" % [str(t[1]), off.size(), (", ".join(off.slice(0, 4))) if not off.is_empty() else ""])
			get_viewport().get_texture().get_image().save_png(sdir.path_join("%s.png" % str(t[1])))
	get_tree().root.content_scale_factor = prev_scale


func _find_offscreen_controls(bounds: Rect2) -> Array[String]:
	var out: Array[String] = []
	for n in find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var p: Node = c.get_parent()
		var skip: bool = false
		while p != null:
			if p is ScrollContainer or p.name == "PitchHost":
				skip = true
				break
			p = p.get_parent()
		if skip:
			continue
		var r: Rect2 = c.get_global_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		if not bounds.encloses(r):
			out.append("%s(%.0f,%.0f %.0fx%.0f)" % [c.name, r.position.x, r.position.y, r.size.x, r.size.y])
	return out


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


func _record_corner_scenarios(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_match_view.debug_prepare_live_pitch()
	# Pause live _process stepping so we control deterministic frame steps cleanly
	_match_view.set_process(false)

	var eng: MatchSimulationEngine = _match_view.debug_get_engine()
	var scenarios: Array = [
		{"id": "01_home_left_balanced", "for_home": true, "spot": Vector2(MatchSimulationEngine.PITCH_WIDTH - 22.0, 22.0), "ment": 55, "style": TacticsConfig.PlayStyle.PASSING_GAME, "tempo": 55, "opp_mark": TacticsConfig.MarkingStyle.ZONAL, "late_trail": false},
		{"id": "02_home_right_attacking", "for_home": true, "spot": Vector2(MatchSimulationEngine.PITCH_WIDTH - 22.0, MatchSimulationEngine.PITCH_HEIGHT - 22.0), "ment": 84, "style": TacticsConfig.PlayStyle.WING_PLAY, "tempo": 78, "opp_mark": TacticsConfig.MarkingStyle.MAN_MARKING, "late_trail": false},
		{"id": "03_home_left_defensive", "for_home": true, "spot": Vector2(MatchSimulationEngine.PITCH_WIDTH - 22.0, 22.0), "ment": 25, "style": TacticsConfig.PlayStyle.COUNTER_ATTACK, "tempo": 50, "opp_mark": TacticsConfig.MarkingStyle.ZONAL, "late_trail": false},
		{"id": "04_home_right_late_gk", "for_home": true, "spot": Vector2(MatchSimulationEngine.PITCH_WIDTH - 22.0, MatchSimulationEngine.PITCH_HEIGHT - 22.0), "ment": 85, "style": TacticsConfig.PlayStyle.LONG_BALL, "tempo": 70, "opp_mark": TacticsConfig.MarkingStyle.MAN_MARKING, "late_trail": true},
		{"id": "05_away_left_attacking", "for_home": false, "spot": Vector2(22.0, MatchSimulationEngine.PITCH_HEIGHT - 22.0), "ment": 78, "style": TacticsConfig.PlayStyle.WING_PLAY, "tempo": 68, "opp_mark": TacticsConfig.MarkingStyle.ZONAL, "late_trail": false},
	]

	for sc in scenarios:
		_match_view.debug_prepare_live_pitch()
		var sid: String = str(sc["id"])
		var sdir: String = out_dir.path_join(sid)
		DirAccess.make_dir_recursive_absolute(sdir)
		var for_home: bool = bool(sc["for_home"])
		# Reset player positions to realistic mid-pitch open-play positions before corner whistle
		for a in eng.agents:
			if a.slot_role == CharacterEnums.PlayerPosition.GK:
				a.position = Vector2(44.0 if a.is_home else MatchSimulationEngine.PITCH_WIDTH - 44.0, MatchSimulationEngine.GOAL_CENTER_Y)
			else:
				var bx: float = lerpf(320.0, 740.0, 0.55 if a.is_home else 0.45) + float((a.index % 5) - 2) * 55.0
				var by: float = lerpf(70.0, MatchSimulationEngine.PITCH_HEIGHT - 70.0, a.anchor_y_ratio)
				a.position = Vector2(clampf(bx, 110.0, MatchSimulationEngine.PITCH_WIDTH - 110.0), by)
			a.velocity = Vector2.ZERO
			a.action_cooldown = 0.0
		if for_home:
			eng.home_tactics.mentality = int(sc["ment"])
			eng.home_tactics.style = int(sc["style"])
			eng.home_tactics.tempo = int(sc["tempo"])
			eng.away_tactics.marking = int(sc["opp_mark"])
		else:
			eng.away_tactics.mentality = int(sc["ment"])
			eng.away_tactics.style = int(sc["style"])
			eng.away_tactics.tempo = int(sc["tempo"])
			eng.home_tactics.marking = int(sc["opp_mark"])
		if bool(sc["late_trail"]):
			eng._half_time_triggered = true
			eng.elapsed_play_seconds = MatchSimulationEngine.HALF_DURATION_SECONDS * 1.92
			eng.stats.home_goals = 0
			eng.stats.away_goals = 1
		else:
			eng._half_time_triggered = false
			eng.elapsed_play_seconds = 18.0
			eng.stats.home_goals = 1
			eng.stats.away_goals = 1

		eng.debug_force_corner(for_home, sc["spot"] as Vector2)
		var snap: Dictionary = eng.debug_get_set_piece_debug_snapshot()
		print("[CORNER %s] taker=%s role=%s att_in_box=%d gk_in_box=%s" % [sid, str(snap.get("taker_name", "")), str(snap.get("role_tag", "")), int(snap.get("att_in_box", 0)), str(snap.get("gk_in_opp_box", false))])

		# Capture 20 frames at 0.22s intervals (~4.4s total: setup -> delivery -> box contest -> outcome)
		for fi in range(20):
			if fi > 0:
				_match_view.debug_step_and_sync(0.22)
			else:
				_match_view.debug_step_and_sync(0.02)
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(sdir.path_join("f_%02d.png" % fi))
			var ph_name: String = "SP" if eng.phase == MatchCommand.MatchPhase.SET_PIECE else ("GOAL" if eng.phase == MatchCommand.MatchPhase.GOAL_CELEBRATION else "PLAY")
			var own_n: String = eng.ball_owner.player.display_name if eng.ball_owner != null else "none"
			if fi % 2 == 0 or ph_name == "GOAL":
				print("  t=%.2fs [%s] ball=(%.0f,%.0f h=%.1f) shot=%s owner=%s" % [fi * 0.22, ph_name, eng.ball_pos.x, eng.ball_pos.y, eng.ball_height, str(eng.shot_in_flight), own_n])


func _record_gk_hand_scenarios(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_match_view.set_process(false)
	var eng: MatchSimulationEngine = _match_view.debug_get_engine()
	var P := CharacterEnums.PlayerPosition

	var cases: Array = [
		{"id": "01_home_gk_catch_and_throw", "home": true, "mode": "catch", "style": TacticsConfig.PlayStyle.PASSING_GAME},
		{"id": "02_away_gk_catch_and_punt", "home": false, "mode": "catch", "style": TacticsConfig.PlayStyle.LONG_BALL},
		{"id": "03_home_gk_backpass_feet", "home": true, "mode": "backpass", "style": TacticsConfig.PlayStyle.PASSING_GAME},
	]
	for c in cases:
		_match_view.debug_prepare_live_pitch()
		var cid: String = str(c["id"])
		var cdir: String = out_dir.path_join(cid)
		DirAccess.make_dir_recursive_absolute(cdir)
		var is_home: bool = bool(c["home"])
		var gk: MatchSimulationEngine.MatchAgent = null
		for a in eng.agents:
			if a.slot_role == P.GK:
				a.position = Vector2(46.0 if a.is_home else MatchSimulationEngine.PITCH_WIDTH - 46.0, MatchSimulationEngine.GOAL_CENTER_Y)
				if a.is_home == is_home:
					gk = a
			else:
				var bx: float = (260.0 if a.is_home else 390.0) if is_home else (570.0 if a.is_home else 700.0)
				bx += float((a.index % 3) - 1) * 85.0
				a.position = Vector2(clampf(bx, 150.0, MatchSimulationEngine.PITCH_WIDTH - 150.0), lerpf(90.0, MatchSimulationEngine.PITCH_HEIGHT - 90.0, a.anchor_y_ratio))
			a.velocity = Vector2.ZERO
			a.action_cooldown = 0.0
		if is_home:
			eng.home_tactics.style = int(c["style"])
		else:
			eng.away_tactics.style = int(c["style"])

		if str(c["mode"]) == "catch" and gk != null:
			eng._set_gk_hold_in_hands(gk)
			eng._gk_hold_timer = 1.15
		elif gk != null:
			# Teammate back-pass: GK receives at feet (gk_holding_ball must remain false)
			eng.last_touch_home = is_home
			eng.ball_owner = gk
			eng.gk_holding_ball = false
			eng.ball_height = 0.0
			eng.ball_pos = gk.position + Vector2(14.0 if is_home else -14.0, 0.0)
			gk.dribble_time = 0.0

		print("[GK %s] start hold=%s h=%.1f" % [cid, str(eng.gk_holding_ball), eng.ball_height])
		for fi in range(14):
			if fi > 0:
				_match_view.debug_step_and_sync(0.18)
			else:
				_match_view.debug_step_and_sync(0.02)
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(cdir.path_join("f_%02d.png" % fi))
			if fi % 2 == 0:
				print("  t=%.2fs hold=%s ball=(%.0f,%.0f h=%.1f) owner=%s" % [fi * 0.18, str(eng.gk_holding_ball), eng.ball_pos.x, eng.ball_pos.y, eng.ball_height, eng.ball_owner.player.display_name if eng.ball_owner != null else "none"])


func _record_shot_scenarios(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_match_view.set_process(false)
	var eng: MatchSimulationEngine = _match_view.debug_get_engine()
	var P := CharacterEnums.PlayerPosition
	var ST := MatchSimulationEngine.ShotType

	var cases: Array = [
		{"id": "01_low_drive", "type": ST.LOW_DRIVE, "pos": Vector2(825.0, 260.0), "gk_x": 924.0},
		{"id": "02_finesse_curl", "type": ST.FINESSE, "pos": Vector2(760.0, 200.0), "gk_x": 920.0},
		{"id": "03_power_thunderbolt", "type": ST.POWER, "pos": Vector2(720.0, 290.0), "gk_x": 924.0},
		{"id": "04_chip_over_rushing_gk", "type": ST.CHIP, "pos": Vector2(785.0, 275.0), "gk_x": 862.0},
		{"id": "05_trivela_swerve", "type": ST.TRIVELA, "pos": Vector2(765.0, 355.0), "gk_x": 920.0},
		{"id": "06_volley_strike", "type": ST.VOLLEY, "pos": Vector2(842.0, 295.0), "gk_x": 924.0},
	]
	for c in cases:
		_match_view.debug_prepare_live_pitch()
		var cid: String = str(c["id"])
		var cdir: String = out_dir.path_join(cid)
		DirAccess.make_dir_recursive_absolute(cdir)
		eng.ball_trail.clear()
		var shooter: MatchSimulationEngine.MatchAgent = null
		for a in eng.agents:
			if a.slot_role == P.GK:
				a.position = Vector2(46.0 if a.is_home else float(c["gk_x"]), MatchSimulationEngine.GOAL_CENTER_Y)
			elif a.is_home and a.slot_role == P.ATT and shooter == null:
				shooter = a
				a.position = c["pos"] as Vector2
			else:
				a.position = Vector2(520.0 if a.is_home else 640.0, lerpf(85.0, MatchSimulationEngine.PITCH_HEIGHT - 85.0, a.anchor_y_ratio))
			a.velocity = Vector2.ZERO
			a.action_cooldown = 0.0
		eng.debug_force_shot(true, int(c["type"]))
		print("[SHOT %s] type=%d v=(%.0f,%.0f) vz=%.0f curve=(%.0f,%.0f)" % [cid, int(c["type"]), eng.ball_vel.x, eng.ball_vel.y, eng.ball_vz, eng._ball_curve.x, eng._ball_curve.y])
		for fi in range(12):
			if fi > 0:
				_match_view.debug_step_and_sync(0.08)
			else:
				_match_view.debug_step_and_sync(0.02)
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(cdir.path_join("f_%02d.png" % fi))
			if fi % 2 == 0 or eng.phase == MatchCommand.MatchPhase.GOAL_CELEBRATION:
				print("  t=%.2fs ball=(%.0f,%.0f h=%.1f) shot=%s phase=%d" % [fi * 0.08, eng.ball_pos.x, eng.ball_pos.y, eng.ball_height, str(eng.shot_in_flight), eng.phase])


func _record_penalty_scenarios(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_match_view.set_process(false)
	var eng: MatchSimulationEngine = _match_view.debug_get_engine()

	# 1. Attacker UI (6-zone + Placed/Power/Panenka + Portrait H2H)
	_match_view.spectator_live_feed_mode = false
	_match_view.debug_prepare_live_pitch()
	eng.debug_force_penalty(true)
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("01_pen_attacker_ui.png"))

	# 2. Attacker locks Panenka & Keeper dives -> PANENKA GOAL!
	eng.queue_command(MatchCommand.make(MatchCommand.CommandType.PENALTY_AIM, true, MatchCommand.pack_penalty_aim(MatchCommand.PenaltyZone.TOP_CENTER, MatchCommand.PenaltyStyle.PANENKA)))
	eng.queue_command(MatchCommand.make(MatchCommand.CommandType.GK_DIVE, false, MatchCommand.PenaltyZone.LOW_LEFT))
	eng.flush_pending_commands()
	await get_tree().create_timer(0.55).timeout
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("02_pen_panenka_result.png"))

	# 3. Defender (GK) UI with scouting intel & HOLD CENTER
	_match_view.debug_prepare_live_pitch()
	eng.debug_force_penalty(false)
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("03_pen_defender_ui.png"))

	# 4. Spectator Live-Feed UI (both managers locking in!)
	_match_view.spectator_live_feed_mode = true
	_match_view.debug_prepare_live_pitch()
	eng.debug_force_penalty(true)
	eng.penalty_side_locked.emit(false)
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("04_pen_spectator_live_feed.png"))
	_match_view.spectator_live_feed_mode = false
	print("Saved 4 penalty showcase screenshots to %s" % out_dir)


func _record_throwin_scenarios(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	show_tab(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_match_view.set_process(false)
	var eng: MatchSimulationEngine = _match_view.debug_get_engine()
	var P := CharacterEnums.PlayerPosition

	var cases: Array = [
		{"id": "01_midfield_short_throw", "spot": Vector2(490.0, 20.0), "style": TacticsConfig.PlayStyle.PASSING_GAME, "ment": 50},
		{"id": "02_attacking_long_throw", "spot": Vector2(780.0, MatchSimulationEngine.PITCH_HEIGHT - 20.0), "style": TacticsConfig.PlayStyle.LONG_BALL, "ment": 84},
	]
	for c in cases:
		_match_view.debug_prepare_live_pitch()
		var cid: String = str(c["id"])
		var cdir: String = out_dir.path_join(cid)
		DirAccess.make_dir_recursive_absolute(cdir)
		var spot: Vector2 = c["spot"] as Vector2
		for a in eng.agents:
			if a.slot_role == P.GK:
				a.position = Vector2(44.0 if a.is_home else MatchSimulationEngine.PITCH_WIDTH - 44.0, MatchSimulationEngine.GOAL_CENTER_Y)
			else:
				a.position = Vector2(clampf(spot.x + float((a.index % 5) - 2) * 60.0, 120.0, MatchSimulationEngine.PITCH_WIDTH - 120.0), lerpf(70.0, MatchSimulationEngine.PITCH_HEIGHT - 70.0, a.anchor_y_ratio))
			a.velocity = Vector2.ZERO
			a.action_cooldown = 0.0
		eng.home_tactics.style = int(c["style"])
		eng.home_tactics.mentality = int(c["ment"])
		eng.debug_force_throw_in(true, spot)
		print("[THROW %s] spot=%s" % [cid, str(spot)])
		for fi in range(16):
			if fi > 0:
				_match_view.debug_step_and_sync(0.18)
			else:
				_match_view.debug_step_and_sync(0.02)
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(cdir.path_join("f_%02d.png" % fi))
			if fi % 2 == 0:
				print("  t=%.2fs hold=%s ball=(%.0f,%.0f h=%.1f) owner=%s" % [fi * 0.18, str(eng.throw_in_holding_ball), eng.ball_pos.x, eng.ball_pos.y, eng.ball_height, eng.ball_owner.player.display_name if eng.ball_owner != null else "none"])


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
	var dc_match: float = 0.0
	var last: int = Time.get_ticks_usec()
	for _f in range(90):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		fts.append((now - last) / 1000.0)
		last = now
		dc_match += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	fts.sort()

	# Populate 60 cards in-memory to benchmark Club Album + Squad Tactics
	var cg := CharacterGenerator.new()
	var need_cards: int = maxi(0, 60 - CollectionManager.get_owned_characters().size())
	for ci in range(need_cards):
		var c: CharacterData = cg.generate_player(ci % 4, [0, 1, 2, 3][ci % 4], 91000 + ci)
		CollectionManager.add_character(c)
	show_tab(1)
	for _w in range(20):
		await get_tree().process_frame
	var fts_col: Array[float] = []
	var dc_col: float = 0.0
	last = Time.get_ticks_usec()
	for _f in range(90):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		fts_col.append((now - last) / 1000.0)
		last = now
		dc_col += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	fts_col.sort()

	# Measure Club Album active scroll (panning 120px/frame)
	var fts_scr: Array[float] = []
	var scroll_node: ScrollContainer = _collection_view.get_node_or_null("%GridScroll") as ScrollContainer
	last = Time.get_ticks_usec()
	for sf in range(45):
		if scroll_node != null:
			scroll_node.scroll_horizontal = sf * 90
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		fts_scr.append((now - last) / 1000.0)
		last = now
	fts_scr.sort()

	show_tab(2)
	for _w in range(20):
		await get_tree().process_frame
	var fts_sq: Array[float] = []
	var dc_sq: float = 0.0
	last = Time.get_ticks_usec()
	for _f in range(90):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		fts_sq.append((now - last) / 1000.0)
		last = now
		dc_sq += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	fts_sq.sort()

	print("=== PERF PROFILE (GDScript 2.0) ===")
	print("OwnedPlayers=%d" % CollectionManager.owned_count)
	print("AddCoins=%.2fms  AddTokens=%.2fms  RecordGoal=%.2fms" % [add_c, add_t, rec_g])
	print("TabCold: Col=%.2fms  Squad=%.2fms  Match=%.2fms  Packs=%.2fms" % [tc1, tc2, tc3, tc0])
	print("OpenGoldPack=%.2fms" % pack_ms)
	print("MatchFrames(90):  p50=%.2fms p95=%.2fms max=%.2fms | draw_calls=%.0f" % [fts[45], fts[85], fts[89], dc_match / 90.0])
	print("AlbumStatic(90):  p50=%.2fms p95=%.2fms max=%.2fms | draw_calls=%.0f" % [fts_col[45], fts_col[85], fts_col[89], dc_col / 90.0])
	print("AlbumScroll(45):  p50=%.2fms p95=%.2fms max=%.2fms" % [fts_scr[22], fts_scr[42], fts_scr[44]])
	print("SquadStatic(90):  p50=%.2fms p95=%.2fms max=%.2fms | draw_calls=%.0f" % [fts_sq[45], fts_sq[85], fts_sq[89], dc_sq / 90.0])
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


func _run_set_pieces_and_roles_test() -> bool:
	var ok: bool = true
	var gen := CharacterGenerator.new()
	var f: Dictionary = MatchFormatConfig.get_formations()[1] # 3-2-1 Christmas Tree (only 1 ATT!)
	var h_lineup: Array = _build_lineup(gen, "SP-H", f, CharacterEnums.PlayerRarity.RARE)
	var a_lineup: Array = _build_lineup(gen, "SP-A", f, CharacterEnums.PlayerRarity.RARE)
	var roles: Dictionary = {
		"captain": (h_lineup[1]["player"] as CharacterData).player_id,
		"penalty": (h_lineup[6]["player"] as CharacterData).player_id,
		"corner_left": (h_lineup[4]["player"] as CharacterData).player_id,
		"corner_right": (h_lineup[5]["player"] as CharacterData).player_id,
		"fk_short": (h_lineup[6]["player"] as CharacterData).player_id,
		"fk_long": (h_lineup[4]["player"] as CharacterData).player_id,
		"own_fk_primary": (h_lineup[2]["player"] as CharacterData).player_id,
		"own_fk_secondary": (h_lineup[3]["player"] as CharacterData).player_id,
	}

	print("=== SET PIECES & SPECIALIST ROLES TEST ===")

	# 1. Throw-ins: 0 self-passes across 12 scenarios
	var self_passes: int = 0
	for i in range(12):
		var eng := MatchSimulationEngine.new()
		var ht := TacticsConfig.new(); ht.formation_id = str(f["id"]); ht.style = i % 5; ht.tempo = 30 + (i % 3) * 30
		eng.start_match("THW-%d" % i, "H", h_lineup, ht, "A", a_lineup, TacticsConfig.new())
		eng.debug_force_throw_in(true, Vector2(220.0 + float(i * 42), 20.0 if i % 2 == 0 else MatchSimulationEngine.PITCH_HEIGHT - 20.0))
		for _s in range(260):
			eng.step(1.0 / 60.0)
		self_passes += int(eng.debug_get_set_piece_debug_snapshot()["self_passes"])
	print("  [THROW-IN] self_passes=%d (expect 0)" % self_passes)
	if self_passes != 0: ok = false

	# 2. Corners: dynamic box count (2/3/4) + L/R takers + trailing 85'+ GK push
	for spec in [["Low Mentality", 25, 0, 2, 2], ["Balanced", 55, 0, 3, 3], ["Attack", 82, 0, 4, 4]]:
		var eng := MatchSimulationEngine.new()
		var ht := TacticsConfig.new(); ht.formation_id = str(f["id"]); ht.mentality = int(spec[1])
		eng.start_match("CK-%s" % str(spec[0]), "H", h_lineup, ht, "A", a_lineup, TacticsConfig.new())
		eng.set_home_specialist_roles(roles)
		eng.debug_force_corner(true, Vector2(MatchSimulationEngine.PITCH_WIDTH - 22.0, 22.0))
		var snap: Dictionary = eng.debug_get_set_piece_debug_snapshot()
		var cnt: int = int(snap["att_in_box"])
		var pass_c: bool = cnt >= int(spec[3]) and cnt <= int(spec[4]) and str(snap["taker_id"]) == str(roles["corner_left"])
		print("  [CORNER-L %-14s] att_in_box=%d taker=%s ok=%s" % [str(spec[0]), cnt, str(snap["role_tag"]), str(pass_c)])
		if not pass_c: ok = false

	# Right corner taker check + trailing 85'+ GK in box
	var eng_cr := MatchSimulationEngine.new()
	var ht_cr := TacticsConfig.new(); ht_cr.formation_id = str(f["id"]); ht_cr.mentality = 80
	eng_cr.start_match("CK-R-LATE", "H", h_lineup, ht_cr, "A", a_lineup, TacticsConfig.new())
	eng_cr.set_home_specialist_roles(roles)
	eng_cr._half_time_triggered = true
	eng_cr.elapsed_play_seconds = 86.0
	eng_cr.stats.away_goals = 1
	eng_cr.debug_force_corner(true, Vector2(MatchSimulationEngine.PITCH_WIDTH - 22.0, MatchSimulationEngine.PITCH_HEIGHT - 22.0))
	var snap_cr: Dictionary = eng_cr.debug_get_set_piece_debug_snapshot()
	var cr_ok: bool = str(snap_cr["taker_id"]) == str(roles["corner_right"]) and bool(snap_cr["gk_in_opp_box"])
	print("  [CORNER-R 86' trailing] taker_ok=%s gk_in_opp_box=%s" % [str(str(snap_cr["taker_id"]) == str(roles["corner_right"])), str(snap_cr["gk_in_opp_box"])])
	if not cr_ok: ok = false

	# 3. Attacking FK: runners inside box + Short vs Long specialist
	var eng_fks := MatchSimulationEngine.new()
	eng_fks.start_match("FK-S", "H", h_lineup, TacticsConfig.new(), "A", a_lineup, TacticsConfig.new())
	eng_fks.set_home_specialist_roles(roles)
	eng_fks.debug_force_free_kick(true, Vector2(730.0, 220.0))
	var sn_fks: Dictionary = eng_fks.debug_get_set_piece_debug_snapshot()
	var fks_ok: bool = int(sn_fks["att_in_box"]) >= 2 and str(sn_fks["taker_id"]) == str(roles["fk_short"])
	print("  [FK-SHORT] att_in_box=%d taker_ok=%s" % [int(sn_fks["att_in_box"]), str(str(sn_fks["taker_id"]) == str(roles["fk_short"]))])
	if not fks_ok: ok = false

	var eng_fkl := MatchSimulationEngine.new()
	eng_fkl.start_match("FK-L", "H", h_lineup, TacticsConfig.new(), "A", a_lineup, TacticsConfig.new())
	eng_fkl.set_home_specialist_roles(roles)
	eng_fkl.debug_force_free_kick(true, Vector2(460.0, 260.0))
	var sn_fkl: Dictionary = eng_fkl.debug_get_set_piece_debug_snapshot()
	var fkl_ok: bool = str(sn_fkl["taker_id"]) == str(roles["fk_long"])
	print("  [FK-LONG ] taker_ok=%s role=%s" % [str(fkl_ok), str(sn_fkl["role_tag"])])
	if not fkl_ok: ok = false

	# 4. Own-half FK: Primary vs Smart GK Override
	var eng_own := MatchSimulationEngine.new()
	var ht_own := TacticsConfig.new(); ht_own.mentality = 50; ht_own.tempo = 55
	eng_own.start_match("FK-OWN", "H", h_lineup, ht_own, "A", a_lineup, TacticsConfig.new())
	eng_own.set_home_specialist_roles(roles)
	eng_own.debug_force_free_kick(true, Vector2(235.0, 280.0))
	var sn_own: Dictionary = eng_own.debug_get_set_piece_debug_snapshot()
	var own_ok: bool = not bool(sn_own["taker_is_gk"]) and str(sn_own["taker_id"]) == str(roles["own_fk_primary"])
	print("  [FK-OWN normal] taker_is_gk=%s primary_ok=%s" % [str(sn_own["taker_is_gk"]), str(own_ok)])
	if not own_ok: ok = false

	for ov in [["too_close_150", 150.0, 50, 55, 10.0, 0], ["high_ment_80", 235.0, 80, 55, 10.0, 0], ["late_trailing", 235.0, 50, 55, 78.0, 1]]:
		var eo := MatchSimulationEngine.new()
		var ho := TacticsConfig.new(); ho.mentality = int(ov[2]); ho.tempo = int(ov[3])
		eo.start_match("FK-OV-%s" % str(ov[0]), "H", h_lineup, ho, "A", a_lineup, TacticsConfig.new())
		eo.set_home_specialist_roles(roles)
		eo._half_time_triggered = float(ov[4]) >= 45.0
		eo.elapsed_play_seconds = float(ov[4])
		eo.stats.away_goals = int(ov[5])
		eo.debug_force_free_kick(true, Vector2(float(ov[1]), 280.0))
		var sno: Dictionary = eo.debug_get_set_piece_debug_snapshot()
		print("  [FK-OV %-14s] gk_override=%s taker_is_gk=%s" % [str(ov[0]), str(sno["gk_override"]), str(sno["taker_is_gk"])])
		if not bool(sno["taker_is_gk"]): ok = false

	# 5. LeagueManager integrity check
	var rr: Array = LeagueManager._build_double_round_robin()
	var lg_ok: bool = rr.size() == 14
	print("  [LEAGUE] rounds=%d ok=%s" % [rr.size(), str(lg_ok)])
	if not lg_ok: ok = false

	print("=== SET PIECES TEST %s ===" % ("PASS" if ok else "FAIL"))
	return ok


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
