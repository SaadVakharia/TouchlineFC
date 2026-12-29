class_name ClubDesignerModal
extends Control

## Club Identity & Kit Designer modal backed by res://scenes/modals/ClubDesignerModal.tscn.
## Dynamic pattern/shape/emblem/palette chips populate from ClubIdentity catalogs.

var _draft: Dictionary = {}
var _sample_outfield_base: AppearanceConfig
var _sample_gk_base: AppearanceConfig

@onready var _backdrop: ColorRect = %Backdrop
@onready var _panel: PanelContainer = %Panel
@onready var _close_btn: Button = %CloseButton
@onready var _cancel_btn: Button = %CancelButton
@onready var _save_btn: Button = %SaveButton
@onready var _preview_badge: ClubBadgeControl = %PreviewBadge
@onready var _preview_club_title: Label = %PreviewClubTitle
@onready var _preview_outfield: CharacterRenderer = %PreviewOutfield
@onready var _preview_gk: CharacterRenderer = %PreviewGk
@onready var _controls_vbox: VBoxContainer = %ControlsVBox
@onready var _name_edit: LineEdit = %NameEdit

var _pattern_btns: Dictionary = {}
var _shape_btns: Dictionary = {}
var _emblem_btns: Dictionary = {}


func _ready() -> void:
	var gen := CharacterGenerator.new()
	_sample_outfield_base = gen.generate_by_id("FC-0007", CharacterEnums.PlayerPosition.ATT, CharacterEnums.PlayerRarity.RARE).appearance
	_sample_gk_base = gen.generate_by_id("FC-0002", CharacterEnums.PlayerPosition.GK, CharacterEnums.PlayerRarity.RARE).appearance

	_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				visible = false
	)
	_close_btn.pressed.connect(func() -> void: visible = false)
	_cancel_btn.pressed.connect(func() -> void: visible = false)
	_save_btn.pressed.connect(func() -> void:
		ClubIdentity.update_and_save(_draft)
		visible = false
	)
	_name_edit.text_changed.connect(func(txt: String) -> void:
		_draft["ClubName"] = txt
		_preview_club_title.text = "Touchline FC" if txt.strip_edges().is_empty() else txt
	)
	_build_dynamic_controls()
	resized.connect(_fit_panel)
	_fit_panel.call_deferred()


func _fit_panel() -> void:
	if _panel == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	_panel.custom_minimum_size = Vector2(minf(960.0, vp.x - 40.0), minf(560.0, vp.y - 44.0))


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			visible = false
			accept_event()


func open() -> void:
	_draft = ClubIdentity.data.duplicate(true)
	_name_edit.text = str(_draft.get("ClubName", "Touchline FC"))
	_fit_panel()
	_refresh_preview()
	visible = true


func _build_dynamic_controls() -> void:
	_controls_vbox.add_child(_make_sec_label("Jersey pattern"))
	var pat_flow := HFlowContainer.new()
	pat_flow.add_theme_constant_override("h_separation", 6)
	pat_flow.add_theme_constant_override("v_separation", 6)
	_controls_vbox.add_child(pat_flow)
	for entry in ClubIdentity.KIT_PATTERNS:
		var pid: String = str(entry[0])
		var plbl: String = str(entry[1])
		var b := Button.new()
		b.text = plbl
		b.custom_minimum_size = Vector2(68, 30)
		b.pressed.connect(func() -> void: _draft["KitPatternId"] = pid; _refresh_preview())
		_pattern_btns[pid] = b
		pat_flow.add_child(b)

	_controls_vbox.add_child(_make_swatch_row("Jersey primary", func(hex: String) -> void: _draft["KitPrimaryHex"] = hex; _refresh_preview()))
	_controls_vbox.add_child(_make_swatch_row("Pattern / trim", func(hex: String) -> void: _draft["KitSecondaryHex"] = hex; _refresh_preview()))
	_controls_vbox.add_child(_make_swatch_row("Shorts color", func(hex: String) -> void: _draft["ShortsHex"] = hex; _refresh_preview()))
	_controls_vbox.add_child(_make_swatch_row("Socks color", func(hex: String) -> void: _draft["SocksHex"] = hex; _refresh_preview()))
	_controls_vbox.add_child(_make_swatch_row("Keeper jersey", func(hex: String) -> void: _draft["GkPrimaryHex"] = hex; _draft["GkSocksHex"] = hex; _refresh_preview()))

	_controls_vbox.add_child(UiTheme.make_chalk_rule())

	_controls_vbox.add_child(_make_sec_label("Badge shape"))
	var sh_flow := HFlowContainer.new()
	sh_flow.add_theme_constant_override("h_separation", 6)
	sh_flow.add_theme_constant_override("v_separation", 6)
	_controls_vbox.add_child(sh_flow)
	for sh in range(ClubIdentity.BADGE_SHAPE_NAMES.size()):
		var b := Button.new()
		b.text = ClubIdentity.BADGE_SHAPE_NAMES[sh]
		b.custom_minimum_size = Vector2(68, 30)
		b.pressed.connect(func() -> void: _draft["BadgeShape"] = sh; _refresh_preview())
		_shape_btns[sh] = b
		sh_flow.add_child(b)

	_controls_vbox.add_child(_make_sec_label("Badge emblem"))
	var em_flow := HFlowContainer.new()
	em_flow.add_theme_constant_override("h_separation", 6)
	em_flow.add_theme_constant_override("v_separation", 6)
	_controls_vbox.add_child(em_flow)
	for em in range(ClubIdentity.BADGE_EMBLEM_NAMES.size()):
		var b := Button.new()
		b.text = ClubIdentity.BADGE_EMBLEM_NAMES[em]
		b.custom_minimum_size = Vector2(68, 30)
		b.pressed.connect(func() -> void: _draft["BadgeEmblem"] = em; _refresh_preview())
		_emblem_btns[em] = b
		em_flow.add_child(b)

	_controls_vbox.add_child(_make_swatch_row("Badge primary", func(hex: String) -> void: _draft["BadgePrimaryHex"] = hex; _refresh_preview()))
	_controls_vbox.add_child(_make_swatch_row("Badge trim", func(hex: String) -> void: _draft["BadgeSecondaryHex"] = hex; _refresh_preview()))
	var bot_pad := Control.new()
	bot_pad.custom_minimum_size = Vector2(0, 8)
	_controls_vbox.add_child(bot_pad)


static func _make_sec_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	return l


static func _make_swatch_row(label_text: String, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(112, 0)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	row.add_child(lbl)

	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 4)
	row.add_child(swatches)

	for hex in ClubIdentity.KIT_PALETTE:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(24, 24)
		sw.tooltip_text = hex
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.html(hex)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.28)
		sb.border_width_top = 1; sb.border_width_bottom = 1; sb.border_width_left = 1; sb.border_width_right = 1
		sb.corner_radius_top_left = 5; sb.corner_radius_top_right = 5; sb.corner_radius_bottom_left = 5; sb.corner_radius_bottom_right = 5
		sw.add_theme_stylebox_override("normal", sb)
		sw.add_theme_stylebox_override("hover", sb)
		sw.add_theme_stylebox_override("pressed", sb)
		sw.pressed.connect(func() -> void: on_pick.call(hex))
		swatches.add_child(sw)
	return row


func _refresh_preview() -> void:
	_preview_badge.apply_from_club(_draft)
	var cn: String = str(_draft.get("ClubName", "Touchline FC")).strip_edges()
	_preview_club_title.text = "Touchline FC" if cn.is_empty() else cn

	var out_kit: AppearanceConfig = AppearanceConfig.from_dict(_sample_outfield_base.to_dict())
	out_kit.jersey_pattern_id = str(_draft.get("KitPatternId", "stripes"))
	out_kit.collar_id = "crew"
	out_kit.jersey_primary_hex = str(_draft.get("KitPrimaryHex", "#1FA968"))
	out_kit.jersey_secondary_hex = str(_draft.get("KitSecondaryHex", "#F8FAFC"))
	out_kit.shorts_color_hex = str(_draft.get("ShortsHex", "#0F291E"))
	out_kit.socks_color_hex = str(_draft.get("SocksHex", "#1FA968"))
	_preview_outfield.apply_appearance(out_kit)

	var gk_kit: AppearanceConfig = AppearanceConfig.from_dict(_sample_gk_base.to_dict())
	gk_kit.jersey_pattern_id = "solid"
	gk_kit.collar_id = "crew"
	gk_kit.jersey_primary_hex = str(_draft.get("GkPrimaryHex", "#F2B738"))
	gk_kit.jersey_secondary_hex = str(_draft.get("GkSecondaryHex", "#181A2E"))
	gk_kit.shorts_color_hex = str(_draft.get("GkShortsHex", "#1E293B"))
	gk_kit.socks_color_hex = str(_draft.get("GkSocksHex", "#F2B738"))
	_preview_gk.apply_appearance(gk_kit)

	var cur_pat: String = str(_draft.get("KitPatternId", "stripes"))
	for pid in _pattern_btns.keys():
		(_pattern_btns[pid] as Button).theme_type_variation = &"PrimaryButton" if str(pid) == cur_pat else &"SecondaryButton"
	var cur_sh: int = int(_draft.get("BadgeShape", 0))
	for sh in _shape_btns.keys():
		(_shape_btns[sh] as Button).theme_type_variation = &"PrimaryButton" if int(sh) == cur_sh else &"SecondaryButton"
	var cur_em: int = int(_draft.get("BadgeEmblem", 0))
	for em in _emblem_btns.keys():
		(_emblem_btns[em] as Button).theme_type_variation = &"PrimaryButton" if int(em) == cur_em else &"SecondaryButton"
