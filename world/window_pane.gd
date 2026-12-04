class_name WindowPane
extends Barrier
## 바닥까지 내려오는 큰 유리창. 길은 막지만 시야는 가리지 않는다.
## 열 수 없고, 좀비가 깨면 지나다닐 수 있는 구멍이 된다.

@export var frame_color: Color = Color(0.8, 0.78, 0.72)
## 창틀 두께(m).
@export var frame_width: float = 0.06


func _init() -> void:
	max_health = 30.0
	blocks_sight = false
	color = Color(0.5, 0.66, 0.72, 0.3)


func _make_material() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.08
	material.metallic = 0.3
	material.metallic_specular = 0.8
	return material


## 창틀은 벽에 남고, 창살은 유리와 같이 깨져서 사라진다. 전부 충돌 없는 장식이다.
func _decorate() -> void:
	var frame: StandardMaterial3D = WorldMaterials.wood("window_frame", frame_color)
	var w: float = panel_size.x
	var h: float = panel_size.y
	var t: float = panel_size.z
	for side: float in [-1.0, 1.0]:
		WorldMaterials.add_box(
			self, Vector3(frame_width, h, t + 0.1),
			Vector3(side * (w * 0.5 - frame_width * 0.5), h * 0.5, 0.0), frame
		)
	for frame_y: float in [frame_width * 0.5, h - frame_width * 0.5]:
		WorldMaterials.add_box(self, Vector3(w, frame_width, t + 0.1), Vector3(0.0, frame_y, 0.0), frame)
	WorldMaterials.add_box(_panel, Vector3(w, 0.04, t + 0.03), Vector3(0.0, 0.0, 0.0), frame)
	WorldMaterials.add_box(_panel, Vector3(0.04, h, t + 0.03), Vector3(0.0, 0.0, 0.0), frame)


func _get_prompt() -> String:
	return "깨진 창문" if is_broken else "창문"
