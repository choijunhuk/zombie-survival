extends Node
## 전역 게임 상태: 현재 플레이어 참조, 게임 오버, 생존 일수.

signal game_over_triggered(reason: String)
signal day_survived(day: int)

var player: Player = null
var is_game_over: bool = false
var game_over_reason: String = ""
## 살아서 넘긴 일수.
var days_survived: int = 0


func trigger_game_over(reason: String = "") -> void:
	if is_game_over:
		return
	is_game_over = true
	game_over_reason = reason
	game_over_triggered.emit(reason)


func mark_day_survived(day: int) -> void:
	if is_game_over:
		return
	days_survived = day
	day_survived.emit(day)


## 상태를 초기화한다. 씬을 다시 불러오기 직전에 부른다.
func reset() -> void:
	is_game_over = false
	game_over_reason = ""
	days_survived = 0
	player = null


func restart() -> void:
	reset()
	get_tree().reload_current_scene()
