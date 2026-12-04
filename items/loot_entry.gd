class_name LootEntry
extends Resource
## 루트 테이블의 한 줄.

@export var item: ItemData
@export_range(0.0, 1.0) var chance: float = 1.0
@export var min_count: int = 1
@export var max_count: int = 1
