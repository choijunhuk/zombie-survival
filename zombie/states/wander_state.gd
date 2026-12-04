extends ZombieState
## 근처의 임의 지점으로 천천히 걸어간다.

@export var radius: float = 8.0
## 이동 속도에 곱하는 비율.
@export var speed_factor: float = 0.5
@export var timeout: float = 10.0

var _time_left: float = 0.0


func enter() -> void:
	_time_left = timeout
	var offset := Vector3(randf_range(-radius, radius), 0.0, randf_range(-radius, radius))
	var map: RID = zombie.nav.get_navigation_map()
	var point: Vector3 = NavigationServer3D.map_get_closest_point(
		map, zombie.global_position + offset
	)
	zombie.set_move_target(point)


func think() -> void:
	if zombie.can_see_player():
		zombie.notice_player()


func physics_update(delta: float) -> void:
	_time_left -= delta
	var arrived: bool = zombie.move_along_path(zombie.data.move_speed * speed_factor)
	if arrived or _time_left <= 0.0:
		zombie.change_state(&"Idle")
