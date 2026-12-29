class_name ClubDesignerModal
extends Control

## Club Identity & Kit Designer modal: customize Club Name, Team Crest/Badge,
## uniform Home Outfield Kit (pattern + colors), and GK Kit.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"

var _draft: Dictionary = {}
var _sample_outfield_base: AppearanceConfig
var _sample_gk_base: AppearanceConfig

var _preview_badge: ClubBadgeControl
var _preview_club_title: Label
var _preview_outfield: CharacterRenderer
var _preview_gk: CharacterRenderer
var _name_edit: LineEdit

var _pattern_btns: Dictionary = {}
var _shape_btns: Dictionary = {}
var _emblem_btns: Dictionary = {}


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	z_index = 65
	visible = false

	var gen := CharacterGenerator.new()
	_sample_outfield_base = gen.generate_by_id("FC-0007", CharacterEnums.PlayerPosition.ATT, CharacterEnums.PlayerRarity.RARE).appearance
	_sample_gk_base = gen.generate_by_id("FC-0002", CharacterEnums.PlayerPosition.GK, CharacterEnums.PlayerRarity.RARE).appearance
	_build_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			visible = false
			accept_event()


func open() -> void:
	_draft = ClubIdentity.data.duplicate(true)
	_name_edit.text = str(_draft.get("ClubName", "Touchline FC"))
	_refresh_preview()
	visible = true


func _build_layout() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.035, 0.80)
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				visible = false
	)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(880, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 16, 22, 18, UiTheme.HAIRLINE_STRONG, 1))
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root.add_child(hdr)

	var title := Label.new()
	title.text = "Club identity & kit designer"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_display_font(title, 28)
	title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X Close"
	close_btn.custom_minimum_size = Vector2(88, 34)
	UiTheme.style_secondary_button(close_btn, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 18)
	root.add_child(split)

	var left_card := PanelContainer.new()
	left_card.custom_minimum_size = Vector2(290, 0)
	left_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 12, 14, 16, UiTheme.HAIRLINE, 1))
	split.add_child(left_card)

	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 10)
	left_card.add_child(lv)

	var badge_center := CenterContainer.new()
	_preview_badge = ClubBadgeControl.new()
	_preview_badge.custom_minimum_size = Vector2(96, 96)
	badge_center.add_child(_preview_badge)
	lv.add_child(badge_center)

	_preview_club_title = Label.new()
	_preview_club_title.text = "Touchline FC"
	_preview_club_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_display_font(_preview_club_title, 26)
	_preview_club_title.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	lv.add_child(_preview_club_title)

	var sub_note := Label.new()
	sub_note.text = "Live Matchday uniform"
	sub_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_note.add_theme_font_size_override("font_size", 13)
	sub_note.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	lv.add_child(sub_note)

	var renderer_scene: PackedScene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	var kit_row := HBoxContainer.new()
	kit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	kit_row.add_theme_constant_override("separation", 8)
	lv.add_child(kit_row)

	var out_res: Dictionary = _build_kit_preview_box(renderer_scene, "Outfield")
	_preview_outfield = out_res["renderer"] as CharacterRenderer
	kit_row.add_child(out_res["box"] as Control)
	var gk_res: Dictionary = _build_kit_preview_box(renderer_scene, "Keeper")
	_preview_gk = gk_res["renderer"] as CharacterRenderer
	kit_row.add_child(gk_res["box"] as Control)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	scroll.add_child(rv)

	rv.add_child(_make_sec_label("Club name"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 20
	_name_edit.placeholder_text = "Touchline FC"
	_name_edit.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_input(_name_edit, 36)
	_name_edit.text_changed.connect(func(txt: String) -> void:
		_draft["ClubName"] = txt
		_preview_club_title.text = "Touchline FC" if txt.strip_edges().is_empty() else txt
	)
	rv.add_child(_name_edit)

	rv.add_child(_make_sec_label("Jersey pattern"))
	var pat_flow := HFlowContainer.new()
	pat_flow.add_theme_constant_override("h_separation", 6)
	pat_flow.add_theme_constant_override("v_separation", 6)
	rv.add_child(pat_flow)
	for entry in ClubIdentity.KIT_PATTERNS:
		var pid: String = str(entry[0])
		var plbl: String = str(entry[1])
		var b := Button.new()
		b.text = plbl
		b.custom_minimum_size = Vector2(68, 30)
		b.pressed.connect(func() -> void: _draft["KitPatternId"] = pid; _refresh_preview())
		_pattern_btns[pid] = b
		pat_flow.add_child(b)

	rv.add_child(_make_swatch_row("Jersey primary", func(hex: String) -> void: _draft["KitPrimaryHex"] = hex; _refresh_preview()))
	rv.add_child(_make_swatch_row("Pattern / trim", func(hex: String) -> void: _draft["KitSecondaryHex"] = hex; _refresh_preview()))
	rv.add_child(_make_swatch_row("Shorts color", func(hex: String) -> void: _draft["ShortsHex"] = hex; _refresh_preview()))
	rv.add_child(_make_swatch_row("Socks color", func(hex: String) -> void: _draft["SocksHex"] = hex; _refresh_preview()))
	rv.add_child(_make_swatch_row("Keeper jersey", func(hex: String) -> void: _draft["GkPrimaryHex"] = hex; _draft["GkSocksHex"] = hex; _refresh_preview()))

	rv.add_child(UiTheme.make_chalk_rule())

	rv.add_child(_make_sec_label("Badge shape"))
	var sh_flow := HFlowContainer.new()
	sh_flow.add_theme_constant_override("h_separation", 6)
	sh_flow.add_theme_constant_override("v_separation", 6)
	rv.add_child(sh_flow)
	for sh in range(ClubIdentity.BADGE_SHAPE_NAMES.size()):
		var b := Button.new()
		b.text = ClubIdentity.BADGE_SHAPE_NAMES[sh]
		b.custom_minimum_size = Vector2(68, 30)
		b.pressed.connect(func() -> void: _draft["BadgeShape"] = sh; _refresh_preview())
		_shape_btns[sh] = b
		sh_flow.add_child(b)

	rv.add_child(_make_sec_label("Badge emblem"))
	var em_flow := HFlowContainer.new()
	em_flow.add_theme_constant_override("h_separation", 6)
	em_flow.add_theme_constant_override("v_separation", 6)
	rv.add_child(em_flow)
	for em in range(ClubIdentity.BADGE_EMBLEM_NAMES.size()):
		var b := Button.new()
		b.text = ClubIdentity.BADGE_EMBLEM_NAMES[em]
		b.custom_minimum_size = Vector2(68, 30)
		b.pressed.connect(func() -> void: _draft["BadgeEmblem"] = em; _refresh_preview())
		_emblem_btns[em] = b
		em_flow.add_child(b)

	rv.add_child(_make_swatch_row("Badge primary", func(hex: String) -> void: _draft["BadgePrimaryHex"] = hex; _refresh_preview()))
	rv.add_child(_make_swatch_row("Badge trim", func(hex: String) -> void: _draft["BadgeSecondaryHex"] = hex; _refresh_preview()))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(110, 40)
	UiTheme.style_secondary_button(cancel_btn, 40)
	cancel_btn.pressed.connect(func() -> void: visible = false)
	footer.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.text = "Save club kit & badge"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_primary_button(save_btn, 40)
	save_btn.pressed.connect(func() -> void:
		ClubIdentity.update_and_save(_draft)
		visible = false
	)
	footer.add_child(save_btn)


static func _build_kit_preview_box(renderer_scene: PackedScene, caption: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(120, 148)
	frame.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.TURF_BG, 10, 2, 2, UiTheme.TURF_LINE, 1))
	var vpc := SubViewportContainer.new()
	vpc.custom_minimum_size = Vector2(116, 144)
	vpc.stretch = false
	vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var vp := SubViewport.new()
	vp.size = Vector2i(116, 144)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	var rend := renderer_scene.instantiate() as CharacterRenderer
	rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
	rend.position = Vector2(58, 134)
	rend.scale = Vector2(2.7, 2.7)
	rend.enable_idle_animation = true
	vp.add_child(rend)
	vpc.add_child(vp)
	frame.add_child(vpc)
	box.add_child(frame)

	var lbl := Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	box.add_child(lbl)
	return {"box": box, "renderer": rend}


static func _make_sec_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY)
	return l


static func _make_swatch_row(label_text: String, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(112, 0)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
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
		sb.border_width_top = 1
		sb.border_width_bottom = 1
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.corner_radius_top_left = 5
		sb.corner_radius_top_right = 5
		sb.corner_radius_bottom_left = 5
		sb.corner_radius_bottom_right = 5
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
		_style_chip(_pattern_btns[pid] as Button, str(pid) == cur_pat)
	var cur_sh: int = int(_draft.get("BadgeShape", 0))
	for sh in _shape_btns.keys():
		_style_chip(_shape_btns[sh] as Button, int(sh) == cur_sh)
	var cur_em: int = int(_draft.get("BadgeEmblem", 0))
	for em in _emblem_btns.keys():
		_style_chip(_emblem_btns[em] as Button, int(em) == cur_em)


static func _style_chip(btn: Button, active: bool) -> void:
	if active:
		UiTheme.style_primary_button(btn, 30)
	else:
		UiTheme.style_secondary_button(btn, 30)
