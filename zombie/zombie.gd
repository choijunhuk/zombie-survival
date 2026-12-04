class_name Zombie
extends CharacterBody3D
## 좀비 본체. 지각(시각, 청각), 이동, 피격을 맡고 판단은 States 아래 상태 스크립트가 한다.

signal state_changed(new_state: StringName)
## 공격이나 문 부수기에서 실제로 팔을 휘두르는 순간. 겉모습(ZombieVisual)이 듣는다.
signal struck

@export var data: ZombieData

@export_group("AI")
## 시야 검사와 경로 재계산 간격(초).
@export var think_interval: float = 0.4
## 플레이어에서 멀 때의 간격(초).
@export var far_think_interval: float = 1.0
@export var far_distance: float = 40.0
@export var turn_speed: float = 8.0
@export var eye_height: float = 1.5
## 넉백 속도가 줄어드는 빠르기(m/s²).
@export var knockback_decay: float = 12.0
## 죽은 뒤 쓰러지는 모습이 남아 있는 시간(초). 지나면 노드를 지운다.
@export var death_linger: float = 1.0

@export_group("Sound")
@export var groan_interval_min: float = 4.0
@export var groan_interval_max: float = 9.0
@export var footstep_interval: float = 0.7

var last_seen_position: Vector3 = Vector3.ZERO
var investigate_position: Vector3 = Vector3.ZERO
## 길을 막아서 지금 부수고 있는 대상(문, 바리케이드).
var obstacle: Node3D = null
var current_state: ZombieState = null
var state_name: StringName = &""
var previous_state_name: StringName = &""

var _states: Dictionary[StringName, ZombieState] = {}
var _think_timer: float = 0.0
var _groan_timer: float = 0.0
var _step_timer: float = 0.0
var _desired_velocity: Vector3 = Vector3.ZERO
var _knockback: Vector3 = Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var health: HealthComponent = $HealthComponent
@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var _voice: AudioStreamPlayer3D = $Voice
@onready var _steps: AudioStreamPlayer3D = $Steps


func _ready() -> void:
	add_to_group(&"zombies")
	# 벽에 얕은 각도로 닿아도 멈추지 않고 미끄러지게 한다. 기본값(15도)이면 모서리에서 선다.
	wall_min_slide_angle = 0.0
	health.max_health = data.max_health
	health.reset()
	health.died.connect(_on_died)
	nav.max_speed = data.move_speed
	nav.velocity_computed.connect(_on_velocity_computed)
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	_steps.stream = PlaceholderSounds.step()

	for child: Node in $States.get_children():
		var state := child as ZombieState
		state.zombie = self
		_states[StringName(child.name)] = state

	# 좀비마다 판단 시점을 어긋나게 해서 한 프레임에 몰리지 않게 한다.
	_think_timer = randf() * think_interval
	_groan_timer = randf_range(groan_interval_min, groan_interval_max)
	change_state(&"Idle")


func _physics_process(delta: float) -> void:
	if health.is_dead():
		return

	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = _current_think_interval()
		current_state.think()

	_desired_velocity = Vector3.ZERO
	current_state.physics_update(delta)

	_knockback = _knockback.move_toward(Vector3.ZERO, knockback_decay * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if _desired_velocity.length_squared() > 0.01:
		face_position(global_position + _desired_velocity, delta)
	_update_sounds(delta)

	if nav.avoidance_enabled:
		nav.velocity = _desired_velocity
	else:
		_on_velocity_computed(_desired_velocity)


func change_state(new_state: StringName) -> void:
	var next: ZombieState = _states.get(new_state)
	if next == null:
		push_error("Unknown zombie state: %s" % new_state)
		return
	if current_state != null:
		current_state.exit()
	previous_state_name = state_name
	state_name = new_state
	current_state = next
	current_state.enter()
	state_changed.emit(new_state)


# --- 지각 ---

func get_player() -> Player:
	var player: Player = GameState.player
	if player == null or not is_instance_valid(player) or GameState.is_game_over:
		return null
	return player


## 플레이어까지의 수평 거리. 플레이어가 없으면 INF.
func player_distance() -> float:
	var player: Player = get_player()
	if player == null:
		return INF
	return flat_distance_to(player.global_position)


func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## 시야 검사. ignore_angle이면 방향과 무관하게 거리와 벽만 본다(이미 쫓는 중일 때).
func can_see_player(ignore_angle: bool = false) -> bool:
	var player: Player = get_player()
	if player == null:
		return false
	var eye: Vector3 = global_position + Vector3.UP * eye_height
	var target: Vector3 = player.global_position + Vector3.UP * 1.4
	var to_target: Vector3 = target - eye
	if to_target.length() > data.sight_range:
		return false

	if not ignore_angle:
		var flat := Vector3(to_target.x, 0.0, to_target.z)
		if flat.length_squared() > 0.01:
			var forward: Vector3 = -global_transform.basis.z
			if rad_to_deg(forward.angle_to(flat)) > data.sight_angle * 0.5:
				return false

	# 벽(1)과 닫힌 문(16)이 시야를 가린다. 유리창은 가리지 않는다.
	var query := PhysicsRayQueryParameters3D.create(eye, target, 1 | 16)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func notice_player() -> void:
	var player: Player = get_player()
	if player == null:
		return
	last_seen_position = player.global_position
	change_state(&"Chase")


# --- 이동 ---

func set_move_target(point: Vector3) -> void:
	nav.target_position = point


## 경로를 따라 한 프레임 움직인다. 도착했거나 더 갈 수 없으면 true.
func move_along_path(speed: float) -> bool:
	# 내비게이션 맵이 아직 한 번도 동기화되지 않았으면 기다린다.
	if NavigationServer3D.map_get_iteration_id(nav.get_navigation_map()) == 0:
		return false
	# is_navigation_finished는 다음 경로 지점을 한 번 물어본 뒤에야 갱신된다.
	var next: Vector3 = nav.get_next_path_position()
	if nav.is_navigation_finished():
		return true
	var direction := Vector3(next.x - global_position.x, 0.0, next.z - global_position.z)
	if direction.length_squared() < 0.0001:
		return false
	_desired_velocity = direction.normalized() * speed
	return false


func face_position(point: Vector3, delta: float) -> void:
	var direction := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	if direction.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


## 바로 앞을 막고 있는 부술 수 있는 것(문, 바리케이드)을 찾는다.
func find_blocking_obstacle() -> Node3D:
	var from: Vector3 = global_position + Vector3.UP * 1.0
	var to: Vector3 = from - global_transform.basis.z * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 8)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var node := hit["collider"] as Node3D
	# 열려 있는 문짝처럼 길을 막지 않는 것은 부수지 않는다.
	if node != null and node.is_in_group(&"breakable") and bool(node.call(&"is_blocking")):
		return node
	return null


# --- 피격 ---

func take_hit(damage: float, knockback: Vector3, from_position: Vector3) -> void:
	if health.is_dead():
		return
	_knockback += knockback
	health.take_damage(damage, from_position)
	if health.is_dead():
		return
	if state_name != &"Chase" and state_name != &"Attack":
		last_seen_position = from_position
		change_state(&"Chase")


# --- 소리 ---

func play_voice(stream: AudioStream) -> void:
	if health.is_dead():
		return
	_voice.stream = stream
	_voice.play()


func _update_sounds(delta: float) -> void:
	_groan_timer -= delta
	if _groan_timer <= 0.0:
		_groan_timer = randf_range(groan_interval_min, groan_interval_max)
		if not _voice.playing:
			play_voice(PlaceholderSounds.groan())

	if Vector2(velocity.x, velocity.z).length() > 0.2:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = footstep_interval
			_steps.play()


# --- 내부 ---

func _current_think_interval() -> float:
	return far_think_interval if player_distance() > far_distance else think_interval


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if health.is_dead():
		return
	velocity.x = safe_velocity.x + _knockback.x
	velocity.z = safe_velocity.z + _knockback.z
	move_and_slide()


func _on_noise_emitted(noise_position: Vector3, radius: float) -> void:
	if health.is_dead() or state_name == &"Chase" or state_name == &"Attack":
		return
	# 문을 부수는 중에는 자기가 두드리는 소리에 끌려가지 않는다.
	if state_name == &"Break":
		return
	if global_position.distance_to(noise_position) > radius:
		return
	investigate_position = noise_position
	change_state(&"Investigate")


func _on_died() -> void:
	# 게임에서는 바로 빠진다: 그룹, 충돌, 이동, 회피, 소리. 겉모습만 잠깐 남는다.
	remove_from_group(&"zombies")
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	($CollisionShape3D as CollisionShape3D).set_deferred(&"disabled", true)
	velocity = Vector3.ZERO
	nav.avoidance_enabled = false
	_voice.stop()
	_steps.stop()
	get_tree().create_timer(death_linger, false).timeout.connect(queue_free)
