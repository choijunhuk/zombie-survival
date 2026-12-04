extends TestBase
## M8 완료 기준: 권총으로 좀비를 쏠 수 있고(탄약 소모, 소음 40m), 메인 메뉴에서 게임을 시작한다.

const MENU_SCENE: PackedScene = preload("res://ui/main_menu.tscn")

var _max_noise: float = 0.0


func get_title() -> String:
	return "M8 TEST"


func _run_tests() -> void:
	var pistol := ItemDB.get_item(&"pistol") as GunData
	var ammo: ItemData = ItemDB.get_item(&"pistol_ammo")
	check("권총이 등록돼 있다", pistol != null and pistol.is_ranged and pistol.ammo_id == &"pistol_ammo")
	check("권총 탄약이 등록돼 있다", ammo != null and ammo.type == ItemData.Type.MATERIAL)
	if pistol == null or ammo == null:
		return

	NoiseBus.noise_emitted.connect(_on_noise_emitted)

	# 권총을 장착하고 탄약 5발을 넣는다.
	player.needs.set_all(100.0)
	check("권총을 줍는다", player.inventory.add_item(pistol, 1) == 1)
	check("탄약을 줍는다", player.inventory.add_item(ammo, 5) == 5)
	player.equipment.use_item(player.inventory.find_stack(&"pistol"))
	check("권총을 장착한다", player.combat.get_active_weapon() == pistol)

	# 8m 앞의 좀비를 쏜다.
	teleport_player(Vector3(0.0, 0.05, 0.0))
	var target: Zombie = spawn_zombie(Vector3(0.0, 0.05, -8.0), PI)
	await wait(0.3)
	var health_before: float = target.health.health
	_max_noise = 0.0
	var fired: bool = player.combat.try_attack()
	check("총이 발사된다", fired)
	check("탄약을 정확히 한 발 쓴다 (%d발 남음)" % player.inventory.count_of(&"pistol_ammo"),
		player.inventory.count_of(&"pistol_ammo") == 4)
	check("8m 앞 좀비가 피해를 입는다 (%.0f -> %.0f)" % [health_before, target.health.health],
		is_equal_approx(health_before - target.health.health, pistol.damage))
	check("총소리는 반경 40m다 (%.0f)" % _max_noise, is_equal_approx(_max_noise, 40.0))
	check("쿨다운 중에는 쏠 수 없다", not player.combat.try_attack()
		and player.inventory.count_of(&"pistol_ammo") == 4)

	await wait(0.5)
	player.combat.try_attack()
	await wait(0.2)
	check("두 발이면 좀비가 죽는다", not is_instance_valid(target) or target.health.is_dead())
	check("두 발을 썼다", player.inventory.count_of(&"pistol_ammo") == 3)

	# 벽(x -10~-4, z -6~-5) 너머의 좀비는 맞지 않는다.
	teleport_player(Vector3(-7.0, 0.05, -2.0))
	var hidden: Zombie = spawn_zombie(Vector3(-7.0, 0.05, -9.0), PI)
	await wait(0.5)
	var shot_at_wall: bool = player.combat.try_attack()
	check("벽을 향해서도 발사는 된다", shot_at_wall and player.inventory.count_of(&"pistol_ammo") == 2)
	check("벽 뒤의 좀비는 맞지 않는다",
		is_instance_valid(hidden) and is_equal_approx(hidden.health.health, hidden.health.max_health))
	if is_instance_valid(hidden):
		hidden.queue_free()

	# 탄약이 없으면 아무 일도 일어나지 않는다.
	player.inventory.remove_items(&"pistol_ammo", player.inventory.count_of(&"pistol_ammo"))
	teleport_player(Vector3(0.0, 0.05, 0.0))
	var spared: Zombie = spawn_zombie(Vector3(0.0, 0.05, -8.0), PI)
	await wait(0.6)
	_max_noise = 0.0
	var dry_fired: bool = player.combat.try_attack()
	check("탄약이 없으면 발사되지 않는다", not dry_fired)
	check("탄약이 없으면 소음이 없다", is_zero_approx(_max_noise))
	check("탄약이 없으면 좀비가 다치지 않는다",
		is_instance_valid(spared) and is_equal_approx(spared.health.health, spared.health.max_health))
	if is_instance_valid(spared):
		spared.queue_free()
	NoiseBus.noise_emitted.disconnect(_on_noise_emitted)

	# 메인 메뉴. 씬 전환은 테스트 씬을 갈아치우므로 하지 않는다.
	check("시작 씬이 메인 메뉴다",
		ProjectSettings.get_setting("application/run/main_scene") == "res://ui/main_menu.tscn")
	var menu := MENU_SCENE.instantiate() as MainMenu
	check("메뉴 씬이 만들어진다", menu != null)
	if menu == null:
		return
	add_child(menu)
	await wait(0.1)
	check("메뉴에서는 마우스가 보인다", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var title := menu.find_child("Title", true, false) as Label
	check("제목이 있다", title != null and title.text == "좀비 서바이벌")
	check("새 게임 버튼이 있다", menu.new_game_button != null and menu.new_game_button.text == "새 게임"
		and not menu.new_game_button.disabled)
	check("이어하기 버튼이 있다", menu.continue_button != null and menu.continue_button.text == "이어하기")
	check("종료 버튼이 있다", menu.quit_button != null and menu.quit_button.text == "종료")
	check("메뉴에 한글 폰트 테마가 걸려 있다", menu.theme == UiTheme.get_theme())

	var save_manager: Node = get_node_or_null("/root/SaveManager")
	var has_save: bool = save_manager != null and bool(save_manager.call(&"has_save"))
	check("이어하기 가능 여부가 세이브 유무와 같다 (세이브 %s)" % ("있음" if has_save else "없음"),
		menu.is_continue_available() == has_save)
	check("세이브가 없으면 이어하기가 꺼져 있다", menu.continue_button.disabled == (not has_save))
	check("시작 메서드가 있다", menu.has_method(&"start_new_game") and menu.has_method(&"continue_game"))
	menu.queue_free()


func _on_noise_emitted(_position: Vector3, radius: float) -> void:
	_max_noise = maxf(_max_noise, radius)
