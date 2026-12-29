@tool
class_name InfoBadge
extends MarginContainer

## Reusable (i) hover info badge with a structured opaque BBCode tooltip card.
## Scene: res://scenes/components/InfoBadge.tscn

@export var info_title: String = "Info"
@export_multiline var info_body: String = "Hover details appear here."


func _ready() -> void:
	tooltip_text = "%s\n%s" % [info_title, info_body]


func setup(p_title: String, p_body: String) -> void:
	info_title = p_title
	info_body = p_body
	tooltip_text = "%s\n%s" % [info_title, info_body]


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
	title_lbl.add_theme_font_size_override("font_size", 17)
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
