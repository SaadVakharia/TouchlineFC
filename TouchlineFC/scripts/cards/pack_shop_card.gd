class_name PackShopCard
extends PanelContainer

## Editable scout pack shop card backed by res://scenes/components/PackShopCard.tscn.

signal open_requested(pack: Dictionary)

var _pack: Dictionary = {}
var _featured: bool = false
var _reduce_motion: bool = false

@onready var _pack_art: TextureRect = %PackArt
@onready var _tier_strip: ColorRect = %TierStrip
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _odds_label: Label = %OddsLabel
@onready var _open_btn: Button = %OpenButton
@onready var _anim_player: AnimationPlayer = %AnimPlayer


func _ready() -> void:
	_open_btn.pressed.connect(_on_open_pressed)
	CollectionManager.changed.connect(_refresh_affordability)


func _exit_tree() -> void:
	if CollectionManager.changed.is_connected(_refresh_affordability):
		CollectionManager.changed.disconnect(_refresh_affordability)


func setup(pack: Dictionary, featured: bool = false) -> void:
	_pack = pack
	_featured = featured
	var pack_id: String = str(pack.get("id", "bronze"))
	var tier_tint: Color = Color.html(str(pack.get("accent_hex", "#CD7F32")))

	_pack_art.texture = ResourceLoader.load("res://assets/packs/pack_%s.png" % pack_id) as Texture2D
	_tier_strip.color = tier_tint
	_title_label.text = str(pack.get("name", "Pack"))
	_subtitle_label.text = str(pack.get("subtitle", ""))

	var leg_pct: float = float(pack.get("legendary_weight", 0.0)) * 100.0
	_odds_label.text = "Common %d%% · Rare %d%% · Epic %d%% · Legendary %s%%" % [
		int(float(pack.get("common_weight", 0.0)) * 100.0),
		int(float(pack.get("rare_weight", 0.0)) * 100.0),
		int(float(pack.get("epic_weight", 0.0)) * 100.0),
		("%.1f" % leg_pct).trim_suffix(".0")
	]

	_open_btn.text = "Open · %d coins" % int(pack.get("cost_coins", 100))
	_refresh_affordability()


func _refresh_affordability() -> void:
	if _pack.is_empty():
		return
	var cost: int = int(_pack.get("cost_coins", 100))
	var can_buy: bool = CollectionManager.coins >= cost
	_open_btn.disabled = not can_buy
	_open_btn.theme_type_variation = &"PrimaryButton" if (_featured and can_buy) else &"SecondaryButton"
	_open_btn.modulate = Color.WHITE if can_buy else Color(1, 1, 1, 0.55)


func set_reduce_motion(val: bool) -> void:
	_reduce_motion = val


func _on_open_pressed() -> void:
	if not _reduce_motion and _anim_player != null:
		_anim_player.stop()
		_anim_player.play(&"open_pop")
	open_requested.emit(_pack)
