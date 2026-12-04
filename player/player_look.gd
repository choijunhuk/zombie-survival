class_name PlayerLook
extends Node3D
## 1인칭 시점 회전. 좌우는 부모(몸)를 돌리고, 상하는 이 노드(머리)만 돌린다.

## 마우스 1픽셀당 회전량(라디안).
@export var mouse_sensitivity: float = 0.002
@export var max_pitch_degrees: float = 85.0

## false면 마우스가 풀려 있고 시점이 돌지 않는다.
var look_enabled: bool = true
## UI가 열려 있는 동안에는 클릭으로 마우스를 다시 잡지 않는다.
var ui_open: bool = false

@onready var _body: Node3D = get_parent() as Node3D


func _ready() -> void:
	set_look_enabled(true)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_game_over or ui_open:
		return
	if event is InputEventMouseMotion:
		if look_enabled:
			_apply_look((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed(&"pause"):
		# 일시정지 메뉴가 생기기 전까지는 Esc가 마우스만 풀어 준다.
		set_look_enabled(not look_enabled)
	elif event is InputEventMouseButton and event.is_pressed() and not look_enabled:
		set_look_enabled(true)
		get_viewport().set_input_as_handled()


func set_look_enabled(enabled: bool) -> void:
	look_enabled = enabled
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE


func get_pitch() -> float:
	return rotation.x


func set_pitch(value: float) -> void:
	var limit: float = deg_to_rad(max_pitch_degrees)
	rotation.x = clampf(value, -limit, limit)


func _apply_look(relative: Vector2) -> void:
	_body.rotate_y(-relative.x * mouse_sensitivity)
	set_pitch(rotation.x - relative.y * mouse_sensitivity)
