class_name MapTiles
extends RefCounted
## 플레이스홀더 타일(1m 박스)로 MeshLibrary를 코드에서 만든다.
## 실제 모델로 바꾸는 M8에서는 이 파일을 .tres MeshLibrary로 대체한다.

const FLOOR_A: int = 0
const FLOOR_B: int = 1
const WALL: int = 2
const CEILING: int = 3


static func build_library() -> MeshLibrary:
	var library := MeshLibrary.new()
	# 바닥은 충돌 모양을 두지 않는다. 맵이 큰 박스 하나로 바닥 충돌을 처리한다.
	_add_tile(library, FLOOR_A, "floor_a", Color(0.30, 0.34, 0.27), false)
	_add_tile(library, FLOOR_B, "floor_b", Color(0.36, 0.40, 0.32), false)
	_add_tile(library, WALL, "wall", Color(0.62, 0.60, 0.56), true)
	_add_tile(library, CEILING, "ceiling", Color(0.45, 0.42, 0.40), true)
	return library


static func _add_tile(
	library: MeshLibrary, id: int, tile_name: String, color: Color, solid: bool
) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color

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
