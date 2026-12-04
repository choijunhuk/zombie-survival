class_name PlayerInteraction
extends Node
## 화면 중앙으로 짧게 레이를 쏴서 바라보는 상호작용 대상을 찾고, E/F 입력을 전달한다.

## 상호작용이 닿는 거리(m).
@export var reach: float = 2.0

## 지금 바라보는 대상. 없으면 null.
var current: Interactable = null

@onready var _player: Player = get_parent() as Player
@onready var _camera: Camera3D = $"../Head/Camera3D"


func _physics_process(_delta: float) -> void:
	current = _find_target()


func _unhandled_input(event: InputEvent) -> void:
	if current == null or not _player.controls_enabled or _player.look.ui_open:
		return
	if event.is_action_pressed(&"interact"):
		current.interact(_player)
	elif event.is_action_pressed(&"interact_secondary"):
		current.interact_secondary(_player)


func get_prompt_text() -> String:
	if current == null or not is_instance_valid(current):
		return ""
	return current.get_prompt_text()


func _find_target() -> Interactable:
	var from: Vector3 = _camera.global_position
	var to: Vector3 = from - _camera.global_transform.basis.z * reach
	# 벽(1)에 가리면 그 뒤의 대상은 잡히지 않는다.
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 8)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var node := hit["collider"] as Node
	if node == null:
		return null
	return node.get_node_or_null("Interactable") as Interactable
