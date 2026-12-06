class_name GameController
extends Node

@onready var input_system: InputSystem = $InputSystem
@onready var aim_cursor: AimCursor = $AimCursor
@onready var weapon_system: WeaponSystem = $WeaponSystem
@onready var debug_system: DebugSystem = $DebugSystem
@onready var data_system: DataSystem = $DataSystem

var move_zone_rect: Rect2 = Rect2()
var action_zone_rect: Rect2 = Rect2()
var aim_zone_rect: Rect2 = Rect2()

var _last_move_gesture: String = ""
var _last_action_gesture: String = ""

func _ready() -> void:
	if input_system == null or aim_cursor == null:
		push_error("GameController: InputSystem o AimCursor no encontrados")
		return

	# Input -> AimCursor
	input_system.touch_moved.connect(_on_touch_moved)
	input_system.touch_started.connect(_on_touch_started)
	input_system.touch_ended.connect(_on_touch_ended)

	# Input -> WeaponSystem
	input_system.gesture_completed.connect(_on_gesture_completed)

	# Weapon -> Debug
	if weapon_system:
		weapon_system.ammo_changed.connect(_push_info_to_debug)
		weapon_system.reload_started.connect(_push_info_to_debug)
		weapon_system.reload_completed.connect(_push_info_to_debug)
		weapon_system.fired.connect(_push_info_to_debug)
		weapon_system.weapon_switched.connect(_push_info_to_debug)

	# Hold phases -> Debug
	input_system.hold_phase_changed.connect(_push_info_to_debug)
	input_system.hold_confirm_started.connect(_push_info_to_debug)
	input_system.hold_confirm_cancelled.connect(_push_info_to_debug)

	# Zonas para debug
	input_system.zones_changed.connect(_refresh_zones)
	_refresh_zones()

	await get_tree().process_frame
	aim_zone_rect = aim_cursor.get_aim_zone_rect()
	_push_zones_to_debug()
	_push_info_to_debug()

# --- Input handlers ---

func _on_touch_moved(delta: Vector2, zone: String) -> void:
	if zone == "MOVE":
		aim_cursor._on_touch_moved(delta)

func _on_touch_started(pos: Vector2, zone: String) -> void:
	if zone == "MOVE":
		aim_cursor._on_touch_started(pos)
	elif zone == "ACTION" and weapon_system:
		weapon_system._on_touch_started(zone)
	_push_info_to_debug()

func _on_touch_ended(zone: String) -> void:
	if zone == "MOVE":
		aim_cursor._on_touch_ended()
	_push_info_to_debug()

func _on_gesture_completed(type: String, zone: String) -> void:
	if zone == "MOVE":
		_last_move_gesture = type
	elif zone == "ACTION":
		_last_action_gesture = type
	if weapon_system:
		weapon_system._on_gesture(type, zone)
	_push_info_to_debug()

# --- Zones ---

func _refresh_zones() -> void:
	move_zone_rect = input_system.get_move_zone_rect()
	action_zone_rect = input_system.get_action_zone_rect()
	_push_zones_to_debug()

func _push_zones_to_debug() -> void:
	if debug_system == null:
		return
	debug_system.update_zones(move_zone_rect, action_zone_rect, aim_zone_rect)

# --- Info para debug ---

func _push_info_to_debug(_arg1 = null, _arg2 = null) -> void:
	if debug_system == null:
		return
	var info := {
		"last_move_gesture": _last_move_gesture,
		"last_action_gesture": _last_action_gesture,
		"aim_pos": aim_cursor.get_aim_position(),
		"hold_phase": input_system._action_hold_phase,
	}
	if weapon_system:
		var def: Dictionary = weapon_system._get_def()
		var ammo_type: String = def.get("ammo_type", "bullet")
		info["weapon_id"] = weapon_system.current_weapon_id
		info["weapon_ammo"] = weapon_system.weapons.get(weapon_system.current_weapon_id, 0)
		info["weapon_mag"] = def.get("mag_size", 0)
		info["weapon_reserve"] = weapon_system.reserves.get(ammo_type, 0)
		info["is_reloading"] = weapon_system.is_reloading
		info["reload_phase"] = weapon_system._current_phase
		info["reload_total"] = weapon_system._reload_sequence.size()
		info["auto_reload"] = weapon_system.auto_reload
	debug_system.update_info(info)
