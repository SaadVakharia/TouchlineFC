class_name MatchOverlays
extends RefCounted

## All Matchday broadcast overlays grouped cleanly into typed inner classes:
## - PenaltyGoalOverlay (interactive 5s blind duel with pixel goal net)
## - GoalBroadcastOverlay (Card48 scorer card + confetti)
## - FullTimeSummaryOverlay (Victory/Draw/Defeat, scorers, MOTM, Home/Away ratings)
## - MatchTimelineBar (90' event marker track)
## - LiveSubsOverlay (3-section Squad & tactics style modal with drag/drop + live updates)
## - FifaCornerPlayerHud (bottom-left/right live player rating chips)
## - VarCheckOverlay (scanning VAR review card)


class PenaltyGoalBackdrop extends Control:
	var net_flash_alpha: float = 0.0
	var net_flash_col: Color = Color.html("#34B36E")

	func _draw() -> void:
		var sz: Vector2 = size
		# Stadium night sky + subtle floodlight gradient above goal
		draw_rect(Rect2(0.0, 0.0, sz.x, sz.y * 0.74), Color.html("#0C1310"))
		draw_rect(Rect2(0.0, sz.y * 0.74, sz.x, sz.y * 0.26), Color.html("#1B4D30"))
		# Mowed turf stripes
		for si in range(7):
			if si % 2 == 0:
				var sx: float = float(si) * (sz.x / 7.0)
				draw_rect(Rect2(sx, sz.y * 0.74, sz.x / 7.0, sz.y * 0.26), Color(1, 1, 1, 0.04))
		# Goal line
		draw_line(Vector2(0.0, sz.y * 0.74), Vector2(sz.x, sz.y * 0.74), Color(0.95, 0.97, 0.95, 0.55), 2.0)

		var g := Rect2(26.0, 14.0, sz.x - 52.0, sz.y * 0.60)
		var back := Rect2(g.position.x + 14.0, g.position.y + 10.0, g.size.x - 28.0, g.size.y - 10.0)
		draw_rect(g, Color(0.04, 0.08, 0.06, 0.90), true)
		if net_flash_alpha > 0.01:
			draw_rect(g, Color(net_flash_col.r, net_flash_col.g, net_flash_col.b, net_flash_alpha * 0.28), true)

		# Inner depth stanchions
		var stanch := Color(0.85, 0.92, 0.88, 0.20)
		draw_line(g.position, back.position, stanch, 1.5)
		draw_line(Vector2(g.end.x, g.position.y), Vector2(back.end.x, back.position.y), stanch, 1.5)
		draw_line(Vector2(g.position.x, g.end.y), Vector2(back.position.x, back.end.y), stanch, 1.5)
		draw_line(g.end, back.end, stanch, 1.5)
		draw_rect(back, stanch, false, 1.2)

		# Crisp crosshatch net mesh
		var net := Color(0.92, 0.95, 0.94, 0.16)
		var x: float = g.position.x + 16.0
		while x < g.end.x:
			draw_line(Vector2(x, g.position.y), Vector2(x, g.end.y), net, 1.0)
			x += 16.0
		var y: float = g.position.y + 16.0
		while y < g.end.y:
			draw_line(Vector2(g.position.x, y), Vector2(g.end.x, y), net, 1.0)
			y += 16.0

		# Bright goalposts & crossbar
		var post := Color.html("#F8FAFC")
		draw_line(g.position, Vector2(g.end.x, g.position.y), post, 5.5)
		draw_line(g.position, Vector2(g.position.x, g.end.y), post, 5.5)
		draw_line(Vector2(g.end.x, g.position.y), g.end, post, 5.5)
		# Penalty spot
		draw_circle(Vector2(sz.x * 0.5, sz.y * 0.88), 4.5, Color(0.95, 0.97, 0.95, 0.85))


class PenaltyBallSprite extends Control:
	var spin: float = 0.0:
		set(v):
			spin = v
			queue_redraw()
	var glow_col: Color = Color(0, 0, 0, 0):
		set(v):
			glow_col = v
			queue_redraw()

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.44
		var c: Vector2 = size * 0.5
		if glow_col.a > 0.01:
			draw_circle(c, r + 2.8, Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * 0.40))
		draw_circle(c, r, Color.html("#F8FAFC"))
		draw_arc(c + Vector2(r * 0.08, r * 0.12), r * 0.78, 0.15, PI * 0.88, 12, Color(0.68, 0.74, 0.79, 0.55), maxf(1.4, r * 0.28))
		var patch_col := Color.html("#181A2E")
		var seam_col := Color(0.18, 0.22, 0.28, 0.52)
		var pent := PackedVector2Array()
		var pr: float = r * 0.38
		for k in range(5):
			var ang: float = spin + float(k) * (TAU / 5.0)
			var pv: Vector2 = c + Vector2(cos(ang), sin(ang)) * pr
			pent.append(pv)
			draw_line(pv, c + Vector2(cos(ang), sin(ang)) * (r * 0.88), seam_col, maxf(1.0, r * 0.12))
			draw_circle(c + Vector2(cos(ang), sin(ang)) * (r * 0.82), maxf(1.4, r * 0.22), patch_col)
		draw_colored_polygon(pent, patch_col)
		draw_circle(c + Vector2(-r * 0.32, -r * 0.34), maxf(1.1, r * 0.17), Color(1, 1, 1, 0.90))
		draw_arc(c, r, 0.0, TAU, 20, patch_col, maxf(1.6, r * 0.22))


class PenaltyGoalOverlay extends PanelContainer:
	enum PenaltyRole {
		ATTACKER = 0,
		DEFENDER = 1,
		SPECTATOR = 2,
	}

	signal aim_submitted(zone: int, style: int)
	signal dive_submitted(zone: int)

	var _renderer_scene: PackedScene
	var _role_mode: int = PenaltyRole.ATTACKER
	var _selected_style: int = MatchCommand.PenaltyStyle.PLACED
	var _locked: bool = false
	var _attacker_locked: bool = false
	var _defender_locked: bool = false

	var _badge_label: Label
	var _minute_label: Label
	var _timer_fill: ColorRect
	var _timer_text: Label
	var _shooter_portrait: CharacterRenderer
	var _shooter_name: Label
	var _shooter_meta: Label
	var _shooter_status: Label
	var _gk_card_portrait: CharacterRenderer
	var _gk_name: Label
	var _gk_meta: Label
	var _gk_status: Label
	var _intel_label: Label

	var _goal_host: Control
	var _backdrop: PenaltyGoalBackdrop
	var _gk_container: Control
	var _gk_renderer: CharacterRenderer
	var _ball_marker: PenaltyBallSprite
	var _result_banner: PanelContainer
	var _result_label: Label
	var _result_sub: Label
	var _zone_btns: Array[Button] = []
	var _style_row: HBoxContainer
	var _style_btns: Array[Button] = []

	func setup(renderer_scene: PackedScene) -> void:
		_renderer_scene = renderer_scene
		visible = false
		custom_minimum_size = Vector2(540, 0)
		add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.068, 0.062, 0.97), 14, 16, 12, Color.html("#FACC15"), 2))

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		add_child(vbox)

		# 1. Broadcast header strip + countdown
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vbox.add_child(hdr)

		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.28, 0.22, 0.06, 1.0), 6, 8, 2, Color.html("#FACC15"), 1))
		_badge_label = Label.new()
		_badge_label.text = "PENALTY DUEL"
		_badge_label.add_theme_font_size_override("font_size", 14)
		_badge_label.add_theme_color_override("font_color", Color.html("#FDE047"))
		pill.add_child(_badge_label)
		hdr.add_child(pill)

		_minute_label = Label.new()
		_minute_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_minute_label.add_theme_font_size_override("font_size", 16)
		_minute_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		hdr.add_child(_minute_label)

		_timer_text = Label.new()
		_timer_text.text = "5.0s"
		_timer_text.add_theme_font_size_override("font_size", 18)
		_timer_text.add_theme_color_override("font_color", Color.html("#FDE047"))
		hdr.add_child(_timer_text)

		var track := ColorRect.new()
		track.color = UiTheme.BG_RAISED
		track.custom_minimum_size = Vector2(0, 5)
		vbox.add_child(track)
		_timer_fill = ColorRect.new()
		_timer_fill.color = Color.html("#FACC15")
		_timer_fill.anchor_right = 1.0; _timer_fill.anchor_bottom = 1.0
		track.add_child(_timer_fill)

		# 2. Head-to-head pixel portrait matchup bar
		var h2h := HBoxContainer.new()
		h2h.add_theme_constant_override("separation", 8)
		vbox.add_child(h2h)
		var sc_refs: Dictionary = _make_duel_card(true)
		_shooter_portrait = sc_refs["portrait"] as CharacterRenderer
		_shooter_name = sc_refs["name"] as Label
		_shooter_meta = sc_refs["meta"] as Label
		_shooter_status = sc_refs["status"] as Label
		h2h.add_child(sc_refs["panel"] as Control)

		var vs_lbl := Label.new()
		vs_lbl.text = "VS"
		vs_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.apply_display_font(vs_lbl, 20)
		vs_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		h2h.add_child(vs_lbl)

		var gc_refs: Dictionary = _make_duel_card(false)
		_gk_card_portrait = gc_refs["portrait"] as CharacterRenderer
		_gk_name = gc_refs["name"] as Label
		_gk_meta = gc_refs["meta"] as Label
		_gk_status = gc_refs["status"] as Label
		h2h.add_child(gc_refs["panel"] as Control)

		_intel_label = Label.new()
		_intel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_intel_label.add_theme_font_size_override("font_size", 14)
		_intel_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		vbox.add_child(_intel_label)

		# 3. 6-zone goalmouth stage
		_goal_host = Control.new()
		_goal_host.custom_minimum_size = Vector2(508, 198)
		_goal_host.clip_contents = true
		vbox.add_child(_goal_host)

		_backdrop = PenaltyGoalBackdrop.new()
		_backdrop.anchor_right = 1.0; _backdrop.anchor_bottom = 1.0
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_goal_host.add_child(_backdrop)

		_gk_container = Control.new()
		_gk_container.position = Vector2(222, 64)
		_gk_container.size = Vector2(64, 64)
		_gk_container.pivot_offset = Vector2(32, 46)
		_gk_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_goal_host.add_child(_gk_container)

		var vpc := SubViewportContainer.new()
		vpc.custom_minimum_size = Vector2(64, 64); vpc.stretch = false
		vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gk_container.add_child(vpc)
		var vp := SubViewport.new()
		vp.size = Vector2i(64, 64); vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		vpc.add_child(vp)
		_gk_renderer = _renderer_scene.instantiate() as CharacterRenderer
		_gk_renderer.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
		_gk_renderer.position = Vector2(32, 58)
		_gk_renderer.scale = Vector2(1.25, 1.25)
		_gk_renderer.enable_idle_animation = true
		vp.add_child(_gk_renderer)

		# 6 tappable zones (2 rows x 3 cols) mapped inside the goalposts
		var z_names: Array[String] = ["TOP LEFT", "TOP MID", "TOP RIGHT", "LOW LEFT", "LOW MID", "LOW RIGHT"]
		for i in range(6):
			var z: int = i
			var r: int = int(i / 3)
			var c: int = i % 3
			var btn := Button.new()
			btn.text = z_names[i]
			btn.position = Vector2(34.0 + float(c) * 148.0, 20.0 + float(r) * 58.0)
			btn.size = Vector2(142.0, 54.0)
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.add_theme_font_size_override("font_size", 16)
			btn.add_theme_color_override("font_color", Color(0.95, 0.98, 0.96, 0.90))
			btn.add_theme_stylebox_override("normal", UiTheme.make_panel(Color(0.08, 0.13, 0.10, 0.34), 7, 4, 4, Color(1, 1, 1, 0.24), 1))
			btn.add_theme_stylebox_override("hover", UiTheme.make_panel(Color(0.98, 0.80, 0.08, 0.28), 7, 4, 4, Color.html("#FACC15"), 2))
			btn.add_theme_stylebox_override("pressed", UiTheme.make_panel(Color(0.20, 0.70, 0.43, 0.40), 7, 4, 4, UiTheme.ACCENT, 2))
			btn.pressed.connect(func() -> void: _on_zone_pressed(z))
			_zone_btns.append(btn)
			_goal_host.add_child(btn)

		_ball_marker = PenaltyBallSprite.new()
		_ball_marker.size = Vector2(24, 24)
		_ball_marker.pivot_offset = Vector2(12, 12)
		_ball_marker.position = Vector2(242, 160)
		_ball_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_goal_host.add_child(_ball_marker)

		_result_banner = PanelContainer.new()
		_result_banner.visible = false
		_result_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_result_banner.anchor_left = 0.5; _result_banner.anchor_right = 0.5
		_result_banner.offset_left = -160; _result_banner.offset_right = 160
		_result_banner.offset_top = 48; _result_banner.offset_bottom = 114
		_result_banner.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.07, 0.06, 0.92), 10, 12, 6, Color.html("#FACC15"), 2))
		var rbv := VBoxContainer.new(); rbv.alignment = BoxContainer.ALIGNMENT_CENTER; rbv.add_theme_constant_override("separation", 0)
		_result_banner.add_child(rbv)
		_result_label = Label.new()
		_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(_result_label, 30)
		rbv.add_child(_result_label)
		_result_sub = Label.new()
		_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_result_sub.add_theme_font_size_override("font_size", 14)
		_result_sub.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		rbv.add_child(_result_sub)
		_goal_host.add_child(_result_banner)

		# 4. Shot style selector (Attacker mode only)
		_style_row = HBoxContainer.new()
		_style_row.add_theme_constant_override("separation", 8)
		vbox.add_child(_style_row)
		var styles: Array = [
			["Placed · Safe", MatchCommand.PenaltyStyle.PLACED],
			["Power · Fast / Risky", MatchCommand.PenaltyStyle.POWER],
			["Panenka · Center Chip", MatchCommand.PenaltyStyle.PANENKA],
		]
		for st in styles:
			var sid: int = int(st[1])
			var sb := Button.new()
			sb.text = str(st[0])
			sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb.custom_minimum_size = Vector2(0, 36)
			sb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			sb.pressed.connect(func() -> void: _select_style(sid))
			_style_btns.append(sb)
			_style_row.add_child(sb)
		_refresh_style_buttons()

	func _make_duel_card(is_attacker_card: bool) -> Dictionary:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accent: Color = UiTheme.ACCENT if is_attacker_card else Color.html("#38BDF8")
		panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 8, 8, 6, Color(accent.r, accent.g, accent.b, 0.35), 1))
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); panel.add_child(row)

		var vpc := SubViewportContainer.new()
		vpc.custom_minimum_size = Vector2(44, 44); vpc.stretch = false
		vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(vpc)
		var vp := SubViewport.new()
		vp.size = Vector2i(44, 44); vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		vpc.add_child(vp)
		var cr := _renderer_scene.instantiate() as CharacterRenderer
		cr.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
		cr.position = Vector2(22, 42); cr.scale = Vector2(0.88, 0.88); cr.enable_idle_animation = false
		vp.add_child(cr)

		var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.add_theme_constant_override("separation", 1)
		row.add_child(col)
		var nm := Label.new(); nm.clip_text = true; nm.add_theme_font_size_override("font_size", 16); nm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		col.add_child(nm)
		var mt := Label.new(); mt.clip_text = true; mt.add_theme_font_size_override("font_size", 13); mt.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		col.add_child(mt)
		var st := Label.new(); st.clip_text = true; st.add_theme_font_size_override("font_size", 12); st.add_theme_color_override("font_color", Color.html("#FDE047"))
		col.add_child(st)
		return {"panel": panel, "portrait": cr, "name": nm, "meta": mt, "status": st}

	func _select_style(sid: int) -> void:
		if _locked or _role_mode != PenaltyRole.ATTACKER:
			return
		AudioManager.play_click()
		_selected_style = sid
		_refresh_style_buttons()
		if sid == MatchCommand.PenaltyStyle.PANENKA:
			# Panenka always aims TOP_CENTER — lock in with one tap or let them tap TOP MID
			_intel_label.text = "Panenka selected — tap TOP MID (or any zone) to chip down the middle!"
		else:
			_intel_label.text = "Pick your target zone inside the goalmouth"

	func _refresh_style_buttons() -> void:
		for i in range(_style_btns.size()):
			var b: Button = _style_btns[i]
			var active: bool = i == _selected_style
			b.add_theme_font_size_override("font_size", 14)
			if active:
				var col: Color = Color.html("#FB923C") if i == 1 else (Color.html("#38BDF8") if i == 2 else UiTheme.ACCENT)
				b.add_theme_stylebox_override("normal", UiTheme.make_panel(Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 1.0), 7, 8, 4, col, 2))
				b.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
			else:
				b.add_theme_stylebox_override("normal", UiTheme.make_panel(UiTheme.BG_CARD, 7, 8, 4, UiTheme.HAIRLINE, 1))
				b.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)

	func _on_zone_pressed(zone: int) -> void:
		if _locked or _role_mode == PenaltyRole.SPECTATOR:
			return
		AudioManager.play_click()
		_locked = true
		var eff_zone: int = MatchCommand.PenaltyZone.TOP_CENTER if (_role_mode == PenaltyRole.ATTACKER and _selected_style == MatchCommand.PenaltyStyle.PANENKA) else zone
		for i in range(_zone_btns.size()):
			var b: Button = _zone_btns[i]
			b.disabled = true
			if i == eff_zone:
				b.add_theme_stylebox_override("disabled", UiTheme.make_panel(Color(0.20, 0.70, 0.43, 0.45), 7, 4, 4, UiTheme.ACCENT, 2))
				b.text = "LOCKED"
			else:
				b.modulate.a = 0.25
		for sb in _style_btns:
			sb.disabled = true
		if _role_mode == PenaltyRole.ATTACKER:
			_intel_label.text = "Locked in — waiting for keeper..."
			aim_submitted.emit(eff_zone, _selected_style)
		else:
			_intel_label.text = "Dive locked in — waiting for shooter..."
			dive_submitted.emit(eff_zone)

	func open(
		role_mode: int,
		match_min: int,
		shooter: MatchSimulationEngine.MatchAgent,
		gk: MatchSimulationEngine.MatchAgent,
		shooter_kit: AppearanceConfig,
		gk_kit: AppearanceConfig,
		shooter_is_captain: bool = false
	) -> void:
		_role_mode = role_mode
		_selected_style = MatchCommand.PenaltyStyle.PLACED
		_locked = false
		_attacker_locked = false
		_defender_locked = false
		_result_banner.visible = false
		_backdrop.net_flash_alpha = 0.0
		_backdrop.queue_redraw()

		_badge_label.text = "PENALTY · ATTACK" if role_mode == PenaltyRole.ATTACKER else ("PENALTY · SAVE" if role_mode == PenaltyRole.DEFENDER else "LIVE PENALTY DUEL")
		_minute_label.text = "%d' · 6-Zone Blind Duel" % match_min

		var sn: String = shooter.player.display_name if shooter != null else "Shooter"
		var ss: int = shooter.player.shooting if shooter != null else 70
		var gn: String = gk.player.display_name if gk != null else "Keeper"
		var gr: int = gk.player.reflexes if gk != null else 68
		var gd: int = gk.player.diving if gk != null else 68
		_shooter_name.text = ("%s (C)" % sn) if shooter_is_captain else sn
		_shooter_meta.text = "SHO %d%s" % [ss, " · +3.5 Composure" if shooter_is_captain else ""]
		_shooter_status.text = "Aiming..."
		_shooter_status.add_theme_color_override("font_color", Color.html("#FDE047"))
		if shooter_kit != null:
			_shooter_portrait.apply_appearance(shooter_kit)

		_gk_name.text = gn
		_gk_meta.text = "REF %d · DIV %d" % [gr, gd]
		_gk_status.text = "Reading..."
		_gk_status.add_theme_color_override("font_color", Color.html("#7DD3FC"))
		if gk_kit != null:
			_gk_card_portrait.apply_appearance(gk_kit)
			_gk_renderer.apply_appearance(gk_kit)

		_gk_container.position = Vector2(222, 64)
		_gk_container.rotation = 0.0
		_ball_marker.position = Vector2(242, 160)
		_ball_marker.scale = Vector2.ONE
		_ball_marker.spin = 0.2
		_ball_marker.glow_col = Color(0, 0, 0, 0)

		var z_att: Array[String] = ["TOP LEFT", "TOP MID", "TOP RIGHT", "LOW LEFT", "LOW MID", "LOW RIGHT"]
		var z_def: Array[String] = ["DIVE TOP L", "HOLD HIGH", "DIVE TOP R", "DIVE LOW L", "HOLD LOW", "DIVE LOW R"]
		var is_spec: bool = role_mode == PenaltyRole.SPECTATOR
		for i in range(_zone_btns.size()):
			var b: Button = _zone_btns[i]
			b.visible = not is_spec
			b.disabled = false
			b.modulate = Color.WHITE
			b.text = z_def[i] if role_mode == PenaltyRole.DEFENDER else z_att[i]
			b.remove_theme_stylebox_override("disabled")

		_style_row.visible = role_mode == PenaltyRole.ATTACKER
		for sb in _style_btns:
			sb.disabled = false
		_refresh_style_buttons()

		if role_mode == PenaltyRole.ATTACKER:
			_intel_label.text = "Choose shot style & tap a goal zone to lock in"
		elif role_mode == PenaltyRole.DEFENDER:
			var pref_side: String = "Left" if (shooter != null and shooter.player.player_id.hash() % 2 == 0) else "Right"
			_intel_label.text = "Scouting: %s favors %s corners · Hold Center to catch Panenkas" % [sn.split(" ")[-1], pref_side]
		else:
			_intel_label.text = "Live broadcast feed — waiting for both managers to lock in..."

		_timer_fill.anchor_right = 1.0
		_timer_fill.color = Color.html("#FACC15")
		_timer_text.text = "5.0s"
		visible = true

	func mark_side_locked(is_attacker: bool) -> void:
		if is_attacker:
			_attacker_locked = true
			_shooter_status.text = "Locked in!"
			_shooter_status.add_theme_color_override("font_color", UiTheme.POSITIVE)
			if _role_mode == PenaltyRole.DEFENDER and not _locked:
				_intel_label.text = "Shooter locked in! Pick your dive zone now!"
		else:
			_defender_locked = true
			_gk_status.text = "Locked in!"
			_gk_status.add_theme_color_override("font_color", UiTheme.POSITIVE)
			if _role_mode == PenaltyRole.ATTACKER and not _locked:
				_intel_label.text = "Keeper committed! Lock in your shot!"

	func update_timer(remaining: float, total: float) -> void:
		var frac: float = clampf(remaining / maxf(0.1, total), 0.0, 1.0)
		_timer_fill.anchor_right = frac
		var urgent: bool = remaining <= 2.0
		var col: Color = Color.html("#FB7185") if urgent else Color.html("#FACC15")
		_timer_fill.color = col
		_timer_text.add_theme_color_override("font_color", col)
		_timer_text.text = "%.1fs" % maxf(0.0, remaining)

	func play_result_and_hide(aim_zone: int, shot_style: int, dive_zone: int, outcome: String) -> void:
		_locked = true
		for b in _zone_btns: b.visible = false
		_style_row.visible = false

		var col_xs: Array[float] = [96.0, 244.0, 392.0]
		var row_ys: Array[float] = [38.0, 96.0]
		var a_col: int = MatchCommand.penalty_zone_col(aim_zone)
		var a_top: bool = MatchCommand.penalty_zone_is_top(aim_zone)
		var d_col: int = MatchCommand.penalty_zone_col(dive_zone)
		var d_top: bool = MatchCommand.penalty_zone_is_top(dive_zone)

		var target_ball := Vector2(col_xs[a_col], row_ys[0 if a_top else 1])
		if outcome == "WIDE":
			target_ball.x += -64.0 if a_col == 0 else (64.0 if a_col == 2 else 54.0)
		elif outcome == "CROSSBAR":
			target_ball.y = 12.0

		var gk_xs: Array[float] = [84.0, 222.0, 360.0]
		var gk_x: float = gk_xs[d_col]
		var gk_y: float = 42.0 if (d_top and d_col != 1) else (64.0 if d_col == 1 else 74.0)
		var gk_rot: float = -0.52 if d_col == 0 else (0.52 if d_col == 2 else 0.0)

		var is_panenka: bool = shot_style == MatchCommand.PenaltyStyle.PANENKA
		var is_power: bool = shot_style == MatchCommand.PenaltyStyle.POWER
		if is_power:
			_ball_marker.glow_col = Color.html("#FB923C")
		elif is_panenka:
			_ball_marker.glow_col = Color.html("#38BDF8")

		var flight_dur: float = 0.44 if is_panenka else (0.24 if is_power else 0.32)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_ball_marker, "position", target_ball, flight_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_ball_marker, "scale", Vector2(0.60, 0.60), flight_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_ball_marker, "spin", 7.5 if is_power else 4.5, flight_dur)
		tw.tween_property(_gk_container, "position", Vector2(gk_x, gk_y), flight_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_gk_container, "rotation", gk_rot, flight_dur)

		var is_goal: bool = outcome == "GOAL" or outcome == "PANENKA"
		var is_save: bool = outcome == "SAVED" or outcome == "PARRIED"
		var col_res: Color = UiTheme.POSITIVE if is_goal else (Color.html("#67E8F9") if is_save else Color.html("#FBBF24"))
		_result_label.text = "PANENKA!" if outcome == "PANENKA" else ("GOAL!" if outcome == "GOAL" else (outcome + "!"))
		_result_label.add_theme_color_override("font_color", col_res)
		var style_txt: String = "Panenka chip" if is_panenka else ("Power strike" if is_power else "Placed finish")
		_result_sub.text = "%s · %s" % [style_txt, "Into the net!" if is_goal else ("Denied by keeper!" if is_save else "Off target!")]
		_result_banner.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.07, 0.06, 0.93), 10, 12, 6, col_res, 2))

		var post_tw := create_tween()
		post_tw.tween_interval(flight_dur * 0.85)
		post_tw.tween_callback(func() -> void:
			_result_banner.visible = true
			if is_goal:
				_backdrop.net_flash_col = UiTheme.POSITIVE
				_backdrop.net_flash_alpha = 1.0
				_backdrop.queue_redraw()
			elif outcome == "CROSSBAR":
				_ball_marker.position.y -= 18.0
		)
		post_tw.tween_interval(1.05)
		post_tw.tween_callback(func() -> void: visible = false)


class GoalBroadcastOverlay extends PanelContainer:
	var _portrait: CharacterRenderer
	var _badge_label: Label
	var _name_label: Label
	var _meta_label: Label
	var _score_pill: Label
	var _confetti: CPUParticles2D

	func setup(renderer_scene: PackedScene) -> void:
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(360, 0)

		_confetti = CPUParticles2D.new()
		_confetti.position = Vector2(180, 56)
		_confetti.one_shot = true; _confetti.amount = 28; _confetti.lifetime = 0.85
		_confetti.explosiveness = 0.95; _confetti.spread = 180.0
		_confetti.initial_velocity_min = 90.0; _confetti.initial_velocity_max = 210.0
		_confetti.gravity = Vector2(0, 260); _confetti.scale_amount_min = 4.0; _confetti.scale_amount_max = 6.0
		_confetti.emitting = false
		add_child(_confetti)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 14)
		add_child(hbox)

		var vpc := SubViewportContainer.new()
		vpc.custom_minimum_size = Vector2(72, 72); vpc.stretch = false
		vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(vpc)
		var vp := SubViewport.new()
		vp.size = Vector2i(72, 72); vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		vpc.add_child(vp)
		_portrait = renderer_scene.instantiate() as CharacterRenderer
		_portrait.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
		_portrait.position = Vector2(36, 66); _portrait.scale = Vector2(1.45, 1.45)
		_portrait.enable_idle_animation = true
		vp.add_child(_portrait)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		hbox.add_child(col)

		_badge_label = Label.new()
		UiTheme.apply_display_font(_badge_label, 34)
		col.add_child(_badge_label)

		_name_label = Label.new()
		_name_label.add_theme_font_size_override("font_size", 23)
		_name_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		col.add_child(_name_label)

		_meta_label = Label.new()
		_meta_label.add_theme_font_size_override("font_size", 17)
		_meta_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		col.add_child(_meta_label)

		_score_pill = Label.new()
		_score_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.apply_display_font(_score_pill, 32)
		_score_pill.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		hbox.add_child(_score_pill)

	func show_goal(home_scored: bool, scorer: MatchSimulationEngine.MatchAgent, assister: MatchSimulationEngine.MatchAgent, kit: AppearanceConfig, clock_txt: String, hg: int, ag: int, live_rating: float) -> void:
		var accent: Color = UiTheme.POSITIVE if home_scored else UiTheme.NEGATIVE
		add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.065, 0.058, 0.96), 14, 18, 12, accent, 2))
		_portrait.apply_appearance(kit)
		_badge_label.text = ("Goal · %s" % clock_txt) if home_scored else ("Conceded · %s" % clock_txt)
		_badge_label.add_theme_color_override("font_color", accent)
		_name_label.text = scorer.player.display_name
		var ast_parts: PackedStringArray = assister.player.display_name.split(" ") if assister != null else PackedStringArray()
		var ast: String = ("ast. %s  ·  " % ast_parts[ast_parts.size() - 1]) if not ast_parts.is_empty() else ""
		_meta_label.text = "%sLive rating %.1f" % [ast, live_rating]
		_score_pill.text = "%d – %d" % [hg, ag]

		_confetti.color = accent
		_confetti.restart()
		_confetti.emitting = home_scored

		scale = Vector2(0.88, 0.88)
		pivot_offset = Vector2(180, 48)
		visible = true
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


class FullTimeSummaryOverlay extends Control:
	signal next_match_pressed

	var _result_banner: Label
	var _score_label: Label
	var _scorers_label: Label
	var _reward_label: Label
	var _motm_portrait: CharacterRenderer
	var _motm_name: Label
	var _motm_meta: Label
	var _motm_rating: Label
	var _stats_grid: RichTextLabel
	var _ratings_list: VBoxContainer
	var _last_engine: MatchSimulationEngine = null
	var _showing_home: bool = true
	var _ft_home_tab: Button
	var _ft_away_tab: Button
	var _r_head_label: Label

	func setup(renderer_scene: PackedScene) -> void:
		visible = false
		anchor_right = 1.0; anchor_bottom = 1.0; z_index = 130

		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.62); dim.anchor_right = 1.0; dim.anchor_bottom = 1.0
		dim.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				visible = false
		)
		add_child(dim)

		var center := CenterContainer.new()
		center.anchor_right = 1.0; center.anchor_bottom = 1.0; center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)

		var modal := PanelContainer.new()
		modal.custom_minimum_size = Vector2(620, 0); modal.mouse_filter = Control.MOUSE_FILTER_STOP
		modal.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.068, 0.062, 0.99), 16, 22, 16, UiTheme.ACCENT, 2))
		center.add_child(modal)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		modal.add_child(vbox)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 10)
		vbox.add_child(top_row)

		_result_banner = Label.new()
		_result_banner.text = "Full time"; _result_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_display_font(_result_banner, 34)
		top_row.add_child(_result_banner)

		_reward_label = Label.new()
		_reward_label.text = "+250 coins"; _reward_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_reward_label.add_theme_font_size_override("font_size", 21)
		_reward_label.add_theme_color_override("font_color", Color.html("#F2B738"))
		top_row.add_child(_reward_label)

		var x_btn := Button.new()
		x_btn.text = "X"; x_btn.custom_minimum_size = Vector2(36, 32)
		UiTheme.style_secondary_button(x_btn, 32)
		x_btn.pressed.connect(func() -> void: visible = false)
		top_row.add_child(x_btn)

		_score_label = Label.new()
		_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(_score_label, 30)
		_score_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		vbox.add_child(_score_label)

		_scorers_label = Label.new()
		_scorers_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_scorers_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_scorers_label.add_theme_font_size_override("font_size", 17)
		_scorers_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		vbox.add_child(_scorers_label)

		var motm_card := PanelContainer.new()
		motm_card.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.14, 0.12, 0.07, 0.95), 12, 14, 10, Color.html("#F2B738"), 2))
		vbox.add_child(motm_card)

		var mr := HBoxContainer.new()
		mr.add_theme_constant_override("separation", 12)
		motm_card.add_child(mr)

		var vpc := SubViewportContainer.new()
		vpc.custom_minimum_size = Vector2(58, 58); vpc.stretch = false
		vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mr.add_child(vpc)
		var vp := SubViewport.new()
		vp.size = Vector2i(58, 58); vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		vpc.add_child(vp)
		_motm_portrait = renderer_scene.instantiate() as CharacterRenderer
		_motm_portrait.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
		_motm_portrait.position = Vector2(29, 54); _motm_portrait.scale = Vector2(1.18, 1.18)
		vp.add_child(_motm_portrait)

		var mi := VBoxContainer.new()
		mi.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mr.add_child(mi)
		var mt := Label.new()
		mt.text = "Man of the match"; mt.add_theme_font_size_override("font_size", 16)
		mt.add_theme_color_override("font_color", Color.html("#F2B738"))
		mi.add_child(mt)
		_motm_name = Label.new()
		_motm_name.add_theme_font_size_override("font_size", 23); _motm_name.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		mi.add_child(_motm_name)
		_motm_meta = Label.new()
		_motm_meta.add_theme_font_size_override("font_size", 17); _motm_meta.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		mi.add_child(_motm_meta)
		_motm_rating = Label.new()
		_motm_rating.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.apply_display_font(_motm_rating, 36); _motm_rating.add_theme_color_override("font_color", Color.html("#F2B738"))
		mr.add_child(_motm_rating)

		_stats_grid = RichTextLabel.new()
		_stats_grid.bbcode_enabled = true; _stats_grid.fit_content = true; _stats_grid.scroll_active = false
		_stats_grid.add_theme_font_size_override("normal_font_size", 14)
		_stats_grid.add_theme_color_override("default_color", UiTheme.TEXT_SECONDARY)
		vbox.add_child(_stats_grid)
		vbox.add_child(UiTheme.make_chalk_rule())

		var r_head := HBoxContainer.new()
		r_head.add_theme_constant_override("separation", 8)
		vbox.add_child(r_head)
		_r_head_label = Label.new()
		_r_head_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _r_head_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_r_head_label.add_theme_font_size_override("font_size", 18); _r_head_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		r_head.add_child(_r_head_label)
		_ft_home_tab = Button.new(); _ft_home_tab.custom_minimum_size = Vector2(72, 28)
		_ft_away_tab = Button.new(); _ft_away_tab.custom_minimum_size = Vector2(72, 28)
		_ft_home_tab.pressed.connect(func() -> void: _showing_home = true; _render_ratings_rows())
		_ft_away_tab.pressed.connect(func() -> void: _showing_home = false; _render_ratings_rows())
		r_head.add_child(_ft_home_tab); r_head.add_child(_ft_away_tab)

		_ratings_list = VBoxContainer.new()
		_ratings_list.add_theme_constant_override("separation", 3)
		vbox.add_child(_ratings_list)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 10)
		vbox.add_child(btn_row)
		var close_btn := Button.new()
		close_btn.text = "Close"; close_btn.custom_minimum_size = Vector2(120, 40)
		UiTheme.style_secondary_button(close_btn, 40)
		close_btn.pressed.connect(func() -> void: visible = false)
		btn_row.add_child(close_btn)
		var next_btn := Button.new()
		next_btn.text = "Play next match"; next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_primary_button(next_btn, 40)
		next_btn.pressed.connect(func() -> void: visible = false; next_match_pressed.emit())
		btn_row.add_child(next_btn)

	func _unhandled_key_input(event: InputEvent) -> void:
		if visible and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			visible = false
			get_viewport().set_input_as_handled()

	func open(engine: MatchSimulationEngine, coin_reward: int, kit_builder: Callable) -> void:
		var s := engine.stats
		var is_draw: bool = s.home_goals == s.away_goals
		var is_win: bool = s.home_goals > s.away_goals
		_result_banner.text = "Victory" if is_win else ("Draw" if is_draw else "Defeat")
		_result_banner.add_theme_color_override("font_color", UiTheme.POSITIVE if is_win else (Color.html("#FACC15") if is_draw else UiTheme.NEGATIVE))
		_score_label.text = "%s  %d – %d  %s" % [engine.home_club_name, s.home_goals, s.away_goals, engine.away_club_name]
		_reward_label.text = "+%d coins" % coin_reward

		var goal_txts: PackedStringArray = PackedStringArray()
		for ev in engine.timeline_events:
			if int(ev["kind"]) == MatchSimulationEngine.TimelineEventKind.GOAL:
				goal_txts.append(str(ev["label"]).replace("GOAL! ", ""))
		if goal_txts.is_empty():
			_scorers_label.text = "No goals scored"
			_scorers_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		else:
			_scorers_label.text = "   ·   ".join(goal_txts)
			_scorers_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)

		var motm: MatchSimulationEngine.MatchAgent = engine.get_man_of_the_match()
		if motm != null:
			var m_win: bool = is_win if motm.is_home else (not is_win and not is_draw)
			_motm_portrait.apply_appearance(kit_builder.call(motm) as AppearanceConfig)
			_motm_name.text = "%s (%s)" % [motm.player.display_name, engine.home_club_name if motm.is_home else engine.away_club_name]
			_motm_meta.text = ("GK · %d saves · %d conceded" % [motm.match_saves, motm.match_goals_conceded]) if motm.slot_role == CharacterEnums.PlayerPosition.GK else ("%s · %dG %dA · %d Tkl · %d Int" % [motm.slot_label, motm.match_goals, motm.match_assists, motm.match_tackles, motm.match_interceptions])
			_motm_rating.text = "%.1f" % motm.compute_rating(m_win, is_draw)

		var hp: int = s.get_home_possession_pct()
		var lr: Dictionary = LeagueManager.last_match_result
		var nx: Dictionary = LeagueManager.get_next_user_fixture()
		var league_line: String = ""
		if not lr.is_empty():
			var pr: int = int(lr.get("prev_rank", 1))
			var nr: int = int(lr.get("new_rank", 1))
			var arrow_col: String = "#4ADE80" if nr < pr else ("#FB7185" if nr > pr else "#A3ACA7")
			league_line = "\n[color=%s]League: %s -> %s[/color]  ·  Next: [color=#EEF1EF]%s[/color] (MD %d/%d)" % [arrow_col, LeagueManager.format_ordinal(pr), LeagueManager.format_ordinal(nr), str(nx["name"]), int(nx["matchday"]), int(nx["total_matchdays"])]
		_stats_grid.text = "Poss: [color=#86EFAC]%d%%[/color]–%d%%  ·  Shots: [color=#86EFAC]%d[/color]–%d (OnTgt %d–%d)  ·  Saves: [color=#86EFAC]%d[/color]–%d  ·  Corners: [color=#86EFAC]%d[/color]–%d  ·  Throws: [color=#86EFAC]%d[/color]–%d  ·  FK: [color=#86EFAC]%d[/color]–%d%s" % [
			hp, 100 - hp, s.home_shots, s.away_shots, s.home_shots_on_target, s.away_shots_on_target,
			s.home_saves, s.away_saves, s.home_corners, s.away_corners, s.home_throw_ins, s.away_throw_ins, s.home_free_kicks, s.away_free_kicks, league_line
		]
		_last_engine = engine
		_showing_home = true
		_ft_home_tab.text = engine.home_club_name.split(" ")[0]
		_ft_away_tab.text = engine.away_club_name.split(" ")[0]
		_render_ratings_rows()

	func _render_ratings_rows() -> void:
		if _last_engine == null: return
		var engine := _last_engine
		var s := engine.stats
		var is_draw: bool = s.home_goals == s.away_goals
		var home_win: bool = s.home_goals > s.away_goals
		var team_win: bool = home_win if _showing_home else (not home_win and not is_draw)
		if _showing_home:
			UiTheme.style_primary_button(_ft_home_tab, 28); UiTheme.style_secondary_button(_ft_away_tab, 28)
			_r_head_label.text = "%s ratings" % engine.home_club_name
		else:
			UiTheme.style_secondary_button(_ft_home_tab, 28); UiTheme.style_primary_button(_ft_away_tab, 28)
			_r_head_label.text = "%s ratings" % engine.away_club_name

		for c in _ratings_list.get_children(): c.queue_free()
		var list: Array[MatchSimulationEngine.MatchAgent] = []
		for a in engine.agents:
			if a.is_home == _showing_home: list.append(a)
		list.sort_custom(func(x: MatchSimulationEngine.MatchAgent, y: MatchSimulationEngine.MatchAgent) -> bool:
			return x.compute_rating(team_win, is_draw) > y.compute_rating(team_win, is_draw)
		)
		for a in list:
			var r: float = a.compute_rating(team_win, is_draw)
			var r_col: Color = Color.html("#F2B738") if r >= 8.0 else (UiTheme.POSITIVE if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else UiTheme.NEGATIVE))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var s_num: int = SquadManager.get_jersey_number(a.player) if a.is_home else ((a.index % 7) + 1)
			var p_lbl := Label.new()
			p_lbl.text = "%s #%d" % [a.slot_label, s_num]; p_lbl.custom_minimum_size = Vector2(58, 0)
			p_lbl.add_theme_font_size_override("font_size", 17); p_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
			row.add_child(p_lbl)
			var n_lbl := Label.new()
			n_lbl.text = a.player.display_name; n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n_lbl.add_theme_font_size_override("font_size", 18); n_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
			row.add_child(n_lbl)
			var badges := HBoxContainer.new(); badges.add_theme_constant_override("separation", 4); row.add_child(badges)
			if a.match_goals > 0: badges.add_child(MatchOverlays.make_stat_pill("matchday", str(a.match_goals), Color(0.08, 0.30, 0.16, 1.0), Color.html("#4ADE80")))
			if a.match_assists > 0: badges.add_child(MatchOverlays.make_stat_pill("pass", str(a.match_assists), Color(0.06, 0.24, 0.30, 1.0), Color.html("#67E8F9")))
			if a.slot_role == CharacterEnums.PlayerPosition.GK and a.match_saves > 0: badges.add_child(MatchOverlays.make_stat_pill("save", str(a.match_saves), Color(0.28, 0.21, 0.06, 1.0), Color.html("#F2B738")))
			if a.slot_role != CharacterEnums.PlayerPosition.GK and a.match_tackles > 0: badges.add_child(MatchOverlays.make_stat_pill("tackling", str(a.match_tackles), UiTheme.BG_RAISED, UiTheme.TEXT_SECONDARY))
			if a.sent_off: badges.add_child(MatchOverlays.make_stat_pill("foul", "RC", Color(0.32, 0.10, 0.12, 1.0), Color.html("#F87171")))
			elif a.yellow_cards > 0: badges.add_child(MatchOverlays.make_stat_pill("foul", "YC", Color(0.28, 0.24, 0.06, 1.0), Color.html("#FACC15")))
			var r_lbl := Label.new()
			r_lbl.text = "%.1f" % r; r_lbl.custom_minimum_size = Vector2(38, 0); r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			UiTheme.apply_display_font(r_lbl, 22); r_lbl.add_theme_color_override("font_color", r_col)
			row.add_child(r_lbl)
			_ratings_list.add_child(row)
		visible = true


static func make_stat_pill(icon_name: String, text: String, bg: Color, fg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 6, 7, 2, fg * Color(1, 1, 1, 0.72), 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	p.add_child(row)
	if not icon_name.is_empty():
		var tr := TextureRect.new()
		tr.texture = ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D
		tr.custom_minimum_size = Vector2(17, 17); tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.modulate = fg; tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tr)
	var l := Label.new()
	l.text = text; l.add_theme_font_size_override("font_size", 17); l.add_theme_color_override("font_color", fg)
	row.add_child(l)
	return p


class MatchTimelineBar extends Control:
	var engine: MatchSimulationEngine = null

	func _init() -> void:
		custom_minimum_size = Vector2(0, 18)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 40.0: return
		var bar_y: float = sz.y * 0.5 - 2.0
		draw_rect(Rect2(0.0, bar_y, sz.x, 4.0), Color(0.16, 0.19, 0.18, 1.0))
		draw_line(Vector2(sz.x * 0.5, 2.0), Vector2(sz.x * 0.5, sz.y - 2.0), Color(0.95, 0.97, 0.95, 0.30), 1.5)
		if engine == null: return
		var prog: float = clampf(float(engine.match_minute) / 90.0, 0.0, 1.0)
		draw_rect(Rect2(0.0, bar_y, sz.x * prog, 4.0), UiTheme.ACCENT)
		var K := MatchSimulationEngine.TimelineEventKind
		for ev in engine.timeline_events:
			var ex: float = clampf((float(ev["minute"]) / 90.0) * sz.x, 4.0, sz.x - 4.0)
			var ey: float = 3.0 if bool(ev["is_home"]) else (sz.y - 3.0)
			match int(ev["kind"]):
				K.GOAL: draw_circle(Vector2(ex, ey), 4.0, Color.html("#4ADE80") if bool(ev["is_home"]) else Color.html("#FB7185"))
				K.YELLOW_CARD: draw_rect(Rect2(ex - 2.0, ey - 3.0, 4.0, 6.0), Color.html("#FACC15"))
				K.RED_CARD: draw_rect(Rect2(ex - 2.5, ey - 3.5, 5.0, 7.0), Color.html("#EF4444"))
				K.SUBSTITUTION: draw_circle(Vector2(ex, sz.y * 0.5), 3.2, Color.html("#67E8F9"))


class SubDragCard extends PanelContainer:
	const HOLD_TO_DRAG_MS: int = 180
	const MOVE_CANCEL_PX: float = 14.0
	var player_id: String = ""
	var is_starter: bool = false
	var can_drop: bool = false
	var clicked: Callable
	var drop_sub_onto_starter: Callable
	var normal_style: StyleBoxFlat
	var hover_drop_style: StyleBoxFlat
	var _was_dragged: bool = false
	var _hovering: bool = false
	var _press_down: bool = false
	var _hold_armed: bool = false
	var _press_time_ms: int = 0
	var _press_pos: Vector2 = Vector2.ZERO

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
				else:
					var dist: float = mb.global_position.distance_to(_press_pos)
					_press_down = false
					_hold_armed = false
					scale = Vector2.ONE
					if not _was_dragged and not get_viewport().gui_is_dragging() and dist < MOVE_CANCEL_PX and clicked.is_valid():
						clicked.call(player_id)
		elif event is InputEventMouseMotion and _press_down and not _was_dragged and not is_starter:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			var moved: float = mm.global_position.distance_to(_press_pos)
			if not _hold_armed:
				if moved > MOVE_CANCEL_PX:
					_press_down = false
			elif moved > 6.0:
				_begin_force_drag()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		return null

	func _begin_force_drag() -> void:
		_was_dragged = true
		_press_down = false
		_hold_armed = false
		scale = Vector2.ONE
		var preview := PanelContainer.new(); preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_HOVER, 10, 10, 6, Color.html("#67E8F9"), 2))
		var lbl := Label.new(); lbl.text = "Drop onto starter"; lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 17); lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		preview.add_child(lbl)
		force_drag(player_id, preview)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		var ok: bool = is_starter and can_drop and typeof(data) == TYPE_STRING and not str(data).is_empty()
		if ok and not _hovering and hover_drop_style != null:
			_hovering = true; add_theme_stylebox_override("panel", hover_drop_style)
		return ok

	func _process(_delta: float) -> void:
		if _press_down and not is_starter and not _hold_armed and (Time.get_ticks_msec() - _press_time_ms) >= HOLD_TO_DRAG_MS:
			_hold_armed = true
			pivot_offset = size * 0.5
			scale = Vector2(1.05, 1.05)
		if _hovering and (not get_viewport().gui_is_dragging() or not get_global_rect().has_point(get_global_mouse_position())):
			_hovering = false
			if normal_style != null: add_theme_stylebox_override("panel", normal_style)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END and _hovering:
			_hovering = false
			if normal_style != null: add_theme_stylebox_override("panel", normal_style)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		_hovering = false
		if normal_style != null: add_theme_stylebox_override("panel", normal_style)
		var in_id: String = str(data)
		if is_starter and not in_id.is_empty() and drop_sub_onto_starter.is_valid():
			drop_sub_onto_starter.call(player_id, in_id)


class MiniSubsPitchBackdrop extends Control:
	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 40.0 or sz.y < 40.0: return
		var ta: Color = Color.html("#1F5A36"); var tb: Color = Color.html("#24663E")
		var sh: float = sz.y / 8.0
		for i in range(8):
			draw_rect(Rect2(0.0, float(i) * sh, sz.x, sh + 1.0), ta if i % 2 == 0 else tb)
		var chalk := Color(0.94, 0.96, 0.94, 0.34); var pad: float = 8.0
		draw_rect(Rect2(pad, pad, sz.x - pad * 2.0, sz.y - pad * 2.0), chalk, false, 2.0)
		draw_line(Vector2(pad, sz.y * 0.5), Vector2(sz.x - pad, sz.y * 0.5), chalk, 2.0)
		draw_arc(sz * 0.5, minf(sz.x, sz.y) * 0.14, 0.0, TAU, 32, chalk, 2.0)
		draw_circle(sz * 0.5, 2.5, chalk)
		var bw: float = sz.x * 0.44; var bh: float = sz.y * 0.16; var bx: float = (sz.x - bw) * 0.5
		draw_rect(Rect2(bx, pad, bw, bh), chalk, false, 2.0)
		draw_rect(Rect2(bx, sz.y - pad - bh, bw, bh), chalk, false, 2.0)


class LiveSubsOverlay extends Control:
	signal substitution_requested(out_id: String, in_id: String)
	signal closed

	const CARD_SIZE: Vector2 = Vector2(106.0, 86.0)

	var _renderer_scene: PackedScene
	var _kit_builder: Callable
	var _quota_label: Label
	var _hint_label: Label
	var _pitch_canvas: Control
	var _bench_grid: GridContainer
	var _style_opt: OptionButton
	var _tackling_opt: OptionButton
	var _mentality_slider: HSlider
	var _mentality_val: Label
	var _pressing_slider: HSlider
	var _pressing_val: Label
	var _suppress_tactics: bool = false
	var _live_refs: Dictionary = {} # player_id -> {"rating": Label, "stam": ColorRect, "badges": HBoxContainer}
	var _selected_out_id: String = ""
	var _engine: MatchSimulationEngine = null

	func setup(renderer_scene: PackedScene, kit_builder: Callable) -> void:
		_renderer_scene = renderer_scene
		_kit_builder = kit_builder
		visible = false; anchor_right = 1.0; anchor_bottom = 1.0; z_index = 120

		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.62); dim.anchor_right = 1.0; dim.anchor_bottom = 1.0
		dim.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				close()
		)
		add_child(dim)

		var center := CenterContainer.new()
		center.anchor_right = 1.0; center.anchor_bottom = 1.0; center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)

		var modal := PanelContainer.new()
		modal.custom_minimum_size = Vector2(1020, 0); modal.mouse_filter = Control.MOUSE_FILTER_STOP
		modal.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.068, 0.062, 0.99), 16, 20, 16, Color.html("#67E8F9"), 2))
		center.add_child(modal)

		var vbox := VBoxContainer.new(); vbox.add_theme_constant_override("separation", 10); modal.add_child(vbox)
		var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 10); vbox.add_child(head)
		var ico := TextureRect.new()
		ico.texture = ResourceLoader.load("res://assets/icons/icon_subs.png") as Texture2D
		ico.custom_minimum_size = Vector2(20, 20); ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ico.modulate = Color.html("#67E8F9"); ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(ico)

		var title := Label.new(); title.text = "Substitutions & live tactics"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_display_font(title, 28); title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		head.add_child(title)

		var qp := PanelContainer.new(); qp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		qp.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.08, 0.20, 0.24, 1.0), 8, 10, 4, Color.html("#67E8F9"), 1))
		_quota_label = Label.new(); _quota_label.text = "5 left"
		_quota_label.add_theme_font_size_override("font_size", 18); _quota_label.add_theme_color_override("font_color", Color.html("#67E8F9"))
		qp.add_child(_quota_label); head.add_child(qp)

		var x_btn := Button.new(); x_btn.text = "X  Close"; x_btn.custom_minimum_size = Vector2(88, 34)
		UiTheme.style_secondary_button(x_btn, 34); x_btn.pressed.connect(close); head.add_child(x_btn)

		_hint_label = Label.new()
		_hint_label.add_theme_font_size_override("font_size", 17); _hint_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		vbox.add_child(_hint_label)
		vbox.add_child(UiTheme.make_chalk_rule())

		var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 14); vbox.add_child(cols)

		var subs_panel := PanelContainer.new(); subs_panel.custom_minimum_size = Vector2(246, 434)
		subs_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 12, 10, 10))
		cols.add_child(subs_panel)
		var lb := VBoxContainer.new(); lb.add_theme_constant_override("separation", 8); subs_panel.add_child(lb)
		var rh := Label.new(); rh.text = "Matchday subs"
		rh.add_theme_font_size_override("font_size", 19); rh.add_theme_color_override("font_color", Color.html("#67E8F9"))
		lb.add_child(rh)
		_bench_grid = GridContainer.new(); _bench_grid.columns = 2
		_bench_grid.add_theme_constant_override("h_separation", 8); _bench_grid.add_theme_constant_override("v_separation", 8)
		lb.add_child(_bench_grid)

		var pf := PanelContainer.new(); pf.custom_minimum_size = Vector2(468, 434); pf.clip_contents = true
		pf.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.TURF_BG, 12, 0, 0, UiTheme.TURF_LINE, 1))
		cols.add_child(pf)
		var ph := Control.new(); ph.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ph.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pf.add_child(ph)
		var pbg := MiniSubsPitchBackdrop.new(); pbg.anchor_right = 1.0; pbg.anchor_bottom = 1.0; pbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(pbg)
		_pitch_canvas = Control.new(); _pitch_canvas.anchor_right = 1.0; _pitch_canvas.anchor_bottom = 1.0; _pitch_canvas.clip_contents = true
		ph.add_child(_pitch_canvas)

		var tp := PanelContainer.new(); tp.custom_minimum_size = Vector2(246, 434); tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tp.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 12, 14, 12))
		cols.add_child(tp)
		var tb := VBoxContainer.new(); tb.add_theme_constant_override("separation", 8); tp.add_child(tb)
		var th := Label.new(); th.text = "Live tactics"
		th.add_theme_font_size_override("font_size", 21); th.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		tb.add_child(th); tb.add_child(UiTheme.make_chalk_rule())

		tb.add_child(_sm_lbl("Play style"))
		_style_opt = OptionButton.new(); _style_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s in ["Passing game", "Counter attack", "Wing play", "Long ball", "Shoot on sight"]: _style_opt.add_item(s)
		UiTheme.style_dropdown(_style_opt, 34)
		_style_opt.item_selected.connect(func(i: int) -> void:
			if not _suppress_tactics and _engine != null: _engine.home_tactics.style = i
		)
		tb.add_child(_style_opt)

		tb.add_child(_sm_lbl("Tackling"))
		_tackling_opt = OptionButton.new(); _tackling_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s in ["Careful", "Normal", "Aggressive", "Reckless"]: _tackling_opt.add_item(s)
		UiTheme.style_dropdown(_tackling_opt, 32)
		_tackling_opt.item_selected.connect(func(i: int) -> void:
			if not _suppress_tactics and _engine != null: _engine.home_tactics.tackling = i
		)
		tb.add_child(_tackling_opt)

		var mr := HBoxContainer.new(); mr.add_child(_sm_lbl("Mentality"))
		_mentality_val = Label.new(); _mentality_val.text = "55"; _mentality_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mentality_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _mentality_val.add_theme_font_size_override("font_size", 18)
		_mentality_val.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); mr.add_child(_mentality_val); tb.add_child(mr)
		_mentality_slider = HSlider.new(); _mentality_slider.min_value = 0; _mentality_slider.max_value = 100; _mentality_slider.step = 5
		_mentality_slider.value_changed.connect(func(v: float) -> void:
			if not _suppress_tactics and _engine != null:
				_mentality_val.text = str(int(v))
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, true, int(v)))
		)
		tb.add_child(_mentality_slider)

		var pr := HBoxContainer.new(); pr.add_child(_sm_lbl("Pressing"))
		_pressing_val = Label.new(); _pressing_val.text = "55"; _pressing_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pressing_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _pressing_val.add_theme_font_size_override("font_size", 18)
		_pressing_val.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); pr.add_child(_pressing_val); tb.add_child(pr)
		_pressing_slider = HSlider.new(); _pressing_slider.min_value = 0; _pressing_slider.max_value = 100; _pressing_slider.step = 5
		_pressing_slider.value_changed.connect(func(v: float) -> void:
			if not _suppress_tactics and _engine != null:
				_pressing_val.text = str(int(v))
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_PRESSING, true, int(v)))
		)
		tb.add_child(_pressing_slider)

		var esp := Control.new(); esp.size_flags_vertical = Control.SIZE_EXPAND_FILL; tb.add_child(esp)
		var done_btn := Button.new(); done_btn.text = "Done"; done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_primary_button(done_btn, 38); done_btn.pressed.connect(close); tb.add_child(done_btn)

	static func _sm_lbl(txt: String) -> Label:
		var l := Label.new(); l.text = txt
		l.add_theme_font_size_override("font_size", 17); l.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
		return l

	func _unhandled_key_input(event: InputEvent) -> void:
		if visible and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			close(); get_viewport().set_input_as_handled()

	var _is_home_team: bool = true

	func open(engine: MatchSimulationEngine, is_home_team: bool = true) -> void:
		_engine = engine; _is_home_team = is_home_team; _selected_out_id = ""; refresh(); visible = true

	func close() -> void:
		if not visible: return
		visible = false; closed.emit()

	func refresh() -> void:
		if _engine == null: return
		var pend: int = 0
		for ps in _engine.pending_subs:
			if ps.is_home == _is_home_team:
				pend += 1
		var used: int = _engine.home_subs_used if _is_home_team else _engine.away_subs_used
		var left: int = maxi(0, MatchSimulationEngine.MAX_SUBS_PER_MATCH - used - pend)
		_quota_label.text = ("%d left (%d queued)" % [left, pend]) if pend > 0 else ("%d left" % left)
		_hint_label.text = "All 5 substitutions used or queued for this match." if left <= 0 else (
			"Subs apply at the next stoppage (throw-in, corner, FK, goal, or HT) — drag or tap to queue" if _selected_out_id.is_empty()
			else "Now click any Matchday sub on the left to queue the swap"
		)

		var tac: TacticsConfig = _engine.home_tactics if _is_home_team else _engine.away_tactics
		_suppress_tactics = true
		_style_opt.selected = tac.style
		_tackling_opt.selected = tac.tackling
		_mentality_slider.value = tac.mentality; _mentality_val.text = str(tac.mentality)
		_pressing_slider.value = tac.pressing; _pressing_val.text = str(tac.pressing)
		_suppress_tactics = false

		for c in _pitch_canvas.get_children(): c.queue_free()
		for c in _bench_grid.get_children(): c.queue_free()
		_live_refs.clear()

		var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
		var is_win: bool = (_engine.stats.home_goals > _engine.stats.away_goals) if _is_home_team else (_engine.stats.away_goals > _engine.stats.home_goals)
		var active_slots: Array[Dictionary] = SquadManager.get_active_slots()
		var pitch_sz := Vector2(468.0, 428.0)

		for a in _engine.agents:
			if a.is_home != _is_home_team or a.sent_off: continue
			var pid: String = a.player.player_id
			var norm: Vector2 = (active_slots[a.index]["normalized_pos"] as Vector2) if (a.index >= 0 and a.index < active_slots.size()) else Vector2(a.anchor_y_ratio, 0.5)
			var cx: float = clampf(norm.x * pitch_sz.x, CARD_SIZE.x * 0.5 + 8.0, pitch_sz.x - CARD_SIZE.x * 0.5 - 8.0)
			var cy: float = clampf(norm.y * pitch_sz.y, CARD_SIZE.y * 0.5 + 8.0, pitch_sz.y - CARD_SIZE.y * 0.5 - 8.0)
			var card := _make_card(a.player, a.slot_label, a.player.overall, a.compute_rating(is_win, is_draw), a.stamina, a.yellow_cards, a.match_goals, a.match_assists, a.match_saves if a.slot_role == CharacterEnums.PlayerPosition.GK else 0, true, _selected_out_id == pid, left > 0, left > 0)
			card.position = Vector2(cx - CARD_SIZE.x * 0.5, cy - CARD_SIZE.y * 0.5)
			card.clicked = func(id: String) -> void: _selected_out_id = "" if _selected_out_id == id else id; refresh()
			card.drop_sub_onto_starter = func(out_id: String, in_id: String) -> void:
				substitution_requested.emit(out_id, in_id); _selected_out_id = ""; close()
			_pitch_canvas.add_child(card)
			if _live_refs.has(pid):
				var br: HBoxContainer = (_live_refs[pid] as Dictionary)["badges"] as HBoxContainer
				br.size = Vector2(CARD_SIZE.x + 8.0, 22.0)
				br.position = Vector2(card.position.x - 4.0, card.position.y - 12.0)
				br.z_index = 10
				_pitch_canvas.add_child(br)

		var bench_list: Array[CharacterData] = _engine.home_bench if _is_home_team else _engine.away_bench
		if bench_list.is_empty():
			var empty := Label.new(); empty.text = "No subs remaining"
			empty.add_theme_font_size_override("font_size", 17); empty.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
			_bench_grid.add_child(empty); return

		for sub in bench_list:
			var can_pick: bool = left > 0 and not _selected_out_id.is_empty()
			var card := _make_card(sub, CharacterEnums.position_to_str(sub.position), sub.overall, -1.0, -1.0, 0, 0, 0, 0, false, false, can_pick, false)
			card.clicked = func(sub_id: String) -> void:
				if not _selected_out_id.is_empty():
					substitution_requested.emit(_selected_out_id, sub_id); _selected_out_id = ""; close()
			_bench_grid.add_child(card)

	func _make_card(p: CharacterData, pos_txt: String, ovr: int, rating: float, stam: float, yc: int, g: int, ast: int, sv: int, is_starter: bool, sel: bool, inter: bool, can_drop: bool) -> SubDragCard:
		var r_col: Color = UiTheme.get_rarity_accent(p.rarity)
		var surf: Color = Color(0.11, 0.25, 0.18, 1.0) if sel else UiTheme.get_rarity_card_surface(p.rarity)
		var n_style: StyleBoxFlat = UiTheme.make_panel(surf, 12, 0, 0, UiTheme.ACCENT if sel else r_col, 3 if sel else 2)
		var d_style: StyleBoxFlat = UiTheme.make_panel(Color(0.08, 0.22, 0.26, 1.0), 12, 0, 0, Color.html("#67E8F9"), 3)

		var card := SubDragCard.new()
		card.player_id = p.player_id; card.is_starter = is_starter; card.can_drop = can_drop
		card.normal_style = n_style; card.hover_drop_style = d_style
		card.custom_minimum_size = CARD_SIZE; card.size = CARD_SIZE; card.clip_contents = true
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if inter else Control.CURSOR_ARROW
		card.modulate = Color.WHITE if (inter or is_starter) else Color(1, 1, 1, 0.55)
		card.add_theme_stylebox_override("panel", n_style)

		var root := Control.new(); root.size_flags_horizontal = Control.SIZE_EXPAND_FILL; root.size_flags_vertical = Control.SIZE_EXPAND_FILL
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(root)
		var body := HBoxContainer.new(); body.anchor_right = 1.0; body.anchor_bottom = 1.0
		body.offset_left = 6; body.offset_top = 3; body.offset_right = -2; body.offset_bottom = -20
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_theme_constant_override("separation", 0); root.add_child(body)
		var rail := VBoxContainer.new(); rail.custom_minimum_size = Vector2(38, 0); rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE; rail.add_theme_constant_override("separation", -3); body.add_child(rail)

		var pos_lbl := Label.new(); pos_lbl.text = "%s #%d" % [pos_txt, SquadManager.get_jersey_number(p)]
		pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pos_lbl.add_theme_font_size_override("font_size", 15); pos_lbl.add_theme_color_override("font_color", UiTheme.ACCENT if is_starter else r_col.lightened(0.22))
		rail.add_child(pos_lbl)

		var val_lbl := Label.new(); val_lbl.text = ("%.1f" % rating) if rating >= 0.0 else str(ovr)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.apply_display_font(val_lbl, 22 if rating >= 0.0 else 26)
		val_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if rating < 0.0 else (Color.html("#F2B738") if rating >= 8.0 else (UiTheme.POSITIVE if rating >= 7.0 else (UiTheme.TEXT_PRIMARY if rating >= 6.0 else UiTheme.NEGATIVE))))
		rail.add_child(val_lbl)

		var fw := CenterContainer.new(); fw.mouse_filter = Control.MOUSE_FILTER_IGNORE; fw.add_child(UiTheme.make_flag_icon(p.nationality_code)); rail.add_child(fw)
		var pw := CenterContainer.new(); pw.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pw.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pw.clip_contents = true; pw.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(pw)
		var vpc := SubViewportContainer.new(); vpc.custom_minimum_size = Vector2(60, 62); vpc.stretch = false
		vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pw.add_child(vpc)
		var vp := SubViewport.new(); vp.size = Vector2i(60, 62); vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE; vpc.add_child(vp)
		var rend := _renderer_scene.instantiate() as CharacterRenderer
		rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48; rend.position = Vector2(30, 84); rend.scale = Vector2(1.8, 1.8)
		rend.enable_idle_animation = false; vp.add_child(rend)
		rend.apply_appearance(_kit_builder.call(p, p.position == CharacterEnums.PlayerPosition.GK) as AppearanceConfig)

		var badges_row := HBoxContainer.new(); badges_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badges_row.alignment = BoxContainer.ALIGNMENT_END; badges_row.add_theme_constant_override("separation", 4)
		var stam_fill := ColorRect.new()
		if stam >= 0.0:
			var st := ColorRect.new(); st.color = Color(0, 0, 0, 0.72)
			st.anchor_top = 1.0; st.anchor_right = 1.0; st.anchor_bottom = 1.0
			st.offset_left = 2; st.offset_right = -2; st.offset_top = -24; st.offset_bottom = -20; st.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(st)
			stam_fill.anchor_right = clampf(stam / 100.0, 0.04, 1.0); stam_fill.anchor_bottom = 1.0
			stam_fill.color = UiTheme.POSITIVE if stam >= 70.0 else (UiTheme.WARNING if stam >= 45.0 else UiTheme.NEGATIVE)
			stam_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; st.add_child(stam_fill)
		if is_starter:
			_populate_badges(badges_row, g, ast, sv, yc)
			_live_refs[p.player_id] = {"rating": val_lbl, "stam": stam_fill, "badges": badges_row}

		var nb := Panel.new(); nb.anchor_top = 1.0; nb.anchor_right = 1.0; nb.anchor_bottom = 1.0
		nb.offset_left = 2; nb.offset_right = -2; nb.offset_top = -20; nb.offset_bottom = -2; nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nbs := StyleBoxFlat.new(); nbs.bg_color = Color(0.04, 0.047, 0.043, 0.90)
		nbs.corner_radius_bottom_left = 10; nbs.corner_radius_bottom_right = 10; nb.add_theme_stylebox_override("panel", nbs); root.add_child(nb)
		var parts: PackedStringArray = p.display_name.split(" ")
		var nl := Label.new(); nl.text = parts[parts.size() - 1]; nl.anchor_top = 1.0; nl.anchor_right = 1.0; nl.anchor_bottom = 1.0
		nl.offset_left = 5; nl.offset_right = -5; nl.offset_top = -20; nl.offset_bottom = -2
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nl.clip_text = true; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 17); nl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); root.add_child(nl)
		return card

	func update_live_stats() -> void:
		if not visible or _engine == null: return
		var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
		var is_win: bool = _engine.stats.home_goals > _engine.stats.away_goals
		for a in _engine.agents:
			if not a.is_home or a.sent_off or not _live_refs.has(a.player.player_id): continue
			var ref: Dictionary = _live_refs[a.player.player_id] as Dictionary
			var r_lbl: Label = ref["rating"] as Label
			var r: float = a.compute_rating(is_win, is_draw)
			r_lbl.text = "%.1f" % r
			r_lbl.add_theme_color_override("font_color", Color.html("#F2B738") if r >= 8.0 else (UiTheme.POSITIVE if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else UiTheme.NEGATIVE)))
			var sf: ColorRect = ref["stam"] as ColorRect
			sf.anchor_right = clampf(a.stamina / 100.0, 0.04, 1.0)
			sf.color = UiTheme.POSITIVE if a.stamina >= 70.0 else (UiTheme.WARNING if a.stamina >= 45.0 else UiTheme.NEGATIVE)
			_populate_badges(ref["badges"] as HBoxContainer, a.match_goals, a.match_assists, a.match_saves if a.slot_role == CharacterEnums.PlayerPosition.GK else 0, a.yellow_cards)

	static func _populate_badges(row: HBoxContainer, g: int, ast: int, sv: int, yc: int) -> void:
		for c in row.get_children(): c.queue_free()
		if g > 0: row.add_child(MatchOverlays.make_stat_pill("matchday", str(g), Color(0.06, 0.28, 0.14, 0.98), Color.html("#4ADE80")))
		if ast > 0: row.add_child(MatchOverlays.make_stat_pill("pass", str(ast), Color(0.05, 0.22, 0.28, 0.98), Color.html("#67E8F9")))
		if sv > 0: row.add_child(MatchOverlays.make_stat_pill("save", str(sv), Color(0.28, 0.20, 0.05, 0.98), Color.html("#F2B738")))
		if yc > 0:
			var yw := PanelContainer.new(); yw.size_flags_vertical = Control.SIZE_SHRINK_CENTER; yw.mouse_filter = Control.MOUSE_FILTER_IGNORE
			yw.add_theme_stylebox_override("panel", UiTheme.make_panel(Color.html("#FACC15"), 3, 5, 7, Color.html("#181A2E"), 1))
			row.add_child(yw)


class FifaCornerPlayerHud extends PanelContainer:
	var _is_home: bool = true
	var _portrait: CharacterRenderer
	var _vp: SubViewport
	var _pos_label: Label
	var _name_label: Label
	var _rating_label: Label
	var _stamina_fill: ColorRect
	var _box_style: StyleBoxFlat
	var _last_pid: String = ""
	var _last_r: String = ""
	var _last_n: String = ""
	var _last_pos: String = ""
	var _last_sn: int = 0
	var _last_stam_pct: int = -1

	func setup(renderer_scene: PackedScene, is_home: bool) -> void:
		_is_home = is_home
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(186, 48)
		var accent: Color = Color.html("#4ADE80") if is_home else Color.html("#FB7185")
		_box_style = StyleBoxFlat.new()
		_box_style.bg_color = Color(0.045, 0.058, 0.052, 0.90)
		_box_style.border_color = accent
		_box_style.border_width_left = 3 if is_home else 1
		_box_style.border_width_right = 1 if is_home else 3
		_box_style.border_width_top = 1; _box_style.border_width_bottom = 1
		_box_style.corner_radius_top_left = 9; _box_style.corner_radius_top_right = 9
		_box_style.corner_radius_bottom_left = 9; _box_style.corner_radius_bottom_right = 9
		_box_style.content_margin_left = 8; _box_style.content_margin_right = 8
		_box_style.content_margin_top = 5; _box_style.content_margin_bottom = 5
		add_theme_stylebox_override("panel", _box_style)

		var row := HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_theme_constant_override("separation", 8); add_child(row)
		var vpc := SubViewportContainer.new(); vpc.custom_minimum_size = Vector2(36, 36); vpc.stretch = false
		vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.size = Vector2i(36, 36); vp.transparent_bg = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vpc.add_child(vp)
		_vp = vp
		_portrait = renderer_scene.instantiate() as CharacterRenderer
		_portrait.scale_mode = CharacterEnums.CharacterScaleMode.CARD48; _portrait.position = Vector2(18, 48); _portrait.scale = Vector2(0.95, 0.95)
		_portrait.enable_idle_animation = false; vp.add_child(_portrait)

		var info_col := VBoxContainer.new(); info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE; info_col.add_theme_constant_override("separation", 2)
		var top_line := HBoxContainer.new(); top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE; top_line.add_theme_constant_override("separation", 5); info_col.add_child(top_line)
		_pos_label = Label.new(); _pos_label.text = "CM"; _pos_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pos_label.add_theme_font_size_override("font_size", 15); _pos_label.add_theme_color_override("font_color", accent)
		_name_label = Label.new(); _name_label.text = "—"; _name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name_label.clip_text = true; _name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if is_home else HORIZONTAL_ALIGNMENT_RIGHT
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE; _name_label.add_theme_font_size_override("font_size", 19)
		_name_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		if is_home: top_line.add_child(_pos_label); top_line.add_child(_name_label)
		else: top_line.add_child(_name_label); top_line.add_child(_pos_label)

		var st := ColorRect.new(); st.color = Color(0, 0, 0, 0.72); st.custom_minimum_size = Vector2(0, 4); st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stamina_fill = ColorRect.new(); _stamina_fill.color = UiTheme.POSITIVE; _stamina_fill.anchor_right = 1.0; _stamina_fill.anchor_bottom = 1.0; _stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(_stamina_fill); info_col.add_child(st)

		_rating_label = Label.new(); _rating_label.text = "6.2"; _rating_label.custom_minimum_size = Vector2(34, 0)
		_rating_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _rating_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_rating_label.mouse_filter = Control.MOUSE_FILTER_IGNORE; UiTheme.apply_display_font(_rating_label, 25)
		_rating_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		if is_home: row.add_child(vpc); row.add_child(info_col); row.add_child(_rating_label)
		else: row.add_child(_rating_label); row.add_child(info_col); row.add_child(vpc)

	func set_team_accent(accent: Color) -> void:
		_box_style.border_color = accent
		_pos_label.add_theme_color_override("font_color", accent.lightened(0.18))
		_last_pid = ""

	func update_agent(agent: MatchSimulationEngine.MatchAgent, has_pos: bool, team_win: bool, is_draw: bool, kit: AppearanceConfig) -> void:
		if agent == null:
			visible = false; return
		visible = true
		modulate = Color.WHITE if has_pos else Color(1, 1, 1, 0.62)
		var changed_p: bool = _last_pid != agent.player.player_id
		if changed_p and kit != null:
			_last_pid = agent.player.player_id
			_portrait.apply_appearance(kit)
			if _vp != null:
				_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var sn: int = SquadManager.get_jersey_number(agent.player) if agent.is_home else ((agent.index % 7) + 1)
		if _last_pos != agent.slot_label:
			_last_pos = agent.slot_label; _pos_label.text = agent.slot_label
		if changed_p or _last_sn != sn:
			_last_sn = sn
			var parts: PackedStringArray = agent.player.display_name.split(" ")
			var sur: String = parts[parts.size() - 1]
			var nt: String = ("#%d %s" % [sn, sur]) if _is_home else ("%s #%d" % [sur, sn])
			if _last_n != nt: _last_n = nt; _name_label.text = nt
		var r: float = agent.compute_rating(team_win, is_draw)
		var rt: String = "%.1f" % r
		if _last_r != rt:
			_last_r = rt; _rating_label.text = rt
			_rating_label.add_theme_color_override("font_color", Color.html("#F2B738") if r >= 8.0 else (UiTheme.POSITIVE if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else UiTheme.NEGATIVE)))
		var spct: int = int(clampf(agent.stamina, 4.0, 100.0))
		if spct != _last_stam_pct:
			_last_stam_pct = spct
			_stamina_fill.anchor_right = float(spct) / 100.0
			_stamina_fill.color = UiTheme.POSITIVE if spct >= 70 else (UiTheme.WARNING if spct >= 45 else UiTheme.NEGATIVE)


class VarCheckOverlay extends PanelContainer:
	var _header_label: Label
	var _detail_label: Label
	var _status_badge: Label
	var _scan_fill: ColorRect
	var _hide_timer: float = 0.0

	func _init() -> void:
		visible = false; custom_minimum_size = Vector2(400, 0); z_index = 65; mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.07, 0.09, 0.96), 14, 20, 14, Color.html("#38BDF8"), 2))
		var vbox := VBoxContainer.new(); vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; vbox.add_theme_constant_override("separation", 6); add_child(vbox)
		var top := HBoxContainer.new(); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_theme_constant_override("separation", 8); vbox.add_child(top)
		var vt_box := PanelContainer.new(); vt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vt_box.add_theme_stylebox_override("panel", UiTheme.make_panel(Color.html("#0EA5E9"), 6, 8, 2))
		var vt := Label.new(); vt.text = "VAR"; UiTheme.apply_display_font(vt, 25); vt.add_theme_color_override("font_color", Color(0.03, 0.06, 0.09))
		vt_box.add_child(vt); top.add_child(vt_box)
		_header_label = Label.new(); _header_label.text = "Checking incident"; _header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _header_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.apply_display_font(_header_label, 27); _header_label.add_theme_color_override("font_color", Color.html("#E0F2FE")); top.add_child(_header_label)
		_detail_label = Label.new(); _detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detail_label.add_theme_font_size_override("font_size", 19); _detail_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); vbox.add_child(_detail_label)
		var track := ColorRect.new(); track.color = Color(1, 1, 1, 0.12); track.custom_minimum_size = Vector2(0, 6); track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scan_fill = ColorRect.new(); _scan_fill.color = Color.html("#38BDF8"); _scan_fill.anchor_right = 0.0; _scan_fill.anchor_bottom = 1.0; _scan_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(_scan_fill); vbox.add_child(track)
		_status_badge = Label.new(); _status_badge.text = "Reviewing footage"; _status_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_display_font(_status_badge, 23); _status_badge.add_theme_color_override("font_color", Color.html("#38BDF8")); vbox.add_child(_status_badge)

	func _process(delta: float) -> void:
		if _hide_timer > 0.0:
			_hide_timer -= delta
			if _hide_timer <= 0.0: visible = false

	func open(reason: int, subject_name: String) -> void:
		_hide_timer = 0.0
		add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.07, 0.09, 0.96), 14, 20, 14, Color.html("#38BDF8"), 2))
		_header_label.text = "Possible penalty" if reason == MatchCommand.VarReason.POSSIBLE_PENALTY else "Possible red card"
		_detail_label.text = subject_name
		_status_badge.text = "Reviewing angles"
		_status_badge.add_theme_color_override("font_color", Color.html("#38BDF8"))
		_scan_fill.color = Color.html("#38BDF8"); _scan_fill.anchor_right = 0.0; visible = true

	func update_progress(remaining: float, total: float) -> void:
		_scan_fill.anchor_right = 1.0 - clampf(remaining / maxf(0.01, total), 0.0, 1.0)

	func show_outcome(outcome_label: String, overturned: bool) -> void:
		var col: Color = Color.html("#F87171") if overturned else Color.html("#4ADE80")
		add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.065, 0.075, 0.97), 14, 20, 14, col, 2))
		_header_label.text = "VAR decision"; _status_badge.text = outcome_label
		_status_badge.add_theme_color_override("font_color", col); _scan_fill.color = col; _scan_fill.anchor_right = 1.0; _hide_timer = 1.45
