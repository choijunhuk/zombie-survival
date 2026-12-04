class_name Props
extends Node3D
## 장식 소품(나무, 덤불, 돌, 풀, 울타리, 버려진 차). 종류마다 MultiMeshInstance3D 하나로 그린다.
## 충돌이 없고 내비게이션에도 들어가지 않는다. 같은 시드면 항상 같은 배치가 나온다.

@export var prop_seed: int = 7
## 맵 한 변의 절반(m). 이 안쪽에만 뿌린다.
@export var half_size: float = 64.0
## 시작 위치(원점) 주변에는 아무것도 두지 않는다.
@export var clear_radius: float = 9.0
@export var tree_count: int = 70
@export var bush_count: int = 130
@export var rock_count: int = 120
@export var grass_count: int = 600
## 풀 한 포기를 이루는 잎의 수. grass_count는 잎 전체의 수다.
@export var blades_per_tuft: int = 3
## 잎이 없는 죽은 나무의 비율.
@export var bare_tree_ratio: float = 0.4
## 나무와 덤불을 건물에서 떨어뜨리는 거리(m).
@export var tree_margin: float = 4.0
@export var bush_margin: float = 1.5
## 버려진 차의 위치. (x, z, 방향 라디안).
@export var car_spots: Array[Vector3] = [
	Vector3(-6.2, 19.0, 0.18),
	Vector3(21.0, 7.6, 1.42),
	Vector3(-31.0, -1.8, 1.75),
	Vector3(4.2, -33.0, -0.3),
	Vector3(-5.6, -52.0, 0.05),
]
## 울타리 기둥이 빠져 있을 확률.
@export var fence_gap_chance: float = 0.35

## 건물이 차지하는 사각형. 소품을 이 안에 두지 않는다.
var footprints: Array[Rect2] = []
## 도로처럼 비워 둘 사각형.
var blocked_rects: Array[Rect2] = []
## (x, z) 근처에 벽이 있는지 묻는 함수. 맵이 넘겨준다.
var is_blocked: Callable

var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = prop_seed
	_build_trees()
	_build_bushes()
	_build_rocks()
	_build_grass()
	_build_fences_and_cars()


func _build_trees() -> void:
	var trunks: Array[Transform3D] = []
	var trunk_colors: Array[Color] = []
	var crowns: Array[Transform3D] = []
	var crown_colors: Array[Color] = []
	for point: Vector2 in _pick_points(tree_count, tree_margin, 3.0):
		var scale_y: float = _rng.randf_range(1.0, 1.7)
		var width: float = _rng.randf_range(0.8, 1.3)
		var lean := Basis.from_euler(Vector3(
			_rng.randf_range(-0.07, 0.07), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.07, 0.07)
		))
		var base := Transform3D(lean, Vector3(point.x, 0.0, point.y))
		# 기둥 메시(높이 3m)는 가운데가 원점이라 절반만큼 올린다.
		trunks.append(base * Transform3D(
			Basis.from_scale(Vector3(width, scale_y, width)), Vector3(0.0, 1.5 * scale_y, 0.0)
		))
		var shade: float = _rng.randf_range(0.7, 1.1)
		trunk_colors.append(Color(shade, shade, shade))
		var top: float = 3.0 * scale_y
		if _rng.randf() < bare_tree_ratio:
			# 죽은 나무는 잎 대신 가는 가지 두 개(기둥 메시를 작게 기울여서 쓴다).
			for i: int in range(2):
				var branch := Basis.from_euler(Vector3(
					_rng.randf_range(0.6, 1.0), _rng.randf_range(0.0, TAU), 0.0
				)) * Basis.from_scale(Vector3(0.35, 0.4, 0.35))
				trunks.append(base * Transform3D(
					branch, Vector3(0.0, top * _rng.randf_range(0.55, 0.85), 0.0)
				) * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0)))
				trunk_colors.append(Color(shade, shade, shade))
			continue
		var leaf := Color(0.17, 0.21, 0.10).lerp(Color(0.34, 0.26, 0.11), _rng.randf())
		for i: int in range(3):
			var radius: float = _rng.randf_range(0.9, 1.5) * width
			var offset := Vector3(
				_rng.randf_range(-0.7, 0.7), top - 0.4 + _rng.randf_range(-0.6, 0.5),
				_rng.randf_range(-0.7, 0.7)
			)
			crowns.append(base * Transform3D(
				Basis.from_scale(Vector3(radius, radius * 0.8, radius)), offset
			))
			crown_colors.append(leaf.darkened(_rng.randf_range(0.0, 0.25)))

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.09
	trunk_mesh.bottom_radius = 0.22
	trunk_mesh.height = 3.0
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 1
	trunk_mesh.material = WorldMaterials.solid(
		"prop_bark", Color(0.21, 0.17, 0.13), 1.0, 0.0, Vector3(4.0, 0.4, 4.0), true
	)
	_add_multimesh("TreeTrunks", trunk_mesh, trunks, trunk_colors)
	_add_multimesh("TreeCrowns", _blob_mesh(8, 5, "prop_foliage"), crowns, crown_colors)


func _build_bushes() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for point: Vector2 in _pick_points(bush_count, bush_margin, 1.0):
		var radius: float = _rng.randf_range(0.35, 0.8)
		var shape := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis.from_scale(
			Vector3(radius * _rng.randf_range(0.9, 1.4), radius * 0.75, radius)
		)
		transforms.append(Transform3D(shape, Vector3(point.x, radius * 0.4, point.y)))
		colors.append(Color(0.13, 0.18, 0.09).lerp(Color(0.27, 0.25, 0.12), _rng.randf()))
	_add_multimesh("Bushes", _blob_mesh(7, 4, "prop_foliage"), transforms, colors)


func _build_rocks() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for point: Vector2 in _pick_points(rock_count, 0.3, 0.0):
		var radius: float = _rng.randf_range(0.12, 0.42)
		var shape := Basis.from_euler(Vector3(
			_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.4, 0.4)
		)) * Basis.from_scale(Vector3(radius * _rng.randf_range(1.0, 1.6), radius * 0.7, radius))
		transforms.append(Transform3D(shape, Vector3(point.x, radius * 0.2, point.y)))
		var shade: float = _rng.randf_range(0.16, 0.3)
		colors.append(Color(shade, shade * 0.98, shade * 0.94))
	_add_multimesh("Rocks", _blob_mesh(6, 3, "prop_rock"), transforms, colors)


## 마른 풀 포기. 뾰족한 뿔 하나를 기울여서 세운다.
func _build_grass() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	@warning_ignore("integer_division")
	for point: Vector2 in _pick_points(grass_count / blades_per_tuft, 0.2, 0.0):
		var tint := Color(0.11, 0.15, 0.06).lerp(Color(0.25, 0.22, 0.10), _rng.randf())
		for i: int in range(blades_per_tuft):
			var height: float = _rng.randf_range(0.3, 0.75)
			var width: float = _rng.randf_range(0.04, 0.09)
			var shape := Basis.from_euler(Vector3(
				_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.35, 0.35)
			)) * Basis.from_scale(Vector3(width, height, width))
			var spot := Vector3(
				point.x + _rng.randf_range(-0.15, 0.15), height * 0.45,
				point.y + _rng.randf_range(-0.15, 0.15)
			)
			transforms.append(Transform3D(shape, spot))
			colors.append(tint.darkened(_rng.randf_range(0.0, 0.2)))
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 5
	mesh.rings = 1
	mesh.cap_bottom = false
	mesh.material = WorldMaterials.solid(
		"prop_grass", Color.WHITE, 1.0, 0.0, Vector3(1.5, 1.5, 1.5), true
	)
	var instance: MultiMeshInstance3D = _add_multimesh("Grass", mesh, transforms, colors)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 상자 하나로 만드는 것들. 울타리 기둥과 가로대, 차체.
func _build_fences_and_cars() -> void:
	var boxes: Array[Transform3D] = []
	var colors: Array[Color] = []
	var wheels: Array[Transform3D] = []
	var wheel_colors: Array[Color] = []

	# 집의 동쪽(문도 창문도 없는 쪽)에 군데군데 빠진 울타리를 둔다.
	for rect: Rect2 in footprints:
		var x: float = rect.end.x + 1.5
		var previous_ok: bool = false
		var z: float = rect.position.y
		while z <= rect.end.y + 0.01:
			var ok: bool = _rng.randf() > fence_gap_chance and _is_free(Vector2(x, z), 0.0)
			if ok:
				var lean := Basis.from_euler(Vector3(
					_rng.randf_range(-0.08, 0.08), 0.0, _rng.randf_range(-0.08, 0.08)
				))
				var wood := Color(0.36, 0.30, 0.23).darkened(_rng.randf_range(0.0, 0.3))
				boxes.append(Transform3D(
					lean * Basis.from_scale(Vector3(0.1, 1.1, 0.1)), Vector3(x, 0.55, z)
				))
				colors.append(wood)
				if previous_ok:
					for rail_y: float in [0.45, 0.85]:
						boxes.append(Transform3D(
							Basis.from_scale(Vector3(0.04, 0.1, 2.0)), Vector3(x, rail_y, z - 1.0)
						))
						colors.append(wood)
			previous_ok = ok
			z += 2.0

	for spot: Vector3 in car_spots:
		if not _is_free(Vector2(spot.x, spot.y), 1.5, false):
			continue
		var paint := Color(0.30, 0.16, 0.11).lerp(Color(0.22, 0.25, 0.27), _rng.randf())
		var car := Transform3D(
			Basis.from_euler(Vector3(0.0, spot.z, _rng.randf_range(-0.04, 0.04))),
			Vector3(spot.x, 0.0, spot.y)
		)
		_add_car_box(boxes, colors, car, Vector3(1.8, 0.55, 4.2), Vector3(0.0, 0.62, 0.0), paint)
		_add_car_box(
			boxes, colors, car, Vector3(1.6, 0.55, 2.0), Vector3(0.0, 1.15, -0.25),
			paint.darkened(0.15)
		)
		# 창문. 지붕 상자보다 살짝 커서 옆면과 앞뒤에 어두운 띠로 보인다.
		var glass := Color(0.04, 0.05, 0.06)
		_add_car_box(boxes, colors, car, Vector3(1.62, 0.34, 1.8), Vector3(0.0, 1.17, -0.25), glass)
		_add_car_box(boxes, colors, car, Vector3(1.4, 0.34, 2.02), Vector3(0.0, 1.17, -0.25), glass)
		for wheel_x: float in [-0.88, 0.88]:
			for wheel_z: float in [-1.35, 1.35]:
				wheels.append(car * Transform3D(
					Basis(Vector3.FORWARD, PI * 0.5), Vector3(wheel_x, 0.33, wheel_z)
				))
				wheel_colors.append(Color(0.05, 0.05, 0.05))

	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	box_mesh.material = WorldMaterials.solid(
		"prop_box", Color.WHITE, 0.8, 0.0, Vector3(1.5, 1.5, 1.5), true
	)
	_add_multimesh("Boxes", box_mesh, boxes, colors)

	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.33
	wheel_mesh.bottom_radius = 0.33
	wheel_mesh.height = 0.24
	wheel_mesh.radial_segments = 10
	wheel_mesh.rings = 1
	wheel_mesh.material = WorldMaterials.solid(
		"prop_box", Color.WHITE, 0.8, 0.0, Vector3(1.5, 1.5, 1.5), true
	)
	_add_multimesh("Wheels", wheel_mesh, wheels, wheel_colors)


func _add_car_box(
	boxes: Array[Transform3D], colors: Array[Color], car: Transform3D, size: Vector3,
	at: Vector3, color: Color
) -> void:
	boxes.append(car * Transform3D(Basis.from_scale(size), at))
	colors.append(color)


func _blob_mesh(radial: int, rings: int, material_key: String) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = radial
	mesh.rings = rings
	mesh.material = WorldMaterials.solid(
		material_key, Color.WHITE, 1.0, 0.0, Vector3(0.9, 0.9, 0.9), true
	)
	return mesh


func _add_multimesh(
	node_name: String, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color]
) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	add_child(instance)
	return instance


## 조건에 맞는 자리를 count개까지 고른다. road_margin만큼 도로에서도 떨어뜨린다.
func _pick_points(count: int, margin: float, road_margin: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var limit: float = half_size - 2.5
	var attempts: int = 0
	while points.size() < count and attempts < count * 20:
		attempts += 1
		var point := Vector2(_rng.randf_range(-limit, limit), _rng.randf_range(-limit, limit))
		if _is_free(point, margin) and _is_off_road(point, road_margin):
			points.append(point)
	return points


func _is_free(point: Vector2, margin: float, check_roads: bool = true) -> bool:
	if point.length() < clear_radius:
		return false
	for rect: Rect2 in footprints:
		if rect.grow(margin).has_point(point):
			return false
	if check_roads and not _is_off_road(point, 0.3):
		return false
	if is_blocked.is_valid():
		var blocked: bool = is_blocked.call(point.x, point.y)
		if blocked:
			return false
	return true


func _is_off_road(point: Vector2, margin: float) -> bool:
	for rect: Rect2 in blocked_rects:
		if rect.grow(margin).has_point(point):
			return false
	return true
