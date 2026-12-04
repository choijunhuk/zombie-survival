class_name Barrier
extends StaticBody3D
## 문과 창문의 공통 부분. 체력이 있고, 좀비에게 부서지며, 판자로 막을 수 있다.
## 내비게이션 메시에는 넣지 않는다. 좀비는 지나가려다 막히면 이것을 공격한다.

signal broken
signal state_changed

const PLANK_ID: StringName = &"plank"
const NAILS_ID: StringName = &"nails"
const HAMMER_ID: StringName = &"hammer"

@export var max_health: float = 100.0
## 폭, 높이, 두께(m). 폭은 로컬 x축 방향이다.
@export var panel_size: Vector3 = Vector3(1.0, 2.0, 0.2)
@export var color: Color = Color(0.45, 0.3, 0.2)
## true면 좀비의 시야를 가린다(문). false면 가리지 않는다(유리창).
@export var blocks_sight: bool = true
## 두드릴 때와 부서질 때의 소음 반경.
@export var hit_noise_radius: float = 6.0
@export var break_noise_radius: float = 12.0

@export_group("Barricade")
@export var max_planks: int = 4
@export var plank_health: float = 50.0
@export var nails_per_plank: int = 2
## 판자를 기울이는 정도(라디안). 겉모습만 바뀐다.
@export var plank_tilt: float = 0.035

var is_broken: bool = false
## 붙어 있는 판자 각각의 남은 체력. 마지막 것이 가장 바깥쪽이다.
var planks: Array[float] = []
var health: HealthComponent
var interactable: Interactable

var _blocking: bool = true
var _collision: CollisionShape3D
var _panel: MeshInstance3D
var _plank_root: Node3D


func _ready() -> void:
	# 상호작용 레이(8)에 잡히고, 시야를 가리는 것은 16에도 올린다.
	collision_layer = 8 | (16 if blocks_sight else 0)
	collision_mask = 0
	add_to_group(&"breakable")
	add_to_group(&"persist")

	var shape := BoxShape3D.new()
	shape.size = panel_size
	_collision = CollisionShape3D.new()
	_collision.shape = shape
	add_child(_collision)

	var mesh := BoxMesh.new()
	mesh.size = panel_size
	mesh.material = _make_material()
	_panel = MeshInstance3D.new()
	_panel.mesh = mesh
	add_child(_panel)

	_plank_root = Node3D.new()
	_plank_root.name = "Planks"
	add_child(_plank_root)
	_decorate()

	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_health = max_health
	add_child(health)
	health.died.connect(_on_destroyed)

	interactable = Interactable.new()
	interactable.name = "Interactable"
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)
	interactable.secondary_interacted.connect(_on_secondary_interacted)

	_refresh()


## 지금 길을 막고 있는가. 좀비가 부술지 말지를 이것으로 정한다.
func is_blocking() -> bool:
	return _blocking


func take_zombie_hit(damage: float, from_position: Vector3) -> void:
	NoiseBus.emit_noise(global_position, hit_noise_radius)
	if not planks.is_empty():
		planks[planks.size() - 1] -= damage
		if planks[planks.size() - 1] <= 0.0:
			planks.pop_back()
			_refresh()
		return
	if not is_broken:
		health.take_damage(damage, from_position)


func add_plank() -> bool:
	if planks.size() >= max_planks:
		return false
	planks.append(plank_health)
	_refresh()
	return true


## 판자 1, 못 2를 쓰고 망치가 있으면 판자를 붙인다.
func try_barricade(player: Player) -> bool:
	if planks.size() >= max_planks:
		_notify("더 붙일 수 없다")
		return false
	var inventory: InventoryComponent = player.inventory
	var has_materials: bool = (
		inventory.count_of(HAMMER_ID) >= 1
		and inventory.count_of(PLANK_ID) >= 1
		and inventory.count_of(NAILS_ID) >= nails_per_plank
	)
	if not has_materials:
		_notify("판자 1, 못 %d, 망치가 필요하다" % nails_per_plank)
		return false
	inventory.remove_items(PLANK_ID, 1)
	inventory.remove_items(NAILS_ID, nails_per_plank)
	add_plank()
	NoiseBus.emit_noise(global_position, hit_noise_radius)
	return true


func save() -> Dictionary:
	return {"broken": is_broken, "health": health.health, "planks": planks.duplicate()}


func load_data(data: Dictionary) -> void:
	is_broken = bool(data.get("broken", false))
	health.set_health(float(data.get("health", max_health)))
	planks.clear()
	for value: Variant in data.get("planks", []):
		planks.append(float(value))
	_refresh()


# --- 하위 클래스가 바꾸는 부분 ---

func _make_material() -> Material:
	return WorldMaterials.wood("barrier_%s" % color.to_html(false), color)


## 문틀이나 손잡이 같은 장식 메시를 붙인다. 문짝과 같이 움직일 것은 _panel 아래에 둔다.
func _decorate() -> void:
	pass


## 판자가 없을 때 길을 막는가.
func _blocks_without_planks() -> bool:
	return not is_broken


## 충돌 모양과 메시의 위치. 문은 열렸을 때 옆으로 돌린다.
func _get_panel_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, panel_size.y * 0.5, 0.0))


func _get_prompt() -> String:
	return ""


func _on_interacted(_player: Player) -> void:
	pass


# --- 내부 ---

func _refresh() -> void:
	_blocking = _blocks_without_planks() or not planks.is_empty()
	var panel_transform: Transform3D = _get_panel_transform()
	_collision.transform = panel_transform
	_panel.transform = panel_transform
	_panel.visible = not is_broken
	# 부서진 뒤에는 판자가 붙어 있을 때만 충돌이 남는다.
	_collision.set_deferred(&"disabled", is_broken and planks.is_empty())
	if is_broken:
		_collision.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, panel_size.y * 0.5, 0.0))
	_rebuild_plank_meshes()
	interactable.prompt = _get_prompt()
	interactable.secondary_prompt = "F: 판자 붙이기 (%d/%d)" % [planks.size(), max_planks]
	state_changed.emit()


func _rebuild_plank_meshes() -> void:
	for child: Node in _plank_root.get_children():
		child.queue_free()
	# 나뭇결이 가로(x축)로 흐르는 판자. 못 머리는 어두운 금속 조각이다.
	var material: StandardMaterial3D = WorldMaterials.solid(
		"plank", Color(0.5, 0.38, 0.24), 0.9, 0.0, Vector3(0.35, 5.0, 5.0)
	)
	var nail: StandardMaterial3D = WorldMaterials.solid("nail", Color(0.2, 0.2, 0.22), 0.5, 0.7)
	for i: int in range(planks.size()):
		var plank: MeshInstance3D = WorldMaterials.add_box(
			_plank_root, Vector3(panel_size.x + 0.3, 0.18, panel_size.z + 0.12),
			Vector3(0.0, panel_size.y * (i + 1.0) / (max_planks + 1.0), 0.0), material
		)
		# 대충 박은 느낌이 나게 번갈아 조금씩 기울인다.
		plank.rotation.z = plank_tilt * (1.0 if i % 2 == 0 else -1.0) * (1.0 + 0.5 * (i % 3))
		for side: float in [-1.0, 1.0]:
			WorldMaterials.add_box(
				plank, Vector3(0.04, 0.04, panel_size.z + 0.15),
				Vector3(side * (panel_size.x * 0.5 + 0.06), 0.0, 0.0), nail
			)


func _on_secondary_interacted(player: Player) -> void:
	try_barricade(player)


func _on_destroyed() -> void:
	is_broken = true
	NoiseBus.emit_noise(global_position, break_noise_radius)
	_refresh()
	broken.emit()


func _notify(text: String) -> void:
	get_tree().call_group(&"hud", &"show_message", text, 2.0)
