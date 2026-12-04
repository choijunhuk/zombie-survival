class_name NeedsComponent
extends Node
## 허기, 갈증, 피로. 게임 시간 1분마다 갱신하고 체력에 영향을 준다. 모두 0~100.

signal needs_changed

@export var start_value: float = 100.0

@export_group("Per Hour")
@export var hunger_per_hour: float = 4.0
@export var thirst_per_hour: float = 6.0
@export var fatigue_per_hour: float = 5.0
@export var sleep_recovery_per_hour: float = 12.0

@export_group("Health")
@export var starving_damage_per_hour: float = 5.0
@export var dehydrated_damage_per_hour: float = 8.0
@export var regen_per_hour: float = 2.0
## 허기와 갈증이 둘 다 이 값 이상이면 체력이 회복된다.
@export var regen_threshold: float = 50.0

@export_group("Exhaustion")
## 피로가 바닥났을 때 이동 속도와 공격력에 곱하는 값.
@export var exhausted_multiplier: float = 0.7

@export var health_path: NodePath = ^"../HealthComponent"

var hunger: float = 0.0
var thirst: float = 0.0
var fatigue: float = 0.0
var is_sleeping: bool = false

@onready var _health: HealthComponent = get_node_or_null(health_path) as HealthComponent


func _ready() -> void:
	hunger = start_value
	thirst = start_value
	fatigue = start_value
	TimeManager.minute_passed.connect(_on_minute_passed)


func is_exhausted() -> bool:
	return fatigue <= 0.0


func get_performance_multiplier() -> float:
	return exhausted_multiplier if is_exhausted() else 1.0


func consume(food: FoodData) -> void:
	hunger = minf(hunger + food.hunger_restore, 100.0)
	thirst = minf(thirst + food.thirst_restore, 100.0)
	needs_changed.emit()


func set_all(value: float) -> void:
	hunger = clampf(value, 0.0, 100.0)
	thirst = hunger
	fatigue = hunger
	needs_changed.emit()


func save() -> Dictionary:
	return {"hunger": hunger, "thirst": thirst, "fatigue": fatigue}


func load_data(data: Dictionary) -> void:
	hunger = float(data.get("hunger", start_value))
	thirst = float(data.get("thirst", start_value))
	fatigue = float(data.get("fatigue", start_value))
	is_sleeping = false
	needs_changed.emit()


func _on_minute_passed(_elapsed: int) -> void:
	var hours: float = 1.0 / 60.0
	hunger = maxf(hunger - hunger_per_hour * hours, 0.0)
	thirst = maxf(thirst - thirst_per_hour * hours, 0.0)
	if is_sleeping:
		fatigue = minf(fatigue + sleep_recovery_per_hour * hours, 100.0)
	else:
		fatigue = maxf(fatigue - fatigue_per_hour * hours, 0.0)

	if _health != null:
		if hunger <= 0.0:
			_health.take_damage(starving_damage_per_hour * hours)
		if thirst <= 0.0:
			_health.take_damage(dehydrated_damage_per_hour * hours)
		if hunger >= regen_threshold and thirst >= regen_threshold:
			_health.heal(regen_per_hour * hours)
	needs_changed.emit()
