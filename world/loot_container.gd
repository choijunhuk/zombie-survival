class_name LootContainer
extends StaticBody3D
## 냉장고, 서랍, 선반 같은 컨테이너. 처음 열 때 루트 테이블로 내용물을 채운다.
## 메시와 충돌 모양은 플레이스홀더 박스로 직접 만든다.

enum Look { PLAIN, FRIDGE, SHELF, DRAWER }

@export var display_name: String = "선반"
@export var loot_table: LootTable
@export var box_size: Vector3 = Vector3(0.9, 1.8, 0.6)
@export var color: Color = Color(0.75, 0.75, 0.78)
## 컨테이너에 담을 수 있는 무게(kg).
@export var capacity: float = 50.0
## 겉모습. 충돌 상자는 그대로이고 장식 메시만 달라진다.
@export var look: Look = Look.PLAIN
## 앞면이 향하는 방향(로컬). 손잡이 같은 장식을 이쪽 면에 붙인다.
@export var front: Vector3 = Vector3.BACK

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

	_build_visual()

	inventory = InventoryComponent.new()
	inventory.name = "Inventory"
	inventory.base_capacity = capacity
	add_child(inventory)

	var interactable := Interactable.new()
	interactable.name = "Interactable"
	interactable.prompt = "E: %s 열기" % display_name
	interactable.interacted.connect(_on_interacted)
	add_child(interactable)


## 장식 메시. 로컬 +z가 앞면이 되도록 돌린 노드 아래에 상자들을 붙인다. 충돌은 없다.
func _build_visual() -> void:
	var root := Node3D.new()
	root.name = "Visual"
	root.rotation.y = atan2(front.x, front.z)
	add_child(root)
	var sideways: bool = absf(front.x) > 0.5
	var w: float = box_size.z if sideways else box_size.x
	var d: float = box_size.x if sideways else box_size.z
	var h: float = box_size.y
	var key: String = "furniture_%s" % color.to_html(false)
	var dark: StandardMaterial3D = WorldMaterials.solid("furniture_dark", Color(0.08, 0.08, 0.08), 0.9)
	var metal: StandardMaterial3D = WorldMaterials.solid(
		"furniture_metal", Color(0.55, 0.56, 0.58), 0.35, 0.8
	)
	match look:
		Look.FRIDGE:
			var body: StandardMaterial3D = WorldMaterials.solid(key + "_enamel", color, 0.4, 0.15)
			WorldMaterials.add_box(root, Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), body)
			# 냉동실과 냉장실 사이의 틈, 바닥 받침, 손잡이 두 개.
			var seam_y: float = h * 0.64
			WorldMaterials.add_box(
				root, Vector3(w + 0.006, 0.02, d + 0.006), Vector3(0.0, seam_y, 0.0), dark
			)
			WorldMaterials.add_box(
				root, Vector3(w + 0.006, 0.09, d + 0.006), Vector3(0.0, 0.045, 0.0), dark
			)
			for handle_y: float in [seam_y + 0.2, seam_y - 0.3]:
				WorldMaterials.add_box(
					root, Vector3(0.035, 0.3, 0.05),
					Vector3(-w * 0.5 + 0.1, handle_y, d * 0.5 + 0.025), metal
				)
		Look.SHELF:
			var wood: StandardMaterial3D = WorldMaterials.wood(key + "_wood", color)
			var board: StandardMaterial3D = WorldMaterials.solid(
				key + "_board", color.lightened(0.12), 0.8, 0.0, Vector3(0.35, 5.0, 5.0)
			)
			for side: float in [-1.0, 1.0]:
				WorldMaterials.add_box(
					root, Vector3(0.05, h, d), Vector3(side * (w * 0.5 - 0.025), h * 0.5, 0.0), wood
				)
			WorldMaterials.add_box(
				root, Vector3(w, h, 0.04), Vector3(0.0, h * 0.5, -d * 0.5 + 0.02), wood
			)
			var board_count: int = 5
			for i: int in range(board_count):
				var board_y: float = lerpf(0.06, h - 0.02, float(i) / (board_count - 1))
				WorldMaterials.add_box(root, Vector3(w - 0.08, 0.04, d), Vector3(0.0, board_y, 0.0), board)
				if i == board_count - 1:
					continue
				# 선반 위에 남은 잡동사니. 위치와 크기는 칸 번호로 정해서 항상 같다.
				for j: int in range(2):
					var item_h: float = 0.14 + 0.05 * ((i + j) % 3)
					var item_x: float = (-0.22 + 0.4 * j) * (1.0 if i % 2 == 0 else -1.0)
					var item: StandardMaterial3D = WorldMaterials.solid(
						"shelf_item_%d" % ((i + j) % 3),
						[Color(0.45, 0.2, 0.15), Color(0.3, 0.35, 0.3), Color(0.55, 0.5, 0.35)][(i + j) % 3]
					)
					WorldMaterials.add_box(
						root, Vector3(0.16, item_h, 0.16),
						Vector3(item_x, board_y + 0.02 + item_h * 0.5, 0.05 * j), item
					)
		Look.DRAWER:
			var wood: StandardMaterial3D = WorldMaterials.wood(key + "_wood", color)
			var face: StandardMaterial3D = WorldMaterials.solid(
				key + "_face", color.lightened(0.1), 0.75, 0.0, Vector3(0.35, 5.0, 5.0)
			)
			WorldMaterials.add_box(root, Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), wood)
			WorldMaterials.add_box(
				root, Vector3(w + 0.04, 0.03, d + 0.04), Vector3(0.0, h - 0.015, 0.0), face
			)
			var rows: int = 3
			var row_h: float = (h - 0.1) / rows
			for i: int in range(rows):
				var row_y: float = 0.05 + row_h * (i + 0.5)
				WorldMaterials.add_box(
					root, Vector3(w - 0.08, row_h - 0.05, 0.02), Vector3(0.0, row_y, d * 0.5 + 0.01), face
				)
				WorldMaterials.add_box(
					root, Vector3(0.12, 0.03, 0.03), Vector3(0.0, row_y, d * 0.5 + 0.035), metal
				)
		_:
			var plain: StandardMaterial3D = WorldMaterials.solid(key, color)
			WorldMaterials.add_box(root, Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), plain)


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
