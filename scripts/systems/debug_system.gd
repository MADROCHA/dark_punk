class_name DebugSystem
extends Node2D

@export var enabled: bool = true

var move_zone_rect: Rect2 = Rect2()
var action_zone_rect: Rect2 = Rect2()
var aim_zone_rect: Rect2 = Rect2()

var last_move_gesture: String = ""
var last_action_gesture: String = ""
var aim_pos: Vector2 = Vector2.ZERO
var weapon_id: String = ""
var weapon_ammo: int = 0
var weapon_mag: int = 0
var weapon_reserve: int = 0
var is_reloading: bool = false
var reload_phase: int = 0
var reload_total: int = 0
var auto_reload: bool = false
var hold_phase_debug: int = 0

func update_zones(move: Rect2, action: Rect2, aim: Rect2) -> void:
	move_zone_rect = move
	action_zone_rect = action
	aim_zone_rect = aim
	queue_redraw()

func update_info(info: Dictionary) -> void:
	last_move_gesture = info.get("last_move_gesture", last_move_gesture)
	last_action_gesture = info.get("last_action_gesture", last_action_gesture)
	aim_pos = info.get("aim_pos", aim_pos)
	weapon_id = info.get("weapon_id", weapon_id)
	weapon_ammo = info.get("weapon_ammo", weapon_ammo)
	weapon_mag = info.get("weapon_mag", weapon_mag)
	weapon_reserve = info.get("weapon_reserve", weapon_reserve)
	is_reloading = info.get("is_reloading", is_reloading)
	reload_phase = info.get("reload_phase", reload_phase)
	reload_total = info.get("reload_total", reload_total)
	auto_reload = info.get("auto_reload", auto_reload)
	hold_phase_debug = info.get("hold_phase", hold_phase_debug)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.pressed and event.keycode == KEY_F1:
		enabled = not enabled
		queue_redraw()

func _draw() -> void:
	if not enabled:
		return

	var font := ThemeDB.fallback_font
	var fs := 14

	# --- MOVE zone (verde) ---
	if move_zone_rect.size != Vector2.ZERO:
		draw_rect(move_zone_rect, Color(0, 1, 0, 0.08), true)
		draw_rect(move_zone_rect, Color(0, 1, 0, 0.5), false, 1.0)
		var p := move_zone_rect.position
		draw_string(font, p + Vector2(4, 14), "MOVE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 1, 0, 0.9))
		draw_string(font, p + Vector2(4, 30), last_move_gesture, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 1, 0, 0.6))

	# --- ACTION zone (naranja) ---
	if action_zone_rect.size != Vector2.ZERO:
		draw_rect(action_zone_rect, Color(1, 0.5, 0, 0.08), true)
		draw_rect(action_zone_rect, Color(1, 0.5, 0, 0.5), false, 1.0)
		var p := action_zone_rect.position
		draw_string(font, p + Vector2(4, 14), "ACTION", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.5, 0, 0.9))
		var gesture_text := "" if hold_phase_debug == 3 else last_action_gesture
		draw_string(font, p + Vector2(4, 30), gesture_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.5, 0, 0.6))
		var hold_text := ""
		match hold_phase_debug:
			1: hold_text = "buffer..."
			2: hold_text = "CONFIRMING"
			3: hold_text = "RELOAD!"
		if hold_text != "":
			draw_string(font, p + Vector2(4, 46), hold_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.5, 0, 0.7))

	# --- AIM ZONE (magenta) ---
	if aim_zone_rect.size != Vector2.ZERO:
		draw_rect(aim_zone_rect, Color(1, 0, 1, 0.08), true)
		draw_rect(aim_zone_rect, Color(1, 0, 1, 0.5), false, 1.0)
		var p := aim_zone_rect.position
		draw_string(font, p + Vector2(4, 14), "AIM", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0, 1, 0.9))
		draw_string(font, p + Vector2(4, 30), "pos: %d,%d" % [int(aim_pos.x), int(aim_pos.y)], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0, 1, 0.6))

	# --- Weapon info (arriba a la derecha) ---
	var info_x: float = 480.0 - 130.0
	var info_y: float = 100.0
	var line_h: float = 16.0

	var bg := Rect2(info_x - 6, info_y - 12, 136.0, line_h * 6 + 8)
	draw_rect(bg, Color(0, 0, 0, 0.7), true)

	var c_white := Color(1, 1, 1, 0.9)
	var c_green := Color(0.4, 1, 0.4, 0.9)
	var c_orange := Color(1, 0.7, 0.3, 0.9)
	var c_yellow := Color(1, 1, 0, 1.0)

	var y := info_y
	draw_string(font, Vector2(info_x, y), weapon_id, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c_white)
	y += line_h
	draw_string(font, Vector2(info_x, y), "ammo: %d/%d" % [weapon_ammo, weapon_mag], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c_yellow)
	y += line_h
	draw_string(font, Vector2(info_x, y), "res: %d" % weapon_reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c_white)
	y += line_h
	if is_reloading:
		draw_string(font, Vector2(info_x, y), "RELOAD %d/%d" % [reload_phase, reload_total], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c_orange)
	else:
		draw_string(font, Vector2(info_x, y), "IDLE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c_green)
	y += line_h
	draw_string(font, Vector2(info_x, y), "auto: %s" % ("ON" if auto_reload else "OFF"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c_white)
