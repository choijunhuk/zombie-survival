extends ZombieState
## 사거리 안의 플레이어를 일정 간격으로 때린다.

## 사거리를 이만큼 벗어나야 추적으로 돌아간다. 경계에서 상태가 떨리는 것을 막는다.
@export var leave_range_factor: float = 1.3
## 타격 순간에는 사거리를 조금 넉넉하게 본다.
@export var strike_range_factor: float = 1.2

var _timer: float = 0.0


func enter() -> void:
	_timer = zombie.data.attack_windup


func think() -> void:
	var too_far: bool = zombie.player_distance() > zombie.data.attack_range * leave_range_factor
	if too_far or not zombie.can_see_player(true):
		var player: Player = zombie.get_player()
		if player != null:
			zombie.last_seen_position = player.global_position
		zombie.change_state(&"Chase")


func physics_update(delta: float) -> void:
	var player: Player = zombie.get_player()
	if player == null:
		zombie.change_state(&"Idle")
		return
	zombie.face_position(player.global_position, delta)
	_timer -= delta
	if _timer <= 0.0:
		_timer = zombie.data.attack_interval
		_strike(player)


func _strike(player: Player) -> void:
	zombie.struck.emit()
	zombie.play_voice(PlaceholderSounds.swipe())
	if zombie.player_distance() > zombie.data.attack_range * strike_range_factor:
		return
	if not zombie.can_see_player(true):
		return
	player.take_zombie_hit(zombie.data.damage, zombie.global_position)
