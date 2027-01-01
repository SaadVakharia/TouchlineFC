class_name CardView
extends PanelContainer

## Collectible 16-bit football trading card UI backed by res://scenes/components/CardView.tscn.
## Visual layout, foil ShaderMaterials, crest back, and AnimationPlayer flip tracks live in the scene.

signal clicked(card: CardView)
signal revealed(card: CardView)

const FOIL_RARE: ShaderMaterial = preload("res://assets/materials/foil_rare.tres")
const FOIL_EPIC: ShaderMaterial = preload("res://assets/materials/foil_epic.tres")
const FOIL_LEGENDARY: ShaderMaterial = preload("res://assets/materials/foil_legendary.tres")

static var _rarity_style_cache: Dictionary = {} # rarity (int) -> {front, selected, back}

var character: CharacterData = null
var is_revealed: bool = true

var _reduce_motion: bool = false
var reduce_motion: bool:
	get: return _reduce_motion
	set(value):
		_reduce_motion = value
		if _shine_overlay != null:
			_shine_overlay.visible = is_revealed and not _reduce_motion and _has_foil

var _front_style: StyleBoxFlat
var _selected_style: StyleBoxFlat
var _back_style: StyleBoxFlat
var _has_foil: bool = false
var _is_animating: bool = false
var _gleam_tween: Tween = null
var _press_pos: Vector2 = Vector2(-1.0, -1.0)
var _press_active: bool = false

@onready var _front_root: Control = %FrontMargin
@onready var _back_root: Control = %BackCenter
@onready var _rarity_strip: ColorRect = %RarityStrip
@onready var _status_badge: Label = %StatusBadge
@onready var _ovr_label: Label = %OvrLabel
@onready var _pos_label: Label = %PosLabel
@onready var _flag_tex: TextureRect = %FlagTex
@onready var _nation_label: Label = %NationLabel
@onready var _age_level_label: Label = %AgeLevelLabel
@onready var _renderer: CharacterRenderer = %CharacterRenderer
@onready var _name_label: Label = %NameLabel
@onready var _role_label: Label = %RoleLabel
@onready var _back_bar: ColorRect = %BackBar
@onready var _back_rarity_label: Label = %BackRarityLabel
@onready var _shine_overlay: ColorRect = %FoilOverlay
@onready var _anim_player: AnimationPlayer = %AnimPlayer

@onready var _val_labels: Array[Label] = [%Val0, %Val1, %Val2, %Val3, %Val4, %Val5]
@onready var _key_labels: Array[Label] = [%Key0, %Key1, %Key2, %Key3, %Key4, %Key5]


func _ready() -> void:
	if _anim_player != null:
		_anim_player.animation_finished.connect(_on_anim_finished)


func setup(
	p_character: CharacterData,
	_renderer_scene: PackedScene,
	start_face_down: bool = false,
	status_badge_text: String = "",
	status_badge_color: Color = Color(-1, -1, -1, -1),
	animate_idle: bool = true,
	enable_foil: bool = true
) -> void:
	character = p_character
	is_revealed = not start_face_down
	pivot_offset = custom_minimum_size * 0.5

	var rarity_accent: Color = UiTheme.get_rarity_accent(character.rarity)
	var styles: Dictionary = _get_rarity_styles(character.rarity, rarity_accent)
	_front_style = styles["front"] as StyleBoxFlat
	_selected_style = styles["selected"] as StyleBoxFlat
	_back_style = styles["back"] as StyleBoxFlat

	_rarity_strip.color = rarity_accent
	if not status_badge_text.is_empty():
		_status_badge.visible = true
		_status_badge.text = status_badge_text
		_status_badge.add_theme_color_override("font_color", UiTheme.POSITIVE if status_badge_color.r < 0.0 else status_badge_color)
	else:
		_status_badge.visible = false

	_ovr_label.text = str(character.overall)
	_pos_label.text = CharacterEnums.position_to_str(character.position)
	_pos_label.add_theme_color_override("font_color", rarity_accent.lightened(0.22))
	_flag_tex.texture = CharacterComponentLibrary.get_flag_texture(character.nationality_code)
	_nation_label.text = character.nationality_code
	_age_level_label.text = "%dy · Lv.%d" % [character.age, character.level]

	_renderer.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	_renderer.enable_idle_animation = animate_idle
	_renderer.apply_character(character)

	var role_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(character.role_style)
	_name_label.text = character.display_name
	_role_label.text = "%s · %s" % [role_info.name, role_info.short_code]
	_role_label.add_theme_color_override("font_color", Color.html(role_info.accent_hex))

	var stats: Array[Dictionary] = character.get_display_stats()
	for i in range(mini(6, stats.size())):
		var val: int = int(stats[i]["value"])
		_val_labels[i].text = str(val)
		_val_labels[i].add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if val >= 85 else UiTheme.TEXT_SECONDARY)
		_key_labels[i].text = str(stats[i]["label"])

	_back_bar.color = rarity_accent
	_back_rarity_label.text = CharacterEnums.rarity_to_str(character.rarity)

	_apply_foil_preset(character, enable_foil)
	_apply_face_state()


static func _get_rarity_styles(rarity: int, rarity_accent: Color) -> Dictionary:
	if _rarity_style_cache.has(rarity):
		return _rarity_style_cache[rarity] as Dictionary
	var rarity_bg: Color = UiTheme.get_rarity_card_surface(rarity)
	var entry: Dictionary = {
		"front": UiTheme.make_top_accent_card(rarity_bg, rarity_accent, 12, 0, 0, false),
		"selected": UiTheme.make_top_accent_card(rarity_bg, rarity_accent, 12, 0, 0, true),
		"back": UiTheme.make_panel(UiTheme.BG_DEEP, 12, 16, 16, rarity_accent, 1),
	}
	_rarity_style_cache[rarity] = entry
	return entry


func _apply_foil_preset(c: CharacterData, enable_foil: bool = true) -> void:
	if not enable_foil:
		_has_foil = false
		_shine_overlay.material = null
		return
	var base_mat: ShaderMaterial = null
	match c.rarity:
		CharacterEnums.PlayerRarity.RARE: base_mat = FOIL_RARE
		CharacterEnums.PlayerRarity.EPIC: base_mat = FOIL_EPIC
		CharacterEnums.PlayerRarity.LEGENDARY: base_mat = FOIL_LEGENDARY
	_has_foil = base_mat != null
	# Share the preloaded ShaderMaterial per rarity (zero per-card material duplication / batch breaks)
	_shine_overlay.material = base_mat if _has_foil else null


func set_selected(is_sel: bool) -> void:
	if not is_revealed:
		return
	add_theme_stylebox_override("panel", _selected_style if is_sel else _front_style)


func reveal_animated(p_reduce_motion: bool = false) -> void:
	if is_revealed or _is_animating:
		return
	_is_animating = true
	pivot_offset = size * 0.5
	var rarity: int = character.rarity if character != null else CharacterEnums.PlayerRarity.COMMON
	var anim_name: StringName = &"flip_reveal_big" if (not p_reduce_motion and rarity >= CharacterEnums.PlayerRarity.EPIC) else &"flip_reveal"
	_anim_player.speed_scale = 1.35 if p_reduce_motion else 1.0
	_anim_player.play(anim_name)


func _commit_reveal_swap() -> void:
	is_revealed = true
	_apply_face_state()
	if not _reduce_motion and character != null and character.rarity >= CharacterEnums.PlayerRarity.RARE:
		_play_rarity_gleam(UiTheme.get_rarity_accent(character.rarity))
	revealed.emit(self)


func _on_anim_finished(_anim_name: StringName) -> void:
	scale = Vector2.ONE
	_is_animating = false


func _play_rarity_gleam(accent: Color) -> void:
	if _gleam_tween != null:
		_gleam_tween.kill()
	var gleam := _front_style.duplicate() as StyleBoxFlat
	gleam.border_color = accent
	gleam.border_width_top = 2
	gleam.border_width_bottom = 2
	gleam.border_width_left = 2
	gleam.border_width_right = 2
	add_theme_stylebox_override("panel", gleam)

	_gleam_tween = create_tween()
	_gleam_tween.tween_property(gleam, "border_color", UiTheme.HAIRLINE, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_gleam_tween.tween_callback(func() -> void:
		if is_instance_valid(self):
			add_theme_stylebox_override("panel", _front_style)
	)


func reveal_immediate() -> void:
	if is_revealed:
		return
	if _anim_player != null:
		_anim_player.stop()
	_is_animating = false
	scale = Vector2.ONE
	is_revealed = true
	_apply_face_state()
	revealed.emit(self)


func _exit_tree() -> void:
	if _gleam_tween != null:
		_gleam_tween.kill()
	if _anim_player != null:
		_anim_player.stop()
	scale = Vector2.ONE


func _apply_face_state() -> void:
	_front_root.visible = is_revealed
	_back_root.visible = not is_revealed
	if _shine_overlay != null:
		_shine_overlay.visible = is_revealed and not _reduce_motion and _has_foil
	add_theme_stylebox_override("panel", _front_style if is_revealed else _back_style)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_press_active = true
		_press_pos = mb.global_position
	elif _press_active:
		_press_active = false
		if mb.global_position.distance_to(_press_pos) < 18.0:
			_trigger_tap()


func _trigger_tap() -> void:
	if not is_revealed:
		reveal_animated(_reduce_motion)
	else:
		clicked.emit(self)
