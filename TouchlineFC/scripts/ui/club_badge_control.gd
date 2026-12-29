@tool
class_name ClubBadgeControl
extends Control

## Crisp custom-drawn team crest / badge control (6 shapes x 6 emblems x 2 custom colors).
## @tool enabled so changes preview live right inside the Godot Editor!

@export_enum("Shield", "Circle", "Diamond", "Hex", "Banner", "Crest") var _shape: int = 0:
	set(v):
		_shape = v
		queue_redraw()
@export_enum("Star", "Ball", "Crown", "Bolt", "Stripes", "Chevron") var _emblem: int = 0:
	set(v):
		_emblem = v
		queue_redraw()
@export var _primary: Color = Color.html("#34B36E"):
	set(v):
		_primary = v
		queue_redraw()
@export var _secondary: Color = Color.html("#EEF1EF"):
	set(v):
		_secondary = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(28, 28)


func apply(shape: int, emblem: int, primary_hex: String, secondary_hex: String) -> void:
	_shape = shape
	_emblem = emblem
	_primary = Color.html(primary_hex)
	_secondary = Color.html(secondary_hex)
	queue_redraw()


func apply_from_club(data: Dictionary) -> void:
	apply(
		int(data.get("BadgeShape", 0)),
		int(data.get("BadgeEmblem", 0)),
		str(data.get("BadgePrimaryHex", "#1FA968")),
		str(data.get("BadgeSecondaryHex", "#F8FAFC"))
	)


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	if s <= 4.0:
		return
	var c: Vector2 = size * 0.5
	var r: float = s * 0.44
	var ink := Color(0.06, 0.07, 0.10, 0.96)
	var border_w: float = maxf(1.4, s * 0.07)

	if _shape == 1: # Circle
		draw_circle(c, r, _primary)
		draw_arc(c, r, 0.0, TAU, 24, _secondary, border_w)
		draw_arc(c, r + border_w * 0.4, 0.0, TAU, 24, ink, maxf(1.0, s * 0.035))
	else:
		var poly: PackedVector2Array = _build_shape_polygon(c, r, _shape)
		draw_colored_polygon(poly, _primary)
		_draw_polyline_close(poly, _secondary, border_w)
		_draw_polyline_close(_build_shape_polygon(c, r + border_w * 0.35, _shape), ink, maxf(1.0, s * 0.035))

	var er: float = r * 0.48
	match _emblem:
		0: # Star
			var pts := PackedVector2Array()
			pts.resize(10)
			for i in range(10):
				var ang: float = -PI * 0.5 + float(i) * PI / 5.0
				var rad: float = er * 1.12 if (i % 2 == 0) else er * 0.48
				pts[i] = c + Vector2(cos(ang) * rad, sin(ang) * rad)
			draw_colored_polygon(pts, _secondary)
		1: # Ball
			draw_circle(c, er * 0.90, _secondary)
			draw_arc(c, er * 0.90, 0.0, TAU, 16, ink, maxf(1.0, s * 0.04))
			draw_circle(c, er * 0.32, ink)
		2: # Crown
			var cr := PackedVector2Array([
				c + Vector2(-er * 0.95, er * 0.55),
				c + Vector2(-er * 0.95, -er * 0.35),
				c + Vector2(-er * 0.38, er * 0.08),
				c + Vector2(0.0, -er * 0.62),
				c + Vector2(er * 0.38, er * 0.08),
				c + Vector2(er * 0.95, -er * 0.35),
				c + Vector2(er * 0.95, er * 0.55),
			])
			draw_colored_polygon(cr, _secondary)
		3: # Bolt
			var bt := PackedVector2Array([
				c + Vector2(er * 0.18, -er * 0.95),
				c + Vector2(-er * 0.62, er * 0.08),
				c + Vector2(-er * 0.02, er * 0.08),
				c + Vector2(-er * 0.24, er * 0.95),
				c + Vector2(er * 0.62, -er * 0.14),
				c + Vector2(er * 0.04, -er * 0.14),
			])
			draw_colored_polygon(bt, _secondary)
		4: # Stripes
			var w: float = er * 0.30
			draw_rect(Rect2(c.x - er * 0.68, c.y - er * 0.80, w, er * 1.60), _secondary)
			draw_rect(Rect2(c.x - w * 0.5, c.y - er * 0.92, w, er * 1.84), _secondary)
			draw_rect(Rect2(c.x + er * 0.68 - w, c.y - er * 0.80, w, er * 1.60), _secondary)
		5: # Chevron
			var ch := PackedVector2Array([
				c + Vector2(-er * 0.88, er * 0.15),
				c + Vector2(0.0, -er * 0.62),
				c + Vector2(er * 0.88, er * 0.15),
			])
			draw_polyline(ch, _secondary, maxf(2.0, s * 0.11))
			var ch2 := PackedVector2Array([
				c + Vector2(-er * 0.68, er * 0.62),
				c + Vector2(0.0, 0.0),
				c + Vector2(er * 0.68, er * 0.62),
			])
			draw_polyline(ch2, _secondary, maxf(1.6, s * 0.085))


func _draw_polyline_close(pts: PackedVector2Array, col: Color, width: float) -> void:
	for i in range(pts.size()):
		draw_line(pts[i], pts[(i + 1) % pts.size()], col, width)


static func _build_shape_polygon(c: Vector2, r: float, shape: int) -> PackedVector2Array:
	match shape:
		2: # Diamond
			return PackedVector2Array([
				c + Vector2(0.0, -r * 1.05),
				c + Vector2(r * 0.92, 0.0),
				c + Vector2(0.0, r * 1.05),
				c + Vector2(-r * 0.92, 0.0),
			])
		3: # Hex
			return PackedVector2Array([
				c + Vector2(0.0, -r),
				c + Vector2(r * 0.90, -r * 0.48),
				c + Vector2(r * 0.90, r * 0.48),
				c + Vector2(0.0, r),
				c + Vector2(-r * 0.90, r * 0.48),
				c + Vector2(-r * 0.90, -r * 0.48),
			])
		4: # Banner
			return PackedVector2Array([
				c + Vector2(-r * 0.85, -r * 0.95),
				c + Vector2(r * 0.85, -r * 0.95),
				c + Vector2(r * 0.85, r * 0.42),
				c + Vector2(0.0, r * 1.05),
				c + Vector2(-r * 0.85, r * 0.42),
			])
		5: # Crest
			return PackedVector2Array([
				c + Vector2(-r * 0.90, -r * 0.72),
				c + Vector2(-r * 0.35, -r * 1.02),
				c + Vector2(r * 0.35, -r * 1.02),
				c + Vector2(r * 0.90, -r * 0.72),
				c + Vector2(r * 0.76, r * 0.40),
				c + Vector2(0.0, r * 1.04),
				c + Vector2(-r * 0.76, r * 0.40),
			])
		_: # Shield (0)
			return PackedVector2Array([
				c + Vector2(-r * 0.88, -r * 0.88),
				c + Vector2(r * 0.88, -r * 0.88),
				c + Vector2(r * 0.82, r * 0.22),
				c + Vector2(0.0, r * 1.04),
				c + Vector2(-r * 0.82, r * 0.22),
			])
