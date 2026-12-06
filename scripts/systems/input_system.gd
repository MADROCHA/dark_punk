class_name InputSystem
extends Node

signal touch_started(pos: Vector2, zone: String)
signal touch_moved(delta: Vector2, zone: String)
signal touch_ended(zone: String)
signal gesture_completed(type: String, zone: String)
signal zones_changed()
signal hold_confirm_started()
signal hold_confirm_cancelled()
signal hold_phase_changed(phase: int)

@export var move_zone_width: float = 140.0
@export var action_zone_width: float = 140.0
@export var swapped: bool = false
@export var swipe_min_distance: float = 30.0
@export var tap_max_time: float = 0.2
@export_range(0.3, 10.0, 0.1) var hold_trigger_time: float = 0.5
@export_range(0.1, 10.0, 0.1) var hold_confirm_time: float = 0.3
@export var hold_max_drift: float = 8.0

var _move_touch_index: int = -1
var _move_touch_origin: Vector2 = Vector2.ZERO
var _move_start_pos: Vector2 = Vector2.ZERO
var _move_start_time: float = 0.0
var _move_drifted: bool = false

var _action_touch_index: int = -1
var _action_touch_origin: Vector2 = Vector2.ZERO
var _action_start_pos: Vector2 = Vector2.ZERO
var _action_start_time: float = 0.0
var _action_drifted: bool = false

var _action_hold_timer: SceneTreeTimer = null
var _action_confirm_timer: SceneTreeTimer = null
var _action_hold_phase: int = 0  # 0=idle, 1=buffer, 2=confirming, 3=fired
var _action_hold_fired: bool = false

var _initialized: bool = false

func _ready() -> void:
	_initialized = true

func _input(event: InputEvent) -> void:
	if not _initialized:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_touch_start(event)
		else:
			_on_touch_end(event)
	elif event is InputEventScreenDrag:
		_on_touch_drag(event)

func _on_touch_start(e: InputEventScreenTouch) -> void:
	var zone := _get_zone_at(e.position)
	match zone:
		"MOVE":
			if _move_touch_index != -1:
				return
			_move_touch_index = e.index
			_move_touch_origin = e.position
			_move_start_pos = e.position
			_move_start_time = Time.get_ticks_msec() / 1000.0
			_move_drifted = false
			touch_started.emit(e.position, "MOVE")
		"ACTION":
			if _action_touch_index != -1:
				return
			_action_touch_index = e.index
			_action_touch_origin = e.position
			_action_start_pos = e.position
			_action_start_time = Time.get_ticks_msec() / 1000.0
			_action_drifted = false
			_action_hold_fired = false
			_set_hold_phase(1)
			touch_started.emit(e.position, "ACTION")
			_action_hold_timer = get_tree().create_timer(hold_trigger_time)
			_action_hold_timer.timeout.connect(_on_action_hold_timer)

func _on_touch_drag(e: InputEventScreenDrag) -> void:
	if e.index == _move_touch_index:
		var delta := e.position - _move_touch_origin
		_move_touch_origin = e.position
		if (e.position - _move_start_pos).length() > hold_max_drift:
			_move_drifted = true
		touch_moved.emit(delta, "MOVE")
	elif e.index == _action_touch_index:
		var delta := e.position - _action_touch_origin
		_action_touch_origin = e.position
		if (e.position - _action_start_pos).length() > hold_max_drift:
			_action_drifted = true
			_cancel_action_hold()
		touch_moved.emit(delta, "ACTION")

func _on_touch_end(e: InputEventScreenTouch) -> void:
	var is_cancel := e.index == -1
	var end_pos := e.position if not is_cancel else Vector2.ZERO

	if e.index == _move_touch_index or (is_cancel and _move_touch_index != -1):
		_move_touch_index = -1
		touch_ended.emit("MOVE")
		if not is_cancel:
			_detect_gesture(end_pos, "MOVE")

	if e.index == _action_touch_index or (is_cancel and _action_touch_index != -1):
		_action_touch_index = -1
		_cancel_action_hold()
		touch_ended.emit("ACTION")
		if not is_cancel and not _action_hold_fired:
			_detect_gesture(end_pos, "ACTION")

func _detect_gesture(end_pos: Vector2, zone: String) -> void:
	var is_move := zone == "MOVE"
	var start_time := _move_start_time if is_move else _action_start_time
	var start_pos := _move_start_pos if is_move else _action_start_pos

	var elapsed := Time.get_ticks_msec() / 1000.0 - start_time
	var delta := end_pos - start_pos
	var total_dist := delta.length()

	if elapsed < tap_max_time and total_dist < swipe_min_distance:
		gesture_completed.emit("TAP", zone)
	elif total_dist >= swipe_min_distance:
		if absf(delta.x) > absf(delta.y):
			gesture_completed.emit("SWIPE_H_LR" if delta.x > 0 else "SWIPE_H_RL", zone)
		else:
			gesture_completed.emit("SWIPE_V_TB" if delta.y > 0 else "SWIPE_V_BT", zone)

# --- Hold timer ---

func _set_hold_phase(phase: int) -> void:
	if _action_hold_phase == phase:
		return
	_action_hold_phase = phase
	hold_phase_changed.emit(_action_hold_phase)

func _on_action_hold_timer() -> void:
	if _action_touch_index == -1 or _action_drifted:
		return
	_set_hold_phase(2)
	hold_confirm_started.emit()
	_action_confirm_timer = get_tree().create_timer(hold_confirm_time)
	_action_confirm_timer.timeout.connect(_on_action_confirm_complete)

func _on_action_confirm_complete() -> void:
	if _action_touch_index == -1 or _action_drifted:
		return
	_action_hold_fired = true
	_set_hold_phase(3)
	gesture_completed.emit("HOLD", "ACTION")

func _cancel_action_hold() -> void:
	if _action_hold_phase == 2:
		hold_confirm_cancelled.emit()
	_set_hold_phase(0)
	if _action_hold_timer:
		_action_hold_timer.timeout.disconnect(_on_action_hold_timer)
		_action_hold_timer = null
	if _action_confirm_timer:
		_action_confirm_timer.timeout.disconnect(_on_action_confirm_complete)
		_action_confirm_timer = null

# --- Zonas ---

func _get_zone_at(pos: Vector2) -> String:
	var vp := get_viewport().get_visible_rect().size
	if vp == Vector2.ZERO:
		return ""

	var left_width := action_zone_width if swapped else move_zone_width
	var right_width := move_zone_width if swapped else action_zone_width
	var left_zone := "ACTION" if swapped else "MOVE"
	var right_zone := "MOVE" if swapped else "ACTION"

	if pos.x < left_width:
		return left_zone
	elif pos.x >= vp.x - right_width:
		return right_zone
	return ""

func get_move_zone_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	if vp == Vector2.ZERO:
		return Rect2()
	if swapped:
		return Rect2(Vector2(vp.x - move_zone_width, 0), Vector2(move_zone_width, vp.y))
	return Rect2(Vector2.ZERO, Vector2(move_zone_width, vp.y))

func get_action_zone_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	if vp == Vector2.ZERO:
		return Rect2()
	if swapped:
		return Rect2(Vector2.ZERO, Vector2(action_zone_width, vp.y))
	return Rect2(Vector2(vp.x - action_zone_width, 0), Vector2(action_zone_width, vp.y))

func swap_zones() -> void:
	swapped = not swapped
	zones_changed.emit()

func set_full_zone() -> void:
	move_zone_width = 480.0
	action_zone_width = 0.0
	zones_changed.emit()

func reset_full_zone() -> void:
	move_zone_width = 140.0
	action_zone_width = 140.0
	zones_changed.emit()
