class_name AimCursor
extends Node2D

signal aim_updated(dir: Vector2, pos: Vector2)
signal aim_released()

@export var base_sensitivity: float = 1.0
@export var base_speed: float = 1.0
@export var aim_zone_path: NodePath = NodePath("../../GameScreenControl/MainScreenMargin")

var sensitivity_mod: float = 1.0
var speed_mod: float = 1.0

var _aim_pos: Vector2 = Vector2.ZERO
var _active: bool = false
var _initialized: bool = false
var _glow_tween: Tween = null

@onready var _sprite: AnimatedSprite2D = $AimSprite
@onready var _anim_player: AnimationPlayer = $AimSprite/AnimPlayer
@onready var _aim_zone: MarginContainer = get_node(aim_zone_path)

func _ready() -> void:
	if _aim_zone == null:
		push_error("AimCursor: aim_zone_path no resuelve. Revisa el path en el inspector.")
		return
	var rect := _aim_zone.get_global_rect()
	if rect.size == Vector2.ZERO:
		push_warning("AimCursor: AimZone tiene tamaño 0. Reintentando...")
		await get_tree().process_frame
		rect = _aim_zone.get_global_rect()
		if rect.size == Vector2.ZERO:
			push_error("AimCursor: AimZone sigue siendo 0x0")
			return
	_aim_pos = rect.position + rect.size / 2.0
	position = _aim_pos
	_initialized = true

func _on_touch_moved(delta: Vector2) -> void:
	if not _initialized:
		return
	if _aim_zone == null:
		return
	var rect := _aim_zone.get_global_rect()
	if rect.size == Vector2.ZERO:
		return
	var prev := _aim_pos
	_aim_pos += delta * (base_sensitivity * sensitivity_mod * base_speed * speed_mod)
	_aim_pos = _aim_pos.clamp(rect.position, rect.end)
	position = _aim_pos

	var dir := _aim_pos - prev
	if dir.length() > 0.001:
		aim_updated.emit(dir.normalized(), _aim_pos)

func _on_touch_started(_pos: Vector2) -> void:
	_active = true

func _on_touch_ended() -> void:
	_active = false
	aim_released.emit()

func get_aim_zone_rect() -> Rect2:
	if _aim_zone == null:
		return Rect2()
	return _aim_zone.get_global_rect()

func get_aim_position() -> Vector2:
	return _aim_pos

func is_active() -> bool:
	return _active

# --- API para power items ---

func apply_modifier(mod: Dictionary) -> void:
	if mod.has("sensitivity"):
		sensitivity_mod = mod["sensitivity"]
	if mod.has("speed"):
		speed_mod = mod["speed"]
	if mod.has("shape"):
		_set_shape(mod["shape"])
	if mod.has("glow"):
		_set_glow(mod["glow"], mod.get("duration", 2.0))
	if mod.has("size"):
		var s: float = mod["size"]
		_sprite.scale = Vector2(s, s)

func reset_modifiers() -> void:
	sensitivity_mod = 1.0
	speed_mod = 1.0
	_set_shape("cross")
	_clear_glow()
	_sprite.scale = Vector2.ONE

# --- Shape via AnimationPlayer ---

func _set_shape(shape_name: String) -> void:
	if _anim_player.has_animation(shape_name):
		_anim_player.play(shape_name)
	else:
		push_warning("AimCursor: animación '%s' no existe en AnimPlayer" % shape_name)

func _set_glow(color: Color, duration: float) -> void:
	_kill_glow_tween()
	_sprite.modulate = color
	_glow_tween = create_tween()
	_glow_tween.tween_interval(duration)
	_glow_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.5)

func _clear_glow() -> void:
	_kill_glow_tween()
	_sprite.modulate = Color.WHITE

func _kill_glow_tween() -> void:
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
		_glow_tween = null   
