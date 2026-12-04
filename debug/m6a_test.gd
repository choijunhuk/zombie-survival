extends TestBase
## M6a 완료 기준: 저장한 뒤 재시작해도 위치, 인벤토리, 컨테이너, 시간이 그대로다.

const PLAYER_AT := Vector3(3.0, 0.05, 2.0)
const PLAYER_YAW: float = 1.2
const PLAYER_PITCH: float = -0.3
const ZOMBIE_A_AT := Vector3(-20.0, 0.05, 20.0)
const ZOMBIE_B_AT := Vector3(22.0, 0.05, 18.0)
const DOOR_AT := Vector3(-20.0, 0.0, -20.0)


func get_title() -> String:
	return "M6A TEST"


func _run_tests() -> void:
	SaveManager.delete_save()
	check("처음에는 세이브가 없다", not SaveManager.has_save())
	check("세이브가 없으면 불러오기가 실패한다", not SaveManager.load_game())

	# --- 상태를 바꾼다 ---
	TimeManager.advance_minutes(1565)
	check("하루가 지났다", GameState.days_survived == 1)

	teleport_player(PLAYER_AT, PLAYER_YAW)
	player.look.set_pitch(PLAYER_PITCH)
	await wait(0.3)
	player.health.set_health(63.0)
	player.stamina = 41.0
	player.needs.hunger = 55.0
	player.needs.thirst = 44.0
	player.needs.fatigue = 33.0
	player.inventory.add_item(ItemDB.get_item(&"water_bottle"), 2)
	player.equipment.weapon_stack.durability -= 7.0
	var bat_durability: float = player.equipment.weapon_stack.durability

	var fridge := main.find_child("Fridge", true, false) as LootContainer
	check("냉장고가 있다", fridge != null)
	fridge.ensure_generated()
	var canned_in_fridge: int = fridge.inventory.count_of(&"canned_food")
	check("냉장고에 통조림이 채워진다 (%d개)" % canned_in_fridge, canned_in_fridge >= 1)
	fridge.inventory.transfer_to(fridge.inventory.find_stack(&"canned_food"), player.inventory)
	var canned_taken: int = player.inventory.count_of(&"canned_food")
	check("통조림을 꺼낸다 (%d개)" % canned_taken, canned_taken >= 1)
	var fridge_items: String = JSON.stringify(fridge.inventory.to_array())
	var player_items: String = JSON.stringify(player.inventory.to_array())

	var door: Door = _get_door()
	door.set_open(true)
	door.add_plank()
	check("문을 열었다", door.is_open and door.planks.size() == 1)

	var zombie_a: Zombie = spawn_zombie(ZOMBIE_A_AT, 0.5)
	var zombie_b: Zombie = spawn_zombie(ZOMBIE_B_AT, 2.0)
	await wait(0.1)
	zombie_b.health.take_damage(20.0)
	var zombie_b_health: float = zombie_b.health.health
	var zombie_a_at: Vector3 = zombie_a.global_position
	var zombie_b_at: Vector3 = zombie_b.global_position
	var player_at: Vector3 = player.global_position
	var elapsed: int = TimeManager.elapsed_minutes

	# --- 저장 ---
	check("저장에 성공한다", SaveManager.save_game())
	check("세이브 파일이 생긴다", SaveManager.has_save())
	var saved: Dictionary = _read_save()
	var ids: Array = (saved.get("nodes", {}) as Dictionary).keys()
	ids.sort()
	check("플레이어, 냉장고, 문이 id로 저장된다 %s" % [ids],
		ids.has("Player") and ids.has(String(main.get_path_to(fridge))) and ids.has(_door_id(door)))
	check("좀비 2마리가 저장된다", (saved.get("zombies", []) as Array).size() == 2)

	# --- 껐다 켠다 ---
	await restart_main()
	fridge = main.find_child("Fridge", true, false) as LootContainer
	door = _get_door()
	check("재시작하면 초기 상태다",
		TimeManager.elapsed_minutes < 5
		and GameState.days_survived == 0
		and not fridge.is_generated
		and not door.is_open
		and player.inventory.count_of(&"canned_food") == 0
		and get_tree().get_nodes_in_group(&"zombies").is_empty())

	# 재시작한 뒤에도 같은 노드가 같은 id를 받는지 본다.
	var ids_after: Array = []
	for node: Node in get_tree().get_nodes_in_group(&"persist"):
		ids_after.append(String(main.get_path_to(node)))
	ids_after.sort()
	check("재시작해도 id가 같다", ids_after == ids)

	# --- 불러오기 ---
	check("불러오기에 성공한다", SaveManager.load_game())
	await get_tree().physics_frame

	check("시간이 그대로다 (%s)" % TimeManager.get_clock_text(),
		TimeManager.elapsed_minutes == elapsed)
	check("생존 일수가 그대로다", GameState.days_survived == 1)
	check("위치가 그대로다 %s" % player.global_position,
		player.global_position.distance_to(player_at) < 0.1)
	check("시선 방향이 그대로다",
		absf(player.rotation.y - PLAYER_YAW) < 0.001
		and absf(player.look.get_pitch() - PLAYER_PITCH) < 0.001)
	check("체력이 그대로다 (%.1f)" % player.health.health,
		absf(player.health.health - 63.0) < 0.01)
	check("스태미나가 그대로다 (%.1f)" % player.stamina, absf(player.stamina - 41.0) < 1.0)
	check("허기, 갈증, 피로가 그대로다",
		absf(player.needs.hunger - 55.0) < 0.01
		and absf(player.needs.thirst - 44.0) < 0.01
		and absf(player.needs.fatigue - 33.0) < 0.01)
	check("인벤토리가 그대로다",
		JSON.stringify(player.inventory.to_array()) == player_items
		and player.inventory.count_of(&"water_bottle") == 2
		and player.inventory.count_of(&"canned_food") == canned_taken)
	var weapon: ItemStack = player.equipment.weapon_stack
	check("장착한 무기와 내구도가 그대로다",
		weapon != null
		and weapon.data.id == &"baseball_bat"
		and absf(weapon.durability - bat_durability) < 0.01)

	check("냉장고 내용이 그대로다",
		fridge.is_generated and JSON.stringify(fridge.inventory.to_array()) == fridge_items)
	fridge.ensure_generated()
	check("냉장고가 다시 채워지지 않는다",
		JSON.stringify(fridge.inventory.to_array()) == fridge_items)

	check("문 상태가 그대로다",
		door.is_open and door.planks.size() == 1 and not door.is_broken)

	var zombies: Array[Node] = get_tree().get_nodes_in_group(&"zombies")
	check("좀비 수가 그대로다 (%d)" % zombies.size(), zombies.size() == 2)
	var found_a: Zombie = _zombie_near(zombies, zombie_a_at)
	var found_b: Zombie = _zombie_near(zombies, zombie_b_at)
	check("좀비 위치가 그대로다", found_a != null and found_b != null and found_a != found_b)
	check("좀비 체력이 그대로다",
		found_a != null and found_b != null
		and is_equal_approx(found_a.health.health, found_a.health.max_health)
		and absf(found_b.health.health - zombie_b_health) < 0.01
		and zombie_b_health < found_b.health.max_health)

	# 두 번 불러와도 좀비가 늘지 않는다.
	SaveManager.load_game()
	await get_tree().process_frame
	check("다시 불러와도 좀비가 2마리다",
		get_tree().get_nodes_in_group(&"zombies").size() == 2)

	SaveManager.delete_save()
	check("세이브를 지운다", not SaveManager.has_save())


## 맵에 문이 있으면 그것을, 없으면 테스트용 문을 맵에 붙여서 쓴다.
func _get_door() -> Door:
	for node: Node in main.find_children("*", "StaticBody3D", true, false):
		if node is Door:
			return node as Door
	var door := Door.new()
	door.name = "TestDoor"
	door.position = DOOR_AT
	map.add_child(door)
	return door


func _door_id(door: Door) -> String:
	return String(main.get_path_to(door))


func _read_save() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	if parsed is Dictionary:
		return parsed
	return {}


func _zombie_near(zombies: Array[Node], at: Vector3) -> Zombie:
	for node: Node in zombies:
		var zombie := node as Zombie
		if zombie != null and zombie.global_position.distance_to(at) < 0.3:
			return zombie
	return null
