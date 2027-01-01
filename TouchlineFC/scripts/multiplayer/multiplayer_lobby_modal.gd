class_name MultiplayerLobbyModal
extends Control

## Live 1v1 Room-Code Multiplayer Lobby Modal (Web <-> Android WebSocket cross-play).
## Supports Create Room, Join Room (6-char code), editable relay server URL,
## Home vs Away squad preview, live ping pill, and synchronized Ready check.

signal online_match_ready(seed_val: int, local_role: int)

var _entry_box: VBoxContainer
var _room_box: VBoxContainer
var _server_input: LineEdit
var _code_input: LineEdit
var _create_btn: Button
var _join_btn: Button
var _status_lbl: Label

var _room_code_lbl: Label
var _copy_btn: Button
var _ping_lbl: Label
var _home_badge: ClubBadgeControl
var _home_name_lbl: Label
var _home_meta_lbl: Label
var _home_ready_lbl: Label
var _away_badge: ClubBadgeControl
var _away_name_lbl: Label
var _away_meta_lbl: Label
var _away_ready_lbl: Label
var _ready_btn: Button
var _leave_btn: Button
var _local_ready: bool = false


func _ready() -> void:
	visible = false
	z_index = 140
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_connect_mp_signals()


func _exit_tree() -> void:
	if MultiplayerClient.room_created.is_connected(_on_room_created):
		MultiplayerClient.room_created.disconnect(_on_room_created)
	if MultiplayerClient.room_joined.is_connected(_on_room_joined):
		MultiplayerClient.room_joined.disconnect(_on_room_joined)
	if MultiplayerClient.opponent_joined.is_connected(_on_opponent_joined):
		MultiplayerClient.opponent_joined.disconnect(_on_opponent_joined)
	if MultiplayerClient.ready_state_changed.is_connected(_on_ready_state_changed):
		MultiplayerClient.ready_state_changed.disconnect(_on_ready_state_changed)
	if MultiplayerClient.match_started.is_connected(_on_match_started):
		MultiplayerClient.match_started.disconnect(_on_match_started)
	if MultiplayerClient.opponent_left.is_connected(_on_opponent_left):
		MultiplayerClient.opponent_left.disconnect(_on_opponent_left)
	if MultiplayerClient.ping_updated.is_connected(_on_ping_updated):
		MultiplayerClient.ping_updated.disconnect(_on_ping_updated)
	if MultiplayerClient.error_received.is_connected(_on_error):
		MultiplayerClient.error_received.disconnect(_on_error)


func open() -> void:
	visible = true
	_local_ready = false
	_server_input.text = GameSettings.mp_server_url
	_status_lbl.text = ""
	_status_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	if MultiplayerClient.conn_state == MultiplayerClient.ConnState.LOBBY:
		_show_room_view()
	else:
		_show_entry_view()


func close_modal() -> void:
	if MultiplayerClient.conn_state == MultiplayerClient.ConnState.LOBBY or MultiplayerClient.conn_state == MultiplayerClient.ConnState.CONNECTING:
		MultiplayerClient.leave_room()
	visible = false


func _connect_mp_signals() -> void:
	MultiplayerClient.room_created.connect(_on_room_created)
	MultiplayerClient.room_joined.connect(_on_room_joined)
	MultiplayerClient.opponent_joined.connect(_on_opponent_joined)
	MultiplayerClient.ready_state_changed.connect(_on_ready_state_changed)
	MultiplayerClient.match_started.connect(_on_match_started)
	MultiplayerClient.opponent_left.connect(_on_opponent_left)
	MultiplayerClient.ping_updated.connect(_on_ping_updated)
	MultiplayerClient.error_received.connect(_on_error)


func _build_ui() -> void:
	var scrim := ColorRect.new()
	scrim.color = Color(0.03, 0.04, 0.04, 0.80)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_RAISED, 14, 22, 18, Color(0.20, 0.70, 0.43, 0.35), 1))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 14)
	card.add_child(root_v)

	# Header
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	root_v.add_child(hrow)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	hrow.add_child(title_v)

	var title := Label.new()
	title.text = "ONLINE 1v1 · ROOM DUEL"
	UiTheme.apply_display_font(title, 28)
	title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	title_v.add_child(title)

	var sub := Label.new()
	sub.text = "Cross-play Web <-> Android · 7v7 Live Tactics · 1x Speed"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	title_v.add_child(sub)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(78, 38)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		close_modal()
	)
	hrow.add_child(close_btn)

	# Entry View (Create / Join)
	_entry_box = VBoxContainer.new()
	_entry_box.add_theme_constant_override("separation", 12)
	root_v.add_child(_entry_box)

	var srv_row := HBoxContainer.new()
	srv_row.add_theme_constant_override("separation", 8)
	_entry_box.add_child(srv_row)

	var srv_lbl := Label.new()
	srv_lbl.text = "Relay server"
	srv_lbl.custom_minimum_size = Vector2(96, 0)
	srv_lbl.add_theme_font_size_override("font_size", 14)
	srv_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	srv_row.add_child(srv_lbl)

	_server_input = LineEdit.new()
	_server_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_input.custom_minimum_size = Vector2(0, 38)
	_server_input.placeholder_text = "ws://127.0.0.1:8787"
	_server_input.text = GameSettings.mp_server_url
	srv_row.add_child(_server_input)

	_create_btn = Button.new()
	_create_btn.text = "Create Room (Host)"
	_create_btn.custom_minimum_size = Vector2(0, 48)
	_create_btn.theme_type_variation = &"PrimaryButton"
	_create_btn.pressed.connect(_on_create_pressed)
	_entry_box.add_child(_create_btn)

	var div_lbl := Label.new()
	div_lbl.text = "— or join a friend's room —"
	div_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	div_lbl.add_theme_font_size_override("font_size", 13)
	div_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_entry_box.add_child(div_lbl)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	_entry_box.add_child(join_row)

	_code_input = LineEdit.new()
	_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_input.custom_minimum_size = Vector2(0, 44)
	_code_input.placeholder_text = "6-char room code (e.g. K7M4P2)"
	_code_input.max_length = 8
	_code_input.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	join_row.add_child(_code_input)

	_join_btn = Button.new()
	_join_btn.text = "Join Room"
	_join_btn.custom_minimum_size = Vector2(128, 44)
	_join_btn.pressed.connect(_on_join_pressed)
	join_row.add_child(_join_btn)

	# Room View (Code + Home vs Away + Ready)
	_room_box = VBoxContainer.new()
	_room_box.visible = false
	_room_box.add_theme_constant_override("separation", 12)
	root_v.add_child(_room_box)

	var code_bar := PanelContainer.new()
	code_bar.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 10, 14, 10, Color(0.20, 0.70, 0.43, 0.40), 1))
	_room_box.add_child(code_bar)

	var cb_row := HBoxContainer.new()
	cb_row.add_theme_constant_override("separation", 10)
	code_bar.add_child(cb_row)

	_room_code_lbl = Label.new()
	_room_code_lbl.text = "CODE: ------"
	_room_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_display_font(_room_code_lbl, 28)
	_room_code_lbl.add_theme_color_override("font_color", Color.html("#86EFAC"))
	cb_row.add_child(_room_code_lbl)

	_ping_lbl = Label.new()
	_ping_lbl.text = "-- ms"
	_ping_lbl.add_theme_font_size_override("font_size", 14)
	_ping_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	cb_row.add_child(_ping_lbl)

	_copy_btn = Button.new()
	_copy_btn.text = "Copy"
	_copy_btn.custom_minimum_size = Vector2(76, 36)
	_copy_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		DisplayServer.clipboard_set(MultiplayerClient.room_code)
		_set_status("Copied room code %s!" % MultiplayerClient.room_code, UiTheme.POSITIVE)
	)
	cb_row.add_child(_copy_btn)

	# Matchup cards
	var vs_row := HBoxContainer.new()
	vs_row.add_theme_constant_override("separation", 12)
	_room_box.add_child(vs_row)

	var home_side: Dictionary = _make_club_slot("HOME (HOST)")
	vs_row.add_child(home_side["panel"] as Control)
	_home_badge = home_side["badge"] as ClubBadgeControl
	_home_name_lbl = home_side["name"] as Label
	_home_meta_lbl = home_side["meta"] as Label
	_home_ready_lbl = home_side["ready"] as Label

	var away_side: Dictionary = _make_club_slot("AWAY (GUEST)")
	vs_row.add_child(away_side["panel"] as Control)
	_away_badge = away_side["badge"] as ClubBadgeControl
	_away_name_lbl = away_side["name"] as Label
	_away_meta_lbl = away_side["meta"] as Label
	_away_ready_lbl = away_side["ready"] as Label

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	_room_box.add_child(btn_row)

	_leave_btn = Button.new()
	_leave_btn.text = "Leave Room"
	_leave_btn.custom_minimum_size = Vector2(124, 46)
	_leave_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		MultiplayerClient.leave_room()
		_show_entry_view()
	)
	btn_row.add_child(_leave_btn)

	_ready_btn = Button.new()
	_ready_btn.text = "Ready for Kickoff"
	_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ready_btn.custom_minimum_size = Vector2(0, 46)
	_ready_btn.theme_type_variation = &"PrimaryButton"
	_ready_btn.pressed.connect(_on_ready_pressed)
	btn_row.add_child(_ready_btn)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	root_v.add_child(_status_lbl)


func _make_club_slot(tag: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 10, 12, 12, UiTheme.HAIRLINE, 1))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	var t_lbl := Label.new()
	t_lbl.text = tag
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_size_override("font_size", 12)
	t_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	v.add_child(t_lbl)

	var badge := ClubBadgeControl.new()
	badge.custom_minimum_size = Vector2(56, 56)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(badge)

	var name_lbl := Label.new()
	name_lbl.text = "Waiting..."
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	v.add_child(name_lbl)

	var meta_lbl := Label.new()
	meta_lbl.text = "—"
	meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta_lbl.add_theme_font_size_override("font_size", 13)
	meta_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	v.add_child(meta_lbl)

	var ready_lbl := Label.new()
	ready_lbl.text = "Not ready"
	ready_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ready_lbl.add_theme_font_size_override("font_size", 13)
	ready_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	v.add_child(ready_lbl)

	return {"panel": panel, "badge": badge, "name": name_lbl, "meta": meta_lbl, "ready": ready_lbl}


func _show_entry_view() -> void:
	_entry_box.visible = true
	_room_box.visible = false
	_create_btn.disabled = false
	_join_btn.disabled = false


func _show_room_view() -> void:
	_entry_box.visible = false
	_room_box.visible = true
	_room_code_lbl.text = "CODE: %s" % MultiplayerClient.room_code
	_refresh_matchup_cards()


func _refresh_matchup_cards() -> void:
	var host_p: Dictionary = MultiplayerClient.local_club_payload if MultiplayerClient.is_host() else MultiplayerClient.opponent_club_payload
	var guest_p: Dictionary = MultiplayerClient.opponent_club_payload if MultiplayerClient.is_host() else MultiplayerClient.local_club_payload

	_apply_club_slot(host_p, _home_badge, _home_name_lbl, _home_meta_lbl)
	_apply_club_slot(guest_p, _away_badge, _away_name_lbl, _away_meta_lbl)

	var has_both: bool = not host_p.is_empty() and not guest_p.is_empty()
	_ready_btn.disabled = not has_both
	_ready_btn.text = "Cancel Ready" if _local_ready else ("Ready for Kickoff" if has_both else "Waiting for opponent...")

	_home_ready_lbl.text = "READY ✓" if MultiplayerClient.host_ready else ("In lobby" if not host_p.is_empty() else "Waiting...")
	_home_ready_lbl.add_theme_color_override("font_color", UiTheme.POSITIVE if MultiplayerClient.host_ready else UiTheme.TEXT_MUTED)

	_away_ready_lbl.text = "READY ✓" if MultiplayerClient.guest_ready else ("In lobby" if not guest_p.is_empty() else "Share room code!")
	_away_ready_lbl.add_theme_color_override("font_color", UiTheme.POSITIVE if MultiplayerClient.guest_ready else UiTheme.TEXT_MUTED)


static func _apply_club_slot(payload: Dictionary, badge: ClubBadgeControl, name_lbl: Label, meta_lbl: Label) -> void:
	if payload.is_empty():
		badge.apply(0, 0, "#2A322E", "#64748B")
		name_lbl.text = "Waiting..."
		meta_lbl.text = "—"
		return
	var club: Dictionary = payload.get("club", {}) as Dictionary
	badge.apply_from_club(club)
	name_lbl.text = str(club.get("ClubName", "Club"))
	meta_lbl.text = "OVR %d · %s" % [int(payload.get("team_ovr", 70)), str(payload.get("formation_name", "2-3-1"))]


func _set_status(text: String, col: Color = UiTheme.TEXT_MUTED) -> void:
	_status_lbl.text = text
	_status_lbl.add_theme_color_override("font_color", col)


func _on_create_pressed() -> void:
	AudioManager.play_click()
	var url: String = _server_input.text.strip_edges()
	GameSettings.set_mp_server_url(url)
	_create_btn.disabled = true
	_join_btn.disabled = true
	_set_status("Connecting to %s..." % GameSettings.mp_server_url, UiTheme.TEXT_SECONDARY)
	MultiplayerClient.connect_and_create_room(GameSettings.mp_server_url)


func _on_join_pressed() -> void:
	AudioManager.play_click()
	var code: String = _code_input.text.strip_edges()
	if code.is_empty():
		_set_status("Enter a 6-character room code first.", UiTheme.NEGATIVE)
		return
	var url: String = _server_input.text.strip_edges()
	GameSettings.set_mp_server_url(url)
	_create_btn.disabled = true
	_join_btn.disabled = true
	_set_status("Joining room %s..." % code.to_upper(), UiTheme.TEXT_SECONDARY)
	MultiplayerClient.connect_and_join_room(code, GameSettings.mp_server_url)


func _on_ready_pressed() -> void:
	AudioManager.play_click()
	_local_ready = not _local_ready
	MultiplayerClient.set_ready(_local_ready)
	_refresh_matchup_cards()


func _on_room_created(code: String) -> void:
	_local_ready = false
	_show_room_view()
	_set_status("Room %s created — share this code with your opponent!" % code, UiTheme.POSITIVE)


func _on_room_joined(code: String, _opp: Dictionary) -> void:
	_local_ready = false
	_show_room_view()
	_set_status("Joined room %s! Tap Ready when set." % code, UiTheme.POSITIVE)


func _on_opponent_joined(_opp: Dictionary) -> void:
	_refresh_matchup_cards()
	_set_status("Opponent joined! Both managers tap Ready to kick off.", UiTheme.POSITIVE)


func _on_ready_state_changed(hr: bool, gr: bool) -> void:
	_refresh_matchup_cards()
	if hr and gr:
		_ready_btn.disabled = true
		_set_status("Both ready — starting authoritative match server...", UiTheme.POSITIVE)


func _on_match_started(seed_val: int, local_role: int) -> void:
	visible = false
	online_match_ready.emit(seed_val, local_role)


func _on_opponent_left(in_match: bool, _grace: int, _reason: String) -> void:
	if not in_match and visible:
		_local_ready = false
		_refresh_matchup_cards()
		_set_status("Opponent left the lobby.", UiTheme.WARNING)


func _on_ping_updated(rtt: int) -> void:
	_ping_lbl.text = "%d ms" % rtt
	var col: Color = UiTheme.POSITIVE if rtt < 90 else (UiTheme.WARNING if rtt < 180 else UiTheme.NEGATIVE)
	_ping_lbl.add_theme_color_override("font_color", col)


func _on_error(msg: String) -> void:
	if visible:
		if MultiplayerClient.conn_state != MultiplayerClient.ConnState.LOBBY:
			_show_entry_view()
		_set_status(msg, UiTheme.NEGATIVE)
