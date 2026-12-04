extends Node
## data/items/의 아이템 정의를 읽어 id로 조회한다.
## 새 아이템은 .tres 파일 하나만 추가하면 된다.

const ITEMS_DIR: String = "res://data/items/"

var _items: Dictionary[StringName, ItemData] = {}


func _ready() -> void:
	_load_items()


func get_item(id: StringName) -> ItemData:
	return _items.get(id)


func has_item(id: StringName) -> bool:
	return _items.has(id)


func get_all_ids() -> Array[StringName]:
	return _items.keys()


func _load_items() -> void:
	var dir: DirAccess = DirAccess.open(ITEMS_DIR)
	if dir == null:
		push_error("ItemDB: cannot open %s" % ITEMS_DIR)
		return
	for file_name: String in dir.get_files():
		# 내보낸 빌드에서는 .tres가 .tres.remap으로 보인다.
		var clean: String = file_name.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var item := load(ITEMS_DIR + clean) as ItemData
		if item == null or item.id == &"":
			push_warning("ItemDB: skipped %s" % clean)
			continue
		_items[item.id] = item
