extends Node

## Autoload singleton: Manages active 7v7 Starting Lineup, 5 Subs, Reserves,
## custom eFootball/PES dragged formations, persistent #1-#99 shirt numbers, and OSM tactics.

const SAVE_PATH: String = "user://fiveaside_squad.json"
const MAX_MATCHDAY_SUBS: int = 5
const SPECIALIST_ROLE_KEYS: Array[String] = [
	"captain",
	"penalty",
	"corner_left",
	"corner_right",
	"fk_short",
	"fk_long",
	"own_fk_primary",
	"own_fk_secondary",
]
const SPECIALIST_ROLE_LABELS: Dictionary = {
	"captain": "Captain",
	"penalty": "Penalty taker",
	"corner_left": "Corner (Left)",
	"corner_right": "Corner (Right)",
	"fk_short": "FK Short / Direct",
	"fk_long": "FK Long / Cross",
	"own_fk_primary": "Own-half FK #1",
	"own_fk_secondary": "Own-half FK #2",
}

signal changed

var tactics: TacticsConfig = TacticsConfig.new()
var starting_slot_player_ids: Array[String] = []
var sub_player_ids: Array[String] = []
var custom_slot_positions: Array[Vector2] = []
var jersey_numbers: Dictionary = {} # player_id -> int
var specialist_roles: Dictionary = {} # role_key -> player_id

var has_custom_shape: bool:
	get:
		var slots: Array = get_current_formation()["slots"] as Array
		return custom_slot_positions.size() == slots.size()

var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	CollectionManager.ensure_initialized()
	load_save()
	ensure_valid_lineup()


func get_current_formation() -> Dictionary:
	return MatchFormatConfig.get_formation_or_default(tactics.formation_id)


func set_formation(formation_id: String) -> void:
	var def: Dictionary = MatchFormatConfig.get_formation_or_default(formation_id)
	tactics.formation_id = str(def["id"])
	custom_slot_positions.clear()
	ensure_valid_lineup()
	save_now()
	changed.emit()


func reset_custom_formation() -> void:
	custom_slot_positions.clear()
	save_now()
	changed.emit()


func get_active_slots() -> Array[Dictionary]:
	var preset: Array = get_current_formation()["slots"] as Array
	var result: Array[Dictionary] = []
	if custom_slot_positions.size() != preset.size():
		for s in preset:
			result.append(s as Dictionary)
		return result
	for i in range(preset.size()):
		if i == 0:
			result.append(preset[0] as Dictionary)
			continue
		var p: Vector2 = custom_slot_positions[i]
		var role: int = _infer_role_from_y(p.y)
		var lbl: String = _infer_label_from_pos(p, role)
		result.append({"label": lbl, "position": role, "normalized_pos": p})
	return result


func move_slot_position(slot_index: int, norm_pos: Vector2) -> void:
	var preset: Array = get_current_formation()["slots"] as Array
	if slot_index <= 0 or slot_index >= preset.size():
		return
	if custom_slot_positions.size() != preset.size():
		custom_slot_positions.clear()
		for s in preset:
			custom_slot_positions.append((s as Dictionary)["normalized_pos"] as Vector2)
	custom_slot_positions[slot_index] = Vector2(clampf(norm_pos.x, 0.12, 0.88), clampf(norm_pos.y, 0.16, 0.76))
	save_now()
	changed.emit()


func swap_slots(idx_a: int, idx_b: int) -> void:
	var count: int = (get_current_formation()["slots"] as Array).size()
	if idx_a < 0 or idx_b < 0 or idx_a >= count or idx_b >= count or idx_a == idx_b:
		return
	_ensure_slot_list_size(count)
	var tmp: String = starting_slot_player_ids[idx_a]
	starting_slot_player_ids[idx_a] = starting_slot_player_ids[idx_b]
	starting_slot_player_ids[idx_b] = tmp
	save_now()
	changed.emit()


static func _infer_role_from_y(y: float) -> int:
	if y < 0.34: return CharacterEnums.PlayerPosition.ATT
	if y > 0.60: return CharacterEnums.PlayerPosition.DEF
	return CharacterEnums.PlayerPosition.MID


static func _infer_label_from_pos(p: Vector2, role: int) -> String:
	var side: String = "L" if p.x < 0.34 else ("R" if p.x > 0.66 else "C")
	match role:
		CharacterEnums.PlayerPosition.ATT: return "ST" if side == "C" else (side + "W")
		CharacterEnums.PlayerPosition.MID: return side + "M"
		CharacterEnums.PlayerPosition.DEF: return "CB" if side == "C" else (side + "B")
		_: return "GK"


func notify_tactics_changed() -> void:
	save_now()
	changed.emit()


func get_role_style(player: CharacterData) -> int:
	return player.role_style


static func _preferred_numbers(pos: int) -> Array[int]:
	match pos:
		CharacterEnums.PlayerPosition.GK: return [1, 13, 23, 30, 12, 22, 25]
		CharacterEnums.PlayerPosition.DEF: return [4, 5, 2, 3, 6, 15, 16, 17, 18, 24]
		CharacterEnums.PlayerPosition.MID: return [8, 10, 6, 14, 16, 18, 20, 21, 26, 28]
		CharacterEnums.PlayerPosition.ATT: return [9, 7, 11, 10, 19, 17, 27, 29, 31, 33]
		_: return [10, 8, 9, 7]


func prioritize_starter_jersey_numbers(force_reset: bool = false) -> void:
	if not force_reset and not jersey_numbers.is_empty():
		return
	var owned_map: Dictionary = _owned_map()
	if force_reset:
		jersey_numbers.clear()
	var used: Dictionary = {}
	for v in jersey_numbers.values():
		used[int(v)] = true

	var assign_group := func(ids: Array) -> void:
		for raw_id in ids:
			var id: String = str(raw_id)
			if not owned_map.has(id) or jersey_numbers.has(id):
				continue
			var p: CharacterData = owned_map[id] as CharacterData
			var pick: int = 0
			for n in _preferred_numbers(p.position):
				if not used.has(n):
					pick = n
					break
			if pick == 0:
				pick = _find_next_free_number(0)
			jersey_numbers[id] = pick
			used[pick] = true

	assign_group.call(starting_slot_player_ids)
	assign_group.call(sub_player_ids)
	assign_group.call(owned_map.keys())
	save_now()
	changed.emit()


func get_jersey_number(player: CharacterData) -> int:
	ensure_initialized()
	if jersey_numbers.has(player.player_id):
		var cur: int = int(jersey_numbers[player.player_id])
		if cur >= 1 and cur <= 99:
			return cur
	var used: Dictionary = {}
	for v in jersey_numbers.values():
		used[int(v)] = true
	var chosen: int = 0
	for n in _preferred_numbers(player.position):
		if not used.has(n):
			chosen = n
			break
	if chosen == 0:
		chosen = _find_next_free_number(0)
	jersey_numbers[player.player_id] = chosen
	save_now()
	return chosen


func set_jersey_number(player_id: String, new_number: int) -> Dictionary:
	new_number = clampi(new_number, 1, 99)
	var old_num: int = int(jersey_numbers.get(player_id, 0))
	if old_num == new_number:
		return {"ok": true, "note": "Already wearing #%d" % new_number}

	var conflict_id: String = ""
	for key in jersey_numbers.keys():
		var k: String = str(key)
		if k != player_id and int(jersey_numbers[k]) == new_number:
			conflict_id = k
			break

	if not conflict_id.is_empty():
		var swap_to: int = old_num if old_num > 0 else _find_next_free_number(new_number)
		jersey_numbers[conflict_id] = swap_to
		jersey_numbers[player_id] = new_number
		save_now()
		changed.emit()
		var other_name: String = "teammate"
		for c in CollectionManager.get_owned_characters():
			if c.player_id == conflict_id:
				var parts: PackedStringArray = c.display_name.split(" ")
				other_name = parts[parts.size() - 1]
				break
		return {"ok": true, "note": "Saved #%d (swapped with %s -> #%d)" % [new_number, other_name, swap_to]}

	jersey_numbers[player_id] = new_number
	save_now()
	changed.emit()
	return {"ok": true, "note": "Shirt number updated to #%d" % new_number}


func _find_next_free_number(excluding: int) -> int:
	var used: Dictionary = {}
	for v in jersey_numbers.values():
		used[int(v)] = true
	used[excluding] = true
	for n in range(1, 100):
		if not used.has(n):
			return n
	return 99


static func get_role_fit_multiplier(player_pos: int, slot_pos: int) -> float:
	if player_pos == slot_pos: return 1.00
	if player_pos == CharacterEnums.PlayerPosition.GK or slot_pos == CharacterEnums.PlayerPosition.GK: return 0.48
	if absi(player_pos - slot_pos) == 1: return 0.88
	return 0.74


static func get_effective_ovr(player: CharacterData, slot_pos: int) -> int:
	return clampi(int(roundf(player.overall * get_role_fit_multiplier(player.position, slot_pos))), 25, 99)


func assign_player_to_slot(slot_index: int, player_id: String) -> void:
	var count: int = (get_current_formation()["slots"] as Array).size()
	if slot_index < 0 or slot_index >= count:
		return
	_ensure_slot_list_size(count)
	var existing_idx: int = starting_slot_player_ids.find(player_id)
	var displaced_id: String = starting_slot_player_ids[slot_index]
	if existing_idx >= 0 and existing_idx != slot_index:
		starting_slot_player_ids[existing_idx] = displaced_id
	else:
		var sub_idx: int = sub_player_ids.find(player_id)
		if sub_idx >= 0:
			if not displaced_id.is_empty():
				sub_player_ids[sub_idx] = displaced_id
			else:
				sub_player_ids.remove_at(sub_idx)
		elif not displaced_id.is_empty() and not sub_player_ids.has(displaced_id) and sub_player_ids.size() < MAX_MATCHDAY_SUBS:
			sub_player_ids.append(displaced_id)
	starting_slot_player_ids[slot_index] = player_id
	ensure_valid_subs()
	save_now()
	changed.emit()


func toggle_sub_reserve(player_id: String) -> void:
	if starting_slot_player_ids.has(player_id):
		return
	var idx: int = sub_player_ids.find(player_id)
	if idx >= 0:
		sub_player_ids.remove_at(idx)
	else:
		if sub_player_ids.size() >= MAX_MATCHDAY_SUBS:
			sub_player_ids.pop_back()
		sub_player_ids.append(player_id)
	save_now()
	changed.emit()


func ensure_valid_subs() -> void:
	var starters: Dictionary = {}
	for sid in starting_slot_player_ids:
		starters[sid] = true
	var owned: Array[CharacterData] = CollectionManager.get_owned_characters().duplicate()
	owned.sort_custom(func(a: CharacterData, b: CharacterData) -> bool: return a.overall > b.overall)
	var owned_ids: Dictionary = {}
	for c in owned:
		owned_ids[c.player_id] = true

	var clean_subs: Array[String] = []
	for sid in sub_player_ids:
		if owned_ids.has(sid) and not starters.has(sid) and not clean_subs.has(sid):
			clean_subs.append(sid)
			if clean_subs.size() >= MAX_MATCHDAY_SUBS:
				break
	for c in owned:
		if clean_subs.size() >= MAX_MATCHDAY_SUBS:
			break
		if not starters.has(c.player_id) and not clean_subs.has(c.player_id):
			clean_subs.append(c.player_id)
	sub_player_ids = clean_subs


func auto_pick_best_lineup() -> void:
	var slots: Array = get_current_formation()["slots"] as Array
	var owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	var used: Dictionary = {}
	var picked: Array[String] = []
	for s in slots:
		var slot_pos: int = int((s as Dictionary)["position"])
		var best: CharacterData = null
		var best_eff: int = -1
		var best_ovr: int = -1
		for p in owned:
			if used.has(p.player_id):
				continue
			var eff: int = get_effective_ovr(p, slot_pos)
			if eff > best_eff or (eff == best_eff and p.overall > best_ovr):
				best = p
				best_eff = eff
				best_ovr = p.overall
		if best != null:
			picked.append(best.player_id)
			used[best.player_id] = true
		else:
			picked.append("")
	starting_slot_player_ids = picked
	sub_player_ids = _auto_pick_best_subs(used, owned)
	_ensure_specialist_roles_valid()
	save_now()
	changed.emit()


func _auto_pick_best_subs(starters: Dictionary, owned: Array[CharacterData]) -> Array[String]:
	var remaining: Array[CharacterData] = []
	for p in owned:
		if not starters.has(p.player_id):
			remaining.append(p)
	remaining.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		if a.overall != b.overall:
			return a.overall > b.overall
		return a.rarity > b.rarity
	)

	var chosen: Array[CharacterData] = []
	var used_sub: Dictionary = {}
	var P := CharacterEnums.PlayerPosition
	# Pick balanced positional cover first (1 GK, 1 DEF, 1 MID, 1 ATT)
	for pos in [P.GK, P.DEF, P.MID, P.ATT]:
		if chosen.size() >= MAX_MATCHDAY_SUBS:
			break
		for p in remaining:
			if used_sub.has(p.player_id):
				continue
			if p.position == pos:
				chosen.append(p)
				used_sub[p.player_id] = true
				break

	# Fill remaining bench slot(s) with highest-OVR available players
	for p in remaining:
		if chosen.size() >= MAX_MATCHDAY_SUBS:
			break
		if not used_sub.has(p.player_id):
			chosen.append(p)
			used_sub[p.player_id] = true

	chosen.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		if a.overall != b.overall:
			return a.overall > b.overall
		return a.rarity > b.rarity
	)
	var ids: Array[String] = []
	for p in chosen:
		ids.append(p.player_id)
	return ids


func ensure_valid_lineup() -> void:
	tactics.format = 7
	var slots: Array = get_current_formation()["slots"] as Array
	var owned_map: Dictionary = _owned_map()
	_ensure_slot_list_size(slots.size())
	var seen: Dictionary = {}
	var needs_auto: bool = false
	for i in range(slots.size()):
		var id: String = starting_slot_player_ids[i]
		if id.is_empty() or not owned_map.has(id) or seen.has(id):
			starting_slot_player_ids[i] = ""
			needs_auto = true
		else:
			seen[id] = true
	if needs_auto and not owned_map.is_empty():
		auto_pick_best_lineup()
	else:
		ensure_valid_subs()
	if jersey_numbers.is_empty():
		for sid in starting_slot_player_ids:
			if not sid.is_empty():
				prioritize_starter_jersey_numbers(false)
				break
	_ensure_specialist_roles_valid()


func set_specialist_role(role_key: String, player_id: String) -> void:
	if not SPECIALIST_ROLE_KEYS.has(role_key):
		return
	specialist_roles[role_key] = player_id
	save_now()
	changed.emit()


func get_specialist_role(role_key: String) -> String:
	return str(specialist_roles.get(role_key, ""))


func auto_assign_specialist_roles(notify: bool = true) -> void:
	var owned_map: Dictionary = _owned_map()
	var slots: Array[Dictionary] = get_active_slots()
	var starters: Array[Dictionary] = []
	for i in range(mini(slots.size(), starting_slot_player_ids.size())):
		var pid: String = starting_slot_player_ids[i]
		if owned_map.has(pid):
			starters.append({"id": pid, "player": owned_map[pid] as CharacterData, "slot": slots[i]})
	if starters.is_empty():
		return

	var P := CharacterEnums.PlayerPosition
	var outfield: Array[Dictionary] = []
	var def_mid: Array[Dictionary] = []
	for e in starters:
		var sp: int = int((e["slot"] as Dictionary)["position"])
		if sp != P.GK:
			outfield.append(e)
		if sp == P.DEF or sp == P.MID:
			def_mid.append(e)
	if outfield.is_empty():
		outfield = starters.duplicate()
	if def_mid.is_empty():
		def_mid = outfield.duplicate()

	# Captain: highest OVR starter
	var by_ovr: Array[Dictionary] = starters.duplicate()
	by_ovr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["player"] as CharacterData).overall > (b["player"] as CharacterData).overall
	)
	specialist_roles["captain"] = str(by_ovr[0]["id"])

	# Penalty: highest SHO outfielder
	var by_sho: Array[Dictionary] = outfield.duplicate()
	by_sho.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["player"] as CharacterData).shooting > (b["player"] as CharacterData).shooting
	)
	specialist_roles["penalty"] = str(by_sho[0]["id"])

	# FK Short / Direct: best SHO * 0.65 + PAS * 0.35
	var by_fks: Array[Dictionary] = outfield.duplicate()
	by_fks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := a["player"] as CharacterData
		var pb := b["player"] as CharacterData
		return (pa.shooting * 0.65 + pa.passing * 0.35) > (pb.shooting * 0.65 + pb.passing * 0.35)
	)
	specialist_roles["fk_short"] = str(by_fks[0]["id"])

	# FK Long / Delivery: highest PAS outfielder
	var by_pas: Array[Dictionary] = outfield.duplicate()
	by_pas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["player"] as CharacterData).passing > (b["player"] as CharacterData).passing
	)
	specialist_roles["fk_long"] = str(by_pas[0]["id"])

	# Corner Left: highest PAS preferring left-side normalized_pos.x < 0.5
	var by_cl: Array[Dictionary] = outfield.duplicate()
	by_cl.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ax: float = ((a["slot"] as Dictionary)["normalized_pos"] as Vector2).x
		var bx: float = ((b["slot"] as Dictionary)["normalized_pos"] as Vector2).x
		var sa: float = float((a["player"] as CharacterData).passing) + (8.0 if ax < 0.48 else 0.0)
		var sb: float = float((b["player"] as CharacterData).passing) + (8.0 if bx < 0.48 else 0.0)
		return sa > sb
	)
	specialist_roles["corner_left"] = str(by_cl[0]["id"])

	# Corner Right: highest PAS preferring right-side normalized_pos.x >= 0.5
	var by_cr: Array[Dictionary] = outfield.duplicate()
	by_cr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ax: float = ((a["slot"] as Dictionary)["normalized_pos"] as Vector2).x
		var bx: float = ((b["slot"] as Dictionary)["normalized_pos"] as Vector2).x
		var sa: float = float((a["player"] as CharacterData).passing) + (8.0 if ax > 0.52 else 0.0)
		var sb: float = float((b["player"] as CharacterData).passing) + (8.0 if bx > 0.52 else 0.0)
		return sa > sb
	)
	specialist_roles["corner_right"] = str(by_cr[0]["id"])

	# Own-half FK #1 and #2: best DEF/MID passers
	def_mid.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["player"] as CharacterData).passing > (b["player"] as CharacterData).passing
	)
	specialist_roles["own_fk_primary"] = str(def_mid[0]["id"])
	specialist_roles["own_fk_secondary"] = str(def_mid[1]["id"] if def_mid.size() >= 2 else def_mid[0]["id"])

	if notify:
		save_now()
		changed.emit()


func _ensure_specialist_roles_valid() -> void:
	var starter_set: Dictionary = {}
	for sid in starting_slot_player_ids:
		if not sid.is_empty():
			starter_set[sid] = true
	if starter_set.is_empty():
		return
	var missing_any: bool = false
	for k in SPECIALIST_ROLE_KEYS:
		var pid: String = str(specialist_roles.get(k, ""))
		if pid.is_empty() or not starter_set.has(pid):
			missing_any = true
			break
	if missing_any:
		auto_assign_specialist_roles(false)
		save_now()


func get_resolved_specialist_roles_copy() -> Dictionary:
	_ensure_specialist_roles_valid()
	return specialist_roles.duplicate()


func compute_team_summary() -> Dictionary:
	var slots: Array[Dictionary] = get_active_slots()
	var owned_map: Dictionary = _owned_map()
	var total: int = 0
	var filled: int = 0
	var natural: int = 0
	for i in range(mini(slots.size(), starting_slot_player_ids.size())):
		var id: String = starting_slot_player_ids[i]
		if owned_map.has(id):
			var p: CharacterData = owned_map[id] as CharacterData
			var sp: int = int(slots[i]["position"])
			total += get_effective_ovr(p, sp)
			filled += 1
			if p.position == sp:
				natural += 1
	var avg: int = int(roundf(float(total) / float(filled))) if filled > 0 else 0
	return {"team_ovr": avg, "filled_slots": filled, "natural_fits": natural}


func _owned_map() -> Dictionary:
	var m: Dictionary = {}
	for c in CollectionManager.get_owned_characters():
		m[c.player_id] = c
	return m


func _ensure_slot_list_size(count: int) -> void:
	while starting_slot_player_ids.size() < count:
		starting_slot_player_ids.append("")
	while starting_slot_player_ids.size() > count:
		starting_slot_player_ids.pop_back()


func save_now() -> void:
	var custom_dtos: Array = []
	for p in custom_slot_positions:
		custom_dtos.append({"X": p.x, "Y": p.y})
	var dto: Dictionary = {
		"Format": "SevenASide",
		"FormationId": tactics.formation_id,
		"StartingSlotPlayerIds": starting_slot_player_ids,
		"SubPlayerIds": sub_player_ids,
		"CustomSlotPositions": custom_dtos,
		"JerseyNumbers": jersey_numbers,
		"SpecialistRoles": specialist_roles,
		"Tactics": tactics.to_dict(),
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(dto))
		f.close()


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var dto: Dictionary = parsed as Dictionary
	if dto.get("Tactics") is Dictionary:
		tactics = TacticsConfig.from_dict(dto["Tactics"] as Dictionary)
	var fid: String = str(dto.get("FormationId", ""))
	if not fid.is_empty():
		tactics.formation_id = fid

	starting_slot_player_ids.clear()
	var s_arr: Variant = dto.get("StartingSlotPlayerIds", [])
	if s_arr is Array:
		for item in (s_arr as Array):
			starting_slot_player_ids.append(str(item))

	sub_player_ids.clear()
	var b_arr: Variant = dto.get("SubPlayerIds", [])
	if b_arr is Array:
		for item in (b_arr as Array):
			sub_player_ids.append(str(item))

	custom_slot_positions.clear()
	var c_arr: Variant = dto.get("CustomSlotPositions", [])
	if c_arr is Array:
		for item in (c_arr as Array):
			if item is Dictionary:
				var pd: Dictionary = item as Dictionary
				custom_slot_positions.append(Vector2(float(pd.get("X", 0.5)), float(pd.get("Y", 0.5))))

	jersey_numbers.clear()
	var j_dict: Variant = dto.get("JerseyNumbers", {})
	if j_dict is Dictionary:
		for k in (j_dict as Dictionary).keys():
			jersey_numbers[str(k)] = int((j_dict as Dictionary)[k])

	specialist_roles.clear()
	var sr_dict: Variant = dto.get("SpecialistRoles", {})
	if sr_dict is Dictionary:
		for k in (sr_dict as Dictionary).keys():
			specialist_roles[str(k)] = str((sr_dict as Dictionary)[k])
