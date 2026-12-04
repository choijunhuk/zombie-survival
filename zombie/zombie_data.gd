class_name ZombieData
extends Resource
## 좀비 한 종류의 수치.

@export var max_health: float = 100.0
@export var move_speed: float = 1.2
@export var damage: float = 15.0
@export var sight_range: float = 12.0
## 전방 시야각(도). 좌우 합계.
@export var sight_angle: float = 120.0
@export var attack_range: float = 1.2
@export var attack_interval: float = 1.5
## 공격 상태에 들어간 뒤 첫 타격까지의 시간.
@export var attack_windup: float = 0.5
## 추적 중 이 시간 동안 못 보면 마지막으로 본 위치를 조사한다.
@export var lose_sight_time: float = 5.0
