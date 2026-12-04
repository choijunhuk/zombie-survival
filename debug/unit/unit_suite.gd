class_name UnitSuite
extends RefCounted
## 단위 테스트 묶음의 공통 부분. 게임을 띄우지 않고 로직 클래스만 검사한다.

const EPSILON: float = 0.001

## true면 확인 하나마다 [PASS]를 찍는다. 기본은 묶음마다 한 줄이다(실행기가 60줄까지만 보여 준다).
var verbose: bool = false
var checks: int = 0
var failures: int = 0

var _group: String = ""
var _group_checks: int = 0
var _group_failures: int = 0
## 트리에 붙이지 않고 만든 노드. 끝날 때 해제한다.
var _tracked: Array[Node] = []


func get_title() -> String:
	return "UNIT"


## host는 노드를 트리에 붙일 때 쓰는 부모다.
func run(_host: Node) -> void:
	pass


## 이어지는 check들을 한 묶음으로 센다.
func group(group_name: String) -> void:
	_close_group()
	_group = group_name


func check(label: String, condition: bool) -> void:
	checks += 1
	_group_checks += 1
	if condition:
		if verbose:
			print("[PASS] %s / %s: %s" % [get_title(), _group, label])
	else:
		failures += 1
		_group_failures += 1
		print("[FAIL] %s / %s: %s" % [get_title(), _group, label])


## 마지막 묶음을 닫고 남은 노드를 해제한다.
func finish() -> void:
	_close_group()
	for node: Node in _tracked:
		if is_instance_valid(node):
			node.free()
	_tracked.clear()


func track(node: InventoryComponent) -> InventoryComponent:
	_tracked.append(node)
	return node


func near(a: float, b: float, tolerance: float = EPSILON) -> bool:
	return absf(a - b) <= tolerance


## 테스트용 아이템 정의를 코드로 만든다.
func make_item(id: StringName, weight: float, max_stack: int) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.display_name = String(id)
	item.weight = weight
	item.max_stack = max_stack
	return item


func make_weapon(id: StringName, weight: float, max_durability: float) -> WeaponData:
	var weapon := WeaponData.new()
	weapon.id = id
	weapon.display_name = String(id)
	weapon.type = ItemData.Type.WEAPON
	weapon.weight = weight
	weapon.max_stack = 1
	weapon.max_durability = max_durability
	return weapon


func make_inventory(capacity: float) -> InventoryComponent:
	var inventory := InventoryComponent.new()
	inventory.base_capacity = capacity
	_tracked.append(inventory)
	return inventory


## 시간을 처음으로 돌리고 자동 진행을 멈춘다. 테스트가 직접 시간을 넘긴다.
func reset_time() -> void:
	GameState.reset()
	TimeManager.reset()
	TimeManager.running = false


## 저장 파일을 거친 것처럼 JSON으로 바꿨다가 되돌린다.
func through_json(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))


func list_tres(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	for file_name: String in DirAccess.get_files_at(dir_path):
		var clean: String = file_name.trim_suffix(".remap")
		if clean.ends_with(".tres") and not result.has(clean):
			result.append(clean)
	return result


func _close_group() -> void:
	if _group_checks > 0 and _group_failures == 0 and not verbose:
		print("[PASS] %s / %s (%d개 확인)" % [get_title(), _group, _group_checks])
	_group = ""
	_group_checks = 0
	_group_failures = 0
