extends TestBase
## M7 완료 기준: 창문을 판자로 막으면 좀비가 판자부터 부순다.
## 제작(못 박은 방망이)과 판자 붙이기의 재료 소모도 함께 확인한다.

## 창문 상태가 바뀔 때마다 [판자 수, 깨졌는가]를 적어 둔다.
var _window_log: Array[Vector2i] = []
var _window: WindowPane
var _zombie_states: Array[StringName] = []


func get_title() -> String:
	return "M7 TEST"


func _run_tests() -> void:
	await _test_crafting()
	await _test_barricade()
	await _test_zombie_breaks_planks_first()


func _test_crafting() -> void:
	var inventory: InventoryComponent = player.inventory
	var recipe: RecipeData = RecipeDB.get_recipe(&"spiked_bat")
	check("레시피가 등록돼 있다", recipe != null and RecipeDB.get_all().has(recipe))
	if recipe == null:
		return
	var spiked := ItemDB.get_item(&"spiked_bat") as WeaponData
	check("못 박은 방망이가 아이템으로 등록돼 있다", spiked != null and recipe.result == spiked)
	check("처음에 야구방망이를 장착하고 있다",
		player.equipment.weapon_stack != null
		and player.equipment.weapon_stack.data.id == &"baseball_bat")

	# 재료와 도구가 없으면 만들 수 없다.
	check("못과 망치가 없으면 만들 수 없다",
		not recipe.can_craft(inventory) and not inventory_ui.call(&"craft", recipe))
	inventory.add_item(ItemDB.get_item(&"nails"), 4)
	check("망치가 없으면 만들 수 없다", not inventory_ui.call(&"craft", recipe))
	check("실패하면 재료가 그대로다",
		inventory.count_of(&"baseball_bat") == 1 and inventory.count_of(&"nails") == 4)
	inventory.remove_items(&"nails", 1)
	inventory.add_item(ItemDB.get_item(&"hammer"), 1)
	check("못이 모자라면 만들 수 없다", not inventory_ui.call(&"craft", recipe))
	inventory.add_item(ItemDB.get_item(&"nails"), 1)

	var crafted: bool = inventory_ui.call(&"craft", recipe)
	check("방망이 1, 못 4, 망치로 만든다", crafted)
	check("방망이와 못 4개가 소모된다",
		inventory.count_of(&"baseball_bat") == 0 and inventory.count_of(&"nails") == 0)
	check("망치는 남는다", inventory.count_of(&"hammer") == 1)
	check("못 박은 방망이가 1개 생긴다", inventory.count_of(&"spiked_bat") == 1)

	# 장착 중이던 방망이가 재료로 사라지면 무기 슬롯이 어떻게 되는지 적어 둔다.
	var equipped: ItemStack = player.equipment.weapon_stack
	print("[INFO] 제작 뒤 무기 슬롯: %s" % (equipped.data.display_name if equipped != null else "비어 있음"))
	check("무기 슬롯이 사라진 방망이를 가리키지 않는다",
		equipped == null or inventory.stacks.has(equipped))

	var stack: ItemStack = inventory.find_stack(&"spiked_bat")
	inventory_ui.call(&"use_item", stack)
	check("못 박은 방망이를 장착할 수 있다", player.equipment.weapon_stack == stack)
	check("방망이보다 세다 (피해 %d)" % roundi(spiked.damage),
		spiked.damage > (ItemDB.get_item(&"baseball_bat") as WeaponData).damage)
	await wait(0.1)


func _test_barricade() -> void:
	var inventory: InventoryComponent = player.inventory
	var north := main.find_child("WindowNorth", true, false) as WindowPane
	check("북쪽 창문이 있다", north != null)
	if north == null:
		return

	# 망치만 있고 판자와 못이 없다.
	check("재료가 없으면 붙일 수 없다", not north.try_barricade(player))
	check("실패하면 아무것도 바뀌지 않는다",
		north.planks.is_empty() and inventory.count_of(&"hammer") == 1)

	var planks_added: int = inventory.add_item(ItemDB.get_item(&"plank"), 5)
	var nails_added: int = inventory.add_item(ItemDB.get_item(&"nails"), 10)
	check("판자 5, 못 10을 챙긴다", planks_added == 5 and nails_added == 10)

	# 망치가 없으면 재료가 있어도 안 된다.
	inventory.remove_items(&"hammer", 1)
	check("망치가 없으면 붙일 수 없다",
		not north.try_barricade(player) and inventory.count_of(&"plank") == 5)
	inventory.add_item(ItemDB.get_item(&"hammer"), 1)

	var each_ok: bool = true
	for i: int in range(4):
		var done: bool = north.try_barricade(player)
		each_ok = (
			each_ok and done
			and north.planks.size() == i + 1
			and inventory.count_of(&"plank") == 4 - i
			and inventory.count_of(&"nails") == 10 - 2 * (i + 1)
		)
	check("한 번에 판자 1, 못 2를 쓴다 (4장)", each_ok)
	check("망치는 소모되지 않는다", inventory.count_of(&"hammer") == 1)
	check("5번째 판자는 거절된다", not north.try_barricade(player))
	check("거절되면 재료가 그대로다 (판자 %d, 못 %d)" % [
		inventory.count_of(&"plank"), inventory.count_of(&"nails")
	], north.planks.size() == 4 and inventory.count_of(&"plank") == 1 and inventory.count_of(&"nails") == 2)
	check("판자가 붙어도 유리는 멀쩡하다", not north.is_broken and north.is_blocking())
	await wait(0.1)


func _test_zombie_breaks_planks_first() -> void:
	_window = main.find_child("WindowWest", true, false) as WindowPane
	var door := main.find_child("Door", true, false) as Door
	check("서쪽 창문과 문이 있다", _window != null and door != null)
	if _window == null or door == null:
		return
	check("문은 닫혀 있다", not door.is_open and door.is_blocking())

	# 플레이어는 집 안에서 창문 옆 벽 뒤에 숨는다. 좀비는 서쪽 벽 바깥에서 창문을 바라본다.
	# 좀비의 앞(-Z)이 +x를 향하려면 yaw는 -90도다.
	var window_at: Vector3 = _window.global_position
	teleport_player(Vector3(window_at.x + 1.0, 0.05, window_at.z - 3.0), PI)
	_window.add_plank()
	var zombie: Zombie = spawn_zombie(Vector3(window_at.x - 2.5, 0.05, window_at.z), -PI * 0.5)
	zombie.state_changed.connect(_on_zombie_state_changed)
	await wait(0.5)
	check("숨은 플레이어는 좀비에게 보이지 않는다", not zombie.can_see_player(true))

	# 남은 판자 1장은 F와 같은 경로로 붙인다. 망치질 소리가 좀비를 창문으로 부른다.
	_window.interactable.interact_secondary(player)
	check("서쪽 창문에 판자 2장을 붙인다", _window.planks.size() == 2)
	check("망치질 소리를 듣고 조사하러 온다", zombie.state_name == &"Investigate")
	_window.state_changed.connect(_on_window_state_changed)
	# 창문 바로 안쪽에서 소리를 한 번 더 낸다. 창문을 지나야 닿는 자리다.
	NoiseBus.emit_noise(window_at + Vector3(0.4, 0.0, 0.0), 12.0)

	var breaking: bool = await wait_until(func() -> bool: return zombie.state_name == &"Break", 20.0)
	check("창문에 막혀 부수기 시작한다", breaking and zombie.obstacle == _window)
	_zombie_states.clear()
	var started: float = _now()

	var one_left: bool = await wait_until(func() -> bool: return _window.planks.size() <= 1, 30.0)
	var first_plank_time: float = _now() - started
	check("판자가 2 → 1로 준다 (%.1f초)" % first_plank_time, one_left and _window.planks.size() == 1)
	check("판자가 남아 있는 동안 유리는 멀쩡하다 (1장)",
		not _window.is_broken and is_equal_approx(_window.health.health, _window.max_health))

	var none_left: bool = await wait_until(func() -> bool: return _window.planks.is_empty(), 30.0)
	check("판자가 1 → 0으로 준다", none_left)
	check("판자가 다 떨어진 순간에도 유리는 멀쩡하다",
		not _window.is_broken and is_equal_approx(_window.health.health, _window.max_health))
	check("그때까지 좀비는 바깥에 있다 (x %.1f)" % zombie.global_position.x,
		zombie.global_position.x < window_at.x)
	check("유리가 남아 있어 아직 길이 막혀 있다", _window.is_blocking())

	var pane_broken: bool = await wait_until(func() -> bool: return _window.is_broken, 20.0)
	check("판자가 없어진 뒤에야 유리가 깨진다", pane_broken and not _window.is_blocking())

	# 기록으로 순서를 다시 확인한다: 판자가 남은 채로 깨진 적이 없어야 한다.
	var order_ok: bool = _window_log.size() >= 3
	var last_planks: int = 2
	for entry: Vector2i in _window_log:
		if entry.y == 1 and entry.x > 0:
			order_ok = false
		if entry.x > last_planks:
			order_ok = false
		last_planks = entry.x
	check("기록된 순서가 1 → 0 → 깨짐이다 %s" % str(_window_log), order_ok)

	# 판자 한 장은 50, 한 대는 15라서 4대(0.5 + 1.5 × 3 = 5초)가 걸려야 한다.
	print("[INFO] 부수는 동안 좀비 상태 변화: %s" % str(_zombie_states))
	check("판자 한 장을 부수는 데 4대가 걸린다 (5초, 실제 %.1f초)" % first_plank_time,
		first_plank_time > 4.5 and first_plank_time < 6.5)

	# 창문이 깨진 뒤 플레이어가 창문 맞은편으로 나오면 그 구멍으로 들어와야 한다.
	teleport_player(Vector3(window_at.x + 4.0, 0.05, window_at.z), PI * 0.5)
	NoiseBus.emit_noise(player.global_position, 12.0)
	var came_in: bool = await wait_until(
		func() -> bool: return zombie.global_position.x > window_at.x + 0.7, 20.0
	)
	check("깨진 창문으로 좀비가 들어온다 (x %.1f, z %.1f)" % [zombie.global_position.x, zombie.global_position.z],
		came_in and absf(zombie.global_position.z - window_at.z) < 1.5)
	check("문은 그대로 닫혀 있고 부서지지 않았다", not door.is_broken and not door.is_open)
	zombie.queue_free()


## 게임 시간(초). 헤드리스에서는 실제 시간보다 빨리 가므로 물리 프레임으로 센다.
func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


func _on_zombie_state_changed(new_state: StringName) -> void:
	_zombie_states.append(new_state)


func _on_window_state_changed() -> void:
	var entry := Vector2i(_window.planks.size(), 1 if _window.is_broken else 0)
	if _window_log.is_empty() or _window_log[_window_log.size() - 1] != entry:
		_window_log.append(entry)
