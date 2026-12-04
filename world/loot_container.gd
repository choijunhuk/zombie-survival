class_name LootContainer
extends StaticBody3D
## 냉장고, 서랍, 선반 같은 컨테이너. 처음 열 때 루트 테이블로 내용물을 채운다.
## 메시와 충돌 모양은 플레이스홀더 박스로 직접 만든다.

@export var display_name: String = "선반"
@export var loot_table: LootTable
@export var box_size: Vector3 = Vector3(0.9, 1.8, 0.6)
@export var color: Color = Color(0.75, 0.75, 0.78)
## 컨테이너에 담을 수 있는 무게(kg).
@export var capacity: float = 50.0

var is_generated: bool = false
var inventory: InventoryComponent

var _rng := RandomNumberGenerator.new()


static func create(
	node_name: String, shown_name: String, table: LootTable, size: Vector3, tint: Color
) -> LootContainer:
	var container := LootContainer.new()
	container.name = node_name
	container.display_name = shown_name
	container.loot_table = table
	container.box_size = size
	container.color = tint
	return container


func _ready() -> void:
	# 벽처럼 길을 막고(1), 상호작용 레이에도 잡힌다(8).
	collision_layer = 1 | 8
	collision_mask = 0
	add_to_group(&"persist")
	_rng.randomize()

	var shape := BoxShape3D.new()
	shape.size = box_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	add_child(collision)

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.position = collision.position
	add_child(mesh_instance)

	inventory = InventoryComponent.new()
	inventory.name = "Inventory"
	inventory.base_capacity = capacity
	add_child(inventory)

	var interactable := Interactable.new()
	interactable.name = "Interactable"
	interactable.prompt = "E: %s 열기" % display_name
	interactable.interacted.connect(_on_interacted)
	add_child(interactable)


func ensure_generated() -> void:
	if is_generated:
		return
	is_generated = true
	if loot_table == null:
		return
	for stack: ItemStack in loot_table.roll(_rng):
		inventory.add_item(stack.data, stack.count)


func save() -> Dictionary:
	return {"generated": is_generated, "items": inventory.to_array()}


func load_data(data: Dictionary) -> void:
	is_generated = bool(data.get("generated", false))
	inventory.load_array(data.get("items", []))


func _on_interacted(_player: Player) -> void:
	ensure_generated()
	get_tree().call_group(&"inventory_ui", &"open_container", self)
