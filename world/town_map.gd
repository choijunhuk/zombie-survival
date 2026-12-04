extends "res://world/test_map.gd"
## 확장 맵(M6b). 128×128m에 집 일곱 채를 둔다.
## 한 변이 300m보다 작아서 청크로 나누지 않고 통째로 로드한다.

## 집의 북서쪽 모서리 위치. 첫 번째 집은 테스트 맵과 같은 자리다.
@export var house_positions: Array[Vector3] = [
	Vector3(4.0, 0.0, -14.0),
	Vector3(-32.0, 0.0, -42.0),
	Vector3(26.0, 0.0, -46.0),
	Vector3(-48.0, 0.0, 8.0),
	Vector3(22.0, 0.0, 24.0),
	Vector3(-16.0, 0.0, 36.0),
	Vector3(42.0, 0.0, -8.0),
]


func _build_structures() -> void:
	for i: int in range(house_positions.size()):
		_add_building(house_positions[i], "House" if i == 0 else "House%d" % (i + 1))
	# 시야를 끊는 낱개 벽(담장).
	_build_wall_line(Vector3i(-10, 0, -6), Vector3i(1, 0, 0), 6)
	_build_wall_line(Vector3i(-14, 0, 6), Vector3i(0, 0, 1), 5)
	_build_wall_line(Vector3i(10, 0, 10), Vector3i(1, 0, 0), 8)
	_build_wall_line(Vector3i(-30, 0, -20), Vector3i(0, 0, 1), 10)
	_build_wall_line(Vector3i(30, 0, -28), Vector3i(1, 0, 0), 10)
	_build_wall_line(Vector3i(-40, 0, 40), Vector3i(1, 0, 0), 12)
