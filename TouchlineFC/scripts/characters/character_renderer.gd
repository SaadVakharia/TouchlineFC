class_name CharacterRenderer
extends Node2D

## Dual-scale 16-bit pixel-art character renderer.
## Supports both Card48 (48x48 expressive arcade sprite) and Pitch24 (24x24 compact pitch sprite)
## from the exact same AppearanceConfig.

const PALETTE_SHADER_PATH: String = "res://assets/shaders/pixel_palette.gdshader"

@export var scale_mode: int = CharacterEnums.CharacterScaleMode.CARD48
@export var enable_idle_animation: bool = true

static var _cached_palette_shader: Shader = null
static var _shared_materials: Dictionary = {}

var current_appearance: AppearanceConfig = null

var _anim_time: float = 0.0
var _anim_phase_offset: float = 0.0

var _rig_root: Node2D
var _lower_body_pivot: Node2D
var _torso_pivot: Node2D
var _head_pivot: Node2D

var _shadow: Sprite2D
var _boots: Sprite2D
var _legs_skin: Sprite2D
var _socks: Sprite2D
var _shorts: Sprite2D
var _jersey_base: Sprite2D
var _jersey_pattern: Sprite2D
var _collar: Sprite2D
var _arms_skin: Sprite2D
var _sleeves: Sprite2D
var _neck: Sprite2D
var _hair_back: Sprite2D
var _face: Sprite2D
var _eyes: Sprite2D
var _eyebrows: Sprite2D
var _nose: Sprite2D
var _mouth: Sprite2D
var _hair_front: Sprite2D
var _facial_hair: Sprite2D
var _accessory: Sprite2D

var _initialized: bool = false
var _pending_appearance: AppearanceConfig = null
var _in_match_motion: bool = false
var _match_vel: Vector2 = Vector2.ZERO
var _match_kicking: bool = false
var _match_celebrating: bool = false
var _match_gk_diving: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_initialized()
	if _pending_appearance != null:
		apply_appearance(_pending_appearance)
		_pending_appearance = null


func set_match_motion(velocity: Vector2, kicking: bool, celebrating: bool, gk_diving: bool) -> void:
	_in_match_motion = true
	_match_vel = velocity
	_match_kicking = kicking
	_match_celebrating = celebrating
	_match_gk_diving = gk_diving


func _process(delta: float) -> void:
	if not _initialized:
		return
	_anim_time += delta
	if _in_match_motion:
		var speed: float = _match_vel.length()
		var t: float = _anim_time + _anim_phase_offset
		if _match_celebrating:
			var jump: float = -absf(sin(t * 9.5)) * 5.0
			_rig_root.position = Vector2(0.0, jump)
			_rig_root.rotation = sin(t * 8.0) * 0.08
			_torso_pivot.position = Vector2.ZERO
			_head_pivot.position = Vector2.ZERO
		elif _match_gk_diving:
			var dir: float = 1.0 if _match_vel.y >= 0.0 else -1.0
			_rig_root.position = Vector2(0.0, -1.0)
			_rig_root.rotation = dir * 0.42
		elif _match_kicking:
			var dir_x: float = 1.0 if _match_vel.x >= 0.0 else -1.0
			_rig_root.position = Vector2(dir_x * 1.2, -1.5)
			_rig_root.rotation = dir_x * 0.22
		elif speed > 20.0:
			var stride_rate: float = clampf(speed * 0.085, 8.0, 16.0)
			var hop: float = -absf(sin(t * stride_rate)) * 2.2
			var lean: float = clampf(_match_vel.x / 240.0, -1.0, 1.0) * 0.08 + sin(t * stride_rate) * 0.07
			_rig_root.position = Vector2(0.0, hop)
			_rig_root.rotation = lean
			_torso_pivot.position = Vector2(0.0, hop * 0.25)
			_head_pivot.position = Vector2(0.0, hop * 0.25)
		else:
			var phase: float = sin(t * 4.2)
			var pixel_bob: float = -1.0 if phase > 0.35 else 0.0
			_rig_root.position = Vector2.ZERO
			_rig_root.rotation = 0.0
			_torso_pivot.position = Vector2(0.0, pixel_bob)
			_head_pivot.position = Vector2(0.0, pixel_bob)
		return

	if not enable_idle_animation:
		return
	var idle_phase: float = sin((_anim_time + _anim_phase_offset) * 4.2)
	var idle_bob: float = -1.0 if idle_phase > 0.35 else 0.0
	_torso_pivot.position = Vector2(0.0, idle_bob)
	_head_pivot.position = Vector2(0.0, idle_bob)


func apply_character(character: CharacterData) -> void:
	_anim_phase_offset = float(absi(character.seed_val % 1000)) * 0.01
	apply_appearance(character.appearance)


func apply_appearance(config: AppearanceConfig) -> void:
	current_appearance = config
	if not _initialized:
		_pending_appearance = config
		return
	if scale_mode == CharacterEnums.CharacterScaleMode.PITCH24:
		_apply_pitch24(config)
	else:
		_apply_card48(config)


func _apply_card48(config: AppearanceConfig) -> void:
	_update_sprite_offsets(Vector2(0.0, -22.0))
	var lib := CharacterComponentLibrary

	var skin_color: Color = Color.html(config.skin_tone_hex)
	var hair_color: Color = Color.html(config.hair_color_hex)
	var jersey_primary: Color = Color.html(config.jersey_primary_hex)
	var jersey_secondary: Color = Color.html(config.jersey_secondary_hex)
	var shorts_color: Color = Color.html(config.shorts_color_hex)
	var socks_color: Color = Color.html(config.socks_color_hex)
	var boots_color: Color = Color.html(config.boots_color_hex)
	var acc_color: Color = Color.html(config.accessory_color_hex)

	_rig_root.scale = Vector2(1.0, config.height_scale)
	_torso_pivot.scale = Vector2(config.shoulder_scale, 1.0)
	_head_pivot.scale = Vector2.ONE

	_shadow.texture = lib.get_texture("res://assets/characters/pixel48/body_parts/shadow.png")
	_set_tinted_sprite(_boots, _entry_tex(lib, "boots", config.boots_id, "texture"), boots_color)
	_set_tinted_sprite(_legs_skin, lib.get_texture("res://assets/characters/pixel48/body_parts/legs_skin.png"), skin_color)
	_set_tinted_sprite(_socks, _entry_tex(lib, "socks", config.socks_id, "texture"), socks_color)
	_set_tinted_sprite(_shorts, _entry_tex(lib, "shorts", config.shorts_id, "texture"), shorts_color)

	_set_tinted_sprite(_jersey_base, lib.get_texture("res://assets/characters/pixel48/kits/jersey_base.png"), jersey_primary)
	_jersey_pattern.texture = _entry_tex(lib, "jerseyPatterns", config.jersey_pattern_id, "texture")
	_jersey_pattern.self_modulate = jersey_secondary
	_set_tinted_sprite(_collar, _entry_tex(lib, "collars", config.collar_id, "texture"), jersey_secondary)

	_set_tinted_sprite(_arms_skin, lib.get_texture("res://assets/characters/pixel48/body_parts/arms_skin.png"), skin_color)
	_set_tinted_sprite(_sleeves, _entry_tex(lib, "sleeves", config.sleeves_id, "texture"), jersey_primary)

	_set_tinted_sprite(_neck, lib.get_texture("res://assets/characters/pixel48/body_parts/neck.png"), skin_color)
	var hair_entry: Dictionary = lib.find_by_id(lib.get_component_list("hairstyles"), config.hair_id)
	_set_tinted_sprite(_hair_back, lib.get_texture(str(hair_entry.get("backTexture", ""))), hair_color)

	_set_tinted_sprite(_face, _entry_tex(lib, "faces", config.face_id, "texture"), skin_color)

	var natural_facial_color: Color = Color.html("#3A2B22") if hair_color.s > 0.55 else hair_color.darkened(0.10)
	_eyes.texture = _entry_tex(lib, "eyes", config.eyes_id, "texture")
	_set_tinted_sprite(_eyebrows, _entry_tex(lib, "eyebrows", config.eyebrows_id, "texture"), natural_facial_color)
	_nose.texture = _entry_tex(lib, "noses", config.nose_id, "texture")
	_mouth.texture = _entry_tex(lib, "mouths", config.mouth_id, "texture")

	_set_tinted_sprite(_hair_front, lib.get_texture(str(hair_entry.get("texture", ""))), hair_color)
	_set_tinted_sprite(_facial_hair, _entry_tex(lib, "facialHair", config.facial_hair_id, "texture"), natural_facial_color)

	var acc_entry: Dictionary = lib.find_by_id(lib.get_component_list("accessories"), config.accessory_id)
	var acc_tex: Texture2D = lib.get_texture(str(acc_entry.get("texture", "")))
	if CharacterComponentLibrary.entry_has_tag(acc_entry, "untinted"):
		_accessory.material = null
		_accessory.texture = acc_tex
	else:
		_set_tinted_sprite(_accessory, acc_tex, acc_color)

	_reparent_accessory(config.accessory_id)


func _apply_pitch24(config: AppearanceConfig) -> void:
	_update_sprite_offsets(Vector2(0.0, -10.0))
	var lib := CharacterComponentLibrary

	var skin_color: Color = Color.html(config.skin_tone_hex)
	var hair_color: Color = Color.html(config.hair_color_hex)
	var jersey_primary: Color = Color.html(config.jersey_primary_hex)
	var jersey_secondary: Color = Color.html(config.jersey_secondary_hex)
	var shorts_color: Color = Color.html(config.shorts_color_hex)
	var socks_color: Color = Color.html(config.socks_color_hex)
	var boots_color: Color = Color.html(config.boots_color_hex)
	var acc_color: Color = Color.html(config.accessory_color_hex)

	_rig_root.scale = Vector2.ONE
	_torso_pivot.scale = Vector2.ONE
	_head_pivot.scale = Vector2.ONE

	_shadow.texture = lib.get_texture("res://assets/characters/pixel24/body_parts/shadow.png")
	_set_tinted_sprite(_boots, lib.get_texture("res://assets/characters/pixel24/body_parts/boots.png"), boots_color)
	_legs_skin.texture = null
	_set_tinted_sprite(_socks, lib.get_texture("res://assets/characters/pixel24/body_parts/socks.png"), socks_color)
	_set_tinted_sprite(_shorts, lib.get_texture("res://assets/characters/pixel24/kits/shorts.png"), shorts_color)

	_set_tinted_sprite(_jersey_base, lib.get_texture("res://assets/characters/pixel24/kits/jersey_base.png"), jersey_primary)
	_jersey_pattern.texture = _entry_tex(lib, "jerseyPatterns", config.jersey_pattern_id, "pitchTexture")
	_jersey_pattern.self_modulate = jersey_secondary

	_collar.texture = null
	_arms_skin.texture = null
	_sleeves.texture = null
	_neck.texture = null
	_hair_back.texture = null

	_set_tinted_sprite(_face, lib.get_texture("res://assets/characters/pixel24/faces/head.png"), skin_color)
	_eyes.texture = lib.get_texture("res://assets/characters/pixel24/facial_features/eyes.png")
	_eyebrows.texture = null
	_nose.texture = null
	_mouth.texture = null

	var hair_entry: Dictionary = lib.find_by_id(lib.get_component_list("hairstyles"), config.hair_id)
	_set_tinted_sprite(_hair_front, lib.get_texture(str(hair_entry.get("pitchTexture", ""))), hair_color)

	var natural_facial_color: Color = Color.html("#3A2B22") if hair_color.s > 0.55 else hair_color.darkened(0.10)
	_set_tinted_sprite(_facial_hair, _entry_tex(lib, "facialHair", config.facial_hair_id, "pitchTexture"), natural_facial_color)

	var acc_entry: Dictionary = lib.find_by_id(lib.get_component_list("accessories"), config.accessory_id)
	var acc_tex: Texture2D = lib.get_texture(str(acc_entry.get("pitchTexture", "")))
	if CharacterComponentLibrary.entry_has_tag(acc_entry, "untinted"):
		_accessory.material = null
		_accessory.texture = acc_tex
	else:
		_set_tinted_sprite(_accessory, acc_tex, acc_color)

	_reparent_accessory(config.accessory_id)


static func _entry_tex(lib: Node, category: String, id: String, key: String) -> Texture2D:
	var list: Array = lib.get_component_list(category)
	var entry: Dictionary = lib.find_by_id(list, id)
	if entry.is_empty():
		return null
	var path: Variant = entry.get(key, "")
	if path == null:
		return null
	return lib.get_texture(str(path))


func _reparent_accessory(accessory_id: String) -> void:
	var body_acc: bool = accessory_id == "wristbands" or accessory_id == "captain_armband" or accessory_id == "gk_gloves"
	var target: Node = _torso_pivot if body_acc else _head_pivot
	if _accessory.get_parent() != target:
		var old_parent: Node = _accessory.get_parent()
		if old_parent != null:
			old_parent.remove_child(_accessory)
		target.add_child(_accessory)


func _update_sprite_offsets(offset: Vector2) -> void:
	for s in [_shadow, _boots, _legs_skin, _socks, _shorts, _jersey_base, _jersey_pattern,
			_collar, _arms_skin, _sleeves, _neck, _hair_back, _face, _eyes, _eyebrows,
			_nose, _mouth, _hair_front, _facial_hair, _accessory]:
		(s as Sprite2D).offset = offset


func _ensure_initialized() -> void:
	if _initialized:
		return
	if _cached_palette_shader == null:
		_cached_palette_shader = ResourceLoader.load(PALETTE_SHADER_PATH) as Shader

	_rig_root = _get_or_create_pivot(self, "RigRoot")
	_lower_body_pivot = _get_or_create_pivot(_rig_root, "LowerBodyPivot")
	_torso_pivot = _get_or_create_pivot(_rig_root, "TorsoPivot")
	_head_pivot = _get_or_create_pivot(_rig_root, "HeadPivot")

	_shadow = _create_layer_sprite(_rig_root, "Shadow", 1)
	_boots = _create_layer_sprite(_lower_body_pivot, "Boots", 2)
	_legs_skin = _create_layer_sprite(_lower_body_pivot, "LegsSkin", 3)
	_socks = _create_layer_sprite(_lower_body_pivot, "Socks", 3)
	_shorts = _create_layer_sprite(_lower_body_pivot, "Shorts", 4)

	_jersey_base = _create_layer_sprite(_torso_pivot, "JerseyBase", 5)
	_jersey_pattern = _create_layer_sprite(_torso_pivot, "JerseyPattern", 5)
	_collar = _create_layer_sprite(_torso_pivot, "Collar", 5)
	_arms_skin = _create_layer_sprite(_torso_pivot, "ArmsSkin", 6)
	_sleeves = _create_layer_sprite(_torso_pivot, "Sleeves", 6)

	_hair_back = _create_layer_sprite(_head_pivot, "HairBack", 7)
	_neck = _create_layer_sprite(_head_pivot, "Neck", 7)
	_face = _create_layer_sprite(_head_pivot, "Face", 8)
	_eyes = _create_layer_sprite(_head_pivot, "Eyes", 9)
	_eyebrows = _create_layer_sprite(_head_pivot, "Eyebrows", 9)
	_nose = _create_layer_sprite(_head_pivot, "Nose", 9)
	_mouth = _create_layer_sprite(_head_pivot, "Mouth", 9)
	_hair_front = _create_layer_sprite(_head_pivot, "HairFront", 10)
	_facial_hair = _create_layer_sprite(_head_pivot, "FacialHair", 11)
	_accessory = _create_layer_sprite(_head_pivot, "Accessory", 12)

	_initialized = true


static func _get_or_create_pivot(parent: Node, node_name: String) -> Node2D:
	var existing: Node2D = parent.get_node_or_null(node_name) as Node2D
	if existing != null:
		return existing
	var node := Node2D.new()
	node.name = node_name
	parent.add_child(node)
	return node


static func _create_layer_sprite(parent: Node, node_name: String, z_idx: int) -> Sprite2D:
	var existing: Sprite2D = parent.get_node_or_null(node_name) as Sprite2D
	if existing != null:
		existing.z_index = z_idx
		existing.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return existing
	var s := Sprite2D.new()
	s.name = node_name
	s.z_index = z_idx
	s.centered = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(s)
	return s


func _set_tinted_sprite(sprite: Sprite2D, texture: Texture2D, tint_color: Color) -> void:
	sprite.texture = texture
	if texture == null or _cached_palette_shader == null:
		return
	var key: int = tint_color.to_rgba32()
	var mat: ShaderMaterial
	if _shared_materials.has(key):
		mat = _shared_materials[key] as ShaderMaterial
	else:
		mat = ShaderMaterial.new()
		mat.shader = _cached_palette_shader
		mat.set_shader_parameter("tint_color", tint_color)
		_shared_materials[key] = mat
	sprite.material = mat
