extends UnitSuite
## 문과 바리케이드, 낮밤. 노드를 트리에 단독으로 붙여서 확인한다.

var _host: Node


func get_title() -> String:
	return "WORLD"


func run(host: Node) -> void:
	_host = host
	reset_time()
	var created: Array[Node] = []
	_test_barrier(created)
	_test_barrier_save(created)
	_test_door(created)
	_test_day_night(created)
	# 지연 호출(set_deferred, queue_free)이 끝난 뒤에 해제한다.
	await _host.get_tree().process_frame
	for node: Node in created:
		node.queue_free()
	await _host.get_tree().process_frame
	reset_time()


func _spawn_barrier(created: Array[Node]) -> Barrier:
	var barrier := Barrier.new()
	_host.add_child(barrier)
	created.append(barrier)
	return barrier


func _spawn_door(created: Array[Node]) -> Door:
	var door := Door.new()
	_host.add_child(door)
	created.append(door)
	return door


func _test_barrier(created: Array[Node]) -> void:
	group("Barrier 판자와 파손")
	var barrier: Barrier = _spawn_barrier(created)
	check("처음에는 길을 막고 체력이 가득하다", barrier.is_blocking() and not barrier.is_broken and near(barrier.health.health, 100.0))
	check("breakable, persist 그룹에 들어간다", barrier.is_in_group(&"breakable") and barrier.is_in_group(&"persist"))
	check("판자는 최대 4장, 장당 체력 50, 못 2개 (설계 문서)", barrier.max_planks == 4 and near(barrier.plank_health, 50.0) and barrier.nails_per_plank == 2)

	var states: Array[int] = [0]
	var breaks: Array[int] = [0]
	var noises: Array[float] = []
	barrier.state_changed.connect(func() -> void: states[0] += 1)
	barrier.broken.connect(func() -> void: breaks[0] += 1)
	var on_noise: Callable = func(_position: Vector3, radius: float) -> void: noises.append(radius)
	NoiseBus.noise_emitted.connect(on_noise)

	var added: int = 0
	for i: int in range(4):
		if barrier.add_plank():
			added += 1
	check("판자를 4장까지 붙인다", added == 4 and barrier.planks.size() == 4)
	check("5장째는 붙지 않는다", not barrier.add_plank() and barrier.planks.size() == 4)
	check("붙일 때마다 state_changed", states[0] == 4)
	check("안내에 판자 수가 보인다", barrier.interactable.secondary_prompt.contains("4/4"))

	barrier.take_zombie_hit(20.0, Vector3.ZERO)
	check("좀비는 바깥 판자부터 친다", near(barrier.planks[3], 30.0) and near(barrier.planks[2], 50.0))
	check("판자가 있으면 본체 체력은 그대로", near(barrier.health.health, 100.0))
	check("두드리면 소음이 난다", noises.size() == 1 and near(noises[0], barrier.hit_noise_radius))
	barrier.take_zombie_hit(30.0, Vector3.ZERO)
	check("판자 체력이 0이 되면 떨어진다", barrier.planks.size() == 3)
	barrier.take_zombie_hit(500.0, Vector3.ZERO)
	check("한 번에 판자 한 장만 부서진다 (남는 피해는 버려진다)", barrier.planks.size() == 2 and near(barrier.health.health, 100.0))
	barrier.take_zombie_hit(50.0, Vector3.ZERO)
	barrier.take_zombie_hit(50.0, Vector3.ZERO)
	check("판자가 다 떨어져도 본체가 막는다", barrier.planks.is_empty() and barrier.is_blocking() and near(barrier.health.health, 100.0))

	barrier.take_zombie_hit(60.0, Vector3.ZERO)
	check("판자가 없으면 본체 체력이 깎인다", near(barrier.health.health, 40.0) and not barrier.is_broken)
	barrier.take_zombie_hit(60.0, Vector3.ZERO)
	check("체력이 0이 되면 부서진다", barrier.is_broken and breaks[0] == 1)
	check("부서지면 길을 막지 않는다", not barrier.is_blocking())
	check("부서질 때 큰 소음이 난다", noises.has(barrier.break_noise_radius))
	barrier.take_zombie_hit(60.0, Vector3.ZERO)
	check("부서진 뒤에는 broken이 다시 나가지 않는다", breaks[0] == 1 and barrier.is_broken)

	check("부서진 곳에도 판자를 붙일 수 있다", barrier.add_plank() and barrier.is_blocking())
	barrier.take_zombie_hit(50.0, Vector3.ZERO)
	check("그 판자가 떨어지면 다시 뚫린다", barrier.planks.is_empty() and not barrier.is_blocking())
	NoiseBus.noise_emitted.disconnect(on_noise)


func _test_barrier_save(created: Array[Node]) -> void:
	group("Barrier 저장")
	var barrier: Barrier = _spawn_barrier(created)
	barrier.add_plank()
	barrier.add_plank()
	barrier.take_zombie_hit(30.0, Vector3.ZERO)
	barrier.health.set_health(70.0)
	var data: Dictionary = through_json(barrier.save())
	var copy: Barrier = _spawn_barrier(created)
	copy.load_data(data)
	check("판자 상태가 저장되고 되돌아온다", copy.planks.size() == 2 and near(copy.planks[0], 50.0) and near(copy.planks[1], 20.0))
	check("본체 체력이 되돌아온다", near(copy.health.health, 70.0) and not copy.is_broken and copy.is_blocking())
	barrier.planks[0] = 1.0
	check("save는 판자 배열의 사본을 준다", near((barrier.save()["planks"] as Array).size(), 2.0) and near(copy.planks[0], 50.0))

	var wrecked: Barrier = _spawn_barrier(created)
	wrecked.take_zombie_hit(999.0, Vector3.ZERO)
	var wrecked_data: Dictionary = through_json(wrecked.save())
	var wrecked_copy: Barrier = _spawn_barrier(created)
	wrecked_copy.load_data(wrecked_data)
	check("부서진 상태가 되돌아온다", wrecked_copy.is_broken and not wrecked_copy.is_blocking() and wrecked_copy.planks.is_empty())
	wrecked_copy.take_zombie_hit(10.0, Vector3.ZERO)
	check("불러온 부서진 바리케이드는 다시 부서지지 않는다", wrecked_copy.is_broken and near(wrecked_copy.health.health, 0.0))
	wrecked_copy.load_data({})
	check("빈 데이터는 새것으로 되돌린다", not wrecked_copy.is_broken and wrecked_copy.is_blocking() and near(wrecked_copy.health.health, 100.0))


func _test_door(created: Array[Node]) -> void:
	group("Door")
	var door: Door = _spawn_door(created)
	check("닫힌 문은 길을 막는다", not door.is_open and door.is_blocking())
	check("닫힌 문 안내", door.interactable.prompt == "E: 문 열기")
	var states: Array[int] = [0]
	door.state_changed.connect(func() -> void: states[0] += 1)
	door.set_open(true)
	check("열면 길을 막지 않는다", door.is_open and not door.is_blocking())
	check("열린 문 안내", door.interactable.prompt == "E: 문 닫기")
	door.set_open(true)
	check("같은 상태로 바꾸면 아무 일도 없다", states[0] == 1)
	door.set_open(false)
	check("닫으면 다시 막는다", not door.is_open and door.is_blocking() and states[0] == 2)

	door.set_open(true)
	door.add_plank()
	check("열린 문도 판자를 붙이면 막힌다", door.is_blocking())
	check("판자로 막힌 문 안내", door.interactable.prompt == "판자로 막힌 문")
	var data: Dictionary = through_json(door.save())
	var copy: Door = _spawn_door(created)
	copy.load_data(data)
	check("문 상태(열림, 판자)가 되돌아온다", copy.is_open and copy.planks.size() == 1 and copy.is_blocking())
	copy.take_zombie_hit(50.0, Vector3.ZERO)
	check("불러온 열린 문은 판자가 떨어지면 뚫린다", copy.planks.is_empty() and not copy.is_blocking())
	copy.load_data({})
	check("빈 데이터로 불러오면 닫힌 문", not copy.is_open and copy.is_blocking())

	var broken_door: Door = _spawn_door(created)
	broken_door.take_zombie_hit(999.0, Vector3.ZERO)
	check("문도 부서지면 뚫린다", broken_door.is_broken and not broken_door.is_blocking())
	check("부서진 문 안내", broken_door.interactable.prompt == "부서진 문")
	broken_door.set_open(true)
	check("부서진 문은 열고 닫을 수 없다", not broken_door.is_open)


func _test_day_night(created: Array[Node]) -> void:
	group("DayNightCycle")
	var cycle := DayNightCycle.new()
	_host.add_child(cycle)
	created.append(cycle)
	check("한밤(03:00)은 0", near(cycle.get_daylight(180), 0.0))
	check("자정(00:00)은 0", near(cycle.get_daylight(0), 0.0))
	check("해 뜨는 시각(06:00)은 0", near(cycle.get_daylight(360), 0.0))
	check("해 지는 시각(20:00)은 0", near(cycle.get_daylight(1200), 0.0))
	check("한낮(13:00)은 1", near(cycle.get_daylight(780), 1.0))
	var morning: float = cycle.get_daylight(420)
	check("07:00은 0과 1 사이 (%.2f)" % morning, morning > 0.0 and morning < 1.0)
	check("아침과 저녁은 대칭 (09:00 = 17:00)", near(cycle.get_daylight(540), cycle.get_daylight(1020)))
	var in_range: bool = true
	var rising: bool = true
	var previous: float = 0.0
	for minute: int in range(0, 1440, 10):
		var value: float = cycle.get_daylight(minute)
		in_range = in_range and value >= 0.0 and value <= 1.0
		if minute > 360 and minute <= 780:
			rising = rising and value >= previous
		previous = value
	check("하루 내내 0~1 범위", in_range)
	check("해 뜬 뒤 한낮까지는 줄어들지 않는다", rising)

	# 시작 시각 08:00은 낮이다. 시간을 밤으로 넘기면 태양이 어두워진다.
	var day_energy: float = cycle.get_sun_energy()
	TimeManager.advance_minutes(15 * 60)
	var night_energy: float = cycle.get_sun_energy()
	check("밤(23:00)에는 태양이 최소 밝기 (낮 %.2f, 밤 %.2f)" % [day_energy, night_energy], near(night_energy, cycle.night_energy) and day_energy > night_energy)
