class_name InventoryComponent
extends Node
## 아이템 목록과 무게 한도. 플레이어와 컨테이너가 함께 쓴다.

signal changed

## 기본 무게 한도(kg).
@export var base_capacity: float = 12.0

var stacks: Array[ItemStack] = []
## 가방 등이 더해 주는 한도.
var capacity_bonus: float = 0.0:
	set(value):
		capacity_bonus = value
		changed.emit()


func get_capacity() -> float:
	return base_capacity + capacity_bonus


func get_total_weight() -> float:
	var total: float = 0.0
	for stack: ItemStack in stacks:
		total += stack.get_weight()
	return total


func get_free_weight() -> float:
	return get_capacity() - get_total_weight()


## 무게 한도 안에서 실제로 넣을 수 있는 개수.
func get_addable_count(item: ItemData, count: int) -> int:
	if item.weight <= 0.0:
		return count
	return clampi(floori((get_free_weight() + 0.0001) / item.weight), 0, count)


## 넣을 수 있는 만큼 넣고, 실제로 넣은 개수를 돌려준다.
func add_item(item: ItemData, count: int = 1) -> int:
	var to_add: int = get_addable_count(item, count)
	var left: int = to_add
	if item.max_stack > 1:
		for stack: ItemStack in stacks:
			if left <= 0:
				break
			if stack.data == item and stack.count < item.max_stack:
				var fill: int = mini(left, item.max_stack - stack.count)
				stack.count += fill
				left -= fill
	while left > 0:
		var amount: int = mini(left, maxi(item.max_stack, 1))
		stacks.append(ItemStack.new(item, amount))
		left -= amount
	if to_add > 0:
		changed.emit()
	return to_add


## 개체를 그대로 넣는다(내구도 유지). 무게가 넘치면 넣지 않고 false.
func add_stack(stack: ItemStack) -> bool:
	if stack.get_weight() > get_free_weight() + 0.0001:
		return false
	if stack.data.max_stack > 1:
		add_item(stack.data, stack.count)
	else:
		stacks.append(stack)
		changed.emit()
	return true


func remove_stack(stack: ItemStack) -> void:
	stacks.erase(stack)
	changed.emit()


func remove_from_stack(stack: ItemStack, count: int) -> void:
	stack.count -= count
	if stack.count <= 0:
		stacks.erase(stack)
	changed.emit()


func count_of(id: StringName) -> int:
	var total: int = 0
	for stack: ItemStack in stacks:
		if stack.data.id == id:
			total += stack.count
	return total


func find_stack(id: StringName) -> ItemStack:
	for stack: ItemStack in stacks:
		if stack.data.id == id:
			return stack
	return null


## id인 아이템을 count개 없앤다. 모자라면 아무것도 없애지 않고 false.
func remove_items(id: StringName, count: int) -> bool:
	if count_of(id) < count:
		return false
	var left: int = count
	for stack: ItemStack in stacks.duplicate():
		if left <= 0:
			break
		if stack.data.id != id:
			continue
		var taken: int = mini(left, stack.count)
		stack.count -= taken
		left -= taken
		if stack.count <= 0:
			stacks.erase(stack)
	changed.emit()
	return true


## stack을 other로 옮긴다. 옮긴 개수를 돌려준다(무게 때문에 일부만 옮겨질 수 있다).
func transfer_to(stack: ItemStack, other: InventoryComponent) -> int:
	if not stacks.has(stack):
		return 0
	if stack.data.max_stack <= 1:
		if not other.add_stack(stack):
			return 0
		stacks.erase(stack)
		changed.emit()
		return 1
	var moved: int = other.add_item(stack.data, stack.count)
	if moved > 0:
		remove_from_stack(stack, moved)
	return moved


func clear() -> void:
	stacks.clear()
	changed.emit()


func to_array() -> Array:
	var result: Array = []
	for stack: ItemStack in stacks:
		result.append(stack.to_dict())
	return result


func load_array(source: Array) -> void:
	stacks.clear()
	for entry: Variant in source:
		if entry is Dictionary:
			var stack: ItemStack = ItemStack.from_dict(entry as Dictionary)
			if stack != null:
				stacks.append(stack)
	changed.emit()
