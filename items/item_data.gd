class_name ItemData
extends Resource
## 아이템 정의. 변하지 않는 값만 둔다. 개체마다 다른 값은 ItemStack에 있다.

enum Type { FOOD, DRINK, WEAPON, TOOL, MATERIAL, BAG }

@export var id: StringName
@export var display_name: String
@export var type: Type
@export var weight: float = 0.1
@export var max_stack: int = 1
@export var icon: Texture2D
