@tool
class_name InfoBadge
extends MarginContainer

## Reusable (i) info badge: hover tooltip on desktop AND tap-to-open modal card on mobile/Web.
## Scene: res://scenes/components/InfoBadge.tscn

@export var info_title: String = "Info"
@export_multiline var info_body: String = "Hover details appear here."

var _press_pos: Vector2 = Vector2.ZERO
var _press_active: bool = false

static var _active_layer: CanvasLayer = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "%s\n%s" % [info_title, info_body]


func setup(p_title: String, p_body: String) -> void:
	info_title = p_title
	info_body = p_body
	tooltip_text = "%s\n%s" % [info_title, info_body]


func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press_active = true
			_press_pos = mb.global_position
		elif _press_active:
			_press_active = false
			if mb.global_position.distance_to(_press_pos) < 14.0:
				var am: Node = get_node_or_null("/root/AudioManager")
				if am != null:
					am.call("play_click")
				open_modal()


func open_modal() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	_close_active_modal()

	var layer := CanvasLayer.new()
	layer.layer = 95
	tree.root.add_child(layer)
	_active_layer = layer

	var root_ctrl := Control.new()
	root_ctrl.anchor_right = 1.0
	root_ctrl.anchor_bottom = 1.0
	layer.add_child(root_ctrl)

	var backdrop := ColorRect.new()
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.color = Color(0.03, 0.04, 0.035, 0.72)
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_close_active_modal()
	)
	root_ctrl.add_child(backdrop)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(center)

	var vp_sz: Vector2 = tree.root.get_visible_rect().size
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(440.0, maxf(260.0, vp_sz.x - 40.0)), 0.0)
	card.theme_type_variation = &"ModalPanel"
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)

	var title_lbl := Label.new()
	title_lbl.text = info_title
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", UiTheme.ACCENT)
	head.add_child(title_lbl)

	var x_btn := Button.new()
	x_btn.text = "X"
	x_btn.custom_minimum_size = Vector2(38, 38)
	x_btn.theme_type_variation = &"SecondaryButton"
	x_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x_btn.pressed.connect(_close_active_modal)
	head.add_child(x_btn)

	vbox.add_child(UiTheme.make_chalk_rule(UiTheme.HAIRLINE_STRONG))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, minf(220.0, maxf(80.0, vp_sz.y - 190.0)))
	vbox.add_child(scroll)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 17)
	body.add_theme_color_override("default_color", UiTheme.TEXT_PRIMARY)
	body.text = info_body
	scroll.add_child(body)

	var ok_btn := Button.new()
	ok_btn.text = "Got it"
	ok_btn.custom_minimum_size = Vector2(0, 42)
	ok_btn.theme_type_variation = &"PrimaryButton"
	ok_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ok_btn.pressed.connect(_close_active_modal)
	vbox.add_child(ok_btn)


static func _close_active_modal() -> void:
	if _active_layer != null and is_instance_valid(_active_layer):
		_active_layer.queue_free()
	_active_layer = null


func _make_custom_tooltip(for_text: String) -> Object:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(272, 0)
	panel.theme_type_variation = &"TooltipPanel"

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var parts: PackedStringArray = for_text.split("\n", true, 1)
	var title_lbl := Label.new()
	title_lbl.text = parts[0] if parts.size() > 0 else info_title
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", UiTheme.ACCENT)
	vbox.add_child(title_lbl)

	var rule := ColorRect.new()
	rule.color = UiTheme.HAIRLINE_STRONG
	rule.custom_minimum_size = Vector2(0, 1)
	vbox.add_child(rule)

	if parts.size() > 1 and not parts[1].is_empty():
		var body := RichTextLabel.new()
		body.bbcode_enabled = true
		body.fit_content = true
		body.scroll_active = false
		body.custom_minimum_size = Vector2(248, 0)
		body.add_theme_font_size_override("normal_font_size", 15)
		body.add_theme_color_override("default_color", UiTheme.TEXT_PRIMARY)
		body.text = parts[1]
		vbox.add_child(body)

	return panel
