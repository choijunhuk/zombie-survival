class_name WindowPane
extends Barrier
## 바닥까지 내려오는 큰 유리창. 길은 막지만 시야는 가리지 않는다.
## 열 수 없고, 좀비가 깨면 지나다닐 수 있는 구멍이 된다.


func _init() -> void:
	max_health = 30.0
	blocks_sight = false
	color = Color(0.6, 0.8, 0.9, 0.35)


func _make_material() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _get_prompt() -> String:
	return "깨진 창문" if is_broken else "창문"
