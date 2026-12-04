class_name ItemStack
extends RefCounted
## 아이템 개체. 정의(ItemData)를 참조하고 수량과 현재 내구도를 따로 가진다.

var data: ItemData
var count: int = 1
## 무기일 때만 의미가 있다.
var durability: float = 0.0


func _init(item: ItemData = null, amount: int = 1) -> void:
	data = item
	count = amount
	var weapon := item as WeaponData
	if weapon != null:
		durability = weapon.max_durability


func get_weight() -> float:
	return data.weight * count


func to_dict() -> Dictionary:
	return {"id": String(data.id), "count": count, "durability": durability}


static func from_dict(source: Dictionary) -> ItemStack:
	var item: ItemData = ItemDB.get_item(StringName(str(source.get("id", ""))))
	if item == null:
		return null
	var stack := ItemStack.new(item, int(source.get("count", 1)))
	stack.durability = float(source.get("durability", stack.durability))
	return stack
