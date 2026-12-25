class_name OrbitCamera
extends Node3D
## Mouse orbit rig for look-dev: left-drag orbits, wheel zooms, slow auto-turn when idle.
## The Camera3D child is placed at `distance` along the rig's local +Z.

@export var target: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var distance: float = 9.0
@export var min_distance: float = 2.5
@export var max_distance: float = 60.0
@export_range(-89.0, 0.0) var pitch_degrees: float = -14.0
@export var yaw_degrees: float = 35.0
@export var mouse_sensitivity: float = 0.25
@export var idle_spin_degrees_per_second: float = 0.0

@onready var _camera: Camera3D = $Camera3D

var _dragging: bool = false


func _ready() -> void:
	apply_view()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(min_distance, distance * 0.9)
			apply_view()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(max_distance, distance * 1.1)
			apply_view()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		yaw_degrees -= mm.relative.x * mouse_sensitivity
		pitch_degrees = clampf(pitch_degrees - mm.relative.y * mouse_sensitivity, -89.0, -2.0)
		apply_view()


func _process(delta: float) -> void:
	if not _dragging and idle_spin_degrees_per_second != 0.0:
		yaw_degrees += idle_spin_degrees_per_second * delta
		apply_view()


func apply_view() -> void:
	position = target
	rotation_degrees = Vector3(pitch_degrees, yaw_degrees, 0.0)
	_camera.position = Vector3(0.0, 0.0, distance)
