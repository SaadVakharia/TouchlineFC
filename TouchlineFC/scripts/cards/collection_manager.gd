extends Node

## Autoload singleton: Manages owned footballers, currency (Coins & Tokens), duplicate conversion,
## OSM-style player training/upgrades, and cross-platform local save (user://fiveaside_save.json).

const SAVE_PATH: String = "user://fiveaside_save.json"
const MAX_PLAYER_LEVEL: int = 10

enum ChangeKind {
	CURRENCY = 0,
	STATS = 1,
	ROSTER = 2,
}

signal changed
signal changed_detailed(kind: int)

var coins: int = 1000
var tokens: int = 50
var owned_count: int:
	get: return _owned.size()

var _owned: Dictionary = {} # player_id -> Dictionary record
var _generator: CharacterGenerator = null
var _owned_cache: Array[CharacterData] = []
var _cache_valid: bool = false
var _batch_depth: int = 0
var _batch_dirty_save: bool = false
var _batch_max_kind: int = -1
var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_generator = CharacterGenerator.new()
	load_save()
	_ensure_starter_squad()


func _ensure_starter_squad() -> void:
	if not _owned.is_empty():
		return
	var rng := DeterministicRandom.from_id("STARTER-SQUAD-7V7-V1")
	var gk_count: int = rng.next_int(1, 3) # 1 or 2 GK
	var remaining: int = 12 - gk_count
	var def_count: int = 3
	var mid_count: int = 3
	var att_count: int = 3
	var extras: int = remaining - 9
	var lines: Array = [0, 1, 2]
	while extras > 0 and not lines.is_empty():
		var idx: int = rng.next_int(0, lines.size())
		var line: int = int(lines[idx])
		lines.remove_at(idx)
		if line == 0:
			def_count += 1
		elif line == 1:
			mid_count += 1
		else:
			att_count += 1
		extras -= 1

	var needed: Array[int] = []
	for _i in range(gk_count): needed.append(CharacterEnums.PlayerPosition.GK)
	for _i in range(def_count): needed.append(CharacterEnums.PlayerPosition.DEF)
	for _i in range(mid_count): needed.append(CharacterEnums.PlayerPosition.MID)
	for _i in range(att_count): needed.append(CharacterEnums.PlayerPosition.ATT)

	var cursor: int = 1
	for needed_pos in needed:
		while cursor <= 400:
			var candidate_id: String = "FC-%04d" % cursor
			cursor += 1
			if _owned.has(candidate_id):
				continue
			var c: CharacterData = _generator.generate_by_id(candidate_id)
			if c.rarity == CharacterEnums.PlayerRarity.COMMON and c.position == needed_pos:
				_owned[candidate_id] = {
					"PlayerId": candidate_id,
					"Level": 1,
					"DuplicatesPulled": 0,
					"AcquiredAtUtc": Time.get_datetime_string_from_system(true),
					"MatchesPlayed": 0,
					"Goals": 0,
					"Assists": 0,
					"Saves": 0,
					"YellowCards": 0,
				}
				break
	save_now()


static func get_duplicate_token_value(rarity: int) -> int:
	match rarity:
		CharacterEnums.PlayerRarity.COMMON: return 15
		CharacterEnums.PlayerRarity.RARE: return 35
		CharacterEnums.PlayerRarity.EPIC: return 80
		CharacterEnums.PlayerRarity.LEGENDARY: return 200
		_: return 15


static func get_upgrade_cost(current_level: int, rarity: int, age: int = 24) -> Vector2i:
	var rarity_mult: int = 1
	match rarity:
		CharacterEnums.PlayerRarity.RARE: rarity_mult = 2
		CharacterEnums.PlayerRarity.EPIC: rarity_mult = 3
		CharacterEnums.PlayerRarity.LEGENDARY: rarity_mult = 4
	var age_mult: float = 0.70 if age <= 21 else (1.25 if age >= 29 else 1.0)
	var coin_cost: int = maxi(20, int(roundf(50.0 * current_level * rarity_mult * age_mult)))
	var token_cost: int = maxi(5, int(roundf(10.0 * current_level * rarity_mult * age_mult)))
	return Vector2i(coin_cost, token_cost)


func begin_batch() -> void:
	_batch_depth += 1


func end_batch() -> void:
	if _batch_depth <= 0:
		return
	_batch_depth -= 1
	if _batch_depth == 0:
		if _batch_dirty_save:
			_batch_dirty_save = false
			_write_save_file()
		if _batch_max_kind >= 0:
			var k: int = _batch_max_kind
			_batch_max_kind = -1
			changed_detailed.emit(k)
			changed.emit()


var _deferred_save_pending: bool = false


func _schedule_deferred_save() -> void:
	if _deferred_save_pending:
		return
	_deferred_save_pending = true
	_flush_deferred_save.call_deferred()


func _flush_deferred_save() -> void:
	if not _deferred_save_pending:
		return
	_deferred_save_pending = false
	_write_save_file()


func _commit_change(kind: int, invalidate_cache: bool = false) -> void:
	if invalidate_cache:
		_cache_valid = false
	if _batch_depth > 0:
		_batch_dirty_save = true
		if _batch_max_kind < 0 or kind > _batch_max_kind:
			_batch_max_kind = kind
		return
	if kind == ChangeKind.STATS:
		_schedule_deferred_save()
	else:
		_deferred_save_pending = false
		_write_save_file()
	changed_detailed.emit(kind)
	changed.emit()


func record_match_appearance(player_ids: Array) -> void:
	ensure_initialized()
	var dirty: bool = false
	for pid in player_ids:
		var id: String = str(pid)
		if _owned.has(id):
			var rec: Dictionary = _owned[id] as Dictionary
			rec["MatchesPlayed"] = int(rec.get("MatchesPlayed", 0)) + 1
			dirty = true
	if dirty:
		_commit_change(ChangeKind.STATS)


func record_goal(scorer_id: String, assister_id: String = "") -> void:
	ensure_initialized()
	var dirty: bool = false
	if _owned.has(scorer_id):
		var sc: Dictionary = _owned[scorer_id] as Dictionary
		sc["Goals"] = int(sc.get("Goals", 0)) + 1
		dirty = true
	if not assister_id.is_empty() and assister_id != scorer_id and _owned.has(assister_id):
		var ast: Dictionary = _owned[assister_id] as Dictionary
		ast["Assists"] = int(ast.get("Assists", 0)) + 1
		dirty = true
	if dirty:
		_commit_change(ChangeKind.STATS)


func record_save(gk_id: String) -> void:
	ensure_initialized()
	if _owned.has(gk_id):
		var rec: Dictionary = _owned[gk_id] as Dictionary
		rec["Saves"] = int(rec.get("Saves", 0)) + 1
		_commit_change(ChangeKind.STATS)


func record_yellow_card(player_id: String) -> void:
	ensure_initialized()
	if _owned.has(player_id):
		var rec: Dictionary = _owned[player_id] as Dictionary
		rec["YellowCards"] = int(rec.get("YellowCards", 0)) + 1
		_commit_change(ChangeKind.STATS)


func has_player(player_id: String) -> bool:
	ensure_initialized()
	return _owned.has(player_id)


func get_record(player_id: String) -> Dictionary:
	ensure_initialized()
	if _owned.has(player_id):
		return _owned[player_id] as Dictionary
	return {}


func spend_coins(amount: int) -> bool:
	ensure_initialized()
	if amount <= 0 or coins < amount:
		return false
	coins -= amount
	_commit_change(ChangeKind.CURRENCY)
	return true


func add_coins(amount: int) -> void:
	ensure_initialized()
	if amount <= 0:
		return
	coins += amount
	_commit_change(ChangeKind.CURRENCY)


func add_tokens(amount: int) -> void:
	ensure_initialized()
	if amount <= 0:
		return
	tokens += amount
	_commit_change(ChangeKind.CURRENCY)


func register_pull(player: CharacterData) -> Dictionary:
	ensure_initialized()
	if _owned.has(player.player_id):
		var awarded: int = get_duplicate_token_value(player.rarity)
		var existing: Dictionary = _owned[player.player_id] as Dictionary
		existing["DuplicatesPulled"] = int(existing.get("DuplicatesPulled", 0)) + 1
		tokens += awarded
		_commit_change(ChangeKind.CURRENCY)
		return {"is_duplicate": true, "tokens_awarded": awarded}
	_owned[player.player_id] = {
		"PlayerId": player.player_id,
		"Level": 1,
		"DuplicatesPulled": 0,
		"AcquiredAtUtc": Time.get_datetime_string_from_system(true),
		"MatchesPlayed": 0,
		"Goals": 0,
		"Assists": 0,
		"Saves": 0,
		"YellowCards": 0,
	}
	_commit_change(ChangeKind.ROSTER, true)
	return {"is_duplicate": false, "tokens_awarded": 0}


func try_train_player(player_id: String) -> Dictionary:
	ensure_initialized()
	if not _owned.has(player_id):
		return {"ok": false, "message": "Player not in collection"}
	var rec: Dictionary = _owned[player_id] as Dictionary
	var lvl: int = int(rec.get("Level", 1))
	if lvl >= MAX_PLAYER_LEVEL:
		return {"ok": false, "message": "Already at max training level (Lv.10)"}
	var data: CharacterData = _generator.generate_by_id(player_id)
	var cost: Vector2i = get_upgrade_cost(lvl, data.rarity, data.age)
	if coins < cost.x or tokens < cost.y:
		return {"ok": false, "message": "Need %d coins and %d tokens to train" % [cost.x, cost.y]}
	coins -= cost.x
	tokens -= cost.y
	rec["Level"] = lvl + 1
	_commit_change(ChangeKind.ROSTER, true)
	return {"ok": true, "message": "Trained %s to Lv.%d (+1 all stats)" % [data.display_name, lvl + 1]}


func get_owned_characters() -> Array[CharacterData]:
	ensure_initialized()
	if _cache_valid:
		return _owned_cache
	var list: Array[CharacterData] = []
	for key in _owned.keys():
		var rec: Dictionary = _owned[key] as Dictionary
		var pid: String = str(rec.get("PlayerId", ""))
		if pid.is_empty():
			continue
		var c: CharacterData = _generator.generate_by_id(pid)
		c.apply_level_boost(int(rec.get("Level", 1)))
		list.append(c)
	_owned_cache = list
	_cache_valid = true
	return list


func save_now() -> void:
	if _batch_depth > 0:
		_batch_dirty_save = true
		return
	_write_save_file()


func _write_save_file() -> void:
	var records: Array = []
	for key in _owned.keys():
		records.append(_owned[key])
	var dto: Dictionary = {
		"Coins": coins,
		"Tokens": tokens,
		"OwnedPlayers": records,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("[CollectionManager] Failed to save %s: %d" % [SAVE_PATH, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(dto))
	f.close()


func load_save() -> void:
	_owned.clear()
	_cache_valid = false
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var dto: Dictionary = parsed as Dictionary
	coins = int(dto.get("Coins", 1000))
	tokens = int(dto.get("Tokens", 50))
	var arr: Variant = dto.get("OwnedPlayers", [])
	if arr is Array:
		for item in (arr as Array):
			if item is Dictionary:
				var rec: Dictionary = item as Dictionary
				var pid: String = str(rec.get("PlayerId", ""))
				if not pid.is_empty():
					_owned[pid] = rec
