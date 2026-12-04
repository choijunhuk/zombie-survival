extends Node
## 로직 클래스의 단위 테스트. main.tscn을 띄우지 않는다.
## 묶음은 debug/unit/ 아래에 있다. 새 묶음은 SUITES에 추가한다.
## 확인 하나하나를 보려면 끝에 `-- --verbose`를 붙여 실행한다.

const SUITES: Array[GDScript] = [
	preload("res://debug/unit/unit_items.gd"),
	preload("res://debug/unit/unit_systems.gd"),
	preload("res://debug/unit/unit_world.gd"),
]


func _ready() -> void:
	# 테스트가 직접 시간을 넘긴다. 자동 진행은 끈다.
	GameState.reset()
	TimeManager.reset()
	TimeManager.running = false

	var checks: int = 0
	var failures: int = 0
	for script: GDScript in SUITES:
		var suite := script.new() as UnitSuite
		suite.verbose = OS.get_cmdline_user_args().has("--verbose")
		await suite.run(self)
		suite.finish()
		checks += suite.checks
		failures += suite.failures

	GameState.reset()
	TimeManager.reset()
	print("UNIT CHECKS: %d" % checks)
	if failures > 0:
		print("UNIT TEST: FAIL (%d)" % failures)
	else:
		print("UNIT TEST: PASS")
	get_tree().quit(1 if failures > 0 else 0)
