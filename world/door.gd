class_name Door
extends Barrier
## 여닫는 문. 닫혀 있으면 길과 시야를 막고, 좀비가 두드려 부순다.
## 열면 문짝이 경첩(로컬 -x쪽) 옆으로 돌아가 문틀을 비운다.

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
