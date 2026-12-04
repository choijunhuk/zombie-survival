class_name InfectionComponent
extends Node
## 감염. 좀비에게 맞을 때마다 확률로 걸리고, 잠복기가 끝나면 죽는다. 치료법은 없다.

signal infected_changed(infected: bool)

@export_range(0.0, 1.0) var infection_chance: float = 0.25
## 감염된 뒤 사망까지의 게임 시간(시간).
@export var incubation_hours: float = 12.0

var is_infected: bool = false
var minutes_left: int = 0

var _rng := RandomNumberGenerator.new()

@onready var _player: Player = get_parent() as Player


func _ready() -> void:
	_rng.randomize()
	_player.hit_by_zombie.connect(_on_hit_by_zombie)
	TimeManager.minute_passed.connect(_on_minute_passed)


func infect() -> void:
	if is_infected:
		return
	is_infected = true
	minutes_left = int(incubation_hours * 60.0)
	infected_changed.emit(true)


func get_hours_left() -> float:
	return minutes_left / 60.0


func save() -> Dictionary:
	return {"is_infected": is_infected, "minutes_left": minutes_left}


func load_data(data: Dictionary) -> void:
	is_infected = bool(data.get("is_infected", false))
	minutes_left = int(data.get("minutes_left", 0))
	infected_changed.emit(is_infected)


func _on_hit_by_zombie(_from_position: Vector3) -> void:
	if not is_infected and _rng.randf() < infection_chance:
		infect()


func _on_minute_passed(_elapsed: int) -> void:
	if not is_infected or _player.health.is_dead():
		return
	minutes_left -= 1
	if minutes_left <= 0:
		_player.die("감염으로 사망")
