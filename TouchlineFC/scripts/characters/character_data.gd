class_name CharacterData
extends Resource

## Full data record for a generated footballer (reusable across preview, cards, squad, and match).

@export var player_id: String = "PLR-0001"
@export var seed_val: int = 0
@export var display_name: String = "Gabriel Silva"
@export var nationality: String = "Brazil"
@export var nationality_code: String = "BRA"
@export var position: int = CharacterEnums.PlayerPosition.MID
@export var rarity: int = CharacterEnums.PlayerRarity.COMMON
@export var age: int = 22

@export var overall: int = 70
# Outfield: PAC / SHO / PAS / DRI / DEF / PHY
# Goalkeeper: DIV / HAN / KIC / REF / SPD / POS (mapped to the same 6 slots)
@export var pace: int = 70
@export var shooting: int = 68
@export var passing: int = 72
@export var dribbling: int = 71
@export var defending: int = 62
@export var physical: int = 67
@export var level: int = 1
## Permanent, non-changeable play style assigned when the player card is generated.
var role_style: int = PlayerRoleCatalog.Style.BOX_TO_BOX

@export var appearance: AppearanceConfig = AppearanceConfig.new()

# Goalkeeper-friendly aliases (FIFA-style DIV, HAN, KIC, REF, SPD, POS)
var diving: int:
	get: return pace
var handling: int:
	get: return shooting
var kicking: int:
	get: return passing
var reflexes: int:
	get: return dribbling
var gk_speed: int:
	get: return defending
var positioning: int:
	get: return physical


func get_training_cost_multiplier() -> float:
	if age <= 21:
		return 0.70
	if age >= 29:
		return 1.25
	return 1.0


func get_age_growth_label() -> String:
	if age <= 21:
		return "Prospect (-30% train cost)"
	if age >= 29:
		return "Veteran (+25% train cost)"
	return "Prime"


func get_display_stats() -> Array[Dictionary]:
	if position == CharacterEnums.PlayerPosition.GK:
		return [
			{"label": "DIV", "value": diving},
			{"label": "HAN", "value": handling},
			{"label": "KIC", "value": kicking},
			{"label": "REF", "value": reflexes},
			{"label": "SPD", "value": gk_speed},
			{"label": "POS", "value": positioning},
		]
	return [
		{"label": "PAC", "value": pace},
		{"label": "SHO", "value": shooting},
		{"label": "PAS", "value": passing},
		{"label": "DRI", "value": dribbling},
		{"label": "DEF", "value": defending},
		{"label": "PHY", "value": physical},
	]


func recalculate_overall() -> void:
	var weighted: float = 0.0
	match position:
		CharacterEnums.PlayerPosition.GK:
			weighted = diving * 0.22 + handling * 0.20 + kicking * 0.10 + reflexes * 0.24 + gk_speed * 0.04 + positioning * 0.20
		CharacterEnums.PlayerPosition.DEF:
			weighted = pace * 0.14 + shooting * 0.04 + passing * 0.14 + dribbling * 0.10 + defending * 0.34 + physical * 0.24
		CharacterEnums.PlayerPosition.MID:
			weighted = pace * 0.14 + shooting * 0.12 + passing * 0.28 + dribbling * 0.24 + defending * 0.12 + physical * 0.10
		CharacterEnums.PlayerPosition.ATT:
			weighted = pace * 0.22 + shooting * 0.30 + passing * 0.12 + dribbling * 0.24 + defending * 0.02 + physical * 0.10
		_:
			weighted = float(pace + shooting + passing + dribbling + defending + physical) / 6.0
	overall = clampi(int(roundf(weighted)), 40, 99)


func apply_level_boost(target_level: int) -> void:
	var clamped: int = clampi(target_level, 1, 10)
	var delta: int = clamped - level
	if delta == 0:
		return
	level = clamped
	pace = clampi(pace + delta, 40, 99)
	shooting = clampi(shooting + delta, 40, 99)
	passing = clampi(passing + delta, 40, 99)
	dribbling = clampi(dribbling + delta, 40, 99)
	defending = clampi(defending + delta, 40, 99)
	physical = clampi(physical + delta, 40, 99)
	recalculate_overall()
