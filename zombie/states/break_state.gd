extends ZombieState
## 길을 막는 문이나 바리케이드를 부순다. 부서지면 하던 일로 돌아간다.

var _timer: float = 0.0
var _return_state: StringName = &"Chase"


func enter() -> void:
	_timer = zombie.data.attack_windup
	_return_state = zombie.previous_state_name
	if _return_state != &"Chase" and _return_state != &"Investigate":
		_return_state = &"Investigate"


func think() -> void:
	if not _is_obstacle_blocking():
		_finish()
		return
	# 문 너머가 아니라 바로 옆에서 플레이어가 보이면 플레이어를 우선한다.
	if zombie.can_see_player(true) and zombie.player_distance() <= zombie.data.attack_range:
		zombie.change_state(&"Attack")


func physics_update(delta: float) -> void:
	if not _is_obstacle_blocking():
		_finish()
		return
	zombie.face_position(zombie.obstacle.global_position, delta)
	_timer -= delta
	if _timer <= 0.0:
		_timer = zombie.data.attack_interval
		zombie.struck.emit()
		zombie.play_voice(PlaceholderSounds.swipe())
		zombie.obstacle.call(&"take_zombie_hit", zombie.data.damage, zombie.global_position)


func _is_obstacle_blocking() -> bool:
	var target: Node3D = zombie.obstacle
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	return bool(target.call(&"is_blocking"))


func _finish() -> void:
	zombie.obstacle = null
	zombie.change_state(_return_state)
