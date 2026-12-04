class_name ZombieState
extends Node
## 좀비 상태의 공통 인터페이스. 상태 하나가 스크립트 하나다.

var zombie: Zombie


func enter() -> void:
	pass


func exit() -> void:
	pass


## AI 판단. 0.3~0.5초 간격으로 불린다. 시야 검사처럼 비싼 일은 여기서 한다.
func think() -> void:
	pass


## 매 물리 프레임. 이동과 타이머를 처리한다.
func physics_update(_delta: float) -> void:
	pass
