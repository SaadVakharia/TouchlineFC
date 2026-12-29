class_name AppearanceConfig
extends Resource

## Serializable appearance configuration for a single footballer.
## Stores only lightweight component IDs, colors, and proportions — never image data.

@export var skin_tone_hex: String = "#E5AC80"
@export var face_id: String = "oval"
@export var eyes_id: String = "cheerful"
@export var eyebrows_id: String = "natural"
@export var nose_id: String = "classic"
@export var mouth_id: String = "smile"

@export var hair_id: String = "short_crop"
@export var hair_color_hex: String = "#3B2A20"
@export var facial_hair_id: String = "none"

@export var build: int = CharacterEnums.BodyBuild.ATHLETIC
@export var height_scale: float = 1.0
@export var shoulder_scale: float = 1.0

@export var kit_name: String = "Cobalt Strike"
@export var jersey_pattern_id: String = "stripes"
@export var jersey_primary_hex: String = "#2563EB"
@export var jersey_secondary_hex: String = "#FFFFFF"
@export var collar_id: String = "crew"
@export var sleeves_id: String = "short"

@export var shorts_id: String = "classic"
@export var shorts_color_hex: String = "#0F172A"
@export var socks_id: String = "high"
@export var socks_color_hex: String = "#2563EB"
@export var boots_id: String = "classic"
@export var boots_color_hex: String = "#1E293B"

@export var accessory_id: String = "none"
@export var accessory_color_hex: String = "#FFFFFF"


func to_dict() -> Dictionary:
	return {
		"SkinToneHex": skin_tone_hex,
		"FaceId": face_id,
		"EyesId": eyes_id,
		"EyebrowsId": eyebrows_id,
		"NoseId": nose_id,
		"MouthId": mouth_id,
		"HairId": hair_id,
		"HairColorHex": hair_color_hex,
		"FacialHairId": facial_hair_id,
		"Build": CharacterEnums.build_to_str(build),
		"HeightScale": height_scale,
		"ShoulderScale": shoulder_scale,
		"KitName": kit_name,
		"JerseyPatternId": jersey_pattern_id,
		"JerseyPrimaryHex": jersey_primary_hex,
		"JerseySecondaryHex": jersey_secondary_hex,
		"CollarId": collar_id,
		"SleevesId": sleeves_id,
		"ShortsId": shorts_id,
		"ShortsColorHex": shorts_color_hex,
		"SocksId": socks_id,
		"SocksColorHex": socks_color_hex,
		"BootsId": boots_id,
		"BootsColorHex": boots_color_hex,
		"AccessoryId": accessory_id,
		"AccessoryColorHex": accessory_color_hex,
	}


func to_json(indented: bool = true) -> String:
	return JSON.stringify(to_dict(), "\t" if indented else "")


static func from_json(json_text: String) -> AppearanceConfig:
	var parsed: Variant = JSON.parse_string(json_text)
	if parsed is Dictionary:
		return from_dict(parsed as Dictionary)
	return AppearanceConfig.new()


static func from_dict(d: Dictionary) -> AppearanceConfig:
	var cfg := AppearanceConfig.new()
	cfg.skin_tone_hex = str(d.get("SkinToneHex", "#E5AC80"))
	cfg.face_id = str(d.get("FaceId", "oval"))
	cfg.eyes_id = str(d.get("EyesId", "cheerful"))
	cfg.eyebrows_id = str(d.get("EyebrowsId", "natural"))
	cfg.nose_id = str(d.get("NoseId", "classic"))
	cfg.mouth_id = str(d.get("MouthId", "smile"))
	cfg.hair_id = str(d.get("HairId", "short_crop"))
	cfg.hair_color_hex = str(d.get("HairColorHex", "#3B2A20"))
	cfg.facial_hair_id = str(d.get("FacialHairId", "none"))
	cfg.build = CharacterEnums.parse_build(str(d.get("Build", "Athletic")))
	cfg.height_scale = float(d.get("HeightScale", 1.0))
	cfg.shoulder_scale = float(d.get("ShoulderScale", 1.0))
	cfg.kit_name = str(d.get("KitName", "Cobalt Strike"))
	cfg.jersey_pattern_id = str(d.get("JerseyPatternId", "stripes"))
	cfg.jersey_primary_hex = str(d.get("JerseyPrimaryHex", "#2563EB"))
	cfg.jersey_secondary_hex = str(d.get("JerseySecondaryHex", "#FFFFFF"))
	cfg.collar_id = str(d.get("CollarId", "crew"))
	cfg.sleeves_id = str(d.get("SleevesId", "short"))
	cfg.shorts_id = str(d.get("ShortsId", "classic"))
	cfg.shorts_color_hex = str(d.get("ShortsColorHex", "#0F172A"))
	cfg.socks_id = str(d.get("SocksId", "high"))
	cfg.socks_color_hex = str(d.get("SocksColorHex", "#2563EB"))
	cfg.boots_id = str(d.get("BootsId", "classic"))
	cfg.boots_color_hex = str(d.get("BootsColorHex", "#1E293B"))
	cfg.accessory_id = str(d.get("AccessoryId", "none"))
	cfg.accessory_color_hex = str(d.get("AccessoryColorHex", "#FFFFFF"))
	return cfg
