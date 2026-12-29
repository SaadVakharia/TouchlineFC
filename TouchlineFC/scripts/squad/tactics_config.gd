class_name TacticsConfig
extends RefCounted

## Deep anti-meta OSM tactics configuration.
## Every lever carries a real simulation counter and physical trade-off.

enum PlayStyle {
	PASSING_GAME = 0,
	COUNTER_ATTACK = 1,
	WING_PLAY = 2,
	LONG_BALL = 3,
	SHOOT_ON_SIGHT = 4,
}

enum LineInstruction {
	HOLD_POSITION = 0,
	PUSH_FORWARD = 1,
	DROP_DEEP = 2,
}

enum MarkingStyle {
	ZONAL = 0,
	MAN_MARKING = 1,
}

enum TacklingIntensity {
	CAREFUL = 0,
	NORMAL = 1,
	AGGRESSIVE = 2,
	RECKLESS = 3,
}

enum KeeperStyle {
	BALANCED = 0,
	SHOT_STOPPER = 1,
	SWEEPER_KEEPER = 2,
	BALL_PLAYING = 3,
}

var format: int = 7
var formation_id: String = "7_231"
var style: int = PlayStyle.PASSING_GAME
var attack_line: int = LineInstruction.HOLD_POSITION
var midfield_line: int = LineInstruction.HOLD_POSITION
var defense_line: int = LineInstruction.HOLD_POSITION
var marking: int = MarkingStyle.ZONAL
var tackling: int = TacklingIntensity.NORMAL
var keeper_style: int = KeeperStyle.BALANCED
var pressing: int = 55
var mentality: int = 55
var tempo: int = 55


func evaluate_trade_offs() -> Dictionary:
	var strong: String = "Balanced shapes"
	var vuln: String = "Specialized counters"
	match style:
		PlayStyle.PASSING_GAME:
			strong = "Deep blocks and long ball"
			vuln = "High-press counter attack"
		PlayStyle.COUNTER_ATTACK:
			strong = "All-out attack and wing play"
			vuln = "Patient passing mid-blocks"
		PlayStyle.WING_PLAY:
			strong = "Narrow central formations"
			vuln = "Compact passing midfield"
		PlayStyle.LONG_BALL:
			strong = "High pressing traps"
			vuln = "Deep zonal marking and tall defenders"
		PlayStyle.SHOOT_ON_SIGHT:
			strong = "Weak keepers and low-block congestion"
			vuln = "Counter attack off rebounds"

	var line_effort: int = (
		(3 if attack_line == LineInstruction.DROP_DEEP else 0) +
		(4 if midfield_line == LineInstruction.PUSH_FORWARD else 0) +
		(5 if defense_line == LineInstruction.PUSH_FORWARD else 0)
	)
	var stamina_drain: int = clampi(12 + int(pressing * 0.16 + tempo * 0.10) + line_effort, 10, 42)

	var card_risk: String = "Balanced"
	match tackling:
		TacklingIntensity.CAREFUL: card_risk = "Very low foul & card risk"
		TacklingIntensity.NORMAL: card_risk = "Balanced tackle vs. foul rate"
		TacklingIntensity.AGGRESSIVE: card_risk = "High foul risk vs. strict referees (3–5)"
		TacklingIntensity.RECKLESS: card_risk = "Severe red-card & penalty risk"

	var note: String = "Balanced risk profile — scout your opponent to fine-tune counters"
	if pressing >= 78 and tempo >= 75:
		note = "Heavy stamina drain — expect second-half fatigue and rotate bench tomorrow"
	elif mentality >= 78 and defense_line == LineInstruction.PUSH_FORWARD:
		note = "Very high defensive line — strongly exposed to Counter Attack & Long Ball"
	elif marking == MarkingStyle.MAN_MARKING and pressing >= 70:
		note = "Tight Man Marking shuts down star attackers but opens gaps vs. Passing Game"
	elif mentality <= 28 and pressing <= 30:
		note = "Ultra-conservative low block — concedes possession and limits shot volume"

	return {
		"strong_against": strong,
		"vulnerable_to": vuln,
		"stamina_drain": stamina_drain,
		"card_risk": card_risk,
		"balance_note": note,
	}


static func get_style_matchup_modifier(mine: int, theirs: int) -> float:
	if mine == PlayStyle.PASSING_GAME and theirs == PlayStyle.LONG_BALL: return 1.08
	if mine == PlayStyle.COUNTER_ATTACK and theirs == PlayStyle.WING_PLAY: return 1.08
	if mine == PlayStyle.WING_PLAY and theirs == PlayStyle.SHOOT_ON_SIGHT: return 1.06
	if mine == PlayStyle.LONG_BALL and theirs == PlayStyle.PASSING_GAME: return 0.94
	if mine == PlayStyle.PASSING_GAME and theirs == PlayStyle.COUNTER_ATTACK: return 0.95
	if mine == PlayStyle.COUNTER_ATTACK and theirs == PlayStyle.PASSING_GAME: return 1.05
	return 1.0


static func style_label(s: int) -> String:
	match s:
		PlayStyle.PASSING_GAME: return "Passing"
		PlayStyle.COUNTER_ATTACK: return "Counter"
		PlayStyle.WING_PLAY: return "Wing"
		PlayStyle.LONG_BALL: return "Long ball"
		PlayStyle.SHOOT_ON_SIGHT: return "Shoot"
		_: return "Passing"


static func tackling_label(t: int) -> String:
	match t:
		TacklingIntensity.CAREFUL: return "Careful"
		TacklingIntensity.NORMAL: return "Normal"
		TacklingIntensity.AGGRESSIVE: return "Aggressive"
		TacklingIntensity.RECKLESS: return "Reckless"
		_: return "Normal"


static func line_label(l: int) -> String:
	match l:
		LineInstruction.PUSH_FORWARD: return "Push"
		LineInstruction.DROP_DEEP: return "Drop"
		_: return "Hold"


func to_dict() -> Dictionary:
	return {
		"Format": format,
		"FormationId": formation_id,
		"Style": style,
		"AttackLine": attack_line,
		"MidfieldLine": midfield_line,
		"DefenseLine": defense_line,
		"Marking": marking,
		"Tackling": tackling,
		"KeeperStyle": keeper_style,
		"Pressing": pressing,
		"Mentality": mentality,
		"Tempo": tempo,
	}


static func from_dict(d: Dictionary) -> TacticsConfig:
	var t := TacticsConfig.new()
	t.format = 7
	t.formation_id = str(d.get("FormationId", "7_231"))
	t.style = int(d.get("Style", PlayStyle.PASSING_GAME))
	t.attack_line = int(d.get("AttackLine", LineInstruction.HOLD_POSITION))
	t.midfield_line = int(d.get("MidfieldLine", LineInstruction.HOLD_POSITION))
	t.defense_line = int(d.get("DefenseLine", LineInstruction.HOLD_POSITION))
	t.marking = int(d.get("Marking", MarkingStyle.ZONAL))
	t.tackling = int(d.get("Tackling", TacklingIntensity.NORMAL))
	t.keeper_style = int(d.get("KeeperStyle", KeeperStyle.BALANCED))
	t.pressing = int(d.get("Pressing", 55))
	t.mentality = int(d.get("Mentality", 55))
	t.tempo = int(d.get("Tempo", 55))
	return t
