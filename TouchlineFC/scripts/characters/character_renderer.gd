@tool
class_name CharacterRenderer
extends Node2D

## Dual-scale 16-bit pixel-art character renderer.
## Supports both Card48 (48x48 expressive arcade sprite) and Pitch24 (24x24 compact pitch sprite)
## from the exact same AppearanceConfig.
## Full 4-pivot, 20-Sprite2D rig lives visually in res://scenes/character_preview/CharacterRenderer.tscn.

const PALETTE_SHADER_PATH: String = "res://assets/shaders/pixel_palette.gdshader"

@export_enum("Card48", "Pitch24") var scale_mode: int = 0:
	set(v):
		scale_mode = v
		if _initialized and Engine.is_editor_hint():
			_apply_editor_preview()
@export var enable_idle_animation: bool = true:
	set(v):
		enable_idle_animation = v
		if _initialized and not Engine.is_editor_hint():
			set_process(enable_idle_animation or _in_match_motion)

static var _cached_palette_shader: Shader = null
static var _shared_materials: Dictionary = {}
static var _baked_cache: Dictionary = {} # String key -> ImageTexture
static var _palette_span_cache: Dictionary = {} # String tex_path -> PackedInt32Array [byte_off, band, ...]
static var _raw_span_cache: Dictionary = {} # String tex_path -> PackedInt32Array [byte_off, r, g, b, a, ...]
const _BAKED_CACHE_MAX: int = 512

var current_appearance: AppearanceConfig = null
var _baked_sprite: Sprite2D = null

var _anim_time: float = 0.0
var _anim_phase_offset: float = 0.0

@onready var _rig_root: Node2D = %RigRoot
@onready var _lower_body_pivot: Node2D = %LowerBodyPivot
@onready var _torso_pivot: Node2D = %TorsoPivot
@onready var _head_pivot: Node2D = %HeadPivot

@onready var _shadow: Sprite2D = %Shadow
@onready var _boots: Sprite2D = %Boots
@onready var _legs_skin: Sprite2D = %LegsSkin
@onready var _socks: Sprite2D = %Socks
@onready var _shorts: Sprite2D = %Shorts
@onready var _jersey_base: Sprite2D = %JerseyBase
@onready var _jersey_pattern: Sprite2D = %JerseyPattern
@onready var _collar: Sprite2D = %Collar
@onready var _arms_skin: Sprite2D = %ArmsSkin
@onready var _sleeves: Sprite2D = %Sleeves
@onready var _neck: Sprite2D = %Neck
@onready var _hair_back: Sprite2D = %HairBack
@onready var _face: Sprite2D = %Face
@onready var _eyes: Sprite2D = %Eyes
@onready var _eyebrows: Sprite2D = %Eyebrows
@onready var _nose: Sprite2D = %Nose
@onready var _mouth: Sprite2D = %Mouth
@onready var _hair_front: Sprite2D = %HairFront
@onready var _facial_hair: Sprite2D = %FacialHair
@onready var _accessory: Sprite2D = %Accessory

var _initialized: bool = false
var _pending_appearance: AppearanceConfig = null
var _in_match_motion: bool = false
var _match_vel: Vector2 = Vector2.ZERO
var _match_kicking: bool = false
var _match_celebrating: bool = false
var _match_gk_diving: bool = false
var _match_gk_holding: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _cached_palette_shader == null:
		_cached_palette_shader = ResourceLoader.load(PALETTE_SHADER_PATH) as Shader
	_initialized = _rig_root != null
	if Engine.is_editor_hint():
		_apply_editor_preview()
		return
	# Hide the 20 legacy multi-shader layers at runtime and render via 1 baked Sprite2D (0 shader switches)
	_hide_legacy_layers()
	_baked_sprite = Sprite2D.new()
	_baked_sprite.name = "BakedSprite"
	_baked_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_baked_sprite.z_index = 5
	_rig_root.add_child(_baked_sprite)
	if not enable_idle_animation and not _in_match_motion:
		set_process(false)
	if _pending_appearance != null:
		apply_appearance(_pending_appearance)
		_pending_appearance = null


func _hide_legacy_layers() -> void:
	for s in [_shadow, _boots, _legs_skin, _socks, _shorts, _jersey_base, _jersey_pattern,
			_collar, _arms_skin, _sleeves, _neck, _hair_back, _face, _eyes, _eyebrows,
			_nose, _mouth, _hair_front, _facial_hair, _accessory]:
		if s != null:
			(s as Sprite2D).visible = false


func _apply_editor_preview() -> void:
	if not _initialized:
		return
	var is_pitch: bool = scale_mode == 1
	_update_sprite_offsets(Vector2(0.0, -10.0) if is_pitch else Vector2(0.0, -22.0))
	var base: String = "res://assets/characters/pixel24" if is_pitch else "res://assets/characters/pixel48"
	_shadow.texture = _try_load(base + "/body_parts/shadow.png")
	_set_tinted_sprite(_boots, _try_load(base + "/body_parts/boots.png" if is_pitch else base + "/equipment/boots_classic.png"), Color.html("#1F2937"))
	_set_tinted_sprite(_socks, _try_load(base + "/body_parts/socks.png" if is_pitch else base + "/kits/socks_solid.png"), Color.html("#EEF1EF"))
	_set_tinted_sprite(_shorts, _try_load(base + "/kits/shorts.png" if is_pitch else base + "/kits/shorts_classic.png"), Color.html("#141716"))
	_set_tinted_sprite(_jersey_base, _try_load(base + "/kits/jersey_base.png"), Color.html("#34B36E"))
	if is_pitch:
		_legs_skin.texture = null
		_collar.texture = null
		_arms_skin.texture = null
		_sleeves.texture = null
		_neck.texture = null
		_hair_back.texture = null
		_set_tinted_sprite(_face, _try_load(base + "/faces/head.png"), Color.html("#E5B887"))
		_eyes.texture = _try_load(base + "/facial_features/eyes.png")
		_eyebrows.texture = null
		_nose.texture = null
		_mouth.texture = null
	else:
		_set_tinted_sprite(_legs_skin, _try_load(base + "/body_parts/legs_skin.png"), Color.html("#E5B887"))
		_set_tinted_sprite(_arms_skin, _try_load(base + "/body_parts/arms_skin.png"), Color.html("#E5B887"))
		_set_tinted_sprite(_neck, _try_load(base + "/body_parts/neck.png"), Color.html("#E5B887"))
		_set_tinted_sprite(_face, _try_load(base + "/faces/face_oval.png"), Color.html("#E5B887"))
		_eyes.texture = _try_load(base + "/facial_features/eyes_normal.png")
		_mouth.texture = _try_load(base + "/facial_features/mouth_smile.png")
		_nose.texture = _try_load(base + "/facial_features/nose_button.png")
		_set_tinted_sprite(_eyebrows, _try_load(base + "/facial_features/eyebrows_natural.png"), Color.html("#3A2B22"))
		_set_tinted_sprite(_collar, _try_load(base + "/kits/collar_crew.png"), Color.html("#EEF1EF"))
		_set_tinted_sprite(_sleeves, _try_load(base + "/kits/sleeves_short.png"), Color.html("#34B36E"))


static func _try_load(path: String) -> Texture2D:
	return ResourceLoader.load(path) as Texture2D if ResourceLoader.exists(path) else null


func set_match_motion(velocity: Vector2, kicking: bool, celebrating: bool, gk_diving: bool, gk_holding: bool = false) -> void:
	if not _in_match_motion:
		_in_match_motion = true
		set_process(true)
	_match_vel = velocity
	_match_kicking = kicking
	_match_celebrating = celebrating
	_match_gk_diving = gk_diving
	_match_gk_holding = gk_holding


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _initialized:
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
		elif _match_gk_holding:
			var step_bob: float = -absf(sin(t * 6.0)) * (1.2 if speed > 10.0 else 0.4)
			_rig_root.position = Vector2(0.0, step_bob)
			_rig_root.rotation = 0.0
			_torso_pivot.position = Vector2(0.0, step_bob * 0.3)
			_head_pivot.position = Vector2.ZERO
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
	if _baked_sprite != null:
		_rig_root.position = Vector2.ZERO if idle_bob == 0.0 else Vector2(0.0, idle_bob)
	else:
		_torso_pivot.position = Vector2.ZERO if idle_bob == 0.0 else Vector2(0.0, idle_bob)
		_head_pivot.position = Vector2.ZERO if idle_bob == 0.0 else Vector2(0.0, idle_bob)


func apply_character(character: CharacterData) -> void:
	_anim_phase_offset = float(absi(character.seed_val % 1000)) * 0.01
	apply_appearance(character.appearance)


func apply_appearance(config: AppearanceConfig) -> void:
	current_appearance = config
	if not _initialized:
		_pending_appearance = config
		return
	if not Engine.is_editor_hint() and _baked_sprite != null:
		_apply_baked(config)
		return
	if scale_mode == CharacterEnums.CharacterScaleMode.PITCH24:
		_apply_pitch24(config)
	else:
		_apply_card48(config)


func _apply_baked(config: AppearanceConfig) -> void:
	var is_pitch: bool = scale_mode == CharacterEnums.CharacterScaleMode.PITCH24
	_baked_sprite.offset = Vector2(0.0, -10.0) if is_pitch else Vector2(0.0, -22.0)
	if is_pitch:
		_rig_root.scale = Vector2.ONE
	else:
		_rig_root.scale = Vector2(config.shoulder_scale, config.height_scale)

	var cache_key: String = _make_bake_key(config, is_pitch)
	var tex: ImageTexture = _baked_cache.get(cache_key) as ImageTexture
	if tex == null:
		tex = _bake_character_texture(config, is_pitch)
		if _baked_cache.size() >= _BAKED_CACHE_MAX:
			_baked_cache.clear()
		_baked_cache[cache_key] = tex
	_baked_sprite.texture = tex


static func _make_bake_key(c: AppearanceConfig, is_pitch: bool) -> String:
	if is_pitch:
		return "P|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
			c.skin_tone_hex, c.hair_color_hex, c.jersey_primary_hex, c.jersey_secondary_hex,
			c.shorts_color_hex, c.socks_color_hex, c.boots_color_hex, c.accessory_color_hex,
			c.jersey_pattern_id, c.hair_id, c.facial_hair_id + ":" + c.accessory_id
		]
	return "C|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		c.skin_tone_hex, c.hair_color_hex, c.jersey_primary_hex, c.jersey_secondary_hex,
		c.shorts_color_hex, c.socks_color_hex, c.boots_color_hex, c.accessory_color_hex,
		c.boots_id, c.socks_id, c.shorts_id, c.jersey_pattern_id, c.collar_id, c.sleeves_id,
		c.hair_id, c.face_id, c.eyes_id, c.eyebrows_id, c.nose_id + ":" + c.mouth_id,
		c.facial_hair_id + ":" + c.accessory_id
	]


static func _bake_character_texture(config: AppearanceConfig, is_pitch: bool) -> ImageTexture:
	var w: int = 24 if is_pitch else 48
	var h: int = w
	var buf := PackedByteArray()
	buf.resize(w * h * 4)

	var lib := CharacterComponentLibrary
	var skin_color: Color = Color.html(config.skin_tone_hex)
	var hair_color: Color = Color.html(config.hair_color_hex)
	var jersey_primary: Color = Color.html(config.jersey_primary_hex)
	var jersey_secondary: Color = Color.html(config.jersey_secondary_hex)
	var shorts_color: Color = Color.html(config.shorts_color_hex)
	var socks_color: Color = Color.html(config.socks_color_hex)
	var boots_color: Color = Color.html(config.boots_color_hex)
	var acc_color: Color = Color.html(config.accessory_color_hex)
	var natural_facial_color: Color = Color.html("#3A2B22") if hair_color.s > 0.55 else hair_color.darkened(0.10)

	var hair_entry: Dictionary = lib.find_by_id(lib.get_component_list("hairstyles"), config.hair_id)
	var acc_entry: Dictionary = lib.find_by_id(lib.get_component_list("accessories"), config.accessory_id)
	var acc_untinted: bool = CharacterComponentLibrary.entry_has_tag(acc_entry, "untinted")

	if is_pitch:
		_blit_raw(buf, "res://assets/characters/pixel24/body_parts/shadow.png", Color.WHITE, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel24/body_parts/boots.png", boots_color, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel24/body_parts/socks.png", socks_color, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel24/kits/shorts.png", shorts_color, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel24/kits/jersey_base.png", jersey_primary, w, h)
		_blit_raw(buf, _entry_path(lib, "jerseyPatterns", config.jersey_pattern_id, "pitchTexture"), jersey_secondary, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel24/faces/head.png", skin_color, w, h)
		_blit_raw(buf, "res://assets/characters/pixel24/facial_features/eyes.png", Color.WHITE, w, h)
		_blit_tinted(buf, str(hair_entry.get("pitchTexture", "")), hair_color, w, h)
		_blit_tinted(buf, _entry_path(lib, "facialHair", config.facial_hair_id, "pitchTexture"), natural_facial_color, w, h)
		var acc_p: String = str(acc_entry.get("pitchTexture", ""))
		if acc_untinted:
			_blit_raw(buf, acc_p, Color.WHITE, w, h)
		else:
			_blit_tinted(buf, acc_p, acc_color, w, h)
	else:
		_blit_raw(buf, "res://assets/characters/pixel48/body_parts/shadow.png", Color.WHITE, w, h)
		_blit_tinted(buf, _entry_path(lib, "boots", config.boots_id, "texture"), boots_color, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel48/body_parts/legs_skin.png", skin_color, w, h)
		_blit_tinted(buf, _entry_path(lib, "socks", config.socks_id, "texture"), socks_color, w, h)
		_blit_tinted(buf, _entry_path(lib, "shorts", config.shorts_id, "texture"), shorts_color, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel48/kits/jersey_base.png", jersey_primary, w, h)
		_blit_raw(buf, _entry_path(lib, "jerseyPatterns", config.jersey_pattern_id, "texture"), jersey_secondary, w, h)
		_blit_tinted(buf, _entry_path(lib, "collars", config.collar_id, "texture"), jersey_secondary, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel48/body_parts/arms_skin.png", skin_color, w, h)
		_blit_tinted(buf, _entry_path(lib, "sleeves", config.sleeves_id, "texture"), jersey_primary, w, h)
		_blit_tinted(buf, str(hair_entry.get("backTexture", "")), hair_color, w, h)
		_blit_tinted(buf, "res://assets/characters/pixel48/body_parts/neck.png", skin_color, w, h)
		_blit_tinted(buf, _entry_path(lib, "faces", config.face_id, "texture"), skin_color, w, h)
		_blit_raw(buf, _entry_path(lib, "eyes", config.eyes_id, "texture"), Color.WHITE, w, h)
		_blit_tinted(buf, _entry_path(lib, "eyebrows", config.eyebrows_id, "texture"), natural_facial_color, w, h)
		_blit_raw(buf, _entry_path(lib, "noses", config.nose_id, "texture"), Color.WHITE, w, h)
		_blit_raw(buf, _entry_path(lib, "mouths", config.mouth_id, "texture"), Color.WHITE, w, h)
		_blit_tinted(buf, str(hair_entry.get("texture", "")), hair_color, w, h)
		_blit_tinted(buf, _entry_path(lib, "facialHair", config.facial_hair_id, "texture"), natural_facial_color, w, h)
		var acc_p: String = str(acc_entry.get("texture", ""))
		if acc_untinted:
			_blit_raw(buf, acc_p, Color.WHITE, w, h)
		else:
			_blit_tinted(buf, acc_p, acc_color, w, h)

	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, buf)
	return ImageTexture.create_from_image(img)


static func _entry_path(lib: Node, category: String, id: String, key: String) -> String:
	var list: Array = lib.get_component_list(category)
	var entry: Dictionary = lib.find_by_id(list, id)
	if entry.is_empty():
		return ""
	var p: Variant = entry.get(key, "")
	return "" if p == null else str(p)


static func _get_palette_spans(path: String, expected_w: int, expected_h: int) -> PackedInt32Array:
	if _palette_span_cache.has(path):
		return _palette_span_cache[path] as PackedInt32Array
	var spans := PackedInt32Array()
	if not path.is_empty():
		var tex: Texture2D = CharacterComponentLibrary.get_texture(path)
		if tex != null:
			var img: Image = tex.get_image()
			if img != null:
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				if img.get_width() == expected_w and img.get_height() == expected_h:
					var data: PackedByteArray = img.get_data()
					var n: int = data.size()
					var i: int = 0
					while i < n:
						if data[i + 3] >= 128:
							var luma: float = (float(data[i]) * 0.299 + float(data[i + 1]) * 0.587 + float(data[i + 2]) * 0.114) / 255.0
							var band: int = 0 if luma < 0.25 else (1 if luma < 0.70 else (2 if luma < 0.92 else 3))
							spans.append(i)
							spans.append(band)
						i += 4
	_palette_span_cache[path] = spans
	return spans


static func _get_raw_spans(path: String, expected_w: int, expected_h: int) -> PackedInt32Array:
	if _raw_span_cache.has(path):
		return _raw_span_cache[path] as PackedInt32Array
	var spans := PackedInt32Array()
	if not path.is_empty():
		var tex: Texture2D = CharacterComponentLibrary.get_texture(path)
		if tex != null:
			var img: Image = tex.get_image()
			if img != null:
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				if img.get_width() == expected_w and img.get_height() == expected_h:
					var data: PackedByteArray = img.get_data()
					var n: int = data.size()
					var i: int = 0
					while i < n:
						var a: int = data[i + 3]
						if a > 0:
							spans.append(i)
							spans.append(data[i])
							spans.append(data[i + 1])
							spans.append(data[i + 2])
							spans.append(a)
						i += 4
	_raw_span_cache[path] = spans
	return spans


static func _blit_tinted(buf: PackedByteArray, path: String, tint: Color, w: int, h: int) -> void:
	if path.is_empty():
		return
	var spans: PackedInt32Array = _get_palette_spans(path, w, h)
	var n: int = spans.size()
	if n == 0:
		return
	# Exact 16-bit 4-band palette matching pixel_palette.gdshader
	var r0: int = 24; var g0: int = 26; var b0: int = 46
	var r1: int = clampi(int(roundf((tint.r * 0.62 * 0.82 + 0.08 * 0.18) * 255.0)), 0, 255)
	var g1: int = clampi(int(roundf((tint.g * 0.62 * 0.82 + 0.09 * 0.18) * 255.0)), 0, 255)
	var b1: int = clampi(int(roundf((tint.b * 0.62 * 0.82 + 0.24 * 0.18) * 255.0)), 0, 255)
	var r2: int = clampi(int(roundf(tint.r * 255.0)), 0, 255)
	var g2: int = clampi(int(roundf(tint.g * 255.0)), 0, 255)
	var b2: int = clampi(int(roundf(tint.b * 255.0)), 0, 255)
	var r3: int = clampi(int(roundf((tint.r * 0.66 + 1.0 * 0.34) * 255.0)), 0, 255)
	var g3: int = clampi(int(roundf((tint.g * 0.66 + 0.98 * 0.34) * 255.0)), 0, 255)
	var b3: int = clampi(int(roundf((tint.b * 0.66 + 0.86 * 0.34) * 255.0)), 0, 255)

	var i: int = 0
	while i < n:
		var off: int = spans[i]
		var band: int = spans[i + 1]
		if band == 0:
			buf[off] = r0; buf[off + 1] = g0; buf[off + 2] = b0; buf[off + 3] = 255
		elif band == 1:
			buf[off] = r1; buf[off + 1] = g1; buf[off + 2] = b1; buf[off + 3] = 255
		elif band == 2:
			buf[off] = r2; buf[off + 1] = g2; buf[off + 2] = b2; buf[off + 3] = 255
		else:
			buf[off] = r3; buf[off + 1] = g3; buf[off + 2] = b3; buf[off + 3] = 255
		i += 2


static func _blit_raw(buf: PackedByteArray, path: String, mod: Color, w: int, h: int) -> void:
	if path.is_empty():
		return
	var spans: PackedInt32Array = _get_raw_spans(path, w, h)
	var n: int = spans.size()
	if n == 0:
		return
	var mod_white: bool = mod == Color.WHITE
	var i: int = 0
	while i < n:
		var off: int = spans[i]
		var sr: int = spans[i + 1]
		var sg: int = spans[i + 2]
		var sb: int = spans[i + 3]
		var sa: int = spans[i + 4]
		if not mod_white:
			sr = int(sr * mod.r)
			sg = int(sg * mod.g)
			sb = int(sb * mod.b)
			sa = int(sa * mod.a)
		if sa >= 255 or buf[off + 3] == 0:
			buf[off] = sr; buf[off + 1] = sg; buf[off + 2] = sb; buf[off + 3] = sa
		elif sa > 0:
			var inv: int = 255 - sa
			buf[off] = (sr * sa + buf[off] * inv) >> 8
			buf[off + 1] = (sg * sa + buf[off + 1] * inv) >> 8
			buf[off + 2] = (sb * sa + buf[off + 2] * inv) >> 8
			buf[off + 3] = mini(255, sa + ((buf[off + 3] * inv) >> 8))
		i += 5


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
		if s != null:
			(s as Sprite2D).offset = offset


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
