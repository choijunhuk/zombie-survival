class_name Building
extends Node3D
## 집 한 채. 벽, 천장, 문, 창문, 컨테이너, 침대를 코드로 만든다.
## 로컬 원점이 북서쪽 모서리이고 +x, +z 방향으로 size만큼 차지한다. 문은 남쪽(+z) 벽 가운데에 있다.

const FRIDGE_LOOT: LootTable = preload("res://data/loot/fridge.tres")
const SHELF_LOOT: LootTable = preload("res://data/loot/shelf.tres")
const DRAWER_LOOT: LootTable = preload("res://data/loot/drawer.tres")
const NAV_GROUP: StringName = &"nav_geometry"

## 바깥 치수(m). 벽 두께 1m가 포함된다.
@export var size: Vector2i = Vector2i(10, 8)
@export var wall_height: int = 3
@export var has_bed: bool = true
## 실내 바닥 판을 땅에서 띄우는 높이(m). 겹쳐서 깜빡이지 않을 만큼만 띄운다.
@export var floor_lift: float = 0.012
## 지붕 판이 벽 밖으로 나오는 길이(m).
@export var roof_overhang: float = 0.4

var door: Door
var _walls: GridMap
var _ceiling: GridMap


func _ready() -> void:
	var library: MeshLibrary = MapTiles.build_library()
	_walls = _add_grid("Walls", library)
	_ceiling = _add_grid("Ceiling", library)

	@warning_ignore("integer_division")
	var door_x: int = size.x / 2
	@warning_ignore("integer_division")
	var west_window_z: int = size.y / 2
	var north_window_x: int = 2

	for x: int in range(size.x):
		for z: int in range(size.y):
			_ceiling.set_cell_item(Vector3i(x, wall_height, z), MapTiles.CEILING)
			var is_edge: bool = x == 0 or z == 0 or x == size.x - 1 or z == size.y - 1
			if not is_edge:
				continue
			var is_opening: bool = (
				(x == door_x and z == size.y - 1)
				or (x == 0 and z == west_window_z)
				or (x == north_window_x and z == 0)
			)
			# 문과 창문 자리는 높이 2m까지 비우고 그 위만 벽으로 막는다.
			for y: int in range(2 if is_opening else 0, wall_height):
				_walls.set_cell_item(Vector3i(x, y, z), MapTiles.WALL)

	door = Door.new()
	door.name = "Door"
	door.position = Vector3(door_x + 0.5, 0.0, size.y - 0.5)
	add_child(door)

	var west_window := WindowPane.new()
	west_window.name = "WindowWest"
	west_window.position = Vector3(0.5, 0.0, west_window_z + 0.5)
	west_window.rotation.y = PI * 0.5
	add_child(west_window)

	var north_window := WindowPane.new()
	north_window.name = "WindowNorth"
	north_window.position = Vector3(north_window_x + 0.5, 0.0, 0.5)
	add_child(north_window)

	_add_container("Fridge", "냉장고", FRIDGE_LOOT, Vector3(4.5, 0.0, 1.35),
		Vector3(0.9, 1.8, 0.6), Color(0.85, 0.87, 0.9), LootContainer.Look.FRIDGE, Vector3.BACK)
	_add_container("Shelf", "선반", SHELF_LOOT, Vector3(size.x - 1.5, 0.0, 1.35),
		Vector3(0.9, 1.8, 0.6), Color(0.5, 0.38, 0.26), LootContainer.Look.SHELF, Vector3.BACK)
	_add_container("Drawer", "서랍", DRAWER_LOOT, Vector3(size.x - 1.35, 0.0, 3.5),
		Vector3(0.6, 0.9, 0.9), Color(0.42, 0.3, 0.2), LootContainer.Look.DRAWER, Vector3.LEFT)
	_add_trim(door_x, west_window_z, north_window_x)

	if has_bed:
		var bed := Bed.new()
		bed.name = "Bed"
		# 서쪽 창문 안쪽을 막지 않도록 동쪽 벽에 붙인다.
		bed.position = Vector3(size.x - 1.6, 0.0, size.y - 2.1)
		bed.add_to_group(NAV_GROUP)
		add_child(bed)


## 월드 좌표에서 이 건물이 차지하는 사각형(x, z). 좀비 배치를 피하는 데 쓴다.
func get_footprint() -> Rect2:
	return Rect2(position.x - 1.0, position.z - 1.0, size.x + 2.0, size.y + 2.0)


func _add_grid(grid_name: String, library: MeshLibrary) -> GridMap:
	var grid := GridMap.new()
	grid.name = grid_name
	grid.mesh_library = library
	grid.cell_size = Vector3.ONE
	grid.collision_layer = 1
	grid.collision_mask = 0
	add_child(grid)
	return grid


## 충돌 없는 장식. 실내 마룻바닥, 문과 창문 자리의 바닥, 처마가 나온 지붕 판.
func _add_trim(door_x: int, west_window_z: int, north_window_x: int) -> void:
	var trim := Node3D.new()
	trim.name = "Trim"
	add_child(trim)
	_add_floor_plane(trim, Vector3(size.x * 0.5, floor_lift, size.y * 0.5), Vector2(size.x - 2.0, size.y - 2.0))
	_add_floor_plane(trim, Vector3(door_x + 0.5, floor_lift, size.y - 0.5), Vector2.ONE)
	_add_floor_plane(trim, Vector3(0.5, floor_lift, west_window_z + 0.5), Vector2.ONE)
	_add_floor_plane(trim, Vector3(north_window_x + 0.5, floor_lift, 0.5), Vector2.ONE)
	var roof_material: StandardMaterial3D = WorldMaterials.solid(
		"roof", Color(0.16, 0.13, 0.12), 0.95, 0.0, Vector3(0.6, 0.6, 0.6)
	)
	WorldMaterials.add_box(
		trim, Vector3(size.x + roof_overhang * 2.0, 0.14, size.y + roof_overhang * 2.0),
		Vector3(size.x * 0.5, wall_height + 1.07, size.y * 0.5), roof_material
	)


func _add_floor_plane(parent: Node3D, at: Vector3, plane_size: Vector2) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = plane_size
	mesh.material = WorldMaterials.wood_floor()
	var plane := MeshInstance3D.new()
	plane.mesh = mesh
	plane.position = at
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plane)


func _add_container(
	node_name: String, shown_name: String, table: LootTable, at: Vector3, box: Vector3, tint: Color,
	look: LootContainer.Look, front: Vector3
) -> void:
	var container: LootContainer = LootContainer.create(node_name, shown_name, table, box, tint)
	container.look = look
	container.front = front
	container.position = at
	container.add_to_group(NAV_GROUP)
	add_child(container)
