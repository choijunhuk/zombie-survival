class_name PlayerSleep
extends Node
## 수면. 자는 동안 게임 시계만 빨리 돌리고 좀비는 평소 속도로 움직인다.
## 근처에 좀비가 오거나, 맞거나, 피로가 다 풀리면 깬다.

signal sleep_started
signal woke_up(reason: String)

## 이 거리 안에 좀비가 있으면 잘 수 없고, 자는 중이면 깬다(m).
@export var danger_radius: float = 15.0
## 자는 동안의 시계 배율. 60이면 현실 1초 = 게임 1시간.
@export var sleep_clock_scale: float = 60.0
## 피로가 이 값 이상이면 졸리지 않아서 잘 수 없다.
@export var not_sleepy_above: float = 95.0
## 자는 동안 화면을 가리는 정도.
@export var fade_alpha: float = 0.93

var is_sleeping: bool = false

@onready var _player: Player = get_parent() as Player


func _ready() -> void:
	# 자식의 _ready가 부모보다 먼저 돌아서 _player.health는 아직 비어 있다. 노드를 직접 찾는다.
	(_player.get_node("HealthComponent") as HealthComponent).damaged.connect(_on_damaged)


func _physics_process(_delta: float) -> void:
	if not is_sleeping:
		return
	if is_zombie_nearby():
		wake("좀비 소리에 깼다")
	elif _player.needs.fatigue >= 100.0:
		wake("푹 잤다")


func _unhandled_input(event: InputEvent) -> void:
	if is_sleeping and event.is_action_pressed(&"interact"):
		wake("")


func try_sleep() -> bool:
	if is_sleeping or GameState.is_game_over:
		return false
	if is_zombie_nearby():
		_notify("근처에 좀비가 있어 잘 수 없다")
		return false
	if _player.needs.fatigue >= not_sleepy_above:
		_notify("졸리지 않다")
		return false
	is_sleeping = true
	_player.needs.is_sleeping = true
	_player.set_controls_enabled(false)
	TimeManager.clock_scale = sleep_clock_scale
	get_tree().call_group(&"hud", &"set_fade", fade_alpha)
	_notify("E: 일어나기")
	sleep_started.emit()
	return true


func wake(reason: String) -> void:
	if not is_sleeping:
		return
	is_sleeping = false
	_player.needs.is_sleeping = false
	TimeManager.clock_scale = 1.0
	get_tree().call_group(&"hud", &"set_fade", 0.0)
	if not _player.health.is_dead():
		_player.set_controls_enabled(true)
	if not reason.is_empty():
		_notify(reason)
	woke_up.emit(reason)


func is_zombie_nearby() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"zombies"):
		var zombie := node as Node3D
		if zombie != null and zombie.global_position.distance_to(_player.global_position) <= danger_radius:
			return true
	return false


func _on_damaged(_amount: float, _from_position: Vector3) -> void:
	wake("공격받아 깼다")


func _notify(text: String) -> void:
	get_tree().call_group(&"hud", &"show_message", text, 2.5)
