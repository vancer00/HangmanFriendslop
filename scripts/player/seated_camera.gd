class_name SeatedCamera
extends Camera3D

## First-person seated camera with clamped yaw (±115° to inspect West/East tables),
## pitch (-60° to +68°), RMB inspect zoom, and trauma-based shake / hit flinch.

@export var sensitivity: float = 0.0025
@export var base_fov: float = 72.0
@export var zoom_fov: float = 42.0
@export var max_yaw_deg: float = 115.0
@export var min_pitch_deg: float = -60.0
@export var max_pitch_deg: float = 68.0
@export var base_yaw_deg: float = 0.0

var yaw: float = 0.0
var pitch: float = -18.0
var trauma: float = 0.0
var flinch_offset: Vector2 = Vector2.ZERO
var is_zooming: bool = false
var look_locked: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	fov = base_fov
	rotation = Vector3(deg_to_rad(pitch), deg_to_rad(base_yaw_deg + yaw), 0.0)


func apply_mouse_motion(rel: Vector2) -> void:
	if look_locked:
		return
	yaw = clampf(yaw - rad_to_deg(rel.x * sensitivity), -max_yaw_deg, max_yaw_deg)
	pitch = clampf(pitch - rad_to_deg(rel.y * sensitivity), min_pitch_deg, max_pitch_deg)


func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func add_hit_flinch(kick_pitch: float = 8.0, kick_yaw: float = 0.0) -> void:
	flinch_offset = Vector2(kick_pitch, kick_yaw if kick_yaw != 0.0 else _rng.randf_range(-10.0, 10.0))
	add_trauma(0.55)


func _process(delta: float) -> void:
	var target_fov := zoom_fov if (is_zooming and not look_locked) else base_fov
	fov = lerpf(fov, target_fov, clampf(delta * 10.0, 0.0, 1.0))

	flinch_offset = flinch_offset.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	trauma = maxf(0.0, trauma - delta * 1.8)

	var shake := trauma * trauma
	var sx := _rng.randf_range(-1.0, 1.0) * shake * 2.2
	var sy := _rng.randf_range(-1.0, 1.0) * shake * 2.2
	var sr := _rng.randf_range(-1.0, 1.0) * shake * 2.5

	rotation = Vector3(
		deg_to_rad(clampf(pitch + flinch_offset.x + sx, -75.0, 78.0)),
		deg_to_rad(base_yaw_deg + yaw + flinch_offset.y + sy),
		deg_to_rad(sr)
	)
