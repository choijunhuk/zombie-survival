class_name DayNightCycle
extends Node3D
## 태양과 하늘. 게임 시각에 따라 태양을 돌리고 밤에는 밝기를 낮춘다.
## 그림자를 드리우는 광원은 이 태양 하나뿐이다.

@export var day_energy: float = 1.0
## 밤에도 형체는 알아볼 수 있게 남기는 최소 밝기.
@export var night_energy: float = 0.04
@export var day_ambient: float = 1.0
@export var night_ambient: float = 0.18
@export var fog_density: float = 0.008
## 해가 뜨고 지는 시각(시).
@export var sunrise_hour: float = 6.0
@export var sunset_hour: float = 20.0

var _sun: DirectionalLight3D
var _environment: Environment


func _ready() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.shadow_enabled = true
	add_child(_sun)

	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()

	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.fog_enabled = true
	_environment.fog_density = fog_density

	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = _environment
	add_child(world_environment)

	TimeManager.minute_passed.connect(_on_minute_passed)
	_apply(TimeManager.get_minute_of_day())


## 0(한밤)~1(한낮). 테스트에서 낮밤을 확인하는 데 쓴다.
func get_daylight(minute_of_day: int) -> float:
	var hour: float = minute_of_day / 60.0
	if hour <= sunrise_hour or hour >= sunset_hour:
		return 0.0
	var t: float = (hour - sunrise_hour) / (sunset_hour - sunrise_hour)
	return clampf(sin(t * PI) * 1.6, 0.0, 1.0)


func get_sun_energy() -> float:
	return _sun.light_energy


func _on_minute_passed(_elapsed: int) -> void:
	_apply(TimeManager.get_minute_of_day())


func _apply(minute_of_day: int) -> void:
	var daylight: float = get_daylight(minute_of_day)
	var hour: float = minute_of_day / 60.0
	# 해는 동쪽에서 떠서 서쪽으로 진다. 밤에는 지평선 아래에 둔다.
	var t: float = clampf((hour - sunrise_hour) / (sunset_hour - sunrise_hour), 0.0, 1.0)
	_sun.rotation_degrees = Vector3(-lerpf(5.0, 175.0, t), 30.0, 0.0)
	_sun.light_energy = lerpf(night_energy, day_energy, daylight)
	_sun.shadow_enabled = daylight > 0.05
	_environment.ambient_light_energy = lerpf(night_ambient, day_ambient, daylight)
	_environment.background_energy_multiplier = lerpf(0.05, 1.0, daylight)
