extends Node
## 게임 내 시간. 현실 1초 = 게임 1분이 기본이다.

signal minute_passed(elapsed_minutes: int)
signal hour_passed(hour: int)
## 시작한 뒤 24시간이 지날 때마다. day는 살아서 넘긴 일수.
signal day_passed(day: int)

const MINUTES_PER_DAY: int = 1440

## 현실 몇 초가 게임 1분인가.
@export var real_seconds_per_game_minute: float = 1.0
## 게임이 시작하는 시각(시).
@export var start_hour: int = 8

## 게임 시계에만 곱하는 배율. 수면과 디버그 배속이 쓴다. 좀비 속도에는 영향이 없다.
var clock_scale: float = 1.0
var running: bool = true
## 시작한 뒤 지난 게임 시간(분).
var elapsed_minutes: int = 0

var _accumulator: float = 0.0


func _ready() -> void:
	day_passed.connect(GameState.mark_day_survived)


func _process(delta: float) -> void:
	if not running or GameState.is_game_over:
		return
	_accumulator += delta * clock_scale
	while _accumulator >= real_seconds_per_game_minute:
		_accumulator -= real_seconds_per_game_minute
		_advance_minute()


## 시간을 즉시 넘긴다. 테스트와 디버그용.
func advance_minutes(count: int) -> void:
	for i: int in range(count):
		_advance_minute()


func get_minute_of_day() -> int:
	return (start_hour * 60 + elapsed_minutes) % MINUTES_PER_DAY


func get_hour() -> int:
	@warning_ignore("integer_division")
	return get_minute_of_day() / 60


## 달력상 며칠째인가. 1부터 센다.
func get_day() -> int:
	@warning_ignore("integer_division")
	return (start_hour * 60 + elapsed_minutes) / MINUTES_PER_DAY + 1


func get_clock_text() -> String:
	var minute: int = get_minute_of_day()
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minute / 60, minute % 60]


func reset() -> void:
	elapsed_minutes = 0
	clock_scale = 1.0
	running = true
	_accumulator = 0.0


func save() -> Dictionary:
	return {"elapsed_minutes": elapsed_minutes}


func load_data(data: Dictionary) -> void:
	elapsed_minutes = int(data.get("elapsed_minutes", 0))
	clock_scale = 1.0
	_accumulator = 0.0
	minute_passed.emit(elapsed_minutes)


func _advance_minute() -> void:
	elapsed_minutes += 1
	minute_passed.emit(elapsed_minutes)
	if elapsed_minutes % 60 == 0:
		hour_passed.emit(get_hour())
	if elapsed_minutes % MINUTES_PER_DAY == 0:
		@warning_ignore("integer_division")
		day_passed.emit(elapsed_minutes / MINUTES_PER_DAY)
