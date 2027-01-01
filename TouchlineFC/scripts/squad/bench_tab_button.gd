class_name BenchTabButton
extends Button

## Drop-target tab button allowing drag-and-drop promotion/demotion between Subs and Reserves.

@export var target_reserves: bool = false
var _drop_hovering: bool = false


func _ready() -> void:
	set_process(false)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var valid: bool = typeof(data) == TYPE_STRING and not str(data).is_empty()
	if valid and not _drop_hovering:
		_drop_hovering = true
		modulate = Color(0.75, 1.15, 0.92, 1.0)
		set_process(true)
	return valid


func _process(_delta: float) -> void:
	if not _drop_hovering:
		set_process(false)
		return
	if not get_viewport().gui_is_dragging() or not get_global_rect().has_point(get_global_mouse_position()):
		_drop_hovering = false
		modulate = Color.WHITE
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _drop_hovering:
		_drop_hovering = false
		modulate = Color.WHITE
		set_process(false)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_drop_hovering = false
	modulate = Color.WHITE
	set_process(false)
	var pid: String = str(data)
	if pid.is_empty():
		return
	var is_sub: bool = SquadManager.sub_player_ids.has(pid)
	if target_reserves and is_sub:
		SquadManager.toggle_sub_reserve(pid)
	elif not target_reserves and not is_sub:
		SquadManager.toggle_sub_reserve(pid)
