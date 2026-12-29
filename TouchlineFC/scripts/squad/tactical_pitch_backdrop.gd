@tool
class_name TacticalPitchBackdrop
extends Control

## @tool mowed 16-bit turf pitch backdrop for Squad & tactics.
## Renders live inside the Godot Editor viewport!

@export var turf_color_a: Color = Color.html("#1F5A36"):
	set(v):
		turf_color_a = v
		queue_redraw()
@export var turf_color_b: Color = Color.html("#24663E"):
	set(v):
		turf_color_b = v
		queue_redraw()
@export var chalk_color: Color = Color(0.94, 0.96, 0.94, 0.34):
	set(v):
		chalk_color = v
		queue_redraw()
@export var stripes: int = 10:
	set(v):
		stripes = maxi(2, v)
		queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x < 64.0 or sz.y < 64.0:
		return
	var sh: float = sz.y / float(stripes)
	for i in range(stripes):
		draw_rect(Rect2(0.0, float(i) * sh, sz.x, sh + 1.0), turf_color_a if i % 2 == 0 else turf_color_b)
	var pad: float = 10.0
	draw_rect(Rect2(pad, pad, sz.x - pad * 2.0, sz.y - pad * 2.0), chalk_color, false, 2.0)
	draw_line(Vector2(pad, sz.y * 0.5), Vector2(sz.x - pad, sz.y * 0.5), chalk_color, 2.0)
	draw_arc(sz * 0.5, minf(sz.x, sz.y) * 0.14, 0.0, TAU, 36, chalk_color, 2.0)
	draw_circle(sz * 0.5, 3.0, chalk_color)
	var box_w: float = sz.x * 0.44
	var box_h: float = sz.y * 0.16
	var box_x: float = (sz.x - box_w) * 0.5
	draw_rect(Rect2(box_x, pad, box_w, box_h), chalk_color, false, 2.0)
	draw_rect(Rect2(box_x, sz.y - pad - box_h, box_w, box_h), chalk_color, false, 2.0)
