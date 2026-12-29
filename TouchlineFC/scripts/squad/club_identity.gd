extends Node

## Autoload singleton: Persistent Club Identity manager (user://fiveaside_club.json).
## Stores club name, custom badge/crest, and uniform Home & GK jersey kits (colors + patterns).

const SAVE_PATH: String = "user://fiveaside_club.json"

enum BadgeShape {
	SHIELD = 0,
	CIRCLE = 1,
	DIAMOND = 2,
	CREST = 3,
	BANNER = 4,
	HEX = 5,
}

enum BadgeEmblem {
	STAR = 0,
	BALL = 1,
	CROWN = 2,
	BOLT = 3,
	STRIPES = 4,
	CHEVRON = 5,
}

const KIT_PALETTE: Array[String] = [
	"#1FA968", "#0EA5E9", "#2563EB", "#6366F1",
	"#9333EA", "#E1424A", "#F97316", "#F2B738",
	"#F8FAFC", "#64748B", "#1E293B", "#0F291E",
]

const KIT_PATTERNS: Array[Array] = [
	["solid", "Solid"],
	["stripes", "Stripes"],
	["hoops", "Hoops"],
	["chest_band", "Band"],
	["halves", "Halves"],
	["sash", "Sash"],
	["chevron", "Chevron"],
]

const BADGE_SHAPE_NAMES: Array[String] = ["Shield", "Circle", "Diamond", "Crest", "Banner", "Hex"]
const BADGE_EMBLEM_NAMES: Array[String] = ["Star", "Ball", "Crown", "Bolt", "Stripes", "Chevron"]

signal changed

var data: Dictionary = _default_data()
var _loaded: bool = false


func _ready() -> void:
	ensure_loaded()


func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_save()


static func _default_data() -> Dictionary:
	return {
		"ClubName": "Touchline FC",
		"BadgeShape": BadgeShape.SHIELD,
		"BadgeEmblem": BadgeEmblem.STAR,
		"BadgePrimaryHex": "#1FA968",
		"BadgeSecondaryHex": "#F8FAFC",
		"KitPrimaryHex": "#1FA968",
		"KitSecondaryHex": "#F8FAFC",
		"KitPatternId": "stripes",
		"ShortsHex": "#0F291E",
		"SocksHex": "#1FA968",
		"GkPrimaryHex": "#F2B738",
		"GkSecondaryHex": "#181A2E",
		"GkShortsHex": "#1E293B",
		"GkSocksHex": "#F2B738",
	}


func update_and_save(updated: Dictionary) -> void:
	var nm: String = str(updated.get("ClubName", "Touchline FC")).strip_edges()
	if nm.is_empty():
		nm = "Touchline FC"
	if nm.length() > 20:
		nm = nm.substr(0, 20)
	updated["ClubName"] = nm
	data = updated.duplicate(true)
	save_now()
	changed.emit()


func apply_home_kit(src: AppearanceConfig, is_gk: bool) -> AppearanceConfig:
	ensure_loaded()
	var kit: AppearanceConfig = AppearanceConfig.from_dict(src.to_dict())
	kit.jersey_pattern_id = "solid" if is_gk else str(data.get("KitPatternId", "stripes"))
	kit.collar_id = "crew"
	if is_gk:
		kit.jersey_primary_hex = str(data.get("GkPrimaryHex", "#F2B738"))
		kit.jersey_secondary_hex = str(data.get("GkSecondaryHex", "#181A2E"))
		kit.shorts_color_hex = str(data.get("GkShortsHex", "#1E293B"))
		kit.socks_color_hex = str(data.get("GkSocksHex", "#F2B738"))
	else:
		kit.jersey_primary_hex = str(data.get("KitPrimaryHex", "#1FA968"))
		kit.jersey_secondary_hex = str(data.get("KitSecondaryHex", "#F8FAFC"))
		kit.shorts_color_hex = str(data.get("ShortsHex", "#0F291E"))
		kit.socks_color_hex = str(data.get("SocksHex", "#1FA968"))
	return kit


func apply_away_kit(src: AppearanceConfig, is_gk: bool, away_primary_hex: String = "#E1424A", away_pattern: String = "solid") -> AppearanceConfig:
	ensure_loaded()
	var kit: AppearanceConfig = AppearanceConfig.from_dict(src.to_dict())
	var home_col: Color = Color.html(str(data.get("KitPrimaryHex", "#1FA968")))
	var away_col: Color = Color.html(away_primary_hex)
	var dist: float = absf(home_col.r - away_col.r) + absf(home_col.g - away_col.g) + absf(home_col.b - away_col.b)
	if not is_gk and dist < 0.55:
		away_primary_hex = "#1E293B" if home_col.get_luminance() > 0.55 else "#F8FAFC"
	var away_sec_hex: String = "#181A2E" if Color.html(away_primary_hex).get_luminance() > 0.65 else "#F8FAFC"
	kit.jersey_pattern_id = "solid" if is_gk else away_pattern
	kit.collar_id = "crew"
	if is_gk:
		kit.jersey_primary_hex = "#22D3EE"
		kit.jersey_secondary_hex = "#0F172A"
		kit.shorts_color_hex = "#0F172A"
		kit.socks_color_hex = "#22D3EE"
	else:
		kit.jersey_primary_hex = away_primary_hex
		kit.jersey_secondary_hex = away_sec_hex
		kit.shorts_color_hex = "#1E293B" if away_primary_hex == "#F8FAFC" else "#2D1216"
		kit.socks_color_hex = away_primary_hex
	return kit


func save_now() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var def: Dictionary = _default_data()
		var d: Dictionary = parsed as Dictionary
		for k in d.keys():
			def[k] = d[k]
		data = def
