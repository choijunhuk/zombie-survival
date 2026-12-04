extends ZombieState
## 플레이어를 쫓는다. 일정 시간 못 보면 마지막으로 본 위치를 조사한다.

var _unseen_time: float = 0.0


func enter() -> void:
	_unseen_time = 0.0
	zombie.set_move_target(zombie.last_seen_position)
	# 공격이나 문 부수기에서 돌아올 때는 다시 소리 지르지 않는다.
	if zombie.previous_state_name != &"Attack" and zombie.previous_state_name != &"Break":
		zombie.play_voice(PlaceholderSounds.alert())


func think() -> void:
	if zombie.can_see_player(true):
		_unseen_time = 0.0
		zombie.last_seen_position = zombie.get_player().global_position
		zombie.set_move_target(zombie.last_seen_position)
		if zombie.player_distance() <= zombie.data.attack_range:
			zombie.change_state(&"Attack")
			return

	var blocking: Node3D = zombie.find_blocking_obstacle()
	if blocking != null:
		zombie.obstacle = blocking
		zombie.change_state(&"Break")


func physics_update(delta: float) -> void:
	_unseen_time += delta
	if _unseen_time >= zombie.data.lose_sight_time:
		zombie.investigate_position = zombie.last_seen_position
		zombie.change_state(&"Investigate")
		return
	zombie.move_along_path(zombie.data.move_speed)
