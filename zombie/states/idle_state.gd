extends ZombieState
## 제자리에 서 있다가 잠시 뒤 배회한다.

@export var min_time: float = 2.0
@export var max_time: float = 5.0

var _time_left: float = 0.0


func enter() -> void:
	_time_left = randf_range(min_time, max_time)


func think() -> void:
	if zombie.can_see_player():
		zombie.notice_player()


func physics_update(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		zombie.change_state(&"Wander")
