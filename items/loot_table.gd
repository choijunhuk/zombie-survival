class_name LootTable
extends Resource
## 컨테이너 종류별 내용물 확률표.

@export var entries: Array[LootEntry] = []


## 표를 한 번 굴려 나온 아이템 묶음을 돌려준다.
func roll(rng: RandomNumberGenerator) -> Array[ItemStack]:
	var result: Array[ItemStack] = []
	for entry: LootEntry in entries:
		if entry == null or entry.item == null:
			continue
		# 확률 0은 따로 거른다. randf()가 정확히 0.0이면 아래 비교를 통과해 버린다.
		if entry.chance <= 0.0 or rng.randf() > entry.chance:
			continue
		var count: int = rng.randi_range(entry.min_count, maxi(entry.min_count, entry.max_count))
		if count > 0:
			result.append(ItemStack.new(entry.item, count))
	return result
