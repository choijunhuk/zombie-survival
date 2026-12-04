extends TestBase
## M4 완료 기준: 집에 들어가 문을 닫으면 밖이 보이지 않고,
## 좀비가 닫힌 문을 두드려 부수고 들어온다.


func get_title() -> String:
	return "M4 TEST"


func _run_tests() -> void:
	var house := main.find_child("House", true, false) as Building
	check("집이 있다", house != null)
	var door: Door = house.door
	var door_position: Vector3 = door.global_position

	# 문 밖(남쪽)에서 문을 바라본다.
	teleport_player(door_position + Vector3(0.0, 0.05, 1.7))
	await wait(0.3)
	check("문을 보면 안내가 뜬다", player.interaction.get_prompt_text().contains("문 열기"))
	check("닫힌 문은 길을 막는다", door.is_blocking())

	await _walk_forward(1.5)
	check("닫힌 문에 막힌다 (z=%.2f)" % player.global_position.z,
		player.global_position.z > door_position.z + 0.3)

	player.interaction.current.interact(player)
	await wait(0.2)
	check("E로 문이 열린다", door.is_open and not door.is_blocking())

	await _walk_forward(1.5)
	check("열린 문으로 집에 들어간다 (z=%.2f)" % player.global_position.z,
		player.global_position.z < door_position.z - 1.0)

	door.interactable.interact(player)
	await wait(0.2)
	check("문을 닫는다", not door.is_open and door.is_blocking())

	# 닫힌 문 너머의 좀비는 플레이어를 보지 못한다.
	teleport_player(door_position + Vector3(0.0, 0.05, -2.5))
	var zombie: Zombie = spawn_zombie(door_position + Vector3(0.0, 0.05, 3.5), 0.0)
	await wait(1.5)
	check("닫힌 문 너머는 보이지 않는다", zombie.state_name != &"Chase")

	# 안에서 소리를 내면 좀비가 문으로 온다.
	NoiseBus.emit_noise(player.global_position, 20.0)
	check("소리를 듣고 조사하러 온다", zombie.state_name == &"Investigate")
	var loudest: Array[float] = [0.0]
	NoiseBus.noise_emitted.connect(
		func(_position: Vector3, radius: float) -> void: loudest[0] = maxf(loudest[0], radius)
	)

	var knocking: bool = await wait_until(
		func() -> bool: return zombie.state_name == &"Break", 10.0
	)
	check("닫힌 문을 두드린다", knocking)
	var broke: bool = await wait_until(func() -> bool: return door.is_broken, 25.0)
	check("문을 부순다", broke and not door.is_blocking())
	check("문이 부서질 때 큰 소리가 난다 (%dm)" % roundi(loudest[0]), loudest[0] >= 12.0)

	var entered: bool = await wait_until(
		func() -> bool:
			return zombie.global_position.z < door_position.z - 0.8 or zombie.state_name == &"Attack",
		12.0
	)
	check("부순 문으로 들어온다", entered)

	# 유리창은 길은 막고 시야는 가리지 않는다.
	var pane := house.get_node("WindowWest") as WindowPane
	check("창문은 길을 막는다", pane.is_blocking())
	check("창문은 시야를 가리지 않는다", (pane.collision_layer & 16) == 0)


func _walk_forward(seconds: float) -> void:
	Input.action_press(&"move_forward")
	await wait(seconds)
	Input.action_release(&"move_forward")
	await wait(0.3)
