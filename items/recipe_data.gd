class_name RecipeData
extends Resource
## 제작 레시피. 재료를 소모하고 결과물을 만든다. 도구는 필요하지만 소모하지 않는다.

@export var id: StringName
## 재료 아이템의 id와 수량. 두 배열은 같은 순서로 짝을 이룬다.
@export var ingredient_ids: Array[StringName] = []
@export var ingredient_counts: Array[int] = []
## 필요한 도구의 id. 비어 있으면 도구가 필요 없다.
@export var required_tool: StringName = &""
@export var result: ItemData
@export var result_count: int = 1


func can_craft(inventory: InventoryComponent) -> bool:
	if result == null:
		return false
	if required_tool != &"" and inventory.count_of(required_tool) <= 0:
		return false
	# 재료가 빠지면서 비는 무게.
	var freed: float = 0.0
	for i: int in range(ingredient_ids.size()):
		if inventory.count_of(ingredient_ids[i]) < _count_at(i):
			return false
		var ingredient: ItemData = ItemDB.get_item(ingredient_ids[i])
		if ingredient != null:
			freed += ingredient.weight * _count_at(i)
	# 결과물이 재료보다 무거울 수 있다. 들어갈 자리가 없으면 재료만 사라지므로 만들지 않는다.
	var needed: float = result.weight * result_count
	return needed <= inventory.get_free_weight() + freed + 0.0001


## 만들 수 있으면 재료를 없애고 결과물을 넣는다.
func craft(inventory: InventoryComponent) -> bool:
	if not can_craft(inventory):
		return false
	for i: int in range(ingredient_ids.size()):
		inventory.remove_items(ingredient_ids[i], _count_at(i))
	inventory.add_item(result, result_count)
	return true


func describe() -> String:
	var parts: PackedStringArray = []
	for i: int in range(ingredient_ids.size()):
		var item: ItemData = ItemDB.get_item(ingredient_ids[i])
		var item_name: String = item.display_name if item != null else String(ingredient_ids[i])
		parts.append("%s %d" % [item_name, _count_at(i)])
	var text: String = "%s ← %s" % [result.display_name, " + ".join(parts)]
	if required_tool != &"":
		var tool_item: ItemData = ItemDB.get_item(required_tool)
		text += " (%s 필요)" % (tool_item.display_name if tool_item != null else String(required_tool))
	return text


func _count_at(index: int) -> int:
	return ingredient_counts[index] if index < ingredient_counts.size() else 1
