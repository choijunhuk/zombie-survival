class_name Door
extends Barrier
## 여닫는 문. 닫혀 있으면 길과 시야를 막고, 좀비가 두드려 부순다.
## 열면 문짝이 경첩(로컬 -x쪽) 옆으로 돌아가 문틀을 비운다.

@export var frame_color: Color = Color(0.24, 0.19, 0.15)
## 문틀 두께(m).
@export var frame_width: float = 0.06

var is_open: bool = false


func set_open(open: bool) -> void:
	if is_broken or is_open == open:
		return
	is_open = open
	_refresh()


func save() -> Dictionary:
	var data: Dictionary = super.save()
	data["open"] = is_open
	return data


func load_data(data: Dictionary) -> void:
	is_open = bool(data.get("open", false))
	super.load_data(data)


## 문짝에는 도드라진 판 두 장과 손잡이를, 벽에는 문틀을 붙인다. 전부 충돌 없는 장식이다.
func _decorate() -> void:
	var inset: StandardMaterial3D = WorldMaterials.wood("door_inset", color.darkened(0.25))
	var metal: StandardMaterial3D = WorldMaterials.solid("door_metal", Color(0.6, 0.55, 0.4), 0.35, 0.8)
	var frame: StandardMaterial3D = WorldMaterials.wood("door_frame", frame_color)
	var w: float = panel_size.x
	var h: float = panel_size.y
	var t: float = panel_size.z
	for inset_y: float in [h * 0.24, -h * 0.22]:
		WorldMaterials.add_box(
			_panel, Vector3(w * 0.64, h * 0.36, t + 0.03), Vector3(0.0, inset_y, 0.0), inset
		)
	# 손잡이는 경첩 반대쪽(+x)에 양면으로 나온다.
	WorldMaterials.add_box(
		_panel, Vector3(0.05, 0.05, t + 0.16), Vector3(w * 0.5 - 0.12, -0.02, 0.0), metal
	)
	WorldMaterials.add_box(
		_panel, Vector3(0.09, 0.2, t + 0.02), Vector3(w * 0.5 - 0.12, -0.02, 0.0), metal
	)
	for side: float in [-1.0, 1.0]:
		WorldMaterials.add_box(
			self, Vector3(frame_width, h, t + 0.14),
			Vector3(side * (w * 0.5 - frame_width * 0.5), h * 0.5, 0.0), frame
		)
	WorldMaterials.add_box(
		self, Vector3(w, frame_width, t + 0.14), Vector3(0.0, h - frame_width * 0.5, 0.0), frame
	)


func _blocks_without_planks() -> bool:
	return not is_broken and not is_open


func _get_panel_transform() -> Transform3D:
	var center := Vector3(0.0, panel_size.y * 0.5, 0.0)
	if not is_open:
		return Transform3D(Basis.IDENTITY, center)
	# 경첩을 축으로 90도 돌린 위치. 문짝이 벽과 직각이 된다.
	# 문짝을 벽 쪽으로 반쯤 넣어서 문틀을 0.9m 남긴다. 플레이어(폭 0.7m)가 걸리지 않는다.
	var hinge_x: float = -panel_size.x * 0.5
	return Transform3D(
		Basis(Vector3.UP, PI * 0.5), Vector3(hinge_x, center.y, -panel_size.x * 0.5)
	)


func _get_prompt() -> String:
	if is_broken:
		return "부서진 문"
	if not planks.is_empty():
		return "판자로 막힌 문"
	return "E: 문 닫기" if is_open else "E: 문 열기"


func _on_interacted(_player: Player) -> void:
	if is_broken:
		return
	if not planks.is_empty():
		_notify("판자로 막혀 있다")
		return
	set_open(not is_open)
