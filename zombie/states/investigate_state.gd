extends ZombieState
## 소리가 난 곳이나 마지막으로 본 위치로 가서 둘러본다. 아무것도 없으면 배회한다.

@export var look_around_time: float = 3.0

var _arrived: bool = false
var _wait_left: float = 0.0


func enter() -> void:
	_arrived = false
	_wait_left = look_around_time
	zombie.set_move_target(zombie.investigate_position)


func think() -> void:
	if zombie.can_see_player():
		zombie.notice_player()
		return
	if not _arrived:
		_check_obstacle()


func physics_update(delta: float) -> void:
	if not _arrived:
		_arrived = zombie.move_along_path(zombie.data.move_speed)
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		zombie.change_state(&"Wander")


func _check_obstacle() -> void:
	var blocking: Node3D = zombie.find_blocking_obstacle()
	if blocking != null:
		zombie.obstacle = blocking
		zombie.change_state(&"Break")
