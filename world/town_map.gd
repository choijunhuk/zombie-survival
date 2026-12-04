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

@export_group("Scenery")
@export var prop_seed: int = 7
## 남북 도로의 중심 x와 동서 도로의 중심 z. 집과 담장을 피해 잡은 값이다.
@export var road_center: Vector2 = Vector2(-1.0, 3.0)
@export var road_width: float = 4.0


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


func _build_scenery() -> void:
	var length: float = half_size * 2.0 - 2.0
	var half_width: float = road_width * 0.5
	var roads: Array[Rect2] = [
		Rect2(-length * 0.5, road_center.y - half_width, length, road_width),
		Rect2(road_center.x - half_width, -length * 0.5, road_width, length),
	]
	# 도로는 바닥 바로 위에 얹는 얇은 판이다. 겹치는 곳이 깜빡이지 않게 높이를 조금 다르게 둔다.
	for i: int in range(roads.size()):
		var mesh := PlaneMesh.new()
		mesh.size = roads[i].size
		mesh.material = WorldMaterials.road()
		var strip := MeshInstance3D.new()
		strip.name = "Road%d" % (i + 1)
		strip.mesh = mesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center: Vector2 = roads[i].get_center()
		strip.position = Vector3(center.x, 0.012 + 0.004 * i, center.y)
		add_child(strip)

	var props := Props.new()
	props.name = "Props"
	props.prop_seed = prop_seed
	props.half_size = half_size
	props.footprints = _footprints
	props.blocked_rects = roads
	props.is_blocked = _is_blocked
	add_child(props)
	props.build()
