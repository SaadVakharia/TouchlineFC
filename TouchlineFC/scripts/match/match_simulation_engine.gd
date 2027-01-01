class_name MatchSimulationEngine
extends RefCounted

## Deterministic 7v7 football simulation engine with Option B MatchCommand queue,
## 45s halves + 15s halftime interval, 2.5D lofted long balls, realistic off-target shots,
## throw-ins, corners, zone-aware free kicks, DEF->GK back-passes, goal kicks, offsides,
## broadcast VAR checks, 30Hz goal replay ring buffer, 5s blind Penalty Duels, and red cards.

const PITCH_WIDTH: float = 960.0
const PITCH_HEIGHT: float = 560.0
const PLAY_MARGIN_X: float = 18.0
const PLAY_MARGIN_Y: float = 18.0
const GOAL_HALF_WIDTH: float = 56.0
const GOAL_CENTER_Y: float = PITCH_HEIGHT * 0.5
const BALL_GRAVITY: float = 260.0

const HALF_DURATION_SECONDS: float = 45.0
const HALF_TIME_INTERVAL_SECONDS: float = 15.0
const TOTAL_MATCH_PLAY_SECONDS: float = HALF_DURATION_SECONDS * 2.0
const GOAL_CELEBRATION_SECONDS: float = 1.45
const PENALTY_DECISION_SECONDS: float = 5.0
const VAR_DURATION_SECONDS: float = 2.15
const MAX_SUBS_PER_MATCH: int = 5
const REPLAY_SAMPLE_INTERVAL: float = 1.0 / 30.0
const MAX_REPLAY_FRAMES: int = 96

enum TimelineEventKind {
	GOAL = 0,
	YELLOW_CARD = 1,
	RED_CARD = 2,
	SUBSTITUTION = 3,
}

enum MatchSoundKind {
	PASS = 0,
	LONG_KICK = 1,
	SHOT = 2,
	TACKLE = 3,
	SAVE = 4,
	PARRY = 5,
	POST_CLANG = 6,
	WIDE_MISS = 7,
	WHISTLE = 8,
}

enum ShotType {
	LOW_DRIVE = 0,
	FINESSE = 1,
	POWER = 2,
	CHIP = 3,
	TRIVELA = 4,
	VOLLEY = 5,
	HEADER = 6,
}


class MatchAgent:
	var index: int = 0
	var is_home: bool = true
	var player: CharacterData = null
	var slot_label: String = ""
	var slot_role: int = CharacterEnums.PlayerPosition.MID
	var role_style: int = PlayerRoleCatalog.Style.BOX_TO_BOX
	var role_fit: float = 1.0

	var base_anchor: Vector2 = Vector2.ZERO
	var anchor_y_ratio: float = 0.5
	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var stamina: float = 100.0
	var yellow_cards: int = 0
	var sent_off: bool = false
	var action_cooldown: float = 0.0
	var kick_anim_timer: float = 0.0
	var dribble_time: float = 0.0

	var match_goals: int = 0
	var match_assists: int = 0
	var match_shots: int = 0
	var match_shots_on_target: int = 0
	var match_passes: int = 0
	var match_tackles: int = 0
	var match_interceptions: int = 0
	var match_saves: int = 0
	var match_fouls: int = 0
	var match_goals_conceded: int = 0

	func compute_rating(is_win: bool, is_draw: bool) -> float:
		var r: float = 6.2
		if slot_role == CharacterEnums.PlayerPosition.GK:
			r += minf(float(match_saves) * 0.24, 1.9)
			r += float(match_passes) * 0.01
			if match_goals_conceded == 0:
				r += 0.65
			else:
				r -= float(match_goals_conceded) * 0.42
		else:
			r += float(match_goals) * 0.95
			r += float(match_assists) * 0.60
			r += minf(float(match_shots_on_target) * 0.08, 0.45)
			r += minf(float(match_tackles) * 0.08, 0.60)
			r += minf(float(match_interceptions) * 0.08, 0.55)
			r += minf(float(match_passes) * 0.015, 0.35)
			if slot_role == CharacterEnums.PlayerPosition.DEF:
				if match_goals_conceded == 0:
					r += 0.32
				else:
					r -= float(match_goals_conceded) * 0.14
		r -= float(match_fouls) * 0.20
		r -= float(yellow_cards) * 0.38
		if sent_off:
			r -= 1.85
		if is_win:
			r += 0.30
		elif is_draw:
			r += 0.08
		return clampf(roundf(r * 10.0) / 10.0, 4.0, 10.0)

	func effective_stat(raw_stat: int) -> float:
		var fatigue_mult: float = lerpf(0.76, 1.0, clampf(stamina / 100.0, 0.0, 1.0))
		return float(raw_stat) * role_fit * fatigue_mult


class MatchStatsSnapshot:
	var home_goals: int = 0
	var away_goals: int = 0
	var home_passes: int = 0
	var away_passes: int = 0
	var home_long_balls: int = 0
	var away_long_balls: int = 0
	var def_to_gk_passes: int = 0
	var gk_long_balls: int = 0
	var home_interceptions: int = 0
	var away_interceptions: int = 0
	var home_shots: int = 0
	var away_shots: int = 0
	var home_shots_on_target: int = 0
	var away_shots_on_target: int = 0
	var home_saves: int = 0
	var away_saves: int = 0
	var home_tackles: int = 0
	var away_tackles: int = 0
	var home_fouls: int = 0
	var away_fouls: int = 0
	var home_corners: int = 0
	var away_corners: int = 0
	var home_throw_ins: int = 0
	var away_throw_ins: int = 0
	var home_free_kicks: int = 0
	var away_free_kicks: int = 0
	var home_penalties: int = 0
	var away_penalties: int = 0
	var home_red_cards: int = 0
	var away_red_cards: int = 0
	var home_offsides: int = 0
	var away_offsides: int = 0
	var var_checks: int = 0
	var var_overturns: int = 0
	var home_possession_time: float = 0.0
	var away_possession_time: float = 0.0

	func get_home_possession_pct() -> int:
		var total: float = home_possession_time + away_possession_time
		return 50 if total <= 0.01 else int(roundf((home_possession_time / total) * 100.0))

	func reset() -> void:
		home_goals = 0; away_goals = 0
		home_passes = 0; away_passes = 0
		home_long_balls = 0; away_long_balls = 0
		def_to_gk_passes = 0; gk_long_balls = 0
		home_interceptions = 0; away_interceptions = 0
		home_shots = 0; away_shots = 0
		home_shots_on_target = 0; away_shots_on_target = 0
		home_saves = 0; away_saves = 0
		home_tackles = 0; away_tackles = 0
		home_fouls = 0; away_fouls = 0
		home_corners = 0; away_corners = 0
		home_throw_ins = 0; away_throw_ins = 0
		home_free_kicks = 0; away_free_kicks = 0
		home_penalties = 0; away_penalties = 0
		home_red_cards = 0; away_red_cards = 0
		home_offsides = 0; away_offsides = 0
		var_checks = 0; var_overturns = 0
		home_possession_time = 0.0; away_possession_time = 0.0


class ReplayFrame:
	var ball_pos: Vector2 = Vector2.ZERO
	var ball_height: float = 0.0
	var agent_positions: PackedVector2Array = PackedVector2Array()


# Signals
signal goal_scored(home_scored: bool, scorer: MatchAgent, assister: MatchAgent)
signal save_made(is_home: bool, gk: MatchAgent)
signal pitch_callout(pos: Vector2, text: String, color: Color)
signal commentary_logged(line: String)
signal half_time_started
signal second_half_started
signal penalty_duel_started(attacker_is_home: bool, shooter: MatchAgent, gk: MatchAgent)
signal penalty_side_locked(is_attacker: bool)
signal penalty_resolved(attacker_home: bool, aim_zone: int, shot_style: int, dive_zone: int, outcome: String)
signal penalty_duel_ended
signal substituted(agent: MatchAgent)
signal substituted_with_prev(agent: MatchAgent, prev_player: CharacterData)
signal added_time_announced(extra_minutes: int)
signal sound_triggered(kind: int)
signal var_check_started(reason: int, for_home: bool, subject_name: String)
signal var_check_resolved(reason: int, for_home: bool, outcome_label: String, overturned: bool)
signal set_piece_spotlight(sp_type: int, for_home: bool, taker: MatchAgent, role_tag: String, detail_text: String)
signal match_finished

# Public state
var agents: Array[MatchAgent] = []
var home_bench: Array[CharacterData] = []
var away_bench: Array[CharacterData] = []
var timeline_events: Array[Dictionary] = []
var home_subs_used: int = 0
var away_subs_used: int = 0
var pending_subs: Array[MatchCommand] = []
var stats: MatchStatsSnapshot = MatchStatsSnapshot.new()
var ball_trail: Array[Dictionary] = []
var command_log: Array[MatchCommand] = []
var last_goal_replay_frames: Array[ReplayFrame] = []

var phase: int = MatchCommand.MatchPhase.FIRST_HALF
var current_set_piece: int = MatchCommand.SetPieceType.NONE
var current_tick: int = 0
var half_time_remaining: float = 0.0
var home_team_talk_done: bool = false
var home_team_talk: int = MatchCommand.TeamTalkOption.BALANCED_FOCUS

var home_club_name: String = "Touchline FC"
var away_club_name: String = "Metro Rovers"
var home_tactics: TacticsConfig = TacticsConfig.new()
var away_tactics: TacticsConfig = TacticsConfig.new()
var home_specialist_roles: Dictionary = {}
var away_specialist_roles: Dictionary = {}
var referee_strictness: int = 3

var ball_pos: Vector2 = Vector2(PITCH_WIDTH * 0.5, PITCH_HEIGHT * 0.5)
var ball_vel: Vector2 = Vector2.ZERO
var ball_height: float = 0.0
var ball_vz: float = 0.0
var gk_holding_ball: bool = false
var _gk_hold_timer: float = 0.0
var throw_in_holding_ball: bool = false
var _throw_target_agent: MatchAgent = null
var _throw_flight_timer: float = 0.0
var _throw_drop_zone: Vector2 = Vector2.ZERO

var ball_owner: MatchAgent = null
var last_passer: MatchAgent = null
var last_touch_agent: MatchAgent = null
var shot_in_flight: bool = false
var active_shot_type: int = ShotType.LOW_DRIVE
var last_touch_home: bool = true

var elapsed_play_seconds: float = 0.0
var first_half_added_minutes: int = 0
var second_half_added_minutes: int = 0
var in_added_time: bool = false
var active_added_minutes: int = 0

var last_goal_home: bool = true
var goal_celebration_timer: float = 0.0
var sub_break_timer: float = 0.0
var set_piece_for_home: bool = true
var set_piece_spot: Vector2 = Vector2.ZERO
var set_piece_timer: float = 0.0
var penalty_attacker_home: bool = true
var penalty_timer: float = 0.0

var active_var_reason: int = MatchCommand.VarReason.POSSIBLE_PENALTY
var active_var_for_home: bool = true
var var_timer: float = 0.0

var match_minute: int:
	get:
		if not _half_time_triggered:
			return clampi(int(elapsed_play_seconds), 0, 45)
		return clampi(int(elapsed_play_seconds), 45, 90)

var formatted_clock: String:
	get:
		if phase == MatchCommand.MatchPhase.HALF_TIME: return "HT"
		if phase == MatchCommand.MatchPhase.FULL_TIME: return "FT"
		if phase == MatchCommand.MatchPhase.VAR_CHECK: return "VAR"
		if phase == MatchCommand.MatchPhase.PENALTY_DUEL: return "PEN"
		if not _half_time_triggered:
			if elapsed_play_seconds >= HALF_DURATION_SECONDS:
				var extra: int = clampi(int(elapsed_play_seconds - HALF_DURATION_SECONDS) + 1, 1, maxi(1, first_half_added_minutes))
				return "45+%d'" % extra
			return "%02d'" % clampi(int(elapsed_play_seconds), 0, 45)
		if elapsed_play_seconds >= TOTAL_MATCH_PLAY_SECONDS:
			var extra2: int = clampi(int(elapsed_play_seconds - TOTAL_MATCH_PLAY_SECONDS) + 1, 1, maxi(1, second_half_added_minutes))
			return "90+%d'" % extra2
		return "%02d'" % clampi(int(elapsed_play_seconds), 45, 90)

var is_running: bool:
	get: return phase != MatchCommand.MatchPhase.FULL_TIME

var is_finished: bool:
	get: return phase == MatchCommand.MatchPhase.FULL_TIME

# Internal state
var _replay_ring: Array[ReplayFrame] = []
var _replay_sample_accum: float = 0.0
var _offside_flagged_receiver: MatchAgent = null
var _offside_flag_active: bool = false
var _var_subject_agent: MatchAgent = null
var _var_spot: Vector2 = Vector2.ZERO
var _var_pending_confirmed: bool = false

var _set_piece_taker: MatchAgent = null
var _throw_in_taker: MatchAgent = null
var _throw_in_immune_timer: float = 0.0
var _last_set_piece_role_tag: String = ""
var _last_set_piece_gk_override: bool = false
var _last_throw_self_passes: int = 0
var _ball_curve: Vector2 = Vector2.ZERO
var _corner_flight_timer: float = 0.0
var _corner_drop_zone: Vector2 = Vector2.ZERO
var _corner_attacking_home: bool = true
var _corner_box_attackers: Array[MatchAgent] = []
var _corner_taker_agent: MatchAgent = null
var _corner_target_agent: MatchAgent = null
var _corner_gk_pushed: bool = false
var _penalty_aim_choice: int = -1
var _penalty_style_choice: int = MatchCommand.PenaltyStyle.PLACED
var _penalty_dive_choice: int = -1
var _penalty_ai_think_timer: float = 0.0
var _penalty_ai_locked: bool = false
var penalty_remote_pvp: bool = false
var _penalty_shooter: MatchAgent = null
var _penalty_gk: MatchAgent = null

var _kickoff_freeze_timer: float = 0.0
var _half_time_triggered: bool = false
var _first_half_added_announced: bool = false
var _second_half_added_announced: bool = false
var _first_half_stoppage_accum: float = 0.0
var _second_half_stoppage_accum: float = 0.0
var _home_ready_second_half: bool = false
var _away_ready_second_half: bool = false
var _away_late_shift_done: bool = false
var _away_desperate_press_done: bool = false
var _away_protect_lead_done: bool = false
var _away_style_switch_done: bool = false
var _away_sub1_done: bool = false
var _away_sub2_done: bool = false
var _away_sub3_done: bool = false
var _loose_ball_stuck_timer: float = 0.0
var _trail_accum: float = 0.0
var _rng: DeterministicRandom = DeterministicRandom.from_id("MATCH-DEFAULT")
var _pending_commands: Array[MatchCommand] = []
var _set_piece_targets: Dictionary = {} # MatchAgent -> Vector2

var _home_presser: MatchAgent = null
var _home_cover: MatchAgent = null
var _away_presser: MatchAgent = null
var _away_cover: MatchAgent = null
var _support_offsets: Dictionary = {} # MatchAgent -> Vector2


func start_match(
	match_seed: String,
	p_home_name: String,
	home_lineup: Array, # Array of {"player": CharacterData, "slot": Dictionary}
	p_home_tactics: TacticsConfig,
	p_away_name: String,
	away_lineup: Array,
	p_away_tactics: TacticsConfig
) -> void:
	_rng = DeterministicRandom.from_id(match_seed)
	home_club_name = p_home_name
	away_club_name = p_away_name
	home_tactics = p_home_tactics
	away_tactics = p_away_tactics
	referee_strictness = _rng.next_int(1, 6)

	agents.clear()
	home_bench.clear()
	away_bench.clear()
	timeline_events.clear()
	home_subs_used = 0
	away_subs_used = 0
	pending_subs.clear()
	ball_trail.clear()
	command_log.clear()
	_pending_commands.clear()
	_support_offsets.clear()
	stats.reset()
	last_goal_replay_frames.clear()
	_replay_ring.clear()
	_replay_sample_accum = 0.0
	_offside_flagged_receiver = null
	_offside_flag_active = false
	var_timer = 0.0
	_var_subject_agent = null

	current_tick = 0
	elapsed_play_seconds = 0.0
	half_time_remaining = 0.0
	goal_celebration_timer = 0.0
	sub_break_timer = 0.0
	set_piece_timer = 0.0
	current_set_piece = MatchCommand.SetPieceType.NONE
	ball_height = 0.0
	ball_vz = 0.0
	gk_holding_ball = false
	_gk_hold_timer = 0.0
	throw_in_holding_ball = false
	_throw_target_agent = null
	_throw_flight_timer = 0.0
	_throw_drop_zone = Vector2.ZERO
	_half_time_triggered = false
	_first_half_added_announced = false
	_second_half_added_announced = false
	_first_half_stoppage_accum = 0.0
	_second_half_stoppage_accum = 0.0
	first_half_added_minutes = 0
	second_half_added_minutes = 0
	in_added_time = false
	active_added_minutes = 0
	_set_piece_targets.clear()
	_home_ready_second_half = false
	_away_ready_second_half = false
	home_team_talk_done = false
	home_team_talk = MatchCommand.TeamTalkOption.BALANCED_FOCUS
	_away_late_shift_done = false
	_away_desperate_press_done = false
	_away_protect_lead_done = false
	_away_style_switch_done = false
	_away_sub1_done = false
	_away_sub2_done = false
	_away_sub3_done = false
	_loose_ball_stuck_timer = 0.0
	_trail_accum = 0.0
	last_passer = null
	last_touch_agent = null
	_throw_in_taker = null
	_throw_in_immune_timer = 0.0
	_last_throw_self_passes = 0
	_ball_curve = Vector2.ZERO
	_corner_flight_timer = 0.0
	_corner_drop_zone = Vector2.ZERO
	_corner_box_attackers.clear()
	_corner_taker_agent = null
	_corner_target_agent = null
	_corner_gk_pushed = false
	_last_set_piece_role_tag = ""
	_last_set_piece_gk_override = false
	home_specialist_roles.clear()
	away_specialist_roles.clear()
	_penalty_aim_choice = -1
	_penalty_dive_choice = -1
	phase = MatchCommand.MatchPhase.FIRST_HALF

	var idx: int = 0
	for item in home_lineup:
		var entry: Dictionary = item as Dictionary
		var p: CharacterData = entry["player"] as CharacterData
		var slot: Dictionary = entry["slot"] as Dictionary
		var slot_pos: int = int(slot["position"])
		var norm: Vector2 = slot["normalized_pos"] as Vector2
		var y_norm: float = clampf(norm.x, 0.08, 0.92)
		var anchor := Vector2(_get_base_line_x(slot_pos, true), lerpf(64.0, PITCH_HEIGHT - 64.0, y_norm))
		var ag := MatchAgent.new()
		ag.index = idx; idx += 1
		ag.is_home = true
		ag.player = p
		ag.slot_label = str(slot["label"])
		ag.slot_role = slot_pos
		ag.role_style = p.role_style
		ag.role_fit = SquadManager.get_role_fit_multiplier(p.position, slot_pos)
		ag.base_anchor = anchor
		ag.anchor_y_ratio = y_norm
		ag.position = anchor
		agents.append(ag)

	for item in away_lineup:
		var entry: Dictionary = item as Dictionary
		var p: CharacterData = entry["player"] as CharacterData
		var slot: Dictionary = entry["slot"] as Dictionary
		var slot_pos: int = int(slot["position"])
		var norm: Vector2 = slot["normalized_pos"] as Vector2
		var y_norm: float = clampf(norm.x, 0.08, 0.92)
		var anchor := Vector2(_get_base_line_x(slot_pos, false), lerpf(64.0, PITCH_HEIGHT - 64.0, y_norm))
		var ag := MatchAgent.new()
		ag.index = idx; idx += 1
		ag.is_home = false
		ag.player = p
		ag.slot_label = str(slot["label"])
		ag.slot_role = slot_pos
		ag.role_style = p.role_style
		ag.role_fit = SquadManager.get_role_fit_multiplier(p.position, slot_pos)
		ag.base_anchor = anchor
		ag.anchor_y_ratio = y_norm
		ag.position = anchor
		agents.append(ag)

	_reset_kickoff(true)
	_auto_fill_away_specialist_roles()
	commentary_logged.emit("0' Kick-off! %s vs %s (Ref strictness %d/5)" % [home_club_name, away_club_name, referee_strictness])


func set_home_specialist_roles(roles: Dictionary) -> void:
	home_specialist_roles = roles.duplicate()


func set_away_specialist_roles(roles: Dictionary) -> void:
	away_specialist_roles = roles.duplicate()


func is_agent_captain(a: MatchAgent) -> bool:
	if a == null or a.sent_off:
		return false
	var cap: MatchAgent = _resolve_role_agent(a.is_home, "captain", Vector2.ZERO)
	return cap == a


func _auto_fill_away_specialist_roles() -> void:
	var outfield: Array[MatchAgent] = []
	var def_mid: Array[MatchAgent] = []
	var P := CharacterEnums.PlayerPosition
	for a in agents:
		if a.is_home or a.sent_off: continue
		if a.slot_role != P.GK: outfield.append(a)
		if a.slot_role == P.DEF or a.slot_role == P.MID: def_mid.append(a)
	if outfield.is_empty(): return
	if def_mid.is_empty(): def_mid = outfield.duplicate()
	var by_ovr: Array[MatchAgent] = outfield.duplicate()
	by_ovr.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.overall > y.player.overall)
	var by_sho: Array[MatchAgent] = outfield.duplicate()
	by_sho.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.shooting > y.player.shooting)
	var by_pas: Array[MatchAgent] = outfield.duplicate()
	by_pas.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.passing > y.player.passing)
	def_mid.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.passing > y.player.passing)
	away_specialist_roles = {
		"captain": by_ovr[0].player.player_id,
		"penalty": by_sho[0].player.player_id,
		"corner_left": by_pas[0].player.player_id,
		"corner_right": by_pas[0].player.player_id,
		"fk_short": by_sho[0].player.player_id,
		"fk_long": by_pas[0].player.player_id,
		"own_fk_primary": def_mid[0].player.player_id,
		"own_fk_secondary": def_mid[1].player.player_id if def_mid.size() >= 2 else def_mid[0].player.player_id,
	}


func _find_active_agent_by_id(is_home: bool, pid: String) -> MatchAgent:
	if pid.is_empty(): return null
	for a in agents:
		if not a.sent_off and a.is_home == is_home and a.player.player_id == pid:
			return a
	return null


func _resolve_role_agent(is_home: bool, role_key: String, _spot: Vector2) -> MatchAgent:
	var roles: Dictionary = home_specialist_roles if is_home else away_specialist_roles
	var assigned: MatchAgent = _find_active_agent_by_id(is_home, str(roles.get(role_key, "")))
	if assigned != null:
		return assigned
	var P := CharacterEnums.PlayerPosition
	var outfield: Array[MatchAgent] = []
	var def_mid: Array[MatchAgent] = []
	for a in agents:
		if a.sent_off or a.is_home != is_home: continue
		if a.slot_role != P.GK: outfield.append(a)
		if a.slot_role == P.DEF or a.slot_role == P.MID: def_mid.append(a)
	if outfield.is_empty():
		for a in agents:
			if not a.sent_off and a.is_home == is_home: return a
		return null
	if def_mid.is_empty(): def_mid = outfield.duplicate()
	match role_key:
		"captain":
			outfield.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.overall > y.player.overall)
			return outfield[0]
		"penalty":
			outfield.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.shooting > y.player.shooting)
			return outfield[0]
		"fk_short":
			outfield.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return (x.player.shooting * 0.65 + x.player.passing * 0.35) > (y.player.shooting * 0.65 + y.player.passing * 0.35))
			return outfield[0]
		"fk_long", "corner_left", "corner_right":
			outfield.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.passing > y.player.passing)
			return outfield[0]
		"own_fk_primary":
			def_mid.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.passing > y.player.passing)
			return def_mid[0]
		"own_fk_secondary":
			def_mid.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.passing > y.player.passing)
			return def_mid[1] if def_mid.size() >= 2 else def_mid[0]
	return outfield[0]


func _should_gk_take_own_half_fk(for_home: bool, spot_own_x: float) -> bool:
	var tac: TacticsConfig = home_tactics if for_home else away_tactics
	var score_diff: int = (stats.home_goals - stats.away_goals) if for_home else (stats.away_goals - stats.home_goals)
	if spot_own_x < 190.0:
		return true
	if match_minute >= 75 and score_diff < 0:
		return true
	if tac.mentality >= 75:
		return true
	if tac.tempo <= 40 and tac.style == TacticsConfig.PlayStyle.PASSING_GAME:
		return true
	return false


func set_home_bench(bench_players: Array) -> void:
	home_bench.clear()
	for p in bench_players:
		home_bench.append(p as CharacterData)


func set_away_bench(bench_players: Array) -> void:
	away_bench.clear()
	var count: int = 0
	for p in bench_players:
		if count >= MAX_SUBS_PER_MATCH:
			break
		away_bench.append(p as CharacterData)
		count += 1


func get_public_offside_line_x(attacking_home: bool) -> float:
	return _get_offside_line_x(attacking_home)


func debug_set_agent_role(player_id: String, style: int) -> void:
	for a in agents:
		if a.player.player_id == player_id:
			if PlayerRoleCatalog.is_valid_for_position(style, a.slot_role):
				a.role_style = style
			return


func debug_force_free_kick(for_home: bool, spot: Vector2) -> void:
	ball_pos = spot
	_begin_set_piece(MatchCommand.SetPieceType.FREE_KICK, for_home, spot)


func debug_force_throw_in(for_home: bool, spot: Vector2) -> void:
	ball_pos = spot
	_begin_set_piece(MatchCommand.SetPieceType.THROW_IN, for_home, spot)


func debug_force_corner(for_home: bool, spot: Vector2) -> void:
	ball_pos = spot
	_begin_set_piece(MatchCommand.SetPieceType.CORNER, for_home, spot)


func debug_get_set_piece_debug_snapshot() -> Dictionary:
	var P := CharacterEnums.PlayerPosition
	var att_in_box: int = 0
	var def_in_box: int = 0
	var gk_in_opp_box: bool = false
	var box_x_min: float = (PITCH_WIDTH - 140.0) if set_piece_for_home else 0.0
	var box_x_max: float = PITCH_WIDTH if set_piece_for_home else 140.0
	for a in agents:
		if a.sent_off: continue
		var tgt: Vector2 = (_set_piece_targets[a] as Vector2) if _set_piece_targets.has(a) else a.position
		var in_box: bool = tgt.x >= box_x_min and tgt.x <= box_x_max and absf(tgt.y - GOAL_CENTER_Y) <= 136.0
		if in_box:
			if a.is_home == set_piece_for_home:
				if a.slot_role == P.GK: gk_in_opp_box = true
				elif a != _set_piece_taker: att_in_box += 1
			elif a.slot_role != P.GK:
				def_in_box += 1
	return {
		"taker_name": _set_piece_taker.player.display_name if _set_piece_taker != null else "",
		"taker_id": _set_piece_taker.player.player_id if _set_piece_taker != null else "",
		"taker_is_gk": _set_piece_taker != null and _set_piece_taker.slot_role == P.GK,
		"role_tag": _last_set_piece_role_tag,
		"gk_override": _last_set_piece_gk_override,
		"att_in_box": att_in_box,
		"def_in_box": def_in_box,
		"gk_in_opp_box": gk_in_opp_box,
		"self_passes": _last_throw_self_passes,
	}


func debug_get_set_piece_taker_dist() -> float:
	return _set_piece_taker.position.distance_to(set_piece_spot) if _set_piece_taker != null else -1.0


func _get_team_keeper_style(is_home: bool) -> int:
	for a in agents:
		if a.is_home == is_home and not a.sent_off and a.slot_role == CharacterEnums.PlayerPosition.GK:
			match a.role_style:
				PlayerRoleCatalog.Style.SWEEPER_KEEPER: return TacticsConfig.KeeperStyle.SWEEPER_KEEPER
				PlayerRoleCatalog.Style.BALL_PLAYING_GK: return TacticsConfig.KeeperStyle.BALL_PLAYING
				_: return TacticsConfig.KeeperStyle.SHOT_STOPPER
	return TacticsConfig.KeeperStyle.SHOT_STOPPER


func queue_command(cmd: MatchCommand) -> void:
	cmd.tick = current_tick
	_pending_commands.append(cmd)


func _process_pending_commands() -> void:
	while not _pending_commands.is_empty():
		var cmd: MatchCommand = _pending_commands.pop_front() as MatchCommand
		command_log.append(cmd)
		var t: TacticsConfig = home_tactics if cmd.is_home else away_tactics
		var club: String = home_club_name if cmd.is_home else away_club_name

		match cmd.type:
			MatchCommand.CommandType.SET_MENTALITY:
				t.mentality = clampi(cmd.int_value, 0, 100)
				var lbl: String = "Defend" if t.mentality < 40 else ("Attack" if t.mentality > 70 else "Balanced")
				commentary_logged.emit("%d' %s shift mentality to %s" % [match_minute, club, lbl])
			MatchCommand.CommandType.SET_PRESSING:
				t.pressing = clampi(cmd.int_value, 0, 100)
				var plbl: String = "Low" if t.pressing < 40 else ("High" if t.pressing > 70 else "Medium")
				commentary_logged.emit("%d' %s set pressing to %s" % [match_minute, club, plbl])
			MatchCommand.CommandType.TEAM_TALK:
				if cmd.is_home and not home_team_talk_done:
					home_team_talk_done = true
					home_team_talk = clampi(cmd.int_value, 0, 2)
					if home_team_talk == MatchCommand.TeamTalkOption.KEEP_IT_TIGHT:
						home_tactics.mentality = 35
						home_tactics.defense_line = TacticsConfig.LineInstruction.HOLD_POSITION
					elif home_team_talk == MatchCommand.TeamTalkOption.PUSH_FOR_GOALS:
						home_tactics.mentality = 75
						home_tactics.attack_line = TacticsConfig.LineInstruction.PUSH_FORWARD
					var msg: String = "Keep moving the ball cleanly!"
					if home_team_talk == MatchCommand.TeamTalkOption.KEEP_IT_TIGHT:
						msg = "Stay compact and protect the line!"
					elif home_team_talk == MatchCommand.TeamTalkOption.PUSH_FOR_GOALS:
						msg = "Push higher and test the keeper!"
					commentary_logged.emit('HT Team talk: "%s"' % msg)
			MatchCommand.CommandType.READY_SECOND_HALF:
				if cmd.is_home:
					_home_ready_second_half = true
				else:
					_away_ready_second_half = true
				if phase == MatchCommand.MatchPhase.HALF_TIME and _home_ready_second_half and _away_ready_second_half:
					_begin_second_half()
			MatchCommand.CommandType.PENALTY_AIM:
				if phase == MatchCommand.MatchPhase.PENALTY_DUEL and cmd.is_home == penalty_attacker_home and _penalty_aim_choice < 0:
					_penalty_aim_choice = MatchCommand.unpack_penalty_zone(cmd.int_value)
					_penalty_style_choice = MatchCommand.unpack_penalty_style(cmd.int_value)
					if _penalty_style_choice == MatchCommand.PenaltyStyle.PANENKA:
						_penalty_aim_choice = MatchCommand.PenaltyZone.TOP_CENTER
					penalty_side_locked.emit(true)
					if _penalty_aim_choice >= 0 and _penalty_dive_choice >= 0:
						_resolve_penalty_duel()
			MatchCommand.CommandType.GK_DIVE:
				if phase == MatchCommand.MatchPhase.PENALTY_DUEL and cmd.is_home != penalty_attacker_home and _penalty_dive_choice < 0:
					_penalty_dive_choice = clampi(cmd.int_value, 0, 5)
					penalty_side_locked.emit(false)
					if _penalty_aim_choice >= 0 and _penalty_dive_choice >= 0:
						_resolve_penalty_duel()
			MatchCommand.CommandType.SUBSTITUTE:
				_handle_substitute_cmd(cmd)


func _is_play_stopped_for_sub() -> bool:
	var P := MatchCommand.MatchPhase
	return phase in [P.HALF_TIME, P.GOAL_CELEBRATION, P.SET_PIECE] or elapsed_play_seconds <= 0.01


func get_pending_home_sub_count() -> int:
	var c: int = 0
	for cmd in pending_subs:
		if cmd.is_home:
			c += 1
	return c


func _handle_substitute_cmd(cmd: MatchCommand) -> void:
	var is_home: bool = cmd.is_home
	var used: int = home_subs_used if is_home else away_subs_used
	var pend_same: int = 0
	for ps in pending_subs:
		if ps.is_home == is_home:
			pend_same += 1
	if used + pend_same >= MAX_SUBS_PER_MATCH:
		return

	# If ball is in live open play, queue for the next natural stoppage (throw-in, corner, FK, GK, goal, HT)
	if not _is_play_stopped_for_sub():
		for ps in pending_subs:
			if ps.is_home == is_home and (ps.out_player_id == cmd.out_player_id or ps.in_player_id == cmd.in_player_id):
				return
		pending_subs.append(cmd)
		if is_home:
			var in_nm: String = "Sub"
			for bp in home_bench:
				if bp.player_id == cmd.in_player_id:
					in_nm = _surname(bp.display_name)
					break
			commentary_logged.emit("%s Sub queued: %s waiting on the touchline (next stoppage)." % [formatted_clock, in_nm])
		return

	_execute_substitute_now(cmd, phase == MatchCommand.MatchPhase.SET_PIECE)


func _flush_pending_subs(with_break: bool) -> void:
	if pending_subs.is_empty():
		return
	var batch: Array[MatchCommand] = pending_subs.duplicate()
	pending_subs.clear()
	for cmd in batch:
		_execute_substitute_now(cmd, with_break)


func _execute_substitute_now(cmd: MatchCommand, with_break: bool) -> void:
	var is_home: bool = cmd.is_home
	var used: int = home_subs_used if is_home else away_subs_used
	if used >= MAX_SUBS_PER_MATCH:
		return
	var bench: Array[CharacterData] = home_bench if is_home else away_bench
	var out_agent: MatchAgent = null
	for a in agents:
		if a.is_home == is_home and not a.sent_off and a.player.player_id == cmd.out_player_id:
			out_agent = a
			break
	var in_player: CharacterData = null
	for bp in bench:
		if bp.player_id == cmd.in_player_id:
			in_player = bp
			break
	if out_agent == null or in_player == null:
		return

	var prev_player: CharacterData = out_agent.player
	var out_name: String = _surname(prev_player.display_name)
	var in_name: String = _surname(in_player.display_name)
	bench.erase(in_player)
	out_agent.player = in_player
	out_agent.role_fit = SquadManager.get_role_fit_multiplier(in_player.position, out_agent.slot_role)
	out_agent.role_style = in_player.role_style
	out_agent.stamina = 100.0
	out_agent.yellow_cards = 0
	out_agent.match_goals = 0
	out_agent.match_assists = 0
	out_agent.match_shots = 0
	out_agent.match_shots_on_target = 0
	out_agent.match_passes = 0
	out_agent.match_tackles = 0
	out_agent.match_interceptions = 0
	out_agent.match_saves = 0
	out_agent.match_fouls = 0
	out_agent.match_goals_conceded = 0
	if is_home:
		home_subs_used += 1
	else:
		away_subs_used += 1
	var left: int = MAX_SUBS_PER_MATCH - (home_subs_used if is_home else away_subs_used)
	var club: String = home_club_name if is_home else away_club_name
	timeline_events.append({
		"minute": match_minute,
		"kind": TimelineEventKind.SUBSTITUTION,
		"is_home": is_home,
		"label": "%s SUB (%s): %s -> %s" % [formatted_clock, club, out_name, in_name],
	})
	pitch_callout.emit(out_agent.position + Vector2(0, -34), "SUB: %s" % in_name, Color.html("#67E8F9"))
	commentary_logged.emit("%s %s sub: %s %s replaces %s (%d left)." % [formatted_clock, club, out_agent.slot_label, in_name, out_name, left])
	if with_break:
		sub_break_timer = maxf(sub_break_timer, 1.25)
		ball_vel *= 0.25
		_record_stoppage(0.30)
		sound_triggered.emit(MatchSoundKind.WHISTLE)
	substituted.emit(out_agent)
	substituted_with_prev.emit(out_agent, prev_player)


func flush_pending_commands() -> void:
	_process_pending_commands()


func step(dt: float) -> void:
	if phase == MatchCommand.MatchPhase.FULL_TIME:
		return
	current_tick += 1
	_process_pending_commands()

	var P := MatchCommand.MatchPhase
	if phase == P.GOAL_CELEBRATION:
		goal_celebration_timer -= dt
		ball_height = maxf(0.0, ball_height - 25.0 * dt)
		ball_vel *= pow(0.08, dt)
		ball_pos = Vector2(
			clampf(ball_pos.x + ball_vel.x * dt, 4.0, PITCH_WIDTH - 4.0),
			clampf(ball_pos.y + ball_vel.y * dt, GOAL_CENTER_Y - GOAL_HALF_WIDTH + 6.0, GOAL_CENTER_Y + GOAL_HALF_WIDTH - 6.0)
		)
		if goal_celebration_timer <= 0.0:
			phase = P.SECOND_HALF if _half_time_triggered else P.FIRST_HALF
			_reset_kickoff(not last_goal_home)
		return

	if phase == P.HALF_TIME:
		half_time_remaining = maxf(0.0, half_time_remaining - dt)
		for a in agents:
			if not a.sent_off:
				a.stamina = minf(100.0, a.stamina + (8.0 / HALF_TIME_INTERVAL_SECONDS) * dt)
		if half_time_remaining <= 0.0:
			_begin_second_half()
		return

	if phase == P.VAR_CHECK:
		var_timer = maxf(0.0, var_timer - dt)
		if var_timer <= 0.0:
			_resolve_var_check()
		return

	if phase == P.PENALTY_DUEL:
		penalty_timer = maxf(0.0, penalty_timer - dt)
		if not penalty_remote_pvp and not _penalty_ai_locked:
			_penalty_ai_think_timer -= dt
			if _penalty_ai_think_timer <= 0.0:
				_ai_lock_penalty_choice()
		if penalty_timer <= 0.0 and phase == P.PENALTY_DUEL:
			_resolve_penalty_duel()
		return

	if sub_break_timer > 0.0:
		sub_break_timer = maxf(0.0, sub_break_timer - dt)
		ball_vel *= pow(0.08, dt)
		for a in agents:
			if not a.sent_off:
				a.velocity *= pow(0.06, dt)
		return

	if phase == P.SET_PIECE:
		set_piece_timer -= dt
		var is_corner: bool = current_set_piece == MatchCommand.SetPieceType.CORNER
		var is_throw: bool = current_set_piece == MatchCommand.SetPieceType.THROW_IN
		for a in agents:
			if a.sent_off or not _set_piece_targets.has(a):
				continue
			var sp_target: Vector2 = _set_piece_targets[a] as Vector2
			var to: Vector2 = sp_target - a.position
			var d: float = to.length()
			if d > 3.0:
				var jog_speed: float = 245.0 if a == _set_piece_taker else 195.0
				if is_corner:
					jog_speed = 320.0 if (a == _set_piece_taker or (_corner_gk_pushed and a.slot_role == CharacterEnums.PlayerPosition.GK and a.is_home == set_piece_for_home)) else 285.0
				elif is_throw:
					jog_speed = 290.0 if a == _set_piece_taker else 265.0
				a.velocity = to.normalized() * jog_speed
				a.position += a.velocity * dt
			else:
				a.velocity = Vector2.ZERO
		var taker_ready: bool = _set_piece_taker == null or _set_piece_taker.position.distance_to(set_piece_spot) < 28.0
		if is_throw and taker_ready and _set_piece_taker != null:
			# Thrower lifts ball overhead in both hands while scanning for a receiver
			throw_in_holding_ball = true
			ball_pos = _set_piece_taker.position
			ball_height = 16.0
			ball_vz = 0.0
		else:
			throw_in_holding_ball = false
			if ball_pos.distance_to(set_piece_spot) > 3.0:
				ball_pos = ball_pos.lerp(set_piece_spot, clampf(dt * 8.0, 0.0, 1.0))
			else:
				ball_pos = set_piece_spot
		var box_ready: bool = true
		if is_corner:
			for ba in _corner_box_attackers:
				if ba.sent_off or not _set_piece_targets.has(ba):
					continue
				if ba.position.distance_to(_set_piece_targets[ba] as Vector2) > 36.0:
					box_ready = false
					break
			if box_ready and _corner_gk_pushed:
				for a in agents:
					if not a.sent_off and a.is_home == set_piece_for_home and a.slot_role == CharacterEnums.PlayerPosition.GK and _set_piece_targets.has(a):
						if a.position.distance_to(_set_piece_targets[a] as Vector2) > 42.0:
							box_ready = false
						break
		elif is_throw:
			# Ensure at least one teammate has arrived in a receiving lane before throwing
			var any_lane_ready: bool = false
			for a in agents:
				if not a.sent_off and a.is_home == set_piece_for_home and a != _set_piece_taker and a.slot_role != CharacterEnums.PlayerPosition.GK and _set_piece_targets.has(a):
					if a.position.distance_to(_set_piece_targets[a] as Vector2) < 42.0:
						any_lane_ready = true
						break
			box_ready = any_lane_ready
		var max_overtime: float = -1.85 if is_corner else (-1.30 if is_throw else -0.9)
		if set_piece_timer <= 0.0 and ((taker_ready and box_ready) or set_piece_timer < max_overtime):
			_execute_set_piece()
		return

	if _kickoff_freeze_timer > 0.0:
		_kickoff_freeze_timer -= dt
		return

	elapsed_play_seconds += dt
	if _throw_in_immune_timer > 0.0:
		_throw_in_immune_timer = maxf(0.0, _throw_in_immune_timer - dt)

	_replay_sample_accum += dt
	if _replay_sample_accum >= REPLAY_SAMPLE_INTERVAL:
		_replay_sample_accum -= REPLAY_SAMPLE_INTERVAL
		var rf := ReplayFrame.new()
		rf.ball_pos = ball_pos
		rf.ball_height = ball_height
		rf.agent_positions.resize(agents.size())
		for i in range(agents.size()):
			rf.agent_positions[i] = agents[i].position
		_replay_ring.append(rf)
		while _replay_ring.size() > MAX_REPLAY_FRAMES:
			_replay_ring.pop_front()

	if not _half_time_triggered and not _first_half_added_announced and elapsed_play_seconds >= HALF_DURATION_SECONDS:
		_first_half_added_announced = true
		first_half_added_minutes = clampi(int(ceilf(_first_half_stoppage_accum)), 1, 4)
		active_added_minutes = first_half_added_minutes
		in_added_time = true
		added_time_announced.emit(first_half_added_minutes)
		commentary_logged.emit("45' +%d minutes of added time indicated." % first_half_added_minutes)

	if not _half_time_triggered and elapsed_play_seconds >= HALF_DURATION_SECONDS + float(first_half_added_minutes):
		_half_time_triggered = true
		in_added_time = false
		active_added_minutes = 0
		phase = P.HALF_TIME
		half_time_remaining = HALF_TIME_INTERVAL_SECONDS
		_home_ready_second_half = false
		_away_ready_second_half = true
		ball_owner = null
		ball_vel = Vector2.ZERO
		ball_height = 0.0
		ball_vz = 0.0
		commentary_logged.emit("45+%d' Half time (%s %d - %d %s) — 15s tactical break" % [first_half_added_minutes, home_club_name, stats.home_goals, stats.away_goals, away_club_name])
		_flush_pending_subs(false)
		half_time_started.emit()
		return

	if _half_time_triggered and not _second_half_added_announced and elapsed_play_seconds >= TOTAL_MATCH_PLAY_SECONDS:
		_second_half_added_announced = true
		second_half_added_minutes = clampi(int(ceilf(_second_half_stoppage_accum)), 1, 6)
		active_added_minutes = second_half_added_minutes
		in_added_time = true
		added_time_announced.emit(second_half_added_minutes)
		commentary_logged.emit("90' +%d minutes of added time indicated." % second_half_added_minutes)

	if _half_time_triggered and not in_added_time:
		_update_away_ai_tactics()

	if _half_time_triggered and elapsed_play_seconds >= TOTAL_MATCH_PLAY_SECONDS + float(second_half_added_minutes):
		in_added_time = false
		active_added_minutes = 0
		phase = P.FULL_TIME
		commentary_logged.emit("90+%d' Full time! %s %d - %d %s" % [second_half_added_minutes, home_club_name, stats.home_goals, stats.away_goals, away_club_name])
		match_finished.emit()
		return

	if ball_owner != null:
		_loose_ball_stuck_timer = 0.0
		if gk_holding_ball and ball_owner.slot_role == CharacterEnums.PlayerPosition.GK:
			ball_height = 10.5
		else:
			gk_holding_ball = false
			ball_height = 0.0
		ball_vz = 0.0
		if ball_owner.is_home:
			stats.home_possession_time += dt
		else:
			stats.away_possession_time += dt
	else:
		gk_holding_ball = false
		if ball_vel.length() < 16.0 and ball_height < 2.0:
			_loose_ball_stuck_timer += dt
		else:
			_loose_ball_stuck_timer = 0.0
		if _loose_ball_stuck_timer > 1.5:
			var center_dir: Vector2 = (Vector2(PITCH_WIDTH * 0.5, PITCH_HEIGHT * 0.5) - ball_pos).normalized()
			ball_pos = _clamp_ball(ball_pos + center_dir * 14.0)
			for ag in agents:
				ag.action_cooldown = 0.0
			_loose_ball_stuck_timer = 0.0

	_update_agents(dt)
	_update_ball(dt)

	_trail_accum += dt
	if _trail_accum >= 0.025:
		_trail_accum = 0.0
		if ball_owner == null and (ball_vel.length() > 140.0 or ball_height > 3.0):
			ball_trail.append({"pos": ball_pos, "height": ball_height, "shot_type": active_shot_type if shot_in_flight else -1})
			if ball_trail.size() > 14:
				ball_trail.pop_front()
		elif not ball_trail.is_empty():
			ball_trail.pop_front()


func _record_stoppage(extra_minutes: float) -> void:
	if not _half_time_triggered:
		_first_half_stoppage_accum += extra_minutes
	else:
		_second_half_stoppage_accum += extra_minutes


func _begin_second_half() -> void:
	phase = MatchCommand.MatchPhase.SECOND_HALF
	elapsed_play_seconds = HALF_DURATION_SECONDS
	in_added_time = false
	active_added_minutes = 0
	half_time_remaining = 0.0
	_reset_kickoff(false, 1.45)
	commentary_logged.emit("45' Second half kicks off!")
	second_half_started.emit()


func get_man_of_the_match() -> MatchAgent:
	var is_draw: bool = stats.home_goals == stats.away_goals
	var home_won: bool = stats.home_goals > stats.away_goals
	var best: MatchAgent = null
	var best_r: float = -1.0
	var best_g: int = -1
	for a in agents:
		var r: float = a.compute_rating(home_won if a.is_home else (not home_won and not is_draw), is_draw)
		var g: int = a.match_goals * 3 + a.match_assists * 2 + a.match_saves
		if r > best_r or (is_equal_approx(r, best_r) and g > best_g):
			best = a
			best_r = r
			best_g = g
	return best


func _chance_per_second(rate_per_sec: float, dt: float) -> bool:
	if rate_per_sec <= 0.0:
		return false
	return _rng.chance(1.0 - exp(-rate_per_sec * dt))


static func _get_base_line_x(role: int, is_home: bool) -> float:
	var x_from_own: float = 410.0
	match role:
		CharacterEnums.PlayerPosition.GK: x_from_own = 38.0
		CharacterEnums.PlayerPosition.DEF: x_from_own = 245.0
		CharacterEnums.PlayerPosition.MID: x_from_own = 410.0
		CharacterEnums.PlayerPosition.ATT: x_from_own = 575.0
	return x_from_own if is_home else (PITCH_WIDTH - x_from_own)


func _compute_team_lines(is_home: bool, t: TacticsConfig, team_has_ball: bool) -> Vector3:
	var own_ball_x: float = ball_pos.x if is_home else (PITCH_WIDTH - ball_pos.x)
	var ball_ratio: float = clampf(own_ball_x / PITCH_WIDTH, 0.0, 1.0)
	var ment_mod: float = ((float(t.mentality) - 50.0) / 50.0) * 34.0
	var def_instr: float = 44.0 if t.defense_line == TacticsConfig.LineInstruction.PUSH_FORWARD else (-32.0 if t.defense_line == TacticsConfig.LineInstruction.DROP_DEEP else 0.0)
	var mid_instr: float = 36.0 if t.midfield_line == TacticsConfig.LineInstruction.PUSH_FORWARD else (-28.0 if t.midfield_line == TacticsConfig.LineInstruction.DROP_DEEP else 0.0)
	var att_instr: float = 42.0 if t.attack_line == TacticsConfig.LineInstruction.PUSH_FORWARD else (-32.0 if t.attack_line == TacticsConfig.LineInstruction.DROP_DEEP else 0.0)

	var phase_push: float = 36.0 if team_has_ball else -16.0
	var attack_squeeze: float = lerpf(0.0, 88.0, clampf((own_ball_x - PITCH_WIDTH * 0.52) / (PITCH_WIDTH * 0.34), 0.0, 1.0)) if (team_has_ball and own_ball_x > PITCH_WIDTH * 0.52) else 0.0
	var eff_def_instr: float = -10.0 if (t.defense_line == TacticsConfig.LineInstruction.DROP_DEEP and team_has_ball and own_ball_x > PITCH_WIDTH * 0.55) else def_instr
	var def_from_own: float = lerpf(162.0, 392.0, ball_ratio) + ment_mod + eff_def_instr + phase_push * 0.75 + attack_squeeze
	var hard_floor: float = 118.0 if own_ball_x < 215.0 else (265.0 if (team_has_ball and own_ball_x > 520.0) else 162.0)
	def_from_own = clampf(def_from_own, hard_floor, 445.0)

	var mid_from_own: float = clampf(def_from_own + 148.0 + mid_instr * 0.6, 275.0, 685.0)
	var att_from_own: float = clampf(mid_from_own + 142.0 + att_instr * 0.6 + (24.0 if team_has_ball else -10.0), 425.0, 825.0)
	return Vector3(def_from_own, mid_from_own, att_from_own) if is_home else Vector3(PITCH_WIDTH - def_from_own, PITCH_WIDTH - mid_from_own, PITCH_WIDTH - att_from_own)


func _assign_roles_for_tick(is_loose_ball: bool, loose_target: Vector2) -> void:
	var focus: Vector2 = loose_target if is_loose_ball else ball_pos
	_home_presser = _find_nearest_outfield(true, focus, null)
	_home_cover = _find_nearest_outfield(true, focus, _home_presser)
	_away_presser = _find_nearest_outfield(false, focus, null)
	_away_cover = _find_nearest_outfield(false, focus, _away_presser)
	_support_offsets.clear()

	if ball_owner != null:
		var owner_home: bool = ball_owner.is_home
		var dir_sign: float = 1.0 if owner_home else -1.0
		var mates: Array[MatchAgent] = []
		for a in agents:
			if not a.sent_off and a.is_home == owner_home and a != ball_owner and a.slot_role != CharacterEnums.PlayerPosition.GK:
				mates.append(a)
		var owner_pos: Vector2 = ball_owner.position
		mates.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool:
			return x.position.distance_squared_to(owner_pos) < y.position.distance_squared_to(owner_pos)
		)
		if mates.size() >= 1:
			_support_offsets[mates[0]] = Vector2(108.0 * dir_sign, -98.0 if owner_pos.y > GOAL_CENTER_Y else 98.0)
		if mates.size() >= 2:
			_support_offsets[mates[1]] = Vector2(72.0 * dir_sign, 102.0 if owner_pos.y > GOAL_CENTER_Y else -102.0)


func _update_agents(dt: float) -> void:
	if _corner_flight_timer > 0.0:
		_corner_flight_timer = maxf(0.0, _corner_flight_timer - dt)
		if ball_owner != null or shot_in_flight:
			_corner_flight_timer = 0.0
	if _throw_flight_timer > 0.0:
		_throw_flight_timer = maxf(0.0, _throw_flight_timer - dt)
		if ball_owner != null or shot_in_flight:
			_throw_flight_timer = 0.0
			_throw_target_agent = null
	var corner_active: bool = _corner_flight_timer > 0.0 and ball_owner == null
	var is_loose: bool = ball_owner == null
	var loose_target: Vector2 = _corner_drop_zone if corner_active else _clamp_ball(ball_pos + ball_vel * 0.16)
	_assign_roles_for_tick(is_loose, loose_target)

	var home_lines: Vector3 = _compute_team_lines(true, home_tactics, ball_owner != null and ball_owner.is_home)
	var away_lines: Vector3 = _compute_team_lines(false, away_tactics, ball_owner != null and not ball_owner.is_home)
	var RS := PlayerRoleCatalog.Style
	var P := CharacterEnums.PlayerPosition

	for a in agents:
		if a.sent_off:
			continue
		if a.action_cooldown > 0.0: a.action_cooldown = maxf(0.0, a.action_cooldown - dt)
		if a.kick_anim_timer > 0.0: a.kick_anim_timer = maxf(0.0, a.kick_anim_timer - dt)

		var tactics: TacticsConfig = home_tactics if a.is_home else away_tactics
		var opp_tactics: TacticsConfig = away_tactics if a.is_home else home_tactics
		var team_has_ball: bool = ball_owner != null and ball_owner.is_home == a.is_home
		var style_mod: float = TacticsConfig.get_style_matchup_modifier(tactics.style, opp_tactics.style)

		if ball_owner == a:
			a.dribble_time += dt
			_handle_ball_carrier(a, tactics, style_mod, dt)
			continue

		a.dribble_time = 0.0
		var is_presser: bool = a == _home_presser or a == _away_presser
		var is_cover: bool = a == _home_cover or a == _away_cover
		var lines: Vector3 = home_lines if a.is_home else away_lines
		var target: Vector2
		if corner_active:
			target = _compute_corner_flight_target(a)
		elif _throw_flight_timer > 0.0 and a == _throw_target_agent:
			target = _clamp_to_pitch(_throw_drop_zone.lerp(ball_pos, 0.30))
		else:
			target = _compute_agent_target(a, tactics, lines, team_has_ball, is_loose, is_presser, is_cover, loose_target)

		var to_target: Vector2 = target - a.position
		var dist: float = to_target.length()
		var base_speed: float = (128.0 + a.effective_stat(a.player.gk_speed) * 0.72) if a.slot_role == P.GK else (162.0 + a.effective_stat(a.player.pace) * 0.82)
		if a.role_style == RS.TARGET_MAN: base_speed *= 0.92
		elif a.role_style == RS.BALL_PLAYING_DEF and not team_has_ball: base_speed *= 0.94
		elif a.role_style == RS.PRESSING_FORWARD and not team_has_ball: base_speed *= 1.14
		elif a.role_style == RS.BALL_WINNER and not team_has_ball: base_speed *= 1.12

		if is_presser and (not team_has_ball or is_loose):
			base_speed *= 1.14 if is_loose else lerpf(0.95, 1.14, float(tactics.pressing) / 100.0)
		var speed: float = base_speed * lerpf(0.92, 1.14, float(tactics.tempo) / 100.0)

		if dist > 3.0:
			var dir: Vector2 = to_target / dist
			a.velocity = a.velocity.lerp(dir * speed, clampf(dt * 9.0, 0.0, 1.0))
			a.position += a.velocity * dt
			var role_mult: float = 0.22 if a.slot_role == P.GK else (1.18 if a.slot_role == P.MID else (1.08 if a.slot_role == P.ATT else 0.94))
			var s_mult: float = 1.0
			match a.role_style:
				RS.BOX_TO_BOX: s_mult = 1.16
				RS.PRESSING_FORWARD: s_mult = 1.18
				RS.WING_BACK: s_mult = 1.14
				RS.BALL_WINNER: s_mult = 1.10
				RS.ANCHOR_MID: s_mult = 0.84
				RS.POACHER: s_mult = 0.86
				RS.COVER_DEFENDER: s_mult = 0.88
			var drain: float = (0.28 + float(tactics.pressing + tactics.tempo) * 0.0022) * role_mult * s_mult * dt
			if is_agent_captain(a) and match_minute >= 75:
				drain *= 0.80
			a.stamina = maxf(24.0, a.stamina - drain)
		else:
			a.velocity *= 0.80
			var rec_rate: float = 0.09 if (is_agent_captain(a) and match_minute >= 75) else 0.06
			a.stamina = minf(100.0, a.stamina + rec_rate * dt)

		a.position = _clamp_to_pitch(a.position)

		if ball_owner != null and ball_owner.is_home != a.is_home and a.action_cooldown <= 0.0:
			if not (gk_holding_ball and ball_owner.slot_role == P.GK):
				var reach: float = 32.0 if a.slot_role == P.GK else 27.0
				if a.position.distance_to(ball_owner.position) < reach:
					_try_tackle(a, ball_owner, tactics, 1.0)
		elif ball_owner == null and a.action_cooldown <= 0.0 and not corner_active:
			# Hard anti-self-pass rule for throw-ins
			if a == _throw_in_taker:
				continue
			var max_h: float = 28.0 if a.slot_role == P.GK else 14.0
			if ball_height <= max_h:
				var pickup_r: float = (42.0 if shot_in_flight else 32.0) if a.slot_role == P.GK else 22.0
				if a.position.distance_to(ball_pos) < pickup_r:
					_try_claim_loose_ball(a, 1.0)

	# Aerial header / volley / GK claim contest when a crossed corner drops into the box
	if corner_active and ball_owner == null and ball_height <= 26.0 and ball_vz <= 40.0:
		_try_resolve_corner_aerial_duel()

	# Anti-cluster spacing
	for i in range(agents.size()):
		if agents[i].sent_off: continue
		for j in range(i + 1, agents.size()):
			if agents[j].sent_off: continue
			var same_team: bool = agents[i].is_home == agents[j].is_home
			var carrier_duel: bool = not same_team and (ball_owner == agents[i] or ball_owner == agents[j])
			var min_sep: float = (34.0 if corner_active else 44.0) if same_team else (22.0 if (carrier_duel or corner_active) else 27.0)
			var delta_p: Vector2 = agents[j].position - agents[i].position
			var d: float = delta_p.length()
			if d > 0.1 and d < min_sep:
				var push: Vector2 = (delta_p / d) * (min_sep - d) * 0.30
				agents[i].position = _clamp_to_pitch(agents[i].position - push)
				agents[j].position = _clamp_to_pitch(agents[j].position + push)


func _compute_corner_flight_target(a: MatchAgent) -> Vector2:
	var P := CharacterEnums.PlayerPosition
	var dir_s: float = 1.0 if _corner_attacking_home else -1.0
	var drop: Vector2 = _corner_drop_zone
	if a.is_home == _corner_attacking_home:
		if a == _corner_taker_agent:
			# Taker stays near wing/edge ready for a short recycle instead of running into the 6-yard box
			return _clamp_to_pitch(set_piece_spot + Vector2(-46.0 * dir_s, 34.0 if set_piece_spot.y < PITCH_HEIGHT * 0.5 else -34.0))
		if a == _corner_target_agent:
			# Primary target surges aggressively to meet the cross
			return _clamp_to_pitch(drop.lerp(ball_pos, 0.25))
		if _corner_box_attackers.has(a):
			# Secondary box runners attack spread near/far/rebound lanes so the box stays readable
			var lane_idx: int = _corner_box_attackers.find(a)
			var y_off: float = -48.0 if lane_idx % 2 == 0 else 48.0
			var x_off: float = -18.0 * dir_s if lane_idx >= 2 else 8.0 * dir_s
			return _clamp_to_pitch(drop + Vector2(x_off, y_off))
		if a.slot_role == P.GK:
			return Vector2(44.0 if a.is_home else PITCH_WIDTH - 44.0, GOAL_CENTER_Y)
		# Edge-of-box lurker & rest defense hold their corner stations for rebounds / counter cover
		if _set_piece_targets.has(a):
			return _set_piece_targets[a] as Vector2
		return a.position
	else:
		# Defending team
		if a.slot_role == P.GK:
			var dist_from_goal: float = (PITCH_WIDTH - drop.x) if _corner_attacking_home else drop.x
			if dist_from_goal < 78.0:
				# Keeper comes out proactively to claim/punch balls dropped into the 6-yard corridor
				return _clamp_to_pitch(drop + Vector2(6.0 * dir_s, 0.0))
			return Vector2(PITCH_WIDTH - 42.0 if _corner_attacking_home else 42.0, clampf(drop.y, GOAL_CENTER_Y - 38.0, GOAL_CENTER_Y + 38.0))
		# Only the closest defending outfielder converges tightly on the drop zone; others hold their marks/zones
		if a == _away_presser or a == _home_presser:
			return _clamp_to_pitch(drop + Vector2(12.0 * dir_s, 0.0))
		if _set_piece_targets.has(a):
			return (_set_piece_targets[a] as Vector2).lerp(drop + Vector2(14.0 * dir_s, 0.0), 0.35)
		return _clamp_to_pitch(drop + Vector2(22.0 * dir_s, 0.0))


func _try_resolve_corner_aerial_duel() -> void:
	var P := CharacterEnums.PlayerPosition
	var RS := PlayerRoleCatalog.Style
	var dir_s: float = 1.0 if _corner_attacking_home else -1.0
	var dist_from_goal: float = (PITCH_WIDTH - ball_pos.x) if _corner_attacking_home else ball_pos.x

	var best_agent: MatchAgent = null
	var best_power: float = -999.0
	var nearest_def_dist: float = 999.0

	for a in agents:
		if a.sent_off or a == _corner_taker_agent:
			continue
		var d: float = a.position.distance_to(ball_pos)
		var is_def_gk: bool = a.is_home != _corner_attacking_home and a.slot_role == P.GK
		var reach: float = 44.0 if is_def_gk else 38.0
		if is_def_gk and dist_from_goal > 86.0:
			continue
		if d > reach:
			continue
		if a.is_home != _corner_attacking_home and d < nearest_def_dist:
			nearest_def_dist = d

		var power: float = 0.0
		if is_def_gk:
			# GK strong right inside the 6-yard box, weaker further out at the penalty spot
			var zone_bonus: float = lerpf(16.0, -14.0, clampf((dist_from_goal - 42.0) / 44.0, 0.0, 1.0))
			power = a.effective_stat(a.player.handling) * 0.45 + a.effective_stat(a.player.positioning) * 0.35 + a.effective_stat(a.player.physical) * 0.20 + zone_bonus + _rng.next_range(-10.0, 10.0)
		else:
			power = a.effective_stat(a.player.physical) * 0.50 + a.effective_stat(a.player.overall) * 0.30 + (1.0 - d / reach) * 14.0 + _rng.next_range(-12.0, 12.0)
			if a.role_style == RS.TARGET_MAN: power += 12.0
			elif a.role_style == RS.STOPPER: power += 10.0
			elif a.role_style == RS.POACHER or a.role_style == RS.COVER_DEFENDER: power += 7.0
			if a == _corner_target_agent: power += 5.0
			# Slight attacking momentum advantage on well-timed runs
			if a.is_home == _corner_attacking_home: power += 3.5

		if power > best_power:
			best_power = power
			best_agent = a

	if best_agent == null:
		return

	_corner_flight_timer = 0.0
	_ball_curve = Vector2.ZERO
	best_agent.kick_anim_timer = 0.34

	if best_agent.is_home != _corner_attacking_home and best_agent.slot_role == P.GK:
		# Defending GK wins the aerial claim or punch
		last_touch_home = best_agent.is_home
		last_touch_agent = best_agent
		last_passer = null
		shot_in_flight = false
		if dist_from_goal < 62.0 and _rng.chance(0.58):
			_set_gk_hold_in_hands(best_agent)
			best_agent.action_cooldown = 0.35
			pitch_callout.emit(best_agent.position + Vector2(0, -34), "CLAIMED!", Color.html("#67E8F9"))
			commentary_logged.emit("%s %s rises highest to claim the corner!" % [formatted_clock, best_agent.player.display_name])
			sound_triggered.emit(MatchSoundKind.SAVE)
		else:
			ball_owner = null
			ball_height = maxf(ball_height, 10.0)
			ball_vz = 72.0
			var punch_dir := Vector2(-dir_s, _rng.next_range(-0.55, 0.55)).normalized()
			ball_vel = punch_dir * _rng.next_range(240.0, 325.0)
			best_agent.action_cooldown = 0.45
			pitch_callout.emit(best_agent.position + Vector2(0, -34), "PUNCHED!", Color.html("#67E8F9"))
			commentary_logged.emit("%s %s punches the corner clear!" % [formatted_clock, best_agent.player.display_name])
			sound_triggered.emit(MatchSoundKind.PARRY)
	elif best_agent.is_home == _corner_attacking_home:
		# Attacking player meets the corner with a header or first-time volley!
		var is_header: bool = ball_height >= 8.0
		var goal_x: float = PITCH_WIDTH - 14.0 if _corner_attacking_home else 14.0
		var aim_y: float = GOAL_CENTER_Y + _rng.next_range(-GOAL_HALF_WIDTH * 0.88, GOAL_HALF_WIDTH * 0.88)
		var under_p: bool = nearest_def_dist < 28.0
		var aerial_bonus: float = 1.04 if best_agent.role_style in [RS.TARGET_MAN, RS.POACHER] else 0.98
		last_passer = _corner_taker_agent
		_take_shot(best_agent, Vector2(goal_x, aim_y), aerial_bonus, under_p, ShotType.HEADER if is_header else ShotType.VOLLEY)
		ball_height = clampf(ball_height, 4.0, 18.0)
		ball_vz = 32.0 if is_header else 44.0
	else:
		# Defending outfielder heads the corner clear
		ball_owner = null
		shot_in_flight = false
		last_touch_home = best_agent.is_home
		last_touch_agent = best_agent
		last_passer = null
		if best_agent.is_home: stats.home_interceptions += 1
		else: stats.away_interceptions += 1
		best_agent.match_interceptions += 1
		ball_height = maxf(ball_height, 10.0)
		ball_vz = 84.0
		var clear_dir := Vector2(-dir_s, _rng.next_range(-0.62, 0.62)).normalized()
		ball_vel = clear_dir * _rng.next_range(265.0, 365.0)
		best_agent.action_cooldown = 0.40
		pitch_callout.emit(best_agent.position + Vector2(0, -34), "CLEARED!", Color.html("#CBD5E1"))
		commentary_logged.emit("%s %s heads the corner clear!" % [formatted_clock, best_agent.player.display_name])
		sound_triggered.emit(MatchSoundKind.PASS)


func _compute_agent_target(
	a: MatchAgent,
	t: TacticsConfig,
	lines: Vector3,
	team_has_ball: bool,
	is_loose: bool,
	is_presser: bool,
	is_cover: bool,
	loose_target: Vector2
) -> Vector2:
	var P := CharacterEnums.PlayerPosition
	var RS := PlayerRoleCatalog.Style
	var KS := TacticsConfig.KeeperStyle

	if a.slot_role == P.GK:
		var ks: int = _get_team_keeper_style(a.is_home)
		var sweep_x: float = 92.0 if ks == KS.SHOT_STOPPER else (222.0 if ks == KS.SWEEPER_KEEPER else (150.0 if ks == KS.BALL_PLAYING else 134.0))
		var sweep_y: float = 168.0 if ks == KS.SWEEPER_KEEPER else 120.0
		var in_box: bool = (ball_pos.x < sweep_x if a.is_home else ball_pos.x > PITCH_WIDTH - sweep_x) and absf(ball_pos.y - GOAL_CENTER_Y) < sweep_y
		if is_loose and in_box and not shot_in_flight:
			return _clamp_to_pitch(ball_pos)
		var own_ball_r: float = clampf((ball_pos.x if a.is_home else PITCH_WIDTH - ball_pos.x) / PITCH_WIDTH, 0.0, 1.0)
		var gk_dist: float = 34.0
		if ks == KS.SWEEPER_KEEPER:
			gk_dist = lerpf(54.0, 122.0, own_ball_r) if team_has_ball else lerpf(42.0, 84.0, own_ball_r)
		elif ks == KS.BALL_PLAYING:
			gk_dist = lerpf(48.0, 86.0, own_ball_r) if team_has_ball else lerpf(40.0, 58.0, own_ball_r)
		var gk_x: float = gk_dist if a.is_home else (PITCH_WIDTH - gk_dist)
		var y_fac: float = 0.36 if ks == KS.SHOT_STOPPER else (0.56 if ks == KS.SWEEPER_KEEPER else 0.52)
		var max_sy: float = GOAL_HALF_WIDTH + 14.0 if ks == KS.SWEEPER_KEEPER else (GOAL_HALF_WIDTH + 8.0 if ks == KS.BALL_PLAYING else GOAL_HALF_WIDTH - 12.0)
		var rel_y: float = clampf((ball_pos.y - GOAL_CENTER_Y) * y_fac, -max_sy, max_sy)
		if ks == KS.BALL_PLAYING and team_has_ball and ball_owner != null and ball_owner.slot_role == P.DEF:
			rel_y = clampf(lerpf(rel_y, (ball_owner.position.y - GOAL_CENTER_Y) * 0.55, 0.45), -max_sy, max_sy)
		return Vector2(gk_x, GOAL_CENTER_Y + rel_y)

	if is_loose and is_presser:
		return loose_target
	if not team_has_ball and not is_loose and is_presser and ball_owner != null:
		if gk_holding_ball and ball_owner.slot_role == P.GK:
			# Respect the keeper holding the ball in hands — hold a 54px buffer outside the box
			var away_dir: Vector2 = (a.position - ball_owner.position)
			if away_dir.length() < 1.0:
				away_dir = Vector2(-1.0 if ball_owner.is_home else 1.0, 0.0)
			return _clamp_to_pitch(ball_owner.position + away_dir.normalized() * 56.0)
		return ball_owner.position
	if not team_has_ball and not is_loose and is_cover and ball_owner != null:
		var own_goal := Vector2(40.0 if a.is_home else PITCH_WIDTH - 40.0, GOAL_CENTER_Y)
		var cover_spot: Vector2 = ball_owner.position + (own_goal - ball_owner.position).normalized() * 68.0
		var safe_x: float = maxf(cover_spot.x, 118.0) if a.is_home else minf(cover_spot.x, PITCH_WIDTH - 118.0)
		return Vector2(safe_x, clampf(cover_spot.y, 52.0, PITCH_HEIGHT - 52.0))

	var in_opp_third: bool = ball_pos.x > PITCH_WIDTH - 310.0 if a.is_home else ball_pos.x < 310.0
	var crashes_box: bool = a.role_style in [RS.POACHER, RS.TARGET_MAN, RS.INSIDE_FORWARD, RS.PRESSING_FORWARD, RS.BOX_TO_BOX, RS.ATTACKING_MID]
	if team_has_ball and in_opp_third and ball_owner != null and crashes_box and a.role_style != RS.FALSE_NINE:
		var box_x: float = PITCH_WIDTH - 118.0 if a.is_home else 118.0
		var off_x: float = _get_offside_line_x(a.is_home)
		var iq: float = (a.effective_stat(a.player.pace) + a.effective_stat(a.player.shooting)) * 0.5
		var hold_m: float = lerpf(-12.0, 2.0, clampf((iq - 55.0) / 38.0, 0.0, 1.0))
		if a.role_style == RS.POACHER:
			hold_m -= 4.0
		var safe_run_x: float = minf(box_x, maxf(ball_pos.x, off_x - hold_m)) if a.is_home else maxf(box_x, minf(ball_pos.x, off_x + hold_m))
		var b_side: float = 1.0 if ball_owner.position.y >= GOAL_CENTER_Y else -1.0
		var a_side: float = 1.0 if a.anchor_y_ratio >= 0.5 else -1.0
		var crash_y: float = GOAL_CENTER_Y + _rng.next_range(-12.0, 12.0) if a.role_style == RS.TARGET_MAN else (
			GOAL_CENTER_Y + b_side * (42.0 if a.role_style == RS.INSIDE_FORWARD else 28.0) if a_side == b_side
			else GOAL_CENTER_Y - b_side * 44.0
		)
		return Vector2(clampf(safe_run_x, 118.0, PITCH_WIDTH - 118.0), clampf(crash_y, 82.0, PITCH_HEIGHT - 82.0))

	if team_has_ball and ball_owner != null and _support_offsets.has(a):
		var sup: Vector2 = ball_owner.position + (_support_offsets[a] as Vector2)
		var off_x2: float = _get_offside_line_x(a.is_home)
		var max_ax: float = maxf(ball_pos.x, off_x2 - 8.0) if a.is_home else (PITCH_WIDTH - 115.0)
		var min_ax: float = 115.0 if a.is_home else minf(ball_pos.x, off_x2 + 8.0)
		return Vector2(clampf(sup.x, maxf(115.0, min_ax), minf(PITCH_WIDTH - 115.0, max_ax)), clampf(sup.y, 56.0, PITCH_HEIGHT - 56.0))

	var dir_s: float = 1.0 if a.is_home else -1.0
	var line_x: float = lines.x if a.slot_role == P.DEF else (lines.y if a.slot_role == P.MID else lines.z)
	var role_shift: float = 0.0
	match a.role_style:
		RS.STOPPER: role_shift = 18.0 if team_has_ball else 42.0
		RS.COVER_DEFENDER: role_shift = -34.0
		RS.BALL_PLAYING_DEF: role_shift = -20.0 if team_has_ball else -6.0
		RS.WING_BACK: role_shift = 95.0 if team_has_ball else 8.0
		RS.LIBERO: role_shift = 68.0 if team_has_ball else -8.0
		RS.ANCHOR_MID: role_shift = -62.0
		RS.BOX_TO_BOX: role_shift = 92.0 if team_has_ball else -55.0
		RS.DEEP_PLAYMAKER: role_shift = -30.0 if team_has_ball else -18.0
		RS.BALL_WINNER: role_shift = -12.0 if team_has_ball else 26.0
		RS.ATTACKING_MID: role_shift = 76.0 if team_has_ball else 52.0
		RS.POACHER: role_shift = 32.0
		RS.TARGET_MAN: role_shift = 12.0 if team_has_ball else 18.0
		RS.FALSE_NINE: role_shift = -85.0 if team_has_ball else -28.0
		RS.INSIDE_FORWARD: role_shift = 24.0 if team_has_ball else 10.0
		RS.PRESSING_FORWARD: role_shift = 8.0 if team_has_ball else 46.0
	line_x += role_shift * dir_s

	if team_has_ball and a.slot_role != P.DEF:
		var off_x3: float = _get_offside_line_x(a.is_home)
		if a.is_home:
			line_x = minf(line_x, maxf(ball_pos.x, off_x3 - 10.0))
		else:
			line_x = maxf(line_x, minf(ball_pos.x, off_x3 + 10.0))

	var wing_spread: float = (-36.0 if a.anchor_y_ratio < 0.5 else 36.0) if (t.style == TacticsConfig.PlayStyle.WING_PLAY and a.slot_role != P.DEF) else 0.0
	if a.role_style == RS.WING_BACK and team_has_ball:
		wing_spread += -38.0 if a.anchor_y_ratio < 0.5 else 38.0
	elif a.role_style == RS.INSIDE_FORWARD and team_has_ball:
		wing_spread += -48.0 if a.anchor_y_ratio < 0.5 else 48.0

	var base_y: float = lerpf(58.0, PITCH_HEIGHT - 58.0, a.anchor_y_ratio)
	if a.role_style == RS.LIBERO or a.role_style == RS.TARGET_MAN:
		base_y = lerpf(base_y, GOAL_CENTER_Y, 0.58)
	var target_y: float = base_y + (ball_pos.y - GOAL_CENTER_Y) * 0.24 + wing_spread
	return Vector2(clampf(line_x, 118.0, PITCH_WIDTH - 118.0), clampf(target_y, 48.0, PITCH_HEIGHT - 48.0))


func _handle_ball_carrier(carrier: MatchAgent, t: TacticsConfig, bonus: float, dt: float) -> void:
	var target_goal_x: float = PITCH_WIDTH - 18.0 if carrier.is_home else 18.0
	var dir_s: float = 1.0 if carrier.is_home else -1.0
	var dist_to_goal: float = carrier.position.distance_to(Vector2(target_goal_x, GOAL_CENTER_Y))

	var goal_aim := Vector2(target_goal_x, lerpf(GOAL_CENTER_Y, carrier.position.y, 0.25))
	var drive_dir: Vector2 = (goal_aim - carrier.position).normalized()
	var nearest_opp: MatchAgent = _find_nearest_opponent(carrier)
	var opp_dist: float = carrier.position.distance_to(nearest_opp.position) if nearest_opp != null else 999.0
	if nearest_opp != null and opp_dist < 85.0:
		drive_dir = (drive_dir + (carrier.position - nearest_opp.position).normalized() * 0.45).normalized()

	var RS := PlayerRoleCatalog.Style
	var P := CharacterEnums.PlayerPosition

	if carrier.slot_role == P.GK and gk_holding_ball:
		# Keeper holds the ball securely in hands, trotting calmly toward the edge of the box
		var box_edge_x: float = 108.0 if carrier.is_home else (PITCH_WIDTH - 108.0)
		var box_tgt := Vector2(box_edge_x, clampf(carrier.position.y, GOAL_CENTER_Y - 78.0, GOAL_CENTER_Y + 78.0))
		var to_edge: Vector2 = box_tgt - carrier.position
		if to_edge.length() > 6.0:
			carrier.velocity = carrier.velocity.lerp(to_edge.normalized() * 72.0, clampf(dt * 7.0, 0.0, 1.0))
			carrier.position += carrier.velocity * dt
		else:
			carrier.velocity *= 0.80
		# Keep strictly inside own penalty area while holding in hands
		var min_bx: float = 28.0 if carrier.is_home else (PITCH_WIDTH - 128.0)
		var max_bx: float = 128.0 if carrier.is_home else (PITCH_WIDTH - 28.0)
		carrier.position = Vector2(clampf(carrier.position.x, min_bx, max_bx), clampf(carrier.position.y, GOAL_CENTER_Y - 96.0, GOAL_CENTER_Y + 96.0))
		ball_pos = _clamp_ball(carrier.position + Vector2(dir_s * 5.0, 0.0))
		ball_vel = carrier.velocity
		ball_height = 10.5
		ball_vz = 0.0
		last_touch_home = carrier.is_home
		last_touch_agent = carrier
		_gk_hold_timer = maxf(0.0, _gk_hold_timer - dt)
		if _gk_hold_timer <= 0.0 and carrier.action_cooldown <= 0.0:
			_distribute_from_gk_hands(carrier, t, bonus)
		return

	var dribble_speed: float = (146.0 + carrier.effective_stat(carrier.player.dribbling) * 0.62) * bonus
	if carrier.role_style == RS.INSIDE_FORWARD: dribble_speed *= 1.10
	elif carrier.role_style == RS.TARGET_MAN: dribble_speed *= 0.90
	carrier.velocity = carrier.velocity.lerp(drive_dir * dribble_speed, clampf(dt * 8.0, 0.0, 1.0))
	carrier.position = _clamp_to_pitch(carrier.position + carrier.velocity * dt)
	if carrier.slot_role != P.GK:
		carrier.stamina = maxf(24.0, carrier.stamina - 0.38 * dt)
	ball_pos = _clamp_ball(carrier.position + drive_dir * 14.0)
	ball_vel = carrier.velocity
	last_touch_home = carrier.is_home
	last_touch_agent = carrier

	if carrier.action_cooldown > 0.0:
		return

	if carrier.slot_role == P.GK:
		var ks: int = _get_team_keeper_style(carrier.is_home)
		var hold_t: float = 0.26 if ks == TacticsConfig.KeeperStyle.BALL_PLAYING else (0.30 if ks == TacticsConfig.KeeperStyle.SWEEPER_KEEPER else 0.40)
		if carrier.dribble_time > hold_t:
			var is_lb: bool = t.style == TacticsConfig.PlayStyle.LONG_BALL
			var long_c: float = 0.54 if (ks == TacticsConfig.KeeperStyle.SHOT_STOPPER and is_lb) else (0.28 if ks == TacticsConfig.KeeperStyle.SHOT_STOPPER else (0.14 if (ks == TacticsConfig.KeeperStyle.BALL_PLAYING and is_lb) else (0.02 if ks == TacticsConfig.KeeperStyle.BALL_PLAYING else (0.34 if is_lb else 0.07))))
			_pass_to_best_teammate(carrier, t, bonus, _rng.chance(long_c))
		return

	var shoot_range: float = 295.0 if t.style == TacticsConfig.PlayStyle.SHOOT_ON_SIGHT else 235.0
	if carrier.role_style == RS.ATTACKING_MID or carrier.role_style == RS.POACHER:
		shoot_range += 24.0
	var in_box: bool = dist_to_goal < 148.0
	var tight_byline: bool = (carrier.position.x > PITCH_WIDTH - 165.0 if carrier.is_home else carrier.position.x < 165.0) and absf(carrier.position.y - GOAL_CENTER_Y) > 90.0

	if tight_byline and carrier.dribble_time > 0.25 and _try_play_cutback_pass(carrier):
		return

	if dist_to_goal < shoot_range and not tight_byline:
		var close: float = 1.0 - dist_to_goal / shoot_range
		var shot_rate: float = (1.05 + close * 0.95) if in_box else (0.24 + close * 0.56)
		if t.style == TacticsConfig.PlayStyle.SHOOT_ON_SIGHT: shot_rate *= 1.30
		match carrier.role_style:
			RS.POACHER: shot_rate *= 1.55
			RS.ATTACKING_MID: shot_rate *= 1.45
			RS.INSIDE_FORWARD: shot_rate *= 1.30
			RS.FALSE_NINE: shot_rate *= 0.72
			RS.ANCHOR_MID: shot_rate *= 0.55
			RS.DEEP_PLAYMAKER: shot_rate *= 0.78
		if _chance_per_second(shot_rate, dt):
			var stype: int = _choose_shot_type(carrier, dist_to_goal, t, opp_dist < 44.0)
			var aim_pt: Vector2 = _choose_shot_aim(carrier, target_goal_x, stype, opp_dist < 44.0)
			_take_shot(carrier, aim_pt, bonus, opp_dist < 44.0, stype)
			return

	if in_box:
		var max_hold: float = 0.90 if carrier.role_style == RS.POACHER else 1.55
		if carrier.dribble_time > max_hold or opp_dist < 34.0:
			var stype2: int = _choose_shot_type(carrier, dist_to_goal, t, opp_dist < 44.0)
			var aim_pt2: Vector2 = _choose_shot_aim(carrier, target_goal_x, stype2, opp_dist < 44.0)
			_take_shot(carrier, aim_pt2, bonus, opp_dist < 44.0, stype2)
		return

	var nearby_opps: int = 0
	var opp_in_front: bool = false
	for o in agents:
		if not o.sent_off and o.is_home != carrier.is_home:
			var od: float = o.position.distance_to(carrier.position)
			if od < 58.0:
				nearby_opps += 1
			if o.slot_role != P.GK and od < 88.0:
				var ahead_x: float = (o.position.x - carrier.position.x) * dir_s
				if ahead_x > -8.0 and absf(o.position.y - carrier.position.y) < 52.0:
					opp_in_front = true

	# Breakaway / clear run at goal: keep driving into the box instead of randomly passing backwards!
	var in_att_third: bool = dist_to_goal < 340.0
	if in_att_third and not opp_in_front and nearby_opps == 0 and carrier.slot_role in [P.ATT, P.MID]:
		return

	var pass_rate: float = 1.30 if t.style == TacticsConfig.PlayStyle.PASSING_GAME else (1.12 if t.style == TacticsConfig.PlayStyle.LONG_BALL else (1.16 if t.style == TacticsConfig.PlayStyle.COUNTER_ATTACK else 0.98))
	if in_att_third and not opp_in_front:
		pass_rate *= 0.35
	match carrier.role_style:
		RS.DEEP_PLAYMAKER: pass_rate *= 1.65
		RS.FALSE_NINE: pass_rate *= 1.40
		RS.BALL_PLAYING_DEF: pass_rate *= 1.32
		RS.TARGET_MAN: pass_rate *= 1.25
		RS.INSIDE_FORWARD: pass_rate *= 0.78
		RS.POACHER: pass_rate *= 0.65
	pass_rate *= lerpf(0.80, 1.30, float(t.tempo) / 100.0)
	if nearby_opps >= 2: pass_rate *= 2.80
	elif opp_dist < 65.0: pass_rate *= 1.80

	var max_drib: float = 3.2 if carrier.role_style == RS.TARGET_MAN else 2.6
	var forced_pass: bool = carrier.dribble_time > max_drib and (carrier.position.x - PITCH_WIDTH * 0.5) * dir_s < 180.0
	if forced_pass or _chance_per_second(pass_rate, dt):
		var try_loft: bool = (t.style == TacticsConfig.PlayStyle.LONG_BALL and _rng.chance(0.24)) or (carrier.role_style == RS.LIBERO and _rng.chance(0.18)) or (carrier.slot_role == P.DEF and carrier.role_style != RS.BALL_PLAYING_DEF and _rng.chance(0.05))
		_pass_to_best_teammate(carrier, t, bonus, try_loft)


func _launch_lofted_ball(passer: MatchAgent, aim: Vector2, scatter: float, apex_vz: float, callout: String, offside_receiver: MatchAgent = null) -> void:
	var dir: Vector2 = (aim - passer.position).normalized().rotated(_rng.next_range(-scatter, scatter))
	var dist: float = passer.position.distance_to(aim)
	var flight_t: float = maxf(0.45, (2.0 * apex_vz) / BALL_GRAVITY)
	var spd: float = clampf(dist / flight_t * 1.08, 260.0, 560.0)
	ball_owner = null
	shot_in_flight = false
	ball_height = 2.0
	ball_vz = apex_vz
	ball_vel = dir * spd
	last_passer = passer
	last_touch_agent = passer
	last_touch_home = passer.is_home
	passer.action_cooldown = 0.50
	passer.kick_anim_timer = 0.28
	passer.dribble_time = 0.0
	if offside_receiver != null:
		_evaluate_offside_at_pass(passer, offside_receiver)
	else:
		_offside_flag_active = false
		_offside_flagged_receiver = null
	if passer.is_home:
		stats.home_passes += 1; stats.home_long_balls += 1
	else:
		stats.away_passes += 1; stats.away_long_balls += 1
	if passer.slot_role == CharacterEnums.PlayerPosition.GK:
		stats.gk_long_balls += 1
	passer.match_passes += 1
	if not callout.is_empty():
		pitch_callout.emit(passer.position + Vector2(0, -34), callout, Color.html("#93C5FD"))
	sound_triggered.emit(MatchSoundKind.LONG_KICK)


func _try_play_cutback_pass(carrier: MatchAgent) -> bool:
	var box_x: float = PITCH_WIDTH - 135.0 if carrier.is_home else 135.0
	var box_pt := Vector2(box_x, GOAL_CENTER_Y)
	var receiver: MatchAgent = null
	var best_d: float = 99999.0
	for a in agents:
		if a.sent_off or a.is_home != carrier.is_home or a == carrier or a.slot_role == CharacterEnums.PlayerPosition.GK:
			continue
		if _is_agent_offside(carrier.is_home, a.position, ball_pos):
			continue
		if absf(a.position.x - box_x) < 120.0 and absf(a.position.y - GOAL_CENTER_Y) < 92.0:
			var d: float = a.position.distance_to(box_pt)
			if d < best_d:
				best_d = d
				receiver = a
	if receiver == null or _compute_lane_block_risk(carrier, receiver) > 0.72:
		return false
	_play_ground_pass(carrier, receiver, 0.045, "CUTBACK!")
	if _rng.chance(0.55):
		commentary_logged.emit("%d' %s pulls it back for %s!" % [match_minute, carrier.player.display_name, _surname(receiver.player.display_name)])
	return true


func _compute_lane_block_risk(passer: MatchAgent, receiver: MatchAgent) -> float:
	var a: Vector2 = passer.position
	var ab: Vector2 = receiver.position - a
	var len_sq: float = ab.length_squared()
	if len_sq < 1.0:
		return 0.0
	var worst: float = 0.0
	for opp in agents:
		if opp.sent_off or opp.is_home == passer.is_home:
			continue
		var proj: float = clampf((opp.position - a).dot(ab) / len_sq, 0.0, 1.0)
		if proj < 0.08 or proj > 0.92:
			continue
		var perp_d: float = opp.position.distance_to(a + ab * proj)
		if perp_d < 34.0:
			worst = maxf(worst, 1.0 - (perp_d / 34.0))
	return worst


func _pass_to_best_teammate(carrier: MatchAgent, t: TacticsConfig, bonus: float, force_loft: bool = false) -> void:
	var P := CharacterEnums.PlayerPosition
	var RS := PlayerRoleCatalog.Style
	var KS := TacticsConfig.KeeperStyle
	var dir_s: float = 1.0 if carrier.is_home else -1.0
	var pass_vision: float = carrier.effective_stat(carrier.player.kicking) if carrier.slot_role == P.GK else carrier.effective_stat(carrier.player.passing)
	if carrier.role_style in [RS.BALL_PLAYING_DEF, RS.DEEP_PLAYMAKER, RS.FALSE_NINE]:
		pass_vision += 11.0

	var team_ks: int = _get_team_keeper_style(carrier.is_home)
	var gk_half: float = 0.62 if team_ks == KS.BALL_PLAYING else (0.58 if team_ks == KS.SWEEPER_KEEPER else 0.44)
	var allow_gk_back: bool = not force_loft and carrier.slot_role == P.DEF and (carrier.position.x < PITCH_WIDTH * gk_half if carrier.is_home else carrier.position.x > PITCH_WIDTH * (1.0 - gk_half))
	var gk_max_d: float = 420.0 if team_ks == KS.BALL_PLAYING else (380.0 if team_ks == KS.SWEEPER_KEEPER else 280.0)
	var press_thresh: float = 170.0 if team_ks == KS.BALL_PLAYING else (140.0 if team_ks == KS.SWEEPER_KEEPER else 78.0)
	var c_opp: MatchAgent = _find_nearest_opponent(carrier)
	var def_pressured: bool = (carrier.position.distance_to(c_opp.position) if c_opp != null else 999.0) < press_thresh

	var best: MatchAgent = null
	var best_score: float = -99999.0
	for tm in agents:
		if tm.sent_off or tm.is_home != carrier.is_home or tm == carrier:
			continue
		if tm.slot_role == P.GK and not (allow_gk_back and carrier.position.distance_to(tm.position) < gk_max_d):
			continue
		var dist: float = carrier.position.distance_to(tm.position)
		if dist < 46.0:
			continue
		var advance: float = (tm.position.x - carrier.position.x) * dir_s
		var tm_marker: MatchAgent = _find_nearest_opponent(tm)
		var space_bonus: float = minf(tm.position.distance_to(tm_marker.position), 130.0) * 0.60 if tm_marker != null else 55.0
		var lane_risk: float = _compute_lane_block_risk(carrier, tm)
		var lane_pen: float = lane_risk * (22.0 if force_loft else lerpf(55.0, 145.0, clampf(pass_vision / 95.0, 0.0, 1.0)))
		var score: float = 0.0
		if tm.slot_role == P.GK:
			if lane_risk > 0.45:
				continue
			var bgk: float = (178.0 if def_pressured else 118.0) if team_ks == KS.BALL_PLAYING else ((148.0 if def_pressured else 78.0) if team_ks == KS.SWEEPER_KEEPER else (88.0 if def_pressured else -25.0))
			if carrier.role_style == RS.BALL_PLAYING_DEF: bgk += 48.0
			score = bgk + space_bonus * 0.6 - lane_pen * 1.3 - dist * 0.06
			if t.style == TacticsConfig.PlayStyle.PASSING_GAME: score += 38.0
			if t.mentality < 40: score += 24.0
		else:
			var off_pen: float = lerpf(55.0, 135.0, clampf(pass_vision / 95.0, 0.0, 1.0)) if _is_agent_offside(carrier.is_home, tm.position, ball_pos) else 0.0
			var att_zone: bool = (carrier.position.x > PITCH_WIDTH * 0.62) if carrier.is_home else (carrier.position.x < PITCH_WIDTH * 0.38)
			var back_pen: float = (-advance * 0.95) if (att_zone and advance < -30.0) else 0.0
			score = advance * 0.82 + space_bonus - dist * 0.12 - lane_pen - off_pen - back_pen
			if carrier.slot_role == P.GK and not force_loft and tm.slot_role != P.ATT and dist < 380.0:
				score += 140.0 if team_ks == KS.BALL_PLAYING else 95.0
			if tm.role_style == RS.DEEP_PLAYMAKER or tm.role_style == RS.FALSE_NINE: score += 48.0
			if force_loft and tm.role_style == RS.TARGET_MAN: score += 95.0
			if force_loft and dist > 200.0: score += 160.0
			if t.style == TacticsConfig.PlayStyle.LONG_BALL and tm.slot_role == P.ATT: score += 130.0
			if t.style == TacticsConfig.PlayStyle.WING_PLAY and absf(tm.position.y - GOAL_CENTER_Y) > 105.0: score += 75.0
			if t.style == TacticsConfig.PlayStyle.PASSING_GAME and dist < 245.0: score += 70.0
		score += _rng.next_range(-28.0, 28.0)
		if score > best_score:
			best_score = score
			best = tm

	if best == null:
		return
	# Don't turn around and pass way backward in the attacking third unless tightly pressed
	var in_att_zone: bool = (carrier.position.x > PITCH_WIDTH * 0.62) if carrier.is_home else (carrier.position.x < PITCH_WIDTH * 0.38)
	var best_adv: float = (best.position.x - carrier.position.x) * dir_s
	var near_d: float = carrier.position.distance_to(c_opp.position) if c_opp != null else 999.0
	if in_att_zone and best.slot_role != P.GK and best_adv < -45.0 and near_d > 54.0 and carrier.slot_role != P.DEF:
		return

	var scatter: float = lerpf(0.16, 0.035, clampf((pass_vision * bonus) / 100.0, 0.0, 1.0)) * lerpf(0.90, 1.32, float(t.tempo) / 100.0)
	if carrier.slot_role == P.GK:
		scatter *= 0.80 if team_ks == KS.BALL_PLAYING else (1.15 if team_ks == KS.SHOT_STOPPER else 1.0)
	elif carrier.role_style == RS.DEEP_PLAYMAKER:
		scatter *= 0.78
	elif carrier.role_style == RS.BALL_PLAYING_DEF or carrier.role_style == RS.FALSE_NINE:
		scatter *= 0.84

	if carrier.slot_role == P.DEF and best.slot_role == P.GK:
		stats.def_to_gk_passes += 1
		_play_ground_pass(carrier, best, minf(scatter, 0.04), "BACK PASS")
		if _rng.chance(0.55):
			commentary_logged.emit("%s %s plays it safely back to the keeper." % [formatted_clock, carrier.player.display_name])
		return

	var b_marker: MatchAgent = _find_nearest_opponent(best)
	var b_space: float = best.position.distance_to(b_marker.position) if b_marker != null else 120.0
	var b_adv: float = (best.position.x - carrier.position.x) * dir_s
	var thru_c: float = 0.62 if carrier.role_style == RS.DEEP_PLAYMAKER else (0.58 if carrier.role_style == RS.FALSE_NINE else (0.54 if carrier.role_style == RS.LIBERO else (0.52 if carrier.role_style == RS.ATTACKING_MID else 0.38)))
	var is_through: bool = not force_loft and best.slot_role == P.ATT and b_adv > 72.0 and b_space > 44.0 and _rng.chance(thru_c)
	var aim: Vector2 = Vector2(
		clampf(best.position.x + best.velocity.x * (0.42 if is_through else 0.28) + (dir_s * 30.0 if is_through else 0.0), 36.0, PITCH_WIDTH - 36.0),
		clampf(best.position.y + best.velocity.y * (0.35 if is_through else 0.28), 24.0, PITCH_HEIGHT - 24.0)
	)
	var pass_dist: float = carrier.position.distance_to(aim)
	var loft_thresh: float = 520.0 if (carrier.slot_role == P.GK and t.style != TacticsConfig.PlayStyle.LONG_BALL) else 385.0
	if force_loft or pass_dist > loft_thresh:
		var vz: float = clampf(110.0 + pass_dist * 0.14, 118.0, 165.0)
		_launch_lofted_ball(carrier, aim, scatter * 1.15, vz, "LONG BALL!", best)
		commentary_logged.emit("%s %s launches a lofted ball!" % [formatted_clock, carrier.player.display_name])
		return

	var dir: Vector2 = (aim - carrier.position).normalized().rotated(_rng.next_range(-scatter, scatter))
	last_passer = carrier
	last_touch_agent = carrier
	last_touch_home = carrier.is_home
	if carrier.is_home: stats.home_passes += 1
	else: stats.away_passes += 1
	carrier.match_passes += 1
	ball_owner = null
	shot_in_flight = false
	ball_height = 0.0
	ball_vz = 0.0
	ball_vel = dir * clampf(360.0 + pass_dist * 0.72, 390.0, 610.0 if is_through else 580.0)
	carrier.action_cooldown = 0.48
	carrier.kick_anim_timer = 0.24
	carrier.dribble_time = 0.0
	_evaluate_offside_at_pass(carrier, best)
	if is_through:
		pitch_callout.emit(carrier.position + Vector2(0, -34), "THROUGH!", Color.html("#6EE7B7"))
		if _rng.chance(0.45):
			commentary_logged.emit("%s %s threads a through ball to %s!" % [formatted_clock, carrier.player.display_name, _surname(best.player.display_name)])
	sound_triggered.emit(MatchSoundKind.PASS)


func _is_in_own_box(a: MatchAgent) -> bool:
	var own_x: float = a.position.x if a.is_home else (PITCH_WIDTH - a.position.x)
	return own_x <= 140.0 and absf(a.position.y - GOAL_CENTER_Y) <= 120.0


func _set_gk_hold_in_hands(gk: MatchAgent) -> void:
	var ks: int = _get_team_keeper_style(gk.is_home)
	var tac: TacticsConfig = home_tactics if gk.is_home else away_tactics
	var score_diff: int = (stats.home_goals - stats.away_goals) if gk.is_home else (stats.away_goals - stats.home_goals)
	var hold: float = 0.80 if ks == TacticsConfig.KeeperStyle.BALL_PLAYING else (0.85 if ks == TacticsConfig.KeeperStyle.SWEEPER_KEEPER else 1.05)
	if tac.style == TacticsConfig.PlayStyle.COUNTER_ATTACK or tac.tempo >= 70 or (score_diff < 0 and match_minute >= 70):
		hold -= 0.25
	elif score_diff > 0 and match_minute >= 75:
		hold += 0.35
	_gk_hold_timer = clampf(hold, 0.55, 1.55)
	ball_owner = gk
	gk_holding_ball = true
	shot_in_flight = false
	ball_height = 10.5
	ball_vz = 0.0
	ball_vel = Vector2.ZERO
	var dir_s: float = 1.0 if gk.is_home else -1.0
	ball_pos = _clamp_ball(gk.position + Vector2(dir_s * 5.0, 0.0))
	last_touch_home = gk.is_home
	last_touch_agent = gk
	gk.dribble_time = 0.0


func _distribute_from_gk_hands(gk: MatchAgent, t: TacticsConfig, bonus: float) -> void:
	gk_holding_ball = false
	var ks: int = _get_team_keeper_style(gk.is_home)
	var is_lb: bool = t.style == TacticsConfig.PlayStyle.LONG_BALL
	var long_c: float = 0.56 if (ks == TacticsConfig.KeeperStyle.SHOT_STOPPER and is_lb) else (0.34 if ks == TacticsConfig.KeeperStyle.SHOT_STOPPER else (0.18 if (ks == TacticsConfig.KeeperStyle.BALL_PLAYING and is_lb) else (0.04 if ks == TacticsConfig.KeeperStyle.BALL_PLAYING else (0.36 if is_lb else 0.14))))
	var want_punt: bool = _rng.chance(long_c)

	# Pick best open teammate
	var P := CharacterEnums.PlayerPosition
	var best: MatchAgent = null
	var best_sc: float = -9999.0
	var dir_s: float = 1.0 if gk.is_home else -1.0
	for tm in agents:
		if tm.sent_off or tm.is_home != gk.is_home or tm == gk:
			continue
		var dist: float = gk.position.distance_to(tm.position)
		if dist < 54.0:
			continue
		var lane_risk: float = _compute_lane_block_risk(gk, tm)
		var sc: float = (tm.position.x - gk.position.x) * dir_s * (0.45 if want_punt else 0.22) - lane_risk * 115.0
		if not want_punt and dist < 320.0:
			sc += 95.0
		if want_punt and dist > 260.0:
			sc += 110.0
		if sc > best_sc:
			best_sc = sc
			best = tm

	if best == null:
		_pass_to_best_teammate(gk, t, bonus, want_punt)
		return

	var aim: Vector2 = _clamp_ball(best.position + best.velocity * 0.28)
	var dist: float = gk.position.distance_to(aim)
	var kic_q: float = clampf(float(gk.effective_stat(gk.player.kicking)) / 100.0, 0.4, 1.0)
	var scatter: float = lerpf(0.11, 0.035, kic_q)

	if want_punt or dist > 350.0:
		# Drop-kick / punt from hands
		var vz: float = clampf(122.0 + dist * 0.14, 132.0, 165.0)
		_launch_lofted_ball(gk, aim, scatter * 1.15, vz, "GK PUNT!", best)
		ball_height = 9.0
		commentary_logged.emit("%s %s launches a booming punt upfield!" % [formatted_clock, gk.player.display_name])
	elif dist >= 195.0:
		# Overarm throw-out from hands
		_launch_lofted_ball(gk, aim, scatter * 0.75, 68.0, "GK THROW!", best)
		ball_height = 10.5
		commentary_logged.emit("%s %s throws it out quickly to %s!" % [formatted_clock, gk.player.display_name, _surname(best.player.display_name)])
	else:
		# Quick flat bowl / roll out from hands
		var dir: Vector2 = (aim - gk.position).normalized().rotated(_rng.next_range(-scatter * 0.65, scatter * 0.65))
		ball_owner = null
		shot_in_flight = false
		ball_height = 4.0
		ball_vz = 0.0
		ball_vel = dir * clampf(330.0 + dist * 0.68, 350.0, 500.0)
		last_passer = gk
		last_touch_agent = gk
		last_touch_home = gk.is_home
		if gk.is_home: stats.home_passes += 1
		else: stats.away_passes += 1
		gk.match_passes += 1
		gk.action_cooldown = 0.45
		gk.kick_anim_timer = 0.22
		gk.dribble_time = 0.0
		_offside_flag_active = false
		_offside_flagged_receiver = null
		pitch_callout.emit(gk.position + Vector2(0, -34), "GK ROLL", Color.html("#86EFAC"))
		commentary_logged.emit("%s %s rolls it out to %s." % [formatted_clock, gk.player.display_name, _surname(best.player.display_name)])
		sound_triggered.emit(MatchSoundKind.PASS)


func _find_opp_gk(is_home: bool) -> MatchAgent:
	for a in agents:
		if not a.sent_off and a.is_home != is_home and a.slot_role == CharacterEnums.PlayerPosition.GK:
			return a
	return null


func _choose_shot_type(shooter: MatchAgent, dist: float, t: TacticsConfig, under_pressure: bool) -> int:
	var RS := PlayerRoleCatalog.Style
	var opp_gk: MatchAgent = _find_opp_gk(shooter.is_home)
	var gk_line_d: float = 34.0
	if opp_gk != null:
		gk_line_d = (PITCH_WIDTH - opp_gk.position.x) if shooter.is_home else opp_gk.position.x
	var y_off: float = absf(shooter.position.y - GOAL_CENTER_Y)
	var sho: float = shooter.effective_stat(shooter.player.shooting)
	var pas: float = shooter.effective_stat(shooter.player.passing)
	var dri: float = shooter.effective_stat(shooter.player.dribbling)
	var phy: float = shooter.effective_stat(shooter.player.physical)

	# 1. Chip / Lob: specifically punishes an onrushing keeper off their line!
	if dist < 205.0 and gk_line_d > 52.0 and not under_pressure and (dri + sho) >= 126.0:
		var chip_c: float = 0.36 + clampf((gk_line_d - 52.0) / 80.0, 0.0, 0.32)
		if shooter.role_style in [RS.FALSE_NINE, RS.POACHER, RS.INSIDE_FORWARD]:
			chip_c += 0.14
		if _rng.chance(clampf(chip_c, 0.15, 0.72)):
			return ShotType.CHIP

	# Weighted selection among Low Drive, Finesse, Power, and rare Trivela
	var w_drive: float = 42.0 if dist < 145.0 else 14.0
	var w_finesse: float = 36.0 if (dist >= 100.0 and dist <= 245.0 and y_off >= 26.0) else 16.0
	var w_power: float = 44.0 if dist >= 145.0 else 18.0
	var w_trivela: float = 14.0 if (dist >= 110.0 and dist <= 240.0 and y_off >= 38.0 and (sho >= 74.0 or pas >= 74.0)) else 0.0

	if t.style == TacticsConfig.PlayStyle.SHOOT_ON_SIGHT: w_power *= 1.45
	elif t.style == TacticsConfig.PlayStyle.COUNTER_ATTACK: w_drive *= 1.30
	elif t.style == TacticsConfig.PlayStyle.PASSING_GAME: w_finesse *= 1.25

	if shooter.role_style == RS.POACHER: w_drive *= 1.50
	elif shooter.role_style == RS.INSIDE_FORWARD: w_finesse *= 1.65; w_trivela *= 1.40
	elif shooter.role_style == RS.ATTACKING_MID: w_finesse *= 1.40; w_power *= 1.25; w_trivela *= 1.30
	elif shooter.role_style == RS.FALSE_NINE: w_finesse *= 1.45
	elif shooter.role_style == RS.BOX_TO_BOX or shooter.role_style == RS.TARGET_MAN: w_power *= 1.45

	if phy >= 76.0: w_power *= 1.25
	if pas >= 76.0: w_finesse *= 1.20
	if under_pressure:
		w_drive *= 1.35
		w_trivela *= 0.45

	var total: float = w_drive + w_finesse + w_power + w_trivela
	var r: float = _rng.next_range(0.0, total)
	if r < w_drive: return ShotType.LOW_DRIVE
	r -= w_drive
	if r < w_finesse: return ShotType.FINESSE
	r -= w_finesse
	if r < w_power: return ShotType.POWER
	return ShotType.TRIVELA


func _choose_shot_aim(shooter: MatchAgent, target_goal_x: float, stype: int, under_pressure: bool) -> Vector2:
	var opp_gk: MatchAgent = _find_opp_gk(shooter.is_home)
	var skill: float = shooter.effective_stat(shooter.player.shooting)
	var top_corner: float = GOAL_CENTER_Y - GOAL_HALF_WIDTH * 0.80
	var bot_corner: float = GOAL_CENTER_Y + GOAL_HALF_WIDTH * 0.80
	var chosen_y: float = GOAL_CENTER_Y

	if stype == ShotType.FINESSE or stype == ShotType.TRIVELA:
		chosen_y = bot_corner if shooter.position.y < GOAL_CENTER_Y else top_corner
	elif opp_gk != null:
		var open_corner: float = bot_corner if opp_gk.position.y < GOAL_CENTER_Y else top_corner
		var corner_bias: float = clampf((skill - 42.0) / 52.0, 0.25, 0.88) - (0.16 if under_pressure else 0.0)
		if _rng.chance(clampf(corner_bias, 0.18, 0.90)):
			chosen_y = open_corner + _rng.next_range(-10.0, 10.0)
		else:
			chosen_y = GOAL_CENTER_Y + _rng.next_range(-GOAL_HALF_WIDTH * 0.85, GOAL_HALF_WIDTH * 0.85)
	else:
		chosen_y = GOAL_CENTER_Y + _rng.next_range(-GOAL_HALF_WIDTH * 0.85, GOAL_HALF_WIDTH * 0.85)

	return Vector2(target_goal_x, clampf(chosen_y, GOAL_CENTER_Y - GOAL_HALF_WIDTH * 0.95, GOAL_CENTER_Y + GOAL_HALF_WIDTH * 0.95))


func debug_force_shot(for_home: bool, stype: int) -> void:
	var shooter: MatchAgent = null
	for a in agents:
		if not a.sent_off and a.is_home == for_home and a.slot_role == CharacterEnums.PlayerPosition.ATT:
			shooter = a; break
	if shooter == null:
		for a in agents:
			if not a.sent_off and a.is_home == for_home and a.slot_role != CharacterEnums.PlayerPosition.GK:
				shooter = a; break
	if shooter == null:
		return
	var target_goal_x: float = PITCH_WIDTH - 16.0 if for_home else 16.0
	var aim: Vector2 = _choose_shot_aim(shooter, target_goal_x, stype, false)
	ball_pos = shooter.position
	_take_shot(shooter, aim, 1.05, false, stype)


func _take_shot(shooter: MatchAgent, goal_pos: Vector2, bonus: float, under_pressure: bool, forced_type: int = -1) -> void:
	if shooter.is_home: stats.home_shots += 1
	else: stats.away_shots += 1
	shooter.match_shots += 1
	var t: TacticsConfig = home_tactics if shooter.is_home else away_tactics
	var dist: float = shooter.position.distance_to(goal_pos)
	var stype: int = forced_type if forced_type >= 0 else _choose_shot_type(shooter, dist, t, under_pressure)
	active_shot_type = stype

	var skill: float = shooter.effective_stat(shooter.player.shooting) * bonus
	var base_spread: float = lerpf(0.36, 0.16, clampf(skill / 100.0, 0.0, 1.0)) + lerpf(0.12, 0.36, clampf(dist / 270.0, 0.0, 1.0)) * 0.80 + (0.13 if under_pressure else 0.0) + (0.07 if shooter.stamina < 55.0 else 0.0)
	var spd_mult: float = 1.0
	var vz: float = 36.0
	var h0: float = 2.0
	var curve_lat: float = 0.0
	var callout_txt: String = "SHOT!"
	var callout_col: Color = Color.html("#FDE68A")
	var comm_line: String = "%d' %s strikes toward goal!" % [match_minute, shooter.player.display_name]

	var to_goal: Vector2 = (goal_pos - shooter.position).normalized()
	var perp := Vector2(-to_goal.y, to_goal.x)
	var far_sign: float = 1.0 if goal_pos.y > shooter.position.y else -1.0

	match stype:
		ShotType.LOW_DRIVE:
			spd_mult = 1.08
			base_spread *= 0.86
			vz = _rng.next_range(8.0, 18.0)
			h0 = 1.2
			callout_txt = "LOW DRIVE"
			callout_col = Color.html("#FEF08A")
			comm_line = "%d' %s fires a low daisy-cutter toward the corner!" % [match_minute, shooter.player.display_name]
		ShotType.FINESSE:
			spd_mult = 0.93
			base_spread *= 0.78
			vz = _rng.next_range(44.0, 62.0)
			h0 = 2.5
			curve_lat = 115.0 * (1.0 if perp.y * far_sign > 0.0 else -1.0)
			callout_txt = "FINESSE!"
			callout_col = Color.html("#34D399")
			comm_line = "%d' %s curls a gorgeous finesse effort toward the far post!" % [match_minute, shooter.player.display_name]
		ShotType.POWER:
			spd_mult = 1.22
			base_spread *= 1.12
			vz = _rng.next_range(30.0, 52.0)
			h0 = 2.5
			callout_txt = "THUNDERBOLT!" if dist > 180.0 else "POWER SHOT!"
			callout_col = Color.html("#FB923C")
			comm_line = "%d' %s unleashes a blistering %s!" % [match_minute, shooter.player.display_name, "thunderbolt from distance" if dist > 180.0 else "power strike"]
		ShotType.CHIP:
			spd_mult = 0.64
			base_spread *= 0.88
			vz = _rng.next_range(134.0, 156.0)
			h0 = 3.5
			callout_txt = "CHIP!"
			callout_col = Color.html("#7DD3FC")
			comm_line = "%d' %s spots the keeper off his line — audacious chip!" % [match_minute, shooter.player.display_name]
		ShotType.TRIVELA:
			spd_mult = 1.04
			base_spread *= 0.84
			vz = _rng.next_range(42.0, 58.0)
			h0 = 2.5
			curve_lat = -125.0 * (1.0 if perp.y * far_sign > 0.0 else -1.0)
			callout_txt = "TRIVELA!"
			callout_col = Color.html("#C084FC")
			comm_line = "%d' %s whips an outside-of-the-boot trivela!" % [match_minute, shooter.player.display_name]
		ShotType.VOLLEY:
			spd_mult = 1.12
			base_spread *= (1.12 if under_pressure else 0.90)
			vz = _rng.next_range(28.0, 50.0)
			h0 = 6.0
			callout_txt = "VOLLEY!"
			callout_col = Color.html("#FDE047")
			comm_line = "%d' %s catches it sweet on the volley!" % [match_minute, shooter.player.display_name]
		ShotType.HEADER:
			spd_mult = 0.96
			base_spread *= 0.94
			vz = _rng.next_range(22.0, 40.0)
			h0 = 10.0
			callout_txt = "HEADER!"
			callout_col = Color.html("#FDE68A")
			comm_line = "%d' %s meets it with a bullet header!" % [match_minute, shooter.player.display_name]

	var spd: float = (560.0 + skill * 2.1) * spd_mult
	var est_t: float = clampf(dist / maxf(240.0, spd), 0.16, 0.72)
	var curve_vec: Vector2 = perp * curve_lat
	var launch_aim: Vector2 = goal_pos - curve_vec * (0.5 * est_t * est_t * 0.72)
	var dir: Vector2 = (launch_aim - shooter.position).normalized().rotated(_rng.next_range(-base_spread, base_spread))

	ball_owner = null
	gk_holding_ball = false
	shot_in_flight = true
	ball_height = h0
	ball_vz = vz
	_ball_curve = curve_vec
	last_touch_home = shooter.is_home
	last_touch_agent = shooter
	ball_vel = dir * spd
	shooter.action_cooldown = 0.72
	shooter.kick_anim_timer = 0.30
	shooter.dribble_time = 0.0
	pitch_callout.emit(shooter.position + Vector2(0, -34), callout_txt, callout_col)
	commentary_logged.emit(comm_line)
	sound_triggered.emit(MatchSoundKind.LONG_KICK if stype == ShotType.POWER else MatchSoundKind.SHOT)


func _try_tackle(defender: MatchAgent, carrier: MatchAgent, def_tactics: TacticsConfig, bonus: float) -> void:
	var T := TacticsConfig.TacklingIntensity
	var RS := PlayerRoleCatalog.Style
	var int_bonus: float = 0.85 if def_tactics.tackling == T.CAREFUL else (1.16 if def_tactics.tackling == T.AGGRESSIVE else (1.30 if def_tactics.tackling == T.RECKLESS else 1.0))
	var def_pwr: float = (defender.effective_stat(defender.player.defending) * 0.65 + defender.effective_stat(defender.player.physical) * 0.35) * int_bonus * bonus
	match defender.role_style:
		RS.BALL_WINNER: def_pwr *= 1.12
		RS.STOPPER, RS.PRESSING_FORWARD: def_pwr *= 1.10
		RS.ANCHOR_MID: def_pwr *= 1.08
		RS.DEEP_PLAYMAKER: def_pwr *= 0.92
	var att_pwr: float = carrier.effective_stat(carrier.player.dribbling) * 0.65 + carrier.effective_stat(carrier.player.pace) * 0.35
	if carrier.role_style == RS.TARGET_MAN:
		att_pwr *= 1.14
	var win_prob: float = clampf(0.42 + (def_pwr - att_pwr) * 0.0045, 0.24, 0.68)

	var foul_base: float = 0.018 if def_tactics.tackling == T.CAREFUL else (0.105 if def_tactics.tackling == T.AGGRESSIVE else (0.185 if def_tactics.tackling == T.RECKLESS else 0.048))
	if defender.role_style == RS.STOPPER: foul_base *= 1.25
	elif defender.role_style == RS.BALL_WINNER: foul_base *= 1.22
	elif defender.role_style == RS.COVER_DEFENDER: foul_base *= 0.72
	var in_def_box: bool = (carrier.position.x < 145.0 if defender.is_home else carrier.position.x > PITCH_WIDTH - 145.0) and absf(carrier.position.y - GOAL_CENTER_Y) < 130.0
	if _rng.chance(foul_base * (0.65 + float(referee_strictness) * 0.16) * (1.45 if in_def_box else 1.0)):
		_on_foul_committed(defender, carrier)
		return

	if (carrier.position.y < 82.0 or carrier.position.y > PITCH_HEIGHT - 82.0) and _rng.chance(0.42):
		var ty: float = PLAY_MARGIN_Y + 2.0 if carrier.position.y < GOAL_CENTER_Y else (PITCH_HEIGHT - PLAY_MARGIN_Y - 2.0)
		_begin_set_piece(MatchCommand.SetPieceType.THROW_IN, carrier.is_home, Vector2(clampf(carrier.position.x, 60.0, PITCH_WIDTH - 60.0), ty))
		return
	var near_end: bool = carrier.position.x < 74.0 if defender.is_home else carrier.position.x > PITCH_WIDTH - 74.0
	if near_end and _rng.chance(0.32):
		_begin_set_piece(MatchCommand.SetPieceType.CORNER, carrier.is_home, Vector2(22.0 if defender.is_home else PITCH_WIDTH - 22.0, 22.0 if carrier.position.y < GOAL_CENTER_Y else PITCH_HEIGHT - 22.0))
		return

	if _rng.chance(win_prob):
		if defender.is_home: stats.home_tackles += 1
		else: stats.away_tackles += 1
		defender.match_tackles += 1
		last_passer = null
		ball_owner = defender
		shot_in_flight = false
		last_touch_home = defender.is_home
		last_touch_agent = defender
		carrier.action_cooldown = 0.88
		defender.action_cooldown = 0.56
		defender.dribble_time = 0.0
		if _rng.chance(0.22):
			commentary_logged.emit("%d' Clean tackle by %s!" % [match_minute, defender.player.display_name])
		sound_triggered.emit(MatchSoundKind.TACKLE)
	else:
		defender.action_cooldown = 1.25


func _get_offside_line_x(attacking_home: bool) -> float:
	var first: float = -1e9 if attacking_home else 1e9
	var second: float = first
	var cnt: int = 0
	for o in agents:
		if o.sent_off or o.is_home == attacking_home:
			continue
		var x: float = o.position.x
		cnt += 1
		if attacking_home:
			if x > first: second = first; first = x
			elif x > second: second = x
		else:
			if x < first: second = first; first = x
			elif x < second: second = x
	return PITCH_WIDTH * 0.5 if cnt < 2 else second


func _is_agent_offside(attacking_home: bool, receiver_pos: Vector2, p_ball_pos: Vector2) -> bool:
	var in_opp_half: bool = receiver_pos.x > PITCH_WIDTH * 0.5 + 8.0 if attacking_home else receiver_pos.x < PITCH_WIDTH * 0.5 - 8.0
	if not in_opp_half: return false
	var ahead_ball: bool = receiver_pos.x > p_ball_pos.x + 8.0 if attacking_home else receiver_pos.x < p_ball_pos.x - 8.0
	if not ahead_ball: return false
	var line_x: float = _get_offside_line_x(attacking_home)
	return receiver_pos.x > line_x + 10.0 if attacking_home else receiver_pos.x < line_x - 10.0


func _evaluate_offside_at_pass(passer: MatchAgent, intended: MatchAgent) -> void:
	_offside_flag_active = false
	_offside_flagged_receiver = null
	if intended.slot_role == CharacterEnums.PlayerPosition.GK:
		return
	if _is_agent_offside(passer.is_home, intended.position, ball_pos):
		_offside_flagged_receiver = intended
		_offside_flag_active = true


func _trigger_var_check(reason: int, for_home: bool, subject: MatchAgent, spot: Vector2, confirmed: bool) -> void:
	stats.var_checks += 1
	active_var_reason = reason
	active_var_for_home = for_home
	var_timer = VAR_DURATION_SECONDS
	_var_subject_agent = subject
	_var_spot = spot
	_var_pending_confirmed = confirmed
	ball_owner = null
	ball_vel = Vector2.ZERO
	shot_in_flight = false
	_record_stoppage(0.85)
	phase = MatchCommand.MatchPhase.VAR_CHECK
	var subj_name: String = subject.player.display_name if subject != null else (home_club_name if for_home else away_club_name)
	var lbl: String = "possible penalty" if reason == MatchCommand.VarReason.POSSIBLE_PENALTY else "possible red card"
	commentary_logged.emit("%d' VAR CHECK: Reviewing %s (%s)..." % [match_minute, lbl, subj_name])
	sound_triggered.emit(MatchSoundKind.WHISTLE)
	var_check_started.emit(reason, for_home, subj_name)


func _resolve_var_check() -> void:
	var overturned: bool = not _var_pending_confirmed
	if overturned:
		stats.var_overturns += 1
	if active_var_reason == MatchCommand.VarReason.POSSIBLE_PENALTY:
		if _var_pending_confirmed:
			commentary_logged.emit("%d' VAR: PENALTY CONFIRMED!" % match_minute)
			var_check_resolved.emit(active_var_reason, active_var_for_home, "Penalty confirmed", false)
			_begin_penalty_duel(active_var_for_home, _var_subject_agent)
		else:
			commentary_logged.emit("%d' VAR: NO PENALTY — overturned!" % match_minute)
			var_check_resolved.emit(active_var_reason, active_var_for_home, "No penalty — overturned", true)
			_begin_set_piece(MatchCommand.SetPieceType.FREE_KICK, not active_var_for_home, _var_spot)
	else:
		var def_a: MatchAgent = _var_subject_agent
		if _var_pending_confirmed and def_a != null:
			def_a.yellow_cards = 2
			def_a.sent_off = true
			if def_a.is_home: stats.home_red_cards += 1
			else: stats.away_red_cards += 1
			timeline_events.append({"minute": match_minute, "kind": TimelineEventKind.RED_CARD, "is_home": def_a.is_home, "label": "%d' RED CARD (VAR): %s" % [match_minute, def_a.player.display_name]})
			pitch_callout.emit(def_a.position + Vector2(0, -36), "RED CARD!", Color.html("#EF4444"))
			commentary_logged.emit("%d' VAR: RED CARD CONFIRMED! %s is sent off!" % [match_minute, def_a.player.display_name])
			var_check_resolved.emit(active_var_reason, active_var_for_home, "Red card confirmed", false)
		else:
			commentary_logged.emit("%d' VAR: RED CARD OVERTURNED — yellow card only!" % match_minute)
			var_check_resolved.emit(active_var_reason, active_var_for_home, "Yellow only — overturned", true)
		var in_box: bool = def_a != null and ((_var_spot.x < 140.0 if def_a.is_home else _var_spot.x > PITCH_WIDTH - 140.0) and absf(_var_spot.y - GOAL_CENTER_Y) < 130.0)
		if in_box:
			_begin_penalty_duel(active_var_for_home, null)
		else:
			_begin_set_piece(MatchCommand.SetPieceType.FREE_KICK, active_var_for_home, _var_spot)


func _on_foul_committed(defender: MatchAgent, fouled: MatchAgent) -> void:
	if defender.is_home: stats.home_fouls += 1
	else: stats.away_fouls += 1
	defender.match_fouls += 1
	_record_stoppage(0.45)
	defender.action_cooldown = 1.35

	var card_prob: float = 0.12 + float(referee_strictness) * 0.042
	if _rng.chance(card_prob):
		if defender.yellow_cards == 0:
			defender.yellow_cards = 1
			_record_stoppage(0.35)
			timeline_events.append({"minute": match_minute, "kind": TimelineEventKind.YELLOW_CARD, "is_home": defender.is_home, "label": "%s Yellow card: %s" % [formatted_clock, defender.player.display_name]})
			pitch_callout.emit(defender.position + Vector2(0, -34), "YELLOW!", Color.html("#FACC15"))
			commentary_logged.emit("%d' Yellow card for %s!" % [match_minute, defender.player.display_name])
		elif _rng.chance(0.14):
			if _rng.chance(0.60):
				_trigger_var_check(MatchCommand.VarReason.POSSIBLE_RED_CARD, fouled.is_home, defender, fouled.position, _rng.chance(0.55))
				return
			defender.yellow_cards = 2
			defender.sent_off = true
			_record_stoppage(0.75)
			if defender.is_home: stats.home_red_cards += 1
			else: stats.away_red_cards += 1
			timeline_events.append({"minute": match_minute, "kind": TimelineEventKind.RED_CARD, "is_home": defender.is_home, "label": "%s RED CARD: %s" % [formatted_clock, defender.player.display_name]})
			pitch_callout.emit(defender.position + Vector2(0, -36), "RED CARD!", Color.html("#EF4444"))
			commentary_logged.emit("%d' RED CARD! %s is sent off!" % [match_minute, defender.player.display_name])

	var in_box: bool = (fouled.position.x < 140.0 if defender.is_home else fouled.position.x > PITCH_WIDTH - 140.0) and absf(fouled.position.y - GOAL_CENTER_Y) < 130.0
	if in_box:
		if _rng.chance(0.52):
			_trigger_var_check(MatchCommand.VarReason.POSSIBLE_PENALTY, fouled.is_home, fouled, fouled.position, _rng.chance(0.65))
		else:
			_begin_penalty_duel(fouled.is_home, fouled)
	else:
		sound_triggered.emit(MatchSoundKind.WHISTLE)
		_begin_set_piece(MatchCommand.SetPieceType.FREE_KICK, fouled.is_home, fouled.position)


func _begin_set_piece(sp_type: int, for_home: bool, spot: Vector2) -> void:
	_flush_pending_subs(true)
	var SP := MatchCommand.SetPieceType
	var P := CharacterEnums.PlayerPosition
	phase = MatchCommand.MatchPhase.SET_PIECE
	current_set_piece = sp_type
	set_piece_for_home = for_home
	set_piece_spot = spot
	set_piece_timer = 1.45 if sp_type == SP.CORNER else (1.75 if sp_type == SP.FREE_KICK else (1.05 if sp_type == SP.THROW_IN else 0.95))
	ball_owner = null
	gk_holding_ball = false
	throw_in_holding_ball = false
	_throw_flight_timer = 0.0
	_throw_target_agent = null
	ball_vel = Vector2.ZERO
	ball_height = 0.0
	ball_vz = 0.0
	_ball_curve = Vector2.ZERO
	_corner_flight_timer = 0.0
	_corner_box_attackers.clear()
	_corner_gk_pushed = false
	shot_in_flight = false
	_record_stoppage(0.40 if sp_type == SP.CORNER else (0.35 if sp_type == SP.FREE_KICK else 0.22))

	_set_piece_targets.clear()
	var home_lines: Vector3 = _compute_team_lines(true, home_tactics, for_home)
	var away_lines: Vector3 = _compute_team_lines(false, away_tactics, not for_home)
	for a in agents:
		if a.sent_off: continue
		if a.slot_role == P.GK:
			_set_piece_targets[a] = Vector2(38.0 if a.is_home else PITCH_WIDTH - 38.0, GOAL_CENTER_Y)
			continue
		var lines: Vector3 = home_lines if a.is_home else away_lines
		var lx: float = lines.x if a.slot_role == P.DEF else (lines.y if a.slot_role == P.MID else lines.z)
		_set_piece_targets[a] = Vector2(clampf(lx, 118.0, PITCH_WIDTH - 118.0), clampf(lerpf(58.0, PITCH_HEIGHT - 58.0, a.anchor_y_ratio), 48.0, PITCH_HEIGHT - 48.0))

	match sp_type:
		SP.THROW_IN:
			if for_home: stats.home_throw_ins += 1
			else: stats.away_throw_ins += 1
			pitch_callout.emit(spot + Vector2(0, 22 if spot.y < 80 else -30), "THROW-IN", Color.html("#CBD5E1"))
		SP.CORNER:
			if for_home: stats.home_corners += 1
			else: stats.away_corners += 1
			pitch_callout.emit(spot + Vector2(-30 if for_home else 30, 24 if spot.y < 80 else -32), "CORNER!", Color.html("#FDE68A"))
			commentary_logged.emit("%s Corner kick for %s!" % [formatted_clock, home_club_name if for_home else away_club_name])
		SP.FREE_KICK:
			if for_home: stats.home_free_kicks += 1
			else: stats.away_free_kicks += 1
			pitch_callout.emit(spot + Vector2(0, -34), "FREE KICK", Color.html("#FDE68A"))
			commentary_logged.emit("%s Free kick awarded to %s!" % [formatted_clock, home_club_name if for_home else away_club_name])
		SP.GOAL_KICK:
			pitch_callout.emit(spot + Vector2(28 if for_home else -28, -32), "GOAL KICK", Color.html("#CBD5E1"))

	var spot_own_x: float = spot.x if for_home else (PITCH_WIDTH - spot.x)
	var deep_def_fk: bool = sp_type == SP.FREE_KICK and spot_own_x < 280.0
	var opp_goal_pos := Vector2(PITCH_WIDTH - 18.0 if for_home else 18.0, GOAL_CENTER_Y)
	var dist_to_opp_goal: float = spot.distance_to(opp_goal_pos)
	var tac: TacticsConfig = home_tactics if for_home else away_tactics
	var opp_tac: TacticsConfig = away_tactics if for_home else home_tactics
	var score_diff: int = (stats.home_goals - stats.away_goals) if for_home else (stats.away_goals - stats.home_goals)
	var gk_takes_fk: bool = deep_def_fk and _should_gk_take_own_half_fk(for_home, spot_own_x)
	_last_set_piece_gk_override = gk_takes_fk
	_last_set_piece_role_tag = ""
	_set_piece_taker = null

	if sp_type == SP.GOAL_KICK or gk_takes_fk:
		for a in agents:
			if not a.sent_off and a.is_home == for_home and a.slot_role == P.GK:
				_set_piece_taker = a; break
		_last_set_piece_role_tag = "GK" if sp_type == SP.GOAL_KICK else "GK FK"
	elif sp_type == SP.CORNER:
		var is_left_corner: bool = (spot.y < PITCH_HEIGHT * 0.5) if for_home else (spot.y >= PITCH_HEIGHT * 0.5)
		_set_piece_taker = _resolve_role_agent(for_home, "corner_left" if is_left_corner else "corner_right", spot)
		_last_set_piece_role_tag = "CK-L" if is_left_corner else "CK-R"
	elif sp_type == SP.FREE_KICK:
		if deep_def_fk:
			var prim: MatchAgent = _resolve_role_agent(for_home, "own_fk_primary", spot)
			var sec: MatchAgent = _resolve_role_agent(for_home, "own_fk_secondary", spot)
			if prim != null and not prim.sent_off and prim.stamina >= 42.0 and prim.position.distance_to(spot) <= 320.0:
				_set_piece_taker = prim
				_last_set_piece_role_tag = "FK-OWN"
			elif sec != null and not sec.sent_off:
				_set_piece_taker = sec
				_last_set_piece_role_tag = "FK-OWN2"
			else:
				_set_piece_taker = prim
				_last_set_piece_role_tag = "FK-OWN"
		elif dist_to_opp_goal < 320.0:
			_set_piece_taker = _resolve_role_agent(for_home, "fk_short", spot)
			_last_set_piece_role_tag = "FK-S"
		else:
			_set_piece_taker = _resolve_role_agent(for_home, "fk_long", spot)
			_last_set_piece_role_tag = "FK-L"
	else:
		# Throw-in: nearest outfielder to touchline spot
		var best_d: float = 99999.0
		for a in agents:
			if not a.sent_off and a.is_home == for_home and a.slot_role != P.GK:
				var d: float = a.position.distance_to(spot)
				if d < best_d:
					best_d = d; _set_piece_taker = a
		_last_set_piece_role_tag = "THW"

	if _set_piece_taker != null:
		var stand_off := Vector2(-10.0 if for_home else 10.0, 0.0)
		if sp_type == SP.THROW_IN:
			# Stand right on the touchline so head + overhead ball stay 100% visible inside viewport
			var out_y: float = (PLAY_MARGIN_Y + 3.0) if spot.y < PITCH_HEIGHT * 0.5 else (PITCH_HEIGHT - PLAY_MARGIN_Y + 2.0)
			_set_piece_targets[_set_piece_taker] = Vector2(clampf(spot.x, 48.0, PITCH_WIDTH - 48.0), out_y)
		elif sp_type == SP.CORNER:
			var c_near: float = -1.0 if spot.y < PITCH_HEIGHT * 0.5 else 1.0
			stand_off = Vector2(4.0 if for_home else -4.0, c_near * 6.0)
			_set_piece_targets[_set_piece_taker] = _clamp_to_pitch(spot + stand_off)
		else:
			_set_piece_targets[_set_piece_taker] = _clamp_to_pitch(spot + stand_off)

		# Emit TV broadcast dead-ball spotlight for corners & free kicks
		if sp_type == SP.CORNER or sp_type == SP.FREE_KICK:
			var t_num: int = SquadManager.get_jersey_number(_set_piece_taker.player) if for_home else ((_set_piece_taker.index % 7) + 1)
			var stat_txt: String = ("%d KIC" % _set_piece_taker.player.kicking) if _set_piece_taker.slot_role == P.GK else (("%d SHO" % _set_piece_taker.player.shooting) if _last_set_piece_role_tag == "FK-S" else ("%d PAS" % _set_piece_taker.player.passing))
			var ga_txt: String = ""
			if _set_piece_taker.match_goals > 0 or _set_piece_taker.match_assists > 0:
				ga_txt = " · %dG %dA" % [_set_piece_taker.match_goals, _set_piece_taker.match_assists]
			set_piece_spotlight.emit(sp_type, for_home, _set_piece_taker, _last_set_piece_role_tag, "%s · #%d %s · %s%s" % [_last_set_piece_role_tag, t_num, _surname(_set_piece_taker.player.display_name), stat_txt, ga_txt])

	var dir_s: float = 1.0 if for_home else -1.0
	var att_team: Array[MatchAgent] = []
	var def_team: Array[MatchAgent] = []
	for a in agents:
		if a.sent_off or a.slot_role == P.GK: continue
		if a.is_home == for_home and a != _set_piece_taker: att_team.append(a)
		elif a.is_home != for_home: def_team.append(a)

	if sp_type == SP.THROW_IN:
		# 3 distinct throw-in receiving lanes: short check-in, down-the-line run, recycle/switch
		var in_dir: float = 1.0 if spot.y < PITCH_HEIGHT * 0.5 else -1.0
		att_team.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.position.distance_squared_to(spot) < y.position.distance_squared_to(spot))
		if att_team.size() >= 1:
			# Lane 1: Short option checking to feet along touchline
			_set_piece_targets[att_team[0]] = _clamp_to_pitch(spot + Vector2(54.0 * dir_s, in_dir * 42.0))
		if att_team.size() >= 2:
			# Lane 2: Down-the-line run ahead of the thrower
			_set_piece_targets[att_team[1]] = _clamp_to_pitch(spot + Vector2(148.0 * dir_s, in_dir * 26.0))
		if att_team.size() >= 3:
			# Lane 3: Recycle / switch option inside or slightly behind
			_set_piece_targets[att_team[2]] = _clamp_to_pitch(spot + Vector2(-42.0 * dir_s, in_dir * 124.0))
		# Keep nearest defenders close to contest without overlapping thrower
		def_team.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.position.distance_squared_to(spot) < y.position.distance_squared_to(spot))
		for di in range(mini(def_team.size(), 3)):
			if di < att_team.size():
				var lane_pt: Vector2 = _set_piece_targets[att_team[di]] as Vector2
				_set_piece_targets[def_team[di]] = _clamp_to_pitch(lane_pt + Vector2(22.0 * dir_s, in_dir * 12.0))

	elif sp_type == SP.FREE_KICK:
		var att_push_mod: float = (18.0 if tac.attack_line == TacticsConfig.LineInstruction.PUSH_FORWARD else (-18.0 if tac.attack_line == TacticsConfig.LineInstruction.DROP_DEEP else 0.0))
		var mid_push_mod: float = (18.0 if tac.midfield_line == TacticsConfig.LineInstruction.PUSH_FORWARD else (-18.0 if tac.midfield_line == TacticsConfig.LineInstruction.DROP_DEEP else 0.0))
		var def_push_mod: float = (20.0 if tac.defense_line == TacticsConfig.LineInstruction.PUSH_FORWARD else (-20.0 if tac.defense_line == TacticsConfig.LineInstruction.DROP_DEEP else 0.0))
		var ment_shift: float = lerpf(-26.0, 28.0, float(tac.mentality) / 100.0)

		if deep_def_fk:
			for a in att_team:
				var push_up: float = (70.0 + def_push_mod) if a.slot_role == P.DEF else ((115.0 + mid_push_mod) if a.slot_role == P.MID else (150.0 + att_push_mod))
				var tx: float = maxf(a.position.x + push_up + ment_shift * 0.5, spot.x + (48.0 if a.slot_role == P.DEF else 142.0)) if for_home else minf(a.position.x - push_up - ment_shift * 0.5, spot.x - (48.0 if a.slot_role == P.DEF else 142.0))
				_set_piece_targets[a] = _clamp_to_pitch(Vector2(tx, lerpf(58.0, PITCH_HEIGHT - 58.0, a.anchor_y_ratio)))
		elif spot_own_x <= 620.0:
			for a in att_team:
				var base_off: float = (-68.0 + def_push_mod) if a.slot_role == P.DEF else ((96.0 + mid_push_mod) if a.slot_role == P.MID else (190.0 + att_push_mod))
				_set_piece_targets[a] = _clamp_to_pitch(Vector2(spot.x + (base_off + ment_shift * 0.6) * dir_s, lerpf(62.0, PITCH_HEIGHT - 62.0, a.anchor_y_ratio)))
			for a in def_team:
				var def_off: float = 195.0 if a.slot_role == P.DEF else (112.0 if a.slot_role == P.MID else 72.0)
				_set_piece_targets[a] = _clamp_to_pitch(Vector2(spot.x + def_off * dir_s, lerpf(68.0, PITCH_HEIGHT - 68.0, a.anchor_y_ratio)))
		else:
			# Attacking FK: runners attack INSIDE the penalty box (PITCH_WIDTH - 98 to -60)
			var box_slots: Array[Vector2] = [
				Vector2(PITCH_WIDTH - 66.0 if for_home else 66.0, GOAL_CENTER_Y - 58.0), # near post
				Vector2(PITCH_WIDTH - 84.0 if for_home else 84.0, GOAL_CENTER_Y - 4.0),  # central penalty spot
				Vector2(PITCH_WIDTH - 64.0 if for_home else 64.0, GOAL_CENTER_Y + 56.0), # far post
				Vector2(PITCH_WIDTH - 148.0 if for_home else 148.0, GOAL_CENTER_Y + (22.0 if spot.y < GOAL_CENTER_Y else -22.0)), # edge rebound lane
			]
			var box_count: int = 2 if (tac.mentality < 38 or score_diff > 0) else (4 if (tac.mentality > 70 or score_diff < 0) else 3)
			att_team.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool:
				if x.slot_role != y.slot_role: return x.slot_role > y.slot_role
				return x.player.physical > y.player.physical
			)
			for i in range(att_team.size()):
				var a: MatchAgent = att_team[i]
				if i < mini(box_count, 3):
					_set_piece_targets[a] = _clamp_to_pitch(box_slots[i])
				elif i == mini(box_count, 3):
					_set_piece_targets[a] = _clamp_to_pitch(box_slots[3])
				else:
					_set_piece_targets[a] = _clamp_to_pitch(Vector2(PITCH_WIDTH * 0.5 + (40.0 if tac.mentality > 65 else -50.0) * dir_s, lerpf(145.0, PITCH_HEIGHT - 145.0, a.anchor_y_ratio)))
			for a in def_team:
				var tx: float = (PITCH_WIDTH - 86.0 if for_home else 86.0) if a.slot_role == P.DEF else ((PITCH_WIDTH - 160.0 if for_home else 160.0) if a.slot_role == P.MID else PITCH_WIDTH * 0.5 + 32.0 * dir_s)
				_set_piece_targets[a] = _clamp_to_pitch(Vector2(tx, lerpf(78.0, PITCH_HEIGHT - 78.0, a.anchor_y_ratio)))

		var wall_set: Dictionary = {}
		if dist_to_opp_goal < 340.0:
			var to_goal: Vector2 = (opp_goal_pos - spot).normalized()
			var perp := Vector2(-to_goal.y, to_goal.x)
			def_team.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.position.distance_squared_to(spot) < y.position.distance_squared_to(spot))
			for i in range(mini(2, def_team.size())):
				wall_set[def_team[i]] = true
				_set_piece_targets[def_team[i]] = _clamp_to_pitch(spot + to_goal * 64.0 + perp * (-12.0 if i == 0 else 12.0))
		for d in def_team:
			if wall_set.has(d): continue
			var tgt: Vector2 = _set_piece_targets[d] as Vector2
			var away: Vector2 = tgt - spot
			if away.length() < 74.0:
				_set_piece_targets[d] = _clamp_to_pitch(spot + (away.normalized() if away.length() > 1.0 else Vector2(dir_s, 0.0)) * 78.0)

	elif sp_type == SP.CORNER:
		var near_sign: float = -1.0 if spot.y < PITCH_HEIGHT * 0.5 else 1.0
		var box_near := Vector2(PITCH_WIDTH - 66.0 if for_home else 66.0, GOAL_CENTER_Y + near_sign * 56.0)
		var box_spot := Vector2(PITCH_WIDTH - 102.0 if for_home else 102.0, GOAL_CENTER_Y - near_sign * 4.0)
		var box_far := Vector2(PITCH_WIDTH - 70.0 if for_home else 70.0, GOAL_CENTER_Y - near_sign * 60.0)
		var box_back := Vector2(PITCH_WIDTH - 118.0 if for_home else 118.0, GOAL_CENTER_Y + near_sign * 28.0)
		var box_edge := Vector2(PITCH_WIDTH - 158.0 if for_home else 158.0, GOAL_CENTER_Y + near_sign * 18.0)
		var rest_def_x: float = PITCH_WIDTH * 0.5 - 38.0 * dir_s

		# Dynamic box count driven by mentality + scoreline
		var box_count: int = 3
		if tac.mentality < 38 or (score_diff > 0 and match_minute >= 70):
			box_count = 2
		elif tac.mentality > 70 or (score_diff < 0 and match_minute >= 65):
			box_count = 4
		if tac.attack_line == TacticsConfig.LineInstruction.PUSH_FORWARD and box_count < 4:
			box_count += 1
		box_count = clampi(box_count, 2, mini(4, att_team.size()))

		att_team.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool:
			if x.slot_role != y.slot_role: return x.slot_role > y.slot_role
			return x.player.physical > y.player.physical
		)
		var attack_zones: Array[Vector2] = [box_near, box_spot, box_far, box_back]
		var box_attackers: Array[MatchAgent] = []
		for i in range(att_team.size()):
			var a: MatchAgent = att_team[i]
			if i < box_count:
				_set_piece_targets[a] = _clamp_to_pitch(attack_zones[i])
				box_attackers.append(a)
			elif i == box_count:
				_set_piece_targets[a] = _clamp_to_pitch(box_edge)
			else:
				_set_piece_targets[a] = _clamp_to_pitch(Vector2(rest_def_x, lerpf(165.0, PITCH_HEIGHT - 165.0, float(i - box_count) / maxf(1.0, float(att_team.size() - box_count)))))
		_corner_box_attackers = box_attackers.duplicate()

		# Defending GK steps off line slightly to command the 6-yard corridor
		for a in agents:
			if not a.sent_off and a.is_home != for_home and a.slot_role == P.GK:
				_set_piece_targets[a] = Vector2(PITCH_WIDTH - 42.0 if for_home else 42.0, GOAL_CENTER_Y + near_sign * 10.0)
				break

		# Late trailing GK push-up (85'+ and chasing a goal)
		if match_minute >= 85 and score_diff < 0:
			for a in agents:
				if not a.sent_off and a.is_home == for_home and a.slot_role == P.GK:
					_set_piece_targets[a] = _clamp_to_pitch(box_spot + Vector2(12.0 * dir_s, -near_sign * 16.0))
					_corner_gk_pushed = true
					_corner_box_attackers.append(a)
					commentary_logged.emit("%s Keeper %s comes up into the box!" % [formatted_clock, _surname(a.player.display_name)])
					break

		# Defending team: MAN_MARKING sticks goal-side to highest-rated/physical attackers; ZONAL holds box grid
		if opp_tac.marking == TacticsConfig.MarkingStyle.MAN_MARKING and not box_attackers.is_empty():
			var prio_att: Array[MatchAgent] = box_attackers.duplicate()
			prio_att.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool:
				return (x.player.overall + x.player.physical) > (y.player.overall + y.player.physical)
			)
			for di in range(def_team.size()):
				var d: MatchAgent = def_team[di]
				if di < prio_att.size():
					var at_pos: Vector2 = _set_piece_targets[prio_att[di]] as Vector2
					_set_piece_targets[d] = _clamp_to_pitch(at_pos + Vector2(15.0 * dir_s, near_sign * 4.0))
				elif di == prio_att.size():
					_set_piece_targets[d] = _clamp_to_pitch(Vector2(PITCH_WIDTH - 52.0 if for_home else 52.0, GOAL_CENTER_Y + near_sign * 44.0))
				else:
					_set_piece_targets[d] = _clamp_to_pitch(Vector2(PITCH_WIDTH - 148.0 if for_home else 148.0, GOAL_CENTER_Y + (-42.0 if di % 2 == 0 else 42.0)))
		else:
			var zonal_pts: Array[Vector2] = [
				Vector2(PITCH_WIDTH - 52.0 if for_home else 52.0, GOAL_CENTER_Y + near_sign * 48.0),
				Vector2(PITCH_WIDTH - 64.0 if for_home else 64.0, GOAL_CENTER_Y),
				Vector2(PITCH_WIDTH - 54.0 if for_home else 54.0, GOAL_CENTER_Y - near_sign * 50.0),
				Vector2(PITCH_WIDTH - 106.0 if for_home else 106.0, GOAL_CENTER_Y + near_sign * 22.0),
				Vector2(PITCH_WIDTH - 122.0 if for_home else 122.0, GOAL_CENTER_Y - near_sign * 34.0),
			]
			for di in range(def_team.size()):
				_set_piece_targets[def_team[di]] = _clamp_to_pitch(zonal_pts[di % zonal_pts.size()])


func _execute_set_piece() -> void:
	var P := CharacterEnums.PlayerPosition
	var SP := MatchCommand.SetPieceType
	var taker: MatchAgent = _set_piece_taker
	if taker == null:
		for a in agents:
			if not a.sent_off and a.is_home == set_piece_for_home:
				taker = a; break
	if taker == null:
		phase = MatchCommand.MatchPhase.SECOND_HALF if _half_time_triggered else MatchCommand.MatchPhase.FIRST_HALF
		current_set_piece = SP.NONE
		return

	var for_home: bool = set_piece_for_home
	var tactics: TacticsConfig = home_tactics if for_home else away_tactics
	phase = MatchCommand.MatchPhase.SECOND_HALF if _half_time_triggered else MatchCommand.MatchPhase.FIRST_HALF
	var sp_type: int = current_set_piece
	current_set_piece = SP.NONE

	if sp_type == SP.THROW_IN:
		throw_in_holding_ball = false
		_throw_in_taker = taker
		_throw_in_immune_timer = 0.65
		var dir_s: float = 1.0 if for_home else -1.0
		var in_dir: float = 1.0 if set_piece_spot.y < PITCH_HEIGHT * 0.5 else -1.0
		var spot_own_x: float = set_piece_spot.x if for_home else (PITCH_WIDTH - set_piece_spot.x)
		var lane_short := _clamp_ball(set_piece_spot + Vector2(54.0 * dir_s, in_dir * 46.0))
		var lane_line := _clamp_ball(set_piece_spot + Vector2(148.0 * dir_s, in_dir * 28.0))
		var lane_recycle := _clamp_ball(set_piece_spot + Vector2(-46.0 * dir_s, in_dir * 116.0))
		var throw_mates: Array[MatchAgent] = []
		for a in agents:
			if not a.sent_off and a.is_home == for_home and a != taker and a.slot_role != P.GK:
				throw_mates.append(a)

		var target_pt: Vector2 = lane_short
		var chosen_mate: MatchAgent = null
		var is_long_throw: bool = false
		var roll_th: float = _rng.next_range(0.0, 1.0)

		# Attacking-third Long Throw into the box when high-PHY / Long Ball / high mentality!
		if spot_own_x > 710.0 and (taker.player.physical >= 70 or tactics.style == TacticsConfig.PlayStyle.LONG_BALL or tactics.mentality >= 72) and roll_th < 0.45:
			is_long_throw = true
			target_pt = Vector2(PITCH_WIDTH - 92.0 if for_home else 92.0, GOAL_CENTER_Y + in_dir * 24.0)
			if not throw_mates.is_empty():
				throw_mates.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.player.physical > y.player.physical)
				chosen_mate = throw_mates[0]
				target_pt = _clamp_ball(chosen_mate.position.lerp(target_pt, 0.55))
		else:
			if tactics.style == TacticsConfig.PlayStyle.PASSING_GAME or tactics.tempo < 45:
				target_pt = lane_short if roll_th < 0.65 else lane_recycle
			elif tactics.style in [TacticsConfig.PlayStyle.LONG_BALL, TacticsConfig.PlayStyle.WING_PLAY] or tactics.mentality >= 70:
				target_pt = lane_line if roll_th < 0.68 else lane_short
			else:
				target_pt = lane_short if roll_th < 0.48 else (lane_line if roll_th < 0.80 else lane_recycle)
			if not throw_mates.is_empty():
				throw_mates.sort_custom(func(x: MatchAgent, y: MatchAgent) -> bool: return x.position.distance_squared_to(target_pt) < y.position.distance_squared_to(target_pt))
				chosen_mate = throw_mates[0]
				target_pt = _clamp_ball(chosen_mate.position.lerp(target_pt, 0.25))

		# Dedicated realistic two-handed overhead throw physics (release just inside touchline!)
		var release_y: float = (PLAY_MARGIN_Y + 4.0) if set_piece_spot.y < PITCH_HEIGHT * 0.5 else (PITCH_HEIGHT - PLAY_MARGIN_Y - 4.0)
		ball_pos = Vector2(clampf(taker.position.x, 48.0, PITCH_WIDTH - 48.0), release_y)
		var throw_dist: float = maxf(24.0, ball_pos.distance_to(target_pt))
		var vz_th: float = 112.0 if is_long_throw else clampf(48.0 + throw_dist * 0.24, 54.0, 98.0)
		var flight_t: float = maxf(0.32, (2.0 * vz_th) / BALL_GRAVITY)
		var spd_th: float = clampf((throw_dist / flight_t) * 1.12, 130.0, 345.0)
		var dir_th: Vector2 = (target_pt - ball_pos).normalized().rotated(_rng.next_range(-0.04, 0.04))
		ball_owner = null
		shot_in_flight = false
		ball_height = 16.0
		ball_vz = vz_th
		ball_vel = dir_th * spd_th
		_ball_curve = Vector2.ZERO
		last_passer = taker
		last_touch_agent = taker
		last_touch_home = for_home
		_offside_flag_active = false
		_offside_flagged_receiver = null
		if for_home: stats.home_passes += 1
		else: stats.away_passes += 1
		taker.match_passes += 1
		taker.action_cooldown = 0.85
		taker.kick_anim_timer = 0.24
		taker.dribble_time = 0.0
		_throw_target_agent = chosen_mate
		_throw_drop_zone = target_pt
		_throw_flight_timer = flight_t + 0.30
		if is_long_throw:
			pitch_callout.emit(taker.position + Vector2(0, in_dir * 26.0), "LONG THROW!", Color.html("#93C5FD"))
			commentary_logged.emit("%s %s hurls a long throw into the box!" % [formatted_clock, taker.player.display_name])
		sound_triggered.emit(MatchSoundKind.PASS)
	elif sp_type == SP.CORNER:
		var pas_q: float = clampf(float(taker.effective_stat(taker.player.passing)) / 100.0, 0.4, 1.0)
		var scatter_c: float = lerpf(0.09, 0.03, pas_q)
		var near_s: float = -1.0 if set_piece_spot.y < PITCH_HEIGHT * 0.5 else 1.0
		var dir_s: float = 1.0 if for_home else -1.0
		var c_roll: float = _rng.next_range(0.0, 1.0)
		if (tactics.style == TacticsConfig.PlayStyle.PASSING_GAME and c_roll < 0.28) or (tactics.tempo <= 38 and c_roll < 0.24):
			var edge_tm: MatchAgent = _find_nearest_outfield(for_home, Vector2(PITCH_WIDTH - 156.0 if for_home else 156.0, GOAL_CENTER_Y), taker)
			if edge_tm != null:
				_corner_flight_timer = 0.0
				_ball_curve = Vector2.ZERO
				_play_ground_pass(taker, edge_tm, scatter_c * 0.6, "SHORT CK")
				commentary_logged.emit("%s %s plays the corner short to %s." % [formatted_clock, taker.player.display_name, _surname(edge_tm.player.display_name)])
				return

		# Pick the best aerial attacker currently staged in the box
		var chosen_target: MatchAgent = null
		var best_score: float = -999.0
		var RS := PlayerRoleCatalog.Style
		for ba in _corner_box_attackers:
			if ba.sent_off:
				continue
			var sc: float = float(ba.effective_stat(ba.player.physical)) * 0.55 + float(ba.effective_stat(ba.player.shooting)) * 0.35 + _rng.next_range(-10.0, 14.0)
			if ba.role_style == RS.TARGET_MAN: sc += 14.0
			elif ba.role_style == RS.POACHER or ba.role_style == RS.STOPPER: sc += 8.0
			if ba.slot_role == P.GK: sc += 10.0 # Late trailing keeper target!
			if sc > best_score:
				best_score = sc
				chosen_target = ba

		var aim: Vector2
		if chosen_target != null:
			# Lead slightly toward goalmouth so the attacker attacks the cross in stride
			aim = chosen_target.position + Vector2(14.0 * dir_s, _rng.next_range(-12.0, 12.0))
		else:
			var aim_y: float = GOAL_CENTER_Y + near_s * 44.0 if c_roll < 0.35 else (GOAL_CENTER_Y if c_roll < 0.72 else GOAL_CENTER_Y - near_s * 46.0)
			aim = Vector2(PITCH_WIDTH - 82.0 if for_home else 82.0, aim_y)
		# Keep drop zone safely inside the penalty box (never behind the goal line)
		var min_ax: float = (PITCH_WIDTH - 122.0) if for_home else 54.0
		var max_ax: float = (PITCH_WIDTH - 54.0) if for_home else 122.0
		aim = Vector2(clampf(aim.x, min_ax, max_ax), clampf(aim.y, GOAL_CENTER_Y - 66.0, GOAL_CENTER_Y + 66.0))

		var kind_lbl: String
		var apex: float
		var curve_x: float
		if tactics.tempo >= 68 or (tactics.style == TacticsConfig.PlayStyle.WING_PLAY and c_roll < 0.50):
			kind_lbl = "DRIVEN CK"
			apex = 96.0
			curve_x = dir_s * 32.0
		elif c_roll < 0.52:
			kind_lbl = "INSWINGER"
			apex = 122.0
			curve_x = dir_s * 54.0
		else:
			kind_lbl = "OUTSWINGER"
			apex = 126.0
			curve_x = -dir_s * 44.0

		# Compensate launch aim slightly for lateral curve so ball arcs cleanly into aim
		var flight_t: float = maxf(0.48, (2.0 * apex) / BALL_GRAVITY)
		var launch_aim: Vector2 = aim - Vector2(0.5 * curve_x * flight_t * flight_t * 0.65, 0.0)
		ball_pos = set_piece_spot
		var dir_c: Vector2 = (launch_aim - ball_pos).normalized().rotated(_rng.next_range(-scatter_c, scatter_c))
		var dist_c: float = ball_pos.distance_to(launch_aim)
		var spd_c: float = clampf((dist_c / flight_t) * 1.18, 220.0, 520.0)
		ball_owner = null
		shot_in_flight = false
		ball_height = 2.0
		ball_vz = apex
		ball_vel = dir_c * spd_c
		_ball_curve = Vector2(curve_x, 0.0)
		last_passer = taker
		last_touch_agent = taker
		last_touch_home = for_home
		_offside_flag_active = false
		_offside_flagged_receiver = null
		taker.action_cooldown = 1.05
		taker.kick_anim_timer = 0.30
		taker.dribble_time = 0.0
		if for_home:
			stats.home_passes += 1; stats.home_long_balls += 1
		else:
			stats.away_passes += 1; stats.away_long_balls += 1
		taker.match_passes += 1

		_corner_flight_timer = flight_t + 0.55
		_corner_drop_zone = aim
		_corner_attacking_home = for_home
		_corner_taker_agent = taker
		_corner_target_agent = chosen_target
		pitch_callout.emit(set_piece_spot + Vector2(-28.0 * dir_s, -near_s * 24.0), kind_lbl, Color.html("#93C5FD"))
		sound_triggered.emit(MatchSoundKind.LONG_KICK)
		commentary_logged.emit("%s %s whips in the corner (%s)!" % [formatted_clock, taker.player.display_name, kind_lbl.to_lower()])
	elif sp_type == SP.FREE_KICK:
		var opp_goal := Vector2(PITCH_WIDTH - 18.0 if for_home else 18.0, GOAL_CENTER_Y)
		var dist: float = set_piece_spot.distance_to(opp_goal)
		var dir_s: float = 1.0 if for_home else -1.0
		var mates: Array[MatchAgent] = []
		for a in agents:
			if not a.sent_off and a.is_home == for_home and a != taker: mates.append(a)
		if dist < 320.0:
			var sho_pref: float = 0.78 if taker.player.shooting >= taker.player.passing else 0.56
			if tactics.style == TacticsConfig.PlayStyle.SHOOT_ON_SIGHT: sho_pref += 0.14
			elif tactics.style == TacticsConfig.PlayStyle.PASSING_GAME: sho_pref -= 0.16
			if _rng.chance(clampf(sho_pref, 0.30, 0.90)):
				_take_shot(taker, Vector2(opp_goal.x, GOAL_CENTER_Y + _rng.next_range(-GOAL_HALF_WIDTH * 0.92, GOAL_HALF_WIDTH * 0.92)), 1.08, false)
				ball_vz = 98.0
				commentary_logged.emit("%s %s strikes directly from the free kick!" % [formatted_clock, taker.player.display_name])
			elif _rng.chance(0.55):
				var box_aim := Vector2(PITCH_WIDTH - 78.0 if for_home else 78.0, GOAL_CENTER_Y + _rng.next_range(-46.0, 46.0))
				_launch_lofted_ball(taker, box_aim, 0.07, 128.0, "CLIPPED FK")
				commentary_logged.emit("%s %s clips the free kick into the box!" % [formatted_clock, taker.player.display_name])
			else:
				var lay: MatchAgent = _find_nearest_outfield(for_home, set_piece_spot, taker)
				if lay != null: _play_ground_pass(taker, lay, 0.04, "SHORT FK")
				else: _take_shot(taker, Vector2(opp_goal.x, GOAL_CENTER_Y + _rng.next_range(-GOAL_HALF_WIDTH * 0.9, GOAL_HALF_WIDTH * 0.9)), 1.08, false)
		else:
			var roll: float = _rng.next_range(0.0, 1.0)
			if tactics.style == TacticsConfig.PlayStyle.PASSING_GAME: roll -= 0.14
			elif tactics.style == TacticsConfig.PlayStyle.LONG_BALL: roll += 0.25
			var gk_m: MatchAgent = null
			var near_m: MatchAgent = null
			var wide_m: MatchAgent = null
			var fwd_m: MatchAgent = null
			var near_d: float = 99999.0; var wide_d: float = 99999.0; var fwd_x: float = -99999.0
			for m in mates:
				if m.slot_role == P.GK: gk_m = m; continue
				var md: float = m.position.distance_to(set_piece_spot)
				if md < near_d: near_d = md; near_m = m
				if absf(m.position.y - set_piece_spot.y) > 95.0 and md < wide_d: wide_d = md; wide_m = m
				var fx: float = (m.position.x - set_piece_spot.x) * dir_s
				if (m.slot_role == P.ATT or fx > 120.0) and fx > fwd_x: fwd_x = fx; fwd_m = m
			if roll < 0.42 and near_m != null:
				_play_ground_pass(taker, near_m, 0.04, "SHORT FK")
				commentary_logged.emit("%s %s takes it short to %s." % [formatted_clock, taker.player.display_name, _surname(near_m.player.display_name)])
			elif roll < 0.62 and gk_m != null and taker != gk_m and taker.position.distance_to(gk_m.position) < 340.0:
				stats.def_to_gk_passes += 1
				_play_ground_pass(taker, gk_m, 0.03, "BACK PASS")
				commentary_logged.emit("%s %s resets back to the keeper." % [formatted_clock, taker.player.display_name])
			elif roll < 0.80 and wide_m != null:
				_play_ground_pass(taker, wide_m, 0.05, "WIDE FK")
				commentary_logged.emit("%s %s spreads the free kick wide!" % [formatted_clock, taker.player.display_name])
			elif fwd_m != null:
				_launch_lofted_ball(taker, _clamp_ball(fwd_m.position + Vector2(45.0 * dir_s, 0.0)), 0.08, 132.0, "LONG FK")
				commentary_logged.emit("%s %s picks out %s long!" % [formatted_clock, taker.player.display_name, _surname(fwd_m.player.display_name)])
			elif near_m != null:
				_play_ground_pass(taker, near_m, 0.04, "SHORT FK")
	elif sp_type == SP.GOAL_KICK:
		var ks: int = _get_team_keeper_style(for_home)
		var is_lb: bool = tactics.style == TacticsConfig.PlayStyle.LONG_BALL
		var lc: float = (0.62 if is_lb else 0.34) if ks == TacticsConfig.KeeperStyle.SHOT_STOPPER else ((0.18 if is_lb else 0.04) if ks == TacticsConfig.KeeperStyle.BALL_PLAYING else (0.38 if is_lb else 0.10))
		_pass_to_best_teammate(taker, tactics, 1.0, _rng.chance(lc))


func _play_ground_pass(passer: MatchAgent, receiver: MatchAgent, scatter: float, callout: String) -> void:
	var aim: Vector2 = _clamp_ball(receiver.position + receiver.velocity * 0.22)
	var dir: Vector2 = (aim - passer.position).normalized().rotated(_rng.next_range(-scatter, scatter))
	var dist: float = passer.position.distance_to(aim)
	ball_owner = null
	shot_in_flight = false
	ball_height = 0.0
	ball_vz = 0.0
	ball_vel = dir * clampf(330.0 + dist * 0.72, 340.0, 560.0)
	last_passer = passer
	last_touch_agent = passer
	last_touch_home = passer.is_home
	passer.action_cooldown = 0.45
	passer.kick_anim_timer = 0.22
	passer.dribble_time = 0.0
	if passer.is_home: stats.home_passes += 1
	else: stats.away_passes += 1
	passer.match_passes += 1
	if not callout.is_empty():
		pitch_callout.emit(passer.position + Vector2(0, -34), callout, Color.html("#A7F3D0"))
	sound_triggered.emit(MatchSoundKind.PASS)


func debug_force_penalty(attacker_is_home: bool) -> void:
	_begin_penalty_duel(attacker_is_home, null)


func _ai_lock_penalty_choice() -> void:
	_penalty_ai_locked = true
	if not penalty_attacker_home:
		# Away AI is shooting
		var style_r: float = _rng.next_range(0.0, 1.0)
		var st: int = MatchCommand.PenaltyStyle.PANENKA if style_r < 0.12 else (MatchCommand.PenaltyStyle.POWER if style_r < 0.48 else MatchCommand.PenaltyStyle.PLACED)
		var z: int = MatchCommand.PenaltyZone.TOP_CENTER if st == MatchCommand.PenaltyStyle.PANENKA else _rng.next_int(0, 6)
		_penalty_aim_choice = z
		_penalty_style_choice = st
		penalty_side_locked.emit(true)
	else:
		# Away AI is defending GK
		var dive_r: float = _rng.next_range(0.0, 1.0)
		var dz: int = MatchCommand.PenaltyZone.LOW_CENTER if dive_r < 0.14 else ([0, 2, 3, 5][_rng.next_int(0, 4)])
		_penalty_dive_choice = dz
		penalty_side_locked.emit(false)
	if _penalty_aim_choice >= 0 and _penalty_dive_choice >= 0:
		_resolve_penalty_duel()


func _begin_penalty_duel(attacker_is_home: bool, shooter_hint: MatchAgent) -> void:
	if attacker_is_home: stats.home_penalties += 1
	else: stats.away_penalties += 1
	penalty_attacker_home = attacker_is_home
	penalty_timer = PENALTY_DECISION_SECONDS
	_penalty_aim_choice = -1
	_penalty_style_choice = MatchCommand.PenaltyStyle.PLACED
	_penalty_dive_choice = -1
	_penalty_ai_locked = false
	_penalty_ai_think_timer = _rng.next_range(0.85, 1.65)

	_penalty_shooter = _resolve_role_agent(attacker_is_home, "penalty", Vector2(PITCH_WIDTH - 102.0 if attacker_is_home else 102.0, GOAL_CENTER_Y))
	if _penalty_shooter == null or _penalty_shooter.slot_role == CharacterEnums.PlayerPosition.GK:
		_penalty_shooter = shooter_hint if (shooter_hint != null and not shooter_hint.sent_off and shooter_hint.slot_role != CharacterEnums.PlayerPosition.GK) else null
	if _penalty_shooter == null:
		var best_sho: int = -1
		for a in agents:
			if not a.sent_off and a.is_home == attacker_is_home and a.slot_role != CharacterEnums.PlayerPosition.GK and a.player.shooting > best_sho:
				best_sho = a.player.shooting; _penalty_shooter = a
	_penalty_gk = null
	for a in agents:
		if not a.sent_off and a.is_home != attacker_is_home and a.slot_role == CharacterEnums.PlayerPosition.GK:
			_penalty_gk = a; break
	if _penalty_gk == null:
		for a in agents:
			if not a.sent_off and a.is_home != attacker_is_home:
				_penalty_gk = a; break

	var spot := Vector2(PITCH_WIDTH - 102.0 if attacker_is_home else 102.0, GOAL_CENTER_Y)
	ball_owner = null; gk_holding_ball = false; ball_vel = Vector2.ZERO; ball_height = 0.0; ball_vz = 0.0; ball_pos = spot
	if _penalty_shooter != null: _penalty_shooter.position = spot + Vector2(-18.0 if attacker_is_home else 18.0, 0.0)
	if _penalty_gk != null: _penalty_gk.position = Vector2(PITCH_WIDTH - 28.0 if attacker_is_home else 28.0, GOAL_CENTER_Y)
	for a in agents:
		if a.sent_off or a == _penalty_shooter or a == _penalty_gk: continue
		a.position = Vector2(minf(a.position.x, PITCH_WIDTH - 175.0) if attacker_is_home else maxf(a.position.x, 175.0), a.position.y)

	phase = MatchCommand.MatchPhase.PENALTY_DUEL
	_record_stoppage(0.85)
	pitch_callout.emit(spot + Vector2(0, -38), "PENALTY!", Color.html("#FACC15"))
	commentary_logged.emit("%d' PENALTY awarded to %s!" % [match_minute, home_club_name if attacker_is_home else away_club_name])
	penalty_duel_started.emit(attacker_is_home, _penalty_shooter, _penalty_gk)


func _resolve_penalty_duel() -> void:
	var PS := MatchCommand.PenaltyStyle
	var aim: int = _penalty_aim_choice if _penalty_aim_choice >= 0 else _rng.next_int(0, 6)
	var style: int = _penalty_style_choice if _penalty_aim_choice >= 0 else PS.PLACED
	if style == PS.PANENKA:
		aim = MatchCommand.PenaltyZone.TOP_CENTER
	var dive: int = _penalty_dive_choice if _penalty_dive_choice >= 0 else _rng.next_int(0, 6)

	var aim_col: int = MatchCommand.penalty_zone_col(aim)
	var aim_top: bool = MatchCommand.penalty_zone_is_top(aim)
	var dive_col: int = MatchCommand.penalty_zone_col(dive)
	var dive_top: bool = MatchCommand.penalty_zone_is_top(dive)

	var goal_x: float = PITCH_WIDTH - 8.0 if penalty_attacker_home else 8.0
	var target_y: float = GOAL_CENTER_Y - GOAL_HALF_WIDTH * 0.72 if aim_col == 0 else (GOAL_CENTER_Y + GOAL_HALF_WIDTH * 0.72 if aim_col == 2 else GOAL_CENTER_Y)
	var dive_y: float = GOAL_CENTER_Y - GOAL_HALF_WIDTH * 0.70 if dive_col == 0 else (GOAL_CENTER_Y + GOAL_HALF_WIDTH * 0.70 if dive_col == 2 else GOAL_CENTER_Y)
	if _penalty_gk != null:
		_penalty_gk.position = Vector2(PITCH_WIDTH - 28.0 if penalty_attacker_home else 28.0, dive_y)

	var sho: float = _penalty_shooter.effective_stat(_penalty_shooter.player.shooting) if _penalty_shooter != null else 70.0
	if is_agent_captain(_penalty_shooter):
		sho += 3.5
	var gk_ref: float = _penalty_gk.effective_stat(_penalty_gk.player.reflexes) if _penalty_gk != null else 68.0
	var gk_div: float = _penalty_gk.effective_stat(_penalty_gk.player.diving) if _penalty_gk != null else 68.0
	var gk_han: float = _penalty_gk.effective_stat(_penalty_gk.player.handling) if _penalty_gk != null else 68.0
	var gk_score: float = gk_ref * 0.45 + gk_div * 0.35 + gk_han * 0.20

	if penalty_attacker_home: stats.home_shots += 1
	else: stats.away_shots += 1
	if _penalty_shooter != null: _penalty_shooter.match_shots += 1

	# 1. Miss / Crossbar risk (varies by Shot Style & Top-bins risk)
	var miss_prob: float = lerpf(0.09, 0.03, clampf(sho / 100.0, 0.0, 1.0))
	if style == PS.POWER:
		miss_prob += 0.075 + (0.03 if aim_top else 0.0)
	elif style == PS.PANENKA:
		miss_prob = 0.05
	elif aim_top:
		miss_prob += 0.02

	if _rng.chance(miss_prob):
		var is_bar: bool = aim_top and _rng.chance(0.55)
		var out_tag: String = "CROSSBAR" if is_bar else "WIDE"
		penalty_resolved.emit(penalty_attacker_home, aim, style, dive, out_tag)
		penalty_duel_ended.emit()
		pitch_callout.emit(Vector2(goal_x + (-48.0 if penalty_attacker_home else 48.0), target_y), "CROSSBAR!" if is_bar else "WIDE!", Color.html("#FBBF24" if is_bar else "#E2E8F0"))
		commentary_logged.emit("%d' %s!" % [match_minute, "Penalty rattles the crossbar!" if is_bar else "Penalty blasted wide!"])
		sound_triggered.emit(MatchSoundKind.POST_CLANG if is_bar else MatchSoundKind.WIDE_MISS)
		phase = MatchCommand.MatchPhase.SECOND_HALF if _half_time_triggered else MatchCommand.MatchPhase.FIRST_HALF
		if _penalty_gk != null:
			_set_gk_hold_in_hands(_penalty_gk)
			_penalty_gk.action_cooldown = 0.25
		return

	# 2. Save probability by style + 6-zone match
	var save_prob: float = 0.0
	if style == PS.PANENKA:
		if dive_col == 1:
			save_prob = 0.92 # GK stayed center -> easy catch!
		else:
			save_prob = 0.0 # GK dived away -> unstoppable Panenka!
	elif aim == dive:
		# Exact 6-zone read!
		var base_sv: float = 0.48 if style == PS.POWER else 0.78
		save_prob = clampf(base_sv + (gk_score - sho) * 0.007, 0.30, 0.92)
	elif aim_col == dive_col:
		# Right horizontal side, wrong height -> fingertip reach chance
		var base_side: float = 0.20 if style == PS.POWER else (0.36 if not aim_top else 0.26)
		save_prob = clampf(base_side + (gk_div - sho) * 0.006, 0.12, 0.56)

	if save_prob > 0.0 and _rng.chance(save_prob):
		if _penalty_shooter != null: _penalty_shooter.match_shots_on_target += 1
		var is_parry: bool = style == PS.POWER and _rng.chance(0.50)
		var sv_tag: String = "PARRIED" if is_parry else "SAVED"
		if _penalty_gk != null:
			_penalty_gk.match_saves += 1
			if _penalty_gk.is_home: stats.home_saves += 1
			else: stats.away_saves += 1
			save_made.emit(_penalty_gk.is_home, _penalty_gk)
			if is_parry:
				ball_owner = null; gk_holding_ball = false
				ball_vel = Vector2((-1.0 if penalty_attacker_home else 1.0) * 240.0, _rng.next_range(-140.0, 140.0))
				ball_height = 6.0; ball_vz = 60.0
			else:
				_set_gk_hold_in_hands(_penalty_gk)
			_penalty_gk.action_cooldown = 0.30
		penalty_resolved.emit(penalty_attacker_home, aim, style, dive, sv_tag)
		penalty_duel_ended.emit()
		pitch_callout.emit(Vector2(goal_x + (-48.0 if penalty_attacker_home else 48.0), dive_y), "PARRIED!" if is_parry else "SAVED!", Color.html("#67E8F9"))
		var sv_desc: String = "reads the Panenka and catches it calmly!" if style == PS.PANENKA else ("parries the power penalty away!" if is_parry else "makes a brilliant penalty save!")
		commentary_logged.emit("%d' %s %s" % [match_minute, _penalty_gk.player.display_name if _penalty_gk != null else "The keeper", sv_desc])
		sound_triggered.emit(MatchSoundKind.PARRY if is_parry else MatchSoundKind.SAVE)
		phase = MatchCommand.MatchPhase.SECOND_HALF if _half_time_triggered else MatchCommand.MatchPhase.FIRST_HALF
	else:
		if _penalty_shooter != null: _penalty_shooter.match_shots_on_target += 1
		var goal_tag: String = "PANENKA" if style == PS.PANENKA else "GOAL"
		penalty_resolved.emit(penalty_attacker_home, aim, style, dive, goal_tag)
		penalty_duel_ended.emit()
		last_touch_agent = _penalty_shooter
		last_touch_home = penalty_attacker_home
		last_passer = null
		ball_pos = Vector2(goal_x, target_y)
		if style == PS.PANENKA:
			commentary_logged.emit("%d' AUDACIOUS PANENKA! %s chips it right down the middle!" % [match_minute, _penalty_shooter.player.display_name if _penalty_shooter != null else "Shooter"])
		_on_goal(penalty_attacker_home)


func _try_claim_loose_ball(a: MatchAgent, bonus: float) -> void:
	var P := CharacterEnums.PlayerPosition
	if shot_in_flight and a.slot_role == P.GK and a.is_home != last_touch_home:
		var line_d: float = a.position.x if a.is_home else (PITCH_WIDTH - a.position.x)
		if active_shot_type == ShotType.CHIP and ball_height > 22.0 and line_d > 50.0:
			a.action_cooldown = 0.45
			return
		var gk_r: float
		var type_mod: float = 0.0
		var parry_rate: float = 0.30
		match active_shot_type:
			ShotType.LOW_DRIVE:
				gk_r = (a.effective_stat(a.player.reflexes) * 0.45 + a.effective_stat(a.player.diving) * 0.30 + a.effective_stat(a.player.positioning) * 0.15 + a.effective_stat(a.player.handling) * 0.10) * bonus
				parry_rate = 0.36
			ShotType.FINESSE:
				gk_r = (a.effective_stat(a.player.diving) * 0.45 + a.effective_stat(a.player.positioning) * 0.30 + a.effective_stat(a.player.reflexes) * 0.15 + a.effective_stat(a.player.handling) * 0.10) * bonus
				type_mod = -0.02
				parry_rate = 0.28
			ShotType.TRIVELA:
				gk_r = (a.effective_stat(a.player.diving) * 0.45 + a.effective_stat(a.player.positioning) * 0.25 + a.effective_stat(a.player.reflexes) * 0.20 + a.effective_stat(a.player.handling) * 0.10) * bonus
				type_mod = -0.04
				parry_rate = 0.32
			ShotType.POWER:
				gk_r = (a.effective_stat(a.player.reflexes) * 0.35 + a.effective_stat(a.player.handling) * 0.30 + a.effective_stat(a.player.diving) * 0.25 + a.effective_stat(a.player.positioning) * 0.10) * bonus
				type_mod = -0.02
				parry_rate = 0.48
			ShotType.CHIP:
				gk_r = (a.effective_stat(a.player.positioning) * 0.45 + a.effective_stat(a.player.handling) * 0.30 + a.effective_stat(a.player.diving) * 0.15 + a.effective_stat(a.player.reflexes) * 0.10) * bonus
				type_mod = 0.04 if line_d <= 48.0 else -0.08
				parry_rate = 0.08
			_:
				gk_r = (a.effective_stat(a.player.reflexes) * 0.50 + a.effective_stat(a.player.positioning) * 0.25 + a.effective_stat(a.player.diving) * 0.15 + a.effective_stat(a.player.handling) * 0.10) * bonus
				parry_rate = 0.32
		var sho_s: float = last_touch_agent.effective_stat(last_touch_agent.player.shooting) if last_touch_agent != null else 68.0
		var ks: int = _get_team_keeper_style(a.is_home)
		var s_mod: float = 0.05 if ks == TacticsConfig.KeeperStyle.SHOT_STOPPER else (-0.04 if (ks == TacticsConfig.KeeperStyle.SWEEPER_KEEPER and line_d > 56.0) else 0.0)
		if _rng.chance(clampf(0.82 + (gk_r - sho_s) * 0.0055 + s_mod + type_mod, 0.54, 0.95)):
			if a.is_home: stats.home_saves += 1
			else: stats.away_saves += 1
			a.match_saves += 1
			if last_touch_agent != null: last_touch_agent.match_shots_on_target += 1
			if last_touch_home: stats.home_shots_on_target += 1
			else: stats.away_shots_on_target += 1
			shot_in_flight = false; _ball_curve = Vector2.ZERO; last_passer = null; last_touch_home = a.is_home; last_touch_agent = a
			a.action_cooldown = 0.45; a.dribble_time = 0.0
			save_made.emit(a.is_home, a)

			if ball_vel.length() > 460.0 and _rng.chance(parry_rate):
				var push_y: float = 1.0 if ball_pos.y >= GOAL_CENTER_Y else -1.0
				if _rng.chance(0.46):
					pitch_callout.emit(a.position + Vector2(0, -36), "TIPPED WIDE!", Color.html("#67E8F9"))
					commentary_logged.emit("%s %s tips it round the post — corner!" % [formatted_clock, a.player.display_name])
					sound_triggered.emit(MatchSoundKind.PARRY)
					_begin_set_piece(MatchCommand.SetPieceType.CORNER, not a.is_home, Vector2(22.0 if a.is_home else PITCH_WIDTH - 22.0, PITCH_HEIGHT - 22.0 if push_y > 0 else 22.0))
					return
				ball_owner = null
				ball_vel = Vector2((1.0 if a.is_home else -1.0) * _rng.next_range(180.0, 290.0), push_y * _rng.next_range(110.0, 210.0))
				ball_height = 3.0; ball_vz = 62.0
				pitch_callout.emit(a.position + Vector2(0, -36), "PARRIED!", Color.html("#67E8F9"))
				commentary_logged.emit("%s Parried by %s — loose in the box!" % [formatted_clock, a.player.display_name])
				sound_triggered.emit(MatchSoundKind.PARRY)
				return
			_set_gk_hold_in_hands(a)
			a.action_cooldown = 0.35
			pitch_callout.emit(a.position + Vector2(0, -36), "SAVED!", Color.html("#67E8F9"))
			commentary_logged.emit("%d' Great save by %s!" % [match_minute, a.player.display_name])
			sound_triggered.emit(MatchSoundKind.SAVE)
		else:
			a.action_cooldown = 0.55
		return

	if last_touch_home != a.is_home:
		if shot_in_flight and _rng.chance(0.58):
			shot_in_flight = false
			if a.is_home: stats.home_interceptions += 1
			else: stats.away_interceptions += 1
			a.match_interceptions += 1
			var near_own: bool = a.position.x < 160.0 if a.is_home else a.position.x > PITCH_WIDTH - 160.0
			if near_own and _rng.chance(0.45):
				pitch_callout.emit(a.position + Vector2(0, -32), "BLOCKED!", Color.html("#CBD5E1"))
				commentary_logged.emit("%s Shot deflected behind by %s — corner!" % [formatted_clock, a.player.display_name])
				_begin_set_piece(MatchCommand.SetPieceType.CORNER, not a.is_home, Vector2(22.0 if a.is_home else PITCH_WIDTH - 22.0, 22.0 if a.position.y < GOAL_CENTER_Y else PITCH_HEIGHT - 22.0))
				return
			ball_vel = Vector2(-ball_vel.x * 0.45, ball_vel.y * 0.5 + _rng.next_range(-90.0, 90.0))
			ball_vz = 55.0; a.action_cooldown = 0.35
			pitch_callout.emit(a.position + Vector2(0, -32), "BLOCKED!", Color.html("#CBD5E1"))
			commentary_logged.emit("%s Shot blocked by %s!" % [formatted_clock, a.player.display_name])
			return
		elif not shot_in_flight:
			if a.is_home: stats.home_interceptions += 1
			else: stats.away_interceptions += 1
			a.match_interceptions += 1
			if _rng.chance(0.16):
				commentary_logged.emit("%s Intercepted by %s!" % [formatted_clock, a.player.display_name])
		last_passer = null

	if _offside_flag_active and not shot_in_flight and last_touch_home == a.is_home and a == _offside_flagged_receiver:
		_offside_flag_active = false; _offside_flagged_receiver = null
		if a.is_home: stats.home_offsides += 1
		else: stats.away_offsides += 1
		sound_triggered.emit(MatchSoundKind.WHISTLE)
		pitch_callout.emit(a.position + Vector2(0, -34), "OFFSIDE!", Color.html("#FBBF24"))
		commentary_logged.emit("%d' OFFSIDE! Flag raised against %s — free kick." % [match_minute, a.player.display_name])
		_begin_set_piece(MatchCommand.SetPieceType.FREE_KICK, not a.is_home, _clamp_to_pitch(a.position))
		return
	if last_touch_home != a.is_home or a != _offside_flagged_receiver:
		_offside_flag_active = false; _offside_flagged_receiver = null

	if _throw_in_taker != null:
		if a == _throw_in_taker:
			_last_throw_self_passes += 1
			return
		# Any other player touching the ball clears throw-in immunity
		_throw_in_taker = null
		_throw_in_immune_timer = 0.0

	var opp_touch: bool = last_touch_home != a.is_home
	if a.slot_role == P.GK and opp_touch and _is_in_own_box(a):
		_set_gk_hold_in_hands(a)
		return

	# Open-play first-time volley on bouncing balls inside the opponent's penalty box!
	var opp_goal_x: float = PITCH_WIDTH - 16.0 if a.is_home else 16.0
	var dist_opp_goal: float = a.position.distance_to(Vector2(opp_goal_x, GOAL_CENTER_Y))
	if a.slot_role != P.GK and not shot_in_flight and ball_height >= 3.5 and ball_height <= 15.0 and dist_opp_goal < 152.0:
		var v_chance: float = 0.62 if a.role_style in [PlayerRoleCatalog.Style.POACHER, PlayerRoleCatalog.Style.TARGET_MAN, PlayerRoleCatalog.Style.INSIDE_FORWARD] else 0.44
		if _rng.chance(v_chance):
			var nearest_d: MatchAgent = _find_nearest_opponent(a)
			var under_p: bool = nearest_d != null and a.position.distance_to(nearest_d.position) < 34.0
			var v_aim: Vector2 = _choose_shot_aim(a, opp_goal_x, ShotType.VOLLEY, under_p)
			_take_shot(a, v_aim, 1.02, under_p, ShotType.VOLLEY)
			return

	ball_owner = a; gk_holding_ball = false; shot_in_flight = false; _ball_curve = Vector2.ZERO; ball_height = 0.0; ball_vz = 0.0
	last_touch_home = a.is_home; last_touch_agent = a
	a.action_cooldown = 0.20; a.dribble_time = 0.0


func _update_ball(dt: float) -> void:
	if ball_owner != null:
		return
	if ball_height > 0.0 or ball_vz != 0.0:
		ball_vz -= BALL_GRAVITY * dt
		ball_height += ball_vz * dt
		if ball_height > 2.0 and _ball_curve.length_squared() > 0.01:
			ball_vel += _ball_curve * dt
			_ball_curve *= pow(0.35, dt)
		if ball_height <= 0.0:
			ball_height = 0.0
			_ball_curve = Vector2.ZERO
			ball_vz = (-ball_vz * 0.40) if absf(ball_vz) > 45.0 else 0.0
	ball_pos += ball_vel * dt
	ball_vel *= pow(0.72 if ball_height > 4.0 else 0.48, dt)

	var in_goal_y: bool = absf(ball_pos.y - GOAL_CENTER_Y) <= GOAL_HALF_WIDTH
	var hit_post: bool = absf(absf(ball_pos.y - GOAL_CENTER_Y) - GOAL_HALF_WIDTH) <= 9.0
	if ball_pos.x >= PITCH_WIDTH - PLAY_MARGIN_X and in_goal_y:
		_on_goal(true); return
	if ball_pos.x <= PLAY_MARGIN_X and in_goal_y:
		_on_goal(false); return

	if ball_pos.x < PLAY_MARGIN_X:
		if shot_in_flight and hit_post:
			pitch_callout.emit(Vector2(40, ball_pos.y), "POST!", Color.html("#FBBF24"))
			commentary_logged.emit("%d' Off the post!" % match_minute)
			sound_triggered.emit(MatchSoundKind.POST_CLANG)
			ball_pos = Vector2(PLAY_MARGIN_X + 3.0, ball_pos.y)
			ball_vel = Vector2(maxf(220.0, absf(ball_vel.x) * 0.72), ball_vel.y + _rng.next_range(-80.0, 80.0))
			shot_in_flight = false
		elif not last_touch_home:
			if shot_in_flight:
				commentary_logged.emit("%d' Shot goes wide" % match_minute)
				sound_triggered.emit(MatchSoundKind.WIDE_MISS)
			_begin_set_piece(MatchCommand.SetPieceType.GOAL_KICK, true, Vector2(54.0, GOAL_CENTER_Y + _rng.next_range(-30.0, 30.0)))
		else:
			_begin_set_piece(MatchCommand.SetPieceType.CORNER, false, Vector2(22.0, 22.0 if ball_pos.y < GOAL_CENTER_Y else PITCH_HEIGHT - 22.0))
		return

	if ball_pos.x > PITCH_WIDTH - PLAY_MARGIN_X:
		if shot_in_flight and hit_post:
			pitch_callout.emit(Vector2(PITCH_WIDTH - 56, ball_pos.y), "POST!", Color.html("#FBBF24"))
			commentary_logged.emit("%d' Off the post!" % match_minute)
			sound_triggered.emit(MatchSoundKind.POST_CLANG)
			ball_pos = Vector2(PITCH_WIDTH - PLAY_MARGIN_X - 3.0, ball_pos.y)
			ball_vel = Vector2(-maxf(220.0, absf(ball_vel.x) * 0.72), ball_vel.y + _rng.next_range(-80.0, 80.0))
			shot_in_flight = false
		elif last_touch_home:
			if shot_in_flight:
				commentary_logged.emit("%d' Shot goes wide" % match_minute)
				sound_triggered.emit(MatchSoundKind.WIDE_MISS)
			_begin_set_piece(MatchCommand.SetPieceType.GOAL_KICK, false, Vector2(PITCH_WIDTH - 54.0, GOAL_CENTER_Y + _rng.next_range(-30.0, 30.0)))
		else:
			_begin_set_piece(MatchCommand.SetPieceType.CORNER, true, Vector2(PITCH_WIDTH - 22.0, 22.0 if ball_pos.y < GOAL_CENTER_Y else PITCH_HEIGHT - 22.0))
		return

	if ball_pos.y < PLAY_MARGIN_Y or ball_pos.y > PITCH_HEIGHT - PLAY_MARGIN_Y:
		var ty: float = PLAY_MARGIN_Y + 2.0 if ball_pos.y < PLAY_MARGIN_Y else (PITCH_HEIGHT - PLAY_MARGIN_Y - 2.0)
		_begin_set_piece(MatchCommand.SetPieceType.THROW_IN, not last_touch_home, Vector2(clampf(ball_pos.x, 60.0, PITCH_WIDTH - 60.0), ty))


func _update_away_ai_tactics() -> void:
	var min_n: int = match_minute
	var diff: int = stats.away_goals - stats.home_goals
	if min_n >= 56 and not _away_style_switch_done and diff < 0 and stats.away_shots + 2 <= stats.home_shots:
		_away_style_switch_done = true
		away_tactics.style = TacticsConfig.PlayStyle.WING_PLAY if away_tactics.style == TacticsConfig.PlayStyle.COUNTER_ATTACK else TacticsConfig.PlayStyle.COUNTER_ATTACK
		commentary_logged.emit("%d' %s adapt tactics -> %s" % [min_n, away_club_name, TacticsConfig.style_label(away_tactics.style)])
	if min_n >= 68 and not _away_late_shift_done and diff < 0:
		_away_late_shift_done = true
		queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, false, 82))
	if min_n >= 78 and not _away_desperate_press_done and diff < 0:
		_away_desperate_press_done = true
		queue_command(MatchCommand.make(MatchCommand.CommandType.SET_PRESSING, false, 85))
	if min_n >= 80 and not _away_protect_lead_done and diff == 1:
		_away_protect_lead_done = true
		queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, false, 32))
	if min_n >= 60 and not _away_sub1_done: _away_sub1_done = true; _try_queue_away_sub()
	if min_n >= 70 and not _away_sub2_done: _away_sub2_done = true; _try_queue_away_sub()
	if min_n >= 78 and not _away_sub3_done: _away_sub3_done = true; _try_queue_away_sub()


func _try_queue_away_sub() -> void:
	if penalty_remote_pvp or away_subs_used >= MAX_SUBS_PER_MATCH or away_bench.is_empty():
		return
	var tired: MatchAgent = null
	var min_stam: float = 82.0
	for a in agents:
		if not a.is_home and not a.sent_off and a.slot_role != CharacterEnums.PlayerPosition.GK and a.stamina < min_stam:
			min_stam = a.stamina; tired = a
	if tired == null:
		return
	var fresh: CharacterData = null
	var best_fit: float = -1.0
	var best_ovr: int = -1
	for p in away_bench:
		var fit: float = SquadManager.get_role_fit_multiplier(p.position, tired.slot_role)
		if fit > best_fit or (is_equal_approx(fit, best_fit) and p.overall > best_ovr):
			best_fit = fit; best_ovr = p.overall; fresh = p
	if fresh != null:
		queue_command(MatchCommand.make(MatchCommand.CommandType.SUBSTITUTE, false, 0, tired.player.player_id, fresh.player_id))


func _on_goal(home_scored: bool) -> void:
	if home_scored:
		stats.home_goals += 1; stats.home_shots_on_target += 1
	else:
		stats.away_goals += 1; stats.away_shots_on_target += 1

	var scorer: MatchAgent = last_touch_agent if (last_touch_agent != null and not last_touch_agent.sent_off and last_touch_agent.is_home == home_scored) else null
	if scorer == null:
		scorer = _find_nearest_outfield(home_scored, ball_pos, null)
	if scorer == null and not agents.is_empty():
		scorer = agents[0]
	var assister: MatchAgent = last_passer if (last_passer != null and last_passer.is_home == home_scored and last_passer != scorer) else null

	scorer.match_goals += 1
	scorer.match_shots_on_target += 1
	if assister != null:
		assister.match_assists += 1
	_record_stoppage(0.85)
	for a in agents:
		if not a.sent_off and a.is_home != home_scored and (a.slot_role == CharacterEnums.PlayerPosition.GK or a.slot_role == CharacterEnums.PlayerPosition.DEF):
			a.match_goals_conceded += 1

	var club: String = home_club_name if home_scored else away_club_name
	var assist_txt: String = (" (ast. %s)" % _surname(assister.player.display_name)) if assister != null else ""
	var prefix: String = ("%d'" % match_minute) if phase == MatchCommand.MatchPhase.PENALTY_DUEL else formatted_clock
	timeline_events.append({"minute": match_minute, "kind": TimelineEventKind.GOAL, "is_home": home_scored, "label": "%s GOAL! %s%s" % [prefix, scorer.player.display_name, assist_txt]})
	commentary_logged.emit("%s GOAL! %s%s scores for %s (%d–%d)" % [prefix, scorer.player.display_name, assist_txt, club, stats.home_goals, stats.away_goals])

	last_goal_home = home_scored
	ball_owner = null; shot_in_flight = false; ball_height = 0.0; ball_vz = 0.0
	ball_pos = Vector2(PITCH_WIDTH - 8.0 if home_scored else 8.0, clampf(ball_pos.y, GOAL_CENTER_Y - GOAL_HALF_WIDTH + 8.0, GOAL_CENTER_Y + GOAL_HALF_WIDTH - 8.0))
	goal_celebration_timer = GOAL_CELEBRATION_SECONDS
	phase = MatchCommand.MatchPhase.GOAL_CELEBRATION
	_flush_pending_subs(false)

	last_goal_replay_frames.clear()
	for rf in _replay_ring:
		last_goal_replay_frames.append(rf)
	goal_scored.emit(home_scored, scorer, assister)


func _reset_kickoff(home_starts: bool, freeze_duration: float = 0.65) -> void:
	ball_pos = Vector2(PITCH_WIDTH * 0.5, PITCH_HEIGHT * 0.5)
	ball_vel = Vector2.ZERO; ball_height = 0.0; ball_vz = 0.0
	ball_trail.clear(); shot_in_flight = false; last_passer = null
	current_set_piece = MatchCommand.SetPieceType.NONE
	_loose_ball_stuck_timer = 0.0
	_offside_flag_active = false; _offside_flagged_receiver = null
	_throw_in_taker = null; _throw_in_immune_timer = 0.0
	_replay_ring.clear()
	_kickoff_freeze_timer = freeze_duration

	for a in agents:
		if a.sent_off: continue
		var safe_x: float = minf(_get_base_line_x(a.slot_role, true), PITCH_WIDTH * 0.44) if a.is_home else maxf(_get_base_line_x(a.slot_role, false), PITCH_WIDTH * 0.56)
		a.position = Vector2(safe_x, lerpf(64.0, PITCH_HEIGHT - 64.0, a.anchor_y_ratio))
		a.velocity = Vector2.ZERO; a.action_cooldown = 0.25; a.dribble_time = 0.0

	ball_owner = _find_nearest_outfield(home_starts, ball_pos, null)
	if ball_owner != null:
		ball_owner.position = ball_pos + Vector2(-14.0 if home_starts else 14.0, 0.0)
		last_touch_home = home_starts
		last_touch_agent = ball_owner


func _find_nearest_outfield(is_home: bool, point: Vector2, exclude: MatchAgent) -> MatchAgent:
	var best: MatchAgent = null
	var best_d: float = 1e18
	for a in agents:
		if a.sent_off or a.is_home != is_home or a.slot_role == CharacterEnums.PlayerPosition.GK or a == exclude:
			continue
		var d: float = a.position.distance_squared_to(point)
		if d < best_d:
			best_d = d; best = a
	return best


func _find_nearest_opponent(agent: MatchAgent) -> MatchAgent:
	var best: MatchAgent = null
	var best_d: float = 1e18
	for a in agents:
		if a.sent_off or a.is_home == agent.is_home:
			continue
		var d: float = a.position.distance_squared_to(agent.position)
		if d < best_d:
			best_d = d; best = a
	return best


static func _clamp_to_pitch(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, PLAY_MARGIN_X, PITCH_WIDTH - PLAY_MARGIN_X), clampf(p.y, PLAY_MARGIN_Y, PITCH_HEIGHT - PLAY_MARGIN_Y))


static func _clamp_ball(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, PLAY_MARGIN_X + 2.0, PITCH_WIDTH - PLAY_MARGIN_X - 2.0), clampf(p.y, PLAY_MARGIN_Y + 2.0, PITCH_HEIGHT - PLAY_MARGIN_Y - 2.0))


static func _surname(full_name: String) -> String:
	var parts: PackedStringArray = full_name.strip_edges().split(" ")
	return parts[parts.size() - 1] if not parts.is_empty() else full_name
