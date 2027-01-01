class_name PackOpeningView
extends Control

## Pack shop and skippable reveal stage backed by res://scenes/views/PackOpeningView.tscn.
## Uses PackShopCard.tscn, CardView.tscn, and PackBurstParticles.tscn prefabs.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")
const BURST_SCENE: PackedScene = preload("res://scenes/components/PackBurstParticles.tscn")

const TRAUMA_DECAY: float = 2.4
const MAX_SHAKE_OFFSET: Vector2 = Vector2(14.0, 10.0)

var _renderer_scene: PackedScene
var _pack_manager: PackManager
var _pixel_spark_tex: ImageTexture

@onready var _pack_scroll: ScrollContainer = %PackScroll
@onready var _pack_row: HBoxContainer = %PackRow
@onready var _reveal_header_row: HBoxContainer = %RevealHeaderRow
@onready var _stage_panel: PanelContainer = %StagePanel
@onready var _back_to_packs_btn: Button = %BackToPacksButton
@onready var _bronze_card: PackShopCard = %BronzePackCard
@onready var _silver_card: PackShopCard = %SilverPackCard
@onready var _gold_card: PackShopCard = %GoldPackCard
@onready var _stage_shake_pivot: Control = %StageShakePivot
@onready var _particle_layer: Node2D = %ParticleLayer
@onready var _stage_flash: ColorRect = %StageFlash
@onready var _reveal_row: HBoxContainer = %RevealRow
@onready var _status_label: Label = %StatusLabel
@onready var _skip_btn: Button = %SkipButton
@onready var _reduce_motion_btn: Button = %ReduceMotionButton

var _shop_cards: Array[PackShopCard] = []
var _active_cards: Array[CardView] = []
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _last_shake_usec: int = 0
var _reduce_motion: bool = false
var _flash_tween: Tween = null


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_pack_manager = PackManager.new()
	_pixel_spark_tex = _create_pixel_square_texture(6)

	_shop_cards = [_bronze_card, _silver_card, _gold_card]
	var packs: Array = PackManager.get_packs()
	for i in range(mini(packs.size(), _shop_cards.size())):
		var pack: Dictionary = packs[i] as Dictionary
		var sc: PackShopCard = _shop_cards[i]
		sc.setup(pack, str(pack.get("id", "")) == "gold")
		sc.open_requested.connect(_open_pack)

	_reduce_motion_btn.pressed.connect(_toggle_reduce_motion)
	_skip_btn.pressed.connect(_reveal_all_cards)
	_back_to_packs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_pack_scroll.visible = true
		_pack_row.visible = true
		_reveal_header_row.visible = false
		_stage_panel.visible = false
	)
	GameSettings.changed.connect(_sync_reduce_motion_from_settings)
	resized.connect(_fit_reveal_row)
	_stage_panel.resized.connect(_fit_reveal_row)
	_sync_reduce_motion_from_settings()
	set_process(false)


func _fit_reveal_row() -> void:
	if _reveal_row == null or _stage_panel == null or not _stage_panel.visible:
		return
	var avail_w: float = maxf(240.0, _stage_panel.size.x - 48.0)
	var avail_h: float = maxf(180.0, _stage_panel.size.y - 40.0)
	var nat_w: float = 3.0 * 236.0 + 2.0 * 24.0
	var nat_h: float = 324.0
	var sc: float = clampf(minf(avail_w / nat_w, avail_h / nat_h), 0.45, 1.0)
	_reveal_row.pivot_offset = _reveal_row.size * 0.5
	_reveal_row.scale = Vector2(sc, sc)
	if _reduce_motion_btn != null:
		var compact: bool = size.x < 920.0
		_back_to_packs_btn.text = "< Packs" if compact else "< Back to packs"
		_back_to_packs_btn.custom_minimum_size = Vector2(88 if compact else 138, 44)
		_reduce_motion_btn.text = ("Motion: On" if _reduce_motion else "Motion: Off") if compact else ("Reduce motion: On" if _reduce_motion else "Reduce motion: Off")
		_reduce_motion_btn.custom_minimum_size = Vector2(110 if compact else 174, 44)
		_skip_btn.text = "All" if compact else "Reveal all"
		_skip_btn.custom_minimum_size = Vector2(64 if compact else 132, 44)


func _sync_reduce_motion_from_settings() -> void:
	_reduce_motion = GameSettings.reduce_motion
	_reduce_motion_btn.text = "Reduce motion: On" if _reduce_motion else "Reduce motion: Off"
	for sc in _shop_cards:
		sc.set_reduce_motion(_reduce_motion)
	for card in _active_cards:
		card.reduce_motion = _reduce_motion
	if _reduce_motion:
		_trauma = 0.0
		_stage_shake_pivot.position = Vector2.ZERO


func _process(_delta: float) -> void:
	if _trauma <= 0.0:
		set_process(false)
		return
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - _last_shake_usec) / 1000000.0, 0.0, 0.05)
	_last_shake_usec = now

	_trauma = maxf(_trauma - TRAUMA_DECAY * dt, 0.0)
	if _trauma <= 0.0:
		_stage_shake_pivot.position = Vector2.ZERO
		set_process(false)
		return
	var shake: float = _trauma * _trauma
	_shake_time += dt * 42.0
	_stage_shake_pivot.position = Vector2(
		sin(_shake_time * 1.7) * MAX_SHAKE_OFFSET.x * shake,
		sin(_shake_time * 2.3) * MAX_SHAKE_OFFSET.y * shake
	)


func _exit_tree() -> void:
	if GameSettings.changed.is_connected(_sync_reduce_motion_from_settings):
		GameSettings.changed.disconnect(_sync_reduce_motion_from_settings)
	_trauma = 0.0
	if _flash_tween != null:
		_flash_tween.kill()
	if _stage_shake_pivot != null:
		_stage_shake_pivot.position = Vector2.ZERO


func _toggle_reduce_motion() -> void:
	GameSettings.set_reduce_motion(not GameSettings.reduce_motion)


func _open_pack(pack: Dictionary) -> void:
	var res: Dictionary = _pack_manager.try_open_pack(pack)
	if not bool(res.get("ok", false)):
		_status_label.add_theme_color_override("font_color", UiTheme.NEGATIVE)
		_status_label.text = str(res.get("error", "Cannot open pack"))
		return

	for child in _reveal_row.get_children():
		child.queue_free()
	_active_cards.clear()

	_add_trauma(0.20)
	AudioManager.play_pack_rip()

	var results: Array = res.get("results", []) as Array
	for i in range(results.size()):
		var pull: Dictionary = results[i] as Dictionary
		var is_dup: bool = bool(pull.get("is_duplicate", false))
		var tok: int = int(pull.get("tokens_awarded", 0))
		var badge: String = ("Duplicate · +%d tokens" % tok) if is_dup else "New signing"
		var badge_color: Color = UiTheme.WARNING if is_dup else UiTheme.POSITIVE

		var card := CARD_SCENE.instantiate() as CardView
		_reveal_row.add_child(card)
		card.reduce_motion = _reduce_motion
		card.setup(pull["player"] as CharacterData, _renderer_scene, true, badge, badge_color)
		card.revealed.connect(_on_card_revealed)
		card.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_active_cards.append(card)

		var t := card.create_tween()
		t.tween_interval(i * 0.045)
		t.tween_property(card, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_pack_scroll.visible = false
	_pack_row.visible = false
	_reveal_header_row.visible = true
	_stage_panel.visible = true
	_skip_btn.disabled = false
	_status_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	_status_label.text = "%s opened — tap a card to flip or choose Reveal all" % str(pack.get("name", "Pack"))
	_fit_reveal_row.call_deferred()


func _on_card_revealed(card: CardView) -> void:
	if card.character != null:
		var rarity: int = card.character.rarity
		AudioManager.play_card_flip(rarity)
		var rarity_color: Color = UiTheme.get_rarity_accent(rarity)
		var center_canvas: Vector2 = card.get_global_transform_with_canvas() * (card.size * 0.5)
		var center_local: Vector2 = _particle_layer.get_global_transform_with_canvas().affine_inverse() * center_canvas
		match rarity:
			CharacterEnums.PlayerRarity.COMMON:
				_add_trauma(0.14)
				_spawn_pixel_burst(center_local, rarity_color, 8, 150.0)
			CharacterEnums.PlayerRarity.RARE:
				_add_trauma(0.34)
				_spawn_pixel_burst(center_local, rarity_color, 16, 220.0)
			CharacterEnums.PlayerRarity.EPIC:
				_add_trauma(0.58)
				_spawn_pixel_burst(center_local, rarity_color, 26, 280.0)
				_trigger_stage_flash(rarity_color, 0.14)
			CharacterEnums.PlayerRarity.LEGENDARY:
				_add_trauma(0.88)
				_spawn_pixel_burst(center_local, rarity_color, 36, 340.0)
				_spawn_pixel_burst(center_local, UiTheme.TEXT_PRIMARY, 16, 200.0)
				_trigger_stage_flash(rarity_color, 0.22)
	_update_skip_button_state()


func _add_trauma(amount: float) -> void:
	if _reduce_motion or amount <= 0.0:
		return
	if _trauma <= 0.0:
		_last_shake_usec = Time.get_ticks_usec()
		set_process(true)
	_trauma = minf(_trauma + amount, 1.0)


func _trigger_stage_flash(tint: Color, max_alpha: float) -> void:
	if _reduce_motion:
		return
	if _flash_tween != null:
		_flash_tween.kill()
	_stage_flash.color = Color(tint.r, tint.g, tint.b, max_alpha)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_stage_flash, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _spawn_pixel_burst(local_pos: Vector2, tint: Color, count: int, speed: float) -> void:
	var burst := BURST_SCENE.instantiate() as CPUParticles2D
	burst.position = local_pos
	burst.texture = _pixel_spark_tex
	burst.amount = count
	burst.initial_velocity_min = speed * 0.45
	burst.initial_velocity_max = speed
	burst.scale_amount_min = 0.7
	burst.scale_amount_max = 1.4
	burst.color = tint
	burst.emitting = true
	_particle_layer.add_child(burst)

	get_tree().create_timer(0.95, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)


static func _create_pixel_square_texture(px_size: int) -> ImageTexture:
	var img: Image = Image.create_empty(px_size, px_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


func _reveal_all_cards() -> void:
	for card in _active_cards:
		card.reveal_immediate()
	_update_skip_button_state()


func _update_skip_button_state() -> void:
	var any_hidden: bool = false
	for card in _active_cards:
		if not card.is_revealed:
			any_hidden = true
			break
	_skip_btn.disabled = not any_hidden
	if not any_hidden and not _active_cards.is_empty():
		_status_label.add_theme_color_override("font_color", UiTheme.POSITIVE)
		_status_label.text = "Signings added to your collection"
