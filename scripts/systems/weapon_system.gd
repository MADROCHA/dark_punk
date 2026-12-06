class_name WeaponSystem
extends Node

signal reload_started()
signal reload_completed(total_time: float)
signal ammo_changed(current: int, max: int)
signal fired(aim_pos: Vector2)
signal weapon_switched(weapon_id: String)

@export var auto_reload: bool = false

var weapon_defs: Dictionary = {}
var weapons: Dictionary = {}
var reserves: Dictionary = {}
var current_weapon_id: String = ""

var is_reloading: bool = false
var _reload_sequence: Array = []
var _current_phase: int = 0
var _reload_start_time: float = 0.0
var _first_shot_multiplier: float = 1.0

# --- Setup ---

func setup() -> void:
	weapon_defs = {
		"pistol": {
			"damage": 25,
			"mag_size": 8,
			"ammo_type": "bullet",
			"par_time": 1.5,
			"reload_sequence": [
				{"type": "SWIPE_H_LR", "zone": "ACTION"},
				{"type": "SWIPE_V_BT", "zone": "ACTION"},
				{"type": "TAP", "zone": "ACTION"},
			]
		},
		"shotgun": {
			"damage": 40,
			"mag_size": 2,
			"ammo_type": "shell",
			"par_time": 2.0,
			"reload_sequence": [
				{"type": "SWIPE_H_LR", "zone": "ACTION"},
				{"type": "TAP", "zone": "ACTION"},
			]
		},
	}
	reserves = {
		"bullet": 48,
		"shell": 12,
	}
	for id: String in weapon_defs:
		weapons[id] = weapon_defs[id]["mag_size"]
	current_weapon_id = "pistol"

func _ready() -> void:
	setup()

# --- Input handling ---

func _on_touch_started(zone: String) -> void:
	if zone != "ACTION" or is_reloading:
		return
	_try_fire()

func _on_gesture(type: String, zone: String) -> void:
	if type == "HOLD" and zone == "ACTION":
		_start_reload()
		return
	if is_reloading:
		_validate_reload_phase(type, zone)

# --- Fire ---

func _try_fire() -> void:
	if weapons[current_weapon_id] <= 0:
		if auto_reload:
			_start_reload()
		return
	var def := _get_def()
	var mag_size: int = def.get("mag_size", 0)
	weapons[current_weapon_id] -= 1
	var _damage: float = def.get("damage", 10) * _first_shot_multiplier
	_first_shot_multiplier = 1.0
	ammo_changed.emit(weapons[current_weapon_id], mag_size)
	fired.emit(_get_aim_pos())

# --- Reload ---

func _start_reload() -> void:
	if is_reloading:
		return
	var def := _get_def()
	if weapons[current_weapon_id] >= def.get("mag_size", 0):
		return
	var ammo_type: String = def.get("ammo_type", "bullet")
	if reserves.get(ammo_type, 0) <= 0:
		return
	is_reloading = true
	_reload_sequence = def.get("reload_sequence", [])
	_current_phase = 0
	_reload_start_time = Time.get_ticks_msec() / 1000.0
	reload_started.emit()

func _validate_reload_phase(type: String, zone: String) -> void:
	if _current_phase >= _reload_sequence.size():
		return
	var expected: Dictionary = _reload_sequence[_current_phase]
	var expected_type: String = expected.get("type", "")
	var expected_zone: String = expected.get("zone", "ANY")
	if type == expected_type and (expected_zone == "ANY" or zone == expected_zone):
		_current_phase += 1
		if _current_phase >= _reload_sequence.size():
			_finish_reload()

func _finish_reload() -> void:
	is_reloading = false
	var def := _get_def()
	var mag_size: int = def.get("mag_size", 0)
	var ammo_type: String = def.get("ammo_type", "bullet")
	var needed: int = mag_size - weapons[current_weapon_id]
	var reserve: int = reserves.get(ammo_type, 0)
	var actual: int = mini(needed, reserve)

	weapons[current_weapon_id] += actual
	reserves[ammo_type] = reserve - actual
	ammo_changed.emit(weapons[current_weapon_id], mag_size)
	reload_completed.emit(Time.get_ticks_msec() / 1000.0 - _reload_start_time)

# --- Weapon switch ---

func switch_weapon(weapon_id: String) -> void:
	if weapon_id not in weapons or is_reloading:
		return
	current_weapon_id = weapon_id
	weapon_switched.emit(weapon_id)
	ammo_changed.emit(weapons[weapon_id], _get_def().get("mag_size", 0))

# --- Helpers ---

func _get_def() -> Dictionary:
	return weapon_defs.get(current_weapon_id, {})

func _get_aim_pos() -> Vector2:
	var aim_cursor: Node = get_node_or_null("../AimCursor")
	if aim_cursor and aim_cursor.has_method("get_aim_position"):
		return aim_cursor.get_aim_position()
	return Vector2.ZERO

# --- API para power items / DataSystem ---

func add_reserve(ammo_type: String, amount: int) -> void:
	if amount <= 0:
		return
	reserves[ammo_type] = reserves.get(ammo_type, 0) + amount

func set_first_shot_multiplier(mult: float) -> void:
	_first_shot_multiplier = mult
