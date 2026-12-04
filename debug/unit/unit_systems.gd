extends UnitSuite
## 체력, 생존 수치, 게임 시간, 데이터 파일 검증.

var _host: Node


func get_title() -> String:
	return "SYSTEMS"


func run(host: Node) -> void:
	_host = host
	_test_health()
	_test_time_manager()
	_test_needs_rates()
	_test_needs_health()
	_test_item_data()
	_test_recipe_data()
	_test_loot_data()
	reset_time()


func _test_health() -> void:
	group("HealthComponent")
	var health := HealthComponent.new()
	health.max_health = 80.0
	_host.add_child(health)
	check("체력은 max_health로 시작한다", near(health.health, 80.0) and not health.is_dead())
	health.max_health = 100.0
	health.reset()

	var changed: Array[float] = []
	var damaged: Array[float] = []
	var positions: Array[Vector3] = []
	var deaths: Array[int] = [0]
	health.health_changed.connect(func(current: float, _maximum: float) -> void: changed.append(current))
	health.damaged.connect(func(amount: float, from: Vector3) -> void:
		damaged.append(amount)
		positions.append(from)
	)
	health.died.connect(func() -> void: deaths[0] += 1)

	health.take_damage(30.0, Vector3(1.0, 2.0, 3.0))
	check("피해만큼 줄어든다", near(health.health, 70.0))
	check("health_changed와 damaged가 나간다", changed.size() == 1 and near(changed[0], 70.0) and damaged.size() == 1 and near(damaged[0], 30.0))
	check("damaged에 맞은 방향이 전달된다", positions.size() == 1 and positions[0] == Vector3(1.0, 2.0, 3.0))
	health.take_damage(0.0)
	health.take_damage(-10.0)
	check("0 이하의 피해는 무시한다", near(health.health, 70.0) and changed.size() == 1)

	health.invulnerable = true
	health.take_damage(50.0)
	check("무적이면 피해가 없다", near(health.health, 70.0) and damaged.size() == 1)
	health.invulnerable = false

	health.heal(10.0)
	check("회복", near(health.health, 80.0))
	health.heal(500.0)
	check("회복은 최대 체력을 넘지 않는다", near(health.health, 100.0))
	var before: int = changed.size()
	health.heal(-5.0)
	health.heal(0.0)
	check("0 이하의 회복은 무시한다", near(health.health, 100.0) and changed.size() == before)

	health.set_health(250.0)
	check("set_health는 위로 자른다", near(health.health, 100.0))
	health.set_health(-5.0)
	check("set_health는 아래로 자른다", near(health.health, 0.0))
	check("set_health로는 died가 나가지 않는다", deaths[0] == 0)
	health.set_health(40.0)

	health.take_damage(999.0)
	check("체력은 0 아래로 내려가지 않는다", near(health.health, 0.0) and health.is_dead())
	check("died가 한 번 나간다", deaths[0] == 1)
	var damaged_before: int = damaged.size()
	health.take_damage(10.0)
	health.take_damage(10.0)
	check("죽은 뒤에는 피해도 died도 없다", deaths[0] == 1 and damaged.size() == damaged_before)
	health.heal(50.0)
	check("죽은 뒤에는 회복되지 않는다", near(health.health, 0.0))
	health.reset()
	check("reset으로 되살아난다", near(health.health, 100.0) and not health.is_dead())
	health.take_damage(100.0)
	check("정확히 0이 되는 피해로도 죽는다", health.is_dead() and deaths[0] == 2)
	health.free()


func _test_time_manager() -> void:
	group("TimeManager")
	reset_time()
	check("08:00에 시작한다", TimeManager.get_clock_text() == "08:00" and TimeManager.get_hour() == 8)
	check("1일차로 시작한다", TimeManager.get_day() == 1 and TimeManager.get_minute_of_day() == 480)

	var minutes: Array[int] = []
	var hours: Array[int] = []
	var days: Array[int] = []
	var on_minute: Callable = func(elapsed: int) -> void: minutes.append(elapsed)
	var on_hour: Callable = func(hour: int) -> void: hours.append(hour)
	var on_day: Callable = func(day: int) -> void: days.append(day)
	TimeManager.minute_passed.connect(on_minute)
	TimeManager.hour_passed.connect(on_hour)
	TimeManager.day_passed.connect(on_day)

	TimeManager.advance_minutes(5)
	check("시계 표시는 두 자리씩 (08:05)", TimeManager.get_clock_text() == "08:05")
	check("minute_passed가 분마다 나간다", minutes.size() == 5 and minutes[4] == 5)
	check("정각이 아니면 hour_passed가 없다", hours.is_empty())
	TimeManager.advance_minutes(55)
	check("한 시간 뒤 hour_passed(9)", hours.size() == 1 and hours[0] == 9 and TimeManager.get_clock_text() == "09:00")

	TimeManager.advance_minutes(899)
	check("23:59는 아직 1일차", TimeManager.get_clock_text() == "23:59" and TimeManager.get_day() == 1)
	TimeManager.advance_minutes(1)
	check("자정에 시계가 00:00이 된다", TimeManager.get_clock_text() == "00:00" and TimeManager.get_hour() == 0)
	check("자정에 get_day가 2일차로 넘어간다", TimeManager.get_day() == 2)
	check("자정에는 day_passed가 아직 없다 (24시간이 안 지났다)", days.is_empty() and GameState.days_survived == 0)
	TimeManager.advance_minutes(65)
	check("자정 뒤 시계 (01:05)", TimeManager.get_clock_text() == "01:05")

	TimeManager.advance_minutes(MINUTES_PER_DAY - 1025)
	check("24시간 뒤 다시 08:00", TimeManager.get_clock_text() == "08:00" and TimeManager.elapsed_minutes == MINUTES_PER_DAY)
	check("24시간 동안 hour_passed 24번", hours.size() == 24 and hours[23] == 8 and hours[15] == 0)
	check("24시간 뒤 day_passed(1) 한 번", days.size() == 1 and days[0] == 1)
	check("24시간 동안 minute_passed 1440번", minutes.size() == MINUTES_PER_DAY)
	check("GameState에 1일 생존이 기록된다", GameState.days_survived == 1)
	TimeManager.advance_minutes(MINUTES_PER_DAY)
	check("48시간 뒤 day_passed(2), 3일차", days.size() == 2 and days[1] == 2 and TimeManager.get_day() == 3 and GameState.days_survived == 2)

	GameState.is_game_over = true
	TimeManager.advance_minutes(MINUTES_PER_DAY)
	check("게임 오버 뒤에는 생존 일수가 늘지 않는다", GameState.days_survived == 2)
	GameState.is_game_over = false

	reset_time()
	TimeManager.advance_minutes(777)
	var saved: Dictionary = through_json(TimeManager.save())
	var clock: String = TimeManager.get_clock_text()
	TimeManager.clock_scale = 30.0
	TimeManager.reset()
	TimeManager.running = false
	check("reset은 시간과 배율을 되돌린다", TimeManager.elapsed_minutes == 0 and near(TimeManager.clock_scale, 1.0))
	minutes.clear()
	TimeManager.load_data(saved)
	check("save/load_data로 시각이 되돌아온다", TimeManager.elapsed_minutes == 777 and TimeManager.get_clock_text() == clock)
	check("load_data가 minute_passed로 갱신을 알린다", minutes.size() == 1 and minutes[0] == 777)
	TimeManager.load_data({})
	check("빈 데이터는 0분", TimeManager.elapsed_minutes == 0)

	TimeManager.minute_passed.disconnect(on_minute)
	TimeManager.hour_passed.disconnect(on_hour)
	TimeManager.day_passed.disconnect(on_day)
	reset_time()


const MINUTES_PER_DAY: int = 1440


## HealthComponent와 NeedsComponent를 형제로 둔 최소 구성.
func _make_survivor() -> Node:
	var root := Node.new()
	var health := HealthComponent.new()
	health.name = "HealthComponent"
	root.add_child(health)
	var needs := NeedsComponent.new()
	needs.name = "NeedsComponent"
	root.add_child(needs)
	_host.add_child(root)
	return root


func _test_needs_rates() -> void:
	group("NeedsComponent 수치")
	reset_time()
	var root: Node = _make_survivor()
	var needs := root.get_node("NeedsComponent") as NeedsComponent
	var health := root.get_node("HealthComponent") as HealthComponent
	check("수치는 100으로 시작한다", near(needs.hunger, 100.0) and near(needs.thirst, 100.0) and near(needs.fatigue, 100.0))
	var changes: Array[int] = [0]
	needs.needs_changed.connect(func() -> void: changes[0] += 1)

	TimeManager.advance_minutes(60)
	check("허기 시간당 -4 (%.2f)" % needs.hunger, near(needs.hunger, 96.0))
	check("갈증 시간당 -6 (%.2f)" % needs.thirst, near(needs.thirst, 94.0))
	check("깨어 있으면 피로 시간당 -5 (%.2f)" % needs.fatigue, near(needs.fatigue, 95.0))
	check("needs_changed가 분마다 나간다", changes[0] == 60)
	check("체력이 가득하면 회복해도 100", near(health.health, 100.0))

	needs.is_sleeping = true
	needs.fatigue = 50.0
	TimeManager.advance_minutes(60)
	check("자면 피로 시간당 +12 (%.2f)" % needs.fatigue, near(needs.fatigue, 62.0))
	check("자는 동안에도 허기와 갈증은 줄어든다", near(needs.hunger, 92.0) and near(needs.thirst, 88.0))
	needs.fatigue = 99.95
	TimeManager.advance_minutes(5)
	check("피로 회복은 100을 넘지 않는다", near(needs.fatigue, 100.0) and needs.fatigue <= 100.0)
	needs.is_sleeping = false

	needs.hunger = 0.03
	needs.thirst = 0.03
	needs.fatigue = 0.03
	check("피로가 남아 있으면 배율 1.0", near(needs.get_performance_multiplier(), 1.0) and not needs.is_exhausted())
	TimeManager.advance_minutes(3)
	check("수치는 0 아래로 내려가지 않는다", needs.hunger == 0.0 and needs.thirst == 0.0 and needs.fatigue == 0.0)
	check("피로 0이면 탈진, 배율 0.7", needs.is_exhausted() and near(needs.get_performance_multiplier(), 0.7))

	var meal := FoodData.new()
	meal.hunger_restore = 30.0
	meal.thirst_restore = 0.0
	needs.hunger = 90.0
	needs.thirst = 20.0
	var before: int = changes[0]
	needs.consume(meal)
	check("consume은 100에서 멈춘다", near(needs.hunger, 100.0) and near(needs.thirst, 20.0))
	check("consume이 needs_changed를 낸다", changes[0] == before + 1)
	var water := ItemDB.get_item(&"water_bottle") as FoodData
	check("물병은 FoodData이고 갈증을 회복한다", water != null and water.thirst_restore > 0.0)
	if water != null:
		needs.consume(water)
		check("물을 마시면 갈증 수치가 오른다", needs.thirst > 20.0 and needs.thirst <= 100.0)

	needs.set_all(150.0)
	check("set_all은 0~100으로 자른다", near(needs.hunger, 100.0) and near(needs.thirst, 100.0) and near(needs.fatigue, 100.0))
	needs.hunger = 12.5
	needs.thirst = 34.0
	needs.fatigue = 56.0
	needs.is_sleeping = true
	var saved: Dictionary = through_json(needs.save())
	needs.set_all(1.0)
	needs.load_data(saved)
	check("save/load_data로 수치가 되돌아온다", near(needs.hunger, 12.5) and near(needs.thirst, 34.0) and near(needs.fatigue, 56.0))
	check("불러오면 깨어 있는 상태다", not needs.is_sleeping)

	root.free()
	TimeManager.advance_minutes(3)
	check("해제한 뒤 시간이 흘러도 문제없다", TimeManager.elapsed_minutes > 0)
	reset_time()


func _test_needs_health() -> void:
	group("NeedsComponent와 체력")
	reset_time()
	var root: Node = _make_survivor()
	var needs := root.get_node("NeedsComponent") as NeedsComponent
	var health := root.get_node("HealthComponent") as HealthComponent

	needs.set_all(100.0)
	needs.hunger = 0.0
	TimeManager.advance_minutes(60)
	check("굶주리면 체력 시간당 -5 (%.2f)" % health.health, near(health.health, 95.0))

	health.reset()
	needs.set_all(100.0)
	needs.thirst = 0.0
	TimeManager.advance_minutes(60)
	check("탈수면 체력 시간당 -8 (%.2f)" % health.health, near(health.health, 92.0))

	health.reset()
	needs.set_all(0.0)
	TimeManager.advance_minutes(60)
	check("둘 다 0이면 시간당 -13 (%.2f)" % health.health, near(health.health, 87.0))

	health.set_health(50.0)
	needs.set_all(100.0)
	TimeManager.advance_minutes(60)
	check("허기와 갈증이 50 이상이면 체력 시간당 +2 (%.2f)" % health.health, near(health.health, 52.0))

	health.set_health(50.0)
	needs.set_all(100.0)
	needs.thirst = 49.0
	TimeManager.advance_minutes(60)
	check("갈증이 50 미만이면 회복하지 않는다", near(health.health, 50.0))
	health.set_health(50.0)
	needs.set_all(100.0)
	needs.hunger = 49.0
	TimeManager.advance_minutes(60)
	check("허기가 50 미만이면 회복하지 않는다", near(health.health, 50.0))
	health.set_health(50.0)
	needs.set_all(100.0)
	needs.fatigue = 0.0
	TimeManager.advance_minutes(60)
	check("피로는 체력 회복과 상관없다", near(health.health, 52.0))

	# 설계 문서: 첫날 아무것도 먹지 않으면 체력 약 41로 생존한다.
	health.reset()
	needs.set_all(100.0)
	TimeManager.advance_minutes(MINUTES_PER_DAY)
	check("24시간 굶으면 체력 약 41 (%.1f)" % health.health, near(health.health, 41.3, 0.5) and not health.is_dead())
	check("24시간 뒤 허기 4, 갈증 0, 피로 0", near(needs.hunger, 4.0, 0.01) and needs.thirst == 0.0 and needs.fatigue == 0.0)

	var deaths: Array[int] = [0]
	health.died.connect(func() -> void: deaths[0] += 1)
	health.set_health(0.5)
	needs.set_all(0.0)
	TimeManager.advance_minutes(120)
	check("굶어 죽으면 died가 한 번만 나간다", health.is_dead() and deaths[0] == 1)

	# 체력 노드가 없어도 수치는 줄어든다.
	var lonely := NeedsComponent.new()
	_host.add_child(lonely)
	lonely.hunger = 0.0
	TimeManager.advance_minutes(60)
	check("체력 컴포넌트 없이도 동작한다", near(lonely.thirst, 94.0))
	lonely.free()
	root.free()
	reset_time()


func _test_item_data() -> void:
	group("data/items 검증")
	var files: Array[String] = list_tres("res://data/items/")
	check("data/items에 .tres가 있다 (%d개)" % files.size(), files.size() >= 11)
	var seen: Dictionary[StringName, String] = {}
	var problems: PackedStringArray = []
	for file_name: String in files:
		var item := load("res://data/items/" + file_name) as ItemData
		if item == null:
			problems.append("%s: ItemData로 읽히지 않음" % file_name)
			continue
		if item.id == &"":
			problems.append("%s: id 없음" % file_name)
		elif seen.has(item.id):
			problems.append("%s: id %s가 %s와 겹침" % [file_name, item.id, seen[item.id]])
		else:
			seen[item.id] = file_name
		if ItemDB.get_item(item.id) != item:
			problems.append("%s: ItemDB에 등록되지 않음" % file_name)
		if String(item.id) != file_name.get_basename():
			problems.append("%s: 파일 이름과 id(%s)가 다름" % [file_name, item.id])
		if item.display_name.is_empty():
			problems.append("%s: display_name 없음" % file_name)
		if item.weight <= 0.0:
			problems.append("%s: weight %.2f" % [file_name, item.weight])
		if item.max_stack < 1:
			problems.append("%s: max_stack %d" % [file_name, item.max_stack])
		var weapon := item as WeaponData
		if weapon != null and (weapon.max_durability <= 0.0 or weapon.damage <= 0.0 or weapon.max_stack != 1):
			problems.append("%s: 무기 수치 이상" % file_name)
		var gun := item as GunData
		if gun != null and not ItemDB.has_item(gun.ammo_id):
			problems.append("%s: 탄약 %s 없음" % [file_name, gun.ammo_id])
		var food := item as FoodData
		if food != null and food.hunger_restore <= 0.0 and food.thirst_restore <= 0.0:
			problems.append("%s: 회복량 없음" % file_name)
		var bag := item as BagData
		if bag != null and bag.capacity_bonus <= 0.0:
			problems.append("%s: capacity_bonus %.1f" % [file_name, bag.capacity_bonus])
	check("아이템 정의가 모두 올바르다 %s" % ", ".join(problems), problems.is_empty())
	check("ItemDB의 개수가 파일 수와 같다", ItemDB.get_all_ids().size() == files.size())
	check("모르는 id는 null, has_item false", ItemDB.get_item(&"no_such_item") == null and not ItemDB.has_item(&"no_such_item"))
	check("바리케이드 재료가 있다", ItemDB.has_item(Barrier.PLANK_ID) and ItemDB.has_item(Barrier.NAILS_ID) and ItemDB.has_item(Barrier.HAMMER_ID))


func _test_recipe_data() -> void:
	group("data/recipes 검증")
	var files: Array[String] = list_tres("res://data/recipes/")
	check("data/recipes에 .tres가 있다 (%d개)" % files.size(), files.size() >= 1)
	var seen: Array[StringName] = []
	var problems: PackedStringArray = []
	for file_name: String in files:
		var recipe := load("res://data/recipes/" + file_name) as RecipeData
		if recipe == null:
			problems.append("%s: RecipeData로 읽히지 않음" % file_name)
			continue
		if recipe.id == &"" or seen.has(recipe.id):
			problems.append("%s: id가 없거나 겹침" % file_name)
		seen.append(recipe.id)
		if RecipeDB.get_recipe(recipe.id) != recipe:
			problems.append("%s: RecipeDB에 등록되지 않음" % file_name)
		if recipe.ingredient_ids.is_empty():
			problems.append("%s: 재료 없음" % file_name)
		if recipe.ingredient_counts.size() != recipe.ingredient_ids.size():
			problems.append("%s: 재료 id와 개수 배열의 길이가 다름" % file_name)
		for id: StringName in recipe.ingredient_ids:
			if not ItemDB.has_item(id):
				problems.append("%s: 재료 %s 없음" % [file_name, id])
		for amount: int in recipe.ingredient_counts:
			if amount < 1:
				problems.append("%s: 재료 개수 %d" % [file_name, amount])
		if recipe.required_tool != &"" and not ItemDB.has_item(recipe.required_tool):
			problems.append("%s: 도구 %s 없음" % [file_name, recipe.required_tool])
		if recipe.result == null or ItemDB.get_item(recipe.result.id) != recipe.result:
			problems.append("%s: 결과물이 ItemDB에 없음" % file_name)
		if recipe.result_count < 1:
			problems.append("%s: result_count %d" % [file_name, recipe.result_count])
	check("레시피가 모두 올바르다 %s" % ", ".join(problems), problems.is_empty())
	check("RecipeDB의 개수가 파일 수와 같다", RecipeDB.get_all().size() == files.size())
	check("모르는 레시피는 null", RecipeDB.get_recipe(&"no_such_recipe") == null)


func _test_loot_data() -> void:
	group("data/loot 검증")
	var files: Array[String] = list_tres("res://data/loot/")
	check("data/loot에 .tres가 있다 (%d개)" % files.size(), files.size() >= 3)
	var problems: PackedStringArray = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for file_name: String in files:
		var table := load("res://data/loot/" + file_name) as LootTable
		if table == null:
			problems.append("%s: LootTable로 읽히지 않음" % file_name)
			continue
		if table.entries.is_empty():
			problems.append("%s: 항목 없음" % file_name)
		for index: int in range(table.entries.size()):
			var entry: LootEntry = table.entries[index]
			if entry == null or entry.item == null:
				problems.append("%s[%d]: 항목 또는 아이템이 비어 있음" % [file_name, index])
				continue
			if ItemDB.get_item(entry.item.id) != entry.item:
				problems.append("%s[%d]: %s가 ItemDB에 없음" % [file_name, index, entry.item.id])
			if entry.chance <= 0.0 or entry.chance > 1.0:
				problems.append("%s[%d]: chance %.2f" % [file_name, index, entry.chance])
			if entry.min_count < 1 or entry.max_count < entry.min_count:
				problems.append("%s[%d]: 개수 %d..%d" % [file_name, index, entry.min_count, entry.max_count])
		for i: int in range(200):
			for stack: ItemStack in table.roll(rng):
				if stack.count < 1 or not ItemDB.has_item(stack.data.id):
					problems.append("%s: 굴린 결과가 이상함" % file_name)
	check("루트 테이블이 모두 올바르다 %s" % ", ".join(problems), problems.is_empty())
