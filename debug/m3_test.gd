extends TestBase
## M3 완료 기준: 냉장고에서 통조림을 꺼내 먹으면 허기가 회복되고,
## 무게 한도를 넘으면 더 담을 수 없다.


func get_title() -> String:
	return "M3 TEST"


func _run_tests() -> void:
	var fridge := main.find_child("Fridge", true, false) as LootContainer
	check("냉장고가 있다", fridge != null)
	var canned: ItemData = ItemDB.get_item(&"canned_food")
	var water: ItemData = ItemDB.get_item(&"water_bottle")
	check("아이템 5종이 등록돼 있다", ItemDB.get_all_ids().size() >= 5 and canned != null)

	# 냉장고 앞에 서서 바라본다.
	teleport_player(fridge.global_position + Vector3(0.0, 0.05, 1.2))
	await wait(0.3)
	check("냉장고를 보면 안내가 뜬다", player.interaction.get_prompt_text().contains("냉장고"))

	player.interaction.current.interact(player)
	await wait(0.1)
	check("E로 냉장고가 열린다", inventory_ui.call(&"is_open"))
	var in_fridge: int = fridge.inventory.count_of(&"canned_food")
	check("처음 열 때 통조림이 채워진다 (%d개)" % in_fridge, in_fridge >= 2)

	inventory_ui.call(&"move_to_player", fridge.inventory.find_stack(&"canned_food"))
	check("통조림을 꺼낸다", player.inventory.count_of(&"canned_food") == in_fridge)

	player.needs.hunger = 40.0
	var eaten: bool = inventory_ui.call(&"use_item", player.inventory.find_stack(&"canned_food"))
	check("먹으면 허기가 회복된다 (%d)" % roundi(player.needs.hunger),
		eaten and is_equal_approx(player.needs.hunger, 75.0))
	check("먹은 만큼 줄어든다", player.inventory.count_of(&"canned_food") == in_fridge - 1)

	# 무게 한도. 기본 12kg에 방망이 1kg과 통조림이 들어 있다.
	var added: int = player.inventory.add_item(water, 100)
	check("한도까지만 들어간다 (물병 %d개)" % added, added > 0 and added < 100)
	check("무게가 한도를 넘지 않는다 (%.1f / %.1f kg)" % [
		player.inventory.get_total_weight(), player.inventory.get_capacity()
	], player.inventory.get_total_weight() <= player.inventory.get_capacity() + 0.001)
	check("가득 차면 더 담을 수 없다", player.inventory.add_item(water, 1) == 0)
	fridge.inventory.add_item(water, 1)
	var moved: int = inventory_ui.call(&"move_to_player", fridge.inventory.find_stack(&"water_bottle"))
	check("UI로도 더 꺼낼 수 없다", moved == 0)

	# 가방을 장착하면 한도가 늘어난다.
	player.inventory.remove_items(&"water_bottle", 2)
	player.inventory.add_item(ItemDB.get_item(&"backpack"), 1)
	inventory_ui.call(&"use_item", player.inventory.find_stack(&"backpack"))
	check("가방을 장착하면 한도가 늘어난다 (%.1f kg)" % player.inventory.get_capacity(),
		is_equal_approx(player.inventory.get_capacity(), 22.0))

	inventory_ui.call(&"close")
	check("UI가 닫힌다", not inventory_ui.call(&"is_open"))

	# 생존 수치는 게임 시간에 따라 준다.
	player.needs.set_all(100.0)
	TimeManager.advance_minutes(60)
	check("1시간에 허기 -4, 갈증 -6, 피로 -5",
		absf(player.needs.hunger - 96.0) < 0.01
		and absf(player.needs.thirst - 94.0) < 0.01
		and absf(player.needs.fatigue - 95.0) < 0.01)

	player.needs.hunger = 0.0
	var health_before: float = player.health.health
	TimeManager.advance_minutes(60)
	check("굶으면 1시간에 체력 -5",
		absf((health_before - player.health.health) - 5.0) < 0.01)

	player.needs.fatigue = 0.0
	TimeManager.advance_minutes(1)
	check("피로가 바닥나면 이동과 공격이 30% 줄어든다",
		is_equal_approx(player.speed_multiplier, 0.7)
		and is_equal_approx(player.damage_multiplier, 0.7))

	# 무기 내구도.
	player.needs.set_all(100.0)
	TimeManager.advance_minutes(1)
	teleport_player(Vector3(0.0, 0.05, 0.0))
	var target: Zombie = spawn_zombie(Vector3(0.0, 0.05, -1.3), PI)
	await wait(0.2)
	var bat: ItemStack = player.equipment.weapon_stack
	var durability_before: float = bat.durability
	player.combat.try_attack()
	check("때리면 내구도가 준다", bat.durability < durability_before)
	target.queue_free()
