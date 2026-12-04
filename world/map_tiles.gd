class_name MapTiles
extends RefCounted
## 플레이스홀더 타일(1m 박스)로 MeshLibrary를 코드에서 만든다.
## 재질은 WorldMaterials의 절차적 재질을 같이 쓴다. 월드 좌표로 무늬를 찍어서 타일 이음매가 없다.
## 실제 모델로 바꾸는 M8에서는 이 파일을 .tres MeshLibrary로 대체한다.

const FLOOR_A: int = 0
const FLOOR_B: int = 1
const WALL: int = 2
const CEILING: int = 3


static func build_library() -> MeshLibrary:
	var library := MeshLibrary.new()
	# 바닥은 충돌 모양을 두지 않는다. 맵이 큰 박스 하나로 바닥 충돌을 처리한다.
	# 두 바닥 타일은 같은 재질이다. 풀밭과 흙의 큰 얼룩은 셰이더가 월드 좌표로 만든다.
	_add_tile(library, FLOOR_A, "floor_a", WorldMaterials.ground(), false)
	_add_tile(library, FLOOR_B, "floor_b", WorldMaterials.ground(), false)
	_add_tile(library, WALL, "wall", WorldMaterials.wall(), true)
	_add_tile(library, CEILING, "ceiling", WorldMaterials.ceiling(), true)
	return library


static func _add_tile(
	library: MeshLibrary, id: int, tile_name: String, material: Material, solid: bool
) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material

	library.create_item(id)
	library.set_item_name(id, tile_name)
	library.set_item_mesh(id, mesh)

	if solid:
		var shape := BoxShape3D.new()
		shape.size = Vector3.ONE
		library.set_item_shapes(id, [shape, Transform3D.IDENTITY])
