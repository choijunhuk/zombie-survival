class_name PlayerEquipment
extends Node
## 장착 슬롯(주무기, 가방)과 아이템 사용. 장착한 아이템은 인벤토리에 그대로 남아 무게에 포함된다.

signal equipment_changed

var weapon_stack: ItemStack = null
var bag_stack: ItemStack = null

@onready var _inventory: InventoryComponent = $"../Inventory"
@onready var _combat: PlayerCombat = $"../Combat"
@onready var _needs: NeedsComponent = $"../Needs"


func _ready() -> void:
	_inventory.changed.connect(_on_inventory_changed)
	_combat.weapon_broke.connect(_on_weapon_broke)


func is_equipped(stack: ItemStack) -> bool:
	return stack != null and (stack == weapon_stack or stack == bag_stack)


## 음식과 물은 먹고, 무기와 가방은 장착하거나 해제한다.
func use_item(stack: ItemStack) -> bool:
	if stack == null or not _inventory.stacks.has(stack):
		return false
	match stack.data.type:
		ItemData.Type.FOOD, ItemData.Type.DRINK:
			var food := stack.data as FoodData
			if food == null:
				return false
			_needs.consume(food)
			_inventory.remove_from_stack(stack, 1)
			return true
		ItemData.Type.WEAPON:
			set_weapon(null if stack == weapon_stack else stack)
			return true
		ItemData.Type.BAG:
			set_bag(null if stack == bag_stack else stack)
			return true
	return false


func set_weapon(stack: ItemStack) -> void:
	weapon_stack = stack
	_combat.equipped_stack = stack
	equipment_changed.emit()


func set_bag(stack: ItemStack) -> void:
	bag_stack = stack
	var bag: BagData = (stack.data as BagData) if stack != null else null
	_inventory.capacity_bonus = bag.capacity_bonus if bag != null else 0.0
	equipment_changed.emit()


func save() -> Dictionary:
	return {
		"weapon": _inventory.stacks.find(weapon_stack),
		"bag": _inventory.stacks.find(bag_stack),
	}


func load_data(data: Dictionary) -> void:
	set_weapon(_stack_at(int(data.get("weapon", -1))))
	set_bag(_stack_at(int(data.get("bag", -1))))


func _stack_at(index: int) -> ItemStack:
	if index < 0 or index >= _inventory.stacks.size():
		return null
	return _inventory.stacks[index]


func _on_inventory_changed() -> void:
	# 장착한 아이템을 컨테이너로 옮겼으면 슬롯을 비운다.
	if weapon_stack != null and not _inventory.stacks.has(weapon_stack):
		set_weapon(null)
	if bag_stack != null and not _inventory.stacks.has(bag_stack):
		set_bag(null)


func _on_weapon_broke(_weapon: WeaponData) -> void:
	var broken: ItemStack = weapon_stack
	weapon_stack = null
	equipment_changed.emit()
	if broken != null:
		_inventory.remove_stack(broken)
	get_tree().call_group(&"hud", &"show_message", "무기가 부서졌다", 2.5)
