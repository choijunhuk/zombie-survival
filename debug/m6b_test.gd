extends TestBase
## M6b 완료 기준: 넓어진 맵에서 좀비 150마리로 60fps가 나온다.
## 헤드리스에서는 화면을 그리지 않으므로 프레임당 게임 로직 시간을 잰다.
## 창을 띄워 돌리면 실제 FPS도 확인한다.

const FRAME_BUDGET_MS: float = 1000.0 / 60.0
const SAMPLE_FRAMES: int = 300


func get_title() -> String:
	return "M6B TEST"


func _init() -> void:
	use_town_map = true
	initial_zombies = 150


func _run_tests() -> void:
	check("맵이 128m로 넓어졌다", int(map.get("half_size")) == 64)
	var houses: int = main.find_children("House*", "Node3D", true, false).size()
	check("집이 여러 채 있다 (%d채)" % houses, houses >= 6)
	var zombies: int = get_tree().get_node_count_in_group(&"zombies")
	check("좀비 150마리가 놓인다 (%d)" % zombies, zombies == 150)

	# 넓은 맵에서도 길찾기가 된다. 플레이어 근처 좀비를 불러 본다.
	var caller: Zombie = spawn_zombie(Vector3(0.0, 0.05, 12.0), PI)
	await wait(0.3)
	NoiseBus.emit_noise(Vector3.ZERO, 14.0)
	var came: bool = await wait_until(
		func() -> bool: return flat_distance(caller.global_position, Vector3.ZERO) < 3.0, 20.0
	)
	check("넓은 맵에서도 소리를 듣고 찾아온다", came)

	# 좀비가 모두 움직이도록 큰 소리를 한 번 낸 뒤 잰다.
	NoiseBus.emit_noise(Vector3.ZERO, 200.0)
	await wait(1.0)
	var total_ms: float = 0.0
	var worst_ms: float = 0.0
	for i: int in range(SAMPLE_FRAMES):
		await get_tree().process_frame
		var frame_ms: float = (
			Performance.get_monitor(Performance.TIME_PROCESS)
			+ Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		) * 1000.0
		total_ms += frame_ms
		worst_ms = maxf(worst_ms, frame_ms)
	var average_ms: float = total_ms / SAMPLE_FRAMES
	check("좀비 151마리가 움직일 때 프레임당 로직 %.2fms (한도 %.1fms, 최악 %.2fms)" % [
		average_ms, FRAME_BUDGET_MS, worst_ms
	], average_ms < FRAME_BUDGET_MS)

	if DisplayServer.get_name() != "headless":
		var fps: float = Engine.get_frames_per_second()
		check("창을 띄운 실제 FPS %d" % roundi(fps), fps >= 55.0)
