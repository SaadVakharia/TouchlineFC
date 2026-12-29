extends Node

## Autoload singleton: Data-driven catalog and texture cache for all reusable
## character components and nation name banks.

const DEFAULT_LIBRARY_PATH: String = "res://data/character_components/component_library.json"
const DEFAULT_NAMES_PATH: String = "res://data/character_components/names.json"

var data: Dictionary = {}
var names_data: Dictionary = {}
var _texture_cache: Dictionary = {}
var _loaded: bool = false


func _ready() -> void:
	ensure_loaded()


func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	data = _load_json_dict(DEFAULT_LIBRARY_PATH)
	names_data = _load_json_dict(DEFAULT_NAMES_PATH)


func _load_json_dict(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("[CharacterComponentLibrary] Failed to open %s: %d" % [path, FileAccess.get_open_error()])
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("[CharacterComponentLibrary] Invalid JSON in %s" % path)
	return {}


func get_texture(resource_path: String) -> Texture2D:
	if resource_path.is_empty():
		return null
	if _texture_cache.has(resource_path):
		return _texture_cache[resource_path] as Texture2D
	var tex: Texture2D = ResourceLoader.load(resource_path) as Texture2D
	if tex == null:
		push_warning("[CharacterComponentLibrary] Missing texture: %s" % resource_path)
	_texture_cache[resource_path] = tex
	return tex


func get_flag_texture(nation_code: String) -> Texture2D:
	if nation_code.strip_edges().is_empty():
		return null
	return get_texture("res://assets/flags/%s.png" % nation_code.strip_edges().to_upper())


func get_component_list(category_key: String) -> Array:
	ensure_loaded()
	var comps: Dictionary = data.get("components", {}) as Dictionary
	var arr: Variant = comps.get(category_key, [])
	return arr as Array if arr is Array else []


func find_by_id(list: Array, id: String) -> Dictionary:
	for i in range(list.size()):
		var entry: Dictionary = list[i] as Dictionary
		if str(entry.get("id", "")) == id:
			return entry
	return (list[0] as Dictionary) if not list.is_empty() else {}


func filter_by_rarity(list: Array, rarity: int) -> Array:
	var filtered: Array = []
	for i in range(list.size()):
		var entry: Dictionary = list[i] as Dictionary
		var min_r: int = CharacterEnums.parse_rarity(str(entry.get("minRarity", "Common")))
		if min_r <= rarity:
			filtered.append(entry)
	return filtered if not filtered.is_empty() else list.duplicate()


static func entry_has_tag(entry: Dictionary, tag: String) -> bool:
	var tags: Variant = entry.get("tags", [])
	if tags is Array:
		return (tags as Array).has(tag)
	return false


func get_nations() -> Array:
	ensure_loaded()
	var arr: Variant = names_data.get("nations", [])
	return arr as Array if arr is Array else []


func pick_weighted_nation(rng: DeterministicRandom, rarity: int) -> Dictionary:
	var nations: Array = get_nations()
	if nations.is_empty():
		return {}
	var rarity_key: String = CharacterEnums.rarity_to_str(rarity)
	var total_weight: float = 0.0
	var weights: PackedFloat32Array = PackedFloat32Array()
	weights.resize(nations.size())
	for i in range(nations.size()):
		var n: Dictionary = nations[i] as Dictionary
		var w: float = _get_nation_weight(int(n.get("talentTier", 3)), rarity_key)
		weights[i] = w
		total_weight += w
	var roll: float = rng.next_float() * total_weight
	var acc: float = 0.0
	for i in range(nations.size()):
		acc += weights[i]
		if roll <= acc:
			return nations[i] as Dictionary
	return nations[nations.size() - 1] as Dictionary


func _get_nation_weight(tier: int, rarity_key: String) -> float:
	var tier_map: Dictionary = names_data.get("tierRarityMultipliers", {}) as Dictionary
	var tier_key: String = str(tier)
	if tier_map.has(tier_key):
		var rarity_map: Dictionary = tier_map[tier_key] as Dictionary
		if rarity_map.has(rarity_key):
			return float(rarity_map[rarity_key])
	return 1.0
