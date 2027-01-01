extends Node

## Autoload singleton: Persistent user preferences (user://touchline_settings.json).
## Manages Minecraft-style GUI scale (content_scale_factor), audio levels, and display toggles.

const SAVE_PATH: String = "user://touchline_settings.json"

enum GuiScalePreset {
	AUTO = 0,
	X100 = 1,
	X125 = 2,
	X150 = 3,
	X175 = 4,
	X200 = 5,
}

const GUI_SCALE_LABELS: Array[String] = ["Auto", "1×", "1.25×", "1.5×", "1.75×", "2×"]
const GUI_SCALE_FACTORS: Array[float] = [0.0, 1.0, 1.25, 1.5, 1.75, 2.0]

signal changed

var gui_scale_preset: int = GuiScalePreset.AUTO
var master_muted: bool = false
var sfx_volume: float = 1.0
var crowd_volume: float = 1.0
const DEFAULT_MP_SERVER_URL: String = "wss://touchline-fc-worker.touchline-fc-worker.workers.dev"

var reduce_motion: bool = false
var default_tactical_lines: bool = false
var mp_server_url: String = DEFAULT_MP_SERVER_URL

var _loaded: bool = false


func _ready() -> void:
	ensure_loaded()
	apply_all.call_deferred()


func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_save()


func get_auto_gui_scale() -> float:
	if OS.has_feature("mobile"):
		var win_sz: Vector2i = DisplayServer.window_get_size()
		var max_dim: int = maxi(win_sz.x, win_sz.y)
		if max_dim >= 2200:
			return 1.08
		return 1.04
	return 1.0


func get_effective_gui_scale() -> float:
	var idx: int = clampi(gui_scale_preset, 0, GUI_SCALE_FACTORS.size() - 1)
	if idx == GuiScalePreset.AUTO:
		return get_auto_gui_scale()
	return GUI_SCALE_FACTORS[idx]


func get_preset_label(idx: int) -> String:
	var clamped: int = clampi(idx, 0, GUI_SCALE_LABELS.size() - 1)
	return GUI_SCALE_LABELS[clamped]


func set_gui_scale_preset(preset: int) -> void:
	var next: int = clampi(preset, 0, GUI_SCALE_FACTORS.size() - 1)
	if gui_scale_preset == next:
		return
	gui_scale_preset = next
	apply_gui_scale()
	save_now()
	changed.emit()


func step_gui_scale(delta: int) -> void:
	set_gui_scale_preset(clampi(gui_scale_preset + delta, 0, GUI_SCALE_FACTORS.size() - 1))


func set_master_muted(muted: bool) -> void:
	if master_muted == muted:
		return
	master_muted = muted
	apply_audio()
	save_now()
	changed.emit()


func set_sfx_volume(vol: float) -> void:
	var v: float = clampf(vol, 0.0, 1.0)
	if is_equal_approx(sfx_volume, v):
		return
	sfx_volume = v
	apply_audio()
	save_now()
	changed.emit()


func set_crowd_volume(vol: float) -> void:
	var v: float = clampf(vol, 0.0, 1.0)
	if is_equal_approx(crowd_volume, v):
		return
	crowd_volume = v
	apply_audio()
	save_now()
	changed.emit()


func set_reduce_motion(enabled: bool) -> void:
	if reduce_motion == enabled:
		return
	reduce_motion = enabled
	save_now()
	changed.emit()


func set_default_tactical_lines(enabled: bool) -> void:
	if default_tactical_lines == enabled:
		return
	default_tactical_lines = enabled
	save_now()
	changed.emit()


func set_mp_server_url(url: String) -> void:
	var clean: String = url.strip_edges()
	if clean.is_empty():
		clean = DEFAULT_MP_SERVER_URL
	if mp_server_url == clean:
		return
	mp_server_url = clean
	save_now()
	changed.emit()


func reset_defaults() -> void:
	gui_scale_preset = GuiScalePreset.AUTO
	master_muted = false
	sfx_volume = 1.0
	crowd_volume = 1.0
	reduce_motion = false
	default_tactical_lines = false
	apply_all()
	save_now()
	changed.emit()


func apply_all() -> void:
	apply_gui_scale()
	apply_audio()


func apply_gui_scale() -> void:
	var win: Window = get_tree().root if get_tree() != null else null
	if win == null:
		return
	var target: float = get_effective_gui_scale()
	if not is_equal_approx(win.content_scale_factor, target):
		win.content_scale_factor = target


func apply_audio() -> void:
	if AudioManager != null:
		AudioManager.apply_settings(master_muted, sfx_volume, crowd_volume)


func save_now() -> void:
	var payload: Dictionary = {
		"gui_scale_preset": gui_scale_preset,
		"master_muted": master_muted,
		"sfx_volume": sfx_volume,
		"crowd_volume": crowd_volume,
		"reduce_motion": reduce_motion,
		"default_tactical_lines": default_tactical_lines,
		"mp_server_url": mp_server_url,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameSettings: failed to write %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed as Dictionary
	gui_scale_preset = clampi(int(d.get("gui_scale_preset", GuiScalePreset.AUTO)), 0, GUI_SCALE_FACTORS.size() - 1)
	master_muted = bool(d.get("master_muted", false))
	sfx_volume = clampf(float(d.get("sfx_volume", 1.0)), 0.0, 1.0)
	crowd_volume = clampf(float(d.get("crowd_volume", 1.0)), 0.0, 1.0)
	reduce_motion = bool(d.get("reduce_motion", false))
	default_tactical_lines = bool(d.get("default_tactical_lines", false))
	mp_server_url = str(d.get("mp_server_url", DEFAULT_MP_SERVER_URL))
	if mp_server_url.is_empty() or (mp_server_url == "ws://127.0.0.1:8787" and not OS.is_debug_build()):
		mp_server_url = DEFAULT_MP_SERVER_URL
