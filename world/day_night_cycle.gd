class_name DayNightCycle
extends Node3D
## 태양, 달, 하늘, 안개, 후처리. 게임 시각에 따라 태양을 돌리고 하늘과 안개의 색을 바꾼다.
## 그림자를 드리우는 광원은 태양 하나뿐이다. 달은 밤을 알아볼 수 있게 하는 약한 보조광이다.

@export var day_energy: float = 1.0
## 밤에도 형체는 알아볼 수 있게 남기는 최소 밝기.
@export var night_energy: float = 0.04
@export var day_ambient: float = 0.9
@export var night_ambient: float = 1.5
## 낮의 안개 농도.
@export var fog_density: float = 0.007
@export var dusk_fog_density: float = 0.013
@export var night_fog_density: float = 0.014
## 해가 뜨고 지는 시각(시).
@export var sunrise_hour: float = 6.0
@export var sunset_hour: float = 20.0
## 이 밝기(0~1)에서 노을 색이 가장 짙다.
@export var dusk_point: float = 0.22

@export_group("Moon")
@export var moon_energy: float = 0.6
@export var moon_color: Color = Color(0.55, 0.65, 0.9)

@export_group("Grade")
@export var exposure: float = 1.15
@export var saturation: float = 0.82
@export var contrast: float = 1.06
@export var glow_intensity: float = 0.35

@export_group("Colors")
@export var sky_top_night: Color = Color(0.02, 0.03, 0.065)
@export var sky_top_dusk: Color = Color(0.17, 0.18, 0.29)
@export var sky_top_day: Color = Color(0.33, 0.40, 0.48)
@export var horizon_night: Color = Color(0.06, 0.085, 0.14)
@export var horizon_dusk: Color = Color(0.72, 0.42, 0.26)
@export var horizon_day: Color = Color(0.62, 0.64, 0.62)
@export var sun_color_dusk: Color = Color(1.0, 0.62, 0.38)
@export var sun_color_day: Color = Color(1.0, 0.95, 0.86)
@export var ambient_night: Color = Color(0.22, 0.30, 0.50)
@export var ambient_dusk: Color = Color(0.50, 0.42, 0.42)
@export var ambient_day: Color = Color(0.62, 0.66, 0.70)

var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _environment: Environment
var _sky_material: ProceduralSkyMaterial


func _ready() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 80.0
	add_child(_sun)

	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.shadow_enabled = false
	_moon.light_color = moon_color
	_moon.rotation_degrees = Vector3(-48.0, -140.0, 0.0)
	add_child(_moon)

	_sky_material = ProceduralSkyMaterial.new()
	_sky_material.sky_curve = 0.12
	_sky_material.ground_curve = 0.05
	_sky_material.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = _sky_material

	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	# 하늘이 어두워져도 밤이 까맣게 되지 않도록 주변광은 색으로 직접 준다.
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.tonemap_exposure = exposure
	_environment.tonemap_white = 6.0
	_environment.ssao_enabled = true
	_environment.ssao_radius = 1.2
	_environment.ssao_intensity = 2.2
	_environment.glow_enabled = true
	_environment.glow_intensity = glow_intensity
	_environment.glow_bloom = 0.04
	_environment.glow_hdr_threshold = 1.1
	_environment.adjustment_enabled = true
	_environment.adjustment_saturation = saturation
	_environment.adjustment_contrast = contrast
	_environment.fog_enabled = true
	_environment.fog_density = fog_density
	# 안개가 하늘을 통째로 덮으면 하늘이 한 가지 색이 된다. 지평선 쪽만 살짝 섞는다.
	_environment.fog_sky_affect = 0.25
	_environment.fog_aerial_perspective = 0.3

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
	# 해는 동쪽에서 떠서 서쪽으로 진다. 밤에는 끄고 달만 남긴다.
	var t: float = clampf((hour - sunrise_hour) / (sunset_hour - sunrise_hour), 0.0, 1.0)
	_sun.rotation_degrees = Vector3(-lerpf(5.0, 175.0, t), 30.0, 0.0)
	_sun.light_energy = lerpf(night_energy, day_energy, daylight)
	_sun.light_color = sun_color_dusk.lerp(sun_color_day, smoothstep(dusk_point, 1.0, daylight))
	_sun.shadow_enabled = daylight > 0.05
	_sun.visible = daylight > 0.0
	_moon.light_energy = moon_energy * (1.0 - smoothstep(0.0, dusk_point, daylight))
	_moon.visible = _moon.light_energy > 0.001

	var top: Color = _blend(sky_top_night, sky_top_dusk, sky_top_day, daylight)
	var horizon: Color = _blend(horizon_night, horizon_dusk, horizon_day, daylight)
	_sky_material.sky_top_color = top
	_sky_material.sky_horizon_color = horizon
	_sky_material.ground_horizon_color = horizon
	_sky_material.ground_bottom_color = horizon.darkened(0.6)

	_environment.ambient_light_color = _blend(ambient_night, ambient_dusk, ambient_day, daylight)
	_environment.ambient_light_energy = lerpf(night_ambient, day_ambient, daylight)
	# 안개는 지평선 색을 따라가되 조금 가라앉힌다. 밤과 해 질 녘에는 더 짙다.
	_environment.fog_light_color = horizon.lerp(top, 0.35)
	_environment.fog_density = _blend_float(
		night_fog_density, dusk_fog_density, fog_density, daylight
	)


## 밤(0) → 노을(dusk_point) → 낮(1) 세 값 사이를 잇는다.
func _blend(night: Color, dusk: Color, day: Color, daylight: float) -> Color:
	if daylight < dusk_point:
		return night.lerp(dusk, daylight / dusk_point)
	return dusk.lerp(day, (daylight - dusk_point) / (1.0 - dusk_point))


func _blend_float(night: float, dusk: float, day: float, daylight: float) -> float:
	if daylight < dusk_point:
		return lerpf(night, dusk, daylight / dusk_point)
	return lerpf(dusk, day, (daylight - dusk_point) / (1.0 - dusk_point))
