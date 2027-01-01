extends Node

## Autoload singleton: WebSocket Live 1v1 Multiplayer Client (Web <-> Android cross-play).
## Connects to TouchlineFC/server/index.mjs over ws:// or wss:// using Godot 4 WebSocketPeer.

enum Role {
	NONE = 0,
	HOST = 1,
	GUEST = 2,
}

enum ConnState {
	DISCONNECTED = 0,
	CONNECTING = 1,
	LOBBY = 2,
	IN_MATCH = 3,
}

signal state_changed(new_state: int)
signal room_created(code: String)
signal room_joined(code: String, opponent_payload: Dictionary)
signal opponent_joined(opponent_payload: Dictionary)
signal ready_state_changed(host_ready: bool, guest_ready: bool)
signal match_started(seed_val: int, local_role: int)
signal snapshot_received(snap: Dictionary)
signal command_received(cmd: Dictionary)
signal opponent_left(in_match: bool, grace_sec: int, reason: String)
signal ping_updated(rtt_ms: int)
signal error_received(message: String)

var role: int = Role.NONE
var conn_state: int = ConnState.DISCONNECTED
var room_code: String = ""
var local_club_payload: Dictionary = {}
var opponent_club_payload: Dictionary = {}
var host_ready: bool = false
var guest_ready: bool = false
var match_seed: int = 0
var server_authoritative: bool = false
var rtt_ms: int = 0

var _socket: WebSocketPeer = null
var _pending_action: Dictionary = {}
var _ping_timer: float = 0.0
var _connect_timeout: float = 0.0


func _ready() -> void:
	set_process(false)


func is_online_match() -> bool:
	return conn_state == ConnState.IN_MATCH and role != Role.NONE


func is_host() -> bool:
	return role == Role.HOST


func is_guest() -> bool:
	return role == Role.GUEST


func connect_and_create_room(server_url: String = "") -> void:
	var url: String = _resolve_url(server_url)
	local_club_payload = build_local_club_payload()
	_open_socket(url, {
		"type": "CREATE_ROOM",
		"club": local_club_payload,
	})


func connect_and_join_room(code: String, server_url: String = "") -> void:
	var clean_code: String = code.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if clean_code.is_empty():
		error_received.emit("Enter a 6-character room code.")
		return
	var url: String = _resolve_url(server_url)
	local_club_payload = build_local_club_payload()
	_open_socket(url, {
		"type": "JOIN_ROOM",
		"code": clean_code,
		"club": local_club_payload,
	})


func set_ready(ready: bool) -> void:
	_send_dict({"type": "SET_READY", "ready": ready})


func send_snapshot(snap: Dictionary) -> void:
	if role != Role.HOST or _socket == null:
		return
	if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	snap["type"] = "SNAPSHOT"
	_socket.send_text(JSON.stringify(snap))


func send_command(cmd_type: String, payload: Dictionary = {}) -> void:
	if _socket == null or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_socket.send_text(JSON.stringify({
		"type": "CMD",
		"cmd": cmd_type,
		"data": payload,
	}))


func leave_room() -> void:
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_dict({"type": "LEAVE_ROOM"})
	disconnect_server()


func disconnect_server() -> void:
	if _socket != null:
		if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN or _socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
			_socket.close(1000, "client_leave")
		_socket = null
	_pending_action.clear()
	role = Role.NONE
	room_code = ""
	opponent_club_payload = {}
	host_ready = false
	guest_ready = false
	match_seed = 0
	server_authoritative = false
	rtt_ms = 0
	set_process(false)
	_set_state(ConnState.DISCONNECTED)


func _resolve_url(explicit_url: String) -> String:
	var u: String = explicit_url.strip_edges()
	if u.is_empty():
		u = GameSettings.mp_server_url.strip_edges()
	if u.is_empty():
		u = GameSettings.DEFAULT_MP_SERVER_URL
	return u


func _open_socket(url: String, action: Dictionary) -> void:
	disconnect_server()
	_pending_action = action
	_socket = WebSocketPeer.new()
	_socket.outbound_buffer_size = 262144
	_socket.inbound_buffer_size = 262144
	var err: Error = _socket.connect_to_url(url)
	if err != OK:
		_socket = null
		error_received.emit("Could not connect to %s (err %d)" % [url, err])
		return
	_connect_timeout = 8.0
	_ping_timer = 0.0
	_set_state(ConnState.CONNECTING)
	set_process(true)


func _set_state(st: int) -> void:
	if conn_state == st:
		return
	conn_state = st
	state_changed.emit(conn_state)


func _send_dict(d: Dictionary) -> void:
	if _socket == null or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_socket.send_text(JSON.stringify(d))


func _process(delta: float) -> void:
	if _socket == null:
		set_process(false)
		return
	_socket.poll()
	var ws_state: int = _socket.get_ready_state()

	if ws_state == WebSocketPeer.STATE_CONNECTING:
		_connect_timeout -= delta
		if _connect_timeout <= 0.0:
			disconnect_server()
			error_received.emit("Connection timed out — is the Touchline FC relay server running?")
		return

	if ws_state == WebSocketPeer.STATE_OPEN:
		if not _pending_action.is_empty():
			var act: Dictionary = _pending_action.duplicate(true)
			_pending_action.clear()
			_send_dict(act)
			_set_state(ConnState.LOBBY)

		_ping_timer += delta
		if _ping_timer >= 2.5:
			_ping_timer = 0.0
			_send_dict({"type": "PING", "t": Time.get_ticks_msec()})

		while _socket != null and _socket.get_available_packet_count() > 0:
			var raw: String = _socket.get_packet().get_string_from_utf8()
			_handle_packet(raw)
		return

	if ws_state == WebSocketPeer.STATE_CLOSED:
		var was_in_match: bool = conn_state == ConnState.IN_MATCH
		var was_connecting: bool = conn_state == ConnState.CONNECTING
		disconnect_server()
		if was_connecting:
			error_received.emit("Unable to reach server. Check the server URL or start TouchlineFC/server.")
		elif was_in_match:
			opponent_left.emit(true, 0, "connection_lost")
		else:
			error_received.emit("Disconnected from server.")


func _handle_packet(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed as Dictionary
	var mtype: String = str(msg.get("type", ""))
	match mtype:
		"PONG":
			var sent_t: int = int(msg.get("t", 0))
			if sent_t > 0:
				rtt_ms = maxi(1, Time.get_ticks_msec() - sent_t)
				ping_updated.emit(rtt_ms)
		"ROOM_CREATED":
			role = Role.HOST
			room_code = str(msg.get("code", ""))
			host_ready = false
			guest_ready = false
			_set_state(ConnState.LOBBY)
			room_created.emit(room_code)
		"ROOM_JOINED":
			role = Role.GUEST
			room_code = str(msg.get("code", ""))
			opponent_club_payload = msg.get("opponent", {}) as Dictionary
			host_ready = false
			guest_ready = false
			_set_state(ConnState.LOBBY)
			room_joined.emit(room_code, opponent_club_payload)
		"OPPONENT_JOINED":
			opponent_club_payload = msg.get("opponent", {}) as Dictionary
			host_ready = false
			guest_ready = false
			opponent_joined.emit(opponent_club_payload)
		"READY_STATE":
			host_ready = bool(msg.get("host_ready", false))
			guest_ready = bool(msg.get("guest_ready", false))
			ready_state_changed.emit(host_ready, guest_ready)
		"MATCH_START":
			match_seed = int(msg.get("seed", 1337))
			server_authoritative = bool(msg.get("server_authoritative", false))
			_set_state(ConnState.IN_MATCH)
			match_started.emit(match_seed, role)
		"SNAPSHOT":
			snapshot_received.emit(msg)
		"CMD":
			command_received.emit(msg)
		"OPPONENT_LEFT":
			var in_m: bool = bool(msg.get("in_match", false))
			var grace: int = int(msg.get("grace_sec", 0))
			var reason: String = str(msg.get("reason", "left"))
			if not in_m:
				opponent_club_payload = {}
				host_ready = false
				guest_ready = false
			opponent_left.emit(in_m, grace, reason)
		"ERROR":
			error_received.emit(str(msg.get("message", "Server error")))


static func build_local_club_payload() -> Dictionary:
	SquadManager.ensure_loaded()
	CollectionManager.ensure_initialized()
	ClubIdentity.ensure_loaded()

	var owned_map: Dictionary = {}
	for p in CollectionManager.get_owned_characters():
		owned_map[p.player_id] = p

	var starters_arr: Array = []
	var ovr_sum: int = 0
	for i in range(SquadManager.starting_slot_player_ids.size()):
		var pid: String = SquadManager.starting_slot_player_ids[i]
		var rec: Dictionary = CollectionManager.get_record(pid)
		var lvl: int = int(rec.get("Level", 1))
		var c: CharacterData = owned_map.get(pid) as CharacterData
		var num: int = SquadManager.get_jersey_number(c) if c != null else (i + 1)
		var ovr: int = c.overall if c != null else 65
		ovr_sum += ovr
		starters_arr.append(_pack_player_spec(pid, c, lvl, num))

	var subs_arr: Array = []
	for j in range(SquadManager.sub_player_ids.size()):
		var pid: String = SquadManager.sub_player_ids[j]
		var rec: Dictionary = CollectionManager.get_record(pid)
		var c: CharacterData = owned_map.get(pid) as CharacterData
		var num: int = SquadManager.get_jersey_number(c) if c != null else (12 + j)
		subs_arr.append(_pack_player_spec(pid, c, int(rec.get("Level", 1)), num))

	var t: TacticsConfig = SquadManager.tactics
	var tact_dict: Dictionary = {
		"formation_id": t.formation_id,
		"style": t.style,
		"attack_line": t.attack_line,
		"midfield_line": t.midfield_line,
		"defense_line": t.defense_line,
		"marking": t.marking,
		"tackling": t.tackling,
		"keeper_style": t.keeper_style,
		"pressing": t.pressing,
		"mentality": t.mentality,
		"tempo": t.tempo,
	}

	var form: Dictionary = SquadManager.get_current_formation()
	return {
		"club": ClubIdentity.data.duplicate(true),
		"formation_id": SquadManager.formation_id,
		"formation_name": str(form.get("name", "2-3-1 Control")),
		"team_ovr": int(roundf(float(ovr_sum) / float(maxi(1, starters_arr.size())))),
		"starters": starters_arr,
		"subs": subs_arr,
		"tactics": tact_dict,
		"specialist_roles": SquadManager.specialist_roles.duplicate(true),
	}


static func _pack_player_spec(pid: String, c: CharacterData, lvl: int, num: int) -> Dictionary:
	if c == null:
		return {"id": pid, "lvl": lvl, "num": num}
	return {
		"id": pid, "lvl": lvl, "num": num,
		"name": c.display_name, "pos": c.position, "rar": c.rarity, "role": c.role_style, "ovr": c.overall,
		"pac": c.pace, "sho": c.shooting, "pas": c.passing, "dri": c.dribbling, "def": c.defending, "phy": c.physical,
		"gkd": c.gk_diving, "gkh": c.gk_handling, "gkk": c.gk_kicking, "gkr": c.gk_reflexes, "gks": c.gk_speed, "gkp": c.gk_positioning,
	}


static func deserialize_squad_from_payload(payload: Dictionary) -> Dictionary:
	var gen := CharacterGenerator.new()
	var starters: Array[CharacterData] = []
	var shirt_map: Dictionary = {}

	var raw_st: Variant = payload.get("starters", [])
	if raw_st is Array:
		for item in (raw_st as Array):
			if not (item is Dictionary):
				continue
			var d: Dictionary = item as Dictionary
			var pid: String = str(d.get("id", ""))
			if pid.is_empty():
				continue
			var c: CharacterData = gen.generate_by_id(pid)
			var lvl_v: Variant = d.get("lvl", 1)
			c.apply_level_boost(int(lvl_v) if lvl_v != null else 1)
			starters.append(c)
			var num_v: Variant = d.get("num", starters.size())
			shirt_map[pid] = int(num_v) if num_v != null else starters.size()

	var subs: Array[CharacterData] = []
	var raw_sb: Variant = payload.get("subs", [])
	if raw_sb is Array:
		for item in (raw_sb as Array):
			if not (item is Dictionary):
				continue
			var d: Dictionary = item as Dictionary
			var pid: String = str(d.get("id", ""))
			if pid.is_empty():
				continue
			var c: CharacterData = gen.generate_by_id(pid)
			var lvl_v: Variant = d.get("lvl", 1)
			c.apply_level_boost(int(lvl_v) if lvl_v != null else 1)
			subs.append(c)
			var num_v: Variant = d.get("num", 12 + subs.size())
			shirt_map[pid] = int(num_v) if num_v != null else (12 + subs.size())

	var tact := TacticsConfig.new()
	var td: Variant = payload.get("tactics", {})
	if td is Dictionary:
		var tdict: Dictionary = td as Dictionary
		tact.formation_id = str(tdict.get("formation_id", str(payload.get("formation_id", "7_231"))))
		tact.style = int(tdict.get("style", tact.style))
		tact.attack_line = int(tdict.get("attack_line", tact.attack_line))
		tact.midfield_line = int(tdict.get("midfield_line", tact.midfield_line))
		tact.defense_line = int(tdict.get("defense_line", tact.defense_line))
		tact.marking = int(tdict.get("marking", tact.marking))
		tact.tackling = int(tdict.get("tackling", tact.tackling))
		tact.pressing = int(tdict.get("pressing", tact.pressing))
		tact.mentality = int(tdict.get("mentality", tact.mentality))
		tact.tempo = int(tdict.get("tempo", tact.tempo))

	var roles: Dictionary = {}
	var raw_roles: Variant = payload.get("specialist_roles", {})
	if raw_roles is Dictionary:
		roles = (raw_roles as Dictionary).duplicate(true)

	var club_dict: Dictionary = {}
	var raw_club: Variant = payload.get("club", {})
	if raw_club is Dictionary:
		club_dict = (raw_club as Dictionary).duplicate(true)

	return {
		"club": club_dict,
		"formation_id": str(payload.get("formation_id", "7_231")),
		"formation_name": str(payload.get("formation_name", "2-3-1 Control")),
		"team_ovr": int(payload.get("team_ovr", 70)),
		"starters": starters,
		"subs": subs,
		"shirt_map": shirt_map,
		"tactics": tact,
		"specialist_roles": roles,
	}
