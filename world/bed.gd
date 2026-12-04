class_name Bed
extends StaticBody3D
## 침대. E를 누르면 잔다.

@export var box_size: Vector3 = Vector3(1.0, 0.5, 2.0)
@export var color: Color = Color(0.25, 0.3, 0.45)
## 머리판 높이(m). 장식이라 충돌은 없다.
@export var head_height: float = 0.95


func _ready() -> void:
	collision_layer = 1 | 8
	collision_mask = 0

	var shape := BoxShape3D.new()
	shape.size = box_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	add_child(collision)

	_build_visual()

	var interactable := Interactable.new()
	interactable.name = "Interactable"
	interactable.prompt = "E: 잠자기"
	interactable.interacted.connect(_on_interacted)
	add_child(interactable)


## 장식 메시. 나무 틀, 매트리스, 이불, 베개, 머리판(+z쪽). 충돌 상자 크기에 맞춰 만든다.
func _build_visual() -> void:
	var root := Node3D.new()
	root.name = "Visual"
	add_child(root)
	var w: float = box_size.x
	var h: float = box_size.y
	var l: float = box_size.z
	var wood: StandardMaterial3D = WorldMaterials.wood("bed_wood", Color(0.3, 0.21, 0.14))
	var sheet: StandardMaterial3D = WorldMaterials.solid("bed_sheet", Color(0.72, 0.7, 0.64), 0.95)
	var blanket: StandardMaterial3D = WorldMaterials.solid(
		"bed_blanket_%s" % color.to_html(false), color, 1.0, 0.0, Vector3(3.0, 3.0, 3.0)
	)
	WorldMaterials.add_box(root, Vector3(w, h * 0.5, l), Vector3(0.0, h * 0.25, 0.0), wood)
	WorldMaterials.add_box(
		root, Vector3(w - 0.08, h * 0.42, l - 0.1), Vector3(0.0, h * 0.71, 0.0), sheet
	)
	WorldMaterials.add_box(
		root, Vector3(w - 0.04, h * 0.2, l * 0.62), Vector3(0.0, h * 0.9, -l * 0.17), blanket
	)
	WorldMaterials.add_box(
		root, Vector3(w * 0.6, 0.1, 0.34), Vector3(0.0, h * 0.92 + 0.05, l * 0.5 - 0.28), sheet
	)
	WorldMaterials.add_box(
		root, Vector3(w, head_height, 0.07), Vector3(0.0, head_height * 0.5, l * 0.5 - 0.035), wood
	)


func _on_interacted(player: Player) -> void:
	player.sleep.try_sleep()
