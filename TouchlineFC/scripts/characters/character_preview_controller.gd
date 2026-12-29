class_name CharacterPreviewController
extends Control

## Generator Lab backed by res://scenes/character_preview/CharacterPreview.tscn.
## Displays 24 procedurally generated footballers using the unified CardView.tscn prefab.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const CARD_SCENE: PackedScene = preload("res://scenes/components/CardView.tscn")
const DEFAULT_BATCH_SIZE: int = 24

var _renderer_scene: PackedScene
var _generator: CharacterGenerator

@onready var _reset_btn: Button = %ResetButton
@onready var _new_batch_btn: Button = %NewBatchButton
@onready var _reproduce_btn: Button = %ReproduceButton
@onready var _grid: GridContainer = %CardGrid
@onready var _inspector_card_renderer: CharacterRenderer = %InspectorCardRenderer
@onready var _inspector_pitch_renderer: CharacterRenderer = %InspectorPitchRenderer
@onready var _inspector_name: Label = %InspectorName
@onready var _inspector_subtitle: Label = %InspectorSubtitle
@onready var _inspector_details: RichTextLabel = %InspectorDetails
@onready var _id_input: LineEdit = %IdInput
@onready var _status_label: Label = %StatusLabel

var _cards: Array[CardView] = []
var _batch_counter: int = 1


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_generator = CharacterGenerator.new()
	_reset_btn.pressed.connect(_load_default_deterministic_roster)
	_new_batch_btn.pressed.connect(_generate_next_batch)
	_reproduce_btn.pressed.connect(_reproduce_entered_id)
	_id_input.text_submitted.connect(func(_t: String) -> void: _reproduce_entered_id())
	_load_default_deterministic_roster()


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
