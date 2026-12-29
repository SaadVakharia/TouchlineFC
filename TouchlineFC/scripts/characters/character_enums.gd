class_name CharacterEnums
extends RefCounted

enum PlayerPosition {
	GK = 0,
	DEF = 1,
	MID = 2,
	ATT = 3,
}

enum PlayerRarity {
	COMMON = 0,
	RARE = 1,
	EPIC = 2,
	LEGENDARY = 3,
}

enum BodyBuild {
	LEAN = 0,
	ATHLETIC = 1,
	STOCKY = 2,
	TALL = 3,
}

enum CharacterScaleMode {
	CARD48 = 0,
	PITCH24 = 1,
}


static func position_to_str(pos: int) -> String:
	match pos:
		PlayerPosition.GK: return "GK"
		PlayerPosition.DEF: return "DEF"
		PlayerPosition.MID: return "MID"
		PlayerPosition.ATT: return "ATT"
		_: return "MID"


static func parse_position(text: String) -> int:
	match text.strip_edges().to_upper():
		"GK": return PlayerPosition.GK
		"DEF": return PlayerPosition.DEF
		"MID": return PlayerPosition.MID
		"ATT": return PlayerPosition.ATT
		_: return PlayerPosition.MID


static func rarity_to_str(rarity: int) -> String:
	match rarity:
		PlayerRarity.COMMON: return "Common"
		PlayerRarity.RARE: return "Rare"
		PlayerRarity.EPIC: return "Epic"
		PlayerRarity.LEGENDARY: return "Legendary"
		_: return "Common"


static func parse_rarity(text: String) -> int:
	match text.strip_edges().to_lower():
		"common": return PlayerRarity.COMMON
		"rare": return PlayerRarity.RARE
		"epic": return PlayerRarity.EPIC
		"legendary": return PlayerRarity.LEGENDARY
		_: return PlayerRarity.COMMON


static func build_to_str(build: int) -> String:
	match build:
		BodyBuild.LEAN: return "Lean"
		BodyBuild.ATHLETIC: return "Athletic"
		BodyBuild.STOCKY: return "Stocky"
		BodyBuild.TALL: return "Tall"
		_: return "Athletic"


static func parse_build(text: String) -> int:
	match text.strip_edges().to_lower():
		"lean": return BodyBuild.LEAN
		"athletic": return BodyBuild.ATHLETIC
		"stocky": return BodyBuild.STOCKY
		"tall": return BodyBuild.TALL
		_: return BodyBuild.ATHLETIC
