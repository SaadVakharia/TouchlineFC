extends Node

## Autoload singleton: Persistent 8-club 7v7 double round-robin league (14 matchdays).
## Tracks standings (P/W/D/L/GF/GA/GD/Pts/Form), simulates background bot fixtures each
## round, records rank delta, and awards season trophies & coin bonuses on rollover.

const SAVE_PATH: String = "user://fiveaside_league.json"
const TOTAL_CLUBS: int = 8
const TOTAL_MATCHDAYS: int = 14

const BOT_CLUBS: Array[Dictionary] = [
	{"name": "Metro Rovers",      "hex": "#E1424A", "pat": "stripes",    "shape": 1, "emblem": 5, "strength": 76},
	{"name": "Harbor Athletic",   "hex": "#2563EB", "pat": "solid",      "shape": 1, "emblem": 0, "strength": 74},
	{"name": "Ironworks FC",      "hex": "#F97316", "pat": "hoops",      "shape": 2, "emblem": 2, "strength": 79},
	{"name": "Solstice United",   "hex": "#9333EA", "pat": "chest_band", "shape": 3, "emblem": 3, "strength": 72},
	{"name": "Northgate City",    "hex": "#0EA5E9", "pat": "sash",       "shape": 4, "emblem": 1, "strength": 77},
	{"name": "Redbrick Sporting", "hex": "#DC2626", "pat": "halves",     "shape": 5, "emblem": 4, "strength": 70},
	{"name": "Cedar Park FC",     "hex": "#D97706", "pat": "solid",      "shape": 0, "emblem": 2, "strength": 73},
]

signal changed

var season_number: int = 1
var matchday: int = 0 # 0..13
var trophies_won: int = 0
var last_season_summary: Dictionary = {}
var last_match_result: Dictionary = {}
var standings: Array[Dictionary] = []
var schedule: Array = [] # Array of rounds; each round is Array of [home_id, away_id]
var recent_round_results: Array[Dictionary] = []
var all_round_results: Dictionary = {} # str(round_idx) -> Array[Dictionary]
var season_history: Array[Dictionary] = [] # Past season summaries

var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	if not load_save():
		_start_new_season(1, false)
	if ClubIdentity != null and not ClubIdentity.changed.is_connected(_sync_user_club_name):
		ClubIdentity.changed.connect(_sync_user_club_name)


func _sync_user_club_name() -> void:
	if standings.is_empty():
		return
	standings[0]["name"] = _user_club_name()
	save_now()
	changed.emit()


func _user_club_name() -> String:
	if ClubIdentity != null:
		return str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	return "Touchline FC"


func _start_new_season(p_season: int, emit_sig: bool = true) -> void:
	season_number = p_season
	matchday = 0
	recent_round_results.clear()
	all_round_results.clear()
	standings.clear()
	standings.append({
		"id": 0, "name": _user_club_name(), "is_user": true,
		"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "cs": 0, "pts": 0, "form": [],
	})
	for i in range(BOT_CLUBS.size()):
		standings.append({
			"id": i + 1, "name": str(BOT_CLUBS[i]["name"]), "is_user": false,
			"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "cs": 0, "pts": 0, "form": [],
		})
	schedule = _build_double_round_robin()
	save_now()
	if emit_sig:
		changed.emit()


static func _build_double_round_robin() -> Array:
	# Standard circle method for 8 clubs -> 7 first-half rounds + 7 reversed rounds
	var ids: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
	var rounds: Array = []
	for r in range(7):
		var pairs: Array = []
		for i in range(4):
			var a: int = ids[i]
			var b: int = ids[7 - i]
			if r % 2 == 1 and i == 0:
				pairs.append([b, a])
			else:
				pairs.append([a, b])
		rounds.append(pairs)
		# Rotate indices 1..7 clockwise
		var last: int = ids[7]
		for k in range(7, 1, -1):
			ids[k] = ids[k - 1]
		ids[1] = last
	# Second half (home/away flipped)
	var rev_rounds: Array = []
	for r in range(7):
		var rpairs: Array = []
		for pair in (rounds[r] as Array):
			rpairs.append([int((pair as Array)[1]), int((pair as Array)[0])])
		rev_rounds.append(rpairs)
	for rr in rev_rounds:
		rounds.append(rr)
	return rounds


func get_standings() -> Array[Dictionary]:
	ensure_initialized()
	var list: Array[Dictionary] = []
	for row in standings:
		var cp: Dictionary = (row as Dictionary).duplicate(true)
		cp["gd"] = int(cp["gf"]) - int(cp["ga"])
		list.append(cp)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["pts"]) != int(b["pts"]): return int(a["pts"]) > int(b["pts"])
		if int(a["gd"]) != int(b["gd"]): return int(a["gd"]) > int(b["gd"])
		if int(a["gf"]) != int(b["gf"]): return int(a["gf"]) > int(b["gf"])
		return int(a["id"]) < int(b["id"])
	)
	for i in range(list.size()):
		list[i]["rank"] = i + 1
	return list


func get_club_rank(club_id: int) -> int:
	for row in get_standings():
		if int(row["id"]) == club_id:
			return int(row["rank"])
	return TOTAL_CLUBS


func get_club_row(club_id: int) -> Dictionary:
	for row in get_standings():
		if int(row["id"]) == club_id:
			return row
	return {}


func get_club_meta(club_id: int) -> Dictionary:
	if club_id == 0:
		return {
			"id": 0,
			"name": _user_club_name(),
			"hex": str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968")),
			"pat": str(ClubIdentity.data.get("KitPattern", "solid")),
			"shape": int(ClubIdentity.data.get("BadgeShape", 0)),
			"emblem": int(ClubIdentity.data.get("BadgeEmblem", 0)),
			"strength": 75,
		}
	var bi: int = clampi(club_id - 1, 0, BOT_CLUBS.size() - 1)
	var b: Dictionary = BOT_CLUBS[bi]
	return {
		"id": club_id,
		"name": str(b["name"]),
		"hex": str(b["hex"]),
		"pat": str(b["pat"]),
		"shape": int(b["shape"]),
		"emblem": int(b["emblem"]),
		"strength": int(b["strength"]),
	}


func get_next_user_fixture() -> Dictionary:
	ensure_initialized()
	if schedule.is_empty():
		_start_new_season(season_number, false)
	var round_idx: int = clampi(matchday, 0, schedule.size() - 1)
	var pairs: Array = schedule[round_idx] as Array
	var opp_id: int = 1
	var user_is_home: bool = true
	for raw_p in pairs:
		var p: Array = raw_p as Array
		if int(p[0]) == 0:
			opp_id = int(p[1]); user_is_home = true; break
		elif int(p[1]) == 0:
			opp_id = int(p[0]); user_is_home = false; break
	var meta: Dictionary = get_club_meta(opp_id)
	var opp_row: Dictionary = get_club_row(opp_id)
	return {
		"club_id": opp_id,
		"name": str(meta["name"]),
		"kit_hex": str(meta["hex"]),
		"kit_pattern": str(meta["pat"]),
		"badge_shape": int(meta["shape"]),
		"badge_emblem": int(meta["emblem"]),
		"formation_idx": (opp_id + round_idx) % 5,
		"rank": int(opp_row.get("rank", opp_id + 1)),
		"pts": int(opp_row.get("pts", 0)),
		"form": (opp_row.get("form", []) as Array).duplicate(),
		"user_rank": get_club_rank(0),
		"user_pts": int(get_club_row(0).get("pts", 0)),
		"user_form": (get_club_row(0).get("form", []) as Array).duplicate(),
		"user_is_home": user_is_home,
		"matchday": round_idx + 1,
		"total_matchdays": TOTAL_MATCHDAYS,
		"season": season_number,
	}


func record_user_match(user_goals: int, opp_goals: int) -> Dictionary:
	ensure_initialized()
	var prev_rank: int = get_club_rank(0)
	var fixture: Dictionary = get_next_user_fixture()
	var opp_id: int = int(fixture["club_id"])
	var round_idx: int = clampi(matchday, 0, schedule.size() - 1)
	var pairs: Array = schedule[round_idx] as Array

	recent_round_results.clear()
	_apply_result(0, opp_id, user_goals, opp_goals)
	recent_round_results.append({
		"home_id": 0, "away_id": opp_id,
		"home": _user_club_name(), "away": str(fixture["name"]),
		"hg": user_goals, "ag": opp_goals, "is_user": true,
	})

	# Deterministic simulation of the 3 other bot pairings in this matchday
	var rng := DeterministicRandom.from_id("LEAGUE-S%d-MD%d" % [season_number, round_idx])
	for raw_p in pairs:
		var p: Array = raw_p as Array
		var a: int = int(p[0]); var b: int = int(p[1])
		if a == 0 or b == 0:
			continue
		var sa: int = int(get_club_meta(a)["strength"])
		var sb: int = int(get_club_meta(b)["strength"])
		var edge: float = float(sa - sb) * 0.04
		var ga: int = clampi(int(roundf(rng.next_range(0.4, 3.2) + edge)), 0, 6)
		var gb: int = clampi(int(roundf(rng.next_range(0.3, 3.0) - edge)), 0, 6)
		_apply_result(a, b, ga, gb)
		recent_round_results.append({
			"home_id": a, "away_id": b,
			"home": str(standings[a]["name"]), "away": str(standings[b]["name"]),
			"hg": ga, "ag": gb, "is_user": false,
		})
	all_round_results[str(round_idx)] = recent_round_results.duplicate(true)

	var new_rank: int = get_club_rank(0)
	var season_finished: bool = false
	var season_bonus: int = 0
	var champion: bool = false
	matchday += 1
	if matchday >= TOTAL_MATCHDAYS:
		season_finished = true
		champion = new_rank == 1
		if champion:
			trophies_won += 1
			season_bonus = 1000
		elif new_rank <= 3:
			season_bonus = 500
		else:
			season_bonus = 200
		CollectionManager.add_coins(season_bonus)
		last_season_summary = {
			"season": season_number, "final_rank": new_rank,
			"champion": champion, "bonus_coins": season_bonus,
			"pts": int(get_club_row(0).get("pts", 0)),
			"w": int(get_club_row(0).get("w", 0)),
			"d": int(get_club_row(0).get("d", 0)),
			"l": int(get_club_row(0).get("l", 0)),
			"gf": int(get_club_row(0).get("gf", 0)),
			"ga": int(get_club_row(0).get("ga", 0)),
		}
		season_history.push_front(last_season_summary.duplicate(true))
		if season_history.size() > 20:
			season_history.pop_back()
		_start_new_season(season_number + 1, false)

	last_match_result = {
		"prev_rank": prev_rank,
		"new_rank": new_rank,
		"opponent_name": str(fixture["name"]),
		"user_goals": user_goals,
		"opp_goals": opp_goals,
		"season_finished": season_finished,
		"champion": champion,
		"season_bonus": season_bonus,
	}
	save_now()
	changed.emit()
	return last_match_result


func _apply_result(a_id: int, b_id: int, ga: int, gb: int) -> void:
	var ra: Dictionary = standings[a_id] as Dictionary
	var rb: Dictionary = standings[b_id] as Dictionary
	ra["p"] = int(ra["p"]) + 1; rb["p"] = int(rb["p"]) + 1
	ra["gf"] = int(ra["gf"]) + ga; ra["ga"] = int(ra["ga"]) + gb
	rb["gf"] = int(rb["gf"]) + gb; rb["ga"] = int(rb["ga"]) + ga
	if gb == 0: ra["cs"] = int(ra.get("cs", 0)) + 1
	if ga == 0: rb["cs"] = int(rb.get("cs", 0)) + 1
	var fa: Array = ra["form"] as Array
	var fb: Array = rb["form"] as Array
	if ga > gb:
		ra["w"] = int(ra["w"]) + 1; ra["pts"] = int(ra["pts"]) + 3
		rb["l"] = int(rb["l"]) + 1
		fa.append("W"); fb.append("L")
	elif gb > ga:
		rb["w"] = int(rb["w"]) + 1; rb["pts"] = int(rb["pts"]) + 3
		ra["l"] = int(ra["l"]) + 1
		fa.append("L"); fb.append("W")
	else:
		ra["d"] = int(ra["d"]) + 1; ra["pts"] = int(ra["pts"]) + 1
		rb["d"] = int(rb["d"]) + 1; rb["pts"] = int(rb["pts"]) + 1
		fa.append("D"); fb.append("D")
	while fa.size() > 5: fa.pop_front()
	while fb.size() > 5: fb.pop_front()


func format_form_bbcode(form_arr: Array) -> String:
	if form_arr.is_empty():
		return "[color=#76807B]—[/color]"
	var parts: PackedStringArray = PackedStringArray()
	for raw in form_arr:
		var ch: String = str(raw)
		if ch == "W": parts.append("[color=#4ADE80]W[/color]")
		elif ch == "D": parts.append("[color=#FACC15]D[/color]")
		else: parts.append("[color=#FB7185]L[/color]")
	return " ".join(parts)


static func format_ordinal(n: int) -> String:
	if n == 1: return "1st"
	if n == 2: return "2nd"
	if n == 3: return "3rd"
	return "%dth" % n


func get_full_schedule_view() -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for r in range(schedule.size()):
		var played: bool = r < matchday
		var is_current: bool = r == matchday
		var matches: Array[Dictionary] = []
		var saved_key: String = str(r)
		if all_round_results.has(saved_key):
			for item in (all_round_results[saved_key] as Array):
				matches.append((item as Dictionary).duplicate(true))
		elif r == matchday - 1 and not recent_round_results.is_empty():
			for item in recent_round_results:
				var d: Dictionary = (item as Dictionary).duplicate(true)
				if not d.has("home_id"):
					d["home_id"] = _find_club_id_by_name(str(d.get("home", "")))
				if not d.has("away_id"):
					d["away_id"] = _find_club_id_by_name(str(d.get("away", "")))
				matches.append(d)
		else:
			for raw_p in (schedule[r] as Array):
				var p: Array = raw_p as Array
				var a_id: int = int(p[0]); var b_id: int = int(p[1])
				matches.append({
					"home_id": a_id, "away_id": b_id,
					"home": _user_club_name() if a_id == 0 else str(standings[a_id]["name"]),
					"away": _user_club_name() if b_id == 0 else str(standings[b_id]["name"]),
					"hg": -1, "ag": -1, "is_user": a_id == 0 or b_id == 0,
				})
		out.append({"round": r + 1, "played": played, "is_current": is_current, "matches": matches})
	return out


func _find_club_id_by_name(cname: String) -> int:
	if cname == _user_club_name():
		return 0
	for i in range(BOT_CLUBS.size()):
		if str(BOT_CLUBS[i]["name"]) == cname:
			return i + 1
	return 1


func get_player_leaderboard(stat_key: String) -> Array[Dictionary]:
	ensure_initialized()
	var rows: Array[Dictionary] = []
	var owned: Array[CharacterData] = CollectionManager.get_owned_characters()
	for p in owned:
		var rec: Dictionary = CollectionManager.get_record(p.player_id)
		var val: int = 0
		match stat_key:
			"goals": val = int(rec.get("Goals", 0))
			"assists": val = int(rec.get("Assists", 0))
			"saves": val = int(rec.get("Saves", 0))
			"cards": val = int(rec.get("YellowCards", 0))
		if val <= 0:
			continue
		rows.append({
			"player_id": p.player_id,
			"name": p.display_name,
			"club_id": 0,
			"club": _user_club_name(),
			"pos": CharacterEnums.position_to_str(p.position),
			"apps": int(rec.get("MatchesPlayed", 0)),
			"value": val,
			"is_user": true,
			"char_data": p,
			"is_gk": p.position == CharacterEnums.PlayerPosition.GK,
		})

	# Seeded bot club leaders scaled by matches played so the board feels alive
	var played_rounds: int = maxi(matchday, 0)
	if played_rounds > 0:
		var gen := CharacterGenerator.new()
		for bi in range(BOT_CLUBS.size()):
			var cid: int = bi + 1
			var cname: String = str(BOT_CLUBS[bi]["name"])
			var row: Dictionary = get_club_row(cid)
			var club_gf: int = int(row.get("gf", 0))
			var club_ga: int = int(row.get("ga", 0))
			var rng := DeterministicRandom.from_id("LG-LEAD-S%d-C%d" % [season_number, cid])
			if stat_key == "goals":
				var att := gen.generate_by_id("BOT-%d-P6" % cid, CharacterEnums.PlayerPosition.ATT, CharacterEnums.PlayerRarity.RARE)
				var g_val: int = maxi(0, int(roundf(float(club_gf) * rng.next_range(0.32, 0.52))))
				if g_val > 0:
					rows.append({"player_id": att.player_id, "name": att.display_name, "club_id": cid, "club": cname, "pos": "ATT", "apps": played_rounds, "value": g_val, "is_user": false, "char_data": att, "is_gk": false})
			elif stat_key == "assists":
				var mid := gen.generate_by_id("BOT-%d-P4" % cid, CharacterEnums.PlayerPosition.MID, CharacterEnums.PlayerRarity.RARE)
				var a_val: int = maxi(0, int(roundf(float(club_gf) * rng.next_range(0.24, 0.44))))
				if a_val > 0:
					rows.append({"player_id": mid.player_id, "name": mid.display_name, "club_id": cid, "club": cname, "pos": "MID", "apps": played_rounds, "value": a_val, "is_user": false, "char_data": mid, "is_gk": false})
			elif stat_key == "saves":
				var gk := gen.generate_by_id("BOT-%d-P0" % cid, CharacterEnums.PlayerPosition.GK, CharacterEnums.PlayerRarity.RARE)
				var sv_val: int = maxi(0, int(roundf(float(played_rounds) * rng.next_range(2.2, 4.8) - float(club_ga) * 0.15)))
				if sv_val > 0:
					rows.append({"player_id": gk.player_id, "name": gk.display_name, "club_id": cid, "club": cname, "pos": "GK", "apps": played_rounds, "value": sv_val, "is_user": false, "char_data": gk, "is_gk": true})
			elif stat_key == "cards":
				var df := gen.generate_by_id("BOT-%d-P2" % cid, CharacterEnums.PlayerPosition.DEF, CharacterEnums.PlayerRarity.RARE)
				var cd_val: int = maxi(0, int(roundf(float(played_rounds) * rng.next_range(0.15, 0.55))))
				if cd_val > 0:
					rows.append({"player_id": df.player_id, "name": df.display_name, "club_id": cid, "club": cname, "pos": "DEF", "apps": played_rounds, "value": cd_val, "is_user": false, "char_data": df, "is_gk": false})

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["value"]) != int(b["value"]): return int(a["value"]) > int(b["value"])
		if bool(a["is_user"]) != bool(b["is_user"]): return bool(a["is_user"])
		return str(a["name"]) < str(b["name"])
	)
	if rows.size() > 12:
		rows.resize(12)
	return rows


func save_now() -> void:
	var dto: Dictionary = {
		"SeasonNumber": season_number,
		"Matchday": matchday,
		"TrophiesWon": trophies_won,
		"Standings": standings,
		"Schedule": schedule,
		"RecentRoundResults": recent_round_results,
		"AllRoundResults": all_round_results,
		"SeasonHistory": season_history,
		"LastSeasonSummary": last_season_summary,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(dto))
		f.close()


func load_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var dto: Dictionary = parsed as Dictionary
	season_number = int(dto.get("SeasonNumber", 1))
	matchday = int(dto.get("Matchday", 0))
	trophies_won = int(dto.get("TrophiesWon", 0))
	var st: Variant = dto.get("Standings", [])
	if not (st is Array) or (st as Array).size() != TOTAL_CLUBS:
		return false
	standings.clear()
	for raw_row in (st as Array):
		var row: Dictionary = (raw_row as Dictionary).duplicate(true)
		for ik in ["id", "p", "w", "d", "l", "gf", "ga", "cs", "pts"]:
			row[ik] = int(row.get(ik, 0))
		standings.append(row)
	var sc: Variant = dto.get("Schedule", [])
	if sc is Array and (sc as Array).size() == TOTAL_MATCHDAYS:
		schedule = sc as Array
	else:
		schedule = _build_double_round_robin()
	recent_round_results.clear()
	var rr: Variant = dto.get("RecentRoundResults", [])
	if rr is Array:
		for r in (rr as Array):
			recent_round_results.append(r as Dictionary)
	if dto.get("AllRoundResults") is Dictionary:
		all_round_results = (dto["AllRoundResults"] as Dictionary).duplicate(true)
	season_history.clear()
	var sh: Variant = dto.get("SeasonHistory", [])
	if sh is Array:
		for s in (sh as Array):
			season_history.append(s as Dictionary)
	if dto.get("LastSeasonSummary") is Dictionary:
		last_season_summary = dto["LastSeasonSummary"] as Dictionary
	return true
