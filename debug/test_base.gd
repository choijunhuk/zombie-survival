class_name TestBase
extends Node
## 마일스톤 자동 검증의 공통 부분. 메인 씬을 띄우고 결과를 출력한 뒤 종료 코드를 정한다.
## 하위 스크립트는 _run_tests()만 구현한다.

const MAIN_SCENE: PackedScene = preload("res://main.tscn")
const TEST_MAP_SCENE: PackedScene = preload("res://world/test_map.tscn")

var main: Node
var map: Node
var player: Player
var hud: Node
var inventory_ui: Node

## 맵에 처음부터 놓을 좀비 수. 테스트는 보통 0으로 두고 필요한 좀비만 직접 만든다.
var initial_zombies: int = 0
## true면 게임의 넓은 맵(town_map)을 그대로 쓴다.
var use_town_map: bool = false

var _failures: int = 0


func _ready() -> void:
	_start()


func _run_tests() -> void:
	pass


func get_title() -> String:
	return "TEST"


func start_main() -> void:
	GameState.reset()
	TimeManager.reset()
	main = MAIN_SCENE.instantiate()
	map = main.get_node("Map")
	if not use_town_map:
		# 테스트는 좌표가 고정된 작은 맵에서 돌린다. 게임의 넓은 맵을 바꿔 끼운다.
		main.remove_child(map)
		map.free()
		map = TEST_MAP_SCENE.instantiate()
		map.name = "Map"
		main.add_child(map)
		main.move_child(map, 0)
	map.set("zombie_count", initial_zombies)
	add_child(main)
	player = main.get_node("Player") as Player
	hud = main.get_node("Hud")
	inventory_ui = main.get_node("InventoryUi")
	await wait(0.5)


## 지금 떠 있는 메인 씬을 없애고 새로 띄운다. 게임을 껐다 켠 것과 같다.
func restart_main() -> void:
	main.queue_free()
	await wait(0.2)
	await start_main()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


## 조건이 참이 될 때까지 기다린다. 시간 안에 참이 되면 true.
func wait_until(condition: Callable, timeout: float) -> bool:
	var elapsed: float = 0.0
	while elapsed < timeout:
		if condition.call():
			return true
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	return bool(condition.call())


func check(label: String, passed: bool) -> void:
	print("[%s] %s" % ["PASS" if passed else "FAIL", label])
	if not passed:
		_failures += 1


func spawn_zombie(at: Vector3, yaw: float = 0.0) -> Zombie:
	return map.call(&"spawn_zombie", at, yaw) as Zombie


func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func teleport_player(to: Vector3, yaw: float = 0.0) -> void:
	player.global_position = to
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw


func _start() -> void:
	await start_main()
	await _run_tests()
	print("%s: %s" % [get_title(), "PASS" if _failures == 0 else "FAIL (%d)" % _failures])
	get_tree().quit(1 if _failures > 0 else 0)
