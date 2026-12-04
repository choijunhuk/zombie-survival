extends UnitSuite
## 인벤토리, 아이템 개체, 루트 테이블, 제작 레시피.


func get_title() -> String:
	return "ITEMS"


func run(_host: Node) -> void:
	_test_inventory_weight()
	_test_inventory_stacking()
	_test_inventory_add_stack()
	_test_inventory_remove()
	_test_inventory_transfer()
	_test_inventory_bonus_and_save()
	_test_item_stack()
	_test_loot_table()
	_test_recipe()


func _count_changes(inventory: InventoryComponent) -> Array[int]:
	var counter: Array[int] = [0]
	inventory.changed.connect(func() -> void: counter[0] += 1)
	return counter


func _test_inventory_weight() -> void:
	group("인벤토리 무게와 한도")
	var inventory: InventoryComponent = make_inventory(2.0)
	var brick: ItemData = make_item(&"brick", 1.0, 10)
	check("빈 인벤토리는 무게 0, 여유 = 한도", near(inventory.get_total_weight(), 0.0) and near(inventory.get_free_weight(), 2.0))
	check("기본 한도는 12kg", near(track(InventoryComponent.new()).get_capacity(), 12.0))
	check("한도까지만 넣을 수 있다 (5개 중 2개)", inventory.get_addable_count(brick, 5) == 2)
	var changes: Array[int] = _count_changes(inventory)
	check("add_item이 실제로 넣은 개수를 돌려준다", inventory.add_item(brick, 5) == 2)
	check("넣으면 changed가 한 번 나간다", changes[0] == 1)
	check("정확히 가득 찼다", near(inventory.get_total_weight(), 2.0) and near(inventory.get_free_weight(), 0.0))
	check("가득 차면 더 넣을 수 없다", inventory.get_addable_count(brick, 1) == 0)
	check("가득 찬 뒤 add_item은 0", inventory.add_item(brick, 1) == 0 and inventory.count_of(&"brick") == 2)
	check("아무것도 못 넣으면 changed가 나가지 않는다", changes[0] == 1)
	check("0개를 넣으면 0, 변화 없음", inventory.add_item(brick, 0) == 0 and changes[0] == 1)

	# 0.1kg 아이템: 0.3 / 0.1은 부동소수로 2.999...가 된다.
	var light: ItemData = make_item(&"light", 0.1, 99)
	var small: InventoryComponent = make_inventory(0.3)
	check("0.1kg 아이템이 0.3kg에 정확히 3개 들어간다", small.get_addable_count(light, 10) == 3)
	var single: ItemData = make_item(&"single", 0.1, 1)
	var bag: InventoryComponent = make_inventory(1.2)
	var added: int = 0
	for i: int in range(20):
		added += bag.add_item(single, 1)
	check("0.1kg 아이템을 하나씩 넣어도 1.2kg에 12개 (실제 %d)" % added, added == 12)
	check("하나씩 넣은 뒤 무게가 한도를 넘지 않는다", bag.get_total_weight() <= bag.get_capacity() + 0.0001)

	var feather: ItemData = make_item(&"feather", 0.0, 99)
	check("무게 0인 아이템은 가득 차도 들어간다", inventory.get_addable_count(feather, 7) == 7)
	check("부분만 들어갈 때 들어간 개수를 돌려준다", make_inventory(2.0).add_item(make_item(&"half", 0.5, 10), 10) == 4)


func _test_inventory_stacking() -> void:
	group("인벤토리 묶음 합치기")
	var inventory: InventoryComponent = make_inventory(100.0)
	var coin: ItemData = make_item(&"coin", 0.1, 5)
	inventory.add_item(coin, 3)
	check("한 묶음으로 들어간다", inventory.stacks.size() == 1 and inventory.stacks[0].count == 3)
	inventory.add_item(coin, 4)
	check("기존 묶음을 max_stack까지 채우고 나머지는 새 묶음", inventory.stacks.size() == 2 and inventory.stacks[0].count == 5 and inventory.stacks[1].count == 2)
	inventory.add_item(coin, 12)
	var sizes: Array[int] = []
	for stack: ItemStack in inventory.stacks:
		sizes.append(stack.count)
	var expected: Array[int] = [5, 5, 5, 4]
	check("많이 넣으면 여러 묶음으로 나뉜다 %s" % str(sizes), sizes == expected)
	check("count_of는 묶음을 합친다", inventory.count_of(&"coin") == 19)
	check("무게는 개수 × 단위 무게", near(inventory.get_total_weight(), 1.9))

	var tool: ItemData = make_item(&"tool", 1.0, 1)
	inventory.add_item(tool, 3)
	check("겹치지 않는 아이템은 하나씩 따로", inventory.count_of(&"tool") == 3 and inventory.stacks.size() == 7)
	check("다른 아이템 묶음과 섞이지 않는다", inventory.count_of(&"coin") == 19)
	check("find_stack은 없으면 null", inventory.find_stack(&"none") == null and inventory.find_stack(&"tool") != null)


func _test_inventory_add_stack() -> void:
	group("인벤토리 add_stack")
	var inventory: InventoryComponent = make_inventory(2.0)
	var changes: Array[int] = _count_changes(inventory)
	var sword: WeaponData = make_weapon(&"sword", 1.5, 40.0)
	var used := ItemStack.new(sword)
	used.durability = 12.5
	check("add_stack 성공", inventory.add_stack(used))
	check("같은 개체가 들어가고 내구도가 유지된다", inventory.stacks.has(used) and near(inventory.find_stack(&"sword").durability, 12.5))
	check("add_stack이 changed를 한 번 낸다", changes[0] == 1)
	check("무거우면 add_stack 실패", not inventory.add_stack(ItemStack.new(sword)))
	check("실패하면 변화도 신호도 없다", inventory.stacks.size() == 1 and changes[0] == 1)

	var box: InventoryComponent = make_inventory(2.0)
	var half: ItemData = make_item(&"half", 0.5, 10)
	check("겹치는 묶음도 전부 아니면 안 넣는다 (5개 2.5kg)", not box.add_stack(ItemStack.new(half, 5)) and box.count_of(&"half") == 0)
	box.add_item(half, 1)
	check("정확히 맞으면 들어가고 기존 묶음에 합쳐진다", box.add_stack(ItemStack.new(half, 3)) and box.stacks.size() == 1 and box.count_of(&"half") == 4)


func _test_inventory_remove() -> void:
	group("인벤토리 제거")
	var inventory: InventoryComponent = make_inventory(100.0)
	var coin: ItemData = make_item(&"coin", 0.1, 5)
	inventory.add_item(coin, 12)
	var changes: Array[int] = _count_changes(inventory)
	check("모자라면 remove_items는 false", not inventory.remove_items(&"coin", 13))
	check("모자라면 아무것도 없애지 않고 신호도 없다", inventory.count_of(&"coin") == 12 and changes[0] == 0)
	check("없는 아이템은 false", not inventory.remove_items(&"none", 1))
	check("여러 묶음에 걸쳐 없앤다", inventory.remove_items(&"coin", 7) and inventory.count_of(&"coin") == 5)
	check("빈 묶음은 사라진다", inventory.stacks.size() == 2 and changes[0] == 1)
	check("정확히 남은 만큼 없애면 비워진다", inventory.remove_items(&"coin", 5) and inventory.stacks.is_empty())

	inventory.add_item(coin, 5)
	var stack: ItemStack = inventory.find_stack(&"coin")
	inventory.remove_from_stack(stack, 2)
	check("remove_from_stack은 개수만 줄인다", stack.count == 3 and inventory.stacks.has(stack))
	inventory.remove_from_stack(stack, 3)
	check("0이 되면 묶음을 지운다", not inventory.stacks.has(stack))
	inventory.add_item(coin, 5)
	inventory.remove_stack(inventory.find_stack(&"coin"))
	check("remove_stack", inventory.count_of(&"coin") == 0)
	inventory.add_item(coin, 5)
	inventory.clear()
	check("clear", inventory.stacks.is_empty() and near(inventory.get_total_weight(), 0.0))


func _test_inventory_transfer() -> void:
	group("인벤토리 옮기기")
	var source: InventoryComponent = make_inventory(100.0)
	var target: InventoryComponent = make_inventory(4.0)
	var brick: ItemData = make_item(&"brick", 1.0, 10)
	source.add_item(brick, 10)
	var stack: ItemStack = source.find_stack(&"brick")
	check("받는 쪽 한도만큼만 옮긴다 (10개 중 4개)", source.transfer_to(stack, target) == 4)
	check("옮긴 만큼 줄고 늘어난다", source.count_of(&"brick") == 6 and target.count_of(&"brick") == 4)
	check("가득 찬 곳으로는 0", source.transfer_to(stack, target) == 0 and source.count_of(&"brick") == 6)
	check("자기 것이 아닌 묶음은 옮기지 않는다", target.transfer_to(stack, source) == 0 and source.count_of(&"brick") == 6)

	var roomy: InventoryComponent = make_inventory(100.0)
	check("전부 옮기면 원래 묶음이 사라진다", source.transfer_to(stack, roomy) == 6 and source.stacks.is_empty() and roomy.count_of(&"brick") == 6)

	var sword: WeaponData = make_weapon(&"sword", 1.5, 40.0)
	var used := ItemStack.new(sword)
	used.durability = 7.0
	source.add_stack(used)
	check("겹치지 않는 아이템은 무거우면 못 옮긴다", source.transfer_to(used, target) == 0 and source.stacks.has(used) and target.count_of(&"sword") == 0)
	check("겹치지 않는 아이템을 옮기면 1", source.transfer_to(used, roomy) == 1)
	check("옮겨도 내구도가 유지된다", not source.stacks.has(used) and roomy.stacks.has(used) and near(roomy.find_stack(&"sword").durability, 7.0))


func _test_inventory_bonus_and_save() -> void:
	group("인벤토리 가방 보너스와 저장")
	var inventory: InventoryComponent = make_inventory(2.0)
	var brick: ItemData = make_item(&"brick", 1.0, 10)
	var changes: Array[int] = _count_changes(inventory)
	inventory.capacity_bonus = 3.0
	check("capacity_bonus가 한도에 더해진다", near(inventory.get_capacity(), 5.0))
	check("capacity_bonus를 바꾸면 changed", changes[0] == 1)
	check("늘어난 만큼 더 들어간다", inventory.add_item(brick, 10) == 5)
	inventory.capacity_bonus = 0.0
	check("가방을 벗어 한도를 넘으면 여유가 음수", inventory.get_free_weight() < 0.0)
	check("한도를 넘은 상태에서는 더 못 넣는다", inventory.get_addable_count(brick, 1) == 0 and inventory.add_item(brick, 1) == 0)
	check("한도를 넘어도 가진 것은 그대로", inventory.count_of(&"brick") == 5)

	# 저장과 불러오기는 ItemDB의 실제 아이템으로 확인한다.
	var saved: InventoryComponent = make_inventory(100.0)
	var bat := ItemStack.new(ItemDB.get_item(&"baseball_bat"))
	bat.durability = 33.5
	saved.add_stack(bat)
	saved.add_item(ItemDB.get_item(&"nails"), 37)
	saved.add_item(ItemDB.get_item(&"canned_food"), 7)
	var data: Array = through_json(saved.to_array())
	check("to_array는 묶음마다 한 항목", data.size() == saved.stacks.size() and data.size() == 4)
	var loaded: InventoryComponent = make_inventory(100.0)
	loaded.add_item(ItemDB.get_item(&"plank"), 2)
	var load_changes: Array[int] = _count_changes(loaded)
	loaded.load_array(data)
	check("load_array는 기존 내용을 지우고 채운다", loaded.count_of(&"plank") == 0 and loaded.stacks.size() == 4)
	check("불러온 개수가 같다", loaded.count_of(&"nails") == 37 and loaded.count_of(&"canned_food") == 7 and loaded.count_of(&"baseball_bat") == 1)
	check("불러온 내구도가 같다", near(loaded.find_stack(&"baseball_bat").durability, 33.5))
	check("불러온 무게가 같다", near(loaded.get_total_weight(), saved.get_total_weight()))
	check("load_array가 changed를 낸다", load_changes[0] == 1)
	loaded.load_array([42, "x", {"id": "no_such_item", "count": 1}, {"id": "nails", "count": 3}])
	check("잘못된 항목은 건너뛴다", loaded.stacks.size() == 1 and loaded.count_of(&"nails") == 3)
	loaded.load_array([])
	check("빈 배열을 불러오면 비워진다", loaded.stacks.is_empty())


func _test_item_stack() -> void:
	group("ItemStack")
	var bat: ItemData = ItemDB.get_item(&"baseball_bat")
	var nails: ItemData = ItemDB.get_item(&"nails")
	var weapon := bat as WeaponData
	check("무기는 내구도가 max_durability로 시작한다", weapon != null and near(ItemStack.new(bat).durability, weapon.max_durability))
	check("총도 WeaponData로 내구도를 받는다", near(ItemStack.new(ItemDB.get_item(&"pistol")).durability, 100.0))
	var pile := ItemStack.new(nails, 7)
	check("무기가 아니면 내구도 0", near(pile.durability, 0.0))
	check("개수 기본값은 1", ItemStack.new(nails).count == 1)
	check("무게 = 단위 무게 × 개수", near(pile.get_weight(), 0.14))

	var used := ItemStack.new(bat)
	used.durability = 12.25
	var data: Dictionary = used.to_dict()
	check("to_dict에 id, count, durability가 있다", data.get("id") == "baseball_bat" and data.get("count") == 1 and near(float(data.get("durability")), 12.25))
	var back: ItemStack = ItemStack.from_dict(through_json(data))
	check("from_dict로 되돌아온다", back != null and back.data == bat and back.count == 1 and near(back.durability, 12.25))
	var pile_back: ItemStack = ItemStack.from_dict(through_json(pile.to_dict()))
	check("개수도 되돌아온다", pile_back != null and pile_back.data == nails and pile_back.count == 7)
	check("모르는 id는 null", ItemStack.from_dict({"id": "no_such_item", "count": 2}) == null)
	check("id가 없으면 null", ItemStack.from_dict({}) == null)
	var partial: ItemStack = ItemStack.from_dict({"id": "baseball_bat"})
	check("count와 durability가 없으면 1개, 새 내구도", partial != null and partial.count == 1 and near(partial.durability, weapon.max_durability))


func _make_entry(item: ItemData, chance: float, min_count: int, max_count: int) -> LootEntry:
	var entry := LootEntry.new()
	entry.item = item
	entry.chance = chance
	entry.min_count = min_count
	entry.max_count = max_count
	return entry


func _make_table(entries: Array[LootEntry]) -> LootTable:
	var table := LootTable.new()
	table.entries = entries
	return table


func _test_loot_table() -> void:
	group("LootTable")
	var coin: ItemData = make_item(&"coin", 0.1, 99)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	const ROLLS: int = 2000

	var never: LootTable = _make_table([_make_entry(coin, 0.0, 1, 1)])
	var always: LootTable = _make_table([_make_entry(coin, 1.0, 1, 1)])
	var ranged: LootTable = _make_table([_make_entry(coin, 1.0, 2, 5)])
	var reversed: LootTable = _make_table([_make_entry(coin, 1.0, 5, 2)])
	var coin_flip: LootTable = _make_table([_make_entry(coin, 0.5, 1, 1)])
	var never_drops: int = 0
	var always_drops: int = 0
	var out_of_range: int = 0
	var seen_min: bool = false
	var seen_max: bool = false
	var reversed_wrong: int = 0
	var flip_drops: int = 0
	for i: int in range(ROLLS):
		never_drops += never.roll(rng).size()
		always_drops += always.roll(rng).size()
		for stack: ItemStack in ranged.roll(rng):
			if stack.count < 2 or stack.count > 5:
				out_of_range += 1
			seen_min = seen_min or stack.count == 2
			seen_max = seen_max or stack.count == 5
		var reversed_roll: Array[ItemStack] = reversed.roll(rng)
		if reversed_roll.size() != 1 or reversed_roll[0].count != 5:
			reversed_wrong += 1
		flip_drops += coin_flip.roll(rng).size()
	check("확률 0은 나오지 않는다 (%d회)" % ROLLS, never_drops == 0)
	check("확률 1은 항상 나온다", always_drops == ROLLS)
	check("개수가 min..max 안이다", out_of_range == 0)
	check("min과 max 양 끝이 모두 나온다", seen_min and seen_max)
	check("min > max면 min개로 나온다", reversed_wrong == 0)
	check("확률 0.5는 대략 절반 (%d/%d)" % [flip_drops, ROLLS], flip_drops > ROLLS * 0.4 and flip_drops < ROLLS * 0.6)

	var no_item: LootEntry = _make_entry(null, 1.0, 1, 1)
	var holes: LootTable = _make_table([null, no_item, _make_entry(coin, 1.0, 1, 1)])
	var from_holes: Array[ItemStack] = holes.roll(rng)
	check("null 항목과 아이템 없는 항목은 건너뛴다", from_holes.size() == 1 and from_holes[0].data == coin)
	check("빈 표는 빈 결과", LootTable.new().roll(rng).is_empty())
	check("0개짜리는 묶음을 만들지 않는다", _make_table([_make_entry(coin, 1.0, 0, 0)]).roll(rng).is_empty())

	var bat: ItemData = ItemDB.get_item(&"baseball_bat")
	var weapon_roll: Array[ItemStack] = _make_table([_make_entry(bat, 1.0, 1, 1)]).roll(rng)
	check("루팅한 무기는 내구도가 가득하다", weapon_roll.size() == 1 and near(weapon_roll[0].durability, (bat as WeaponData).max_durability))

	var mixed: LootTable = _make_table([_make_entry(coin, 0.5, 1, 9), _make_entry(bat, 0.3, 1, 1)])
	var first := RandomNumberGenerator.new()
	var second := RandomNumberGenerator.new()
	first.seed = 77
	second.seed = 77
	var same: bool = true
	for i: int in range(200):
		var a: Array[ItemStack] = mixed.roll(first)
		var b: Array[ItemStack] = mixed.roll(second)
		if a.size() != b.size():
			same = false
			continue
		for index: int in range(a.size()):
			same = same and a[index].data == b[index].data and a[index].count == b[index].count
	check("같은 시드는 같은 결과", same)


func _test_recipe() -> void:
	group("RecipeData")
	var wood: ItemData = make_item(&"wood", 0.5, 10)
	var glue: ItemData = make_item(&"glue", 0.1, 10)
	var saw: ItemData = make_item(&"saw", 1.0, 1)
	var chair: ItemData = make_item(&"chair", 0.2, 5)
	var recipe := RecipeData.new()
	recipe.id = &"chair"
	recipe.ingredient_ids = [&"wood", &"glue"]
	recipe.ingredient_counts = [3]
	recipe.required_tool = &"saw"
	recipe.result = chair
	recipe.result_count = 2

	var inventory: InventoryComponent = make_inventory(100.0)
	check("빈 인벤토리로는 만들 수 없다", not recipe.can_craft(inventory) and not recipe.craft(inventory))
	inventory.add_item(wood, 3)
	inventory.add_item(glue, 1)
	check("도구가 없으면 만들 수 없다", not recipe.can_craft(inventory))
	check("도구 없이 craft하면 false, 재료 그대로", not recipe.craft(inventory) and inventory.count_of(&"wood") == 3 and inventory.count_of(&"glue") == 1)
	inventory.add_item(saw, 1)
	check("재료와 도구가 있으면 만들 수 있다", recipe.can_craft(inventory))
	inventory.remove_items(&"wood", 1)
	check("재료 개수가 모자라면 만들 수 없다", not recipe.can_craft(inventory) and not recipe.craft(inventory))
	check("실패하면 재료가 줄지 않는다", inventory.count_of(&"wood") == 2 and inventory.count_of(&"chair") == 0)
	inventory.add_item(wood, 3)
	inventory.remove_items(&"glue", 1)
	check("재료 한 종류가 없으면 만들 수 없다", not recipe.can_craft(inventory))
	inventory.add_item(glue, 2)
	check("craft 성공", recipe.craft(inventory))
	check("재료를 소모한다 (나무 5→2)", inventory.count_of(&"wood") == 2)
	check("counts가 ids보다 짧으면 나머지는 1개 (접착제 2→1)", inventory.count_of(&"glue") == 1)
	check("도구는 소모하지 않는다", inventory.count_of(&"saw") == 1)
	check("결과물이 result_count만큼 들어온다", inventory.count_of(&"chair") == 2)

	recipe.required_tool = &""
	inventory.remove_items(&"saw", 1)
	inventory.add_item(wood, 1)
	check("도구가 필요 없는 레시피는 도구 없이 된다", recipe.craft(inventory) and inventory.count_of(&"chair") == 4)
	recipe.result = null
	inventory.add_item(wood, 3)
	inventory.add_item(glue, 1)
	check("결과물이 없는 레시피는 만들 수 없다", not recipe.can_craft(inventory) and not recipe.craft(inventory))

	# 실제 데이터: 가시 방망이.
	var spiked: RecipeData = RecipeDB.get_recipe(&"spiked_bat")
	check("spiked_bat 레시피가 있다", spiked != null)
	if spiked == null:
		return
	var bag: InventoryComponent = make_inventory(12.0)
	bag.add_item(ItemDB.get_item(&"baseball_bat"), 1)
	bag.add_item(ItemDB.get_item(&"nails"), 6)
	check("망치가 없으면 가시 방망이를 못 만든다", not spiked.can_craft(bag))
	bag.add_item(ItemDB.get_item(&"hammer"), 1)
	check("가시 방망이 제작", spiked.craft(bag))
	check("방망이 1, 못 4를 쓰고 망치는 남는다", bag.count_of(&"baseball_bat") == 0 and bag.count_of(&"nails") == 2 and bag.count_of(&"hammer") == 1)
	var made: ItemStack = bag.find_stack(&"spiked_bat")
	check("결과물은 새 내구도로 들어온다", made != null and near(made.durability, (made.data as WeaponData).max_durability))
	check("describe에 도구가 표시된다", spiked.describe().contains("필요") and spiked.describe().contains(ItemDB.get_item(&"hammer").display_name))

	# 결과물(1.2kg)이 재료(방망이 1.0 + 못 0.08)보다 무겁다. 가방이 거의 차 있으면 결과물이 들어갈 자리가 없다.
	var full: InventoryComponent = make_inventory(12.0)
	full.add_item(ItemDB.get_item(&"hammer"), 1)
	full.add_item(ItemDB.get_item(&"baseball_bat"), 1)
	full.add_item(ItemDB.get_item(&"nails"), 9)
	full.add_item(ItemDB.get_item(&"plank"), 10)
	check("준비: 11.98kg이 다 들어갔다", near(full.get_total_weight(), 11.98) and full.count_of(&"plank") == 10)
	var crafted: bool = spiked.craft(full)
	var result_kept: bool = crafted and full.count_of(&"spiked_bat") == 1
	var refused: bool = not crafted and full.count_of(&"baseball_bat") == 1 and full.count_of(&"nails") == 9
	check("[BUG] 가방이 거의 찼을 때 제작해도 재료만 사라지지 않는다 (craft=%s, 가시 방망이 %d, 방망이 %d)" % [crafted, full.count_of(&"spiked_bat"), full.count_of(&"baseball_bat")], result_kept or refused)
