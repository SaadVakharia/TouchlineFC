class_name HomeHubView
extends Control

## Mobile-first Game Hub landing screen backed by res://scenes/views/HomeHubView.tscn.
## One hero Next Match card + 4 big thumb-friendly tiles (Squad, Packs, Album, League).

signal navigate_requested(tab_index: int)
signal open_club_designer_requested
signal open_multiplayer_requested

@onready var _main_box: BoxContainer = %MainHBox
@onready var _hero_card: PanelContainer = %HeroMatchCard
@onready var _home_badge: ClubBadgeControl = %HubHomeBadge
@onready var _home_name: Label = %HubHomeName
@onready var _home_ovr: Label = %HubHomeOvr
@onready var _away_badge: ClubBadgeControl = %AwayBadge
@onready var _away_name: Label = %AwayName
@onready var _away_meta: Label = %AwayMeta
@onready var _kickoff_btn: Button = %HubKickoffButton
@onready var _tactics_btn: Button = %HubTacticsButton
@onready var _squad_btn: Button = %HubSquadTile
@onready var _packs_btn: Button = %HubPacksTile
@onready var _album_btn: Button = %HubAlbumTile
@onready var _league_btn: Button = %LeagueTile
@onready var _squad_meta: Label = %HubSquadMeta
@onready var _squad_ovr_badge: Label = %HubSquadOvrBadge
@onready var _album_meta: Label = %HubAlbumMeta
@onready var _album_count_badge: Label = %HubAlbumCountBadge
@onready var _album_progress_fill: ColorRect = %HubAlbumProgressFill
@onready var _packs_meta: Label = %HubPacksMeta
@onready var _league_rank_badge: Label = %HubLeagueRankBadge
@onready var _league_meta: Label = %HubLeagueMeta


func _ready() -> void:
	_kickoff_btn.pressed.connect(func() -> void: AudioManager.play_click(); navigate_requested.emit(3))
	_tactics_btn.pressed.connect(func() -> void: AudioManager.play_click(); navigate_requested.emit(2))
	var actions_row: Node = _tactics_btn.get_parent()
	if actions_row != null:
		var mp_btn := Button.new()
		mp_btn.name = "HubOnline1v1Button"
		mp_btn.text = "Online 1v1"
		mp_btn.custom_minimum_size = Vector2(126, 56)
		mp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mp_btn.add_theme_stylebox_override("normal", UiTheme.make_panel(Color(0.08, 0.16, 0.12, 0.94), 10, 14, 8, Color(0.20, 0.70, 0.43, 0.55), 1))
		mp_btn.add_theme_stylebox_override("hover", UiTheme.make_panel(Color(0.11, 0.22, 0.16, 0.98), 10, 14, 8, Color(0.32, 0.85, 0.55, 0.85), 1))
		mp_btn.add_theme_color_override("font_color", Color.html("#86EFAC"))
		mp_btn.add_theme_font_size_override("font_size", 18)
		mp_btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			open_multiplayer_requested.emit()
		)
		actions_row.add_child(mp_btn)
	_squad_btn.pressed.connect(func() -> void: AudioManager.play_click(); navigate_requested.emit(2))
	_packs_btn.pressed.connect(func() -> void: AudioManager.play_click(); navigate_requested.emit(0))
	_album_btn.pressed.connect(func() -> void: AudioManager.play_click(); navigate_requested.emit(1))
	_league_btn.pressed.connect(func() -> void: AudioManager.play_click(); navigate_requested.emit(7))
	ClubIdentity.changed.connect(refresh)
	CollectionManager.changed.connect(refresh)
	SquadManager.changed.connect(refresh)
	LeagueManager.changed.connect(refresh)
	resized.connect(_apply_responsive_layout)
	refresh()
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	if _main_box == null:
		return
	var stacked: bool = size.x < 1080.0
	_main_box.vertical = stacked
	_hero_card.custom_minimum_size.y = 250.0 if stacked else 0.0
	_hero_card.size_flags_stretch_ratio = 1.0 if stacked else 1.25


func _exit_tree() -> void:
	if ClubIdentity.changed.is_connected(refresh):
		ClubIdentity.changed.disconnect(refresh)
	if CollectionManager.changed.is_connected(refresh):
		CollectionManager.changed.disconnect(refresh)
	if SquadManager.changed.is_connected(refresh):
		SquadManager.changed.disconnect(refresh)
	if LeagueManager.changed.is_connected(refresh):
		LeagueManager.changed.disconnect(refresh)


func refresh() -> void:
	if _home_badge == null:
		return
	_home_badge.apply_from_club(ClubIdentity.data)
	_home_name.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))

	var owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	var owned_map: Dictionary = {}
	for p in owned:
		owned_map[p.player_id] = p

	var sum_ovr: int = 0
	var count: int = 0
	for pid in SquadManager.starting_slot_player_ids:
		if owned_map.has(pid):
			sum_ovr += (owned_map[pid] as CharacterData).overall
			count += 1
	var team_ovr: int = int(roundf(float(sum_ovr) / float(maxi(1, count)))) if count > 0 else 72

	var form_name: String = str(SquadManager.get_current_formation().get("name", "2-3-1"))
	_home_ovr.text = "OVR %d · %s" % [team_ovr, form_name]
	_squad_ovr_badge.text = str(team_ovr)
	_squad_meta.text = "%s · %d starters ready" % [form_name, count]

	_album_count_badge.text = str(owned.size())
	_album_meta.text = "%d / %d signed" % [owned.size(), PackManager.TOTAL_COLLECTIBLE_ROSTER]
	_album_progress_fill.anchor_right = clampf(float(owned.size()) / float(maxi(1, PackManager.TOTAL_COLLECTIBLE_ROSTER)), 0.03, 1.0)

	var coins: int = CollectionManager.coins
	_packs_meta.text = "Bronze (100) · Silver (250) · Gold (500)" if coins >= 100 else "Win matches to earn coins"

	# Live 8-club league fixture & standings
	var fx: Dictionary = LeagueManager.get_next_user_fixture()
	var user_rank: int = int(fx["user_rank"])
	var opp_rank: int = int(fx["rank"])
	_away_badge.apply(int(fx["badge_shape"]), int(fx["badge_emblem"]), str(fx["kit_hex"]), "#F8FAFC")
	_away_name.text = str(fx["name"])
	_away_meta.text = "%s · MD %d/%d · 7v7" % [LeagueManager.format_ordinal(opp_rank), int(fx["matchday"]), int(fx["total_matchdays"])]
	_home_ovr.text = "%s · OVR %d · %s" % [LeagueManager.format_ordinal(user_rank), team_ovr, form_name]
	_league_rank_badge.text = LeagueManager.format_ordinal(user_rank)
	_league_meta.text = "S%d · MD %d/%d · %d pts" % [int(fx["season"]), int(fx["matchday"]), int(fx["total_matchdays"]), int(fx["user_pts"])]
