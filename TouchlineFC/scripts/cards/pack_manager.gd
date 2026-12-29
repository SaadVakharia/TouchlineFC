class_name PackManager
extends RefCounted

## Manages pack definitions, rarity odds, deterministic roster indexing (FC-0001..FC-0400),
## and pack opening results.

const TOTAL_COLLECTIBLE_ROSTER: int = 400

static var _roster_cache: Dictionary = {}

var league_id: String = "L1"
var _generator: CharacterGenerator
var _ids_by_rarity: Dictionary = {}
var _rng := RandomNumberGenerator.new()


static func get_packs() -> Array[Dictionary]:
	return [
		{
			"id": "bronze",
			"name": "Bronze pack",
			"subtitle": "3 cards · Standard scout odds",
			"cost_coins": 100,
			"card_count": 3,
			"guaranteed_min_rarity": -1,
			"accent_hex": "#CD7F32",
			"common_weight": 0.72,
			"rare_weight": 0.23,
			"epic_weight": 0.045,
			"legendary_weight": 0.005,
		},
		{
			"id": "silver",
			"name": "Silver pack",
			"subtitle": "3 cards · 1 guaranteed Rare+",
			"cost_coins": 250,
			"card_count": 3,
			"guaranteed_min_rarity": CharacterEnums.PlayerRarity.RARE,
			"accent_hex": "#94A3B8",
			"common_weight": 0.40,
			"rare_weight": 0.42,
			"epic_weight": 0.15,
			"legendary_weight": 0.03,
		},
		{
			"id": "gold",
			"name": "Gold pack",
			"subtitle": "3 cards · 1 guaranteed Epic+",
			"cost_coins": 500,
			"card_count": 3,
			"guaranteed_min_rarity": CharacterEnums.PlayerRarity.EPIC,
			"accent_hex": "#F59E0B",
			"common_weight": 0.15,
			"rare_weight": 0.40,
			"epic_weight": 0.33,
			"legendary_weight": 0.12,
		},
	]


func _init(p_league_id: String = "L1") -> void:
	_rng.randomize()
	_generator = CharacterGenerator.new()
	var trimmed: String = p_league_id.strip_edges()
	league_id = "L1" if trimmed.is_empty() else trimmed
	if not _roster_cache.has(league_id):
		_roster_cache[league_id] = _build_roster_index(league_id, _generator)
	_ids_by_rarity = _roster_cache[league_id] as Dictionary


static func _build_roster_index(p_league_id: String, generator: CharacterGenerator) -> Dictionary:
	var map: Dictionary = {
		CharacterEnums.PlayerRarity.COMMON: [],
		CharacterEnums.PlayerRarity.RARE: [],
		CharacterEnums.PlayerRarity.EPIC: [],
		CharacterEnums.PlayerRarity.LEGENDARY: [],
	}
	for i in range(1, TOTAL_COLLECTIBLE_ROSTER + 1):
		var id: String = ("FC-%04d" % i) if p_league_id == "L1" else ("%s-FC-%04d" % [p_league_id, i])
		var c: CharacterData = generator.generate_by_id(id)
		(map[c.rarity] as Array).append(id)
	return map


func try_open_pack(pack: Dictionary) -> Dictionary:
	var cost: int = int(pack.get("cost_coins", 100))
	if CollectionManager.coins < cost:
		return {"ok": false, "results": [], "error": "Not enough coins. Need %d coins" % cost}

	var results: Array[Dictionary] = []
	CollectionManager.begin_batch()
	CollectionManager.spend_coins(cost)
	var card_count: int = int(pack.get("card_count", 3))
	var min_r: int = int(pack.get("guaranteed_min_rarity", -1))
	for i in range(card_count):
		var rolled: int = _roll_rarity(pack)
		if i == card_count - 1 and min_r >= 0 and rolled < min_r:
			rolled = min_r
		var player_id: String = _pick_random_id_for_rarity(rolled)
		var character: CharacterData = _generator.generate_by_id(player_id)
		var pull: Dictionary = CollectionManager.register_pull(character)
		var rec: Dictionary = CollectionManager.get_record(player_id)
		if not rec.is_empty():
			character.apply_level_boost(int(rec.get("Level", 1)))
		results.append({
			"player": character,
			"is_duplicate": bool(pull.get("is_duplicate", false)),
			"tokens_awarded": int(pull.get("tokens_awarded", 0)),
		})
	CollectionManager.end_batch()
	return {"ok": true, "results": results, "error": ""}


func _roll_rarity(pack: Dictionary) -> int:
	var roll: float = _rng.randf()
	var cw: float = float(pack.get("common_weight", 0.5))
	if roll < cw:
		return CharacterEnums.PlayerRarity.COMMON
	roll -= cw
	var rw: float = float(pack.get("rare_weight", 0.3))
	if roll < rw:
		return CharacterEnums.PlayerRarity.RARE
	roll -= rw
	var ew: float = float(pack.get("epic_weight", 0.15))
	if roll < ew:
		return CharacterEnums.PlayerRarity.EPIC
	return CharacterEnums.PlayerRarity.LEGENDARY


func _pick_random_id_for_rarity(rarity: int) -> String:
	var bucket: Array = _ids_by_rarity.get(rarity, []) as Array
	if bucket.is_empty():
		return "FC-%04d" % _rng.randi_range(1, TOTAL_COLLECTIBLE_ROSTER)
	return str(bucket[_rng.randi_range(0, bucket.size() - 1)])
