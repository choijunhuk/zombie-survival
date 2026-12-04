extends TestBase
## M2 완료 기준: 좀비가 플레이어를 보면 쫓아와 공격하고, 방망이로 잡을 수 있으며,
## 플레이어가 죽으면 게임 오버가 뜬다.


func get_title() -> String:
	return "M2 TEST"


func _run_tests() -> void:
	# 기본 맵에 좀비 10마리가 놓이는지는 따로 띄워서 확인한다.
	initial_zombies = 10
	await restart_main()
	check("좀비 10마리가 놓인다", get_tree().get_node_count_in_group(&"zombies") == 10)
	initial_zombies = 0
	await restart_main()

	# 청각과 길찾기. 벽(x -10~-4, z -6~-5) 너머에서 소리를 낸다.
	teleport_player(Vector3(20.0, 0.05, 20.0))
	var listener: Zombie = spawn_zombie(Vector3(-7.5, 0.05, -8.5))
	await wait(0.5)
	var noise_position := Vector3(-7.5, 0.0, -3.5)
	NoiseBus.emit_noise(noise_position, 10.0)
	check("소리를 들으면 조사하러 간다", listener.state_name == &"Investigate")
	var arrived: bool = await wait_until(
		func() -> bool: return flat_distance(listener.global_position, noise_position) < 1.2, 20.0
	)
	check("벽을 돌아 소리 위치에 도착한다 (%.1f, %.1f %s)" % [
		listener.global_position.x, listener.global_position.z, listener.state_name
	], arrived)
	if not arrived:
		print("DEBUG path=", listener.nav.get_current_navigation_path(),
			" index=", listener.nav.get_current_navigation_path_index(),
			" next=", listener.nav.get_next_path_position(),
			" pos=", listener.global_position, " vel=", listener.velocity)
	listener.queue_free()

	# 시야. 등 뒤는 못 본다.
	teleport_player(Vector3(0.0, 0.05, 0.0))
	await wait(0.2)
	var unaware: Zombie = spawn_zombie(Vector3(0.0, 0.05, 8.0), PI)
	await wait(1.5)
	check("등 뒤의 플레이어는 못 본다", unaware.state_name != &"Chase")
	unaware.queue_free()

	var chaser: Zombie = spawn_zombie(Vector3(0.0, 0.05, -8.0), PI)
	await wait(1.5)
	check("플레이어를 보면 쫓는다", chaser.state_name == &"Chase")
	check("쫓기 시작하면 소리를 낸다", (chaser.get_node("Voice") as AudioStreamPlayer3D).playing)

	var hurt: bool = await wait_until(
		func() -> bool: return player.health.health < player.health.max_health, 15.0
	)
	check("다가와서 공격한다 (체력 %d)" % roundi(player.health.health), hurt)

	check("방망이를 들고 시작한다", player.equipment.weapon_stack != null)
	var killed: bool = false
	for i: int in range(12):
		player.combat.try_attack()
		await wait(0.8)
		if not is_instance_valid(chaser):
			killed = true
			break
	check("방망이로 잡는다", killed)
	check("플레이어는 아직 살아 있다", not GameState.is_game_over)

	player.health.take_damage(1000.0)
	await wait(0.2)
	check("죽으면 게임 오버가 뜬다", GameState.is_game_over and hud.call(&"is_game_over_visible"))
