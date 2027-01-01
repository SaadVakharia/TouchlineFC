class_name HeadlessMatchRunner
extends Node

## Server-authoritative headless Godot 7v7 match runner.
## Spawned by TouchlineFC/server/index.mjs when both players ready up:
##   godot --headless --path TouchlineFC -- --mp-server-match --ws-url=ws://127.0.0.1:8787 --room=CODE --seed=12345
## Runs MatchSimulationEngine at 60Hz independent of any browser tab, streams 20Hz SNAPSHOTs
## and discrete EV_* events to both Host (Home) and Guest (Away), and exits cleanly on Full Time.

var _ws_url: String = "ws://127.0.0.1:8787"
var _room_code: String = ""
var _seed_val: int = 1337
var _socket: WebSocketPeer = null
var _attached: bool = false
var _started: bool = false
var _finished: bool = false

var _engine: MatchSimulationEngine = MatchSimulationEngine.new()
var _last_wall_msec: int = 0
var _sim_accum: float = 0.0
var _snap_accum: float = 0.0
var _idle_timeout: float = 20.0
var _post_ft_timer: float = 0.0


func start_runner(ws_url: String, room_code: String, seed_val: int) -> void:
	_ws_url = ws_url
	_room_code = room_code
	_seed_val = seed_val
	_wire_engine_signals()

	_socket = WebSocketPeer.new()
	_socket.outbound_buffer_size = 262144
	_socket.inbound_buffer_size = 262144
	var err: Error = _socket.connect_to_url(_ws_url)
	if err != OK:
		push_error("[HeadlessMatchRunner] Failed to connect to %s (err=%d)" % [_ws_url, err])
		get_tree().quit(1)
		return
	print("[HeadlessMatchRunner] Connecting to %s for room %s..." % [_ws_url, _room_code])


func _wire_engine_signals() -> void:
	_engine.sound_triggered.connect(func(kind: int) -> void:
		_send_event("EV_SFX", {"k": kind})
	)
	_engine.pitch_callout.connect(func(pos: Vector2, text: String, col: Color) -> void:
		_send_event("EV_CALLOUT", {"x": snappedf(pos.x, 1.0), "y": snappedf(pos.y, 1.0), "t": text, "c": col.to_html(true)})
	)
	_engine.added_time_announced.connect(func(extra: int) -> void:
		_send_event("EV_ADDED", {"e": extra})
	)
	_engine.var_check_started.connect(func(reason: int, for_home: bool, subject: String) -> void:
		_send_event("EV_VAR_START", {"r": reason, "h": for_home, "s": subject})
	)
	_engine.var_check_resolved.connect(func(reason: int, for_home: bool, outcome: String, overturned: bool) -> void:
		_send_event("EV_VAR_RES", {"r": reason, "h": for_home, "o": outcome, "ov": overturned})
	)
	_engine.commentary_logged.connect(func(line: String) -> void:
		_send_event("EV_COMM", {"t": line})
	)
	_engine.goal_scored.connect(func(home_scored: bool, scorer: MatchSimulationEngine.MatchAgent, assister: MatchSimulationEngine.MatchAgent) -> void:
		_send_event("EV_GOAL", {
			"h": home_scored,
			"si": _engine.agents.find(scorer),
			"ai": _engine.agents.find(assister),
		})
	)
	_engine.half_time_started.connect(func() -> void:
		_send_event("EV_HT", {})
	)
	_engine.second_half_started.connect(func() -> void:
		_send_event("EV_2H", {})
	)
	_engine.penalty_duel_started.connect(func(att_home: bool, shooter: MatchSimulationEngine.MatchAgent, gk: MatchSimulationEngine.MatchAgent) -> void:
		_send_event("EV_PEN_START", {
			"ah": att_home,
			"si": _engine.agents.find(shooter),
			"gi": _engine.agents.find(gk),
		})
	)
	_engine.penalty_side_locked.connect(func(is_attacker: bool) -> void:
		_send_event("EV_PEN_LOCK", {"a": is_attacker})
	)
	_engine.penalty_resolved.connect(func(_att_home: bool, aim_zone: int, shot_style: int, dive_zone: int, outcome: String) -> void:
		_send_event("EV_PEN_RES", {"az": aim_zone, "ss": shot_style, "dz": dive_zone, "o": outcome})
	)
	_engine.substituted_with_prev.connect(func(agent: MatchSimulationEngine.MatchAgent, prev_player: CharacterData) -> void:
		_send_event("EV_SUB", {
			"ai": _engine.agents.find(agent),
			"in_id": agent.player.player_id if agent != null else "",
			"out_name": prev_player.display_name if prev_player != null else "",
		})
	)
	_engine.match_finished.connect(func() -> void:
		if _finished:
			return
		_finished = true
		_send_snapshot()
		_send_event("EV_FT", {"hg": _engine.stats.home_goals, "ag": _engine.stats.away_goals})
		_post_ft_timer = 1.5
		print("[HeadlessMatchRunner] Room %s finished: %d-%d" % [_room_code, _engine.stats.home_goals, _engine.stats.away_goals])
	)


func _send_dict(d: Dictionary) -> void:
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify(d))


func _send_event(cmd_name: String, data: Dictionary) -> void:
	_send_dict({"type": "CMD", "cmd": cmd_name, "data": data})


func _process(delta: float) -> void:
	if _socket == null:
		return
	_socket.poll()
	var st: int = _socket.get_ready_state()

	if st == WebSocketPeer.STATE_OPEN:
		if not _attached:
			_attached = true
			_send_dict({"type": "RUNNER_ATTACH", "code": _room_code})

		while _socket != null and _socket.get_available_packet_count() > 0:
			var raw: String = _socket.get_packet().get_string_from_utf8()
			_handle_packet(raw)

	elif st == WebSocketPeer.STATE_CLOSED:
		print("[HeadlessMatchRunner] Socket closed for room %s; exiting." % _room_code)
		get_tree().quit(0)
		return

	if not _started:
		_idle_timeout -= delta
		if _idle_timeout <= 0.0:
			push_warning("[HeadlessMatchRunner] Timed out waiting for RUNNER_INIT on room %s" % _room_code)
			get_tree().quit(0)
		return

	if _finished:
		_post_ft_timer -= delta
		if _post_ft_timer <= 0.0:
			get_tree().quit(0)
		return

	var now_ms: int = Time.get_ticks_msec()
	var wall_dt: float = clampf(float(now_ms - _last_wall_msec) / 1000.0, 0.0, 0.25)
	_last_wall_msec = now_ms
	_sim_accum += wall_dt

	var step_dt: float = 1.0 / 60.0
	var steps: int = 0
	while _sim_accum >= step_dt and _engine.is_running and steps < 15:
		_engine.step(step_dt)
		_sim_accum -= step_dt
		steps += 1

	_snap_accum += wall_dt
	if _snap_accum >= 0.05:
		_snap_accum = 0.0
		_send_snapshot()


func _handle_packet(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed as Dictionary
	var mtype: String = str(msg.get("type", ""))
	if mtype == "RUNNER_INIT":
		_init_match(msg.get("host_club", {}) as Dictionary, msg.get("guest_club", {}) as Dictionary)
	elif mtype == "RUNNER_CMD":
		_apply_player_cmd(bool(msg.get("is_home", true)), str(msg.get("cmd", "")), msg.get("data", {}) as Dictionary)
	elif mtype == "RUNNER_STOP":
		print("[HeadlessMatchRunner] Received RUNNER_STOP for room %s" % _room_code)
		get_tree().quit(0)


func _init_match(host_payload: Dictionary, guest_payload: Dictionary) -> void:
	var host_d: Dictionary = MultiplayerClient.deserialize_squad_from_payload(host_payload)
	var guest_d: Dictionary = MultiplayerClient.deserialize_squad_from_payload(guest_payload)

	var host_club: Dictionary = host_d["club"] as Dictionary
	var guest_club: Dictionary = guest_d["club"] as Dictionary
	var host_form: Dictionary = _find_formation(str(host_d["formation_id"]))
	var guest_form: Dictionary = _find_formation(str(guest_d["formation_id"]))
	var home_lineup: Array = _build_lineup(host_d["starters"] as Array, host_form)
	var away_lineup: Array = _build_lineup(guest_d["starters"] as Array, guest_form)

	_engine.penalty_remote_pvp = true
	_engine.start_match(
		"PVP-%d" % _seed_val,
		str(host_club.get("ClubName", "Host FC")),
		home_lineup,
		host_d["tactics"] as TacticsConfig,
		str(guest_club.get("ClubName", "Guest FC")),
		away_lineup,
		guest_d["tactics"] as TacticsConfig
	)
	_engine.set_home_specialist_roles(host_d["specialist_roles"] as Dictionary)
	_engine.set_away_specialist_roles(guest_d["specialist_roles"] as Dictionary)
	_engine.set_home_bench(host_d["subs"] as Array)
	_engine.set_away_bench(guest_d["subs"] as Array)

	_last_wall_msec = Time.get_ticks_msec()
	_sim_accum = 0.0
	_snap_accum = 0.0
	_started = true
	_send_snapshot()
	print("[HeadlessMatchRunner] Match started for room %s (%s vs %s)" % [
		_room_code, _engine.home_club_name, _engine.away_club_name
	])


func _apply_player_cmd(is_home: bool, cmd_name: String, data: Dictionary) -> void:
	if not _started or _finished:
		return
	match cmd_name:
		"SET_MENTALITY":
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, is_home, int(data.get("v", 55))))
		"SET_PRESSING":
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_PRESSING, is_home, int(data.get("v", 55))))
		"TEAM_TALK":
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.TEAM_TALK, is_home, int(data.get("v", 1))))
		"SUBSTITUTE":
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SUBSTITUTE, is_home, 0, str(data.get("out", "")), str(data.get("in", ""))))
			_engine.flush_pending_commands()
		"PENALTY_AIM":
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.PENALTY_AIM, is_home, int(data.get("v", 0))))
		"GK_DIVE":
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.GK_DIVE, is_home, int(data.get("v", 0))))


func _send_snapshot() -> void:
	var ag_flat: Array = []
	for a in _engine.agents:
		ag_flat.append(snappedf(a.position.x, 0.5))
		ag_flat.append(snappedf(a.position.y, 0.5))
		ag_flat.append(snappedf(a.velocity.x, 1.0))
		ag_flat.append(snappedf(a.velocity.y, 1.0))
		ag_flat.append(snappedf(a.stamina, 0.5))
		ag_flat.append(1 if a.kick_anim_timer > 0.0 else 0)
		ag_flat.append(1 if a.sent_off else 0)
	var bo_idx: int = _engine.agents.find(_engine.ball_owner) if _engine.ball_owner != null else -1
	_send_dict({
		"type": "SNAPSHOT",
		"eps": snappedf(_engine.elapsed_play_seconds, 0.1),
		"a1": _engine.first_half_added_minutes,
		"a2": _engine.second_half_added_minutes,
		"ph": _engine.phase,
		"hg": _engine.stats.home_goals,
		"ag": _engine.stats.away_goals,
		"bp": [snappedf(_engine.ball_pos.x, 0.5), snappedf(_engine.ball_pos.y, 0.5)],
		"bv": [snappedf(_engine.ball_vel.x, 1.0), snappedf(_engine.ball_vel.y, 1.0)],
		"bh": snappedf(_engine.ball_height, 0.5),
		"bo": bo_idx,
		"gkh": _engine.gk_holding_ball,
		"tih": _engine.throw_in_holding_ball,
		"st": _engine.active_shot_type,
		"sif": _engine.shot_in_flight,
		"lth": _engine.last_touch_home,
		"lgh": _engine.last_goal_home,
		"htr": snappedf(_engine.half_time_remaining, 0.2),
		"pt": snappedf(_engine.penalty_timer, 0.1),
		"at": _engine.active_added_minutes,
		"iat": _engine.in_added_time,
		"ags": ag_flat,
		"stats": [
			_engine.stats.home_shots, _engine.stats.away_shots,
			_engine.stats.home_saves, _engine.stats.away_saves,
			_engine.stats.home_fouls, _engine.stats.away_fouls,
			_engine.stats.home_passes, _engine.stats.away_passes,
			_engine.stats.home_tackles, _engine.stats.away_tackles,
			_engine.stats.home_possession_time, _engine.stats.away_possession_time,
		],
		"tact": [
			_engine.home_tactics.mentality, _engine.home_tactics.pressing,
			_engine.away_tactics.mentality, _engine.away_tactics.pressing,
		],
		"subs": [_engine.home_subs_used, _engine.away_subs_used],
	})


static func _find_formation(fid: String) -> Dictionary:
	var forms: Array[Dictionary] = MatchFormatConfig.get_formations()
	for f in forms:
		if str(f.get("id", "")) == fid:
			return f
	return forms[0]


static func _build_lineup(starters: Array, form: Dictionary) -> Array:
	var slots: Array = form["slots"] as Array
	var gen := CharacterGenerator.new()
	var out: Array = []
	for i in range(slots.size()):
		var sl: Dictionary = slots[i] as Dictionary
		var p: CharacterData = (starters[i] as CharacterData) if i < starters.size() else gen.generate_by_id("MP-FALLBACK-%d" % i, int(sl["position"]), CharacterEnums.PlayerRarity.COMMON)
		out.append({"player": p, "slot": sl})
	return out
