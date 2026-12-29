class_name CharacterGenerator
extends RefCounted

## Deterministic procedural footballer generator with rarity gating and visual compatibility rules.
## Same player_id (or seed) always reproduces the exact same character across sessions and platforms.


func _init() -> void:
	CharacterComponentLibrary.ensure_loaded()


func generate_by_id(player_id: String, forced_position: int = -1, forced_rarity: int = -1) -> CharacterData:
	var s: int = DeterministicRandom.hash_id_to_seed(player_id)
	return generate_from_seed(player_id, s, forced_position, forced_rarity)


func generate_for_league(league_id: String, slot_id: String, forced_position: int = -1, forced_rarity: int = -1) -> CharacterData:
	return generate_by_id("%s-%s" % [league_id, slot_id], forced_position, forced_rarity)


func generate_from_seed(player_id: String, seed_val: int, forced_position: int = -1, forced_rarity: int = -1) -> CharacterData:
	var rng := DeterministicRandom.new(seed_val)
	var data: Dictionary = CharacterComponentLibrary.data

	var rarity: int = forced_rarity if forced_rarity >= 0 else _roll_rarity(rng)
	var position: int = forced_position if forced_position >= 0 else _roll_position(rng)

	var first_name: String = ""
	var last_name: String = ""
	var nation: String = ""
	var nation_code: String = ""

	var nations: Array = CharacterComponentLibrary.get_nations()
	if not nations.is_empty():
		var bank: Dictionary = CharacterComponentLibrary.pick_weighted_nation(rng, rarity)
		nation = str(bank.get("name", "Brazil"))
		nation_code = str(bank.get("code", "BRA"))
		first_name = str(rng.pick(bank.get("firstNames", ["Alex"]) as Array))
		last_name = str(rng.pick(bank.get("lastNames", ["Silva"]) as Array))
	else:
		first_name = str(rng.pick(data.get("fictionalFirstNames", ["Alex"]) as Array))
		last_name = str(rng.pick(data.get("fictionalLastNames", ["Silva"]) as Array))
		nation = str(rng.pick(data.get("fictionalNations", ["Brazil"]) as Array))
		nation_code = nation.substr(0, mini(3, nation.length())).to_upper()

	var age: int = rng.next_int(17, 35)
	var appearance: AppearanceConfig = _generate_appearance(rng, position, rarity)

	var character := CharacterData.new()
	character.player_id = player_id
	character.seed_val = seed_val
	character.display_name = "%s %s" % [first_name, last_name]
	character.nationality = nation
	character.nationality_code = nation_code
	character.position = position
	character.rarity = rarity
	character.age = age
	character.appearance = appearance

	_populate_preview_stats(rng, character)
	_assign_permanent_play_style(rng, character)
	return character


static func _assign_permanent_play_style(rng: DeterministicRandom, c: CharacterData) -> void:
	var options: Array[PlayerRoleCatalog.RoleStyleInfo] = PlayerRoleCatalog.get_for_position(c.position)
	var smart: int = PlayerRoleCatalog.pick_smart_default(c, c.position)
	if rng.chance(0.38):
		c.role_style = smart
		return
	var chosen: PlayerRoleCatalog.RoleStyleInfo = options[rng.next_int(0, options.size())]
	c.role_style = chosen.style


func _generate_appearance(rng: DeterministicRandom, position: int, rarity: int) -> AppearanceConfig:
	var data: Dictionary = CharacterComponentLibrary.data
	var lib := CharacterComponentLibrary

	var skin_tones: Array = data.get("skinTones", ["#E5AC80"]) as Array
	var skin_tone: String = str(rng.pick(skin_tones))

	var face: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("faces"), rarity)) as Dictionary
	var eyes: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("eyes"), rarity)) as Dictionary
	var eyebrows: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("eyebrows"), rarity)) as Dictionary
	var nose: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("noses"), rarity)) as Dictionary
	var mouth: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("mouths"), rarity)) as Dictionary

	var hair: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("hairstyles"), rarity)) as Dictionary
	var hair_colors: Array = data.get("hairColors", ["#3B2A20"]) as Array
	var common_count: int = int(data.get("commonHairColorCount", 7))
	var max_hair_idx: int = hair_colors.size() if rarity >= CharacterEnums.PlayerRarity.EPIC else mini(common_count, hair_colors.size())
	var hair_color: String = str(hair_colors[rng.next_int(0, maxi(1, max_hair_idx))])

	var facial_candidates: Array = lib.filter_by_rarity(lib.get_component_list("facialHair"), rarity)
	var facial_hair: Dictionary = _pick_compatible_facial_hair(rng, hair, rarity, facial_candidates)

	var build: int = _pick_build_for_position(rng, position)
	var scales: Vector2 = _get_build_scales(rng, build)

	var palettes: Array = (data.get("gkKitPalettes", []) if position == CharacterEnums.PlayerPosition.GK else data.get("kitPalettes", [])) as Array
	var palette: Dictionary = rng.pick(palettes) as Dictionary if not palettes.is_empty() else {"name": "Classic", "primary": "#2563EB", "secondary": "#FFFFFF", "shorts": "#0F172A", "socks": "#2563EB"}

	var pattern: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("jerseyPatterns"), rarity)) as Dictionary
	var collar: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("collars"), rarity)) as Dictionary
	var sleeves_all: Array = lib.get_component_list("sleeves")
	var sleeves: Dictionary = lib.find_by_id(sleeves_all, "long") if (position == CharacterEnums.PlayerPosition.GK and rng.chance(0.65)) else rng.pick(lib.filter_by_rarity(sleeves_all, rarity)) as Dictionary
	var shorts: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("shorts"), rarity)) as Dictionary
	var socks: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("socks"), rarity)) as Dictionary
	var boots: Dictionary = rng.pick(lib.filter_by_rarity(lib.get_component_list("boots"), rarity)) as Dictionary
	var boot_color: String = str(rng.pick(data.get("bootColors", ["#1E293B"]) as Array))

	var all_acc: Array = lib.get_component_list("accessories")
	var accessory: Dictionary = _pick_compatible_accessory(rng, hair, position, rarity, all_acc)
	var acc_id: String = str(accessory.get("id", "none"))
	var accessory_color: String = "#FACC15"
	if acc_id == "gk_gloves":
		accessory_color = str(palette.get("secondary", "#FFFFFF"))
	elif acc_id != "captain_armband":
		accessory_color = str(rng.pick(data.get("accessoryColors", ["#FFFFFF"]) as Array))

	var cfg := AppearanceConfig.new()
	cfg.skin_tone_hex = skin_tone
	cfg.face_id = str(face.get("id", "oval"))
	cfg.eyes_id = str(eyes.get("id", "cheerful"))
	cfg.eyebrows_id = str(eyebrows.get("id", "natural"))
	cfg.nose_id = str(nose.get("id", "classic"))
	cfg.mouth_id = str(mouth.get("id", "smile"))
	cfg.hair_id = str(hair.get("id", "short_crop"))
	cfg.hair_color_hex = hair_color
	cfg.facial_hair_id = str(facial_hair.get("id", "none"))
	cfg.build = build
	cfg.height_scale = scales.x
	cfg.shoulder_scale = scales.y
	cfg.kit_name = str(palette.get("name", "Classic"))
	cfg.jersey_pattern_id = str(pattern.get("id", "stripes"))
	cfg.jersey_primary_hex = str(palette.get("primary", "#2563EB"))
	cfg.jersey_secondary_hex = str(palette.get("secondary", "#FFFFFF"))
	cfg.collar_id = str(collar.get("id", "crew"))
	cfg.sleeves_id = str(sleeves.get("id", "short"))
	cfg.shorts_id = str(shorts.get("id", "classic"))
	cfg.shorts_color_hex = str(palette.get("shorts", "#0F172A"))
	cfg.socks_id = str(socks.get("id", "high"))
	cfg.socks_color_hex = str(palette.get("socks", "#2563EB"))
	cfg.boots_id = str(boots.get("id", "classic"))
	cfg.boots_color_hex = boot_color
	cfg.accessory_id = acc_id
	cfg.accessory_color_hex = accessory_color
	return cfg


func _pick_compatible_facial_hair(rng: DeterministicRandom, hair: Dictionary, rarity: int, candidates: Array) -> Dictionary:
	var beard_chance: float = 0.65 if CharacterComponentLibrary.entry_has_tag(hair, "no_hair") else 0.48
	if not rng.chance(beard_chance):
		return CharacterComponentLibrary.find_by_id(candidates, "none")
	var filtered: Array = []
	var hair_id: String = str(hair.get("id", ""))
	for i in range(candidates.size()):
		var c: Dictionary = candidates[i] as Dictionary
		var cid: String = str(c.get("id", ""))
		if cid == "none":
			continue
		if hair_id == "spiky" and rarity == CharacterEnums.PlayerRarity.COMMON and cid == "full_beard":
			continue
		filtered.append(c)
	return (rng.pick(filtered) as Dictionary) if not filtered.is_empty() else CharacterComponentLibrary.find_by_id(candidates, "none")


func _pick_compatible_accessory(rng: DeterministicRandom, hair: Dictionary, position: int, rarity: int, all_acc: Array) -> Dictionary:
	if position == CharacterEnums.PlayerPosition.GK:
		return CharacterComponentLibrary.find_by_id(all_acc, "gk_gloves")
	var acc_chance: float = 0.30
	match rarity:
		CharacterEnums.PlayerRarity.COMMON: acc_chance = 0.28
		CharacterEnums.PlayerRarity.RARE: acc_chance = 0.45
		CharacterEnums.PlayerRarity.EPIC: acc_chance = 0.65
		CharacterEnums.PlayerRarity.LEGENDARY: acc_chance = 0.80
	if not rng.chance(acc_chance):
		return CharacterComponentLibrary.find_by_id(all_acc, "none")
	var blocks_hb: bool = CharacterComponentLibrary.entry_has_tag(hair, "blocks_headband")
	var valid: Array = []
	for i in range(all_acc.size()):
		var a: Dictionary = all_acc[i] as Dictionary
		if str(a.get("id", "")) == "none":
			continue
		if CharacterEnums.parse_rarity(str(a.get("minRarity", "Common"))) > rarity:
			continue
		if CharacterComponentLibrary.entry_has_tag(a, "gk_only"):
			continue
		if CharacterComponentLibrary.entry_has_tag(a, "requires_headband_space") and blocks_hb:
			continue
		valid.append(a)
	return (rng.pick(valid) as Dictionary) if not valid.is_empty() else CharacterComponentLibrary.find_by_id(all_acc, "none")


static func _pick_build_for_position(rng: DeterministicRandom, position: int) -> int:
	var roll: float = rng.next_float()
	var B := CharacterEnums.BodyBuild
	match position:
		CharacterEnums.PlayerPosition.GK:
			return B.TALL if roll < 0.55 else (B.ATHLETIC if roll < 0.85 else B.STOCKY)
		CharacterEnums.PlayerPosition.DEF:
			return B.STOCKY if roll < 0.40 else (B.TALL if roll < 0.75 else B.ATHLETIC)
		CharacterEnums.PlayerPosition.MID:
			return B.ATHLETIC if roll < 0.55 else (B.LEAN if roll < 0.85 else B.STOCKY)
		CharacterEnums.PlayerPosition.ATT:
			return B.LEAN if roll < 0.50 else (B.ATHLETIC if roll < 0.85 else B.TALL)
		_:
			return B.ATHLETIC


static func _get_build_scales(rng: DeterministicRandom, build: int) -> Vector2:
	match build:
		CharacterEnums.BodyBuild.LEAN:
			return Vector2(rng.next_range(0.95, 1.03), rng.next_range(0.91, 0.96))
		CharacterEnums.BodyBuild.ATHLETIC:
			return Vector2(rng.next_range(0.97, 1.03), rng.next_range(0.98, 1.04))
		CharacterEnums.BodyBuild.STOCKY:
			return Vector2(rng.next_range(0.92, 0.98), rng.next_range(1.05, 1.11))
		CharacterEnums.BodyBuild.TALL:
			return Vector2(rng.next_range(1.04, 1.09), rng.next_range(0.97, 1.03))
		_:
			return Vector2(1.0, 1.0)


static func _roll_rarity(rng: DeterministicRandom) -> int:
	var roll: float = rng.next_float()
	if roll < 0.50: return CharacterEnums.PlayerRarity.COMMON
	if roll < 0.78: return CharacterEnums.PlayerRarity.RARE
	if roll < 0.93: return CharacterEnums.PlayerRarity.EPIC
	return CharacterEnums.PlayerRarity.LEGENDARY


static func _roll_position(rng: DeterministicRandom) -> int:
	var roll: int = rng.next_int(0, 10)
	if roll < 2: return CharacterEnums.PlayerPosition.GK
	if roll < 5: return CharacterEnums.PlayerPosition.DEF
	if roll < 8: return CharacterEnums.PlayerPosition.MID
	return CharacterEnums.PlayerPosition.ATT


static func _populate_preview_stats(rng: DeterministicRandom, c: CharacterData) -> void:
	var base_stat: int = 60
	match c.rarity:
		CharacterEnums.PlayerRarity.COMMON: base_stat = 60
		CharacterEnums.PlayerRarity.RARE: base_stat = 70
		CharacterEnums.PlayerRarity.EPIC: base_stat = 80
		CharacterEnums.PlayerRarity.LEGENDARY: base_stat = 88
	var age_offset: int = -2 if c.age <= 21 else (2 if c.age >= 29 else 0)
	var P := CharacterEnums.PlayerPosition
	if c.position == P.GK:
		c.pace = clampi(base_stat + age_offset + 3 + rng.next_int(-6, 8), 40, 99)
		c.shooting = clampi(base_stat + age_offset + 2 + rng.next_int(-6, 8), 40, 99)
		c.passing = clampi(base_stat + age_offset - 2 + rng.next_int(-6, 8), 40, 99)
		c.dribbling = clampi(base_stat + age_offset + 4 + rng.next_int(-6, 8), 40, 99)
		c.defending = clampi(base_stat + age_offset - 14 + rng.next_int(-6, 8), 40, 99)
		c.physical = clampi(base_stat + age_offset + 3 + rng.next_int(-6, 8), 40, 99)
	else:
		c.pace = clampi(base_stat + age_offset + (6 if c.position == P.ATT else 0) + rng.next_int(-6, 8), 40, 99)
		c.shooting = clampi(base_stat + age_offset + (8 if c.position == P.ATT else (-14 if c.position == P.DEF else 0)) + rng.next_int(-6, 8), 40, 99)
		c.passing = clampi(base_stat + age_offset + (8 if c.position == P.MID else 0) + rng.next_int(-6, 8), 40, 99)
		c.dribbling = clampi(base_stat + age_offset + (5 if (c.position == P.ATT or c.position == P.MID) else -6) + rng.next_int(-6, 8), 40, 99)
		c.defending = clampi(base_stat + age_offset + (8 if c.position == P.DEF else (-18 if c.position == P.ATT else -4)) + rng.next_int(-6, 8), 40, 99)
		c.physical = clampi(base_stat + age_offset + (6 if c.position == P.DEF else 0) + rng.next_int(-6, 8), 40, 99)
	c.recalculate_overall()
