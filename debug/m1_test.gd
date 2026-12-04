extends TestBase
## M1 완료 기준: 걷기/달리기/살금으로 이동하고 벽에 막히며 마우스로 둘러볼 수 있다.

const SPEED_TOLERANCE: float = 0.05


func get_title() -> String:
	return "M1 TEST"


func _run_tests() -> void:
	var head := player.get_node("Head") as Node3D
	check("바닥 위에 선다", player.is_on_floor() and absf(player.global_position.y) < 0.1)

	var walk: float = await _measure_speed([])
	check("걷기 %.2f m/s" % walk, absf(walk - player.walk_speed) < SPEED_TOLERANCE)

	var stamina_before: float = player.stamina
	var sprint: float = await _measure_speed([&"sprint"])
	check("달리기 %.2f m/s" % sprint, absf(sprint - player.sprint_speed) < SPEED_TOLERANCE)
	check("달리면 스태미나가 준다", player.stamina < stamina_before)

	var sneak: float = await _measure_speed([&"sneak"])
	check("살금 %.2f m/s" % sneak, absf(sneak - player.sneak_speed) < SPEED_TOLERANCE)

	# 북쪽 외벽(안쪽 면 z=-31) 3m 앞에서 3초 걷는다. 막히지 않으면 z=-38까지 간다.
	teleport_player(Vector3(0.0, 0.05, -28.0))
	Input.action_press(&"move_forward")
	await wait(3.0)
	Input.action_release(&"move_forward")
	var z: float = player.global_position.z
	check("벽에 막힌다 (z=%.2f)" % z, z > -31.0 and z < -30.0)

	var yaw_before: float = player.rotation.y
	_send_mouse_motion(Vector2(100.0, 0.0))
	await wait(0.1)
	check("마우스로 좌우를 본다", not is_equal_approx(player.rotation.y, yaw_before))

	_send_mouse_motion(Vector2(0.0, -100000.0))
	await wait(0.1)
	var pitch: float = rad_to_deg(head.rotation.x)
	check("위로는 85도까지만 본다 (%.1f)" % pitch, absf(pitch - 85.0) < 0.01)


func _measure_speed(extra_actions: Array[StringName]) -> float:
	for action: StringName in extra_actions:
		Input.action_press(action)
	Input.action_press(&"move_forward")
	await wait(1.0)
	var speed: float = player.get_horizontal_speed()
	Input.action_release(&"move_forward")
	for action: StringName in extra_actions:
		Input.action_release(action)
	await wait(0.5)
	return speed


func _send_mouse_motion(relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	Input.parse_input_event(event)
