class_name PackOpeningView
extends Control

## Pack shop and skippable reveal stage with trauma screen shake,
## 16-bit pixel bursts, restrained tonal flashes, and reduce-motion toggle.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const TRAUMA_DECAY: float = 2.4
const MAX_SHAKE_OFFSET: Vector2 = Vector2(14.0, 10.0)

const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")

var _renderer_scene: PackedScene
var _pack_manager: PackManager
var _pixel_spark_tex: ImageTexture

var _stage_shake_pivot: Control
var _particle_layer: Node2D
var _stage_flash: ColorRect
var _reveal_row: HBoxContainer
var _status_label: Label
var _skip_btn: Button
var _reduce_motion_btn: Button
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
	_build_layout()


func _process(_delta: float) -> void:
	if _trauma <= 0.0:
		return
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - _last_shake_usec) / 1000000.0, 0.0, 0.05)
	_last_shake_usec = now

	_trauma = maxf(_trauma - TRAUMA_DECAY * dt, 0.0)
	if _trauma <= 0.0:
		_stage_shake_pivot.position = Vector2.ZERO
		return
	var shake: float = _trauma * _trauma
	_shake_time += dt * 42.0
	_stage_shake_pivot.position = Vector2(
		sin(_shake_time * 1.7) * MAX_SHAKE_OFFSET.x * shake,
		sin(_shake_time * 2.3) * MAX_SHAKE_OFFSET.y * shake
	)


func _exit_tree() -> void:
	_trauma = 0.0
	if _flash_tween != null:
		_flash_tween.kill()
	if _stage_shake_pivot != null:
		_stage_shake_pivot.position = Vector2.ZERO


func _build_layout() -> void:
	var vbox := VBoxContainer.new()
	vbox.anchor_right = 1.0
	vbox.anchor_bottom = 1.0
	vbox.add_theme_constant_override("separation", 16)
	add_child(vbox)

	var store_header := Label.new()
	store_header.text = "Scout packs"
	UiTheme.apply_display_font(store_header, 32)
	store_header.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	vbox.add_child(store_header)

	var pack_row := HBoxContainer.new()
	pack_row.add_theme_constant_override("separation", 16)
	vbox.add_child(pack_row)

	for pack in PackManager.get_packs():
		pack_row.add_child(_build_pack_tile(pack))

	var reveal_header_row := HBoxContainer.new()
	reveal_header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(reveal_header_row)

	_status_label = Label.new()
	_status_label.text = "Select a pack to sign three footballers"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_label.add_theme_font_size_override("font_size", 17)
	_status_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	reveal_header_row.add_child(_status_label)

	_reduce_motion_btn = Button.new()
	_reduce_motion_btn.text = "Reduce motion: Off"
	_reduce_motion_btn.custom_minimum_size = Vector2(152, 36)
	UiTheme.style_secondary_button(_reduce_motion_btn, 36)
	_reduce_motion_btn.pressed.connect(_toggle_reduce_motion)
	reveal_header_row.add_child(_reduce_motion_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "Reveal all"
	_skip_btn.custom_minimum_size = Vector2(120, 36)
	_skip_btn.disabled = true
	UiTheme.style_secondary_button(_skip_btn, 36)
	_skip_btn.pressed.connect(_reveal_all_cards)
	reveal_header_row.add_child(_skip_btn)

	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.clip_contents = true
	stage_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 16, 24, 20))
	vbox.add_child(stage_panel)

	var stage_host := Control.new()
	stage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.add_child(stage_host)

	_stage_shake_pivot = Control.new()
	_stage_shake_pivot.anchor_right = 1.0
	_stage_shake_pivot.anchor_bottom = 1.0
	stage_host.add_child(_stage_shake_pivot)

	var center_stage := CenterContainer.new()
	center_stage.anchor_right = 1.0
	center_stage.anchor_bottom = 1.0
	_stage_shake_pivot.add_child(center_stage)

	_reveal_row = HBoxContainer.new()
	_reveal_row.add_theme_constant_override("separation", 24)
	center_stage.add_child(_reveal_row)

	for s in range(3):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(212, 292)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.10, 0.12, 0.11, 0.45), 12, 16, 16, UiTheme.HAIRLINE_STRONG, 1))
		var num_lbl := Label.new()
		num_lbl.text = str(s + 1)
		num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		num_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		UiTheme.apply_display_font(num_lbl, 36)
		num_lbl.add_theme_color_override("font_color", Color(0.93, 0.95, 0.94, 0.12))
		slot.add_child(num_lbl)
		_reveal_row.add_child(slot)

	_particle_layer = Node2D.new()
	_particle_layer.z_index = 20
	stage_host.add_child(_particle_layer)

	_stage_flash = ColorRect.new()
	_stage_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_stage_flash.anchor_right = 1.0
	_stage_flash.anchor_bottom = 1.0
	_stage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_host.add_child(_stage_flash)


func _build_pack_tile(pack: Dictionary) -> PanelContainer:
	var pack_id: String = str(pack.get("id", "bronze"))
	var tier_tint: Color = Color.html(str(pack.get("accent_hex", "#CD7F32")))
	var is_featured: bool = pack_id == "gold"

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 12, 16, 14))

	var outer_hbox := HBoxContainer.new()
	outer_hbox.add_theme_constant_override("separation", 14)
	panel.add_child(outer_hbox)

	var pack_art := TextureRect.new()
	pack_art.texture = ResourceLoader.load("res://assets/packs/pack_%s.png" % pack_id) as Texture2D
	pack_art.custom_minimum_size = Vector2(64, 88)
	pack_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pack_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pack_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pack_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pack_art.pivot_offset = Vector2(32, 44)
	outer_hbox.add_child(pack_art)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	outer_hbox.add_child(vbox)

	var strip := ColorRect.new()
	strip.color = tier_tint
	strip.custom_minimum_size = Vector2(32, 3)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vbox.add_child(strip)

	var title := Label.new()
	title.text = str(pack.get("name", "Pack"))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = str(pack.get("subtitle", ""))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	vbox.add_child(sub)

	var leg_pct: float = float(pack.get("legendary_weight", 0.0)) * 100.0
	var odds := Label.new()
	odds.text = "Common %d%% · Rare %d%% · Epic %d%% · Legendary %s%%" % [
		int(float(pack.get("common_weight", 0.0)) * 100.0),
		int(float(pack.get("rare_weight", 0.0)) * 100.0),
		int(float(pack.get("epic_weight", 0.0)) * 100.0),
		("%.1f" % leg_pct).trim_suffix(".0")
	]
	odds.add_theme_font_size_override("font_size", 14)
	odds.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	vbox.add_child(odds)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(spacer)

	var btn := Button.new()
	btn.text = "Open · %d coins" % int(pack.get("cost_coins", 100))
	if is_featured:
		UiTheme.style_primary_button(btn, 42)
	else:
		UiTheme.style_secondary_button(btn, 42)

	btn.pressed.connect(func() -> void:
		if not _reduce_motion:
			var t := pack_art.create_tween()
			t.tween_property(pack_art, "scale", Vector2(1.12, 0.90), 0.08).set_trans(Tween.TRANS_QUAD)
			t.tween_property(pack_art, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_open_pack(pack)
	)
	vbox.add_child(btn)
	return panel


func _toggle_reduce_motion() -> void:
	_reduce_motion = not _reduce_motion
	_reduce_motion_btn.text = "Reduce motion: On" if _reduce_motion else "Reduce motion: Off"
	for card in _active_cards:
		card.reduce_motion = _reduce_motion
	if _reduce_motion:
		_trauma = 0.0
		_stage_shake_pivot.position = Vector2.ZERO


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

	_skip_btn.disabled = false
	_status_label.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	_status_label.text = "%s opened — tap a card to flip or choose Reveal all" % str(pack.get("name", "Pack"))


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
	var burst := CPUParticles2D.new()
	burst.position = local_pos
	burst.texture = _pixel_spark_tex
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.emitting = true
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = count
	burst.lifetime = 0.65
	burst.spread = 180.0
	burst.direction = Vector2.UP
	burst.initial_velocity_min = speed * 0.45
	burst.initial_velocity_max = speed
	burst.gravity = Vector2(0.0, 380.0)
	burst.damping_min = 40.0
	burst.damping_max = 80.0
	burst.scale_amount_min = 0.7
	burst.scale_amount_max = 1.4
	burst.color = tint

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	burst.color_ramp = grad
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
