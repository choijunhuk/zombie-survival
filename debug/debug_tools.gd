extends CanvasLayer
## 디버그 키와 오버레이. 릴리스 빌드에서는 스스로 제거된다.
## F1 오버레이 · F2 시간 배속 · F3 좀비 생성 · F4 무적 · F5 수치를 10으로

const CLOCK_SCALES: Array[float] = [1.0, 10.0, 60.0]
const SPAWN_RAY_LENGTH: float = 40.0

var _label: Label
var _scale_index: int = 0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 100
	_label = Label.new()
	_label.position = Vector2(12.0, 12.0)
	add_child(_label)
	visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F1:
			visible = not visible
		KEY_F2:
			_scale_index = (_scale_index + 1) % CLOCK_SCALES.size()
			TimeManager.clock_scale = CLOCK_SCALES[_scale_index]
		KEY_F3:
			_spawn_zombie_at_look()
		KEY_F4:
			var player: Player = GameState.player
			if player != null:
				player.health.invulnerable = not player.health.invulnerable
		KEY_F5:
			var player: Player = GameState.player
			if player != null:
				player.needs.set_all(10.0)


func _process(_delta: float) -> void:
	if not visible:
		return
	var lines: PackedStringArray = [
		"FPS %d" % Engine.get_frames_per_second(),
		"zombies %d" % get_tree().get_node_count_in_group(&"zombies"),
		"day %d  %s  x%d" % [
			TimeManager.get_day(), TimeManager.get_clock_text(), roundi(TimeManager.clock_scale)
		],
	]
	var player: Player = GameState.player
	if player != null and is_instance_valid(player):
		var p: Vector3 = player.global_position
		lines.append("pos %.1f, %.1f, %.1f" % [p.x, p.y, p.z])
		lines.append(
			"%s  %.2f m/s" % [Player.MoveMode.keys()[player.move_mode], player.get_horizontal_speed()]
		)
		lines.append(
			"hp %d  st %d%s" % [
				roundi(player.health.health),
				roundi(player.stamina),
				"  GOD" if player.health.invulnerable else "",
			]
		)
		lines.append(
			"hunger %d  thirst %d  fatigue %d" % [
				roundi(player.needs.hunger), roundi(player.needs.thirst), roundi(player.needs.fatigue)
			]
		)
		if player.infection.is_infected:
			lines.append("infected %.1fh" % player.infection.get_hours_left())
	_label.text = "\n".join(lines)


func _spawn_zombie_at_look() -> void:
	var spawner: Node = get_tree().get_first_node_in_group(&"zombie_spawner")
	var camera: Camera3D = get_viewport().get_camera_3d()
	if spawner == null or camera == null:
		return
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_transform.basis.z * SPAWN_RAY_LENGTH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var point: Vector3 = hit["position"]
	spawner.call(&"spawn_zombie", Vector3(point.x, 0.05, point.z), 0.0)
