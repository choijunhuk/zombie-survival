class_name CameraEffects
extends Node
## 카메라 연출(걸음 흔들림, 달리기 FOV, 피격 움찔, 착지, 화면 흔들림).
## 부모 Camera3D의 로컬 위치·회전·fov·오프셋만 건드린다. 몸과 Head의 회전은 건드리지 않는다.

## 발이 땅에 닿는 순간. strength는 0~1(달릴수록 크다).
signal stepped(mode: Player.MoveMode, strength: float)
## 떨어졌다가 착지했다. strength는 0~1.
signal landed(strength: float)

@export_group("Head Bob")
## 이동 방식별 흔들림 크기(m). x는 좌우, y는 상하.
@export var sneak_bob: Vector2 = Vector2(0.006, 0.009)
@export var walk_bob: Vector2 = Vector2(0.014, 0.024)
@export var sprint_bob: Vector2 = Vector2(0.026, 0.044)
## 초당 걸음 수 = 기본값 + 속도(m/s) × 계수.
@export var step_rate_base: float = 0.9
@export var step_rate_per_speed: float = 0.35
## 이 속도보다 느리면 걷지 않는 것으로 본다.
@export var min_bob_speed: float = 0.3
@export var bob_blend_speed: float = 8.0

@export_group("FOV")
@export var sprint_fov_boost: float = 6.0
@export var fov_blend_speed: float = 6.0

@export_group("Flinch")
@export var flinch_roll_degrees: float = 4.0
@export var flinch_pitch_degrees: float = 1.5
@export var flinch_rise_speed: float = 40.0
@export var flinch_decay_speed: float = 7.0

@export_group("Landing")
## 이 낙하 속도(m/s)부터 착지 연출을 한다.
@export var land_min_speed: float = 2.5
@export var land_dip_per_speed: float = 0.5
@export var land_dip_max_impulse: float = 2.2
@export var land_stiffness: float = 180.0
@export var land_damping: float = 22.0

@export_group("Shake")
@export var shake_decay_speed: float = 14.0
@export var shake_frequency: float = 70.0

var _base_fov: float = 75.0
var _phase: float = 0.5
var _amplitude: Vector2 = Vector2.ZERO
var _bob: Vector2 = Vector2.ZERO
var _flinch: float = 0.0
var _flinch_target: float = 0.0
var _flinch_side: float = 1.0
var _dip: float = 0.0
var _dip_velocity: float = 0.0
var _fall_speed: float = 0.0
var _was_on_floor: bool = true
var _shake: float = 0.0
var _time: float = 0.0

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _player: Player = owner as Player


func _ready() -> void:
	_base_fov = _camera.fov
	var health := owner.get_node("HealthComponent") as HealthComponent
	health.damaged.connect(_on_damaged)


func _process(delta: float) -> void:
	_time += delta
	_update_bob(delta)
	_update_landing(delta)
	_update_flinch(delta)
	_shake = lerpf(_shake, 0.0, _blend(shake_decay_speed, delta))

	_camera.position = Vector3(_bob.x, _bob.y - _dip, 0.0)
	_camera.rotation = Vector3(
		deg_to_rad(flinch_pitch_degrees) * _flinch,
		0.0,
		deg_to_rad(flinch_roll_degrees) * _flinch * _flinch_side
	)
	_camera.h_offset = sin(_time * shake_frequency) * _shake
	_camera.v_offset = cos(_time * shake_frequency * 1.3) * _shake * 0.6

	var sprinting: bool = (
		_player.move_mode == Player.MoveMode.SPRINT
		and _player.get_horizontal_speed() > _player.walk_speed
	)
	var target_fov: float = _base_fov + (sprint_fov_boost if sprinting else 0.0)
	_camera.fov = lerpf(_camera.fov, target_fov, _blend(fov_blend_speed, delta))


## 현재 걸음 흔들림(m). 무기 뷰모델이 따라 흔들리는 데 쓴다.
func get_bob_offset() -> Vector2:
	return _bob


## 화면을 잠깐 흔든다. amount는 카메라 오프셋 크기(m).
func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _update_bob(delta: float) -> void:
	var speed: float = _player.get_horizontal_speed()
	var walking: bool = _player.is_on_floor() and speed > min_bob_speed

	var target: Vector2 = _amplitude_for(_player.move_mode) if walking else Vector2.ZERO
	_amplitude = _amplitude.lerp(target, _blend(bob_blend_speed, delta))

	if walking:
		var previous: float = _phase
		_phase += (step_rate_base + step_rate_per_speed * speed) * delta
		# 위상이 정수를 넘는 순간이 흔들림의 가장 낮은 지점, 곧 발이 닿는 순간이다.
		if floorf(_phase) > floorf(previous):
			stepped.emit(_player.move_mode, clampf(speed / _player.sprint_speed, 0.0, 1.0))
	elif _amplitude.length() < 0.001:
		# 다시 걷기 시작하면 반걸음 뒤에 첫 발소리가 나게 한다.
		_phase = 0.5

	_bob = Vector2(sin(_phase * PI) * _amplitude.x, -cos(_phase * TAU) * _amplitude.y)


func _update_landing(delta: float) -> void:
	var on_floor: bool = _player.is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > land_min_speed:
		var impulse: float = minf(
			(_fall_speed - land_min_speed) * land_dip_per_speed, land_dip_max_impulse
		)
		_dip_velocity += impulse
		landed.emit(clampf(impulse / land_dip_max_impulse, 0.0, 1.0))
	if not on_floor:
		_fall_speed = maxf(-_player.velocity.y, 0.0)
	else:
		_fall_speed = 0.0
	_was_on_floor = on_floor

	# 감쇠 스프링으로 살짝 주저앉았다가 돌아온다.
	_dip_velocity += (-land_stiffness * _dip - land_damping * _dip_velocity) * delta
	_dip += _dip_velocity * delta


func _update_flinch(delta: float) -> void:
	_flinch_target = lerpf(_flinch_target, 0.0, _blend(flinch_decay_speed, delta))
	_flinch = lerpf(_flinch, _flinch_target, _blend(flinch_rise_speed, delta))


func _amplitude_for(mode: Player.MoveMode) -> Vector2:
	match mode:
		Player.MoveMode.SNEAK:
			return sneak_bob
		Player.MoveMode.SPRINT:
			return sprint_bob
		_:
			return walk_bob


## 프레임률과 무관한 지수 보간 계수.
func _blend(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)


func _on_damaged(_amount: float, from_position: Vector3) -> void:
	_flinch_target = 1.0
	# 맞은 쪽으로 고개가 기운다. 방향을 모르면 직전 방향을 그대로 쓴다.
	var local: Vector3 = _player.to_local(from_position)
	if from_position != Vector3.ZERO and absf(local.x) > 0.05:
		_flinch_side = signf(local.x)
