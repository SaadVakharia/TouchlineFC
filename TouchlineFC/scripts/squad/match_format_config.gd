class_name MatchFormatConfig
extends RefCounted

## 7v7 formation library and squad limits for Touchline FC (min 10, max 20, 12-player starter squad).

const STARTER_COUNT: int = 7
const MIN_SQUAD_SIZE: int = 10
const MAX_SQUAD_SIZE: int = 20
const INITIAL_STARTER_SQUAD_SIZE: int = 12

static var _all_formations: Array[Dictionary] = []


static func _ensure_init() -> void:
	if not _all_formations.is_empty():
		return
	var P := CharacterEnums.PlayerPosition
	_all_formations = [
		{
			"id": "7_231", "name": "2-3-1 Control",
			"slots": [
				_s("GK", P.GK, 0.50, 0.90),
				_s("LD", P.DEF, 0.28, 0.65),
				_s("RD", P.DEF, 0.72, 0.65),
				_s("LM", P.MID, 0.17, 0.40),
				_s("CM", P.MID, 0.50, 0.43),
				_s("RM", P.MID, 0.83, 0.40),
				_s("ST", P.ATT, 0.50, 0.16),
			],
		},
		{
			"id": "7_321", "name": "3-2-1 Christmas Tree",
			"slots": [
				_s("GK", P.GK, 0.50, 0.90),
				_s("LD", P.DEF, 0.18, 0.65),
				_s("CD", P.DEF, 0.50, 0.67),
				_s("RD", P.DEF, 0.82, 0.65),
				_s("LCM", P.MID, 0.30, 0.41),
				_s("RCM", P.MID, 0.70, 0.41),
				_s("ST", P.ATT, 0.50, 0.16),
			],
		},
		{
			"id": "7_222", "name": "2-2-2 Twin Strikers",
			"slots": [
				_s("GK", P.GK, 0.50, 0.90),
				_s("LD", P.DEF, 0.28, 0.65),
				_s("RD", P.DEF, 0.72, 0.65),
				_s("LCM", P.MID, 0.28, 0.42),
				_s("RCM", P.MID, 0.72, 0.42),
				_s("LS", P.ATT, 0.30, 0.17),
				_s("RS", P.ATT, 0.70, 0.17),
			],
		},
		{
			"id": "7_312", "name": "3-1-2 Counter",
			"slots": [
				_s("GK", P.GK, 0.50, 0.90),
				_s("LD", P.DEF, 0.18, 0.65),
				_s("CD", P.DEF, 0.50, 0.67),
				_s("RD", P.DEF, 0.82, 0.65),
				_s("CM", P.MID, 0.50, 0.42),
				_s("LS", P.ATT, 0.30, 0.17),
				_s("RS", P.ATT, 0.70, 0.17),
			],
		},
		{
			"id": "7_132", "name": "1-3-2 All-Out Blitz",
			"slots": [
				_s("GK", P.GK, 0.50, 0.90),
				_s("CB", P.DEF, 0.50, 0.66),
				_s("LM", P.MID, 0.17, 0.42),
				_s("CM", P.MID, 0.50, 0.45),
				_s("RM", P.MID, 0.83, 0.42),
				_s("LS", P.ATT, 0.31, 0.17),
				_s("RS", P.ATT, 0.69, 0.17),
			],
		},
	]


static func _s(label: String, pos: int, x: float, y: float) -> Dictionary:
	return {"label": label, "position": pos, "normalized_pos": Vector2(x, y)}


static func get_formations() -> Array[Dictionary]:
	_ensure_init()
	return _all_formations


static func get_formation_or_default(formation_id: String) -> Dictionary:
	_ensure_init()
	for f in _all_formations:
		if str(f["id"]) == formation_id:
			return f
	return _all_formations[0]
