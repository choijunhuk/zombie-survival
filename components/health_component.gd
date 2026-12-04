class_name HealthComponent
extends Node
## 체력. 플레이어, 좀비, 문, 바리케이드가 함께 쓴다.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, from_position: Vector3)
signal died

@export var max_health: float = 100.0

var health: float = 0.0
## 디버그 무적(F4).
var invulnerable: bool = false


func _ready() -> void:
	health = max_health


func reset() -> void:
	health = max_health
	health_changed.emit(health, max_health)


func is_dead() -> bool:
	return health <= 0.0


func take_damage(amount: float, from_position: Vector3 = Vector3.ZERO) -> void:
	if is_dead() or invulnerable or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	damaged.emit(amount, from_position)
	if health <= 0.0:
		died.emit()


func heal(amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


## 세이브 복원용. 시그널로 사망을 다시 알리지 않는다.
func set_health(value: float) -> void:
	health = clampf(value, 0.0, max_health)
	health_changed.emit(health, max_health)
