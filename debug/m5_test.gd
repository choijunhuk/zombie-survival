extends TestBase
## M5 완료 기준: 달리면 주변 좀비가 소리를 듣고 찾아오고, 감염되면 12시간 뒤 죽으며,
## 게임 내 하루를 버티면 "1일차 생존"이 표시된다.


func get_title() -> String:
	return "M5 TEST"


func _run_tests() -> void:
	await _test_noise()
	await restart_main()
	await _test_time()
	await restart_main()
	await _test_day_survived()
	await restart_main()
	await _test_sleep()
	await restart_main()
	await _test_infection()


func _test_noise() -> void:
	# 등지고 서 있는 좀비. 7m 뒤에 플레이어가 있다.
	var listener: Zombie = spawn_zombie(Vector3(0.0, 0.05, 7.0), PI)
	_keep_idle(listener)
	await wait(0.3)

	await _move([&"sneak"], 1.0)
	check("살금 이동은 들리지 않는다", listener.state_name == &"Idle")
	teleport_player(Vector3(0.0, 0.05, 0.0))
	await _move([], 1.0)
	check("걷는 소리(3m)는 7m 밖에서 들리지 않는다", listener.state_name == &"Idle")
	teleport_player(Vector3(0.0, 0.05, 0.0))
	var heard: Array[bool] = [false]
	listener.state_changed.connect(
		func(new_state: StringName) -> void:
			if new_state == &"Investigate":
				heard[0] = true
	)
	await _move([&"sprint"], 0.6)
	# 소리 쪽으로 돌아본 뒤에는 플레이어를 보고 추적으로 넘어갈 수 있다.
	check("달리는 소리(8m)를 듣는다", heard[0])

	var came: bool = await wait_until(
		func() -> bool: return flat_distance(listener.global_position, Vector3.ZERO) < 2.5, 15.0
	)
	check("소리가 난 곳으로 찾아온다", came)


func _test_time() -> void:
	check("08:00에 시작한다", TimeManager.get_clock_text() == "08:00")
	var before: int = TimeManager.elapsed_minutes
	await wait(3.0)
	var passed: int = TimeManager.elapsed_minutes - before
	check("현실 1초에 게임 1분이 흐른다 (3초에 %d분)" % passed, passed >= 2 and passed <= 4)

	var day_night := main.find_child("DayNight", true, false) as DayNightCycle
	TimeManager.advance_minutes(240 - TimeManager.elapsed_minutes)
	var noon: float = day_night.get_sun_energy()
	check("정오다", TimeManager.get_clock_text() == "12:00")
	TimeManager.advance_minutes(720)
	var midnight: float = day_night.get_sun_energy()
	check("낮이 밤보다 밝다 (%.2f, %.2f)" % [noon, midnight], noon > 0.9 and midnight < 0.1)


func _test_day_survived() -> void:
	TimeManager.advance_minutes(1439)
	check("하루가 지나기 전에는 표시가 없다", GameState.days_survived == 0)
	TimeManager.advance_minutes(1)
	var message: String = hud.call(&"get_message_text")
	check("하루를 버티면 1일차 생존이 뜬다", GameState.days_survived == 1 and message == "1일차 생존")
	check("살아 있다 (체력 %d)" % roundi(player.health.health), not GameState.is_game_over)


func _test_sleep() -> void:
	var bed := main.find_child("Bed", true, false) as Bed
	check("침대가 있다", bed != null)
	player.needs.fatigue = 50.0

	var lurker: Zombie = spawn_zombie(player.global_position + Vector3(0.0, 0.0, 10.0), PI)
	_keep_idle(lurker)
	await wait(0.2)
	check("근처에 좀비가 있으면 잘 수 없다", not player.sleep.try_sleep())
	lurker.queue_free()
	await wait(0.2)

	(bed.get_node("Interactable") as Interactable).interact(player)
	check("침대에서 잔다", player.sleep.is_sleeping and is_equal_approx(TimeManager.clock_scale, 60.0))
	check("자는 동안에는 움직일 수 없다", not player.controls_enabled)
	var before: int = TimeManager.elapsed_minutes
	await wait(1.0)
	var passed: int = TimeManager.elapsed_minutes - before
	check("자는 동안 1초에 1시간이 흐른다 (%d분)" % passed, passed >= 50 and passed <= 70)
	check("자면 피로가 회복된다 (%d)" % roundi(player.needs.fatigue), player.needs.fatigue > 55.0)

	var intruder: Zombie = spawn_zombie(player.global_position + Vector3(0.0, 0.0, 8.0), PI)
	_keep_idle(intruder)
	await wait(0.2)
	check("좀비가 다가오면 깬다",
		not player.sleep.is_sleeping
		and is_equal_approx(TimeManager.clock_scale, 1.0)
		and player.controls_enabled)


func _test_infection() -> void:
	player.infection.infection_chance = 1.0
	player.take_zombie_hit(5.0, Vector3(0.0, 0.0, -1.0))
	check("좀비에게 맞으면 감염된다", player.infection.is_infected)
	check("잠복기는 12시간이다", player.infection.minutes_left == 720)
	TimeManager.advance_minutes(719)
	check("잠복기 동안은 살아 있다", not GameState.is_game_over)
	TimeManager.advance_minutes(1)
	await wait(0.1)
	check("12시간 뒤 감염으로 죽는다",
		GameState.is_game_over and GameState.game_over_reason.contains("감염"))


## 배회하다가 우연히 플레이어를 보지 않도록 제자리에 세워 둔다.
func _keep_idle(zombie: Zombie) -> void:
	var idle: Node = zombie.get_node("States/Idle")
	idle.set("min_time", 1000.0)
	idle.set("max_time", 1000.0)
	zombie.change_state(&"Idle")


func _move(extra_actions: Array[StringName], seconds: float) -> void:
	for action: StringName in extra_actions:
		Input.action_press(action)
	Input.action_press(&"move_forward")
	await wait(seconds)
	Input.action_release(&"move_forward")
	for action: StringName in extra_actions:
		Input.action_release(action)
	await wait(0.3)
