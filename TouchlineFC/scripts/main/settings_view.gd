class_name SettingsView
extends Control

## Dedicated Settings page backed by res://scenes/views/SettingsView.tscn.
## Exposes Minecraft-style GUI Scale (live content_scale_factor), audio sliders, and display prefs.

signal open_club_designer_requested

@onready var _columns: BoxContainer = %Columns
@onready var _version_badge: Label = %VersionBadge
@onready var _scale_readout: Label = %ScaleReadout
@onready var _canvas_meta: Label = %CanvasMeta
@onready var _scale_minus_btn: Button = %ScaleMinusButton
@onready var _scale_plus_btn: Button = %ScalePlusButton
@onready var _scale_btns: Array[Button] = [
	%ScaleAutoButton,
	%Scale100Button,
	%Scale125Button,
	%Scale150Button,
	%Scale175Button,
	%Scale200Button,
]
@onready var _reduce_motion_toggle: CheckButton = %ReduceMotionToggle
@onready var _default_lines_toggle: CheckButton = %DefaultLinesToggle
@onready var _mute_toggle: CheckButton = %MuteToggle
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_val_label: Label = %SfxValLabel
@onready var _crowd_slider: HSlider = %CrowdSlider
@onready var _crowd_val_label: Label = %CrowdValLabel
@onready var _test_sfx_btn: Button = %TestSfxButton
@onready var _customize_club_btn: Button = %CustomizeClubButton
@onready var _reset_btn: Button = %ResetSettingsButton
@onready var _status_label: Label = %StatusLabel

var _syncing: bool = false


func _ready() -> void:
	_version_badge.text = "v%s · Android & Web" % str(ProjectSettings.get_setting("application/config/version", "0.4.0"))

	_scale_minus_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameSettings.step_gui_scale(-1)
	)
	_scale_plus_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameSettings.step_gui_scale(1)
	)
	for i in range(_scale_btns.size()):
		var preset_idx: int = i
		_scale_btns[i].pressed.connect(func() -> void:
			AudioManager.play_click()
			GameSettings.set_gui_scale_preset(preset_idx)
		)

	_reduce_motion_toggle.toggled.connect(func(on: bool) -> void:
		if _syncing: return
		AudioManager.play_click()
		GameSettings.set_reduce_motion(on)
	)
	_default_lines_toggle.toggled.connect(func(on: bool) -> void:
		if _syncing: return
		AudioManager.play_click()
		GameSettings.set_default_tactical_lines(on)
	)
	_mute_toggle.toggled.connect(func(on: bool) -> void:
		if _syncing: return
		GameSettings.set_master_muted(on)
		if not on: AudioManager.play_click()
	)
	_sfx_slider.value_changed.connect(func(val: float) -> void:
		_sfx_val_label.text = "%d%%" % int(roundf(val))
		if _syncing: return
		GameSettings.set_sfx_volume(val / 100.0)
	)
	_crowd_slider.value_changed.connect(func(val: float) -> void:
		_crowd_val_label.text = "%d%%" % int(roundf(val))
		if _syncing: return
		GameSettings.set_crowd_volume(val / 100.0)
	)
	_test_sfx_btn.pressed.connect(func() -> void:
		if GameSettings.master_muted:
			_status_label.text = "Audio is muted — turn off 'Mute all audio' to preview SFX."
			return
		AudioManager.play_card_flip(CharacterEnums.PlayerRarity.EPIC)
		_status_label.text = "Played test SFX chime at %d%%." % int(roundf(GameSettings.sfx_volume * 100.0))
	)
	_customize_club_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_club_designer_requested.emit()
	)
	_reset_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameSettings.reset_defaults()
		_status_label.text = "Settings reset to defaults."
	)

	GameSettings.changed.connect(refresh)
	resized.connect(_on_resized)
	refresh()
	_on_resized()


func _exit_tree() -> void:
	if GameSettings.changed.is_connected(refresh):
		GameSettings.changed.disconnect(refresh)


func _on_resized() -> void:
	_columns.vertical = size.x < 860.0
	_update_canvas_readout()


func refresh() -> void:
	_syncing = true
	var preset: int = GameSettings.gui_scale_preset
	var eff: float = GameSettings.get_effective_gui_scale()
	var label_txt: String = GameSettings.get_preset_label(preset)
	_scale_readout.text = ("%s · %.2f×" % [label_txt, eff]) if preset == GameSettings.GuiScalePreset.AUTO else label_txt
	_scale_minus_btn.disabled = preset <= 0
	_scale_plus_btn.disabled = preset >= _scale_btns.size() - 1
	for i in range(_scale_btns.size()):
		_style_scale_pill(_scale_btns[i], i == preset)

	_reduce_motion_toggle.button_pressed = GameSettings.reduce_motion
	_default_lines_toggle.button_pressed = GameSettings.default_tactical_lines
	_mute_toggle.button_pressed = GameSettings.master_muted

	var sfx_pct: int = int(roundf(GameSettings.sfx_volume * 100.0))
	var crowd_pct: int = int(roundf(GameSettings.crowd_volume * 100.0))
	_sfx_slider.value = float(sfx_pct)
	_sfx_val_label.text = "%d%%" % sfx_pct
	_crowd_slider.value = float(crowd_pct)
	_crowd_val_label.text = "%d%%" % crowd_pct
	_sfx_slider.editable = not GameSettings.master_muted
	_crowd_slider.editable = not GameSettings.master_muted

	_update_canvas_readout()
	_syncing = false


func _update_canvas_readout() -> void:
	if _canvas_meta == null:
		return
	var sz: Vector2 = get_viewport_rect().size
	_canvas_meta.text = "Effective canvas: %d × %d" % [int(roundf(sz.x)), int(roundf(sz.y))]


static func _style_scale_pill(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", UiTheme.make_panel(Color(0.11, 0.30, 0.19, 0.96), 8, 8, 6, UiTheme.ACCENT, 2))
		btn.add_theme_stylebox_override("hover", UiTheme.make_panel(Color(0.13, 0.35, 0.22, 0.98), 8, 8, 6, UiTheme.ACCENT, 2))
		btn.add_theme_color_override("font_color", Color.html("#ECFDF5"))
	else:
		btn.remove_theme_stylebox_override("normal")
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_color_override("font_color")
