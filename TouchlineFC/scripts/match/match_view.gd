class_name MatchView
extends Control

## Milestone 4: Live 2D 16-Bit Pixel 7v7 Match Viewer with MatchCommand queue,
## 45s halves + 15s halftime break, broadcast GOAL/VAR/PEN/FT overlays, 0.60x goal replays,
## tunnel & dugout animations, adaptive stadium audio, and DL-071 Lineups tab.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const BOT_CLUB_NAMES: Array[String] = [
	"Metro Rovers", "Harbor Athletic", "Ironworks FC", "Solstice United",
	"Northgate City", "Redbrick Sporting", "Cedar Park FC", "Crown Wanderers",
]


class PixelPitchDrawer extends Node2D:
	var engine: MatchSimulationEngine = null
	var agent_visuals: Array[Dictionary] = [] # {"agent": MatchAgent, "node": CharacterRenderer}
	var has_replay_ball: bool = false
	var replay_ball_pos: Vector2 = Vector2.ZERO
	var replay_ball_height: float = 0.0
	var show_tactical_lines: bool = false

	func _draw() -> void:
		var w: float = MatchSimulationEngine.PITCH_WIDTH
		var h: float = MatchSimulationEngine.PITCH_HEIGHT
		var turf_a: Color = Color.html("#1F5A36")
		var turf_b: Color = Color.html("#24663E")
		var sw: float = w / 12.0
		for i in range(12):
			draw_rect(Rect2(float(i) * sw, 0.0, sw + 1.0, h), turf_a if i % 2 == 0 else turf_b)

		var chalk := Color(0.94, 0.96, 0.94, 0.56)
		var net_col := Color(0.94, 0.96, 0.94, 0.25)
		draw_rect(Rect2(14.0, 14.0, w - 28.0, h - 28.0), chalk, false, 3.0)
		draw_line(Vector2(w * 0.5, 14.0), Vector2(w * 0.5, h - 14.0), chalk, 3.0)
		draw_arc(Vector2(w * 0.5, h * 0.5), 64.0, 0.0, TAU, 40, chalk, 3.0)
		draw_circle(Vector2(w * 0.5, h * 0.5), 4.0, chalk)

		var pen_w: float = 126.0
		var pen_h: float = 260.0
		var pen_y: float = (h - pen_h) * 0.5
		draw_rect(Rect2(14.0, pen_y, pen_w, pen_h), chalk, false, 3.0)
		draw_rect(Rect2(w - 14.0 - pen_w, pen_y, pen_w, pen_h), chalk, false, 3.0)
		draw_circle(Vector2(102.0, h * 0.5), 3.0, chalk)
		draw_circle(Vector2(w - 102.0, h * 0.5), 3.0, chalk)

		var g_y: float = MatchSimulationEngine.GOAL_CENTER_Y - MatchSimulationEngine.GOAL_HALF_WIDTH
		var g_h: float = MatchSimulationEngine.GOAL_HALF_WIDTH * 2.0
		draw_rect(Rect2(2.0, g_y, 12.0, g_h), net_col, true)
		draw_rect(Rect2(2.0, g_y, 12.0, g_h), chalk, false, 2.0)
		draw_rect(Rect2(w - 14.0, g_y, 12.0, g_h), net_col, true)
		draw_rect(Rect2(w - 14.0, g_y, 12.0, g_h), chalk, false, 2.0)

		if engine == null:
			return

		if engine.phase == MatchCommand.MatchPhase.GOAL_CELEBRATION:
			var fc := Color(0.20, 0.88, 0.52, 0.42) if engine.last_goal_home else Color(0.95, 0.30, 0.34, 0.42)
			draw_rect(Rect2(w - 14.0 if engine.last_goal_home else 2.0, g_y, 12.0, g_h), fc, true)

		var hide_ring: bool = has_replay_ball or engine.phase == MatchCommand.MatchPhase.HALF_TIME or engine.phase == MatchCommand.MatchPhase.FULL_TIME
		for entry in agent_visuals:
			var a: MatchSimulationEngine.MatchAgent = entry["agent"] as MatchSimulationEngine.MatchAgent
			var nd: CharacterRenderer = entry["node"] as CharacterRenderer
			if a.sent_off or not is_instance_valid(nd):
				continue
			var alpha: float = nd.modulate.a
			if alpha <= 0.08:
				continue
			var pos: Vector2 = nd.position
			var has_ball: bool = not hide_ring and engine.ball_owner == a
			var ring: Color = (Color(0.29, 0.87, 0.50, alpha) if has_ball else Color(0.20, 0.80, 0.48, 0.56 * alpha)) if a.is_home else (Color(0.98, 0.44, 0.52, alpha) if has_ball else Color(0.95, 0.30, 0.34, 0.56 * alpha))
			draw_arc(pos + Vector2(0.0, 2.0), 15.0 if has_ball else 11.0, 0.0, TAU, 20, ring, 3.0 if has_ball else 1.6)
			if not has_replay_ball and a.stamina < 75.0 and alpha > 0.45:
				var frac: float = clampf(a.stamina / 100.0, 0.0, 1.0)
				var sc := Color(0.90, 0.28, 0.30, alpha) if frac < 0.45 else Color(0.85, 0.64, 0.25, alpha)
				draw_rect(Rect2(pos.x - 10.0, pos.y + 13.0, 20.0, 3.0), Color(0.0, 0.0, 0.0, 0.55 * alpha))
				draw_rect(Rect2(pos.x - 10.0, pos.y + 13.0, 20.0 * frac, 3.0), sc)
			if not has_replay_ball and a.yellow_cards > 0 and alpha > 0.45:
				draw_rect(Rect2(pos.x + 9.0, pos.y - 22.0, 5.0, 7.0), Color(0.98, 0.80, 0.08, alpha))

		# Dugouts & center tunnel
		draw_rect(Rect2(246.0, h - 13.0, 88.0, 11.0), Color(0.08, 0.14, 0.10, 0.72))
		draw_rect(Rect2(246.0, h - 13.0, 88.0, 11.0), Color(0.29, 0.87, 0.50, 0.55), false, 1.0)
		draw_rect(Rect2(w - 334.0, h - 13.0, 88.0, 11.0), Color(0.08, 0.12, 0.16, 0.72))
		draw_rect(Rect2(w - 334.0, h - 13.0, 88.0, 11.0), Color(0.98, 0.44, 0.52, 0.55), false, 1.0)
		draw_rect(Rect2(w * 0.5 - 28.0, h - 12.0, 56.0, 12.0), Color(0.03, 0.04, 0.04, 0.85))
		draw_line(Vector2(w * 0.5 - 28.0, h - 12.0), Vector2(w * 0.5 + 28.0, h - 12.0), Color(1, 1, 1, 0.45), 1.4)

		if show_tactical_lines and engine.phase != MatchCommand.MatchPhase.HALF_TIME and engine.phase != MatchCommand.MatchPhase.FULL_TIME:
			_draw_dashed_vline(engine.get_public_offside_line_x(true), 18.0, h - 18.0, Color(0.98, 0.80, 0.25, 0.55))
			_draw_dashed_vline(engine.get_public_offside_line_x(false), 18.0, h - 18.0, Color(0.38, 0.74, 0.98, 0.55))
			_draw_def_chain(true, Color(0.29, 0.87, 0.50, 0.36))
			_draw_def_chain(false, Color(0.98, 0.44, 0.52, 0.36))
			if engine.ball_owner != null and engine.ball_owner.velocity.length_squared() > 25.0:
				var d: Vector2 = engine.ball_owner.velocity.normalized()
				draw_line(engine.ball_owner.position, engine.ball_owner.position + d * 70.0, Color(1, 1, 1, 0.35), 1.5)

		if not has_replay_ball:
			var t_count: int = engine.ball_trail.size()
			for i in range(t_count):
				var tr: Dictionary = engine.ball_trail[i]
				var tp: Vector2 = tr["pos"] as Vector2
				var th: float = float(tr["height"])
				var f: float = float(i + 1) / float(t_count + 1)
				var tc: Color = Color(1.0, 0.85, 0.35, f * 0.48) if engine.shot_in_flight else (Color(0.58, 0.77, 0.99, f * 0.42) if th > 6.0 else Color(0.98, 0.99, 1.0, f * 0.34))
				draw_circle(tp + Vector2(0.0, -th), lerpf(2.0, 5.0, f), tc)

		var b_pos: Vector2 = replay_ball_pos if has_replay_ball else engine.ball_pos
		var b_h: float = replay_ball_height if has_replay_ball else engine.ball_height
		var hn: float = clampf(b_h / 34.0, 0.0, 1.0)
		var br: float = lerpf(5.8, 8.2, hn)
		draw_circle(b_pos + Vector2(0.0, 4.0), lerpf(5.5, 3.8, hn), Color(0, 0, 0, lerpf(0.42, 0.20, hn)))
		draw_circle(b_pos + Vector2(0.0, -b_h), br, Color.html("#F8FAFC"))
		draw_arc(b_pos + Vector2(0.0, -b_h), br, 0.0, TAU, 16, Color.html("#181A2E"), 1.8)

	func _draw_dashed_vline(x: float, y0: float, y1: float, col: Color) -> void:
		var y: float = y0
		while y < y1:
			draw_line(Vector2(x, y), Vector2(x, minf(y + 8.0, y1)), col, 1.4)
			y += 16.0

	func _draw_def_chain(is_home: bool, col: Color) -> void:
		var defs: Array[MatchSimulationEngine.MatchAgent] = []
		for a in engine.agents:
			if not a.sent_off and a.is_home == is_home and a.slot_role == CharacterEnums.PlayerPosition.DEF:
				defs.append(a)
		defs.sort_custom(func(x: MatchSimulationEngine.MatchAgent, y: MatchSimulationEngine.MatchAgent) -> bool: return x.position.y < y.position.y)
		for i in range(defs.size() - 1):
			draw_line(defs[i].position, defs[i + 1].position, col, 1.4)


class MiniFormationPitch extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var a: Color = Color.html("#1F5A36")
		var b: Color = Color.html("#24663E")
		var sh: float = h / 8.0
		for i in range(8):
			draw_rect(Rect2(0.0, float(i) * sh, w, sh + 1.0), a if i % 2 == 0 else b)
		var line := Color(1, 1, 1, 0.34)
		draw_rect(Rect2(4.0, 4.0, w - 8.0, h - 8.0), line, false, 1.4)
		draw_line(Vector2(4.0, h * 0.5), Vector2(w - 4.0, h * 0.5), line, 1.4)
		draw_arc(Vector2(w * 0.5, h * 0.5), 28.0, 0.0, TAU, 24, line, 1.4)
		draw_rect(Rect2(w * 0.5 - 62.0, 4.0, 124.0, 44.0), line, false, 1.4)
		draw_rect(Rect2(w * 0.5 - 62.0, h - 48.0, 124.0, 44.0), line, false, 1.4)


var _renderer_scene: PackedScene
var _engine: MatchSimulationEngine = MatchSimulationEngine.new()
var _agent_visuals: Array[Dictionary] = []
var _walking_off: Array[Dictionary] = []
var _walking_in: Dictionary = {} # MatchAgent -> {"from": Vector2, "timer": float, "dur": float}
var _tunnel_walk_progress: float = 0.0
var _kickoff_walk_timer: float = 0.0
var _kickoff_walk_dur: float = 1.15
var _waiting_for_kickoff: bool = false
var _was_goal_celeb: bool = false

var _pitch_drawer: PixelPitchDrawer
var _world_root: Node2D
var _players_layer: Node2D
var _pitch_overlay_layer: Control
var _agent_name_labels: Dictionary = {} # MatchAgent -> Label
var _carrier_pill: PanelContainer
var _carrier_label: Label
var _carrier_style_home: StyleBoxFlat
var _carrier_style_away: StyleBoxFlat
var _carrier_is_home: bool = true

var _home_corner_hud: MatchOverlays.FifaCornerPlayerHud
var _away_corner_hud: MatchOverlays.FifaCornerPlayerHud
var _last_home_hud_id: String = ""
var _last_away_hud_id: String = ""
var _last_home_hud_kit: AppearanceConfig = null
var _last_away_hud_kit: AppearanceConfig = null

var _home_badge: ClubBadgeControl
var _away_badge: ClubBadgeControl
var _home_name_label: Label
var _away_name_label: Label
var _score_num_label: Label
var _away_kit_hex: String = "#E1424A"
var _away_kit_pattern: String = "solid"
var _away_badge_shape: int = 1
var _away_badge_emblem: int = 0
var _ref_badge: Label
var _set_piece_strip: Label
var _clock_label: Label
var _added_time_badge: Label

var _goal_overlay: MatchOverlays.GoalBroadcastOverlay
var _penalty_overlay: MatchOverlays.PenaltyGoalOverlay
var _var_overlay: MatchOverlays.VarCheckOverlay
var _replay_banner: PanelContainer
var _replay_btn: Button
var _is_playing_replay: bool = false
var _replay_cursor: float = 0.0
var _ft_overlay: MatchOverlays.FullTimeSummaryOverlay
var _half_time_overlay: PanelContainer
var _ht_score_label: Label
var _ht_stats_label: Label
var _ht_timer_fill: ColorRect
var _ht_timer_label: Label
var _team_talk_btns: Array[Button] = []
var _commentary_box: RichTextLabel
var _timeline_bar: MatchOverlays.MatchTimelineBar
var _subs_overlay: MatchOverlays.LiveSubsOverlay
var _detail_modal: PlayerDetailModal

var _poss_row: Dictionary
var _pass_row: Dictionary
var _shot_row: Dictionary
var _save_row: Dictionary
var _tackle_row: Dictionary
var _intercept_row: Dictionary
var _foul_row: Dictionary
var _stamina_row: Dictionary

var _right_tab: int = 0
var _ratings_show_home: bool = true
var _lineups_show_home: bool = true
var _right_tab_accum: float = 0.0
var _r_tab_stats_btn: Button
var _r_tab_ratings_btn: Button
var _r_tab_lineups_btn: Button
var _stats_pane: VBoxContainer
var _ratings_pane: VBoxContainer
var _lineups_pane: VBoxContainer
var _rat_home_btn: Button
var _rat_away_btn: Button
var _lin_home_btn: Button
var _lin_away_btn: Button
var _live_ratings_list: VBoxContainer
var _live_lineups_box: VBoxContainer
var _rating_row_cache: Dictionary = {}
var _cached_ratings_side: int = -1

var _lines_btn: Button
var _pause_btn: Button
var _subs_btn: Button
var _summary_btn: Button
var _kickoff_btn: Button
var _speed_btn: Button
var _defend_btn: Button
var _balanced_btn: Button
var _attack_btn: Button
var _press_low_btn: Button
var _press_med_btn: Button
var _press_high_btn: Button

var _paused: bool = false
var _sim_speed: float = 1.0
var _match_counter: int = 1
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _goal_banner_timer: float = 0.0
var _subs_live_timer: float = 0.0
var _last_reward: int = 0
var _reward_paid: bool = false
var _commentary_lines: Array[String] = []
var _callouts: Array[Dictionary] = []


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_carrier_style_home = _make_carrier_style(Color(0.29, 0.87, 0.50, 0.72))
	_carrier_style_away = _make_carrier_style(Color(0.98, 0.44, 0.52, 0.72))
	_build_layout()

	_engine.goal_scored.connect(_on_goal_scored)
	_engine.save_made.connect(_on_save_made)
	_engine.pitch_callout.connect(_on_pitch_callout)
	_engine.commentary_logged.connect(_on_commentary)
	_engine.half_time_started.connect(_on_half_time_started)
	_engine.second_half_started.connect(_on_second_half_started)
	_engine.penalty_duel_started.connect(_on_penalty_duel_started)
	_engine.penalty_resolved.connect(_on_penalty_resolved)
	_engine.added_time_announced.connect(_on_added_time_announced)
	_engine.substituted.connect(_on_player_substituted)
	_engine.substituted_with_prev.connect(_on_player_substituted_visual)
	_engine.sound_triggered.connect(_on_match_sound_triggered)
	_engine.var_check_started.connect(_on_var_check_started)
	_engine.var_check_resolved.connect(_on_var_check_resolved)
	_engine.match_finished.connect(_on_match_finished)
	ClubIdentity.changed.connect(_on_club_identity_changed)

	prepare_preview_match()


func _exit_tree() -> void:
	if ClubIdentity.changed.is_connected(_on_club_identity_changed):
		ClubIdentity.changed.disconnect(_on_club_identity_changed)


static func _make_carrier_style(border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.05, 0.54)
	sb.border_color = border_col
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 4; sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 3; sb.corner_radius_bottom_right = 3
	sb.content_margin_left = 5; sb.content_margin_right = 5
	sb.content_margin_top = 0; sb.content_margin_bottom = 1
	return sb


func _on_club_identity_changed() -> void:
	_home_badge.apply_from_club(ClubIdentity.data)
	_home_corner_hud.set_team_accent(Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))))
	_home_name_label.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	_last_home_hud_id = ""; _last_away_hud_id = ""
	for entry in _agent_visuals:
		var ag: MatchSimulationEngine.MatchAgent = entry["agent"] as MatchSimulationEngine.MatchAgent
		var nd: CharacterRenderer = entry["node"] as CharacterRenderer
		nd.apply_appearance(_build_kit(ag.player.appearance, ag.is_home, ag.slot_role == CharacterEnums.PlayerPosition.GK))
	_update_hud()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		AudioManager.set_match_crowd_ambience(false)
		return

	var live_crowd: bool = not _paused and _engine.phase != MatchCommand.MatchPhase.FULL_TIME
	if live_crowd:
		var tension: float = 0.08 if _engine.phase == MatchCommand.MatchPhase.HALF_TIME else (
			1.0 if _engine.phase == MatchCommand.MatchPhase.PENALTY_DUEL else (
				0.88 if (_engine.ball_pos.x < 280.0 or _engine.ball_pos.x > MatchSimulationEngine.PITCH_WIDTH - 280.0) else 0.42
			)
		)
		AudioManager.set_match_crowd_ambience(true, tension)
	else:
		AudioManager.set_match_crowd_ambience(false)

	var dt: float = delta

	if _is_playing_replay and not _engine.last_goal_replay_frames.is_empty():
		_replay_cursor += dt * 30.0 * 0.60
		var r_idx: int = int(_replay_cursor)
		if r_idx >= _engine.last_goal_replay_frames.size():
			_stop_goal_replay()
		else:
			var rf: MatchSimulationEngine.ReplayFrame = _engine.last_goal_replay_frames[r_idx]
			var r_scale: Vector2 = _world_root.scale
			var r_host: Vector2 = _pitch_overlay_layer.size
			_carrier_pill.visible = false
			for i in range(mini(_agent_visuals.size(), rf.agent_positions.size())):
				var ag: MatchSimulationEngine.MatchAgent = _agent_visuals[i]["agent"] as MatchSimulationEngine.MatchAgent
				var nd: CharacterRenderer = _agent_visuals[i]["node"] as CharacterRenderer
				nd.position = rf.agent_positions[i]; nd.modulate = Color.WHITE
				nd.z_index = 10 + int(rf.agent_positions[i].y * 0.1)
				if _agent_name_labels.has(ag):
					var r_lbl: Label = _agent_name_labels[ag] as Label
					r_lbl.visible = not ag.sent_off
					var sp: Vector2 = nd.position * r_scale
					r_lbl.position = Vector2(clampf(sp.x - r_lbl.size.x * 0.5, 2.0, maxf(2.0, r_host.x - r_lbl.size.x - 2.0)), clampf(sp.y + 14.0 * r_scale.y, 2.0, maxf(2.0, r_host.y - 18.0)))
			_pitch_drawer.has_replay_ball = true
			_pitch_drawer.replay_ball_pos = rf.ball_pos
			_pitch_drawer.replay_ball_height = rf.ball_height
			_pitch_drawer.queue_redraw()
		return

	if _kickoff_walk_timer > 0.0:
		_kickoff_walk_timer = maxf(0.0, _kickoff_walk_timer - dt)
		if _kickoff_walk_timer <= 0.0:
			AudioManager.play_whistle()
	elif _engine.is_running and not _paused:
		var rem: float = dt * _sim_speed
		var max_step: float = 1.0 / 60.0
		while rem > 0.0 and _engine.is_running:
			var s: float = minf(rem, max_step)
			_engine.step(s)
			rem -= s

	var goal_now: bool = _engine.phase == MatchCommand.MatchPhase.GOAL_CELEBRATION
	if _was_goal_celeb and not goal_now:
		_goal_overlay.visible = false
		_goal_banner_timer = 0.0
	_was_goal_celeb = goal_now

	var w_scale: Vector2 = _world_root.scale
	var host_sz: Vector2 = _pitch_overlay_layer.size
	var show_names: bool = not _waiting_for_kickoff and _engine.phase != MatchCommand.MatchPhase.HALF_TIME and not goal_now
	var want_exit: bool = _waiting_for_kickoff or _engine.phase == MatchCommand.MatchPhase.HALF_TIME or _engine.phase == MatchCommand.MatchPhase.FULL_TIME
	_tunnel_walk_progress = 1.0 if _waiting_for_kickoff else move_toward(_tunnel_walk_progress, 1.0 if want_exit else 0.0, dt * 0.65)
	var tunnel_pos := Vector2(MatchSimulationEngine.PITCH_WIDTH * 0.5, MatchSimulationEngine.PITCH_HEIGHT + 8.0)

	_home_corner_hud.visible = not _waiting_for_kickoff
	_away_corner_hud.visible = not _waiting_for_kickoff

	for i in range(_walking_off.size() - 1, -1, -1):
		var w: Dictionary = _walking_off[i]
		var nt: float = float(w["timer"]) + dt
		var f: float = clampf(nt / float(w["dur"]), 0.0, 1.0)
		var wn: CharacterRenderer = w["node"] as CharacterRenderer
		var wf: Vector2 = w["from"] as Vector2
		var wt: Vector2 = w["to"] as Vector2
		wn.position = wf.lerp(wt, f)
		wn.modulate = Color(1, 1, 1, 1.0 - f * 0.85)
		wn.set_match_motion((wt - wf).normalized() * 140.0, false, false, false)
		if f >= 1.0:
			wn.queue_free(); _walking_off.remove_at(i)
		else:
			w["timer"] = nt

	for entry in _agent_visuals:
		var a: MatchSimulationEngine.MatchAgent = entry["agent"] as MatchSimulationEngine.MatchAgent
		var nd: CharacterRenderer = entry["node"] as CharacterRenderer
		nd.visible = not a.sent_off and not _waiting_for_kickoff
		var r_pos: Vector2 = a.position
		var alpha: float = 1.0
		if _waiting_for_kickoff:
			r_pos = tunnel_pos; alpha = 0.0
		elif _walking_in.has(a):
			var wi: Dictionary = _walking_in[a] as Dictionary
			var wnt: float = float(wi["timer"]) + dt
			var wf2: float = clampf(wnt / float(wi["dur"]), 0.0, 1.0)
			r_pos = (wi["from"] as Vector2).lerp(a.position, wf2)
			alpha = lerpf(0.3, 1.0, wf2)
			if wf2 >= 1.0: _walking_in.erase(a)
			else: wi["timer"] = wnt
		elif _kickoff_walk_timer > 0.0:
			var kf: float = 1.0 - (_kickoff_walk_timer / maxf(0.1, _kickoff_walk_dur))
			r_pos = tunnel_pos.lerp(a.position, clampf(kf, 0.0, 1.0))
			alpha = lerpf(0.25, 1.0, kf)
		elif _tunnel_walk_progress > 0.01:
			r_pos = a.position.lerp(tunnel_pos, _tunnel_walk_progress)
			alpha = 1.0 - _tunnel_walk_progress * 0.90

		nd.position = r_pos
		nd.modulate = Color(1, 1, 1, alpha)
		nd.z_index = 10 + int(r_pos.y * 0.1)
		var celeb: bool = goal_now and a.is_home == _engine.last_goal_home
		var gk_dive: bool = a.slot_role == CharacterEnums.PlayerPosition.GK and _engine.shot_in_flight and a.is_home != _engine.last_touch_home and _engine.ball_pos.distance_to(a.position) < 120.0
		nd.set_match_motion((tunnel_pos - a.position).normalized() * 140.0 if want_exit else a.velocity, a.kick_anim_timer > 0.0, celeb, gk_dive)

		if _agent_name_labels.has(a):
			var n_lbl: Label = _agent_name_labels[a] as Label
			n_lbl.visible = show_names and not a.sent_off and _engine.ball_owner != a and _tunnel_walk_progress < 0.3
			if n_lbl.visible:
				var sp2: Vector2 = r_pos * w_scale
				n_lbl.position = Vector2(clampf(sp2.x - n_lbl.size.x * 0.5, 2.0, maxf(2.0, host_sz.x - n_lbl.size.x - 2.0)), clampf(sp2.y + 14.0 * w_scale.y, 2.0, maxf(2.0, host_sz.y - 18.0)))

	if _engine.ball_owner != null and show_names and _kickoff_walk_timer <= 0.05 and _tunnel_walk_progress < 0.25:
		var owner := _engine.ball_owner
		if owner.is_home != _carrier_is_home or not _carrier_pill.visible:
			_carrier_is_home = owner.is_home
			_carrier_label.add_theme_color_override("font_color", Color(0.90, 0.99, 0.93, 0.96) if owner.is_home else Color(1.0, 0.90, 0.91, 0.96))
			_carrier_pill.add_theme_stylebox_override("panel", _carrier_style_home if owner.is_home else _carrier_style_away)
		var c_num: int = SquadManager.get_jersey_number(owner.player) if owner.is_home else ((owner.index % 7) + 1)
		var tag_txt: String = "#%d %s" % [c_num, _surname(owner.player.display_name)]
		if _carrier_label.text != tag_txt:
			_carrier_label.text = tag_txt; _carrier_pill.reset_size()
		_carrier_pill.visible = true
		var p_sz: Vector2 = _carrier_pill.get_combined_minimum_size()
		var o_pos: Vector2 = owner.position
		for e in _agent_visuals:
			if e["agent"] == owner:
				o_pos = (e["node"] as CharacterRenderer).position; break
		var csp: Vector2 = o_pos * w_scale
		_carrier_pill.position = Vector2(clampf(csp.x - p_sz.x * 0.5, 4.0, maxf(4.0, host_sz.x - p_sz.x - 4.0)), clampf(csp.y + 14.0 * w_scale.y, 4.0, maxf(4.0, host_sz.y - p_sz.y - 4.0)))
	else:
		_carrier_pill.visible = false

	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var home_lead: bool = _engine.stats.home_goals > _engine.stats.away_goals
	var home_focus: MatchSimulationEngine.MatchAgent = _engine.ball_owner if (_engine.ball_owner != null and _engine.ball_owner.is_home) else _nearest_active(true)
	var away_focus: MatchSimulationEngine.MatchAgent = _engine.ball_owner if (_engine.ball_owner != null and not _engine.ball_owner.is_home) else _nearest_active(false)
	if home_focus != null and home_focus.player.player_id != _last_home_hud_id:
		_last_home_hud_id = home_focus.player.player_id
		_last_home_hud_kit = _build_kit(home_focus.player.appearance, true, home_focus.slot_role == CharacterEnums.PlayerPosition.GK)
	if away_focus != null and away_focus.player.player_id != _last_away_hud_id:
		_last_away_hud_id = away_focus.player.player_id
		_last_away_hud_kit = _build_kit(away_focus.player.appearance, false, away_focus.slot_role == CharacterEnums.PlayerPosition.GK)
	if not _waiting_for_kickoff:
		_home_corner_hud.update_agent(home_focus, _engine.ball_owner != null and _engine.ball_owner.is_home, home_lead, is_draw, _last_home_hud_kit)
		_away_corner_hud.update_agent(away_focus, _engine.ball_owner != null and not _engine.ball_owner.is_home, not home_lead and not is_draw, is_draw, _last_away_hud_kit)
	else:
		_home_corner_hud.visible = false
		_away_corner_hud.visible = false

	_pitch_drawer.queue_redraw()
	_timeline_bar.queue_redraw()
	_update_hud()

	if _subs_overlay.visible:
		_subs_live_timer += dt
		if _subs_live_timer >= 0.25:
			_subs_live_timer = 0.0
			_subs_overlay.update_live_stats()

	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - 2.2 * dt)
		_shake_time += dt * 40.0
		var sk: float = _trauma * _trauma
		_world_root.position = Vector2(sin(_shake_time * 1.7) * 10.0 * sk, sin(_shake_time * 2.3) * 7.0 * sk)
	elif _world_root.position != Vector2.ZERO:
		_world_root.position = Vector2.ZERO

	if _goal_banner_timer > 0.0:
		_goal_banner_timer -= dt
		if _goal_banner_timer <= 0.0:
			_goal_overlay.visible = false

	for i in range(_callouts.size() - 1, -1, -1):
		var c: Dictionary = _callouts[i]
		var nl: float = float(c["life"]) - dt
		var cl: Label = c["label"] as Label
		if nl <= 0.0:
			if is_instance_valid(cl): cl.queue_free()
			_callouts.remove_at(i)
		else:
			cl.position += Vector2(0.0, -24.0 * dt)
			cl.modulate = Color(1, 1, 1, clampf(nl / (float(c["max"]) * 0.45), 0.0, 1.0))
			c["life"] = nl


func _nearest_active(is_home: bool) -> MatchSimulationEngine.MatchAgent:
	var best: MatchSimulationEngine.MatchAgent = null
	var best_d: float = 1e18
	for a in _engine.agents:
		if a.is_home == is_home and not a.sent_off:
			var d: float = a.position.distance_squared_to(_engine.ball_pos)
			if d < best_d:
				best_d = d; best = a
	return best


func _build_layout() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.anchor_right = 1.0; root_vbox.anchor_bottom = 1.0
	root_vbox.add_theme_constant_override("separation", 12)
	add_child(root_vbox)

	var score_panel := PanelContainer.new()
	score_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 12, 16, 10))
	root_vbox.add_child(score_panel)
	var score_vbox := VBoxContainer.new(); score_vbox.add_theme_constant_override("separation", 6); score_panel.add_child(score_vbox)
	var score_row := HBoxContainer.new(); score_row.add_theme_constant_override("separation", 10); score_vbox.add_child(score_row)

	_clock_label = Label.new(); _clock_label.text = "00'"; _clock_label.custom_minimum_size = Vector2(68, 0)
	UiTheme.apply_display_font(_clock_label, 28); _clock_label.add_theme_color_override("font_color", UiTheme.ACCENT); score_row.add_child(_clock_label)
	_added_time_badge = Label.new(); _added_time_badge.text = "+2'"; _added_time_badge.visible = false; _added_time_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_added_time_badge.add_theme_font_size_override("font_size", 15); _added_time_badge.add_theme_color_override("font_color", Color.html("#FACC15")); score_row.add_child(_added_time_badge)

	var mid_score := HBoxContainer.new(); mid_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mid_score.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_score.add_theme_constant_override("separation", 8); score_row.add_child(mid_score)
	_home_badge = ClubBadgeControl.new(); _home_badge.custom_minimum_size = Vector2(28, 28); _home_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_home_badge.apply_from_club(ClubIdentity.data); mid_score.add_child(_home_badge)
	_home_name_label = Label.new(); _home_name_label.text = str(ClubIdentity.data.get("ClubName", "Touchline FC")); _home_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(_home_name_label, 24); _home_name_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); mid_score.add_child(_home_name_label)
	_score_num_label = Label.new(); _score_num_label.text = "0 – 0"; _score_num_label.custom_minimum_size = Vector2(68, 0); _score_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_num_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER; UiTheme.apply_display_font(_score_num_label, 30); _score_num_label.add_theme_color_override("font_color", UiTheme.ACCENT); mid_score.add_child(_score_num_label)
	_away_name_label = Label.new(); _away_name_label.text = "Metro Rovers"; _away_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(_away_name_label, 24); _away_name_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); mid_score.add_child(_away_name_label)
	_away_badge = ClubBadgeControl.new(); _away_badge.custom_minimum_size = Vector2(28, 28); _away_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_away_badge.apply(1, 5, "#E1424A", "#F8FAFC"); mid_score.add_child(_away_badge)

	_ref_badge = Label.new(); _ref_badge.text = "Ref 3/5"; _ref_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ref_badge.add_theme_font_size_override("font_size", 14); _ref_badge.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); score_row.add_child(_ref_badge)

	_speed_btn = Button.new(); _speed_btn.text = "1x"; _speed_btn.icon = _load_icon("speed"); _speed_btn.custom_minimum_size = Vector2(62, 36)
	UiTheme.style_secondary_button(_speed_btn, 36); _speed_btn.pressed.connect(_cycle_speed); score_row.add_child(_speed_btn)

	_lines_btn = Button.new(); _lines_btn.text = "Lines"; _lines_btn.custom_minimum_size = Vector2(62, 36)
	UiTheme.style_secondary_button(_lines_btn, 36)
	_lines_btn.pressed.connect(func() -> void:
		_pitch_drawer.show_tactical_lines = not _pitch_drawer.show_tactical_lines
		_style_emerald_pill(_lines_btn, _pitch_drawer.show_tactical_lines)
		_pitch_drawer.queue_redraw()
	)
	score_row.add_child(_lines_btn)

	_pause_btn = Button.new(); _pause_btn.text = "Kick off"; _pause_btn.icon = _load_icon("play"); _pause_btn.custom_minimum_size = Vector2(96, 36)
	UiTheme.style_secondary_button(_pause_btn, 36)
	_pause_btn.pressed.connect(func() -> void:
		var starting_ko: bool = _waiting_for_kickoff or (_paused and _engine.elapsed_play_seconds <= 0.01)
		_waiting_for_kickoff = false
		_paused = not _paused
		if starting_ko:
			_paused = false; _kickoff_walk_dur = 1.25; _kickoff_walk_timer = 1.25; _tunnel_walk_progress = 0.0
		if _paused: _style_primary_action(_pause_btn, "Kick off" if _engine.elapsed_play_seconds <= 0.01 else "Resume", "play")
		else: _style_secondary_action(_pause_btn, "Pause", "pause")
	)
	score_row.add_child(_pause_btn)

	_summary_btn = Button.new(); _summary_btn.text = "Summary"; _summary_btn.icon = _load_icon("album"); _summary_btn.custom_minimum_size = Vector2(96, 36); _summary_btn.visible = false
	UiTheme.style_secondary_button(_summary_btn, 36)
	_summary_btn.pressed.connect(func() -> void: _ft_overlay.open(_engine, _last_reward, _agent_kit))
	score_row.add_child(_summary_btn)

	_replay_btn = Button.new(); _replay_btn.text = "Replay"; _replay_btn.icon = _load_icon("play"); _replay_btn.custom_minimum_size = Vector2(82, 36); _replay_btn.visible = false
	UiTheme.style_secondary_button(_replay_btn, 36); _replay_btn.pressed.connect(_start_goal_replay); score_row.add_child(_replay_btn)

	_kickoff_btn = Button.new(); _kickoff_btn.text = "Restart"; _kickoff_btn.icon = _load_icon("restart"); _kickoff_btn.custom_minimum_size = Vector2(92, 36)
	UiTheme.style_secondary_button(_kickoff_btn, 36); _kickoff_btn.pressed.connect(start_new_live_match); score_row.add_child(_kickoff_btn)

	_timeline_bar = MatchOverlays.MatchTimelineBar.new(); _timeline_bar.engine = _engine; score_vbox.add_child(_timeline_bar)

	var split := BoxContainer.new(); split.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.add_theme_constant_override("separation", 16); root_vbox.add_child(split)
	resized.connect(func() -> void: split.vertical = size.x < 920.0)

	var left_col := VBoxContainer.new(); left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 2.05; left_col.add_theme_constant_override("separation", 12); split.add_child(left_col)

	var pitch_panel := PanelContainer.new(); pitch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pitch_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 14, 8, 8)); left_col.add_child(pitch_panel)
	var pitch_host := Control.new(); pitch_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pitch_host.size_flags_vertical = Control.SIZE_EXPAND_FILL; pitch_panel.add_child(pitch_host)

	var vpc := SubViewportContainer.new(); vpc.anchor_right = 1.0; vpc.anchor_bottom = 1.0; vpc.stretch = true; vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; pitch_host.add_child(vpc)
	var vp := SubViewport.new(); vp.size = Vector2i(int(MatchSimulationEngine.PITCH_WIDTH), int(MatchSimulationEngine.PITCH_HEIGHT))
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST; vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE; vpc.add_child(vp)

	_world_root = Node2D.new(); vp.add_child(_world_root)
	var fit_pitch := func() -> void:
		if vp.size.x > 0 and vp.size.y > 0:
			_world_root.scale = Vector2(float(vp.size.x) / MatchSimulationEngine.PITCH_WIDTH, float(vp.size.y) / MatchSimulationEngine.PITCH_HEIGHT)
	vp.size_changed.connect(fit_pitch); fit_pitch.call_deferred()

	_pitch_drawer = PixelPitchDrawer.new(); _pitch_drawer.engine = _engine; _pitch_drawer.agent_visuals = _agent_visuals; _world_root.add_child(_pitch_drawer)
	_players_layer = Node2D.new(); _players_layer.y_sort_enabled = true; _world_root.add_child(_players_layer)

	_pitch_overlay_layer = Control.new(); _pitch_overlay_layer.anchor_right = 1.0; _pitch_overlay_layer.anchor_bottom = 1.0
	_pitch_overlay_layer.clip_contents = true; _pitch_overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(_pitch_overlay_layer)

	_carrier_pill = PanelContainer.new(); _carrier_pill.visible = false; _carrier_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE; _carrier_pill.z_index = 20
	_carrier_label = Label.new(); _carrier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _carrier_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carrier_label.add_theme_font_size_override("font_size", 13); _carrier_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_carrier_label.add_theme_constant_override("outline_size", 2); _carrier_pill.add_child(_carrier_label); _pitch_overlay_layer.add_child(_carrier_pill)

	_home_corner_hud = MatchOverlays.FifaCornerPlayerHud.new(); _home_corner_hud.setup(_renderer_scene, true)
	_home_corner_hud.anchor_top = 1.0; _home_corner_hud.anchor_bottom = 1.0
	_home_corner_hud.offset_left = 10; _home_corner_hud.offset_top = -58; _home_corner_hud.offset_right = 204; _home_corner_hud.offset_bottom = -10; _home_corner_hud.z_index = 25
	_pitch_overlay_layer.add_child(_home_corner_hud)

	_away_corner_hud = MatchOverlays.FifaCornerPlayerHud.new(); _away_corner_hud.setup(_renderer_scene, false)
	_away_corner_hud.anchor_left = 1.0; _away_corner_hud.anchor_top = 1.0; _away_corner_hud.anchor_right = 1.0; _away_corner_hud.anchor_bottom = 1.0
	_away_corner_hud.offset_left = -204; _away_corner_hud.offset_top = -58; _away_corner_hud.offset_right = -10; _away_corner_hud.offset_bottom = -10; _away_corner_hud.z_index = 25
	_pitch_overlay_layer.add_child(_away_corner_hud)

	var gc := CenterContainer.new(); gc.anchor_right = 1.0; gc.anchor_bottom = 1.0; gc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(gc)
	_goal_overlay = MatchOverlays.GoalBroadcastOverlay.new(); _goal_overlay.setup(_renderer_scene); _goal_overlay.z_index = 60; gc.add_child(_goal_overlay)

	var htc := CenterContainer.new(); htc.anchor_right = 1.0; htc.anchor_bottom = 1.0; htc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(htc)
	_half_time_overlay = PanelContainer.new(); _half_time_overlay.visible = false; _half_time_overlay.custom_minimum_size = Vector2(460, 0); _half_time_overlay.z_index = 60
	_half_time_overlay.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.068, 0.062, 0.97), 16, 24, 20, UiTheme.ACCENT, 2)); htc.add_child(_half_time_overlay)
	var htv := VBoxContainer.new(); htv.add_theme_constant_override("separation", 10); _half_time_overlay.add_child(htv)
	var htt := Label.new(); htt.text = "Half time"; htt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; UiTheme.apply_display_font(htt, 36); htt.add_theme_color_override("font_color", UiTheme.ACCENT); htv.add_child(htt)
	_ht_score_label = Label.new(); _ht_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; UiTheme.apply_display_font(_ht_score_label, 30); _ht_score_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); htv.add_child(_ht_score_label)
	_ht_stats_label = Label.new(); _ht_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _ht_stats_label.add_theme_font_size_override("font_size", 14); _ht_stats_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); htv.add_child(_ht_stats_label)
	var htr := ColorRect.new(); htr.color = UiTheme.BG_RAISED; htr.custom_minimum_size = Vector2(0, 6); htv.add_child(htr)
	_ht_timer_fill = ColorRect.new(); _ht_timer_fill.color = UiTheme.ACCENT; _ht_timer_fill.anchor_right = 1.0; _ht_timer_fill.anchor_bottom = 1.0; htr.add_child(_ht_timer_fill)
	_ht_timer_label = Label.new(); _ht_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _ht_timer_label.add_theme_font_size_override("font_size", 14); _ht_timer_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); htv.add_child(_ht_timer_label)
	var talk_row := HBoxContainer.new(); talk_row.add_theme_constant_override("separation", 8); htv.add_child(talk_row)
	_team_talk_btns = [
		_make_team_talk_btn("Keep it tight", MatchCommand.TeamTalkOption.KEEP_IT_TIGHT),
		_make_team_talk_btn("Balanced", MatchCommand.TeamTalkOption.BALANCED_FOCUS),
		_make_team_talk_btn("Push for goals", MatchCommand.TeamTalkOption.PUSH_FOR_GOALS),
	]
	for b in _team_talk_btns: talk_row.add_child(b)
	var ht_br := HBoxContainer.new(); ht_br.add_theme_constant_override("separation", 8); htv.add_child(ht_br)
	var ht_sub := Button.new(); ht_sub.text = "Make sub"; ht_sub.icon = _load_icon("subs"); ht_sub.custom_minimum_size = Vector2(126, 40)
	UiTheme.style_secondary_button(ht_sub, 40); ht_sub.pressed.connect(func() -> void: _subs_overlay.open(_engine)); ht_br.add_child(ht_sub)
	var rdy := Button.new(); rdy.text = "Start 2nd half now"; rdy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_primary_button(rdy, 40); rdy.pressed.connect(func() -> void: _engine.queue_command(MatchCommand.make(MatchCommand.CommandType.READY_SECOND_HALF, true))); ht_br.add_child(rdy)

	var pc := CenterContainer.new(); pc.anchor_right = 1.0; pc.anchor_bottom = 1.0; pc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(pc)
	_penalty_overlay = MatchOverlays.PenaltyGoalOverlay.new(); _penalty_overlay.setup(_renderer_scene); _penalty_overlay.z_index = 60
	_penalty_overlay.zone_selected.connect(func(zone: int) -> void:
		var ct: int = MatchCommand.CommandType.PENALTY_AIM if _engine.penalty_attacker_home else MatchCommand.CommandType.GK_DIVE
		_engine.queue_command(MatchCommand.make(ct, true, zone))
	)
	pc.add_child(_penalty_overlay)

	var vc := CenterContainer.new(); vc.anchor_right = 1.0; vc.anchor_bottom = 1.0; vc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(vc)
	_var_overlay = MatchOverlays.VarCheckOverlay.new(); vc.add_child(_var_overlay)

	_replay_banner = PanelContainer.new(); _replay_banner.visible = false
	_replay_banner.anchor_left = 1.0; _replay_banner.anchor_right = 1.0; _replay_banner.offset_left = -212; _replay_banner.offset_top = 10; _replay_banner.offset_right = -10; _replay_banner.offset_bottom = 46; _replay_banner.z_index = 70
	_replay_banner.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.06, 0.04, 0.04, 0.92), 8, 10, 4, Color.html("#EF4444"), 1))
	var rpr := HBoxContainer.new(); rpr.add_theme_constant_override("separation", 8); _replay_banner.add_child(rpr)
	var rpd := Label.new(); rpd.text = "● Replay 0.6x"; rpd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rpd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(rpd, 18); rpd.add_theme_color_override("font_color", Color.html("#FCA5A5")); rpr.add_child(rpd)
	var rps := Button.new(); rps.text = "Skip"; rps.custom_minimum_size = Vector2(52, 26); UiTheme.style_secondary_button(rps, 26); rps.pressed.connect(_stop_goal_replay); rpr.add_child(rps)
	_pitch_overlay_layer.add_child(_replay_banner)

	_ft_overlay = MatchOverlays.FullTimeSummaryOverlay.new(); _ft_overlay.setup(_renderer_scene); _ft_overlay.next_match_pressed.connect(start_new_live_match); add_child(_ft_overlay)
	_subs_overlay = MatchOverlays.LiveSubsOverlay.new(); _subs_overlay.setup(_renderer_scene, func(p: CharacterData, is_gk: bool) -> AppearanceConfig: return _build_kit(p.appearance, true, is_gk))
	_subs_overlay.substitution_requested.connect(func(out_id: String, in_id: String) -> void:
		_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SUBSTITUTE, true, 0, out_id, in_id))
	)
	add_child(_subs_overlay)
	_detail_modal = preload("res://scenes/modals/PlayerDetailModal.tscn").instantiate() as PlayerDetailModal
	_detail_modal.z_index = 75
	add_child(_detail_modal)

	var ctrl_panel := PanelContainer.new(); ctrl_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 12, 14, 10)); left_col.add_child(ctrl_panel)
	var cr := HBoxContainer.new(); cr.add_theme_constant_override("separation", 6); ctrl_panel.add_child(cr)
	cr.add_child(_make_small_icon("mentality", UiTheme.TEXT_SECONDARY)); cr.add_child(_make_ctrl_lbl("Mentality"))
	_defend_btn = _make_toggle("Defend", func() -> void: _set_live_mentality(25)); _balanced_btn = _make_toggle("Balanced", func() -> void: _set_live_mentality(55)); _attack_btn = _make_toggle("Attack", func() -> void: _set_live_mentality(85))
	cr.add_child(_defend_btn); cr.add_child(_balanced_btn); cr.add_child(_attack_btn)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(4, 0); cr.add_child(gap)
	cr.add_child(_make_small_icon("pressing", UiTheme.TEXT_SECONDARY)); cr.add_child(_make_ctrl_lbl("Press"))
	_press_low_btn = _make_toggle("Low", func() -> void: _set_live_pressing(25)); _press_med_btn = _make_toggle("Med", func() -> void: _set_live_pressing(55)); _press_high_btn = _make_toggle("High", func() -> void: _set_live_pressing(85))
	cr.add_child(_press_low_btn); cr.add_child(_press_med_btn); cr.add_child(_press_high_btn)
	var fsp := Control.new(); fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cr.add_child(fsp)
	_subs_btn = Button.new(); _subs_btn.text = "Subs & tactics (5)"; _subs_btn.icon = _load_icon("subs"); _subs_btn.custom_minimum_size = Vector2(158, 34)
	UiTheme.style_secondary_button(_subs_btn, 34); _subs_btn.pressed.connect(func() -> void: _subs_overlay.open(_engine)); cr.add_child(_subs_btn)

	# RIGHT SIDEBAR
	var right_panel := PanelContainer.new(); right_panel.custom_minimum_size = Vector2(316, 0); right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL; right_panel.size_flags_stretch_ratio = 0.95
	right_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 14, 16, 14)); split.add_child(right_panel)
	var rvbox := VBoxContainer.new(); rvbox.add_theme_constant_override("separation", 8); right_panel.add_child(rvbox)

	var rt_row := HBoxContainer.new(); rt_row.add_theme_constant_override("separation", 6); rvbox.add_child(rt_row)
	_r_tab_stats_btn = Button.new(); _r_tab_stats_btn.text = "Stats"; _r_tab_stats_btn.icon = _load_icon("matchday"); _r_tab_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_r_tab_ratings_btn = Button.new(); _r_tab_ratings_btn.text = "Ratings"; _r_tab_ratings_btn.icon = _load_icon("stamina"); _r_tab_ratings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_r_tab_lineups_btn = Button.new(); _r_tab_lineups_btn.text = "Lineups"; _r_tab_lineups_btn.icon = _load_icon("squad"); _r_tab_lineups_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_r_tab_stats_btn.pressed.connect(func() -> void: _set_right_tab(0))
	_r_tab_ratings_btn.pressed.connect(func() -> void: _set_right_tab(1))
	_r_tab_lineups_btn.pressed.connect(func() -> void: _set_right_tab(2))
	rt_row.add_child(_r_tab_stats_btn); rt_row.add_child(_r_tab_ratings_btn); rt_row.add_child(_r_tab_lineups_btn)

	_stats_pane = VBoxContainer.new(); _stats_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL; _stats_pane.add_theme_constant_override("separation", 7); rvbox.add_child(_stats_pane)
	_poss_row = _add_stat_bar_row(_stats_pane, "matchday", "Possession")
	_pass_row = _add_stat_bar_row(_stats_pane, "pass", "Passes")
	_shot_row = _add_stat_bar_row(_stats_pane, "shot", "Shots")
	_save_row = _add_stat_bar_row(_stats_pane, "save", "GK saves")
	_tackle_row = _add_stat_bar_row(_stats_pane, "tackling", "Tackles")
	_intercept_row = _add_stat_bar_row(_stats_pane, "intercept", "Interceptions")
	_foul_row = _add_stat_bar_row(_stats_pane, "foul", "Fouls")
	_stamina_row = _add_stat_bar_row(_stats_pane, "stamina", "Avg stamina")

	_set_piece_strip = Label.new(); _set_piece_strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_piece_strip.add_theme_font_size_override("font_size", 13); _set_piece_strip.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); _stats_pane.add_child(_set_piece_strip)
	_stats_pane.add_child(UiTheme.make_chalk_rule())
	var ch := HBoxContainer.new(); ch.add_theme_constant_override("separation", 8); _stats_pane.add_child(ch)
	ch.add_child(_make_small_icon("commentary", UiTheme.TEXT_SECONDARY, 17))
	var ch_lbl := Label.new(); ch_lbl.text = "Live commentary"; UiTheme.apply_display_font(ch_lbl, 22); ch_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); ch.add_child(ch_lbl)
	_commentary_box = RichTextLabel.new(); _commentary_box.bbcode_enabled = true; _commentary_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_commentary_box.size_flags_vertical = Control.SIZE_EXPAND_FILL; _commentary_box.scroll_following = true
	_commentary_box.add_theme_font_size_override("normal_font_size", 14); _commentary_box.add_theme_color_override("default_color", UiTheme.TEXT_SECONDARY); _stats_pane.add_child(_commentary_box)

	_ratings_pane = VBoxContainer.new(); _ratings_pane.visible = false; _ratings_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL; _ratings_pane.add_theme_constant_override("separation", 8); rvbox.add_child(_ratings_pane)
	var rs := HBoxContainer.new(); rs.add_theme_constant_override("separation", 6); _ratings_pane.add_child(rs)
	_rat_home_btn = Button.new(); _rat_home_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _rat_away_btn = Button.new(); _rat_away_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rat_home_btn.pressed.connect(func() -> void: _ratings_show_home = true; _refresh_live_ratings_pane())
	_rat_away_btn.pressed.connect(func() -> void: _ratings_show_home = false; _refresh_live_ratings_pane())
	rs.add_child(_rat_home_btn); rs.add_child(_rat_away_btn)
	var r_scr := ScrollContainer.new(); r_scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; r_scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _ratings_pane.add_child(r_scr)
	_live_ratings_list = VBoxContainer.new(); _live_ratings_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _live_ratings_list.add_theme_constant_override("separation", 6); r_scr.add_child(_live_ratings_list)

	_lineups_pane = VBoxContainer.new(); _lineups_pane.visible = false; _lineups_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL; _lineups_pane.add_theme_constant_override("separation", 8); rvbox.add_child(_lineups_pane)
	var ls := HBoxContainer.new(); ls.add_theme_constant_override("separation", 6); _lineups_pane.add_child(ls)
	_lin_home_btn = Button.new(); _lin_home_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _lin_away_btn = Button.new(); _lin_away_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lin_home_btn.pressed.connect(func() -> void: _lineups_show_home = true; _refresh_live_lineups_pane())
	_lin_away_btn.pressed.connect(func() -> void: _lineups_show_home = false; _refresh_live_lineups_pane())
	ls.add_child(_lin_home_btn); ls.add_child(_lin_away_btn)
	var l_scr := ScrollContainer.new(); l_scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; l_scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _lineups_pane.add_child(l_scr)
	var lm := MarginContainer.new(); lm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lm.add_theme_constant_override("margin_right", 8); l_scr.add_child(lm)
	_live_lineups_box = VBoxContainer.new(); _live_lineups_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _live_lineups_box.add_theme_constant_override("separation", 6); lm.add_child(_live_lineups_box)

	_set_right_tab(0)


func _make_team_talk_btn(txt: String, opt: int) -> Button:
	var btn := Button.new(); btn.text = txt; btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; UiTheme.style_secondary_button(btn, 36)
	btn.pressed.connect(func() -> void:
		_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.TEAM_TALK, true, opt))
		for i in range(3): _style_emerald_pill(_team_talk_btns[i], i == opt)
		_refresh_live_control_states()
	)
	return btn


static func _load_icon(icon_name: String) -> Texture2D:
	return ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D


static func _make_small_icon(icon_name: String, tint: Color, px_size: int = 15) -> TextureRect:
	var tr := TextureRect.new(); tr.texture = _load_icon(icon_name); tr.custom_minimum_size = Vector2(px_size, px_size)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; tr.modulate = tint; tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func _add_stat_bar_row(parent: VBoxContainer, icon_name: String, title_txt: String) -> Dictionary:
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 2); parent.add_child(box)
	var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 4); box.add_child(lr)
	var lv := Label.new(); lv.text = "0"; lv.custom_minimum_size = Vector2(40, 0); lv.add_theme_font_size_override("font_size", 15); lv.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); lr.add_child(lv)
	var mw := HBoxContainer.new(); mw.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mw.alignment = BoxContainer.ALIGNMENT_CENTER; mw.add_theme_constant_override("separation", 5)
	mw.add_child(_make_small_icon(icon_name, UiTheme.TEXT_MUTED, 13))
	var mt := Label.new(); mt.text = title_txt; mt.add_theme_font_size_override("font_size", 14); mt.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); mw.add_child(mt); lr.add_child(mw)
	var rv := Label.new(); rv.text = "0"; rv.custom_minimum_size = Vector2(40, 0); rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; rv.add_theme_font_size_override("font_size", 15); rv.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); lr.add_child(rv)
	var br := HBoxContainer.new(); br.custom_minimum_size = Vector2(0, 5); br.add_theme_constant_override("separation", 2); box.add_child(br)
	var lb := ColorRect.new(); lb.color = UiTheme.ACCENT; lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lb.size_flags_stretch_ratio = 1.0; br.add_child(lb)
	var rb := ColorRect.new(); rb.color = Color.html("#C4555A"); rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rb.size_flags_stretch_ratio = 1.0; br.add_child(rb)
	return {"lv": lv, "rv": rv, "lb": lb, "rb": rb}


static func _update_stat_bar(row: Dictionary, left: int, right: int, suffix: String = "") -> void:
	(row["lv"] as Label).text = "%d%s" % [left, suffix]
	(row["rv"] as Label).text = "%d%s" % [right, suffix]
	var total: int = left + right
	(row["lb"] as ColorRect).size_flags_stretch_ratio = maxf(0.05, float(left) / float(total)) if total > 0 else 0.5
	(row["rb"] as ColorRect).size_flags_stretch_ratio = maxf(0.05, float(right) / float(total)) if total > 0 else 0.5


static func _make_ctrl_lbl(txt: String) -> Label:
	var l := Label.new(); l.text = txt; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", 15); l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); return l


static func _make_toggle(txt: String, on_click: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(60, 34); UiTheme.style_secondary_button(b, 34); b.pressed.connect(on_click); return b


static func _style_neutral_active_tab(btn: Button, active: bool) -> void:
	btn.add_theme_constant_override("icon_max_width", 16)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not active:
		UiTheme.style_secondary_button(btn, 34); return
	var box := StyleBoxFlat.new(); box.bg_color = UiTheme.BG_RAISED; box.border_color = UiTheme.ACCENT; box.border_width_bottom = 2
	box.corner_radius_top_left = 8; box.corner_radius_top_right = 8
	box.content_margin_left = 10; box.content_margin_right = 10; box.content_margin_top = 5; box.content_margin_bottom = 5
	for state in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(state, box)
	for c_key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		btn.add_theme_color_override(c_key, UiTheme.TEXT_PRIMARY)


static func _style_emerald_pill(btn: Button, active: bool) -> void:
	btn.add_theme_constant_override("icon_max_width", 16)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not active:
		UiTheme.style_secondary_button(btn, 34); return
	var box: StyleBoxFlat = UiTheme.make_panel(Color(0.11, 0.24, 0.17, 1.0), 8, 10, 5, UiTheme.ACCENT, 1)
	for state in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(state, box)
	for c_key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		btn.add_theme_color_override(c_key, UiTheme.TEXT_PRIMARY)


func _style_primary_action(btn: Button, txt: String, icon_name: String) -> void:
	btn.text = txt; btn.icon = _load_icon(icon_name); UiTheme.style_primary_button(btn, 36)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		btn.add_theme_color_override(k, UiTheme.DARK_INK)


func _style_secondary_action(btn: Button, txt: String, icon_name: String) -> void:
	btn.text = txt; btn.icon = _load_icon(icon_name); UiTheme.style_secondary_button(btn, 36)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		btn.add_theme_color_override(k, UiTheme.TEXT_PRIMARY)


func _refresh_live_control_states() -> void:
	var m: int = _engine.home_tactics.mentality; var p: int = _engine.home_tactics.pressing
	_style_emerald_pill(_defend_btn, m < 40); _style_emerald_pill(_balanced_btn, m >= 40 and m <= 70); _style_emerald_pill(_attack_btn, m > 70)
	_style_emerald_pill(_press_low_btn, p < 40); _style_emerald_pill(_press_med_btn, p >= 40 and p <= 70); _style_emerald_pill(_press_high_btn, p > 70)


func _set_live_mentality(val: int) -> void:
	SquadManager.tactics.mentality = val
	_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, true, val))
	_refresh_live_control_states()


func _set_live_pressing(val: int) -> void:
	SquadManager.tactics.pressing = val
	_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_PRESSING, true, val))
	_refresh_live_control_states()


func _cycle_speed() -> void:
	_sim_speed = 2.0 if _sim_speed < 1.5 else (4.0 if _sim_speed < 3.0 else 1.0)
	_speed_btn.text = "%dx" % int(_sim_speed)


func toggle_kickoff_for_capture() -> void:
	if _paused and _engine.phase != MatchCommand.MatchPhase.FULL_TIME:
		_waiting_for_kickoff = false; _tunnel_walk_progress = 0.0; _kickoff_walk_timer = 0.0
		_paused = false; _sim_speed = 4.0; _speed_btn.text = "4x"
		_style_secondary_action(_pause_btn, "Pause", "pause")


func set_right_tab_for_capture(idx: int) -> void:
	_set_right_tab(idx)


func prepare_preview_match() -> void:
	start_new_live_match()
	_waiting_for_kickoff = true; _tunnel_walk_progress = 1.0; _kickoff_walk_timer = 0.0; _paused = true
	_style_primary_action(_pause_btn, "Kick off", "play")
	var t_pos := Vector2(MatchSimulationEngine.PITCH_WIDTH * 0.5, MatchSimulationEngine.PITCH_HEIGHT + 8.0)
	for entry in _agent_visuals:
		var nd: CharacterRenderer = entry["node"] as CharacterRenderer
		nd.position = t_pos; nd.modulate = Color(1, 1, 1, 0); nd.visible = false
	for lbl in _agent_name_labels.values():
		(lbl as Label).visible = false
	_carrier_pill.visible = false; _home_corner_hud.visible = false; _away_corner_hud.visible = false
	_pitch_drawer.queue_redraw()


func start_new_live_match() -> void:
	_reward_paid = false; _waiting_for_kickoff = false; _paused = false
	_pause_btn.disabled = false; _style_secondary_action(_pause_btn, "Pause", "pause")
	_summary_btn.visible = false; _replay_btn.visible = false; _stop_goal_replay()
	_var_overlay.visible = false; _trauma = 0.0; _goal_banner_timer = 0.0; _was_goal_celeb = false
	_goal_overlay.visible = false; _half_time_overlay.visible = false; _penalty_overlay.visible = false
	_subs_overlay.visible = false; _ft_overlay.visible = false; _added_time_badge.visible = false
	_commentary_lines.clear(); _commentary_box.text = ""
	for c in _callouts: (c["label"] as Label).queue_free()
	_callouts.clear()

	SquadManager.ensure_valid_lineup()
	var active_slots: Array[Dictionary] = SquadManager.get_active_slots()
	var owned_map: Dictionary = {}
	for c in CollectionManager.get_owned_characters(): owned_map[c.player_id] = c
	var gen := CharacterGenerator.new()

	var home_lineup: Array = []
	var sum_ovr: int = 0
	for i in range(active_slots.size()):
		var pid: String = SquadManager.starting_slot_player_ids[i] if i < SquadManager.starting_slot_player_ids.size() else ""
		var p: CharacterData = (owned_map[pid] as CharacterData) if owned_map.has(pid) else gen.generate_by_id("SUB-HOME-%d" % i, int(active_slots[i]["position"]), CharacterEnums.PlayerRarity.COMMON)
		sum_ovr += p.overall
		home_lineup.append({"player": p, "slot": active_slots[i]})

	var avg_ovr: int = int(roundf(float(sum_ovr) / float(maxi(1, home_lineup.size()))))
	var bot_rarity: int = CharacterEnums.PlayerRarity.EPIC if avg_ovr >= 86 else (CharacterEnums.PlayerRarity.RARE if avg_ovr >= 76 else CharacterEnums.PlayerRarity.COMMON)
	var bot_seed: int = _match_counter; _match_counter += 1
	var bot_name: String = BOT_CLUB_NAMES[bot_seed % BOT_CLUB_NAMES.size()]
	var formations: Array[Dictionary] = MatchFormatConfig.get_formations()
	var bot_form: Dictionary = formations[bot_seed % formations.size()]
	var bot_slots: Array = bot_form["slots"] as Array
	var bot_lineup: Array = []
	for i in range(bot_slots.size()):
		var sl: Dictionary = bot_slots[i] as Dictionary
		bot_lineup.append({"player": gen.generate_by_id("BOT-%d-P%d" % [bot_seed, i], int(sl["position"]), bot_rarity), "slot": sl})

	var bot_tac := TacticsConfig.new()
	bot_tac.formation_id = str(bot_form["id"]); bot_tac.style = bot_seed % 5; bot_tac.pressing = 50; bot_tac.mentality = 50; bot_tac.tempo = 55

	var away_hexes: Array[String] = ["#E1424A", "#2563EB", "#F97316", "#9333EA", "#0EA5E9", "#DC2626", "#D97706", "#4F46E5"]
	var away_pats: Array[String] = ["solid", "stripes", "hoops", "chest_band", "sash", "halves"]
	_away_kit_hex = away_hexes[bot_seed % away_hexes.size()]
	_away_kit_pattern = away_pats[bot_seed % away_pats.size()]
	_away_badge_shape = bot_seed % 6
	_away_badge_emblem = int(bot_seed / 3) % 6
	_away_badge.apply(_away_badge_shape, _away_badge_emblem, _away_kit_hex, "#F8FAFC")
	_home_corner_hud.set_team_accent(Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))))
	_home_name_label.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	_away_name_label.text = bot_name
	_away_corner_hud.set_team_accent(Color.html(_away_kit_hex))

	_engine.start_match("MATCH-%d-%d" % [bot_seed, Time.get_ticks_usec() % 10000], str(ClubIdentity.data.get("ClubName", "Touchline FC")), home_lineup, SquadManager.tactics, bot_name, bot_lineup, bot_tac)

	var bench_p: Array = []
	for sid in SquadManager.sub_player_ids:
		if owned_map.has(sid): bench_p.append(owned_map[sid])
	_engine.set_home_bench(bench_p)

	var away_b: Array = []
	var P := CharacterEnums.PlayerPosition
	var b_pos: Array[int] = [P.ATT, P.MID, P.DEF, P.MID, P.GK]
	for i in range(b_pos.size()):
		away_b.append(gen.generate_by_id("BOT-%d-SUB%d" % [bot_seed, i], b_pos[i], bot_rarity))
	_engine.set_away_bench(away_b)

	_tunnel_walk_progress = 0.0; _kickoff_walk_dur = 1.15; _kickoff_walk_timer = 1.15
	for w in _walking_off: (w["node"] as CharacterRenderer).queue_free()
	_walking_off.clear(); _walking_in.clear()
	_rebuild_player_sprites()
	_refresh_live_control_states()
	_kickoff_btn.text = "Restart"


func _build_kit(src: AppearanceConfig, is_home: bool, is_gk: bool) -> AppearanceConfig:
	return ClubIdentity.apply_home_kit(src, is_gk) if is_home else ClubIdentity.apply_away_kit(src, is_gk, _away_kit_hex, _away_kit_pattern)


func _agent_kit(a: MatchSimulationEngine.MatchAgent) -> AppearanceConfig:
	return _build_kit(a.player.appearance, a.is_home, a.slot_role == CharacterEnums.PlayerPosition.GK)


func _rebuild_player_sprites() -> void:
	for c in _players_layer.get_children(): c.queue_free()
	for lbl in _agent_name_labels.values(): (lbl as Label).queue_free()
	_agent_name_labels.clear(); _agent_visuals.clear()
	for a in _engine.agents:
		var rend := _renderer_scene.instantiate() as CharacterRenderer
		rend.scale_mode = CharacterEnums.CharacterScaleMode.PITCH24
		rend.scale = Vector2(1.45, 1.45); rend.position = a.position; rend.enable_idle_animation = true
		_players_layer.add_child(rend)
		rend.apply_appearance(_agent_kit(a))
		_agent_visuals.append({"agent": a, "node": rend})

		var nl := Label.new(); nl.text = _surname(a.player.display_name)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nl.size = Vector2(90, 18); nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 13)
		nl.add_theme_color_override("font_color", Color(0.88, 0.99, 0.92, 0.92) if a.is_home else Color(1.0, 0.88, 0.89, 0.90))
		nl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.90))
		nl.add_theme_constant_override("outline_size", 3)
		_pitch_overlay_layer.add_child(nl)
		_agent_name_labels[a] = nl


func _on_match_sound_triggered(kind: int) -> void:
	if not is_visible_in_tree() or _paused: return
	var K := MatchSimulationEngine.MatchSoundKind
	match kind:
		K.PASS: AudioManager.play_pass()
		K.LONG_KICK: AudioManager.play_long_kick()
		K.SHOT: AudioManager.play_shot()
		K.TACKLE: AudioManager.play_tackle()
		K.SAVE: AudioManager.play_save(false)
		K.PARRY: AudioManager.play_save(true)
		K.POST_CLANG: AudioManager.play_post_clang()
		K.WIDE_MISS: AudioManager.play_crowd_ooh()
		K.WHISTLE: AudioManager.play_whistle()


func _start_goal_replay() -> void:
	if _engine.last_goal_replay_frames.size() < 6: return
	_is_playing_replay = true; _replay_cursor = 0.0; _goal_overlay.visible = false; _replay_banner.visible = true
	AudioManager.set_match_crowd_ambience(true, 0.72)


func _stop_goal_replay() -> void:
	if not _is_playing_replay: return
	_is_playing_replay = false; _replay_banner.visible = false; _pitch_drawer.has_replay_ball = false
	for e in _agent_visuals:
		var a: MatchSimulationEngine.MatchAgent = e["agent"] as MatchSimulationEngine.MatchAgent
		var nd: CharacterRenderer = e["node"] as CharacterRenderer
		nd.position = a.position; nd.z_index = 10 + int(a.position.y * 0.1)
	_pitch_drawer.queue_redraw()


func _on_var_check_started(reason: int, _for_home: bool, subject_name: String) -> void:
	for c in _callouts: (c["label"] as Label).queue_free()
	_callouts.clear()
	_var_overlay.open(reason, subject_name)
	AudioManager.set_match_crowd_ambience(true, 0.90)


func _on_var_check_resolved(_reason: int, _for_home: bool, outcome: String, overturned: bool) -> void:
	_var_overlay.show_outcome(outcome, overturned)
	if overturned: AudioManager.play_crowd_ooh()
	else: AudioManager.play_crowd_roar()


func _on_goal_scored(home_scored: bool, scorer: MatchSimulationEngine.MatchAgent, assister: MatchSimulationEngine.MatchAgent) -> void:
	_replay_btn.visible = _engine.last_goal_replay_frames.size() >= 6
	_trauma = 0.78; AudioManager.play_goal()
	if home_scored:
		CollectionManager.record_goal(scorer.player.player_id, assister.player.player_id if assister != null else "")
	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var sw: bool = (_engine.stats.home_goals > _engine.stats.away_goals) if scorer.is_home else (_engine.stats.away_goals > _engine.stats.home_goals)
	_goal_overlay.show_goal(home_scored, scorer, assister, _agent_kit(scorer), _engine.formatted_clock, _engine.stats.home_goals, _engine.stats.away_goals, scorer.compute_rating(sw, is_draw))
	_goal_banner_timer = 1.85


func _on_save_made(home_gk: bool, gk: MatchSimulationEngine.MatchAgent) -> void:
	if home_gk: CollectionManager.record_save(gk.player.player_id)


func _on_pitch_callout(pos: Vector2, text: String, col: Color) -> void:
	var sp: Vector2 = pos * _world_root.scale
	var hs: Vector2 = _pitch_overlay_layer.size
	var cx: float = clampf(sp.x - 60.0, 8.0, maxf(8.0, hs.x - 128.0))
	var max_y: float = maxf(12.0, hs.y - 90.0)
	var cy: float = clampf(sp.y, 12.0, max_y)
	for _attempt in range(4):
		var hit: bool = false
		for ex in _callouts:
			var el: Label = ex["label"] as Label
			if absf(el.position.x - cx) < 98.0 and absf(el.position.y - cy) < 28.0: hit = true; break
		if not hit: break
		cy = clampf(cy - 28.0, 12.0, max_y)
	var lbl := Label.new(); lbl.text = text; lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(120, 24); lbl.position = Vector2(cx, cy); lbl.z_index = 30; lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_display_font(lbl, 21); lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92)); lbl.add_theme_constant_override("outline_size", 4)
	_pitch_overlay_layer.add_child(lbl); _callouts.append({"label": lbl, "life": 0.95, "max": 0.95})


func _on_player_substituted_visual(agent: MatchSimulationEngine.MatchAgent, prev_player: CharacterData) -> void:
	var dugout := Vector2(290.0 if agent.is_home else MatchSimulationEngine.PITCH_WIDTH - 290.0, MatchSimulationEngine.PITCH_HEIGHT + 6.0)
	var out_r := _renderer_scene.instantiate() as CharacterRenderer
	out_r.scale_mode = CharacterEnums.CharacterScaleMode.PITCH24; out_r.scale = Vector2(1.45, 1.45); out_r.position = agent.position; out_r.enable_idle_animation = false
	_players_layer.add_child(out_r); out_r.apply_appearance(_build_kit(prev_player.appearance, agent.is_home, agent.slot_role == CharacterEnums.PlayerPosition.GK))
	_walking_off.append({"node": out_r, "from": agent.position, "to": dugout, "timer": 0.0, "dur": 1.25})
	_walking_in[agent] = {"from": dugout, "timer": 0.0, "dur": 1.10}
	AudioManager.play_whistle()


func _on_player_substituted(agent: MatchSimulationEngine.MatchAgent) -> void:
	for e in _agent_visuals:
		if e["agent"] == agent:
			(e["node"] as CharacterRenderer).apply_appearance(_agent_kit(agent)); break
	if _agent_name_labels.has(agent):
		(_agent_name_labels[agent] as Label).text = _surname(agent.player.display_name)


func _on_half_time_started() -> void:
	AudioManager.play_whistle()
	var s := _engine.stats
	_ht_score_label.text = "%s  %d – %d  %s" % [_engine.home_club_name, s.home_goals, s.away_goals, _engine.away_club_name]
	_ht_stats_label.text = "Poss %d%%–%d%%  ·  Shots %d–%d  ·  Saves %d–%d  ·  Fouls %d–%d" % [s.get_home_possession_pct(), 100 - s.get_home_possession_pct(), s.home_shots, s.away_shots, s.home_saves, s.away_saves, s.home_fouls, s.away_fouls]
	for i in range(3): _style_emerald_pill(_team_talk_btns[i], i == 1)
	_ht_timer_fill.anchor_right = 1.0; _half_time_overlay.visible = true


func _on_second_half_started() -> void:
	_half_time_overlay.visible = false; _tunnel_walk_progress = 0.0; _kickoff_walk_dur = 1.25; _kickoff_walk_timer = 1.25


func _on_penalty_duel_started(att_home: bool, shooter: MatchSimulationEngine.MatchAgent, gk: MatchSimulationEngine.MatchAgent) -> void:
	AudioManager.play_whistle()
	var gk_kit: AppearanceConfig = _build_kit(gk.player.appearance, gk.is_home, true) if gk != null else AppearanceConfig.new()
	_penalty_overlay.open(att_home, shooter, gk, gk_kit)


func _on_penalty_resolved(_att_home: bool, aim: int, dive: int, outcome: String) -> void:
	_penalty_overlay.play_result_and_hide(aim, dive, outcome)


func _on_added_time_announced(extra: int) -> void:
	AudioManager.play_whistle(); _added_time_badge.text = "+%d'" % extra; _added_time_badge.visible = true


func _on_commentary(line: String) -> void:
	_commentary_lines.append(line)
	if _commentary_lines.size() > 45: _commentary_lines.pop_front()
	_commentary_box.text = "\n".join(_commentary_lines)


func _on_match_finished() -> void:
	if _reward_paid: return
	_reward_paid = true
	AudioManager.play_whistle(); AudioManager.play_crowd_roar(); AudioManager.set_match_crowd_ambience(false)
	var reward: int = 250 if _engine.stats.home_goals > _engine.stats.away_goals else (120 if _engine.stats.home_goals == _engine.stats.away_goals else 60)
	_last_reward = reward; _summary_btn.visible = true; _pause_btn.disabled = true
	CollectionManager.begin_batch()
	var home_ids: Array = []
	for a in _engine.agents:
		if a.is_home:
			home_ids.append(a.player.player_id)
			if a.yellow_cards > 0: CollectionManager.record_yellow_card(a.player.player_id)
	CollectionManager.record_match_appearance(home_ids)
	CollectionManager.add_coins(reward)
	CollectionManager.end_batch()
	_on_commentary("Match reward: +%d coins added to club budget" % reward)
	_kickoff_btn.text = "Play next match"
	_ft_overlay.open(_engine, reward, _agent_kit)


func _update_hud() -> void:
	_clock_label.text = _engine.formatted_clock
	_added_time_badge.visible = _engine.in_added_time and _engine.active_added_minutes > 0
	var sc: String = "%d – %d" % [_engine.stats.home_goals, _engine.stats.away_goals]
	if _score_num_label.text != sc: _score_num_label.text = sc

	if _engine.phase == MatchCommand.MatchPhase.HALF_TIME:
		_ht_timer_fill.anchor_right = clampf(_engine.half_time_remaining / MatchSimulationEngine.HALF_TIME_INTERVAL_SECONDS, 0.0, 1.0)
		_ht_timer_label.text = "2nd half starts in %ds  (+8%% stamina recovery)" % ceili(_engine.half_time_remaining)
	if _engine.phase == MatchCommand.MatchPhase.PENALTY_DUEL and _penalty_overlay.visible:
		_penalty_overlay.update_timer(_engine.penalty_timer, MatchSimulationEngine.PENALTY_DECISION_SECONDS)
	if _engine.phase == MatchCommand.MatchPhase.VAR_CHECK and _var_overlay.visible:
		_var_overlay.update_progress(_engine.var_timer, MatchSimulationEngine.VAR_DURATION_SECONDS)

	if _right_tab == 1 or _right_tab == 2:
		_right_tab_accum += get_process_delta_time()
		if _right_tab_accum >= 0.35:
			_right_tab_accum = 0.0
			if _right_tab == 1: _refresh_live_ratings_pane()
			else: _refresh_live_lineups_pane()

	var subs_left: int = MatchSimulationEngine.MAX_SUBS_PER_MATCH - _engine.home_subs_used
	_subs_btn.text = "Subs & tactics (%d)" % subs_left
	_subs_btn.disabled = _engine.phase == MatchCommand.MatchPhase.FULL_TIME
	_pause_btn.disabled = _engine.phase == MatchCommand.MatchPhase.FULL_TIME

	var h_stam_sum: int = 0; var a_stam_sum: int = 0
	for a in _engine.agents:
		if a.is_home: h_stam_sum += int(a.stamina)
		else: a_stam_sum += int(a.stamina)
	var hp: int = _engine.stats.get_home_possession_pct()
	_ref_badge.text = "Ref %d/5" % _engine.referee_strictness
	_set_piece_strip.text = "Corners %d–%d · FK %d–%d · Throws %d–%d · Off %d–%d · VAR %d" % [
		_engine.stats.home_corners, _engine.stats.away_corners, _engine.stats.home_free_kicks, _engine.stats.away_free_kicks,
		_engine.stats.home_throw_ins, _engine.stats.away_throw_ins, _engine.stats.home_offsides, _engine.stats.away_offsides, _engine.stats.var_checks
	]
	_update_stat_bar(_poss_row, hp, 100 - hp, "%")
	_update_stat_bar(_pass_row, _engine.stats.home_passes, _engine.stats.away_passes)
	_update_stat_bar(_shot_row, _engine.stats.home_shots, _engine.stats.away_shots)
	_update_stat_bar(_save_row, _engine.stats.home_saves, _engine.stats.away_saves)
	_update_stat_bar(_tackle_row, _engine.stats.home_tackles, _engine.stats.away_tackles)
	_update_stat_bar(_intercept_row, _engine.stats.home_interceptions, _engine.stats.away_interceptions)
	_update_stat_bar(_foul_row, _engine.stats.home_fouls, _engine.stats.away_fouls)
	_update_stat_bar(_stamina_row, int(h_stam_sum / 7), int(a_stam_sum / 7), "%")


func _set_right_tab(idx: int) -> void:
	_right_tab = idx
	_stats_pane.visible = idx == 0; _ratings_pane.visible = idx == 1; _lineups_pane.visible = idx == 2
	_style_neutral_active_tab(_r_tab_stats_btn, idx == 0)
	_style_neutral_active_tab(_r_tab_ratings_btn, idx == 1)
	_style_neutral_active_tab(_r_tab_lineups_btn, idx == 2)
	if idx == 1:
		_cached_ratings_side = -1; _refresh_live_ratings_pane()
	elif idx == 2:
		_refresh_live_lineups_pane()


func _refresh_live_ratings_pane() -> void:
	if _engine.agents.is_empty(): return
	_rat_home_btn.text = _engine.home_club_name.split(" ")[0]
	_rat_away_btn.text = _engine.away_club_name.split(" ")[0]
	_style_neutral_active_tab(_rat_home_btn, _ratings_show_home)
	_style_neutral_active_tab(_rat_away_btn, not _ratings_show_home)

	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var home_win: bool = _engine.stats.home_goals > _engine.stats.away_goals
	var team_win: bool = home_win if _ratings_show_home else (not home_win and not is_draw)
	var accent: Color = Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))) if _ratings_show_home else Color.html(_away_kit_hex)

	var list: Array[MatchSimulationEngine.MatchAgent] = []
	for a in _engine.agents:
		if a.is_home == _ratings_show_home: list.append(a)
	list.sort_custom(func(x: MatchSimulationEngine.MatchAgent, y: MatchSimulationEngine.MatchAgent) -> bool: return x.compute_rating(team_win, is_draw) > y.compute_rating(team_win, is_draw))

	var side_key: int = 1 if _ratings_show_home else 0
	var need_rebuild: bool = _cached_ratings_side != side_key or _live_ratings_list.get_child_count() != list.size()
	if not need_rebuild:
		for a in list:
			if not _rating_row_cache.has(a.player.player_id): need_rebuild = true; break

	if need_rebuild:
		_cached_ratings_side = side_key; _rating_row_cache.clear()
		for n in _live_ratings_list.get_children(): n.queue_free()
		for a in list:
			var num: int = SquadManager.get_jersey_number(a.player) if a.is_home else ((a.index % 7) + 1)
			var card := PanelContainer.new(); card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 10, 7, 6, UiTheme.HAIRLINE, 1))
			var cap_a: MatchSimulationEngine.MatchAgent = a
			card.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					_detail_modal.open_for_match_scout(cap_a.player, SquadManager.get_jersey_number(cap_a.player) if cap_a.is_home else ((cap_a.index % 7) + 1), cap_a.is_home)
			)
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); card.add_child(row)
			var pf := PanelContainer.new(); pf.custom_minimum_size = Vector2(40, 42)
			pf.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 7, 1, 1, accent, 1))
			var vpc := SubViewportContainer.new(); vpc.custom_minimum_size = Vector2(36, 38); vpc.stretch = false; vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var vp := SubViewport.new(); vp.size = Vector2i(36, 38); vp.transparent_bg = true
			vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST; vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
			var rend := _renderer_scene.instantiate() as CharacterRenderer; rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
			rend.position = Vector2(18, 49); rend.scale = Vector2(1.05, 1.05); rend.enable_idle_animation = false
			vp.add_child(rend); rend.apply_appearance(_agent_kit(a)); vpc.add_child(vp); pf.add_child(vpc); row.add_child(pf)

			var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.size_flags_vertical = Control.SIZE_SHRINK_CENTER; info.add_theme_constant_override("separation", 3); row.add_child(info)
			var tl := HBoxContainer.new(); tl.add_theme_constant_override("separation", 5); info.add_child(tl)
			var pos_t := Label.new(); pos_t.text = a.slot_label; pos_t.custom_minimum_size = Vector2(22, 0); pos_t.add_theme_font_size_override("font_size", 11); pos_t.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); tl.add_child(pos_t)
			var ri: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(a.role_style)
			var rp := PanelContainer.new(); rp.size_flags_vertical = Control.SIZE_SHRINK_CENTER; rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rp.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_RAISED, 4, 4, 0, UiTheme.HAIRLINE, 1))
			var rl := Label.new(); rl.text = ri.short_code; rl.mouse_filter = Control.MOUSE_FILTER_IGNORE; rl.add_theme_font_size_override("font_size", 11); rl.add_theme_color_override("font_color", Color.html(ri.accent_hex)); rp.add_child(rl); tl.add_child(rp)
			var nm := Label.new(); nm.text = "#%d %s" % [num, _surname(a.player.display_name)]; nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.clip_text = true
			nm.add_theme_font_size_override("font_size", 14); nm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); tl.add_child(nm)
			var fl := UiTheme.make_flag_icon(a.player.nationality_code); fl.custom_minimum_size = Vector2(15, 10); tl.add_child(fl)

			var bl := HBoxContainer.new(); bl.add_theme_constant_override("separation", 5); info.add_child(bl)
			var st := ColorRect.new(); st.color = Color(1, 1, 1, 0.12); st.custom_minimum_size = Vector2(56, 5); st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var sf := ColorRect.new(); sf.color = UiTheme.POSITIVE; sf.anchor_right = 1.0; sf.anchor_bottom = 1.0; st.add_child(sf); bl.add_child(st)
			var pills := HBoxContainer.new(); pills.add_theme_constant_override("separation", 3); bl.add_child(pills)
			var r_pill := PanelContainer.new(); r_pill.custom_minimum_size = Vector2(40, 30); r_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var r_lbl := Label.new(); r_lbl.text = "6.2"; r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; r_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UiTheme.apply_display_font(r_lbl, 18); r_pill.add_child(r_lbl); row.add_child(r_pill)

			_rating_row_cache[a.player.player_id] = {"card": card, "stam": sf, "pills": pills, "r_lbl": r_lbl, "r_pill": r_pill}
			_live_ratings_list.add_child(card)

	for i in range(list.size()):
		var a := list[i]
		if not _rating_row_cache.has(a.player.player_id): continue
		var ui: Dictionary = _rating_row_cache[a.player.player_id] as Dictionary
		var card: PanelContainer = ui["card"] as PanelContainer
		_live_ratings_list.move_child(card, i)
		var r: float = a.compute_rating(team_win, is_draw)
		var r_col: Color = Color.html("#F2B738") if r >= 8.0 else (Color.html("#4ADE80") if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else Color.html("#FB7185")))
		var r_bg: Color = Color(0.28, 0.21, 0.06, 0.95) if r >= 8.0 else (Color(0.08, 0.28, 0.16, 0.95) if r >= 7.0 else (UiTheme.BG_RAISED if r >= 6.0 else Color(0.32, 0.10, 0.12, 0.95)))
		var r_lbl: Label = ui["r_lbl"] as Label; r_lbl.text = "%.1f" % r; r_lbl.add_theme_color_override("font_color", r_col)
		(ui["r_pill"] as PanelContainer).add_theme_stylebox_override("panel", UiTheme.make_panel(r_bg, 7, 4, 2, r_col * Color(1, 1, 1, 0.45), 1))
		var sf2: ColorRect = ui["stam"] as ColorRect; sf2.anchor_right = clampf(a.stamina / 100.0, 0.04, 1.0)
		sf2.color = UiTheme.POSITIVE if a.stamina >= 70.0 else (UiTheme.WARNING if a.stamina >= 45.0 else UiTheme.NEGATIVE)
		var pills_box: HBoxContainer = ui["pills"] as HBoxContainer
		for p in pills_box.get_children(): p.queue_free()
		if a.match_goals > 0: pills_box.add_child(_make_sidebar_pill("matchday", str(a.match_goals), Color(0.08, 0.30, 0.16, 1.0), Color.html("#4ADE80")))
		if a.match_assists > 0: pills_box.add_child(_make_sidebar_pill("pass", str(a.match_assists), Color(0.06, 0.24, 0.30, 1.0), Color.html("#67E8F9")))
		if a.slot_role == CharacterEnums.PlayerPosition.GK and a.match_saves > 0: pills_box.add_child(_make_sidebar_pill("save", str(a.match_saves), Color(0.28, 0.21, 0.06, 1.0), Color.html("#F2B738")))
		elif a.match_tackles > 0: pills_box.add_child(_make_sidebar_pill("tackling", str(a.match_tackles), UiTheme.BG_RAISED, UiTheme.TEXT_SECONDARY))
		if a.sent_off: pills_box.add_child(_make_card_dot(Color.html("#EF4444")))
		elif a.yellow_cards > 0: pills_box.add_child(_make_card_dot(Color.html("#FACC15")))
		card.modulate = Color(1, 1, 1, 0.55) if a.sent_off else Color.WHITE


func _refresh_live_lineups_pane() -> void:
	if _engine.agents.is_empty(): return
	_lin_home_btn.text = _engine.home_club_name.split(" ")[0]
	_lin_away_btn.text = _engine.away_club_name.split(" ")[0]
	_style_neutral_active_tab(_lin_home_btn, _lineups_show_home)
	_style_neutral_active_tab(_lin_away_btn, not _lineups_show_home)
	for n in _live_lineups_box.get_children(): n.queue_free()

	var is_home: bool = _lineups_show_home
	var tac: TacticsConfig = _engine.home_tactics if is_home else _engine.away_tactics
	var club_name: String = _engine.home_club_name if is_home else _engine.away_club_name
	var accent: Color = Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))) if is_home else Color.html(_away_kit_hex)

	var h_agents: Array[MatchSimulationEngine.MatchAgent] = []; var a_agents: Array[MatchSimulationEngine.MatchAgent] = []
	var h_ovr_sum: float = 0.0; var a_ovr_sum: float = 0.0
	for a in _engine.agents:
		if a.is_home: h_agents.append(a); h_ovr_sum += float(a.player.overall) * a.role_fit
		else: a_agents.append(a); a_ovr_sum += float(a.player.overall) * a.role_fit
	var ags: Array[MatchSimulationEngine.MatchAgent] = h_agents if is_home else a_agents
	var home_ovr: int = int(roundf(h_ovr_sum / float(maxi(1, h_agents.size()))))
	var away_ovr: int = int(roundf(a_ovr_sum / float(maxi(1, a_agents.size()))))
	var form_def: Dictionary = MatchFormatConfig.get_formation_or_default(tac.formation_id)
	var shape_name: String = ("%s (Custom)" % str(form_def["name"])) if (is_home and SquadManager.has_custom_shape) else str(form_def["name"])

	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var home_won: bool = _engine.stats.home_goals > _engine.stats.away_goals
	var team_win: bool = home_won if is_home else (not home_won and not is_draw)
	var avg_r: float = 0.0; var avg_st: float = 0.0
	for a in ags:
		avg_r += a.compute_rating(team_win, is_draw); avg_st += a.stamina
	if not ags.is_empty():
		avg_r /= float(ags.size()); avg_st /= float(ags.size())
	var subs_left: int = MatchSimulationEngine.MAX_SUBS_PER_MATCH - (_engine.home_subs_used if is_home else _engine.away_subs_used)

	var hdr_card := PanelContainer.new()
	hdr_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 10, 10, 8, accent * Color(1, 1, 1, 0.45), 1))
	var hv := VBoxContainer.new(); hv.add_theme_constant_override("separation", 6); hdr_card.add_child(hv)
	var hr := HBoxContainer.new(); hr.add_theme_constant_override("separation", 8); hv.add_child(hr)
	var badge := ClubBadgeControl.new(); badge.custom_minimum_size = Vector2(34, 34); badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_home: badge.apply_from_club(ClubIdentity.data)
	else: badge.apply(_away_badge_shape, _away_badge_emblem, _away_kit_hex, "#F8FAFC")
	hr.add_child(badge)
	var htv := VBoxContainer.new(); htv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; htv.add_theme_constant_override("separation", 0); hr.add_child(htv)
	var cn := Label.new(); cn.text = club_name; cn.clip_text = true; UiTheme.apply_display_font(cn, 20); cn.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); htv.add_child(cn)
	var fn := Label.new(); fn.text = shape_name; fn.clip_text = true; fn.add_theme_font_size_override("font_size", 12); fn.add_theme_color_override("font_color", accent.lightened(0.20)); htv.add_child(fn)
	var op := PanelContainer.new(); op.size_flags_vertical = Control.SIZE_SHRINK_CENTER; op.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 7, 8, 3, accent * Color(1, 1, 1, 0.7), 1))
	var ol := Label.new(); ol.text = "OVR %d" % (home_ovr if is_home else away_ovr); UiTheme.apply_display_font(ol, 16); ol.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); op.add_child(ol); hr.add_child(op)

	var obr := HBoxContainer.new(); obr.custom_minimum_size = Vector2(0, 4); obr.add_theme_constant_override("separation", 2)
	var osum: float = maxf(1.0, float(home_ovr + away_ovr))
	var hb := ColorRect.new(); hb.color = UiTheme.ACCENT if is_home else UiTheme.TEXT_MUTED * Color(1, 1, 1, 0.45); hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.size_flags_stretch_ratio = float(home_ovr) / osum; obr.add_child(hb)
	var ab := ColorRect.new(); ab.color = Color.html("#C4555A") if not is_home else UiTheme.TEXT_MUTED * Color(1, 1, 1, 0.45); ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ab.size_flags_stretch_ratio = float(away_ovr) / osum; obr.add_child(ab)
	hv.add_child(obr)

	var mr := HBoxContainer.new(); mr.add_theme_constant_override("separation", 6); hv.add_child(mr)
	mr.add_child(_make_lineup_mini_stat("Rating", "%.1f" % avg_r, UiTheme.POSITIVE if avg_r >= 7.0 else UiTheme.TEXT_PRIMARY))
	mr.add_child(_make_lineup_mini_stat("Stamina", "%d%%" % int(roundf(avg_st)), UiTheme.POSITIVE if avg_st >= 70.0 else (UiTheme.WARNING if avg_st >= 45.0 else UiTheme.NEGATIVE)))
	mr.add_child(_make_lineup_mini_stat("Subs left", "%d/%d" % [subs_left, MatchSimulationEngine.MAX_SUBS_PER_MATCH], UiTheme.TEXT_PRIMARY))
	_live_lineups_box.add_child(hdr_card)

	var pw: float = 296.0; var ph: float = 248.0
	var p_wrap := PanelContainer.new(); p_wrap.custom_minimum_size = Vector2(pw + 4.0, ph + 4.0); p_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p_wrap.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.TURF_BG, 10, 2, 2, UiTheme.TURF_LINE, 1))
	var pc := MiniFormationPitch.new(); pc.custom_minimum_size = Vector2(pw, ph); p_wrap.add_child(pc); _live_lineups_box.add_child(p_wrap)

	var slots: Array = SquadManager.get_active_slots() if is_home else (MatchFormatConfig.get_formation_or_default(tac.formation_id)["slots"] as Array)
	var centers: Array[Vector2] = []; centers.resize(ags.size())
	var P := CharacterEnums.PlayerPosition
	for band in [[P.GK, 0.875], [P.DEF, 0.635], [P.MID, 0.395], [P.ATT, 0.155]]:
		var row_idx: Array[int] = []
		for i in range(ags.size()):
			if ags[i].slot_role == int(band[0]): row_idx.append(i)
		if row_idx.is_empty(): continue
		row_idx.sort_custom(func(ai: int, bi: int) -> bool:
			var ax: float = (slots[ai]["normalized_pos"] as Vector2).x if ai < slots.size() else 0.5
			var bx: float = (slots[bi]["normalized_pos"] as Vector2).x if bi < slots.size() else 0.5
			return ax < bx
		)
		var ry: float = float(band[1]) * ph
		for k in range(row_idx.size()):
			var xf: float = 0.5 if row_idx.size() == 1 else ((0.31 if k == 0 else 0.69) if row_idx.size() == 2 else lerpf(0.18, 0.82, float(k) / float(row_idx.size() - 1)))
			centers[row_idx[k]] = Vector2(xf * pw, ry)

	for i in range(ags.size()):
		var a := ags[i]
		var cp: Vector2 = centers[i]
		var num: int = SquadManager.get_jersey_number(a.player) if is_home else ((a.index % 7) + 1)
		var r: float = a.compute_rating(team_win, is_draw)
		var holder := Control.new(); holder.position = Vector2(cp.x - 38.0, cp.y - 29.0); holder.custom_minimum_size = Vector2(76, 58); holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var p_chip := PanelContainer.new(); p_chip.position = Vector2(21, 3); p_chip.custom_minimum_size = Vector2(34, 34); p_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cap_la: MatchSimulationEngine.MatchAgent = a
		p_chip.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_detail_modal.open_for_match_scout(cap_la.player, SquadManager.get_jersey_number(cap_la.player) if cap_la.is_home else ((cap_la.index % 7) + 1), cap_la.is_home)
		)
		p_chip.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.07, 0.06, 0.90), 7, 1, 1, UiTheme.NEGATIVE if a.sent_off else accent, 1))
		var vpc := SubViewportContainer.new(); vpc.custom_minimum_size = Vector2(30, 30); vpc.stretch = false; vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new(); vp.size = Vector2i(30, 30); vp.transparent_bg = true; vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST; vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		var rend := _renderer_scene.instantiate() as CharacterRenderer; rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48; rend.position = Vector2(15, 42); rend.scale = Vector2(0.90, 0.90); rend.enable_idle_animation = false
		vp.add_child(rend); rend.apply_appearance(_agent_kit(a)); vpc.add_child(vp); p_chip.add_child(vpc); holder.add_child(p_chip)

		var r_col: Color = Color.html("#F2B738") if r >= 8.0 else (Color.html("#4ADE80") if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else Color.html("#FB7185")))
		var rb := PanelContainer.new(); rb.position = Vector2(44, 0); rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rb.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.06, 0.055, 0.95), 4, 3, 0, r_col * Color(1, 1, 1, 0.65), 1))
		var rbl := Label.new(); rbl.text = "%.1f" % r; rbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; rbl.add_theme_font_size_override("font_size", 10); rbl.add_theme_color_override("font_color", r_col); rb.add_child(rbl); holder.add_child(rb)

		if a.sent_off or a.yellow_cards > 0:
			var cd := _make_card_dot(Color.html("#EF4444") if a.sent_off else Color.html("#FACC15")); cd.position = Vector2(15, 1); holder.add_child(cd)
		elif a.match_goals > 0:
			var gd := PanelContainer.new(); gd.position = Vector2(14, 0); gd.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gd.add_theme_stylebox_override("panel", UiTheme.make_panel(Color.html("#14532D"), 5, 3, 0, Color.html("#4ADE80"), 1))
			var gl := Label.new(); gl.text = "%dG" % a.match_goals; gl.mouse_filter = Control.MOUSE_FILTER_IGNORE; gl.add_theme_font_size_override("font_size", 9); gl.add_theme_color_override("font_color", Color.html("#86EFAC")); gd.add_child(gl); holder.add_child(gd)

		var st := ColorRect.new(); st.position = Vector2(22, 37); st.size = Vector2(32, 3); st.color = Color(0, 0, 0, 0.72); st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sf := ColorRect.new(); sf.anchor_right = clampf(a.stamina / 100.0, 0.05, 1.0); sf.anchor_bottom = 1.0; sf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sf.color = UiTheme.POSITIVE if a.stamina >= 70.0 else (UiTheme.WARNING if a.stamina >= 45.0 else UiTheme.NEGATIVE); st.add_child(sf); holder.add_child(st)

		var tag := PanelContainer.new(); tag.position = Vector2(0, 41); tag.custom_minimum_size = Vector2(76, 15); tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.03, 0.04, 0.04, 0.92), 4, 3, 0))
		var tl := Label.new(); tl.text = "#%d %s" % [num, _surname(a.player.display_name)]; tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tl.clip_text = true; tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.add_theme_font_size_override("font_size", 10); tl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); tag.add_child(tl); holder.add_child(tag)
		pc.add_child(holder)

	var tac_head := Label.new(); tac_head.text = "Tactical setup"; tac_head.add_theme_font_size_override("font_size", 14); tac_head.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); _live_lineups_box.add_child(tac_head)
	var tg := GridContainer.new(); tg.columns = 2; tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tg.add_theme_constant_override("h_separation", 6); tg.add_theme_constant_override("v_separation", 6); _live_lineups_box.add_child(tg)
	tg.add_child(_make_tac_chip("style", "Style", TacticsConfig.style_label(tac.style), accent))
	tg.add_child(_make_tac_chip("tackling", "Tackling", TacticsConfig.tackling_label(tac.tackling), accent))
	tg.add_child(_make_tac_chip("marking", "Marking", "Man" if tac.marking == TacticsConfig.MarkingStyle.MAN_MARKING else "Zonal", accent))
	tg.add_child(_make_tac_meter("mentality", "Mentality", tac.mentality, accent))
	tg.add_child(_make_tac_meter("pressing", "Pressing", tac.pressing, accent))
	tg.add_child(_make_tac_meter("tempo", "Tempo", tac.tempo, accent))

	var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 6); _live_lineups_box.add_child(lr)
	lr.add_child(_make_line_pill("attack", "ATT", tac.attack_line))
	lr.add_child(_make_line_pill("midfield", "MID", tac.midfield_line))
	lr.add_child(_make_line_pill("defense", "DEF", tac.defense_line))

	var bench: Array[CharacterData] = _engine.home_bench if is_home else _engine.away_bench
	var bh_lbl := Label.new(); bh_lbl.text = "Bench (%d available)" % bench.size(); bh_lbl.add_theme_font_size_override("font_size", 14); bh_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); _live_lineups_box.add_child(bh_lbl)
	if bench.is_empty():
		var none := Label.new(); none.text = "No unused substitutes remaining"; none.add_theme_font_size_override("font_size", 12); none.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); _live_lineups_box.add_child(none)
	else:
		var bg := GridContainer.new(); bg.columns = 2; bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bg.add_theme_constant_override("h_separation", 6); bg.add_theme_constant_override("v_separation", 4); _live_lineups_box.add_child(bg)
		for bi in range(bench.size()):
			var bp: CharacterData = bench[bi]
			var b_num: int = SquadManager.get_jersey_number(bp) if is_home else (12 + bi)
			var br_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(bp.role_style)
			var bc := PanelContainer.new(); bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			bc.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 7, 7, 4, UiTheme.HAIRLINE, 1))
			bc.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					_detail_modal.open_for_match_scout(bp, b_num, is_home)
			)
			var bh := HBoxContainer.new(); bh.add_theme_constant_override("separation", 5); bc.add_child(bh)
			var bpos := Label.new(); bpos.text = CharacterEnums.position_to_str(bp.position); bpos.add_theme_font_size_override("font_size", 11); bpos.add_theme_color_override("font_color", Color.html(br_info.accent_hex)); bh.add_child(bpos)
			var bnm := Label.new(); bnm.text = "#%d %s" % [b_num, _surname(bp.display_name)]; bnm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bnm.clip_text = true; bnm.add_theme_font_size_override("font_size", 12); bnm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); bh.add_child(bnm)
			var bovr := Label.new(); bovr.text = str(bp.overall); bovr.add_theme_font_size_override("font_size", 12); bovr.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); bh.add_child(bovr)
			bg.add_child(bc)


static func _make_sidebar_pill(icon_name: String, txt: String, bg: Color, fg: Color) -> PanelContainer:
	var p := PanelContainer.new(); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 5, 4, 1))
	var h := HBoxContainer.new(); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_theme_constant_override("separation", 3); p.add_child(h)
	h.add_child(_make_small_icon(icon_name, fg, 11))
	var l := Label.new(); l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.add_theme_font_size_override("font_size", 11); l.add_theme_color_override("font_color", fg); h.add_child(l)
	return p


static func _make_card_dot(col: Color) -> PanelContainer:
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(8, 11); p.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiTheme.make_panel(col, 2, 0, 0, Color(0, 0, 0, 0.7), 1)); return p


static func _make_lineup_mini_stat(lbl_txt: String, val_txt: String, val_col: Color) -> PanelContainer:
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 6, 6, 3))
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 4); box.add_child(h)
	var l := Label.new(); l.text = lbl_txt; l.add_theme_font_size_override("font_size", 11); l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); h.add_child(l)
	var v := Label.new(); v.text = val_txt; v.add_theme_font_size_override("font_size", 12); v.add_theme_color_override("font_color", val_col); h.add_child(v)
	return box


static func _make_tac_meter(icon_name: String, lbl_txt: String, val: int, accent: Color) -> PanelContainer:
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 8, 8, 5, UiTheme.HAIRLINE, 1))
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 3); box.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 5); v.add_child(h)
	h.add_child(_make_small_icon(icon_name, accent.lightened(0.18), 13))
	var l1 := Label.new(); l1.text = lbl_txt; l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l1.add_theme_font_size_override("font_size", 11); l1.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); h.add_child(l1)
	var l2 := Label.new(); l2.text = str(val); l2.add_theme_font_size_override("font_size", 12); l2.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); h.add_child(l2)
	var tr := ColorRect.new(); tr.color = Color(1, 1, 1, 0.10); tr.custom_minimum_size = Vector2(0, 3)
	var fl := ColorRect.new(); fl.anchor_right = clampf(float(val) / 100.0, 0.04, 1.0); fl.anchor_bottom = 1.0; fl.color = accent; tr.add_child(fl); v.add_child(tr)
	return box


static func _make_line_pill(icon_name: String, tag: String, instr: int) -> PanelContainer:
	var col: Color = Color.html("#4ADE80") if instr == TacticsConfig.LineInstruction.PUSH_FORWARD else (Color.html("#60A5FA") if instr == TacticsConfig.LineInstruction.DROP_DEEP else UiTheme.TEXT_SECONDARY)
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 7, 6, 4, UiTheme.HAIRLINE, 1))
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 4); box.add_child(h)
	h.add_child(_make_small_icon(icon_name, UiTheme.TEXT_MUTED, 12))
	var l := Label.new(); l.text = "%s · %s" % [tag, TacticsConfig.line_label(instr)]; l.add_theme_font_size_override("font_size", 11); l.add_theme_color_override("font_color", col); h.add_child(l)
	return box


static func _make_tac_chip(icon_name: String, lbl_txt: String, val_txt: String, accent: Color) -> PanelContainer:
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 8, 8, 5, UiTheme.HAIRLINE, 1))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); box.add_child(h)
	h.add_child(_make_small_icon(icon_name, accent.lightened(0.18), 14))
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); h.add_child(v)
	var l1 := Label.new(); l1.text = lbl_txt; l1.add_theme_font_size_override("font_size", 11); l1.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); v.add_child(l1)
	var l2 := Label.new(); l2.text = val_txt; l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l2.clip_text = true; l2.add_theme_font_size_override("font_size", 14); l2.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); v.add_child(l2)
	return box


static func _surname(full_name: String) -> String:
	var parts: PackedStringArray = full_name.strip_edges().split(" ")
	return parts[parts.size() - 1] if not parts.is_empty() else full_name
