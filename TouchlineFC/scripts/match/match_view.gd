class_name MatchView
extends Control

signal home_requested

## Milestone 4: Live 2D 16-Bit Pixel 7v7 Match Viewer with MatchCommand queue,
## 45s halves + 15s halftime break, broadcast GOAL/VAR/PEN/FT overlays, 0.60x goal replays,
## tunnel & dugout animations, adaptive stadium audio, and DL-071 Lineups tab.

const RENDERER_SCENE_PATH: String = "res://scenes/character_preview/CharacterRenderer.tscn"
const PROXIMITY_RADIUS_PX: float = 126.0
const PROXIMITY_GHOST_ALPHA: float = 0.26
const PROXIMITY_FADE_SPEED: float = 5.0
const BOT_CLUB_NAMES: Array[String] = [
	"Metro Rovers", "Harbor Athletic", "Ironworks FC", "Solstice United",
	"Northgate City", "Redbrick Sporting", "Cedar Park FC", "Crown Wanderers",
]


class StaticPitchBg extends Node2D:
	func _draw() -> void:
		var w: float = MatchSimulationEngine.PITCH_WIDTH
		var h: float = MatchSimulationEngine.PITCH_HEIGHT
		var m: float = 14.0
		var inner_w: float = w - m * 2.0
		var inner_h: float = h - m * 2.0

		# Outer stadium turf apron
		draw_rect(Rect2(0.0, 0.0, w, h), Color.html("#19492C"))

		# Alternating mowed stripes inside touchlines
		var turf_a: Color = Color.html("#1F5A36")
		var turf_b: Color = Color.html("#24663E")
		var sw: float = inner_w / 12.0
		for i in range(12):
			draw_rect(Rect2(m + float(i) * sw, m, sw + 0.8, inner_h), turf_a if i % 2 == 0 else turf_b)

		var chalk := Color(0.95, 0.97, 0.95, 0.62)
		var chalk_soft := Color(0.95, 0.97, 0.95, 0.34)
		var net_col := Color(0.95, 0.97, 0.95, 0.28)
		var g_cy: float = MatchSimulationEngine.GOAL_CENTER_Y
		var g_hw: float = MatchSimulationEngine.GOAL_HALF_WIDTH
		var g_y: float = g_cy - g_hw
		var g_h: float = g_hw * 2.0

		# Subtle worn grass scuff inside both 6-yard GK boxes
		var gk_w: float = 50.0
		var gk_h: float = 158.0
		var gk_y: float = (h - gk_h) * 0.5
		var scuff := Color(0.32, 0.44, 0.24, 0.22)
		var crease := Color(0.28, 0.39, 0.22, 0.16)
		draw_rect(Rect2(m, gk_y + 2.0, gk_w - 2.0, gk_h - 4.0), crease, true)
		draw_rect(Rect2(w - m - gk_w + 2.0, gk_y + 2.0, gk_w - 2.0, gk_h - 4.0), crease, true)
		draw_circle(Vector2(m + 18.0, g_cy), 22.0, scuff)
		draw_circle(Vector2(w - m - 18.0, g_cy), 22.0, scuff)
		draw_circle(Vector2(m + 12.0, g_cy - 34.0), 11.0, crease)
		draw_circle(Vector2(m + 12.0, g_cy + 34.0), 11.0, crease)
		draw_circle(Vector2(w - m - 12.0, g_cy - 34.0), 11.0, crease)
		draw_circle(Vector2(w - m - 12.0, g_cy + 34.0), 11.0, crease)

		# Subtle chalk touchline perimeter + halfway line + center circle
		draw_rect(Rect2(m, m, inner_w, inner_h), chalk, false, 3.0)
		draw_line(Vector2(w * 0.5, m), Vector2(w * 0.5, h - m), chalk, 3.0)
		draw_arc(Vector2(w * 0.5, h * 0.5), 64.0, 0.0, TAU, 48, chalk, 3.0)
		draw_circle(Vector2(w * 0.5, h * 0.5), 5.0, chalk)
		draw_circle(Vector2(w * 0.5, h * 0.5), 2.5, Color(1, 1, 1, 0.90))

		# 18-yard penalty boxes
		var pen_w: float = 136.0
		var pen_h: float = 276.0
		var pen_y: float = (h - pen_h) * 0.5
		draw_rect(Rect2(m, pen_y, pen_w, pen_h), chalk, false, 3.0)
		draw_rect(Rect2(w - m - pen_w, pen_y, pen_w, pen_h), chalk, false, 3.0)

		# 6-yard goal area (GK box)
		draw_rect(Rect2(m, gk_y, gk_w, gk_h), chalk, false, 2.5)
		draw_rect(Rect2(w - m - gk_w, gk_y, gk_w, gk_h), chalk, false, 2.5)
		# Crisp small inner goal-mouth tick marks on the 6-yard line
		draw_line(Vector2(m + gk_w, g_cy - 18.0), Vector2(m + gk_w - 5.0, g_cy - 18.0), chalk_soft, 1.5)
		draw_line(Vector2(m + gk_w, g_cy + 18.0), Vector2(m + gk_w - 5.0, g_cy + 18.0), chalk_soft, 1.5)
		draw_line(Vector2(w - m - gk_w, g_cy - 18.0), Vector2(w - m - gk_w + 5.0, g_cy - 18.0), chalk_soft, 1.5)
		draw_line(Vector2(w - m - gk_w, g_cy + 18.0), Vector2(w - m - gk_w + 5.0, g_cy + 18.0), chalk_soft, 1.5)

		# Penalty spots (outer ring + bright center dot)
		var spot_x: float = 104.0
		draw_circle(Vector2(spot_x, g_cy), 4.5, Color(0, 0, 0, 0.25))
		draw_circle(Vector2(spot_x, g_cy), 3.4, chalk)
		draw_circle(Vector2(w - spot_x, g_cy), 4.5, Color(0, 0, 0, 0.25))
		draw_circle(Vector2(w - spot_x, g_cy), 3.4, chalk)

		# Penalty-area "D" arcs (exact intersection with 18-yard edge)
		var arc_r: float = 68.0
		var edge_dist: float = (m + pen_w) - spot_x
		var theta: float = acos(clampf(edge_dist / arc_r, -1.0, 1.0))
		draw_arc(Vector2(spot_x, g_cy), arc_r, -theta, theta, 28, chalk, 3.0)
		draw_arc(Vector2(w - spot_x, g_cy), arc_r, PI - theta, PI + theta, 28, chalk, 3.0)

		# Corner arcs & subtle corner flag markers
		var cr: float = 16.0
		draw_arc(Vector2(m, m), cr, 0.0, PI * 0.5, 12, chalk, 2.2)
		draw_arc(Vector2(w - m, m), cr, PI * 0.5, PI, 12, chalk, 2.2)
		draw_arc(Vector2(w - m, h - m), cr, PI, PI * 1.5, 12, chalk, 2.2)
		draw_arc(Vector2(m, h - m), cr, PI * 1.5, TAU, 12, chalk, 2.2)
		for cp in [Vector2(m, m), Vector2(w - m, m), Vector2(w - m, h - m), Vector2(m, h - m)]:
			draw_circle(cp, 3.2, Color.html("#FACC15"))
			draw_arc(cp, 3.2, 0.0, TAU, 10, Color(0, 0, 0, 0.55), 1.0)

		# Subtle penalty-box corner hash ticks (TV broadcast detail)
		draw_line(Vector2(m - 5.0, pen_y), Vector2(m - 1.0, pen_y), chalk_soft, 1.8)
		draw_line(Vector2(m - 5.0, pen_y + pen_h), Vector2(m - 1.0, pen_y + pen_h), chalk_soft, 1.8)
		draw_line(Vector2(w - m + 1.0, pen_y), Vector2(w - m + 5.0, pen_y), chalk_soft, 1.8)
		draw_line(Vector2(w - m + 1.0, pen_y + pen_h), Vector2(w - m + 5.0, pen_y + pen_h), chalk_soft, 1.8)

		# Detailed goals with depth shadow, crosshatch net mesh & reinforced goalposts
		var g_depth: float = 12.0
		var lg_rect := Rect2(m - g_depth, g_y, g_depth, g_h)
		var rg_rect := Rect2(w - m, g_y, g_depth, g_h)
		draw_rect(lg_rect, Color(0.05, 0.14, 0.09, 0.58), true)
		draw_rect(rg_rect, Color(0.05, 0.14, 0.09, 0.58), true)
		var ny: float = g_y + 8.0
		while ny < g_y + g_h:
			draw_line(Vector2(lg_rect.position.x, ny), Vector2(lg_rect.end.x, ny), net_col, 1.0)
			draw_line(Vector2(rg_rect.position.x, ny), Vector2(rg_rect.end.x, ny), net_col, 1.0)
			ny += 8.0
		var lx: float = lg_rect.position.x + 4.0
		while lx < lg_rect.end.x:
			draw_line(Vector2(lx, g_y), Vector2(lx, g_y + g_h), net_col, 1.0)
			lx += 4.0
		var rx: float = rg_rect.position.x + 4.0
		while rx < rg_rect.end.x:
			draw_line(Vector2(rx, g_y), Vector2(rx, g_y + g_h), net_col, 1.0)
			rx += 4.0
		draw_rect(lg_rect, Color(0.97, 0.99, 0.97, 0.85), false, 2.2)
		draw_rect(rg_rect, Color(0.97, 0.99, 0.97, 0.85), false, 2.2)
		# Crisp white goal-line strip inside mouth & round posts
		draw_line(Vector2(m, g_y), Vector2(m, g_y + g_h), Color(0.98, 0.99, 0.98, 0.88), 3.0)
		draw_line(Vector2(w - m, g_y), Vector2(w - m, g_y + g_h), Color(0.98, 0.99, 0.98, 0.88), 3.0)
		for gp in [Vector2(m, g_y), Vector2(m, g_y + g_h), Vector2(w - m, g_y), Vector2(w - m, g_y + g_h)]:
			draw_circle(gp, 3.8, Color.WHITE)
			draw_arc(gp, 3.8, 0.0, TAU, 10, Color(0.05, 0.08, 0.06, 0.85), 1.2)

		# Center tunnel apron (anchored cleanly to bottom edge)
		draw_rect(Rect2(138.0, h - 12.0, 84.0, 11.0), Color(0.06, 0.12, 0.09, 0.72))
		draw_rect(Rect2(138.0, h - 12.0, 84.0, 11.0), Color(0.29, 0.87, 0.50, 0.45), false, 1.0)
		draw_rect(Rect2(w - 222.0, h - 12.0, 84.0, 11.0), Color(0.06, 0.10, 0.14, 0.72))
		draw_rect(Rect2(w - 222.0, h - 12.0, 84.0, 11.0), Color(0.98, 0.44, 0.52, 0.45), false, 1.0)
		draw_rect(Rect2(w * 0.5 - 28.0, h - 12.0, 56.0, 12.0), Color(0.03, 0.04, 0.04, 0.88))
		draw_line(Vector2(w * 0.5 - 28.0, h - 12.0), Vector2(w * 0.5 + 28.0, h - 12.0), Color(1, 1, 1, 0.45), 1.4)


class PixelPitchDrawer extends Node2D:
	var engine: MatchSimulationEngine = null
	var agent_visuals: Array[Dictionary] = [] # {"agent": MatchAgent, "node": CharacterRenderer}
	var has_replay_ball: bool = false
	var replay_ball_pos: Vector2 = Vector2.ZERO
	var replay_ball_height: float = 0.0
	var show_tactical_lines: bool = false
	var ball_spin: float = 0.0

	static func draw_classic_football(ci: CanvasItem, center: Vector2, r: float, spin: float, glow_col: Color = Color(0, 0, 0, 0)) -> void:
		if glow_col.a > 0.01:
			ci.draw_circle(center, r + 2.4, Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * 0.35))
		# Crisp off-white leather sphere
		ci.draw_circle(center, r, Color.html("#F8FAFC"))
		# Lower-right subtle 3D shading arc
		ci.draw_arc(center + Vector2(r * 0.08, r * 0.12), r * 0.78, 0.15, PI * 0.88, 12, Color(0.68, 0.74, 0.79, 0.55), maxf(1.2, r * 0.28))
		# Rotating center pentagon patch + 5 radiating panel seams & outer patches
		var patch_col := Color.html("#181A2E")
		var seam_col := Color(0.18, 0.22, 0.28, 0.52)
		var pent := PackedVector2Array()
		var pr: float = r * 0.38
		for k in range(5):
			var ang: float = spin + float(k) * (TAU / 5.0)
			var pv: Vector2 = center + Vector2(cos(ang), sin(ang)) * pr
			pent.append(pv)
			var outer_v: Vector2 = center + Vector2(cos(ang), sin(ang)) * (r * 0.88)
			ci.draw_line(pv, outer_v, seam_col, maxf(0.85, r * 0.12))
			# Small edge pentagon tip on the ball perimeter
			ci.draw_circle(center + Vector2(cos(ang), sin(ang)) * (r * 0.82), maxf(1.1, r * 0.22), patch_col)
		ci.draw_colored_polygon(pent, patch_col)
		# Top-left crisp specular highlight
		ci.draw_circle(center + Vector2(-r * 0.32, -r * 0.34), maxf(0.9, r * 0.17), Color(1.0, 1.0, 1.0, 0.88))
		# Bold pixel-clean outer outline
		ci.draw_arc(center, r, 0.0, TAU, 18, patch_col, maxf(1.4, r * 0.24))

	func _draw() -> void:
		if engine == null:
			return
		var w: float = MatchSimulationEngine.PITCH_WIDTH
		var h: float = MatchSimulationEngine.PITCH_HEIGHT
		var g_y: float = MatchSimulationEngine.GOAL_CENTER_Y - MatchSimulationEngine.GOAL_HALF_WIDTH
		var g_h: float = MatchSimulationEngine.GOAL_HALF_WIDTH * 2.0

		if engine.phase == MatchCommand.MatchPhase.GOAL_CELEBRATION:
			var fc := Color(0.20, 0.88, 0.52, 0.42) if engine.last_goal_home else Color(0.95, 0.30, 0.34, 0.42)
			draw_rect(Rect2(w - 14.0 if engine.last_goal_home else 2.0, g_y, 12.0, g_h), fc, true)

		var hide_ring: bool = has_replay_ball or engine.phase == MatchCommand.MatchPhase.HALF_TIME or engine.phase == MatchCommand.MatchPhase.FULL_TIME
		for entry in agent_visuals:
			var a: MatchSimulationEngine.MatchAgent = entry["agent"] as MatchSimulationEngine.MatchAgent
			var nd: CharacterRenderer = entry["node"] as CharacterRenderer
			if a.sent_off or not is_instance_valid(nd):
				continue
			var alpha: float = nd.modulate.a
			if alpha <= 0.08:
				continue
			var pos: Vector2 = nd.position
			var has_ball: bool = not hide_ring and engine.ball_owner == a
			var ring: Color = (Color(0.29, 0.87, 0.50, alpha) if has_ball else Color(0.20, 0.80, 0.48, 0.56 * alpha)) if a.is_home else (Color(0.98, 0.44, 0.52, alpha) if has_ball else Color(0.95, 0.30, 0.34, 0.56 * alpha))
			draw_arc(pos + Vector2(0.0, 2.0), 15.0 if has_ball else 11.0, 0.0, TAU, 16, ring, 3.0 if has_ball else 1.6)
			if not has_replay_ball and a.stamina < 75.0 and alpha > 0.45:
				var frac: float = clampf(a.stamina / 100.0, 0.0, 1.0)
				var sc := Color(0.90, 0.28, 0.30, alpha) if frac < 0.45 else Color(0.85, 0.64, 0.25, alpha)
				draw_rect(Rect2(pos.x - 10.0, pos.y + 13.0, 20.0, 3.0), Color(0.0, 0.0, 0.0, 0.55 * alpha))
				draw_rect(Rect2(pos.x - 10.0, pos.y + 13.0, 20.0 * frac, 3.0), sc)
			if not has_replay_ball and a.yellow_cards > 0 and alpha > 0.45:
				draw_rect(Rect2(pos.x + 9.0, pos.y - 22.0, 5.0, 7.0), Color(0.98, 0.80, 0.08, alpha))

		if show_tactical_lines and engine.phase != MatchCommand.MatchPhase.HALF_TIME and engine.phase != MatchCommand.MatchPhase.FULL_TIME:
			_draw_dashed_vline(engine.get_public_offside_line_x(true), 18.0, h - 18.0, Color(0.98, 0.80, 0.25, 0.55))
			_draw_dashed_vline(engine.get_public_offside_line_x(false), 18.0, h - 18.0, Color(0.38, 0.74, 0.98, 0.55))
			_draw_def_chain(true, Color(0.29, 0.87, 0.50, 0.36))
			_draw_def_chain(false, Color(0.98, 0.44, 0.52, 0.36))
			if engine.ball_owner != null and engine.ball_owner.velocity.length_squared() > 25.0:
				var d: Vector2 = engine.ball_owner.velocity.normalized()
				draw_line(engine.ball_owner.position, engine.ball_owner.position + d * 70.0, Color(1, 1, 1, 0.35), 1.5)

		if not has_replay_ball:
			var t_count: int = engine.ball_trail.size()
			for i in range(t_count):
				var tr: Dictionary = engine.ball_trail[i]
				var tp: Vector2 = tr["pos"] as Vector2
				var th: float = float(tr["height"])
				var st: int = int(tr.get("shot_type", -1))
				var f: float = float(i + 1) / float(t_count + 1)
				var tc: Color
				var rad_max: float = 5.0
				match st:
					MatchSimulationEngine.ShotType.POWER:
						tc = Color(0.98, 0.57, 0.24, f * 0.62)
						rad_max = 6.2
					MatchSimulationEngine.ShotType.FINESSE:
						tc = Color(0.20, 0.85, 0.62, f * 0.56)
						rad_max = 5.2
					MatchSimulationEngine.ShotType.CHIP:
						tc = Color(0.49, 0.83, 0.99, f * 0.54)
						rad_max = 4.6
					MatchSimulationEngine.ShotType.TRIVELA:
						tc = Color(0.75, 0.52, 0.99, f * 0.58)
						rad_max = 5.4
					MatchSimulationEngine.ShotType.VOLLEY, MatchSimulationEngine.ShotType.HEADER, MatchSimulationEngine.ShotType.LOW_DRIVE:
						tc = Color(1.0, 0.88, 0.36, f * 0.54)
						rad_max = 5.2
					_:
						tc = Color(0.58, 0.77, 0.99, f * 0.42) if th > 6.0 else Color(0.98, 0.99, 1.0, f * 0.34)
				draw_circle(tp + Vector2(0.0, -th), lerpf(2.0, rad_max, f), tc)

		if not has_replay_ball and ((engine.gk_holding_ball and engine.ball_owner != null) or engine.throw_in_holding_ball):
			return

		var b_pos: Vector2 = replay_ball_pos if has_replay_ball else engine.ball_pos
		var b_h: float = replay_ball_height if has_replay_ball else engine.ball_height
		var hn: float = clampf(b_h / 34.0, 0.0, 1.0)
		var br: float = lerpf(6.0, 8.6, hn)
		# Soft elliptical turf shadow (shrinks & fades as ball rises into the air)
		var sh_r: float = lerpf(5.8, 3.6, hn)
		draw_set_transform(b_pos + Vector2(0.0, 4.5), 0.0, Vector2(1.15, 0.58))
		draw_circle(Vector2.ZERO, sh_r, Color(0, 0, 0, lerpf(0.46, 0.18, hn)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var glow := Color(0, 0, 0, 0)
		if not has_replay_ball and engine.shot_in_flight:
			match engine.active_shot_type:
				MatchSimulationEngine.ShotType.POWER: glow = Color.html("#FB923C")
				MatchSimulationEngine.ShotType.FINESSE: glow = Color.html("#34D399")
				MatchSimulationEngine.ShotType.CHIP: glow = Color.html("#7DD3FC")
				MatchSimulationEngine.ShotType.TRIVELA: glow = Color.html("#C084FC")
				_: glow = Color.html("#FDE047")
		draw_classic_football(self, b_pos + Vector2(0.0, -b_h), br, ball_spin, glow)

	func _draw_dashed_vline(x: float, y0: float, y1: float, col: Color) -> void:
		var y: float = y0
		while y < y1:
			draw_line(Vector2(x, y), Vector2(x, minf(y + 8.0, y1)), col, 1.4)
			y += 16.0

	func _draw_def_chain(is_home: bool, col: Color) -> void:
		var defs: Array[MatchSimulationEngine.MatchAgent] = []
		for a in engine.agents:
			if not a.sent_off and a.is_home == is_home and a.slot_role == CharacterEnums.PlayerPosition.DEF:
				defs.append(a)
		defs.sort_custom(func(x: MatchSimulationEngine.MatchAgent, y: MatchSimulationEngine.MatchAgent) -> bool: return x.position.y < y.position.y)
		for i in range(defs.size() - 1):
			draw_line(defs[i].position, defs[i + 1].position, col, 1.4)


class HeldBallDrawer extends Node2D:
	var engine: MatchSimulationEngine
	var agent_node_map: Dictionary = {}
	var hide_in_replay: bool = false

	func _draw() -> void:
		if engine == null or hide_in_replay:
			return
		# 1. Overhead two-handed throw-in hold
		if engine.throw_in_holding_ball and engine._set_piece_taker != null:
			var tk: MatchSimulationEngine.MatchAgent = engine._set_piece_taker
			if not tk.sent_off:
				var tpos: Vector2 = (agent_node_map[tk] as CharacterRenderer).position if agent_node_map.has(tk) else tk.position
				var over: Vector2 = tpos + Vector2(0.0, -16.5)
				PixelPitchDrawer.draw_classic_football(self, over, 5.2, 0.35)
				var hand_col: Color = Color.html("#E5B887")
				draw_circle(over + Vector2(-4.5, 1.0), 1.9, hand_col)
				draw_arc(over + Vector2(-4.5, 1.0), 1.9, 0.0, TAU, 10, Color.html("#181A2E"), 1.0)
				draw_circle(over + Vector2(4.5, 1.0), 1.9, hand_col)
				draw_arc(over + Vector2(4.5, 1.0), 1.9, 0.0, TAU, 10, Color.html("#181A2E"), 1.0)
			return
		# 2. GK chest-cradle hold
		if not engine.gk_holding_ball or engine.ball_owner == null:
			return
		var gk: MatchSimulationEngine.MatchAgent = engine.ball_owner
		if gk.sent_off or gk.slot_role != CharacterEnums.PlayerPosition.GK:
			return
		var base_pos: Vector2 = (agent_node_map[gk] as CharacterRenderer).position if agent_node_map.has(gk) else gk.position
		var dir_s: float = 1.0 if gk.is_home else -1.0
		var center: Vector2 = base_pos + Vector2(dir_s * 5.0, -10.5)
		PixelPitchDrawer.draw_classic_football(self, center, 5.4, 0.25 if gk.is_home else -0.25)
		var glove_col: Color = Color.html("#F8FAFC") if gk.is_home else Color.html("#FDE68A")
		draw_circle(center + Vector2(-4.5, 0.8), 2.1, glove_col)
		draw_arc(center + Vector2(-4.5, 0.8), 2.1, 0.0, TAU, 10, Color.html("#181A2E"), 1.1)
		draw_circle(center + Vector2(4.5, 0.8), 2.1, glove_col)
		draw_arc(center + Vector2(4.5, 0.8), 2.1, 0.0, TAU, 10, Color.html("#181A2E"), 1.1)


class MiniFormationPitch extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var a: Color = Color.html("#1F5A36")
		var b: Color = Color.html("#24663E")
		var sh: float = h / 8.0
		for i in range(8):
			draw_rect(Rect2(0.0, float(i) * sh, w, sh + 1.0), a if i % 2 == 0 else b)
		var line := Color(1, 1, 1, 0.36)
		draw_rect(Rect2(4.0, 4.0, w - 8.0, h - 8.0), line, false, 1.4)
		draw_line(Vector2(4.0, h * 0.5), Vector2(w - 4.0, h * 0.5), line, 1.4)
		draw_arc(Vector2(w * 0.5, h * 0.5), 28.0, 0.0, TAU, 24, line, 1.4)
		draw_circle(Vector2(w * 0.5, h * 0.5), 2.2, line)
		# Penalty boxes + 6-yard GK boxes + spots + D arcs
		draw_rect(Rect2(w * 0.5 - 64.0, 4.0, 128.0, 46.0), line, false, 1.4)
		draw_rect(Rect2(w * 0.5 - 64.0, h - 50.0, 128.0, 46.0), line, false, 1.4)
		draw_rect(Rect2(w * 0.5 - 32.0, 4.0, 64.0, 18.0), line, false, 1.2)
		draw_rect(Rect2(w * 0.5 - 32.0, h - 22.0, 64.0, 18.0), line, false, 1.2)
		draw_circle(Vector2(w * 0.5, 36.0), 2.0, line)
		draw_circle(Vector2(w * 0.5, h - 36.0), 2.0, line)
		var mt: float = acos(clampf(14.0 / 22.0, -1.0, 1.0))
		draw_arc(Vector2(w * 0.5, 36.0), 22.0, PI * 0.5 - mt, PI * 0.5 + mt, 18, line, 1.3)
		draw_arc(Vector2(w * 0.5, h - 36.0), 22.0, -PI * 0.5 - mt, -PI * 0.5 + mt, 18, line, 1.3)


var _renderer_scene: PackedScene
var _engine: MatchSimulationEngine = MatchSimulationEngine.new()
var _agent_visuals: Array[Dictionary] = []
var _agent_node_map: Dictionary = {} # MatchAgent -> CharacterRenderer
var _walking_off: Array[Dictionary] = []
var _walking_in: Dictionary = {} # MatchAgent -> {"from": Vector2, "timer": float, "dur": float}
var _tunnel_walk_progress: float = 0.0
var _kickoff_walk_timer: float = 0.0
var _kickoff_walk_dur: float = 1.15
var _waiting_for_kickoff: bool = false
var _was_goal_celeb: bool = false
var spectator_live_feed_mode: bool = false
var _paused_by_subs: bool = false
var _sub_board_panel: PanelContainer
var _sub_board_badge: Label
var _sub_board_in: Label
var _sub_board_out: Label
var _sub_board_timer: float = 0.0

var _pitch_drawer: PixelPitchDrawer
var _held_ball_drawer: HeldBallDrawer
var _world_root: Node2D
var _players_layer: Node2D
var _pitch_overlay_layer: Control
var _agent_name_labels: Dictionary = {} # MatchAgent -> Label
var _carrier_pill: PanelContainer
var _carrier_label: Label
var _carrier_style_home: StyleBoxFlat
var _carrier_style_away: StyleBoxFlat
var _carrier_is_home: bool = true

var _home_corner_hud: MatchOverlays.FifaCornerPlayerHud
var _away_corner_hud: MatchOverlays.FifaCornerPlayerHud
var _last_home_hud_id: String = ""
var _last_away_hud_id: String = ""
var _last_home_hud_kit: AppearanceConfig = null
var _last_away_hud_kit: AppearanceConfig = null

var _home_badge: ClubBadgeControl
var _away_badge: ClubBadgeControl
var _home_name_label: Label
var _away_name_label: Label
var _score_num_label: Label
var _away_kit_hex: String = "#E1424A"
var _away_kit_pattern: String = "solid"
var _away_badge_shape: int = 1
var _away_badge_emblem: int = 0
var _ref_badge: Label
var _set_piece_strip: Label
var _clock_label: Label
var _added_time_badge: Label

var _goal_overlay: MatchOverlays.GoalBroadcastOverlay
var _penalty_overlay: MatchOverlays.PenaltyGoalOverlay
var _var_overlay: MatchOverlays.VarCheckOverlay
var _replay_banner: PanelContainer
var _replay_btn: Button
var _is_playing_replay: bool = false
var _replay_cursor: float = 0.0
var _ft_overlay: MatchOverlays.FullTimeSummaryOverlay
var _half_time_overlay: PanelContainer
var _ht_score_label: Label
var _ht_stats_label: Label
var _ht_timer_fill: ColorRect
var _ht_timer_label: Label
var _team_talk_btns: Array[Button] = []
var _commentary_box: RichTextLabel
var _timeline_bar: MatchOverlays.MatchTimelineBar
var _subs_overlay: MatchOverlays.LiveSubsOverlay
var _detail_modal: PlayerDetailModal

var _poss_row: Dictionary
var _pass_row: Dictionary
var _shot_row: Dictionary
var _save_row: Dictionary
var _tackle_row: Dictionary
var _intercept_row: Dictionary
var _foul_row: Dictionary
var _stamina_row: Dictionary

var _right_tab: int = 1
var _ratings_show_home: bool = true
var _lineups_show_home: bool = true
var _right_tab_accum: float = 0.0
var _r_tab_feed_btn: Button
var _r_tab_stats_btn: Button
var _r_tab_ratings_btn: Button
var _r_tab_lineups_btn: Button
var _feed_pane: VBoxContainer
var _stats_pane: Control
var _ratings_pane: VBoxContainer
var _lineups_pane: VBoxContainer
var _rat_home_btn: Button
var _rat_away_btn: Button
var _lin_home_btn: Button
var _lin_away_btn: Button
var _live_ratings_list: VBoxContainer
var _live_lineups_box: VBoxContainer
var _rating_row_cache: Dictionary = {}
var _cached_ratings_side: int = -1
var _lineup_cache_sig: String = ""
var _lineup_chip_cache: Dictionary = {} # player_id -> {"r_lbl", "rb", "sf", "badge_slot"}
var _lineup_hdr_refs: Dictionary = {}
var _last_clock_txt: String = ""
var _last_ref_txt: String = ""
var _last_strip_txt: String = ""
var _last_subs_txt: String = ""
var _last_tl_sig: int = -1

var _score_bug: PanelContainer
var _top_right_controls: HBoxContainer
var _tactics_tab_btn: Button
var _tactics_drawer: PanelContainer
var _close_tactics_btn: Button
var _ticker_panel: PanelContainer
var _ticker_min_label: Label
var _ticker_badge_panel: PanelContainer
var _ticker_badge_label: Label
var _ticker_text_label: Label
var _ticker_log_hint: Label
var _ticker_hit_btn: Button
var _subs_pill: PanelContainer
var _ticker_style: StyleBoxFlat
var _ticker_badge_style: StyleBoxFlat
var _ticker_flash_timer: float = 0.0
var _ticker_base_accent: Color = Color.html("#94A3B8")
var _lines_btn: Button
var _pause_btn: Button
var _subs_btn: Button
var _summary_btn: Button
var _kickoff_btn: Button
var _speed_btn: Button
var _match_home_btn: Button
var _drawer_toggle_btn: Button
var _close_drawer_btn: Button
var _right_panel: PanelContainer
var _defend_btn: Button
var _balanced_btn: Button
var _attack_btn: Button
var _press_low_btn: Button
var _press_med_btn: Button
var _press_high_btn: Button

var _paused: bool = false
var _sim_speed: float = 1.0
var _match_counter: int = 1
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _goal_banner_timer: float = 0.0
var _subs_live_timer: float = 0.0
var _last_reward: int = 0
var _reward_paid: bool = false
var _commentary_lines: Array[String] = []
var _callouts: Array[Dictionary] = []

# Live 1v1 Multiplayer state (Host-authoritative 20Hz snapshots + Guest 60FPS interpolation)
var _mp_active: bool = false
var _mp_role: int = MultiplayerClient.Role.NONE
var _mp_snap_accum: float = 0.0
var _mp_last_wall_msec: int = 0
var _mp_guest_targets: Array[Vector2] = []
var _mp_guest_ball_target: Vector2 = Vector2.ZERO
var _mp_guest_ball_h_target: float = 0.0
var _mp_guest_has_snap: bool = false
var _mp_disconnect_timer: float = 0.0
var _mp_home_club_override: Dictionary = {}
var _mp_away_club_override: Dictionary = {}
var _mp_home_shirts: Dictionary = {}
var _mp_away_shirts: Dictionary = {}
var _mp_status_banner: PanelContainer = null
var _mp_status_label: Label = null


func _ready() -> void:
	_renderer_scene = ResourceLoader.load(RENDERER_SCENE_PATH) as PackedScene
	_carrier_style_home = _make_carrier_style(Color(0.29, 0.87, 0.50, 0.72))
	_carrier_style_away = _make_carrier_style(Color(0.98, 0.44, 0.52, 0.72))
	_build_layout()

	_engine.goal_scored.connect(_on_goal_scored)
	_engine.save_made.connect(_on_save_made)
	_engine.pitch_callout.connect(_on_pitch_callout)
	_engine.commentary_logged.connect(_on_commentary)
	_engine.half_time_started.connect(_on_half_time_started)
	_engine.second_half_started.connect(_on_second_half_started)
	_engine.penalty_duel_started.connect(_on_penalty_duel_started)
	_engine.penalty_side_locked.connect(_on_penalty_side_locked)
	_engine.penalty_resolved.connect(_on_penalty_resolved)
	_engine.added_time_announced.connect(_on_added_time_announced)
	_engine.substituted.connect(_on_player_substituted)
	_engine.substituted_with_prev.connect(_on_player_substituted_visual)
	_engine.sound_triggered.connect(_on_match_sound_triggered)
	_engine.var_check_started.connect(_on_var_check_started)
	_engine.var_check_resolved.connect(_on_var_check_resolved)
	_engine.set_piece_spotlight.connect(_on_set_piece_spotlight)
	_engine.match_finished.connect(_on_match_finished)
	ClubIdentity.changed.connect(_on_club_identity_changed)
	MultiplayerClient.snapshot_received.connect(_on_mp_snapshot_received)
	MultiplayerClient.command_received.connect(_on_mp_command_received)
	MultiplayerClient.opponent_left.connect(_on_mp_opponent_left)
	MultiplayerClient.ping_updated.connect(_on_mp_ping_updated)

	prepare_preview_match()


func _exit_tree() -> void:
	if ClubIdentity.changed.is_connected(_on_club_identity_changed):
		ClubIdentity.changed.disconnect(_on_club_identity_changed)
	if MultiplayerClient.snapshot_received.is_connected(_on_mp_snapshot_received):
		MultiplayerClient.snapshot_received.disconnect(_on_mp_snapshot_received)
	if MultiplayerClient.command_received.is_connected(_on_mp_command_received):
		MultiplayerClient.command_received.disconnect(_on_mp_command_received)
	if MultiplayerClient.opponent_left.is_connected(_on_mp_opponent_left):
		MultiplayerClient.opponent_left.disconnect(_on_mp_opponent_left)
	if MultiplayerClient.ping_updated.is_connected(_on_mp_ping_updated):
		MultiplayerClient.ping_updated.disconnect(_on_mp_ping_updated)


static func _make_carrier_style(border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.05, 0.54)
	sb.border_color = border_col
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 4; sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 3; sb.corner_radius_bottom_right = 3
	sb.content_margin_left = 5; sb.content_margin_right = 5
	sb.content_margin_top = 0; sb.content_margin_bottom = 1
	return sb


func _on_club_identity_changed() -> void:
	_home_badge.apply_from_club(ClubIdentity.data)
	_home_corner_hud.set_team_accent(Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))))
	_home_name_label.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	_last_home_hud_id = ""; _last_away_hud_id = ""
	for entry in _agent_visuals:
		var ag: MatchSimulationEngine.MatchAgent = entry["agent"] as MatchSimulationEngine.MatchAgent
		var nd: CharacterRenderer = entry["node"] as CharacterRenderer
		nd.apply_appearance(_build_kit(ag.player.appearance, ag.is_home, ag.slot_role == CharacterEnums.PlayerPosition.GK))
	_update_hud()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		AudioManager.set_match_crowd_ambience(false)
		return

	var live_crowd: bool = not _paused and _engine.phase != MatchCommand.MatchPhase.FULL_TIME
	if live_crowd:
		var tension: float = 0.08 if _engine.phase == MatchCommand.MatchPhase.HALF_TIME else (
			1.0 if _engine.phase == MatchCommand.MatchPhase.PENALTY_DUEL else (
				0.88 if (_engine.ball_pos.x < 280.0 or _engine.ball_pos.x > MatchSimulationEngine.PITCH_WIDTH - 280.0) else 0.42
			)
		)
		AudioManager.set_match_crowd_ambience(true, tension)
	else:
		AudioManager.set_match_crowd_ambience(false)

	var dt: float = minf(delta, 0.05)

	if _is_playing_replay and not _engine.last_goal_replay_frames.is_empty():
		_replay_cursor += dt * 30.0 * 0.60
		var r_idx: int = int(_replay_cursor)
		if r_idx >= _engine.last_goal_replay_frames.size():
			_stop_goal_replay()
		else:
			var rf: MatchSimulationEngine.ReplayFrame = _engine.last_goal_replay_frames[r_idx]
			var r_scale: Vector2 = _world_root.scale
			var r_host: Vector2 = _pitch_overlay_layer.size
			_carrier_pill.visible = false
			for i in range(mini(_agent_visuals.size(), rf.agent_positions.size())):
				var ag: MatchSimulationEngine.MatchAgent = _agent_visuals[i]["agent"] as MatchSimulationEngine.MatchAgent
				var nd: CharacterRenderer = _agent_visuals[i]["node"] as CharacterRenderer
				nd.position = rf.agent_positions[i]; nd.modulate = Color.WHITE
				nd.z_index = 10 + int(rf.agent_positions[i].y * 0.1)
				if _agent_name_labels.has(ag):
					var r_lbl: Label = _agent_name_labels[ag] as Label
					r_lbl.visible = not ag.sent_off
					var sp: Vector2 = nd.position * r_scale
					r_lbl.position = Vector2(clampf(sp.x - r_lbl.size.x * 0.5, 2.0, maxf(2.0, r_host.x - r_lbl.size.x - 2.0)), clampf(sp.y + 14.0 * r_scale.y, 2.0, maxf(2.0, r_host.y - 18.0)))
			_pitch_drawer.has_replay_ball = true
			_pitch_drawer.replay_ball_pos = rf.ball_pos
			_pitch_drawer.replay_ball_height = rf.ball_height
			_pitch_drawer.queue_redraw()
			if _held_ball_drawer != null:
				_held_ball_drawer.hide_in_replay = true
				_held_ball_drawer.queue_redraw()
		return

	if _kickoff_walk_timer > 0.0:
		_kickoff_walk_timer = maxf(0.0, _kickoff_walk_timer - dt)
		if _kickoff_walk_timer <= 0.0:
			AudioManager.play_whistle()
	elif _is_mp_remote_sim():
		_interpolate_guest_frame(dt)
	elif _engine.is_running and not _paused:
		var now_ms: int = Time.get_ticks_msec()
		var rem: float = dt * _sim_speed
		var max_step: float = 1.0 / 60.0
		var max_substeps: int = int(ceilf(_sim_speed)) + 1
		if _mp_active:
			var wall_dt: float = dt
			if _mp_last_wall_msec > 0:
				wall_dt = clampf(float(now_ms - _mp_last_wall_msec) / 1000.0, 0.0, 1.5)
			_mp_last_wall_msec = now_ms
			rem = wall_dt
			max_substeps = 90
		var substeps: int = 0
		while rem > 0.0 and _engine.is_running and substeps < max_substeps:
			var s: float = minf(rem, max_step)
			_engine.step(s)
			rem -= s
			substeps += 1
		if _is_mp_local_sim_host():
			_mp_snap_accum += (float(substeps) * max_step) if substeps > 0 else dt
			if _mp_snap_accum >= 0.05:
				_mp_snap_accum = 0.0
				_send_mp_snapshot()

	if _mp_active and _mp_disconnect_timer > 0.0:
		_mp_disconnect_timer = maxf(0.0, _mp_disconnect_timer - dt)
		if _mp_status_label != null:
			_mp_status_label.text = "Opponent disconnected — forfeit win in %ds..." % ceili(_mp_disconnect_timer)
		if _mp_disconnect_timer <= 0.0:
			_award_mp_forfeit_win()

	if _sub_board_timer > 0.0 and not _paused:
		_sub_board_timer = maxf(0.0, _sub_board_timer - dt)
		if _sub_board_panel != null:
			_sub_board_panel.visible = _sub_board_timer > 0.0
			_sub_board_panel.modulate.a = clampf(_sub_board_timer / 0.35, 0.0, 1.0)

	var goal_now: bool = _engine.phase == MatchCommand.MatchPhase.GOAL_CELEBRATION
	if _was_goal_celeb and not goal_now:
		_goal_overlay.visible = false
		_goal_banner_timer = 0.0
	_was_goal_celeb = goal_now

	var w_scale: Vector2 = _world_root.scale
	var host_sz: Vector2 = _pitch_overlay_layer.size
	var show_names: bool = not _waiting_for_kickoff and _engine.phase != MatchCommand.MatchPhase.HALF_TIME and not goal_now
	var want_exit: bool = _waiting_for_kickoff or _engine.phase == MatchCommand.MatchPhase.HALF_TIME or _engine.phase == MatchCommand.MatchPhase.FULL_TIME
	_tunnel_walk_progress = 1.0 if _waiting_for_kickoff else move_toward(_tunnel_walk_progress, 1.0 if want_exit else 0.0, dt * 0.65)
	var tunnel_pos := Vector2(MatchSimulationEngine.PITCH_WIDTH * 0.5, MatchSimulationEngine.PITCH_HEIGHT + 8.0)

	_home_corner_hud.visible = false
	_away_corner_hud.visible = false

	if not _paused:
		for i in range(_walking_off.size() - 1, -1, -1):
			var w: Dictionary = _walking_off[i]
			var nt: float = float(w["timer"]) + dt
			var f: float = clampf(nt / float(w["dur"]), 0.0, 1.0)
			var wn: CharacterRenderer = w["node"] as CharacterRenderer
			var wf: Vector2 = w["from"] as Vector2
			var wt: Vector2 = w["to"] as Vector2
			wn.position = wf.lerp(wt, f)
			wn.modulate = Color(1, 1, 1, 1.0 - f * 0.85)
			wn.set_match_motion((wt - wf).normalized() * 140.0, false, false, false)
			if f >= 1.0:
				wn.queue_free(); _walking_off.remove_at(i)
			else:
				w["timer"] = nt

	for entry in _agent_visuals:
		var a: MatchSimulationEngine.MatchAgent = entry["agent"] as MatchSimulationEngine.MatchAgent
		var nd: CharacterRenderer = entry["node"] as CharacterRenderer
		nd.visible = not a.sent_off and not _waiting_for_kickoff
		var r_pos: Vector2 = a.position
		var alpha: float = 1.0
		if _waiting_for_kickoff:
			r_pos = tunnel_pos; alpha = 0.0
		elif _walking_in.has(a):
			var wi: Dictionary = _walking_in[a] as Dictionary
			var wnt: float = float(wi["timer"]) + (0.0 if _paused else dt)
			var wf2: float = clampf(wnt / float(wi["dur"]), 0.0, 1.0)
			r_pos = (wi["from"] as Vector2).lerp(a.position, wf2)
			alpha = lerpf(0.3, 1.0, wf2)
			if wf2 >= 1.0: _walking_in.erase(a)
			else: wi["timer"] = wnt
		elif _kickoff_walk_timer > 0.0:
			var kf: float = 1.0 - (_kickoff_walk_timer / maxf(0.1, _kickoff_walk_dur))
			r_pos = tunnel_pos.lerp(a.position, clampf(kf, 0.0, 1.0))
			alpha = lerpf(0.25, 1.0, kf)
		elif _tunnel_walk_progress > 0.01:
			r_pos = a.position.lerp(tunnel_pos, _tunnel_walk_progress)
			alpha = 1.0 - _tunnel_walk_progress * 0.90

		nd.position = r_pos
		nd.modulate = Color(1, 1, 1, alpha)
		nd.z_index = 10 + int(r_pos.y * 0.1)
		var celeb: bool = goal_now and a.is_home == _engine.last_goal_home
		var gk_dive: bool = a.slot_role == CharacterEnums.PlayerPosition.GK and _engine.shot_in_flight and a.is_home != _engine.last_touch_home and _engine.ball_pos.distance_to(a.position) < 120.0
		var gk_hold: bool = a.slot_role == CharacterEnums.PlayerPosition.GK and _engine.gk_holding_ball and _engine.ball_owner == a
		nd.set_match_motion((tunnel_pos - a.position).normalized() * 140.0 if want_exit else a.velocity, a.kick_anim_timer > 0.0, celeb, gk_dive, gk_hold)

		if _agent_name_labels.has(a):
			var n_lbl: Label = _agent_name_labels[a] as Label
			var want_vis: bool = show_names and not a.sent_off and _engine.ball_owner != a and _tunnel_walk_progress < 0.3
			if n_lbl.visible != want_vis:
				n_lbl.visible = want_vis
			if want_vis:
				var sp2: Vector2 = r_pos * w_scale
				var nx: float = clampf(sp2.x - n_lbl.size.x * 0.5, 2.0, maxf(2.0, host_sz.x - n_lbl.size.x - 2.0))
				var ny: float = clampf(sp2.y + 14.0 * w_scale.y, 2.0, maxf(2.0, host_sz.y - 18.0))
				if absf(n_lbl.position.x - nx) >= 0.5 or absf(n_lbl.position.y - ny) >= 0.5:
					n_lbl.position = Vector2(nx, ny)

	if _engine.ball_owner != null and show_names and _kickoff_walk_timer <= 0.05 and _tunnel_walk_progress < 0.25:
		var owner := _engine.ball_owner
		if owner.is_home != _carrier_is_home or not _carrier_pill.visible:
			_carrier_is_home = owner.is_home
			_carrier_label.add_theme_color_override("font_color", Color(0.90, 0.99, 0.93, 0.96) if owner.is_home else Color(1.0, 0.90, 0.91, 0.96))
			_carrier_pill.add_theme_stylebox_override("panel", _carrier_style_home if owner.is_home else _carrier_style_away)
		var c_num: int = _get_agent_shirt_number(owner)
		var tag_txt: String = "#%d %s" % [c_num, _surname(owner.player.display_name)]
		if _carrier_label.text != tag_txt:
			_carrier_label.text = tag_txt; _carrier_pill.reset_size()
		_carrier_pill.visible = true
		var p_sz: Vector2 = _carrier_pill.get_combined_minimum_size()
		var o_pos: Vector2 = (_agent_node_map[owner] as CharacterRenderer).position if _agent_node_map.has(owner) else owner.position
		var csp: Vector2 = o_pos * w_scale
		var cx: float = clampf(csp.x - p_sz.x * 0.5, 4.0, maxf(4.0, host_sz.x - p_sz.x - 4.0))
		var cy: float = clampf(csp.y + 14.0 * w_scale.y, 4.0, maxf(4.0, host_sz.y - p_sz.y - 4.0))
		if absf(_carrier_pill.position.x - cx) >= 0.5 or absf(_carrier_pill.position.y - cy) >= 0.5:
			_carrier_pill.position = Vector2(cx, cy)
	else:
		_carrier_pill.visible = false

	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var home_lead: bool = _engine.stats.home_goals > _engine.stats.away_goals
	var home_focus: MatchSimulationEngine.MatchAgent = _engine.ball_owner if (_engine.ball_owner != null and _engine.ball_owner.is_home) else _nearest_active(true)
	var away_focus: MatchSimulationEngine.MatchAgent = _engine.ball_owner if (_engine.ball_owner != null and not _engine.ball_owner.is_home) else _nearest_active(false)
	if home_focus != null and home_focus.player.player_id != _last_home_hud_id:
		_last_home_hud_id = home_focus.player.player_id
		_last_home_hud_kit = _build_kit(home_focus.player.appearance, true, home_focus.slot_role == CharacterEnums.PlayerPosition.GK)
	if away_focus != null and away_focus.player.player_id != _last_away_hud_id:
		_last_away_hud_id = away_focus.player.player_id
		_last_away_hud_kit = _build_kit(away_focus.player.appearance, false, away_focus.slot_role == CharacterEnums.PlayerPosition.GK)
	# TV-1 Pure Broadcast keeps bottom corners clean for Lower-Third Ticker & Subs pill
	_home_corner_hud.visible = false
	_away_corner_hud.visible = false

	if not _paused:
		var spd_b: float = _engine.ball_vel.length()
		var spin_dir: float = 1.0 if _engine.ball_vel.x >= 0.0 else -1.0
		_pitch_drawer.ball_spin = fmod(_pitch_drawer.ball_spin + spin_dir * spd_b * dt * 0.032, TAU)
	_pitch_drawer.queue_redraw()
	if _held_ball_drawer != null:
		_held_ball_drawer.hide_in_replay = false
		_held_ball_drawer.queue_redraw()
	var tl_sig: int = _engine.match_minute * 1000 + _engine.timeline_events.size()
	if tl_sig != _last_tl_sig:
		_last_tl_sig = tl_sig
		_timeline_bar.queue_redraw()
	_update_hud()
	_update_hud_proximity(dt)

	if _subs_overlay.visible:
		_subs_live_timer += dt
		if _subs_live_timer >= 0.25:
			_subs_live_timer = 0.0
			_subs_overlay.update_live_stats()

	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - 2.2 * dt)
		_shake_time += dt * 40.0
		var sk: float = _trauma * _trauma
		_world_root.position = Vector2(sin(_shake_time * 1.7) * 10.0 * sk, sin(_shake_time * 2.3) * 7.0 * sk)
	elif _world_root.position != Vector2.ZERO:
		_world_root.position = Vector2.ZERO

	if _goal_banner_timer > 0.0:
		_goal_banner_timer -= dt
		if _goal_banner_timer <= 0.0:
			_goal_overlay.visible = false

	for i in range(_callouts.size() - 1, -1, -1):
		var c: Dictionary = _callouts[i]
		var nl: float = float(c["life"]) - dt
		var cl: Label = c["label"] as Label
		if nl <= 0.0:
			if is_instance_valid(cl): cl.queue_free()
			_callouts.remove_at(i)
		else:
			cl.position += Vector2(0.0, -24.0 * dt)
			cl.modulate = Color(1, 1, 1, clampf(nl / (float(c["max"]) * 0.45), 0.0, 1.0))
			c["life"] = nl


func _nearest_active(is_home: bool) -> MatchSimulationEngine.MatchAgent:
	var best: MatchSimulationEngine.MatchAgent = null
	var best_d: float = 1e18
	for a in _engine.agents:
		if a.is_home == is_home and not a.sent_off:
			var d: float = a.position.distance_squared_to(_engine.ball_pos)
			if d < best_d:
				best_d = d; best = a
	return best


func _build_layout() -> void:
	# Bind TV-1 Pure Broadcast layout defined visually in res://scenes/views/MatchdayView.tscn
	_score_bug = %ScoreBug
	_top_right_controls = %TopRightControls
	_clock_label = %ClockLabel
	_added_time_badge = %AddedTimeBadge
	_home_badge = %HomeBadge
	_match_home_btn = %MatchHomeButton
	_match_home_btn.pressed.connect(func() -> void: AudioManager.play_click(); home_requested.emit())
	_right_panel = %RightPanel
	_drawer_toggle_btn = %DrawerToggleButton
	_drawer_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_right_drawer_open(not _right_panel.visible)
	)
	_close_drawer_btn = %CloseDrawerButton
	_close_drawer_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_right_drawer_open(false)
	)
	_tactics_tab_btn = %TacticsTabButton
	_tactics_drawer = %TacticsDrawer
	_close_tactics_btn = %CloseTacticsButton
	_tactics_tab_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_tactics_drawer_open(not _tactics_drawer.visible)
	)
	_close_tactics_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_tactics_drawer_open(false)
	)
	_ticker_panel = %TickerPanel
	_ticker_min_label = %TickerMinLabel
	_ticker_badge_panel = %TickerBadgePanel
	_ticker_badge_label = %TickerBadgeLabel
	_ticker_text_label = %TickerTextLabel
	_ticker_log_hint = %TickerLogHint
	_ticker_hit_btn = %TickerHitButton
	_subs_pill = %SubsPill
	var ts_orig: StyleBoxFlat = _ticker_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_ticker_style = ts_orig.duplicate() if ts_orig != null else StyleBoxFlat.new()
	_ticker_panel.add_theme_stylebox_override("panel", _ticker_style)
	var tb_orig: StyleBoxFlat = _ticker_badge_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_ticker_badge_style = tb_orig.duplicate() if tb_orig != null else StyleBoxFlat.new()
	_ticker_badge_panel.add_theme_stylebox_override("panel", _ticker_badge_style)
	_ticker_hit_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_set_right_tab(3)
		_set_right_drawer_open(true)
	)
	_home_badge.apply_from_club(ClubIdentity.data)
	_home_name_label = %HomeNameLabel
	_home_name_label.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	_score_num_label = %ScoreNumLabel
	_away_name_label = %AwayNameLabel
	_away_badge = %AwayBadge
	_ref_badge = %RefBadge

	_speed_btn = %SpeedButton
	_speed_btn.pressed.connect(_cycle_speed)

	_lines_btn = %LinesButton
	_lines_btn.pressed.connect(func() -> void:
		_pitch_drawer.show_tactical_lines = not _pitch_drawer.show_tactical_lines
		_update_lines_button_visual()
		_pitch_drawer.queue_redraw()
	)

	_pause_btn = %PauseButton
	_pause_btn.pressed.connect(func() -> void:
		var starting_ko: bool = _waiting_for_kickoff or (_paused and _engine.elapsed_play_seconds <= 0.01)
		_waiting_for_kickoff = false
		_paused = not _paused
		if starting_ko:
			_paused = false; _kickoff_walk_dur = 1.25; _kickoff_walk_timer = 1.25; _tunnel_walk_progress = 0.0
		if _paused: _style_primary_action(_pause_btn, "Kick off" if _engine.elapsed_play_seconds <= 0.01 else "Resume", "play")
		else: _style_secondary_action(_pause_btn, "Pause", "pause")
	)

	_summary_btn = %SummaryButton
	_summary_btn.pressed.connect(func() -> void: _ft_overlay.open(_engine, _last_reward, _agent_kit))

	_replay_btn = %ReplayButton
	_replay_btn.pressed.connect(_start_goal_replay)

	_kickoff_btn = %RestartButton
	_kickoff_btn.pressed.connect(start_new_live_match)

	var score_vbox: VBoxContainer = %ScoreVBox
	_timeline_bar = MatchOverlays.MatchTimelineBar.new()
	_timeline_bar.engine = _engine
	score_vbox.add_child(_timeline_bar)

	var split: BoxContainer = get_node_or_null("%Split") as BoxContainer
	if split != null:
		resized.connect(func() -> void: split.vertical = size.x < 920.0)
	resized.connect(_apply_responsive_match_hud)
	_apply_responsive_match_hud.call_deferred()

	var pitch_host: Control = %PitchHost
	var vp: SubViewport = %PitchViewport
	_world_root = %WorldRoot
	var fit_pitch := func() -> void:
		if vp.size.x > 0 and vp.size.y > 0:
			_world_root.scale = Vector2(float(vp.size.x) / MatchSimulationEngine.PITCH_WIDTH, float(vp.size.y) / MatchSimulationEngine.PITCH_HEIGHT)
	vp.size_changed.connect(fit_pitch)
	fit_pitch.call_deferred()

	var static_pitch_bg := StaticPitchBg.new()
	_world_root.add_child(static_pitch_bg)
	_pitch_drawer = PixelPitchDrawer.new()
	_pitch_drawer.engine = _engine
	_pitch_drawer.agent_visuals = _agent_visuals
	_world_root.add_child(_pitch_drawer)
	_players_layer = Node2D.new()
	_players_layer.y_sort_enabled = true
	_world_root.add_child(_players_layer)
	_held_ball_drawer = HeldBallDrawer.new()
	_held_ball_drawer.engine = _engine
	_held_ball_drawer.agent_node_map = _agent_node_map
	_held_ball_drawer.z_index = 120
	_world_root.add_child(_held_ball_drawer)

	_pitch_overlay_layer = %PitchOverlayLayer
	_carrier_pill = %CarrierPill
	_carrier_label = %CarrierLabel

	_home_corner_hud = MatchOverlays.FifaCornerPlayerHud.new(); _home_corner_hud.setup(_renderer_scene, true)
	_home_corner_hud.anchor_top = 1.0; _home_corner_hud.anchor_bottom = 1.0
	_home_corner_hud.offset_left = 10; _home_corner_hud.offset_top = -58; _home_corner_hud.offset_right = 204; _home_corner_hud.offset_bottom = -10; _home_corner_hud.z_index = 25
	_pitch_overlay_layer.add_child(_home_corner_hud)

	_away_corner_hud = MatchOverlays.FifaCornerPlayerHud.new(); _away_corner_hud.setup(_renderer_scene, false)
	_away_corner_hud.anchor_left = 1.0; _away_corner_hud.anchor_top = 1.0; _away_corner_hud.anchor_right = 1.0; _away_corner_hud.anchor_bottom = 1.0
	_away_corner_hud.offset_left = -204; _away_corner_hud.offset_top = -58; _away_corner_hud.offset_right = -10; _away_corner_hud.offset_bottom = -10; _away_corner_hud.z_index = 25
	_pitch_overlay_layer.add_child(_away_corner_hud)

	var gc := CenterContainer.new(); gc.anchor_right = 1.0; gc.anchor_bottom = 1.0; gc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(gc)
	_goal_overlay = MatchOverlays.GoalBroadcastOverlay.new(); _goal_overlay.setup(_renderer_scene); _goal_overlay.z_index = 60; gc.add_child(_goal_overlay)

	_half_time_overlay = %HalfTimeOverlay
	_ht_score_label = %HtScoreLabel
	_ht_stats_label = %HtStatsLabel
	_ht_timer_fill = %HtTimerFill
	_ht_timer_label = %HtTimerLabel
	_team_talk_btns = [%TalkTightButton, %TalkBalButton, %TalkPushButton]
	for i in range(3):
		var opt: int = i
		_team_talk_btns[i].pressed.connect(func() -> void:
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.TEAM_TALK, true, opt))
			for j in range(3): _style_emerald_pill(_team_talk_btns[j], j == opt)
			_refresh_live_control_states()
		)
	(%HtSubButton as Button).pressed.connect(func() -> void: _subs_overlay.open(_engine))
	(%HtReadyButton as Button).pressed.connect(func() -> void: _engine.queue_command(MatchCommand.make(MatchCommand.CommandType.READY_SECOND_HALF, true)))

	var pc := CenterContainer.new(); pc.anchor_right = 1.0; pc.anchor_bottom = 1.0; pc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(pc)
	_penalty_overlay = MatchOverlays.PenaltyGoalOverlay.new(); _penalty_overlay.setup(_renderer_scene); _penalty_overlay.z_index = 60
	_penalty_overlay.aim_submitted.connect(func(zone: int, style: int) -> void:
		var packed: int = MatchCommand.pack_penalty_aim(zone, style)
		if _is_mp_remote_sim():
			MultiplayerClient.send_command("PENALTY_AIM", {"v": packed})
		else:
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.PENALTY_AIM, true, packed))
	)
	_penalty_overlay.dive_submitted.connect(func(zone: int) -> void:
		if _is_mp_remote_sim():
			MultiplayerClient.send_command("GK_DIVE", {"v": zone})
		else:
			_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.GK_DIVE, true, zone))
	)
	pc.add_child(_penalty_overlay)

	var vc := CenterContainer.new(); vc.anchor_right = 1.0; vc.anchor_bottom = 1.0; vc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pitch_host.add_child(vc)
	_var_overlay = MatchOverlays.VarCheckOverlay.new(); vc.add_child(_var_overlay)

	_replay_banner = %ReplayBanner
	(%SkipReplayButton as Button).pressed.connect(_stop_goal_replay)

	_ft_overlay = MatchOverlays.FullTimeSummaryOverlay.new(); _ft_overlay.setup(_renderer_scene); _ft_overlay.next_match_pressed.connect(func() -> void:
		if _mp_active:
			MultiplayerClient.leave_room()
			home_requested.emit()
		else:
			start_new_live_match()
	); add_child(_ft_overlay)
	_subs_overlay = MatchOverlays.LiveSubsOverlay.new(); _subs_overlay.setup(_renderer_scene, func(p: CharacterData, is_gk: bool) -> AppearanceConfig: return _build_kit(p.appearance, not (_mp_active and _mp_role == MultiplayerClient.Role.GUEST), is_gk))
	_subs_overlay.substitution_requested.connect(func(out_id: String, in_id: String) -> void:
		if _is_mp_remote_sim():
			MultiplayerClient.send_command("SUBSTITUTE", {"out": out_id, "in": in_id})
			_subs_overlay.close()
			return
		_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SUBSTITUTE, true, 0, out_id, in_id))
		_engine.flush_pending_commands()
		_subs_overlay.refresh()
	)
	_subs_overlay.closed.connect(func() -> void:
		if _paused_by_subs:
			_paused_by_subs = false
			if not _mp_active and not _waiting_for_kickoff and _engine.phase != MatchCommand.MatchPhase.FULL_TIME:
				_paused = false
				_style_secondary_action(_pause_btn, "Pause", "pause")
	)
	add_child(_subs_overlay)
	_build_sub_board_overlay()
	_build_mp_status_banner()
	_detail_modal = preload("res://scenes/modals/PlayerDetailModal.tscn").instantiate() as PlayerDetailModal
	_detail_modal.z_index = 75
	add_child(_detail_modal)

	_defend_btn = %DefendButton; _defend_btn.pressed.connect(func() -> void: _set_live_mentality(25))
	_balanced_btn = %BalancedButton; _balanced_btn.pressed.connect(func() -> void: _set_live_mentality(55))
	_attack_btn = %AttackButton; _attack_btn.pressed.connect(func() -> void: _set_live_mentality(85))
	_press_low_btn = %PressLowButton; _press_low_btn.pressed.connect(func() -> void: _set_live_pressing(25))
	_press_med_btn = %PressMedButton; _press_med_btn.pressed.connect(func() -> void: _set_live_pressing(55))
	_press_high_btn = %PressHighButton; _press_high_btn.pressed.connect(func() -> void: _set_live_pressing(85))
	_subs_btn = %SubsButton
	_subs_btn.pressed.connect(func() -> void:
		if not _mp_active and not _paused and not _waiting_for_kickoff and _engine.phase != MatchCommand.MatchPhase.FULL_TIME:
			_paused = true
			_paused_by_subs = true
			_style_primary_action(_pause_btn, "Resume", "play")
		_subs_overlay.open(_engine, not (_mp_active and _mp_role == MultiplayerClient.Role.GUEST))
	)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		_subs_btn.add_theme_color_override(k, UiTheme.DARK_INK)
	_subs_btn.add_theme_constant_override("icon_max_width", 18)

	_r_tab_feed_btn = %FeedTabButton; _r_tab_feed_btn.pressed.connect(func() -> void: _set_right_tab(3))
	_r_tab_stats_btn = %StatsTabButton; _r_tab_stats_btn.pressed.connect(func() -> void: _set_right_tab(0))
	_r_tab_ratings_btn = %RatingsTabButton; _r_tab_ratings_btn.pressed.connect(func() -> void: _set_right_tab(1))
	_r_tab_lineups_btn = %LineupsTabButton; _r_tab_lineups_btn.pressed.connect(func() -> void: _set_right_tab(2))
	_feed_pane = %FeedPane
	_stats_pane = %StatsPane
	_ratings_pane = %RatingsPane
	_lineups_pane = %LineupsPane

	_poss_row = {"lv": %PossLV, "rv": %PossRV, "lb": %PossLB, "rb": %PossRB, "last_l": -1, "last_r": -1}
	_pass_row = {"lv": %PassLV, "rv": %PassRV, "lb": %PassLB, "rb": %PassRB, "last_l": -1, "last_r": -1}
	_shot_row = {"lv": %ShotLV, "rv": %ShotRV, "lb": %ShotLB, "rb": %ShotRB, "last_l": -1, "last_r": -1}
	_save_row = {"lv": %SaveLV, "rv": %SaveRV, "lb": %SaveLB, "rb": %SaveRB, "last_l": -1, "last_r": -1}
	_tackle_row = {"lv": %TackleLV, "rv": %TackleRV, "lb": %TackleLB, "rb": %TackleRB, "last_l": -1, "last_r": -1}
	_intercept_row = {"lv": %IntLV, "rv": %IntRV, "lb": %IntLB, "rb": %IntRB, "last_l": -1, "last_r": -1}
	_foul_row = {"lv": %FoulLV, "rv": %FoulRV, "lb": %FoulLB, "rb": %FoulRB, "last_l": -1, "last_r": -1}
	_stamina_row = {"lv": %StamLV, "rv": %StamRV, "lb": %StamLB, "rb": %StamRB, "last_l": -1, "last_r": -1}

	_set_piece_strip = %SetPieceStrip
	_commentary_box = %CommentaryBox

	_rat_home_btn = %RatHomeButton; _rat_home_btn.pressed.connect(func() -> void: _ratings_show_home = true; _refresh_live_ratings_pane())
	_rat_away_btn = %RatAwayButton; _rat_away_btn.pressed.connect(func() -> void: _ratings_show_home = false; _refresh_live_ratings_pane())
	_live_ratings_list = %LiveRatingsList

	_lin_home_btn = %LinHomeButton; _lin_home_btn.pressed.connect(func() -> void: _lineups_show_home = true; _refresh_live_lineups_pane())
	_lin_away_btn = %LinAwayButton; _lin_away_btn.pressed.connect(func() -> void: _lineups_show_home = false; _refresh_live_lineups_pane())
	_live_lineups_box = %LiveLineupsBox

	_set_right_tab(0)


func _make_team_talk_btn(txt: String, opt: int) -> Button:
	var btn := Button.new(); btn.text = txt; btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; UiTheme.style_secondary_button(btn, 36)
	btn.pressed.connect(func() -> void:
		_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.TEAM_TALK, true, opt))
		for i in range(3): _style_emerald_pill(_team_talk_btns[i], i == opt)
		_refresh_live_control_states()
	)
	return btn


static func _load_icon(icon_name: String) -> Texture2D:
	return ResourceLoader.load("res://assets/icons/icon_%s.png" % icon_name) as Texture2D


static func _make_small_icon(icon_name: String, tint: Color, px_size: int = 15) -> TextureRect:
	var tr := TextureRect.new(); tr.texture = _load_icon(icon_name); tr.custom_minimum_size = Vector2(px_size, px_size)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; tr.modulate = tint; tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func _add_stat_bar_row(parent: VBoxContainer, icon_name: String, title_txt: String) -> Dictionary:
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 2); parent.add_child(box)
	var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 4); box.add_child(lr)
	var lv := Label.new(); lv.text = "0"; lv.custom_minimum_size = Vector2(40, 0); lv.add_theme_font_size_override("font_size", 18); lv.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); lr.add_child(lv)
	var mw := HBoxContainer.new(); mw.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mw.alignment = BoxContainer.ALIGNMENT_CENTER; mw.add_theme_constant_override("separation", 5)
	mw.add_child(_make_small_icon(icon_name, UiTheme.TEXT_MUTED, 17))
	var mt := Label.new(); mt.text = title_txt; mt.add_theme_font_size_override("font_size", 17); mt.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); mw.add_child(mt); lr.add_child(mw)
	var rv := Label.new(); rv.text = "0"; rv.custom_minimum_size = Vector2(40, 0); rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; rv.add_theme_font_size_override("font_size", 18); rv.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); lr.add_child(rv)
	var br := HBoxContainer.new(); br.custom_minimum_size = Vector2(0, 5); br.add_theme_constant_override("separation", 2); box.add_child(br)
	var lb := ColorRect.new(); lb.color = UiTheme.ACCENT; lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lb.size_flags_stretch_ratio = 1.0; br.add_child(lb)
	var rb := ColorRect.new(); rb.color = Color.html("#C4555A"); rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rb.size_flags_stretch_ratio = 1.0; br.add_child(rb)
	return {"lv": lv, "rv": rv, "lb": lb, "rb": rb}


static func _update_stat_bar(row: Dictionary, left: int, right: int, suffix: String = "") -> void:
	if int(row.get("last_l", -1)) == left and int(row.get("last_r", -1)) == right:
		return
	row["last_l"] = left
	row["last_r"] = right
	(row["lv"] as Label).text = "%d%s" % [left, suffix]
	(row["rv"] as Label).text = "%d%s" % [right, suffix]
	var total: int = left + right
	(row["lb"] as ColorRect).size_flags_stretch_ratio = maxf(0.05, float(left) / float(total)) if total > 0 else 0.5
	(row["rb"] as ColorRect).size_flags_stretch_ratio = maxf(0.05, float(right) / float(total)) if total > 0 else 0.5


static func _make_ctrl_lbl(txt: String) -> Label:
	var l := Label.new(); l.text = txt; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", 18); l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); return l


static func _make_toggle(txt: String, on_click: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(60, 34); UiTheme.style_secondary_button(b, 34); b.pressed.connect(on_click); return b


static func _style_neutral_active_tab(btn: Button, active: bool) -> void:
	btn.add_theme_constant_override("icon_max_width", 16)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not active:
		UiTheme.style_secondary_button(btn, 36); return
	var box := StyleBoxFlat.new(); box.bg_color = UiTheme.BG_RAISED; box.border_color = UiTheme.ACCENT; box.border_width_bottom = 2
	box.corner_radius_top_left = 8; box.corner_radius_top_right = 8
	box.content_margin_left = 6; box.content_margin_right = 6; box.content_margin_top = 5; box.content_margin_bottom = 5
	for state in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(state, box)
	for c_key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		btn.add_theme_color_override(c_key, UiTheme.TEXT_PRIMARY)


static func _style_emerald_pill(btn: Button, active: bool) -> void:
	btn.add_theme_constant_override("icon_max_width", 22)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not active:
		UiTheme.style_secondary_button(btn, 34); return
	var box: StyleBoxFlat = UiTheme.make_panel(Color(0.11, 0.24, 0.17, 1.0), 8, 10, 5, UiTheme.ACCENT, 1)
	for state in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(state, box)
	for c_key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		btn.add_theme_color_override(c_key, UiTheme.TEXT_PRIMARY)


func _style_primary_action(btn: Button, txt: String, icon_name: String) -> void:
	btn.text = txt; btn.icon = _load_icon(icon_name); UiTheme.style_primary_button(btn, 36)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		btn.add_theme_color_override(k, UiTheme.DARK_INK)


func _style_secondary_action(btn: Button, txt: String, icon_name: String) -> void:
	btn.text = txt; btn.icon = _load_icon(icon_name); UiTheme.style_secondary_button(btn, 36)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		btn.add_theme_color_override(k, UiTheme.TEXT_PRIMARY)


func _refresh_live_control_states() -> void:
	var tac: TacticsConfig = _engine.away_tactics if (_mp_active and _mp_role == MultiplayerClient.Role.GUEST) else _engine.home_tactics
	var m: int = tac.mentality; var p: int = tac.pressing
	_style_emerald_pill(_defend_btn, m < 40); _style_emerald_pill(_balanced_btn, m >= 40 and m <= 70); _style_emerald_pill(_attack_btn, m > 70)
	_style_emerald_pill(_press_low_btn, p < 40); _style_emerald_pill(_press_med_btn, p >= 40 and p <= 70); _style_emerald_pill(_press_high_btn, p > 70)


func _set_live_mentality(val: int) -> void:
	if _is_mp_remote_sim():
		if _mp_role == MultiplayerClient.Role.GUEST:
			_engine.away_tactics.mentality = val
		else:
			_engine.home_tactics.mentality = val
		MultiplayerClient.send_command("SET_MENTALITY", {"v": val})
		_refresh_live_control_states()
		return
	SquadManager.tactics.mentality = val
	_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, true, val))
	_refresh_live_control_states()


func _set_live_pressing(val: int) -> void:
	if _is_mp_remote_sim():
		if _mp_role == MultiplayerClient.Role.GUEST:
			_engine.away_tactics.pressing = val
		else:
			_engine.home_tactics.pressing = val
		MultiplayerClient.send_command("SET_PRESSING", {"v": val})
		_refresh_live_control_states()
		return
	SquadManager.tactics.pressing = val
	_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_PRESSING, true, val))
	_refresh_live_control_states()


func _cycle_speed() -> void:
	if _mp_active:
		_sim_speed = 1.0
		_speed_btn.text = "1x"
		return
	_sim_speed = 2.0 if _sim_speed < 1.5 else (4.0 if _sim_speed < 3.0 else 1.0)
	_speed_btn.text = "%dx" % int(_sim_speed)


func toggle_kickoff_for_capture() -> void:
	if _paused and _engine.phase != MatchCommand.MatchPhase.FULL_TIME:
		_waiting_for_kickoff = false; _tunnel_walk_progress = 0.0; _kickoff_walk_timer = 0.0
		_paused = false; _sim_speed = 4.0; _speed_btn.text = "4x"
		_style_secondary_action(_pause_btn, "Pause", "pause")


func _set_tactics_drawer_open(open: bool) -> void:
	if _tactics_drawer == null:
		return
	_tactics_drawer.visible = open
	_tactics_tab_btn.visible = not open
	if open and size.x < 980.0 and _right_panel.visible:
		_set_right_drawer_open(false)


func _set_right_drawer_open(open: bool) -> void:
	if _right_panel == null:
		return
	_right_panel.visible = open
	_style_emerald_pill(_drawer_toggle_btn, open)
	if open:
		if size.x < 980.0 and _tactics_drawer.visible:
			_set_tactics_drawer_open(false)
		if _right_tab == 1: _refresh_live_ratings_pane()
		elif _right_tab == 2: _refresh_live_lineups_pane()


func _update_lines_button_visual() -> void:
	if _lines_btn == null:
		return
	_lines_btn.text = "Lines: On" if _pitch_drawer.show_tactical_lines else "Lines: Off"
	_style_emerald_pill(_lines_btn, _pitch_drawer.show_tactical_lines)


func _update_hud_proximity(dt: float) -> void:
	if _score_bug == null:
		return
	# Ticker event accent pulse decay
	if _ticker_flash_timer > 0.0:
		_ticker_flash_timer = maxf(0.0, _ticker_flash_timer - dt)
		var f: float = _ticker_flash_timer / 0.85
		_ticker_style.border_color = _ticker_base_accent.lerp(Color.WHITE, f * 0.45)
		_ticker_style.bg_color = Color(0.043, 0.056, 0.051, 0.90).lerp(_ticker_base_accent * Color(1, 1, 1, 0.28), f * 0.55)
	else:
		_ticker_style.border_color = _ticker_base_accent
		_ticker_style.bg_color = Color(0.043, 0.056, 0.051, 0.90)

	var active_play: bool = (
		not _waiting_for_kickoff
		and not _is_playing_replay
		and _engine.phase != MatchCommand.MatchPhase.HALF_TIME
		and _engine.phase != MatchCommand.MatchPhase.FULL_TIME
		and _engine.phase != MatchCommand.MatchPhase.PENALTY_DUEL
	)
	var ball_screen: Vector2 = _engine.ball_pos * _world_root.scale
	var radius: float = clampf(minf(size.x, size.y) * 0.175, 76.0, PROXIMITY_RADIUS_PX)

	var zones: Array[Control] = [_score_bug, _top_right_controls, _ticker_panel, _subs_pill]
	if _tactics_tab_btn.visible:
		zones.append(_tactics_tab_btn)

	for z in zones:
		if not is_instance_valid(z):
			continue
		var target_a: float = 1.0
		if active_play and z.visible:
			var r: Rect2 = z.get_rect()
			var cx: float = clampf(ball_screen.x, r.position.x, r.end.x)
			var cy: float = clampf(ball_screen.y, r.position.y, r.end.y)
			if ball_screen.distance_to(Vector2(cx, cy)) <= radius:
				target_a = PROXIMITY_GHOST_ALPHA
		z.modulate.a = move_toward(z.modulate.a, target_a, dt * PROXIMITY_FADE_SPEED)


static func _classify_commentary(raw_line: String) -> Dictionary:
	var low: String = raw_line.to_lower()
	if low.contains("goal!") or low.contains("scores") or low.contains("own goal"):
		return {"badge": "GOAL", "color": Color.html("#34B36E")}
	if low.contains("red card") or low.contains("sent off"):
		return {"badge": "RED", "color": Color.html("#EF4444")}
	if low.contains("yellow") or low.contains("booked") or low.contains("caution"):
		return {"badge": "CARD", "color": Color.html("#FACC15")}
	if low.contains("penalty"):
		return {"badge": "PEN", "color": Color.html("#F59E0B")}
	if low.contains("var"):
		return {"badge": "VAR", "color": Color.html("#A78BFA")}
	if low.contains("save") or low.contains("parr") or low.contains("denies") or low.contains("tipped"):
		return {"badge": "SAVE", "color": Color.html("#38BDF8")}
	if low.contains("sub") or low.contains("replaces") or low.contains("enters"):
		return {"badge": "SUB", "color": Color.html("#A78BFA")}
	if low.contains("foul") or low.contains("free kick") or low.contains("clip"):
		return {"badge": "FOUL", "color": Color.html("#FB7185")}
	if low.contains("offside"):
		return {"badge": "OFF", "color": Color.html("#F59E0B")}
	if low.contains("corner"):
		return {"badge": "CORNER", "color": Color.html("#60A5FA")}
	if low.contains("half time") or low.contains("full time") or low.contains("kick off") or low.contains("reward"):
		return {"badge": "MATCH", "color": Color.html("#34B36E")}
	return {"badge": "PLAY", "color": Color.html("#94A3B8")}


func set_right_tab_for_capture(idx: int) -> void:
	_set_right_tab(idx)
	_set_right_drawer_open(true)


func prepare_preview_match() -> void:
	start_new_live_match()
	_waiting_for_kickoff = true; _tunnel_walk_progress = 1.0; _kickoff_walk_timer = 0.0; _paused = true
	_style_primary_action(_pause_btn, "Kick off", "play")
	var t_pos := Vector2(MatchSimulationEngine.PITCH_WIDTH * 0.5, MatchSimulationEngine.PITCH_HEIGHT + 8.0)
	for entry in _agent_visuals:
		var nd: CharacterRenderer = entry["node"] as CharacterRenderer
		nd.position = t_pos; nd.modulate = Color(1, 1, 1, 0); nd.visible = false
	for lbl in _agent_name_labels.values():
		(lbl as Label).visible = false
	_carrier_pill.visible = false; _home_corner_hud.visible = false; _away_corner_hud.visible = false
	_pitch_drawer.queue_redraw()


func start_new_live_match() -> void:
	_mp_active = false
	_mp_role = MultiplayerClient.Role.NONE
	_mp_home_club_override = {}
	_mp_away_club_override = {}
	_mp_home_shirts = {}
	_mp_away_shirts = {}
	_mp_disconnect_timer = 0.0
	if _mp_status_banner != null: _mp_status_banner.visible = false
	_speed_btn.disabled = false
	_kickoff_btn.visible = true
	_engine.penalty_remote_pvp = false
	_reward_paid = false; _waiting_for_kickoff = false; _paused = false
	_pause_btn.disabled = false; _style_secondary_action(_pause_btn, "Pause", "pause")
	_summary_btn.visible = false; _replay_btn.visible = false; _stop_goal_replay()
	_var_overlay.visible = false; _trauma = 0.0; _goal_banner_timer = 0.0; _was_goal_celeb = false
	_goal_overlay.visible = false; _half_time_overlay.visible = false; _penalty_overlay.visible = false
	_subs_overlay.visible = false; _ft_overlay.visible = false; _added_time_badge.visible = false
	_commentary_lines.clear(); _commentary_box.text = ""
	if _ticker_min_label != null:
		_ticker_min_label.text = "00'"
		_ticker_badge_label.text = "READY"
		_ticker_text_label.text = "Tap Kick off to start the match."
		_ticker_base_accent = Color.html("#94A3B8")
		_ticker_style.border_color = _ticker_base_accent
		_ticker_badge_style.bg_color = Color(0.20, 0.25, 0.28, 0.85)
		_ticker_badge_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.94, 1.0))
	for c in _callouts: (c["label"] as Label).queue_free()
	_callouts.clear()

	SquadManager.ensure_valid_lineup()
	var active_slots: Array[Dictionary] = SquadManager.get_active_slots()
	var owned_map: Dictionary = {}
	for c in CollectionManager.get_owned_characters(): owned_map[c.player_id] = c
	var gen := CharacterGenerator.new()

	var home_lineup: Array = []
	var sum_ovr: int = 0
	for i in range(active_slots.size()):
		var pid: String = SquadManager.starting_slot_player_ids[i] if i < SquadManager.starting_slot_player_ids.size() else ""
		var p: CharacterData = (owned_map[pid] as CharacterData) if owned_map.has(pid) else gen.generate_by_id("SUB-HOME-%d" % i, int(active_slots[i]["position"]), CharacterEnums.PlayerRarity.COMMON)
		sum_ovr += p.overall
		home_lineup.append({"player": p, "slot": active_slots[i]})

	var avg_ovr: int = int(roundf(float(sum_ovr) / float(maxi(1, home_lineup.size()))))
	var bot_rarity: int = CharacterEnums.PlayerRarity.EPIC if avg_ovr >= 86 else (CharacterEnums.PlayerRarity.RARE if avg_ovr >= 76 else CharacterEnums.PlayerRarity.COMMON)
	var fx: Dictionary = LeagueManager.get_next_user_fixture()
	var bot_seed: int = int(fx["season"]) * 100 + int(fx["matchday"]) * 10 + int(fx["club_id"]); _match_counter += 1
	var bot_name: String = str(fx["name"])
	var formations: Array[Dictionary] = MatchFormatConfig.get_formations()
	var bot_form: Dictionary = formations[int(fx["formation_idx"]) % formations.size()]
	var bot_slots: Array = bot_form["slots"] as Array
	var bot_lineup: Array = []
	for i in range(bot_slots.size()):
		var sl: Dictionary = bot_slots[i] as Dictionary
		bot_lineup.append({"player": gen.generate_by_id("BOT-%d-P%d" % [int(fx["club_id"]), i], int(sl["position"]), bot_rarity), "slot": sl})

	var bot_tac := TacticsConfig.new()
	bot_tac.formation_id = str(bot_form["id"]); bot_tac.style = bot_seed % 5; bot_tac.pressing = 50; bot_tac.mentality = 50; bot_tac.tempo = 55

	_away_kit_hex = str(fx["kit_hex"])
	_away_kit_pattern = str(fx["kit_pattern"])
	_away_badge_shape = int(fx["badge_shape"])
	_away_badge_emblem = int(fx["badge_emblem"])
	_away_badge.apply(_away_badge_shape, _away_badge_emblem, _away_kit_hex, "#F8FAFC")
	_home_corner_hud.set_team_accent(Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))))
	_home_name_label.text = str(ClubIdentity.data.get("ClubName", "Touchline FC"))
	_away_name_label.text = bot_name
	_away_corner_hud.set_team_accent(Color.html(_away_kit_hex))

	_engine.start_match("MATCH-S%d-MD%d-C%d" % [int(fx["season"]), int(fx["matchday"]), int(fx["club_id"])], str(ClubIdentity.data.get("ClubName", "Touchline FC")), home_lineup, SquadManager.tactics, bot_name, bot_lineup, bot_tac)
	_engine.set_home_specialist_roles(SquadManager.get_resolved_specialist_roles_copy())

	var bench_p: Array = []
	for sid in SquadManager.sub_player_ids:
		if owned_map.has(sid): bench_p.append(owned_map[sid])
	_engine.set_home_bench(bench_p)

	var away_b: Array = []
	var P := CharacterEnums.PlayerPosition
	var b_pos: Array[int] = [P.ATT, P.MID, P.DEF, P.MID, P.GK]
	for i in range(b_pos.size()):
		away_b.append(gen.generate_by_id("BOT-%d-SUB%d" % [bot_seed, i], b_pos[i], bot_rarity))
	_engine.set_away_bench(away_b)

	_tunnel_walk_progress = 0.0; _kickoff_walk_dur = 1.15; _kickoff_walk_timer = 1.15
	_pitch_drawer.show_tactical_lines = GameSettings.default_tactical_lines
	_update_lines_button_visual()
	for w in _walking_off: (w["node"] as CharacterRenderer).queue_free()
	_walking_off.clear(); _walking_in.clear()
	_paused_by_subs = false; _sub_board_timer = 0.0
	if _sub_board_panel != null: _sub_board_panel.visible = false
	_rebuild_player_sprites()
	_refresh_live_control_states()
	_kickoff_btn.text = "Restart match"


func _get_agent_shirt_number(a: MatchSimulationEngine.MatchAgent) -> int:
	if a == null or a.player == null:
		return 1
	if _mp_active:
		var smap: Dictionary = _mp_home_shirts if a.is_home else _mp_away_shirts
		if smap.has(a.player.player_id):
			return int(smap[a.player.player_id])
	return SquadManager.get_jersey_number(a.player) if a.is_home else ((a.index % 7) + 1)


func _build_kit(src: AppearanceConfig, is_home: bool, is_gk: bool) -> AppearanceConfig:
	if _mp_active:
		if is_home and not _mp_home_club_override.is_empty():
			return ClubIdentity.apply_club_kit(src, _mp_home_club_override, is_gk, "")
		if not is_home and not _mp_away_club_override.is_empty():
			var clash_hex: String = str(_mp_home_club_override.get("GkPrimaryHex", "#F2B738")) if is_gk else str(_mp_home_club_override.get("KitPrimaryHex", "#1FA968"))
			return ClubIdentity.apply_club_kit(src, _mp_away_club_override, is_gk, clash_hex)
	return ClubIdentity.apply_home_kit(src, is_gk) if is_home else ClubIdentity.apply_away_kit(src, is_gk, _away_kit_hex, _away_kit_pattern)


func _agent_kit(a: MatchSimulationEngine.MatchAgent) -> AppearanceConfig:
	return _build_kit(a.player.appearance, a.is_home, a.slot_role == CharacterEnums.PlayerPosition.GK)


func _rebuild_player_sprites() -> void:
	for c in _players_layer.get_children(): c.queue_free()
	for lbl in _agent_name_labels.values(): (lbl as Label).queue_free()
	_agent_name_labels.clear(); _agent_visuals.clear(); _agent_node_map.clear()
	_lineup_cache_sig = ""; _cached_ratings_side = -1
	for a in _engine.agents:
		var rend := _renderer_scene.instantiate() as CharacterRenderer
		rend.scale_mode = CharacterEnums.CharacterScaleMode.PITCH24
		rend.scale = Vector2(1.45, 1.45); rend.position = a.position; rend.enable_idle_animation = true
		_players_layer.add_child(rend)
		rend.apply_appearance(_agent_kit(a))
		_agent_visuals.append({"agent": a, "node": rend})
		_agent_node_map[a] = rend

		var nl := Label.new(); nl.text = _surname(a.player.display_name)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nl.size = Vector2(118, 22); nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 20)
		nl.add_theme_color_override("font_color", Color(0.92, 0.99, 0.95, 0.98) if a.is_home else Color(1.0, 0.91, 0.92, 0.96))
		nl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.94))
		nl.add_theme_constant_override("outline_size", 4)
		_pitch_overlay_layer.add_child(nl)
		_agent_name_labels[a] = nl


func _on_match_sound_triggered(kind: int) -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_SFX", {"k": kind})
	if not is_visible_in_tree() or _paused: return
	var K := MatchSimulationEngine.MatchSoundKind
	match kind:
		K.PASS: AudioManager.play_pass()
		K.LONG_KICK: AudioManager.play_long_kick()
		K.SHOT: AudioManager.play_shot()
		K.TACKLE: AudioManager.play_tackle()
		K.SAVE: AudioManager.play_save(false)
		K.PARRY: AudioManager.play_save(true)
		K.POST_CLANG: AudioManager.play_post_clang()
		K.WIDE_MISS: AudioManager.play_crowd_ooh()
		K.WHISTLE: AudioManager.play_whistle()


func _start_goal_replay() -> void:
	if _engine.last_goal_replay_frames.size() < 6: return
	_is_playing_replay = true; _replay_cursor = 0.0; _goal_overlay.visible = false; _replay_banner.visible = true
	AudioManager.set_match_crowd_ambience(true, 0.72)


func _stop_goal_replay() -> void:
	if not _is_playing_replay: return
	_is_playing_replay = false; _replay_banner.visible = false; _pitch_drawer.has_replay_ball = false
	for e in _agent_visuals:
		var a: MatchSimulationEngine.MatchAgent = e["agent"] as MatchSimulationEngine.MatchAgent
		var nd: CharacterRenderer = e["node"] as CharacterRenderer
		nd.position = a.position; nd.z_index = 10 + int(a.position.y * 0.1)
	_pitch_drawer.queue_redraw()


func _on_var_check_started(reason: int, _for_home: bool, subject_name: String) -> void:
	for c in _callouts: (c["label"] as Label).queue_free()
	_callouts.clear()
	_var_overlay.open(reason, subject_name)
	AudioManager.set_match_crowd_ambience(true, 0.90)


func _on_var_check_resolved(_reason: int, _for_home: bool, outcome: String, overturned: bool) -> void:
	_var_overlay.show_outcome(outcome, overturned)
	if overturned: AudioManager.play_crowd_ooh()
	else: AudioManager.play_crowd_roar()


func _on_goal_scored(home_scored: bool, scorer: MatchSimulationEngine.MatchAgent, assister: MatchSimulationEngine.MatchAgent) -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_GOAL", {
			"h": home_scored,
			"si": _engine.agents.find(scorer),
			"ai": _engine.agents.find(assister),
		})
	_replay_btn.visible = (not _mp_active) and _engine.last_goal_replay_frames.size() >= 6
	_trauma = 0.78; AudioManager.play_goal()
	if not _mp_active and home_scored:
		CollectionManager.record_goal(scorer.player.player_id, assister.player.player_id if assister != null else "")
	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var sw: bool = (_engine.stats.home_goals > _engine.stats.away_goals) if scorer.is_home else (_engine.stats.away_goals > _engine.stats.home_goals)
	_goal_overlay.show_goal(home_scored, scorer, assister, _agent_kit(scorer), _engine.formatted_clock, _engine.stats.home_goals, _engine.stats.away_goals, scorer.compute_rating(sw, is_draw))
	_goal_banner_timer = 1.85


func _on_save_made(home_gk: bool, gk: MatchSimulationEngine.MatchAgent) -> void:
	if home_gk: CollectionManager.record_save(gk.player.player_id)


func _on_pitch_callout(pos: Vector2, text: String, col: Color) -> void:
	var sp: Vector2 = pos * _world_root.scale
	var hs: Vector2 = _pitch_overlay_layer.size
	var cx: float = clampf(sp.x - 60.0, 8.0, maxf(8.0, hs.x - 128.0))
	var max_y: float = maxf(12.0, hs.y - 90.0)
	var cy: float = clampf(sp.y, 12.0, max_y)
	for _attempt in range(4):
		var hit: bool = false
		for ex in _callouts:
			var el: Label = ex["label"] as Label
			if absf(el.position.x - cx) < 98.0 and absf(el.position.y - cy) < 28.0: hit = true; break
		if not hit: break
		cy = clampf(cy - 28.0, 12.0, max_y)
	var lbl := Label.new(); lbl.text = text; lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(120, 24); lbl.position = Vector2(cx, cy); lbl.z_index = 30; lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_display_font(lbl, 21); lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92)); lbl.add_theme_constant_override("outline_size", 4)
	_pitch_overlay_layer.add_child(lbl); _callouts.append({"label": lbl, "life": 0.95, "max": 0.95})


func _on_player_substituted_visual(agent: MatchSimulationEngine.MatchAgent, prev_player: CharacterData) -> void:
	var dugout := Vector2(290.0 if agent.is_home else MatchSimulationEngine.PITCH_WIDTH - 290.0, MatchSimulationEngine.PITCH_HEIGHT + 6.0)
	var out_r := _renderer_scene.instantiate() as CharacterRenderer
	out_r.scale_mode = CharacterEnums.CharacterScaleMode.PITCH24; out_r.scale = Vector2(1.45, 1.45); out_r.position = agent.position; out_r.enable_idle_animation = false
	_players_layer.add_child(out_r); out_r.apply_appearance(_build_kit(prev_player.appearance, agent.is_home, agent.slot_role == CharacterEnums.PlayerPosition.GK))
	_walking_off.append({"node": out_r, "from": agent.position, "to": dugout, "timer": 0.0, "dur": 1.25})
	_walking_in[agent] = {"from": dugout, "timer": 0.0, "dur": 1.15}
	_show_sub_board(agent, prev_player)
	AudioManager.play_whistle()


func _build_sub_board_overlay() -> void:
	_sub_board_panel = PanelContainer.new()
	_sub_board_panel.visible = false
	_sub_board_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_board_panel.z_index = 45
	_sub_board_panel.anchor_left = 0.5; _sub_board_panel.anchor_right = 0.5
	_sub_board_panel.anchor_top = 1.0; _sub_board_panel.anchor_bottom = 1.0
	_sub_board_panel.offset_left = -215; _sub_board_panel.offset_right = 215
	_sub_board_panel.offset_top = -98; _sub_board_panel.offset_bottom = -60
	_sub_board_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.068, 0.062, 0.94), 9, 12, 6, Color.html("#34B36E"), 1))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_sub_board_panel.add_child(row)

	_sub_board_badge = Label.new()
	_sub_board_badge.text = "SUB"
	_sub_board_badge.add_theme_font_size_override("font_size", 15)
	_sub_board_badge.add_theme_color_override("font_color", Color.html("#34D399"))
	row.add_child(_sub_board_badge)

	_sub_board_in = Label.new()
	_sub_board_in.add_theme_font_size_override("font_size", 16)
	_sub_board_in.add_theme_color_override("font_color", Color.html("#86EFAC"))
	row.add_child(_sub_board_in)

	_sub_board_out = Label.new()
	_sub_board_out.add_theme_font_size_override("font_size", 16)
	_sub_board_out.add_theme_color_override("font_color", Color.html("#FDA4AF"))
	row.add_child(_sub_board_out)

	_pitch_overlay_layer.add_child(_sub_board_panel)


func _show_sub_board(agent: MatchSimulationEngine.MatchAgent, prev_player: CharacterData) -> void:
	if _sub_board_panel == null:
		return
	var accent: Color = Color.html("#34B36E") if agent.is_home else Color.html("#FB7185")
	_sub_board_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.055, 0.068, 0.062, 0.94), 9, 12, 6, accent, 1))
	_sub_board_badge.text = "HOME SUB" if agent.is_home else "AWAY SUB"
	_sub_board_badge.add_theme_color_override("font_color", accent.lightened(0.2))
	var in_num: int = SquadManager.get_jersey_number(agent.player) if agent.is_home else ((agent.index % 7) + 1)
	var out_num: int = SquadManager.get_jersey_number(prev_player) if agent.is_home else ((agent.index % 7) + 1)
	_sub_board_in.text = "IN #%d %s" % [in_num, _surname(agent.player.display_name)]
	_sub_board_out.text = "OUT #%d %s" % [out_num, _surname(prev_player.display_name)]
	_sub_board_timer = 2.2
	_sub_board_panel.visible = true
	_sub_board_panel.modulate.a = 1.0


func _on_player_substituted(agent: MatchSimulationEngine.MatchAgent) -> void:
	if _agent_node_map.has(agent):
		(_agent_node_map[agent] as CharacterRenderer).apply_appearance(_agent_kit(agent))
	if _agent_name_labels.has(agent):
		(_agent_name_labels[agent] as Label).text = _surname(agent.player.display_name)
	_lineup_cache_sig = ""; _cached_ratings_side = -1


func _on_half_time_started() -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_HT", {})
	AudioManager.play_whistle()
	var s := _engine.stats
	_ht_score_label.text = "%s  %d – %d  %s" % [_engine.home_club_name, s.home_goals, s.away_goals, _engine.away_club_name]
	_ht_stats_label.text = "Poss %d%%–%d%%  ·  Shots %d–%d  ·  Saves %d–%d  ·  Fouls %d–%d" % [s.get_home_possession_pct(), 100 - s.get_home_possession_pct(), s.home_shots, s.away_shots, s.home_saves, s.away_saves, s.home_fouls, s.away_fouls]
	for i in range(3): _style_emerald_pill(_team_talk_btns[i], i == 1)
	_ht_timer_fill.anchor_right = 1.0; _half_time_overlay.visible = true


func _on_second_half_started() -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_2H", {})
	_half_time_overlay.visible = false; _tunnel_walk_progress = 0.0; _kickoff_walk_dur = 1.25; _kickoff_walk_timer = 1.25


func _on_penalty_duel_started(att_home: bool, shooter: MatchSimulationEngine.MatchAgent, gk: MatchSimulationEngine.MatchAgent) -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_PEN_START", {
			"ah": att_home,
			"si": _engine.agents.find(shooter),
			"gi": _engine.agents.find(gk),
		})
	AudioManager.play_whistle()
	var PR := MatchOverlays.PenaltyGoalOverlay.PenaltyRole
	var local_is_home: bool = not (_mp_active and _mp_role == MultiplayerClient.Role.GUEST)
	var rmode: int = PR.SPECTATOR if spectator_live_feed_mode else (PR.ATTACKER if (att_home == local_is_home) else PR.DEFENDER)
	var shooter_kit: AppearanceConfig = _build_kit(shooter.player.appearance, shooter.is_home, false) if shooter != null else AppearanceConfig.new()
	var gk_kit: AppearanceConfig = _build_kit(gk.player.appearance, gk.is_home, true) if gk != null else AppearanceConfig.new()
	_penalty_overlay.open(rmode, _engine.match_minute, shooter, gk, shooter_kit, gk_kit, _engine.is_agent_captain(shooter))


func _on_penalty_side_locked(is_attacker: bool) -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_PEN_LOCK", {"a": is_attacker})
	if _penalty_overlay != null and _penalty_overlay.visible:
		_penalty_overlay.mark_side_locked(is_attacker)


func _on_penalty_resolved(_att_home: bool, aim_zone: int, shot_style: int, dive_zone: int, outcome: String) -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_PEN_RES", {"az": aim_zone, "ss": shot_style, "dz": dive_zone, "o": outcome})
	_penalty_overlay.play_result_and_hide(aim_zone, shot_style, dive_zone, outcome)


func _on_added_time_announced(extra: int) -> void:
	AudioManager.play_whistle(); _added_time_badge.text = "+%d'" % extra; _added_time_badge.visible = true


static func _strip_leading_clock(raw_line: String) -> String:
	var s: String = raw_line.strip_edges()
	var ap: int = s.find("'")
	if ap > 0 and ap <= 6:
		var prefix: String = s.substr(0, ap)
		var ok: bool = true
		for i in range(prefix.length()):
			var ch: String = prefix[i]
			if not (ch >= "0" and ch <= "9") and ch != "+":
				ok = false
				break
		if ok:
			s = s.substr(ap + 1).strip_edges()
			if s.begins_with("·") or s.begins_with("-") or s.begins_with(":"):
				s = s.substr(1).strip_edges()
	return s


func _on_commentary(line: String) -> void:
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_COMM", {"t": line})
	var clean: String = _strip_leading_clock(line)
	var info: Dictionary = _classify_commentary(clean)
	var badge: String = str(info["badge"])
	var col: Color = info["color"] as Color
	var hex: String = "#" + col.to_html(false)
	var min_txt: String = _engine.formatted_clock if _engine != null else "00'"

	# Color-coded BBCode entry in Feed drawer
	var formatted: String = "[color=#93A09A]%s[/color] [color=%s][b]%s[/b][/color]  %s" % [min_txt, hex, badge, clean]
	_commentary_lines.append(formatted)
	if _commentary_lines.size() > 50:
		_commentary_lines.pop_front()
	_commentary_box.text = "\n".join(_commentary_lines)

	# Update TV-1 Lower-Third Broadcast Ticker
	if _ticker_panel != null:
		_ticker_min_label.text = min_txt
		_ticker_badge_label.text = badge
		_ticker_badge_label.add_theme_color_override("font_color", col.lightened(0.22))
		_ticker_badge_style.bg_color = Color(col.r * 0.24, col.g * 0.24, col.b * 0.24, 0.92)
		_ticker_text_label.text = clean
		_ticker_base_accent = col
		if badge in ["GOAL", "SAVE", "RED", "CARD", "PEN", "VAR", "SUB", "MATCH"]:
			_ticker_flash_timer = 0.85
		_ticker_style.border_color = col


func _on_set_piece_spotlight(_sp_type: int, for_home: bool, _taker: MatchSimulationEngine.MatchAgent, role_tag: String, detail_text: String) -> void:
	if _ticker_panel == null:
		return
	var col: Color = Color.html("#34B36E") if for_home else Color.html("#FB7185")
	_ticker_min_label.text = _engine.formatted_clock if _engine != null else "00'"
	_ticker_badge_label.text = role_tag
	_ticker_badge_label.add_theme_color_override("font_color", col.lightened(0.24))
	_ticker_badge_style.bg_color = Color(col.r * 0.24, col.g * 0.24, col.b * 0.24, 0.94)
	_ticker_text_label.text = detail_text
	_ticker_base_accent = col
	_ticker_flash_timer = 0.85
	_ticker_style.border_color = col


func _on_match_finished() -> void:
	if _reward_paid: return
	_reward_paid = true
	if _is_mp_local_sim_host():
		MultiplayerClient.send_command("EV_FT", {"hg": _engine.stats.home_goals, "ag": _engine.stats.away_goals})
	AudioManager.play_whistle(); AudioManager.play_crowd_roar(); AudioManager.set_match_crowd_ambience(false)
	var local_is_home: bool = not (_mp_active and _mp_role == MultiplayerClient.Role.GUEST)
	var my_g: int = _engine.stats.home_goals if local_is_home else _engine.stats.away_goals
	var opp_g: int = _engine.stats.away_goals if local_is_home else _engine.stats.home_goals
	var reward: int = 300 if (_mp_active and my_g > opp_g) else (250 if my_g > opp_g else (140 if (_mp_active and my_g == opp_g) else (120 if my_g == opp_g else 75)))
	if _mp_active:
		_last_reward = reward; _summary_btn.visible = true; _pause_btn.disabled = true
		CollectionManager.add_coins(reward)
		_on_commentary("Online 1v1 Full Time · +%d coins" % reward)
		_kickoff_btn.text = "Back to Hub"
		_ft_overlay.open(_engine, reward, _agent_kit)
		return
	var lres: Dictionary = LeagueManager.record_user_match(_engine.stats.home_goals, _engine.stats.away_goals)
	if bool(lres.get("season_finished", false)):
		reward += int(lres.get("season_bonus", 0))
	_last_reward = reward; _summary_btn.visible = true; _pause_btn.disabled = true
	CollectionManager.begin_batch()
	var home_ids: Array = []
	for a in _engine.agents:
		if a.is_home:
			home_ids.append(a.player.player_id)
			if a.yellow_cards > 0: CollectionManager.record_yellow_card(a.player.player_id)
	CollectionManager.record_match_appearance(home_ids)
	CollectionManager.add_coins(250 if _engine.stats.home_goals > _engine.stats.away_goals else (120 if _engine.stats.home_goals == _engine.stats.away_goals else 60))
	CollectionManager.end_batch()
	var prev_r: int = int(lres.get("prev_rank", 1))
	var new_r: int = int(lres.get("new_rank", 1))
	var rank_note: String = "League table: %s -> %s" % [LeagueManager.format_ordinal(prev_r), LeagueManager.format_ordinal(new_r)]
	if bool(lres.get("season_finished", false)):
		rank_note = "Season complete (%s)! +%d bonus coins" % [LeagueManager.format_ordinal(new_r), int(lres.get("season_bonus", 0))]
	_on_commentary("%s · +%d coins" % [rank_note, reward])
	_kickoff_btn.text = "Play next match"
	_ft_overlay.open(_engine, reward, _agent_kit)


func _update_hud() -> void:
	var clk: String = _engine.formatted_clock
	if _last_clock_txt != clk:
		_last_clock_txt = clk
		_clock_label.text = clk
	var want_added: bool = _engine.in_added_time and _engine.active_added_minutes > 0
	if _added_time_badge.visible != want_added:
		_added_time_badge.visible = want_added
	var sc: String = "%d – %d" % [_engine.stats.home_goals, _engine.stats.away_goals]
	if _score_num_label.text != sc: _score_num_label.text = sc

	if _engine.phase == MatchCommand.MatchPhase.HALF_TIME:
		_ht_timer_fill.anchor_right = clampf(_engine.half_time_remaining / MatchSimulationEngine.HALF_TIME_INTERVAL_SECONDS, 0.0, 1.0)
		_ht_timer_label.text = "2nd half starts in %ds  (+8%% stamina recovery)" % ceili(_engine.half_time_remaining)
	if _engine.phase == MatchCommand.MatchPhase.PENALTY_DUEL and _penalty_overlay.visible:
		_penalty_overlay.update_timer(_engine.penalty_timer, MatchSimulationEngine.PENALTY_DECISION_SECONDS)
	if _engine.phase == MatchCommand.MatchPhase.VAR_CHECK and _var_overlay.visible:
		_var_overlay.update_progress(_engine.var_timer, MatchSimulationEngine.VAR_DURATION_SECONDS)

	if _right_panel.visible and (_right_tab == 1 or _right_tab == 2):
		_right_tab_accum += get_process_delta_time()
		if _right_tab_accum >= 0.45:
			_right_tab_accum = 0.0
			if _right_tab == 1: _refresh_live_ratings_pane()
			else: _refresh_live_lineups_pane()

	var pend_subs: int = _engine.get_pending_home_sub_count()
	var subs_left: int = maxi(0, MatchSimulationEngine.MAX_SUBS_PER_MATCH - _engine.home_subs_used - pend_subs)
	var subs_txt: String = ("Subs (%d) · %d queued" % [subs_left, pend_subs]) if pend_subs > 0 else ("Subs (%d)" % subs_left)
	if _last_subs_txt != subs_txt:
		_last_subs_txt = subs_txt
		_subs_btn.text = subs_txt
	var is_ft: bool = _engine.phase == MatchCommand.MatchPhase.FULL_TIME
	if _subs_btn.disabled != is_ft: _subs_btn.disabled = is_ft
	if _pause_btn.disabled != is_ft: _pause_btn.disabled = is_ft

	var h_stam_sum: int = 0; var a_stam_sum: int = 0
	for a in _engine.agents:
		if a.is_home: h_stam_sum += int(a.stamina)
		else: a_stam_sum += int(a.stamina)
	var hp: int = _engine.stats.get_home_possession_pct()
	var ref_txt: String = "Ref %d/5" % _engine.referee_strictness
	if _last_ref_txt != ref_txt:
		_last_ref_txt = ref_txt
		_ref_badge.text = ref_txt
	var strip_txt: String = "Corners %d–%d · FK %d–%d · Throws %d–%d · Off %d–%d · VAR %d" % [
		_engine.stats.home_corners, _engine.stats.away_corners, _engine.stats.home_free_kicks, _engine.stats.away_free_kicks,
		_engine.stats.home_throw_ins, _engine.stats.away_throw_ins, _engine.stats.home_offsides, _engine.stats.away_offsides, _engine.stats.var_checks
	]
	if _last_strip_txt != strip_txt:
		_last_strip_txt = strip_txt
		_set_piece_strip.text = strip_txt
	_update_stat_bar(_poss_row, hp, 100 - hp, "%")
	_update_stat_bar(_pass_row, _engine.stats.home_passes, _engine.stats.away_passes)
	_update_stat_bar(_shot_row, _engine.stats.home_shots, _engine.stats.away_shots)
	_update_stat_bar(_save_row, _engine.stats.home_saves, _engine.stats.away_saves)
	_update_stat_bar(_tackle_row, _engine.stats.home_tackles, _engine.stats.away_tackles)
	_update_stat_bar(_intercept_row, _engine.stats.home_interceptions, _engine.stats.away_interceptions)
	_update_stat_bar(_foul_row, _engine.stats.home_fouls, _engine.stats.away_fouls)
	_update_stat_bar(_stamina_row, int(h_stam_sum / 7), int(a_stam_sum / 7), "%")


func _set_right_tab(idx: int) -> void:
	_right_tab = idx
	_stats_pane.visible = idx == 0
	_ratings_pane.visible = idx == 1
	_lineups_pane.visible = idx == 2
	_feed_pane.visible = idx == 3
	_style_neutral_active_tab(_r_tab_stats_btn, idx == 0)
	_style_neutral_active_tab(_r_tab_ratings_btn, idx == 1)
	_style_neutral_active_tab(_r_tab_lineups_btn, idx == 2)
	_style_neutral_active_tab(_r_tab_feed_btn, idx == 3)
	if idx == 1:
		_cached_ratings_side = -1; _refresh_live_ratings_pane()
	elif idx == 2:
		_refresh_live_lineups_pane()


func _refresh_live_ratings_pane() -> void:
	if _engine.agents.is_empty(): return
	_rat_home_btn.text = _engine.home_club_name.split(" ")[0]
	_rat_away_btn.text = _engine.away_club_name.split(" ")[0]
	_style_neutral_active_tab(_rat_home_btn, _ratings_show_home)
	_style_neutral_active_tab(_rat_away_btn, not _ratings_show_home)

	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var home_win: bool = _engine.stats.home_goals > _engine.stats.away_goals
	var team_win: bool = home_win if _ratings_show_home else (not home_win and not is_draw)
	var accent: Color = Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))) if _ratings_show_home else Color.html(_away_kit_hex)

	var list: Array[MatchSimulationEngine.MatchAgent] = []
	for a in _engine.agents:
		if a.is_home == _ratings_show_home: list.append(a)
	list.sort_custom(func(x: MatchSimulationEngine.MatchAgent, y: MatchSimulationEngine.MatchAgent) -> bool: return x.compute_rating(team_win, is_draw) > y.compute_rating(team_win, is_draw))

	var side_key: int = 1 if _ratings_show_home else 0
	var need_rebuild: bool = _cached_ratings_side != side_key or _live_ratings_list.get_child_count() != list.size()
	if not need_rebuild:
		for a in list:
			if not _rating_row_cache.has(a.player.player_id): need_rebuild = true; break

	if need_rebuild:
		_cached_ratings_side = side_key; _rating_row_cache.clear()
		for n in _live_ratings_list.get_children(): n.queue_free()
		for a in list:
			var num: int = SquadManager.get_jersey_number(a.player) if a.is_home else ((a.index % 7) + 1)
			var card := PanelContainer.new(); card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 10, 7, 6, UiTheme.HAIRLINE, 1))
			var cap_a: MatchSimulationEngine.MatchAgent = a
			card.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					_detail_modal.open_for_match_scout(cap_a.player, SquadManager.get_jersey_number(cap_a.player) if cap_a.is_home else ((cap_a.index % 7) + 1), cap_a.is_home)
			)
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); card.add_child(row)
			var pf := PanelContainer.new(); pf.custom_minimum_size = Vector2(40, 42)
			pf.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 7, 1, 1, accent, 1))
			var vpc := SubViewportContainer.new(); vpc.custom_minimum_size = Vector2(36, 38); vpc.stretch = false; vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var vp := SubViewport.new(); vp.size = Vector2i(36, 38); vp.transparent_bg = true
			vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			var rend := _renderer_scene.instantiate() as CharacterRenderer; rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48
			rend.position = Vector2(18, 49); rend.scale = Vector2(1.05, 1.05); rend.enable_idle_animation = false
			vp.add_child(rend); rend.apply_appearance(_agent_kit(a)); vpc.add_child(vp); pf.add_child(vpc); row.add_child(pf)

			var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.size_flags_vertical = Control.SIZE_SHRINK_CENTER; info.add_theme_constant_override("separation", 3); row.add_child(info)
			var tl := HBoxContainer.new(); tl.add_theme_constant_override("separation", 5); info.add_child(tl)
			var pos_t := Label.new(); pos_t.text = a.slot_label; pos_t.custom_minimum_size = Vector2(22, 0); pos_t.add_theme_font_size_override("font_size", 14); pos_t.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); tl.add_child(pos_t)
			var ri: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(a.role_style)
			var rp := PanelContainer.new(); rp.size_flags_vertical = Control.SIZE_SHRINK_CENTER; rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rp.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_RAISED, 4, 4, 0, UiTheme.HAIRLINE, 1))
			var rl := Label.new(); rl.text = ri.short_code; rl.mouse_filter = Control.MOUSE_FILTER_IGNORE; rl.add_theme_font_size_override("font_size", 14); rl.add_theme_color_override("font_color", Color.html(ri.accent_hex)); rp.add_child(rl); tl.add_child(rp)
			var nm := Label.new(); nm.text = "#%d %s" % [num, _surname(a.player.display_name)]; nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.clip_text = true
			nm.add_theme_font_size_override("font_size", 19); nm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); tl.add_child(nm)
			var fl := UiTheme.make_flag_icon(a.player.nationality_code); fl.custom_minimum_size = Vector2(15, 10); tl.add_child(fl)

			var bl := HBoxContainer.new(); bl.add_theme_constant_override("separation", 5); info.add_child(bl)
			var st := ColorRect.new(); st.color = Color(1, 1, 1, 0.12); st.custom_minimum_size = Vector2(56, 5); st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var sf := ColorRect.new(); sf.color = UiTheme.POSITIVE; sf.anchor_right = 1.0; sf.anchor_bottom = 1.0; st.add_child(sf); bl.add_child(st)
			var pills := HBoxContainer.new(); pills.add_theme_constant_override("separation", 3); bl.add_child(pills)
			var r_pill := PanelContainer.new(); r_pill.custom_minimum_size = Vector2(40, 30); r_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var r_lbl := Label.new(); r_lbl.text = "6.2"; r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; r_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UiTheme.apply_display_font(r_lbl, 21); r_pill.add_child(r_lbl); row.add_child(r_pill)

			_rating_row_cache[a.player.player_id] = {"card": card, "stam": sf, "pills": pills, "r_lbl": r_lbl, "r_pill": r_pill}
			_live_ratings_list.add_child(card)

	for i in range(list.size()):
		var a := list[i]
		if not _rating_row_cache.has(a.player.player_id): continue
		var ui: Dictionary = _rating_row_cache[a.player.player_id] as Dictionary
		var card: PanelContainer = ui["card"] as PanelContainer
		_live_ratings_list.move_child(card, i)
		var r: float = a.compute_rating(team_win, is_draw)
		var r_col: Color = Color.html("#F2B738") if r >= 8.0 else (Color.html("#4ADE80") if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else Color.html("#FB7185")))
		var r_bg: Color = Color(0.28, 0.21, 0.06, 0.95) if r >= 8.0 else (Color(0.08, 0.28, 0.16, 0.95) if r >= 7.0 else (UiTheme.BG_RAISED if r >= 6.0 else Color(0.32, 0.10, 0.12, 0.95)))
		var r_lbl: Label = ui["r_lbl"] as Label; r_lbl.text = "%.1f" % r; r_lbl.add_theme_color_override("font_color", r_col)
		(ui["r_pill"] as PanelContainer).add_theme_stylebox_override("panel", UiTheme.make_panel(r_bg, 7, 4, 2, r_col * Color(1, 1, 1, 0.45), 1))
		var sf2: ColorRect = ui["stam"] as ColorRect; sf2.anchor_right = clampf(a.stamina / 100.0, 0.04, 1.0)
		sf2.color = UiTheme.POSITIVE if a.stamina >= 70.0 else (UiTheme.WARNING if a.stamina >= 45.0 else UiTheme.NEGATIVE)
		var pills_box: HBoxContainer = ui["pills"] as HBoxContainer
		for p in pills_box.get_children(): p.queue_free()
		if a.match_goals > 0: pills_box.add_child(_make_sidebar_pill("matchday", str(a.match_goals), Color(0.08, 0.30, 0.16, 1.0), Color.html("#4ADE80")))
		if a.match_assists > 0: pills_box.add_child(_make_sidebar_pill("pass", str(a.match_assists), Color(0.06, 0.24, 0.30, 1.0), Color.html("#67E8F9")))
		if _engine.is_agent_captain(a):
			var cap_b := PanelContainer.new(); cap_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap_b.add_theme_stylebox_override("panel", UiTheme.make_panel(Color.html("#FACC15"), 4, 3, 0, Color.html("#713F12"), 1))
			var cap_t := Label.new(); cap_t.text = "C"; cap_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap_t.add_theme_font_size_override("font_size", 11); cap_t.add_theme_color_override("font_color", Color.html("#111827"))
			cap_b.add_child(cap_t); pills_box.add_child(cap_b)
		if a.slot_role == CharacterEnums.PlayerPosition.GK and a.match_saves > 0: pills_box.add_child(_make_sidebar_pill("save", str(a.match_saves), Color(0.28, 0.21, 0.06, 1.0), Color.html("#F2B738")))
		elif a.match_tackles > 0: pills_box.add_child(_make_sidebar_pill("tackling", str(a.match_tackles), UiTheme.BG_RAISED, UiTheme.TEXT_SECONDARY))
		if a.sent_off: pills_box.add_child(_make_card_dot(Color.html("#EF4444")))
		elif a.yellow_cards > 0: pills_box.add_child(_make_card_dot(Color.html("#FACC15")))
		card.modulate = Color(1, 1, 1, 0.55) if a.sent_off else Color.WHITE


func _apply_responsive_match_hud() -> void:
	if _home_name_label == null:
		return
	var w: float = size.x
	var h: float = size.y
	var compact: bool = w < 1080.0
	var ultra: bool = w < 860.0
	_home_name_label.visible = not compact
	_away_name_label.visible = not compact
	_ref_badge.visible = not compact
	_drawer_toggle_btn.text = "" if ultra else "Stats"
	_drawer_toggle_btn.custom_minimum_size = Vector2(44 if ultra else 82, 42)
	_speed_btn.custom_minimum_size = Vector2(52 if ultra else 58, 42)
	if _pause_btn != null:
		_pause_btn.custom_minimum_size = Vector2(72 if ultra else 96, 42)
	if _ticker_log_hint != null:
		_ticker_log_hint.visible = not ultra
	if _tactics_tab_btn != null:
		var tab_h: float = 68.0 if h < 420.0 else 84.0
		_tactics_tab_btn.offset_bottom = -68.0
		_tactics_tab_btn.offset_top = -68.0 - tab_h
	if _tactics_drawer != null:
		var tw: float = minf(236.0, maxf(196.0, w * 0.28))
		_tactics_drawer.offset_right = tw
		var gap_y: float = 66.0 if h >= 440.0 else 60.0
		_tactics_drawer.offset_top = gap_y
		_tactics_drawer.offset_bottom = -gap_y
	if _right_panel != null:
		var rw: float = minf(384.0, maxf(272.0, w * 0.44))
		_right_panel.offset_left = -rw
		var gap_y2: float = 66.0 if h >= 440.0 else 60.0
		_right_panel.offset_top = gap_y2
		_right_panel.offset_bottom = -gap_y2
	if _subs_pill != null and _ticker_panel != null:
		var sp_w: float = 128.0 if ultra else 144.0
		_subs_pill.offset_left = -12.0 - sp_w
		_subs_pill.offset_right = -12.0
		_ticker_panel.offset_right = -12.0 - sp_w - 10.0


func _refresh_live_lineups_pane() -> void:
	if _engine.agents.is_empty(): return
	_lin_home_btn.text = _engine.home_club_name.split(" ")[0]
	_lin_away_btn.text = _engine.away_club_name.split(" ")[0]
	_style_neutral_active_tab(_lin_home_btn, _lineups_show_home)
	_style_neutral_active_tab(_lin_away_btn, not _lineups_show_home)
	var is_home: bool = _lineups_show_home
	var tac: TacticsConfig = _engine.home_tactics if is_home else _engine.away_tactics
	var club_name: String = _engine.home_club_name if is_home else _engine.away_club_name
	var accent: Color = Color.html(str(ClubIdentity.data.get("KitPrimaryHex", "#1FA968"))) if is_home else Color.html(_away_kit_hex)

	var h_agents: Array[MatchSimulationEngine.MatchAgent] = []; var a_agents: Array[MatchSimulationEngine.MatchAgent] = []
	var h_ovr_sum: float = 0.0; var a_ovr_sum: float = 0.0
	for a in _engine.agents:
		if a.is_home: h_agents.append(a); h_ovr_sum += float(a.player.overall) * a.role_fit
		else: a_agents.append(a); a_ovr_sum += float(a.player.overall) * a.role_fit
	var ags: Array[MatchSimulationEngine.MatchAgent] = h_agents if is_home else a_agents
	var home_ovr: int = int(roundf(h_ovr_sum / float(maxi(1, h_agents.size()))))
	var away_ovr: int = int(roundf(a_ovr_sum / float(maxi(1, a_agents.size()))))
	var form_def: Dictionary = MatchFormatConfig.get_formation_or_default(tac.formation_id)
	var shape_name: String = ("%s (Custom)" % str(form_def["name"])) if (is_home and SquadManager.has_custom_shape) else str(form_def["name"])

	var is_draw: bool = _engine.stats.home_goals == _engine.stats.away_goals
	var home_won: bool = _engine.stats.home_goals > _engine.stats.away_goals
	var team_win: bool = home_won if is_home else (not home_won and not is_draw)
	var avg_r: float = 0.0; var avg_st: float = 0.0
	for a in ags:
		avg_r += a.compute_rating(team_win, is_draw); avg_st += a.stamina
	if not ags.is_empty():
		avg_r /= float(ags.size()); avg_st /= float(ags.size())
	var subs_left: int = MatchSimulationEngine.MAX_SUBS_PER_MATCH - (_engine.home_subs_used if is_home else _engine.away_subs_used)

	var sig: String = "%d|%s|%d|%d|%d|%d|%s|%d|%d" % [
		1 if is_home else 0, club_name, _engine.home_subs_used, _engine.away_subs_used,
		tac.mentality, tac.pressing, tac.formation_id, tac.style, tac.tempo
	]
	if _lineup_cache_sig == sig and not _lineup_chip_cache.is_empty():
		if _lineup_hdr_refs.has("rating"):
			var rv_lbl: Label = _lineup_hdr_refs["rating"] as Label
			rv_lbl.text = "%.1f" % avg_r
			rv_lbl.add_theme_color_override("font_color", UiTheme.POSITIVE if avg_r >= 7.0 else UiTheme.TEXT_PRIMARY)
		if _lineup_hdr_refs.has("stamina"):
			var sv_lbl: Label = _lineup_hdr_refs["stamina"] as Label
			var st_i: int = int(roundf(avg_st))
			sv_lbl.text = "%d%%" % st_i
			sv_lbl.add_theme_color_override("font_color", UiTheme.POSITIVE if st_i >= 70 else (UiTheme.WARNING if st_i >= 45 else UiTheme.NEGATIVE))
		for a in ags:
			if not _lineup_chip_cache.has(a.player.player_id): continue
			var cref: Dictionary = _lineup_chip_cache[a.player.player_id] as Dictionary
			var r_val: float = a.compute_rating(team_win, is_draw)
			var r_txt: String = "%.1f" % r_val
			var rbl2: Label = cref["r_lbl"] as Label
			if rbl2.text != r_txt:
				var rc2: Color = Color.html("#F2B738") if r_val >= 8.0 else (Color.html("#4ADE80") if r_val >= 7.0 else (UiTheme.TEXT_PRIMARY if r_val >= 6.0 else Color.html("#FB7185")))
				rbl2.text = r_txt; rbl2.add_theme_color_override("font_color", rc2)
			var sf2: ColorRect = cref["sf"] as ColorRect
			sf2.anchor_right = clampf(a.stamina / 100.0, 0.05, 1.0)
			sf2.color = UiTheme.POSITIVE if a.stamina >= 70.0 else (UiTheme.WARNING if a.stamina >= 45.0 else UiTheme.NEGATIVE)
		return

	_lineup_cache_sig = sig
	_lineup_chip_cache.clear()
	_lineup_hdr_refs.clear()
	for n in _live_lineups_box.get_children(): n.queue_free()

	var hdr_card := PanelContainer.new()
	hdr_card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 10, 10, 5, accent * Color(1, 1, 1, 0.45), 1))
	var hv := VBoxContainer.new(); hv.add_theme_constant_override("separation", 4); hdr_card.add_child(hv)
	var hr := HBoxContainer.new(); hr.add_theme_constant_override("separation", 8); hv.add_child(hr)
	var badge := ClubBadgeControl.new(); badge.custom_minimum_size = Vector2(34, 34); badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_home: badge.apply_from_club(ClubIdentity.data)
	else: badge.apply(_away_badge_shape, _away_badge_emblem, _away_kit_hex, "#F8FAFC")
	hr.add_child(badge)
	var htv := VBoxContainer.new(); htv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; htv.add_theme_constant_override("separation", 0); hr.add_child(htv)
	var cn := Label.new(); cn.text = club_name; cn.clip_text = true; UiTheme.apply_display_font(cn, 23); cn.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); htv.add_child(cn)
	var fn := Label.new(); fn.text = shape_name; fn.clip_text = true; fn.add_theme_font_size_override("font_size", 15); fn.add_theme_color_override("font_color", accent.lightened(0.20)); htv.add_child(fn)
	var op := PanelContainer.new(); op.size_flags_vertical = Control.SIZE_SHRINK_CENTER; op.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 7, 8, 3, accent * Color(1, 1, 1, 0.7), 1))
	var ol := Label.new(); ol.text = "OVR %d" % (home_ovr if is_home else away_ovr); UiTheme.apply_display_font(ol, 19); ol.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); op.add_child(ol); hr.add_child(op)

	var obr := HBoxContainer.new(); obr.custom_minimum_size = Vector2(0, 4); obr.add_theme_constant_override("separation", 2)
	var osum: float = maxf(1.0, float(home_ovr + away_ovr))
	var hb := ColorRect.new(); hb.color = UiTheme.ACCENT if is_home else UiTheme.TEXT_MUTED * Color(1, 1, 1, 0.45); hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.size_flags_stretch_ratio = float(home_ovr) / osum; obr.add_child(hb)
	var ab := ColorRect.new(); ab.color = Color.html("#C4555A") if not is_home else UiTheme.TEXT_MUTED * Color(1, 1, 1, 0.45); ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ab.size_flags_stretch_ratio = float(away_ovr) / osum; obr.add_child(ab)
	hv.add_child(obr)

	var mr := HBoxContainer.new(); mr.add_theme_constant_override("separation", 6); hv.add_child(mr)
	var r_stat_box := _make_lineup_mini_stat("Rating", "%.1f" % avg_r, UiTheme.POSITIVE if avg_r >= 7.0 else UiTheme.TEXT_PRIMARY)
	var s_stat_box := _make_lineup_mini_stat("Stamina", "%d%%" % int(roundf(avg_st)), UiTheme.POSITIVE if avg_st >= 70.0 else (UiTheme.WARNING if avg_st >= 45.0 else UiTheme.NEGATIVE))
	_lineup_hdr_refs["rating"] = (r_stat_box.get_child(0) as HBoxContainer).get_child(1)
	_lineup_hdr_refs["stamina"] = (s_stat_box.get_child(0) as HBoxContainer).get_child(1)
	mr.add_child(r_stat_box)
	mr.add_child(s_stat_box)
	mr.add_child(_make_lineup_mini_stat("Subs left", "%d/%d" % [subs_left, MatchSimulationEngine.MAX_SUBS_PER_MATCH], UiTheme.TEXT_PRIMARY))
	_live_lineups_box.add_child(hdr_card)

	var pw: float = 316.0; var ph: float = 276.0
	var p_wrap := PanelContainer.new(); p_wrap.custom_minimum_size = Vector2(pw + 4.0, ph + 4.0); p_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p_wrap.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.TURF_BG, 10, 2, 2, UiTheme.TURF_LINE, 1))
	var pc := MiniFormationPitch.new(); pc.custom_minimum_size = Vector2(pw, ph); p_wrap.add_child(pc); _live_lineups_box.add_child(p_wrap)

	var slots: Array = SquadManager.get_active_slots() if is_home else (MatchFormatConfig.get_formation_or_default(tac.formation_id)["slots"] as Array)
	var centers: Array[Vector2] = []; centers.resize(ags.size())
	var P := CharacterEnums.PlayerPosition
	for band in [[P.GK, 0.88], [P.DEF, 0.64], [P.MID, 0.38], [P.ATT, 0.13]]:
		var row_idx: Array[int] = []
		for i in range(ags.size()):
			if ags[i].slot_role == int(band[0]): row_idx.append(i)
		if row_idx.is_empty(): continue
		row_idx.sort_custom(func(ai: int, bi: int) -> bool:
			var ax: float = (slots[ai]["normalized_pos"] as Vector2).x if ai < slots.size() else 0.5
			var bx: float = (slots[bi]["normalized_pos"] as Vector2).x if bi < slots.size() else 0.5
			return ax < bx
		)
		var ry: float = float(band[1]) * ph
		for k in range(row_idx.size()):
			var xf: float = 0.5 if row_idx.size() == 1 else ((0.30 if k == 0 else 0.70) if row_idx.size() == 2 else lerpf(0.17, 0.83, float(k) / float(row_idx.size() - 1)))
			centers[row_idx[k]] = Vector2(xf * pw, ry)

	for i in range(ags.size()):
		var a := ags[i]
		var cp: Vector2 = centers[i]
		var num: int = SquadManager.get_jersey_number(a.player) if is_home else ((a.index % 7) + 1)
		var r: float = a.compute_rating(team_win, is_draw)
		var holder := Control.new(); holder.position = Vector2(cp.x - 44.0, cp.y - 26.0); holder.custom_minimum_size = Vector2(88, 54); holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var p_chip := PanelContainer.new(); p_chip.position = Vector2(28, 2); p_chip.custom_minimum_size = Vector2(32, 32); p_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cap_la: MatchSimulationEngine.MatchAgent = a
		p_chip.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_detail_modal.open_for_match_scout(cap_la.player, SquadManager.get_jersey_number(cap_la.player) if cap_la.is_home else ((cap_la.index % 7) + 1), cap_la.is_home)
		)
		p_chip.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.07, 0.06, 0.90), 7, 1, 1, UiTheme.NEGATIVE if a.sent_off else accent, 1))
		var vpc := SubViewportContainer.new(); vpc.custom_minimum_size = Vector2(28, 28); vpc.stretch = false; vpc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new(); vp.size = Vector2i(28, 28); vp.transparent_bg = true; vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var rend := _renderer_scene.instantiate() as CharacterRenderer; rend.scale_mode = CharacterEnums.CharacterScaleMode.CARD48; rend.position = Vector2(14, 39); rend.scale = Vector2(0.84, 0.84); rend.enable_idle_animation = false
		vp.add_child(rend); rend.apply_appearance(_agent_kit(a)); vpc.add_child(vp); p_chip.add_child(vpc); holder.add_child(p_chip)

		var r_col: Color = Color.html("#F2B738") if r >= 8.0 else (Color.html("#4ADE80") if r >= 7.0 else (UiTheme.TEXT_PRIMARY if r >= 6.0 else Color.html("#FB7185")))
		var rb := PanelContainer.new(); rb.position = Vector2(56, 0); rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rb.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.06, 0.055, 0.95), 4, 3, 0, r_col * Color(1, 1, 1, 0.65), 1))
		var rbl := Label.new(); rbl.text = "%.1f" % r; rbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; rbl.add_theme_font_size_override("font_size", 12); rbl.add_theme_color_override("font_color", r_col); rb.add_child(rbl); holder.add_child(rb)

		if a.sent_off or a.yellow_cards > 0:
			var cd := _make_card_dot(Color.html("#EF4444") if a.sent_off else Color.html("#FACC15")); cd.position = Vector2(21, 1); holder.add_child(cd)
		elif a.match_goals > 0:
			var gd := PanelContainer.new(); gd.position = Vector2(18, 0); gd.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gd.add_theme_stylebox_override("panel", UiTheme.make_panel(Color.html("#14532D"), 5, 2, 0, Color.html("#4ADE80"), 1))
			var gl := Label.new(); gl.text = "%dG" % a.match_goals; gl.mouse_filter = Control.MOUSE_FILTER_IGNORE; gl.add_theme_font_size_override("font_size", 11); gl.add_theme_color_override("font_color", Color.html("#86EFAC")); gd.add_child(gl); holder.add_child(gd)

		var st := ColorRect.new(); st.position = Vector2(28, 35); st.size = Vector2(32, 3); st.color = Color(0, 0, 0, 0.72); st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sf := ColorRect.new(); sf.anchor_right = clampf(a.stamina / 100.0, 0.05, 1.0); sf.anchor_bottom = 1.0; sf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sf.color = UiTheme.POSITIVE if a.stamina >= 70.0 else (UiTheme.WARNING if a.stamina >= 45.0 else UiTheme.NEGATIVE); st.add_child(sf); holder.add_child(st)

		var tag := PanelContainer.new(); tag.position = Vector2(0, 38); tag.custom_minimum_size = Vector2(88, 15); tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.03, 0.04, 0.04, 0.92), 4, 2, 0))
		var tl := Label.new(); tl.text = "#%d %s" % [num, _surname(a.player.display_name)]; tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tl.clip_text = true; tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.add_theme_font_size_override("font_size", 11); tl.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); tag.add_child(tl); holder.add_child(tag)
		pc.add_child(holder)
		_lineup_chip_cache[a.player.player_id] = {"r_lbl": rbl, "sf": sf}

	var tac_head := Label.new(); tac_head.text = "Tactical setup"; tac_head.add_theme_font_size_override("font_size", 15); tac_head.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); _live_lineups_box.add_child(tac_head)
	var tg := GridContainer.new(); tg.columns = 2; tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tg.add_theme_constant_override("h_separation", 6); tg.add_theme_constant_override("v_separation", 4); _live_lineups_box.add_child(tg)
	tg.add_child(_make_tac_chip("style", "Style", TacticsConfig.style_label(tac.style), accent))
	tg.add_child(_make_tac_chip("tackling", "Tackling", TacticsConfig.tackling_label(tac.tackling), accent))
	tg.add_child(_make_tac_chip("marking", "Marking", "Man" if tac.marking == TacticsConfig.MarkingStyle.MAN_MARKING else "Zonal", accent))
	tg.add_child(_make_tac_meter("mentality", "Mentality", tac.mentality, accent))
	tg.add_child(_make_tac_meter("pressing", "Pressing", tac.pressing, accent))
	tg.add_child(_make_tac_meter("tempo", "Tempo", tac.tempo, accent))

	var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 6); _live_lineups_box.add_child(lr)
	lr.add_child(_make_line_pill("attack", "ATT", tac.attack_line))
	lr.add_child(_make_line_pill("midfield", "MID", tac.midfield_line))
	lr.add_child(_make_line_pill("defense", "DEF", tac.defense_line))

	var bench: Array[CharacterData] = _engine.home_bench if is_home else _engine.away_bench
	var bh_lbl := Label.new(); bh_lbl.text = "Bench (%d available)" % bench.size(); bh_lbl.add_theme_font_size_override("font_size", 17); bh_lbl.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); _live_lineups_box.add_child(bh_lbl)
	if bench.is_empty():
		var none := Label.new(); none.text = "No unused substitutes remaining"; none.add_theme_font_size_override("font_size", 15); none.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); _live_lineups_box.add_child(none)
	else:
		var bg := GridContainer.new(); bg.columns = 2; bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bg.add_theme_constant_override("h_separation", 6); bg.add_theme_constant_override("v_separation", 4); _live_lineups_box.add_child(bg)
		for bi in range(bench.size()):
			var bp: CharacterData = bench[bi]
			var b_num: int = SquadManager.get_jersey_number(bp) if is_home else (12 + bi)
			var br_info: PlayerRoleCatalog.RoleStyleInfo = PlayerRoleCatalog.get_info(bp.role_style)
			var bc := PanelContainer.new(); bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			bc.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 7, 7, 4, UiTheme.HAIRLINE, 1))
			bc.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					_detail_modal.open_for_match_scout(bp, b_num, is_home)
			)
			var bh := HBoxContainer.new(); bh.add_theme_constant_override("separation", 5); bc.add_child(bh)
			var bpos := Label.new(); bpos.text = CharacterEnums.position_to_str(bp.position); bpos.add_theme_font_size_override("font_size", 14); bpos.add_theme_color_override("font_color", Color.html(br_info.accent_hex)); bh.add_child(bpos)
			var bnm := Label.new(); bnm.text = "#%d %s" % [b_num, _surname(bp.display_name)]; bnm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bnm.clip_text = true; bnm.add_theme_font_size_override("font_size", 15); bnm.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); bh.add_child(bnm)
			var bovr := Label.new(); bovr.text = str(bp.overall); bovr.add_theme_font_size_override("font_size", 15); bovr.add_theme_color_override("font_color", UiTheme.TEXT_SECONDARY); bh.add_child(bovr)
			bg.add_child(bc)


static func _make_sidebar_pill(icon_name: String, txt: String, bg: Color, fg: Color) -> PanelContainer:
	var p := PanelContainer.new(); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_theme_stylebox_override("panel", UiTheme.make_panel(bg, 5, 4, 1))
	var h := HBoxContainer.new(); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_theme_constant_override("separation", 3); p.add_child(h)
	h.add_child(_make_small_icon(icon_name, fg, 15))
	var l := Label.new(); l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.add_theme_font_size_override("font_size", 14); l.add_theme_color_override("font_color", fg); h.add_child(l)
	return p


static func _make_card_dot(col: Color) -> PanelContainer:
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(8, 11); p.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiTheme.make_panel(col, 2, 0, 0, Color(0, 0, 0, 0.7), 1)); return p


static func _make_lineup_mini_stat(lbl_txt: String, val_txt: String, val_col: Color) -> PanelContainer:
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_CARD, 6, 6, 3))
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 4); box.add_child(h)
	var l := Label.new(); l.text = lbl_txt; l.add_theme_font_size_override("font_size", 14); l.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); h.add_child(l)
	var v := Label.new(); v.text = val_txt; v.add_theme_font_size_override("font_size", 15); v.add_theme_color_override("font_color", val_col); h.add_child(v)
	return box


static func _make_tac_meter(icon_name: String, lbl_txt: String, val: int, accent: Color) -> PanelContainer:
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 8, 8, 5, UiTheme.HAIRLINE, 1))
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 3); box.add_child(v)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 5); v.add_child(h)
	h.add_child(_make_small_icon(icon_name, accent.lightened(0.18), 13))
	var l1 := Label.new(); l1.text = lbl_txt; l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l1.add_theme_font_size_override("font_size", 14); l1.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); h.add_child(l1)
	var l2 := Label.new(); l2.text = str(val); l2.add_theme_font_size_override("font_size", 15); l2.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); h.add_child(l2)
	var tr := ColorRect.new(); tr.color = Color(1, 1, 1, 0.10); tr.custom_minimum_size = Vector2(0, 3)
	var fl := ColorRect.new(); fl.anchor_right = clampf(float(val) / 100.0, 0.04, 1.0); fl.anchor_bottom = 1.0; fl.color = accent; tr.add_child(fl); v.add_child(tr)
	return box


static func _make_line_pill(icon_name: String, tag: String, instr: int) -> PanelContainer:
	var col: Color = Color.html("#4ADE80") if instr == TacticsConfig.LineInstruction.PUSH_FORWARD else (Color.html("#60A5FA") if instr == TacticsConfig.LineInstruction.DROP_DEEP else UiTheme.TEXT_SECONDARY)
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 7, 6, 4, UiTheme.HAIRLINE, 1))
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 4); box.add_child(h)
	h.add_child(_make_small_icon(icon_name, UiTheme.TEXT_MUTED, 16))
	var l := Label.new(); l.text = "%s · %s" % [tag, TacticsConfig.line_label(instr)]; l.add_theme_font_size_override("font_size", 14); l.add_theme_color_override("font_color", col); h.add_child(l)
	return box


static func _make_tac_chip(icon_name: String, lbl_txt: String, val_txt: String, accent: Color) -> PanelContainer:
	var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_DEEP, 8, 8, 5, UiTheme.HAIRLINE, 1))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); box.add_child(h)
	h.add_child(_make_small_icon(icon_name, accent.lightened(0.18), 14))
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); h.add_child(v)
	var l1 := Label.new(); l1.text = lbl_txt; l1.add_theme_font_size_override("font_size", 14); l1.add_theme_color_override("font_color", UiTheme.TEXT_MUTED); v.add_child(l1)
	var l2 := Label.new(); l2.text = val_txt; l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l2.clip_text = true; l2.add_theme_font_size_override("font_size", 17); l2.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY); v.add_child(l2)
	return box


static func _surname(full_name: String) -> String:
	var parts: PackedStringArray = full_name.strip_edges().split(" ")
	return parts[parts.size() - 1] if not parts.is_empty() else full_name


func debug_get_engine() -> MatchSimulationEngine:
	return _engine


func debug_prepare_live_pitch() -> void:
	_waiting_for_kickoff = false
	_kickoff_walk_timer = 0.0
	_tunnel_walk_progress = 0.0
	_paused = true
	if _var_overlay != null: _var_overlay.visible = false
	if _goal_overlay != null: _goal_overlay.visible = false
	_engine._kickoff_freeze_timer = 0.0
	_engine.is_running = true
	_engine.phase = MatchCommand.MatchPhase.FIRST_HALF


func debug_step_and_sync(seconds: float) -> void:
	var steps: int = maxi(1, int(roundf(seconds * 60.0)))
	for _i in range(steps):
		_engine.step(1.0 / 60.0)
	_paused = true
	_process(1.0 / 60.0)


# ==============================================================================
# Live 1v1 WebSocket Multiplayer (Host 20Hz Snapshots + Guest 60FPS Interpolation)
# ==============================================================================

func _is_mp_remote_sim() -> bool:
	return _mp_active and (MultiplayerClient.server_authoritative or _mp_role == MultiplayerClient.Role.GUEST)


func _is_mp_local_sim_host() -> bool:
	return _mp_active and not MultiplayerClient.server_authoritative and _mp_role == MultiplayerClient.Role.HOST


func _build_mp_status_banner() -> void:
	_mp_status_banner = PanelContainer.new()
	_mp_status_banner.visible = false
	_mp_status_banner.z_index = 90
	_mp_status_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mp_status_banner.offset_top = 62
	_mp_status_banner.offset_left = -220
	_mp_status_banner.offset_right = 220
	_mp_status_banner.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.08, 0.16, 0.12, 0.94), 8, 12, 6, Color(0.20, 0.70, 0.43, 0.65), 1))
	_mp_status_label = Label.new()
	_mp_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mp_status_label.add_theme_font_size_override("font_size", 14)
	_mp_status_label.add_theme_color_override("font_color", Color.html("#86EFAC"))
	_mp_status_banner.add_child(_mp_status_label)
	add_child(_mp_status_banner)


func start_online_match(seed_val: int, local_role: int) -> void:
	_mp_active = true
	_mp_role = local_role
	_mp_snap_accum = 0.0
	_mp_last_wall_msec = Time.get_ticks_msec()
	_mp_guest_targets.clear()
	_mp_guest_has_snap = false
	_mp_disconnect_timer = 0.0
	_reward_paid = false
	_waiting_for_kickoff = false
	_paused = false
	_sim_speed = 1.0
	_speed_btn.text = "1x"
	_speed_btn.disabled = true
	_pause_btn.disabled = true
	_style_secondary_action(_pause_btn, "Live", "play")
	_kickoff_btn.visible = false
	_summary_btn.visible = false; _replay_btn.visible = false; _stop_goal_replay()
	_var_overlay.visible = false; _trauma = 0.0; _goal_banner_timer = 0.0; _was_goal_celeb = false
	_goal_overlay.visible = false; _half_time_overlay.visible = false; _penalty_overlay.visible = false
	_subs_overlay.visible = false; _ft_overlay.visible = false; _added_time_badge.visible = false
	_commentary_lines.clear(); _commentary_box.text = ""
	for c in _callouts: (c["label"] as Label).queue_free()
	_callouts.clear()

	var host_payload: Dictionary = MultiplayerClient.local_club_payload if local_role == MultiplayerClient.Role.HOST else MultiplayerClient.opponent_club_payload
	var guest_payload: Dictionary = MultiplayerClient.opponent_club_payload if local_role == MultiplayerClient.Role.HOST else MultiplayerClient.local_club_payload

	var host_d: Dictionary = MultiplayerClient.deserialize_squad_from_payload(host_payload)
	var guest_d: Dictionary = MultiplayerClient.deserialize_squad_from_payload(guest_payload)

	var host_club: Dictionary = host_d["club"] as Dictionary
	var guest_club: Dictionary = guest_d["club"] as Dictionary
	_mp_home_club_override = host_club.duplicate(true)
	_mp_away_club_override = guest_club.duplicate(true)
	_mp_home_shirts = (host_d.get("shirt_map", {}) as Dictionary).duplicate(true)
	_mp_away_shirts = (guest_d.get("shirt_map", {}) as Dictionary).duplicate(true)

	var host_form: Dictionary = _find_formation_by_id(str(host_d["formation_id"]))
	var guest_form: Dictionary = _find_formation_by_id(str(guest_d["formation_id"]))
	var home_lineup: Array = _build_mp_lineup(host_d["starters"] as Array, host_form)
	var away_lineup: Array = _build_mp_lineup(guest_d["starters"] as Array, guest_form)

	var home_name: String = str(host_club.get("ClubName", "Host FC"))
	var away_name: String = str(guest_club.get("ClubName", "Guest FC"))
	_away_kit_hex = str(guest_club.get("KitPrimaryHex", "#2563EB"))
	_away_kit_pattern = str(guest_club.get("KitPatternId", "solid"))
	_away_badge_shape = int(guest_club.get("BadgeShape", 1))
	_away_badge_emblem = int(guest_club.get("BadgeEmblem", 0))

	_home_badge.apply_from_club(host_club)
	_away_badge.apply_from_club(guest_club)
	_home_name_label.text = home_name
	_away_name_label.text = away_name
	_home_corner_hud.set_team_accent(Color.html(str(host_club.get("KitPrimaryHex", "#1FA968"))))
	_away_corner_hud.set_team_accent(Color.html(_away_kit_hex))

	_engine.penalty_remote_pvp = true
	_engine.start_match("PVP-%d" % seed_val, home_name, home_lineup, host_d["tactics"] as TacticsConfig, away_name, away_lineup, guest_d["tactics"] as TacticsConfig)
	_engine.set_home_specialist_roles(host_d["specialist_roles"] as Dictionary)
	_engine.set_away_specialist_roles(guest_d["specialist_roles"] as Dictionary)
	_engine.set_home_bench(host_d["subs"] as Array)
	_engine.set_away_bench(guest_d["subs"] as Array)

	_tunnel_walk_progress = 0.0; _kickoff_walk_dur = 1.0; _kickoff_walk_timer = 1.0
	_pitch_drawer.show_tactical_lines = GameSettings.default_tactical_lines
	_update_lines_button_visual()
	for w in _walking_off: (w["node"] as CharacterRenderer).queue_free()
	_walking_off.clear(); _walking_in.clear()
	_paused_by_subs = false; _sub_board_timer = 0.0
	if _sub_board_panel != null: _sub_board_panel.visible = false
	_rebuild_player_sprites()
	_refresh_live_control_states()

	if _mp_status_banner != null:
		_mp_status_banner.visible = true
		var role_txt: String = "HOST (Home)" if local_role == MultiplayerClient.Role.HOST else "GUEST (Away)"
		_mp_status_label.text = "ONLINE 1v1 · %s · Room %s · %d ms" % [role_txt, MultiplayerClient.room_code, MultiplayerClient.rtt_ms]


static func _find_formation_by_id(fid: String) -> Dictionary:
	var forms: Array[Dictionary] = MatchFormatConfig.get_formations()
	for f in forms:
		if str(f.get("id", "")) == fid:
			return f
	return forms[0]


static func _build_mp_lineup(starters: Array, form: Dictionary) -> Array:
	var slots: Array = form["slots"] as Array
	var gen := CharacterGenerator.new()
	var out: Array = []
	for i in range(slots.size()):
		var sl: Dictionary = slots[i] as Dictionary
		var p: CharacterData = (starters[i] as CharacterData) if i < starters.size() else gen.generate_by_id("MP-FALLBACK-%d" % i, int(sl["position"]), CharacterEnums.PlayerRarity.COMMON)
		out.append({"player": p, "slot": sl})
	return out


func _send_mp_snapshot() -> void:
	var ag_flat: Array = []
	for a in _engine.agents:
		ag_flat.append(snappedf(a.position.x, 0.5))
		ag_flat.append(snappedf(a.position.y, 0.5))
		ag_flat.append(snappedf(a.velocity.x, 1.0))
		ag_flat.append(snappedf(a.velocity.y, 1.0))
		ag_flat.append(snappedf(a.stamina, 0.5))
		ag_flat.append(1 if a.kick_anim_timer > 0.0 else 0)
		ag_flat.append(1 if a.sent_off else 0)
	var bo_idx: int = _engine.agents.find(_engine.ball_owner) if _engine.ball_owner != null else -1
	var snap: Dictionary = {
		"eps": snappedf(_engine.elapsed_play_seconds, 0.1),
		"a1": _engine.first_half_added_minutes,
		"a2": _engine.second_half_added_minutes,
		"ph": _engine.phase,
		"hg": _engine.stats.home_goals,
		"ag": _engine.stats.away_goals,
		"bp": [snappedf(_engine.ball_pos.x, 0.5), snappedf(_engine.ball_pos.y, 0.5)],
		"bv": [snappedf(_engine.ball_vel.x, 1.0), snappedf(_engine.ball_vel.y, 1.0)],
		"bh": snappedf(_engine.ball_height, 0.5),
		"bo": bo_idx,
		"gkh": _engine.gk_holding_ball,
		"tih": _engine.throw_in_holding_ball,
		"st": _engine.active_shot_type,
		"sif": _engine.shot_in_flight,
		"lth": _engine.last_touch_home,
		"lgh": _engine.last_goal_home,
		"htr": snappedf(_engine.half_time_remaining, 0.2),
		"pt": snappedf(_engine.penalty_timer, 0.1),
		"at": _engine.active_added_minutes,
		"iat": _engine.in_added_time,
		"ags": ag_flat,
		"stats": [
			_engine.stats.home_shots, _engine.stats.away_shots,
			_engine.stats.home_saves, _engine.stats.away_saves,
			_engine.stats.home_fouls, _engine.stats.away_fouls,
			_engine.stats.home_passes, _engine.stats.away_passes,
			_engine.stats.home_tackles, _engine.stats.away_tackles,
			_engine.stats.home_possession_time, _engine.stats.away_possession_time,
		],
		"tact": [
			_engine.home_tactics.mentality, _engine.home_tactics.pressing,
			_engine.away_tactics.mentality, _engine.away_tactics.pressing,
		],
		"subs": [_engine.home_subs_used, _engine.away_subs_used],
	}
	MultiplayerClient.send_snapshot(snap)


func _on_mp_snapshot_received(snap: Dictionary) -> void:
	if not _is_mp_remote_sim():
		return
	_engine.elapsed_play_seconds = float(snap.get("eps", _engine.elapsed_play_seconds))
	_engine.first_half_added_minutes = int(snap.get("a1", _engine.first_half_added_minutes))
	_engine.second_half_added_minutes = int(snap.get("a2", _engine.second_half_added_minutes))
	_engine.phase = int(snap.get("ph", _engine.phase))
	_engine.stats.home_goals = int(snap.get("hg", _engine.stats.home_goals))
	_engine.stats.away_goals = int(snap.get("ag", _engine.stats.away_goals))

	var bp: Variant = snap.get("bp", [])
	if bp is Array and (bp as Array).size() >= 2:
		_mp_guest_ball_target = Vector2(float(bp[0]), float(bp[1]))
		if not _mp_guest_has_snap:
			_engine.ball_pos = _mp_guest_ball_target
	var bv: Variant = snap.get("bv", [])
	if bv is Array and (bv as Array).size() >= 2:
		_engine.ball_vel = Vector2(float(bv[0]), float(bv[1]))
	_mp_guest_ball_h_target = float(snap.get("bh", 0.0))

	var bo_idx: int = int(snap.get("bo", -1))
	_engine.ball_owner = _engine.agents[bo_idx] if (bo_idx >= 0 and bo_idx < _engine.agents.size()) else null
	_engine.gk_holding_ball = bool(snap.get("gkh", false))
	_engine.throw_in_holding_ball = bool(snap.get("tih", false))
	_engine.active_shot_type = int(snap.get("st", 0))
	_engine.shot_in_flight = bool(snap.get("sif", false))
	_engine.last_touch_home = bool(snap.get("lth", true))
	_engine.last_goal_home = bool(snap.get("lgh", true))
	_engine.half_time_remaining = float(snap.get("htr", 0.0))
	_engine.penalty_timer = float(snap.get("pt", 0.0))
	_engine.active_added_minutes = int(snap.get("at", 0))
	_engine.in_added_time = bool(snap.get("iat", false))

	var ags: Variant = snap.get("ags", [])
	if ags is Array:
		var arr: Array = ags as Array
		var count: int = mini(_engine.agents.size(), int(arr.size() / 7))
		if _mp_guest_targets.size() != _engine.agents.size():
			_mp_guest_targets.resize(_engine.agents.size())
		for i in range(count):
			var base: int = i * 7
			var a: MatchSimulationEngine.MatchAgent = _engine.agents[i]
			var tp := Vector2(float(arr[base]), float(arr[base + 1]))
			_mp_guest_targets[i] = tp
			if not _mp_guest_has_snap:
				a.position = tp
			a.velocity = Vector2(float(arr[base + 2]), float(arr[base + 3]))
			a.stamina = float(arr[base + 4])
			a.kick_anim_timer = 0.12 if int(arr[base + 5]) == 1 else 0.0
			a.sent_off = int(arr[base + 6]) == 1

	var st_arr: Variant = snap.get("stats", [])
	if st_arr is Array and (st_arr as Array).size() >= 12:
		var s: Array = st_arr as Array
		_engine.stats.home_shots = int(s[0]); _engine.stats.away_shots = int(s[1])
		_engine.stats.home_saves = int(s[2]); _engine.stats.away_saves = int(s[3])
		_engine.stats.home_fouls = int(s[4]); _engine.stats.away_fouls = int(s[5])
		_engine.stats.home_passes = int(s[6]); _engine.stats.away_passes = int(s[7])
		_engine.stats.home_tackles = int(s[8]); _engine.stats.away_tackles = int(s[9])
		_engine.stats.home_possession_time = float(s[10]); _engine.stats.away_possession_time = float(s[11])

	var tact_arr: Variant = snap.get("tact", [])
	if tact_arr is Array and (tact_arr as Array).size() >= 4:
		_engine.home_tactics.mentality = int(tact_arr[0])
		_engine.home_tactics.pressing = int(tact_arr[1])
		_engine.away_tactics.mentality = int(tact_arr[2])
		_engine.away_tactics.pressing = int(tact_arr[3])

	var subs_arr: Variant = snap.get("subs", [])
	if subs_arr is Array and (subs_arr as Array).size() >= 2:
		_engine.home_subs_used = int(subs_arr[0])
		_engine.away_subs_used = int(subs_arr[1])

	_mp_guest_has_snap = true


func _interpolate_guest_frame(dt: float) -> void:
	if not _mp_guest_has_snap:
		return
	var alpha: float = clampf(dt * 18.0, 0.0, 1.0)
	if _engine.ball_pos.distance_squared_to(_mp_guest_ball_target) > 32400.0:
		_engine.ball_pos = _mp_guest_ball_target
	else:
		_engine.ball_pos = _engine.ball_pos.lerp(_mp_guest_ball_target, alpha)
	_engine.ball_height = lerpf(_engine.ball_height, _mp_guest_ball_h_target, alpha)
	for i in range(mini(_engine.agents.size(), _mp_guest_targets.size())):
		if _engine.agents[i].position.distance_squared_to(_mp_guest_targets[i]) > 32400.0:
			_engine.agents[i].position = _mp_guest_targets[i]
		else:
			_engine.agents[i].position = _engine.agents[i].position.lerp(_mp_guest_targets[i], alpha)


func _on_mp_command_received(packet: Dictionary) -> void:
	if not _mp_active:
		return
	var cmd_name: String = str(packet.get("cmd", ""))
	var data: Dictionary = packet.get("data", {}) as Dictionary

	if _is_mp_local_sim_host():
		match cmd_name:
			"SET_MENTALITY":
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_MENTALITY, false, int(data.get("v", 55))))
			"SET_PRESSING":
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SET_PRESSING, false, int(data.get("v", 55))))
			"SUBSTITUTE":
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.SUBSTITUTE, false, 0, str(data.get("out", "")), str(data.get("in", ""))))
				_engine.flush_pending_commands()
			"PENALTY_AIM":
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.PENALTY_AIM, false, int(data.get("v", 0))))
			"GK_DIVE":
				_engine.queue_command(MatchCommand.make(MatchCommand.CommandType.GK_DIVE, false, int(data.get("v", 0))))
	elif _is_mp_remote_sim():
		match cmd_name:
			"EV_SFX":
				_on_match_sound_triggered(int(data.get("k", 0)))
			"EV_CALLOUT":
				_on_pitch_callout(Vector2(float(data.get("x", 480.0)), float(data.get("y", 280.0))), str(data.get("t", "")), Color.html(str(data.get("c", "#EEF1EF"))))
			"EV_ADDED":
				_on_added_time_announced(int(data.get("e", 1)))
			"EV_VAR_START":
				_on_var_check_started(int(data.get("r", 0)), bool(data.get("h", true)), str(data.get("s", "")))
			"EV_VAR_RES":
				_on_var_check_resolved(int(data.get("r", 0)), bool(data.get("h", true)), str(data.get("o", "")), bool(data.get("ov", false)))
			"EV_COMM":
				_on_commentary(str(data.get("t", "")))
			"EV_GOAL":
				var si: int = int(data.get("si", -1))
				var ai: int = int(data.get("ai", -1))
				var sc: MatchSimulationEngine.MatchAgent = _engine.agents[si] if (si >= 0 and si < _engine.agents.size()) else null
				var asst: MatchSimulationEngine.MatchAgent = _engine.agents[ai] if (ai >= 0 and ai < _engine.agents.size()) else null
				if sc != null:
					_on_goal_scored(bool(data.get("h", true)), sc, asst)
			"EV_SUB":
				var ag_i: int = int(data.get("ai", -1))
				var in_id: String = str(data.get("in_id", ""))
				if ag_i >= 0 and ag_i < _engine.agents.size() and not in_id.is_empty():
					var ag: MatchSimulationEngine.MatchAgent = _engine.agents[ag_i]
					var prev_p: CharacterData = ag.player
					var bench: Array[CharacterData] = _engine.home_bench if ag.is_home else _engine.away_bench
					for bi in range(bench.size()):
						if bench[bi].player_id == in_id:
							ag.player = bench[bi]
							bench.remove_at(bi)
							break
					_on_player_substituted(ag)
					_on_player_substituted_visual(ag, prev_p)
			"EV_HT":
				_on_half_time_started()
			"EV_2H":
				_on_second_half_started()
			"EV_PEN_START":
				var si2: int = int(data.get("si", -1))
				var gi2: int = int(data.get("gi", -1))
				var sh: MatchSimulationEngine.MatchAgent = _engine.agents[si2] if (si2 >= 0 and si2 < _engine.agents.size()) else null
				var gk: MatchSimulationEngine.MatchAgent = _engine.agents[gi2] if (gi2 >= 0 and gi2 < _engine.agents.size()) else null
				_on_penalty_duel_started(bool(data.get("ah", true)), sh, gk)
			"EV_PEN_LOCK":
				_on_penalty_side_locked(bool(data.get("a", true)))
			"EV_PEN_RES":
				_on_penalty_resolved(true, int(data.get("az", 0)), int(data.get("ss", 0)), int(data.get("dz", 0)), str(data.get("o", "")))
			"EV_FT":
				_engine.stats.home_goals = int(data.get("hg", _engine.stats.home_goals))
				_engine.stats.away_goals = int(data.get("ag", _engine.stats.away_goals))
				_engine.phase = MatchCommand.MatchPhase.FULL_TIME
				_on_match_finished()


func _on_mp_opponent_left(in_match: bool, grace_sec: int, _reason: String) -> void:
	if not _mp_active or not in_match or _reward_paid:
		return
	if grace_sec > 0:
		_mp_disconnect_timer = float(grace_sec)
		if _mp_status_banner != null:
			_mp_status_banner.visible = true
			_mp_status_label.text = "Opponent disconnected — forfeit win in %ds..." % grace_sec
	else:
		_award_mp_forfeit_win()


func _award_mp_forfeit_win() -> void:
	if _reward_paid:
		return
	if _mp_role == MultiplayerClient.Role.HOST:
		_engine.stats.home_goals = maxi(_engine.stats.home_goals, 3)
	else:
		_engine.stats.away_goals = maxi(_engine.stats.away_goals, 3)
	_engine.phase = MatchCommand.MatchPhase.FULL_TIME
	_engine.is_running = false
	_on_commentary("Opponent disconnected — Match awarded by forfeit!")
	_on_match_finished()


func _on_mp_ping_updated(rtt: int) -> void:
	if _mp_active and _mp_disconnect_timer <= 0.0 and _mp_status_label != null:
		var role_txt: String = "HOST (Home)" if _mp_role == MultiplayerClient.Role.HOST else "GUEST (Away)"
		_mp_status_label.text = "ONLINE 1v1 · %s · Room %s · %d ms" % [role_txt, MultiplayerClient.room_code, rtt]
