extends Node3D
## 맵. 타일 배치, 바닥 충돌, 건물, 내비게이션 메시, 조명, 좀비 배치를 코드로 만든다.
## 셀 (x, y, z)는 월드에서 x~x+1, y~y+1, z~z+1을 차지한다. 바닥 윗면이 y=0이다.

const ZOMBIE_SCENE: PackedScene = preload("res://zombie/zombie.tscn")
const FRIDGE_LOOT: LootTable = preload("res://data/loot/fridge.tres")
const SHELF_LOOT: LootTable = preload("res://data/loot/shelf.tres")
const BUILDING_SCENE: PackedScene = preload("res://world/building.tscn")
## 내비게이션 메시가 장애물로 읽는 노드의 그룹.
const NAV_GROUP: StringName = &"nav_geometry"

## 맵 한 변의 절반(m). 32면 64×64m.
@export var half_size: int = 32
## 벽 높이(셀 수).
@export var wall_height: int = 3
## 바닥 체크무늬 한 칸의 크기(m). 움직임이 눈에 보이게 하려는 용도다.
@export var floor_pattern_size: int = 4

@export_group("Zombies")
@export var zombie_count: int = 10
@export var spawn_seed: int = 1
## 시작 위치(원점)에서 이 거리 안에는 좀비를 두지 않는다.
@export var min_spawn_distance: float = 15.0

var _nav_region: NavigationRegion3D
var _floor: GridMap
var _walls: GridMap
var _ceiling: GridMap
var _zombies: Node3D
## 건물이 차지하는 사각형(x, z). 좀비를 이 안에 놓지 않는다.
var _footprints: Array[Rect2] = []


func _ready() -> void:
	add_to_group(&"zombie_spawner")

	# 내비게이션 메시가 읽어야 하는 지형은 전부 이 노드 아래에 둔다.
	_nav_region = NavigationRegion3D.new()
	_nav_region.name = "Navigation"
	add_child(_nav_region)

	var library: MeshLibrary = MapTiles.build_library()
	_floor = _add_grid("Floor", library, false)
	_walls = _add_grid("Walls", library, true)
	_ceiling = _add_grid("Ceiling", library, true)

	_build_floor()
	_build_perimeter()
	_build_structures()
	_add_floor_collision()
	_bake_navigation()
	_add_lighting()
	_build_scenery()

	_zombies = Node3D.new()
	_zombies.name = "Zombies"
	add_child(_zombies)
	_spawn_initial_zombies()


func spawn_zombie(at: Vector3, yaw: float = 0.0) -> Zombie:
	var zombie := ZOMBIE_SCENE.instantiate() as Zombie
	zombie.position = at
	zombie.rotation.y = yaw
	_zombies.add_child(zombie)
	return zombie


func clear_zombies() -> void:
	for zombie: Node in _zombies.get_children():
		zombie.remove_from_group(&"zombies")
		zombie.queue_free()


## 건물과 낱개 벽. 하위 맵이 덮어써서 다른 배치를 만든다.
func _build_structures() -> void:
	_add_building(Vector3(4.0, 0.0, -14.0))
	# 벽에 막히는지 확인하기 위한 낱개 벽.
	_build_wall_line(Vector3i(-10, 0, -6), Vector3i(1, 0, 0), 6)
	_build_wall_line(Vector3i(-14, 0, 6), Vector3i(0, 0, 1), 5)


## 충돌도 내비게이션도 없는 장식(도로, 소품). 하위 맵이 덮어쓴다.
func _build_scenery() -> void:
	pass


func _add_grid(grid_name: String, library: MeshLibrary, solid: bool) -> GridMap:
	var grid := GridMap.new()
	grid.name = grid_name
	grid.mesh_library = library
	grid.cell_size = Vector3.ONE
	grid.collision_layer = 1 if solid else 0
	grid.collision_mask = 0
	if solid:
		grid.add_to_group(NAV_GROUP)
	_nav_region.add_child(grid)
	return grid


func _build_floor() -> void:
	for x: int in range(-half_size, half_size):
		for z: int in range(-half_size, half_size):
			var px: int = floori(float(x) / floor_pattern_size)
			var pz: int = floori(float(z) / floor_pattern_size)
			var item: int = MapTiles.FLOOR_A if posmod(px + pz, 2) == 0 else MapTiles.FLOOR_B
			_floor.set_cell_item(Vector3i(x, -1, z), item)


func _build_perimeter() -> void:
	for i: int in range(-half_size, half_size):
		_build_wall_column(i, -half_size)
		_build_wall_column(i, half_size - 1)
		_build_wall_column(-half_size, i)
		_build_wall_column(half_size - 1, i)


func _build_wall_column(x: int, z: int, from_y: int = 0) -> void:
	for y: int in range(from_y, wall_height):
		_walls.set_cell_item(Vector3i(x, y, z), MapTiles.WALL)


func _build_wall_line(start: Vector3i, step: Vector3i, length: int) -> void:
	for i: int in range(length):
		var cell: Vector3i = start + step * i
		_build_wall_column(cell.x, cell.z)


## origin에서 +x, +z 방향으로 size만큼의 방. 문은 +z쪽 벽 가운데에 폭 1m, 높이 2m.
func _build_shelter(origin: Vector3i, size: Vector2i) -> void:
	@warning_ignore("integer_division")
	var door_x: int = size.x / 2
	for dx: int in range(size.x):
		for dz: int in range(size.y):
			var x: int = origin.x + dx
			var z: int = origin.z + dz
			_ceiling.set_cell_item(Vector3i(x, wall_height, z), MapTiles.CEILING)

			var is_edge: bool = dx == 0 or dz == 0 or dx == size.x - 1 or dz == size.y - 1
			if not is_edge:
				continue
			var is_door: bool = dx == door_x and dz == size.y - 1
			_build_wall_column(x, z, 2 if is_door else 0)


func _add_container(
	node_name: String, shown_name: String, table: LootTable, at: Vector3, tint: Color
) -> LootContainer:
	var size := Vector3(0.9, 1.8, 0.6)
	var container: LootContainer = LootContainer.create(node_name, shown_name, table, size, tint)
	container.position = at
	container.add_to_group(NAV_GROUP)
	_nav_region.add_child(container)
	return container


func _add_floor_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(half_size * 2.0, 1.0, half_size * 2.0)

	var collision := CollisionShape3D.new()
	collision.shape = shape

	var body := StaticBody3D.new()
	body.name = "FloorCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(collision)
	body.add_to_group(NAV_GROUP)
	_nav_region.add_child(body)


func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	# nav_geometry 그룹에 넣은 충돌체만 장애물로 굽는다. 문과 창문은 그룹에 넣지 않아서
	# 닫혀 있어도 지나갈 수 있는 곳으로 남는다. GridMap 타일은 아래에서 상자 모양으로 직접 넘긴다.
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nav_mesh.geometry_source_group_name = NAV_GROUP
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	# 폭 1m 문을 지나갈 수 있게 좀비 몸통(0.3)보다 조금 작게 잡는다.
	nav_mesh.agent_radius = 0.25
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.25
	# 지붕과 벽 위에는 내비게이션 메시를 만들지 않는다.
	nav_mesh.filter_baking_aabb = AABB(
		Vector3(-half_size, -1.0, -half_size), Vector3(half_size * 2.0, 3.0, half_size * 2.0)
	)
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, self)
	for node: Node in _nav_region.find_children("*", "GridMap", true, false):
		var grid := node as GridMap
		if grid.collision_layer != 0:
			_add_grid_faces(source, grid)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	_nav_region.navigation_mesh = nav_mesh


## GridMap의 타일마다 1m 상자를 장애물로 넘긴다. 메시를 그래픽 카드에서 다시 읽지 않아도 된다.
func _add_grid_faces(source: NavigationMeshSourceGeometryData3D, grid: GridMap) -> void:
	var faces: PackedVector3Array = _unit_cube_faces()
	var to_map: Transform3D = global_transform.affine_inverse() * grid.global_transform
	for cell: Vector3i in grid.get_used_cells():
		source.add_faces(faces, to_map * Transform3D(Basis.IDENTITY, grid.map_to_local(cell)))


func _unit_cube_faces() -> PackedVector3Array:
	var h: float = 0.5
	var corners: Array[Vector3] = [
		Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(-h, h, -h),
		Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, h, h), Vector3(-h, h, h),
	]
	var indices: PackedInt32Array = [
		0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 4, 7, 0, 7, 3,
		1, 2, 6, 1, 6, 5, 3, 7, 6, 3, 6, 2, 0, 1, 5, 0, 5, 4,
	]
	var faces := PackedVector3Array()
	for index: int in indices:
		faces.append(corners[index])
	return faces


func _add_building(at: Vector3, building_name: String = "House") -> Building:
	var building := BUILDING_SCENE.instantiate() as Building
	building.name = building_name
	building.position = at
	_nav_region.add_child(building)
	_footprints.append(building.get_footprint())
	return building


func _add_lighting() -> void:
	var cycle := DayNightCycle.new()
	cycle.name = "DayNight"
	add_child(cycle)


func _spawn_initial_zombies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = spawn_seed
	var spawned: int = 0
	var attempts: int = 0
	var limit: float = half_size - 2.0
	while spawned < zombie_count and attempts < zombie_count * 40:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		if Vector2(x, z).length() < min_spawn_distance or _is_blocked(x, z):
			continue
		spawn_zombie(Vector3(x, 0.05, z), rng.randf_range(0.0, TAU))
		spawned += 1


## (x, z) 주변 3×3칸에 벽이 있으면 true.
func _is_blocked(x: float, z: float) -> bool:
	for rect: Rect2 in _footprints:
		if rect.has_point(Vector2(x, z)):
			return true
	var cx: int = floori(x)
	var cz: int = floori(z)
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			if _walls.get_cell_item(Vector3i(cx + dx, 0, cz + dz)) != GridMap.INVALID_CELL_ITEM:
				return true
	return false
