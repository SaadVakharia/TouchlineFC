class_name CharacterPreviewController
extends Control

## Milestone 1 Generator Lab: displays 24 procedurally generated footballers,
## dual-scale inspector, batch generation, and deterministic Player ID reproduction.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")
const DEFAULT_BATCH_SIZE: int = 24

var _renderer_scene: PackedScene
var _generator: CharacterGenerator

var _grid: GridContainer
var _inspector_card_renderer: CharacterRenderer
var _inspector_pitch_renderer: CharacterRenderer
var _inspector_name: Label
var _inspector_subtitle: Label
var _inspector_details: RichTextLabel
var _id_input: LineEdit
var _status_label: Label

var _cards: Array[CardView] = []
var _batch_counter: int = 1


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_generator = CharacterGenerator.new()
	_build_layout()
	_load_default_deterministic_roster()


func _build_layout() -> void:
	var main_vbox := VBoxContainer.new()
	main_vbox.anchor_right = 1.0
	main_vbox.anchor_bottom = 1.0
	main_vbox.add_theme_constant_override("separation", 12)
	add_child(main_vbox)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	main_vbox.add_child(toolbar)

	var title_label := Label.new()
	title_label.text = "Procedural footballer generator"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	toolbar.add_child(title_label)

	var reset_btn := Button.new()
	reset_btn.text = "Default 24 (FC-0001–0024)"
	UiTheme.style_secondary_button(reset_btn, 36)
	reset_btn.pressed.connect(_load_default_deterministic_roster)
	toolbar.add_child(reset_btn)

	var new_batch_btn := Button.new()
	new_batch_btn.text = "Generate next 24"
	UiTheme.style_primary_button(new_batch_btn, 36)
	new_batch_btn.pressed.connect(_generate_next_batch)
	toolbar.add_child(new_batch_btn)

	var id_bar := HBoxContainer.new()
	id_bar.add_theme_constant_override("separation", 8)
	main_vbox.add_child(id_bar)

	var id_prompt := Label.new()
	id_prompt.text = "Player ID"
	id_prompt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	id_prompt.add_theme_font_size_override("font_size", 16)
	id_prompt.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	id_bar.add_child(id_prompt)

	_id_input = LineEdit.new()
	_id_input.placeholder_text = "FC-0007"
	_id_input.custom_minimum_size = Vector2(200, 36)
	UiTheme.style_input(_id_input, 36)
	_id_input.text_submitted.connect(func(_t: String) -> void: _reproduce_entered_id())
	id_bar.add_child(_id_input)

	var reproduce_btn := Button.new()
	reproduce_btn.text = "Reproduce"
	UiTheme.style_secondary_button(reproduce_btn, 36)
	reproduce_btn.pressed.connect(_reproduce_entered_id)
	id_bar.add_child(reproduce_btn)

	_status_label = Label.new()
	_status_label.text = "Deterministic seed engine active"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	id_bar.add_child(_status_label)

	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 16)
	main_vbox.add_child(body_hbox)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.85
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_hbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

	var inspector_panel := PanelContainer.new()
	inspector_panel.custom_minimum_size = Vector2(360, 0)
	inspector_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_panel.size_flags_stretch_ratio = 1.0
	inspector_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 16, 16))
	body_hbox.add_child(inspector_panel)

	var inspector_vbox := VBoxContainer.new()
	inspector_vbox.add_theme_constant_override("separation", 12)
	inspector_panel.add_child(inspector_vbox)

	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 8)
	inspector_vbox.add_child(preview_row)

	var card_res: Dictionary = _build_preview_box("Card · 48×48", UiTheme.BG_DEEP, UiTheme.HAIRLINE, 192, 192, CharacterEnums.CharacterScaleMode.CARD48)
	var card_frame: PanelContainer = card_res["panel"] as PanelContainer
	_inspector_card_renderer = card_res["renderer"] as CharacterRenderer
	card_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.add_child(card_frame)

	var pitch_res: Dictionary = _build_preview_box("Pitch · 24×24", UiTheme.TURF_BG, UiTheme.TURF_LINE, 112, 192, CharacterEnums.CharacterScaleMode.PITCH24)
	_inspector_pitch_renderer = pitch_res["renderer"] as CharacterRenderer
	preview_row.add_child(pitch_res["panel"] as PanelContainer)

	_inspector_name = Label.new()
	_inspector_name.text = "Select a footballer"
	_inspector_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspector_name.add_theme_font_size_override("font_size", 26)
	_inspector_name.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	inspector_vbox.add_child(_inspector_name)

	_inspector_subtitle = Label.new()
	_inspector_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspector_subtitle.add_theme_font_size_override("font_size", 15)
	_inspector_subtitle.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	inspector_vbox.add_child(_inspector_subtitle)

	inspector_vbox.add_child(UiTheme.make_chalk_rule())

	_inspector_details = RichTextLabel.new()
	_inspector_details.bbcode_enabled = true
	_inspector_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_details.scroll_active = true
	_inspector_details.add_theme_font_size_override("normal_font_size", 16)
	_inspector_details.add_theme_color_override("default_color", UiTheme.TEXT_SECONDARY)
	inspector_vbox.add_child(_inspector_details)


func _build_preview_box(header: String, bg: Color, border: Color, vp_w: int, vp_h: int, mode: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 8, 4, 8, border))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var tag := Label.new()
	tag.text = header
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	vbox.add_child(tag)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(center)

	var vp_container := SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(vp_w, vp_h)
	vp_container.stretch = false
	vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(vp_container)

	var vp := SubViewport.new()
	vp.size = Vector2i(vp_w, vp_h)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	vp_container.add_child(vp)

	var renderer := _renderer_scene.instantiate() as CharacterRenderer
	renderer.scale_mode = mode
	renderer.position = Vector2(vp_w * 0.5, vp_h - 14.0) if mode == CharacterEnums.CharacterScaleMode.CARD48 else Vector2(vp_w * 0.5, vp_h * 0.70)
	renderer.scale = Vector2(4.0, 4.0)
	renderer.enable_idle_animation = true
	vp.add_child(renderer)
	return {"panel": panel, "renderer": renderer}


func _load_default_deterministic_roster() -> void:
	var chars: Array[CharacterData] = []
	for i in range(1, DEFAULT_BATCH_SIZE + 1):
		chars.append(_generator.generate_by_id("FC-%04d" % i))
	_populate_grid(chars)
	_status_label.text = "Default roster FC-0001 to FC-0024"


func _generate_next_batch() -> void:
	var start: int = _batch_counter * DEFAULT_BATCH_SIZE + 1
	_batch_counter += 1
	var chars: Array[CharacterData] = []
	for i in range(DEFAULT_BATCH_SIZE):
		chars.append(_generator.generate_by_id("FC-%04d" % (start + i)))
	_populate_grid(chars)
	_status_label.text = "Batch FC-%04d to FC-%04d" % [start, start + DEFAULT_BATCH_SIZE - 1]


static func _hex_u64(v: int) -> String:
	var hi: int = (v >> 32) & 0xFFFFFFFF
	var lo: int = v & 0xFFFFFFFF
	return "0x%08X%08X" % [hi, lo]


func _reproduce_entered_id() -> void:
	var id: String = _id_input.text.strip_edges()
	if id.is_empty():
		_status_label.text = "Enter a player ID such as FC-0007"
		return
	var reproduced: CharacterData = _generator.generate_by_id(id)
	_select_character(reproduced)
	_status_label.text = "Reproduced %s · %s" % [id, _hex_u64(reproduced.seed_val)]


func _populate_grid(chars: Array[CharacterData]) -> void:
	for child in _grid.get_children():
		child.queue_free()
	_cards.clear()
	for c in chars:
		var card := CARD_SCENE.instantiate() as CardView
		_grid.add_child(card)
		card.setup(c, _renderer_scene, false)
		card.clicked.connect(func(cv: CardView) -> void:
			if cv.character != null:
				_select_character(cv.character)
		)
		_cards.append(card)
	if not chars.is_empty():
		_select_character(chars[0])


func _select_character(c: CharacterData) -> void:
	for card in _cards:
		card.set_selected(card.character != null and card.character.player_id == c.player_id)
	_inspector_card_renderer.apply_character(c)
	_inspector_pitch_renderer.apply_character(c)
	_id_input.text = c.player_id

	_inspector_name.text = c.display_name
	_inspector_subtitle.text = "%s · %s · %s · %s (%s) · Age %d · OVR %d" % [
		c.player_id, CharacterEnums.position_to_str(c.position), CharacterEnums.rarity_to_str(c.rarity),
		c.nationality, c.nationality_code, c.age, c.overall
	]

	var a: AppearanceConfig = c.appearance
	var stat_parts: PackedStringArray = PackedStringArray()
	for s in c.get_display_stats():
		stat_parts.append("%s %d" % [str(s["label"]), int(s["value"])])
	_inspector_details.text = (
		"[color=#76807B]Seed %s[/color]\n%s\n\n" % [_hex_u64(c.seed_val), " · ".join(stat_parts)] +
		"[color=#EEF1EF]Physical appearance[/color]\n" +
		"Build: %s (%.2f× height, %.2f× shoulders)\n" % [CharacterEnums.build_to_str(a.build), a.height_scale, a.shoulder_scale] +
		"Skin: %s · Face: %s\nEyes: %s · Brows: %s\nNose: %s · Mouth: %s\nHair: %s (%s) · Facial hair: %s\n\n" % [
			a.skin_tone_hex, a.face_id, a.eyes_id, a.eyebrows_id, a.nose_id, a.mouth_id, a.hair_id, a.hair_color_hex, a.facial_hair_id
		] +
		"[color=#EEF1EF]Kit and equipment[/color]\n" +
		"Kit: %s (%s / %s)\nPattern: %s · Collar: %s · Sleeves: %s\nShorts: %s · Socks: %s · Boots: %s\nAccessory: %s" % [
			a.kit_name, a.jersey_primary_hex, a.jersey_secondary_hex, a.jersey_pattern_id, a.collar_id, a.sleeves_id,
			a.shorts_id, a.socks_id, a.boots_id, a.accessory_id
		]
	)
