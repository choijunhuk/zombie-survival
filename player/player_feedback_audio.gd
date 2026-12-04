class_name PlayerFeedbackAudio
extends Node
## 플레이어가 듣는 몸 소리(발소리, 착지, 숨참, 심장 박동).
## 듣기용 연출일 뿐이며, 좀비가 듣는 소음(NoiseBus)은 player.gd가 따로 낸다.

@export_group("Footsteps")
@export var sneak_step_volume_db: float = -24.0
@export var walk_step_volume_db: float = -13.0
@export var sprint_step_volume_db: float = -7.0
@export var sneak_step_pitch: float = 0.85
@export var walk_step_pitch: float = 1.0
@export var sprint_step_pitch: float = 1.12
## 걸음마다 음높이를 이만큼 무작위로 흔든다.
@export var step_pitch_jitter: float = 0.08
@export var land_volume_db: float = -6.0

@export_group("Breathing")
## 스태미나 비율이 이 밑이면 숨이 찬다.
@export var breath_stamina_ratio: float = 0.25
@export var breath_interval: float = 1.05
@export var breath_volume_db: float = -9.0

@export_group("Heartbeat")
## 체력 비율이 이 밑이면 심장 소리가 들린다.
@export var heartbeat_health_ratio: float = 0.3
@export var heartbeat_interval: float = 0.85
@export var heartbeat_volume_db: float = -5.0

var _step_audio: AudioStreamPlayer
var _land_audio: AudioStreamPlayer
var _breath_audio: AudioStreamPlayer
var _heart_audio: AudioStreamPlayer
var _breath_timer: float = 0.0
var _heart_timer: float = 0.0

@onready var _player: Player = owner as Player


func _ready() -> void:
	_step_audio = _make_audio(PlaceholderSounds.footstep())
	_land_audio = _make_audio(PlaceholderSounds.land())
	_breath_audio = _make_audio(PlaceholderSounds.breath())
	_heart_audio = _make_audio(PlaceholderSounds.heartbeat())

	var effects := owner.get_node_or_null("Head/Camera3D/CameraEffects") as CameraEffects
	if effects != null:
		effects.stepped.connect(_on_stepped)
		effects.landed.connect(_on_landed)


func _process(delta: float) -> void:
	if _player.health.is_dead():
		return
	_update_breath(delta)
	_update_heartbeat(delta)


func _update_breath(delta: float) -> void:
	var ratio: float = _player.stamina / maxf(_player.max_stamina, 1.0)
	if ratio >= breath_stamina_ratio:
		_breath_timer = 0.0
		return
	_breath_timer -= delta
	if _breath_timer <= 0.0:
		_breath_timer = breath_interval
		# 바닥에 가까울수록 숨소리가 커진다.
		var depth: float = 1.0 - ratio / breath_stamina_ratio
		_breath_audio.volume_db = lerpf(breath_volume_db - 12.0, breath_volume_db, depth)
		_breath_audio.pitch_scale = randf_range(0.95, 1.05)
		_breath_audio.play()


func _update_heartbeat(delta: float) -> void:
	var ratio: float = _player.health.health / maxf(_player.health.max_health, 1.0)
	if ratio >= heartbeat_health_ratio:
		_heart_timer = 0.0
		return
	_heart_timer -= delta
	if _heart_timer <= 0.0:
		var depth: float = 1.0 - ratio / heartbeat_health_ratio
		# 체력이 낮을수록 빨리, 크게 뛴다.
		_heart_timer = heartbeat_interval * lerpf(1.0, 0.7, depth)
		_heart_audio.volume_db = lerpf(heartbeat_volume_db - 8.0, heartbeat_volume_db, depth)
		_heart_audio.play()


func _make_audio(stream: AudioStream) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	add_child(audio)
	return audio


func _on_stepped(mode: Player.MoveMode, _strength: float) -> void:
	match mode:
		Player.MoveMode.SNEAK:
			_step_audio.volume_db = sneak_step_volume_db
			_step_audio.pitch_scale = sneak_step_pitch
		Player.MoveMode.SPRINT:
			_step_audio.volume_db = sprint_step_volume_db
			_step_audio.pitch_scale = sprint_step_pitch
		_:
			_step_audio.volume_db = walk_step_volume_db
			_step_audio.pitch_scale = walk_step_pitch
	_step_audio.pitch_scale += randf_range(-step_pitch_jitter, step_pitch_jitter)
	_step_audio.play()


func _on_landed(strength: float) -> void:
	_land_audio.volume_db = lerpf(land_volume_db - 10.0, land_volume_db, strength)
	_land_audio.play()
