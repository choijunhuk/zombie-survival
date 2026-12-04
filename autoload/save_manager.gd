extends Node
## 세이브와 로드. user://save.json 한 파일에 전부 담는다.
## persist 그룹의 노드는 save()/load_data()로, 좀비는 위치와 체력만 저장해 다시 생성한다.
##
## 노드 id: 게임 루트(zombie_spawner 그룹 노드의 부모, 곧 Main)에서 본 상대 경로.
## 예) "Player", "Map/Navigation/Fridge". Main이 current_scene이든 테스트 노드의 자식이든 같은 값이 나온다.
## 맵이 없을 때만 current_scene 기준 경로를 쓴다.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION: int = 1
const MAIN_SCENE_PATH := "res://main.tscn"
const PERSIST_GROUP: StringName = &"persist"
const ZOMBIE_GROUP: StringName = &"zombies"
const SPAWNER_GROUP: StringName = &"zombie_spawner"
## 씬을 바꾼 뒤 새 씬이 준비되기를 기다리는 최대 프레임 수.
const SCENE_WAIT_FRAMES: int = 120


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F6:
			if _get_spawner() == null or GameState.is_game_over:
				return
			if save_game():
				_notify("저장했다")
			else:
				_notify("저장하지 못했다")
		KEY_F9:
			if _get_spawner() == null:
				return
			if not has_save():
				_notify("저장 파일이 없다")
			elif load_game():
				_notify("불러왔다")
			else:
				_notify("불러오지 못했다")


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var nodes: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(PERSIST_GROUP):
		if node.is_queued_for_deletion() or not node.has_method(&"save"):
			continue
		nodes[_get_node_id(node)] = node.call(&"save")

	var zombies: Array = []
	for node: Node in get_tree().get_nodes_in_group(ZOMBIE_GROUP):
		var zombie := node as Zombie
		if zombie == null or zombie.is_queued_for_deletion() or zombie.health.is_dead():
			continue
		var at: Vector3 = zombie.global_position
		zombies.append({
			"scene": zombie.scene_file_path,
			"position": [at.x, at.y, at.z],
			"yaw": zombie.rotation.y,
			"health": zombie.health.health,
		})

	var data: Dictionary = {
		"version": SAVE_VERSION,
		"time": TimeManager.save(),
		"days_survived": GameState.days_survived,
		"nodes": nodes,
		"zombies": zombies,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("세이브 파일을 쓸 수 없다: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


## 지금 떠 있는 씬에 세이브 내용을 덮어쓴다.
func load_game() -> bool:
	if not has_save():
		return false
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_warning("세이브 파일이 깨졌다")
		return false
	var data: Dictionary = parsed

	# 시간을 먼저 넣는다. minute_passed가 한 번 나가므로 수치는 그 뒤에 덮어써야 한다.
	var time_data: Variant = data.get("time", {})
	if time_data is Dictionary:
		TimeManager.load_data(time_data as Dictionary)
	GameState.days_survived = int(data.get("days_survived", 0))

	var nodes: Dictionary = {}
	var saved_nodes: Variant = data.get("nodes", {})
	if saved_nodes is Dictionary:
		nodes = saved_nodes
	for node: Node in get_tree().get_nodes_in_group(PERSIST_GROUP):
		if node.is_queued_for_deletion() or not node.has_method(&"load_data"):
			continue
		var entry: Variant = nodes.get(_get_node_id(node))
		if entry is Dictionary:
			node.call(&"load_data", entry)

	var saved_zombies: Variant = data.get("zombies", [])
	if saved_zombies is Array:
		_restore_zombies(saved_zombies as Array)
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## 메인 씬을 새로 띄운다. load_save가 true면 이어서 세이브를 불러온다.
func start_game(load_save: bool) -> void:
	GameState.reset()
	TimeManager.reset()
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	# 씬 교체는 프레임 끝에 일어난다. 새 씬의 맵이 준비될 때까지 기다린다.
	await get_tree().process_frame
	await get_tree().process_frame
	var waited: int = 0
	while not _is_main_ready() and waited < SCENE_WAIT_FRAMES:
		await get_tree().process_frame
		waited += 1
	if load_save and has_save():
		load_game()


func _is_main_ready() -> bool:
	var scene: Node = get_tree().current_scene
	return (
		scene != null
		and scene.scene_file_path == MAIN_SCENE_PATH
		and _get_spawner() != null
		and GameState.player != null
	)


func _restore_zombies(saved: Array) -> void:
	var spawner: Node = _get_spawner()
	if spawner == null:
		return
	spawner.call(&"clear_zombies")
	for entry: Variant in saved:
		if not entry is Dictionary:
			continue
		var info: Dictionary = entry
		var p: Array = info.get("position", [0.0, 0.05, 0.0])
		var at := Vector3(float(p[0]), float(p[1]), float(p[2]))
		var zombie := spawner.call(&"spawn_zombie", at, float(info.get("yaw", 0.0))) as Zombie
		if zombie != null:
			zombie.health.set_health(float(info.get("health", zombie.health.max_health)))


func _get_spawner() -> Node:
	for node: Node in get_tree().get_nodes_in_group(SPAWNER_GROUP):
		if not node.is_queued_for_deletion():
			return node
	return null


## 게임 루트(Main). 맵의 부모다.
func _get_game_root() -> Node:
	var spawner: Node = _get_spawner()
	if spawner != null and spawner.get_parent() != null:
		return spawner.get_parent()
	return get_tree().current_scene


func _get_node_id(node: Node) -> String:
	var root: Node = _get_game_root()
	if root == null:
		return String(node.get_path())
	return String(root.get_path_to(node))


func _notify(text: String) -> void:
	get_tree().call_group(&"hud", &"show_message", text, 2.0)
