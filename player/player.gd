class_name Player
extends CharacterBody3D
## 1인칭 플레이어의 이동, 스태미나, 이동 소음. 시점 회전은 Head의 player_look.gd가 맡는다.

signal stamina_changed(value: float, max_value: float)
signal move_mode_changed(mode: MoveMode)
## 좀비에게 맞았다. 감염 판정은 InfectionComponent가 이 시그널을 듣고 한다.
signal hit_by_zombie(from_position: Vector3)

enum MoveMode { SNEAK, WALK, SPRINT }

@export_group("Speed")
@export var sneak_speed: float = 1.8
@export var walk_speed: float = 3.5
@export var sprint_speed: float = 6.0
## 목표 속도에 도달하는 가속도(m/s²).
@export var acceleration: float = 25.0

@export_group("Stamina")
@export var max_stamina: float = 100.0
@export var sprint_stamina_per_second: float = 12.0
@export var stamina_regen_per_second: float = 8.0
## 스태미나가 바닥난 뒤 다시 달리려면 이만큼 회복해야 한다.
@export var min_stamina_to_sprint: float = 10.0

@export_group("Noise")
@export var sneak_noise_radius: float = 0.0
@export var walk_noise_radius: float = 3.0
@export var sprint_noise_radius: float = 8.0
## 움직이는 동안 이 간격(초)마다 소음을 낸다.
@export var noise_interval: float = 0.5

@export_group("Start")
## 시작할 때 갖고 있는 아이템의 id. 첫 무기는 자동으로 장착한다.
@export var starting_item_ids: Array[StringName] = [&"baseball_bat"]

var stamina: float = 0.0
var move_mode: MoveMode = MoveMode.WALK
## 피로가 이동 속도에 곱하는 배율.
var speed_multiplier: float = 1.0
## 피로가 공격력에 곱하는 배율.
var damage_multiplier: float = 1.0
## false면 입력을 받지 않는다(수면, 사망).
var controls_enabled: bool = true
var death_reason: String = "사망"

var _exhausted: bool = false
var _noise_timer: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var health: HealthComponent = $HealthComponent
@onready var look: PlayerLook = $Head
@onready var needs: NeedsComponent = $Needs
@onready var infection: InfectionComponent = $Infection
@onready var inventory: InventoryComponent = $Inventory
@onready var equipment: PlayerEquipment = $Equipment
@onready var combat: PlayerCombat = $Combat
@onready var interaction: PlayerInteraction = $Interaction
@onready var sleep: PlayerSleep = $Sleep


func _ready() -> void:
	stamina = max_stamina
	add_to_group(&"player")
	add_to_group(&"persist")
	GameState.player = self
	health.died.connect(_on_died)
	needs.needs_changed.connect(_on_needs_changed)
	_give_starting_items()


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var moving: bool = not input.is_zero_approx()

	_update_move_mode(moving)
	_update_stamina(delta)

	# 몸은 좌우(yaw)로만 돌기 때문에 basis를 곱해도 수평 방향이 유지된다.
	var direction: Vector3 = global_transform.basis * Vector3(input.x, 0.0, input.y)
	var target: Vector3 = direction * get_speed_for(move_mode) * speed_multiplier
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	move_and_slide()
	_update_noise(delta)


func get_speed_for(mode: MoveMode) -> float:
	match mode:
		MoveMode.SNEAK:
			return sneak_speed
		MoveMode.SPRINT:
			return sprint_speed
		_:
			return walk_speed


func get_noise_radius_for(mode: MoveMode) -> float:
	match mode:
		MoveMode.SNEAK:
			return sneak_noise_radius
		MoveMode.SPRINT:
			return sprint_noise_radius
		_:
			return walk_noise_radius


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_moving() -> bool:
	return get_horizontal_speed() > 0.3


## 스태미나가 충분하면 쓰고 true. 모자라면 쓰지 않고 false.
func try_spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	stamina_changed.emit(stamina, max_stamina)
	return true


func take_zombie_hit(damage: float, from_position: Vector3) -> void:
	if health.is_dead():
		return
	var was_invulnerable: bool = health.invulnerable
	health.take_damage(damage, from_position)
	if not was_invulnerable:
		hit_by_zombie.emit(from_position)


## 피해량과 무관하게 죽인다(감염 등).
func die(reason: String) -> void:
	if health.is_dead():
		return
	death_reason = reason
	health.invulnerable = false
	health.take_damage(health.max_health * 10.0)


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	look.set_look_enabled(enabled)


func save() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"pitch": look.get_pitch(),
		"health": health.health,
		"stamina": stamina,
		"needs": needs.save(),
		"infection": infection.save(),
		"inventory": inventory.to_array(),
		"equipment": equipment.save(),
	}


func load_data(data: Dictionary) -> void:
	var p: Array = data.get("position", [0.0, 0.05, 0.0])
	global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	velocity = Vector3.ZERO
	rotation.y = float(data.get("yaw", 0.0))
	look.set_pitch(float(data.get("pitch", 0.0)))
	health.set_health(float(data.get("health", health.max_health)))
	stamina = float(data.get("stamina", max_stamina))
	stamina_changed.emit(stamina, max_stamina)
	needs.load_data(data.get("needs", {}))
	infection.load_data(data.get("infection", {}))
	inventory.load_array(data.get("inventory", []))
	equipment.load_data(data.get("equipment", {}))


func _give_starting_items() -> void:
	for id: StringName in starting_item_ids:
		var item: ItemData = ItemDB.get_item(id)
		if item != null:
			inventory.add_item(item, 1)
	for stack: ItemStack in inventory.stacks:
		if stack.data is WeaponData:
			equipment.set_weapon(stack)
			break


func _update_move_mode(moving: bool) -> void:
	var next: MoveMode = MoveMode.WALK
	if controls_enabled:
		# 살금이 달리기보다 우선한다.
		if Input.is_action_pressed(&"sneak"):
			next = MoveMode.SNEAK
		elif Input.is_action_pressed(&"sprint") and moving and not _exhausted:
			next = MoveMode.SPRINT

	if next != move_mode:
		move_mode = next
		move_mode_changed.emit(move_mode)


func _update_stamina(delta: float) -> void:
	var previous: float = stamina
	if move_mode == MoveMode.SPRINT:
		stamina = maxf(stamina - sprint_stamina_per_second * delta, 0.0)
		if stamina <= 0.0:
			_exhausted = true
	else:
		stamina = minf(stamina + stamina_regen_per_second * delta, max_stamina)
		if stamina >= min_stamina_to_sprint:
			_exhausted = false

	if not is_equal_approx(previous, stamina):
		stamina_changed.emit(stamina, max_stamina)


func _update_noise(delta: float) -> void:
	if not is_moving():
		_noise_timer = 0.0
		return
	_noise_timer -= delta
	if _noise_timer <= 0.0:
		_noise_timer = noise_interval
		NoiseBus.emit_noise(global_position, get_noise_radius_for(move_mode))


func _on_needs_changed() -> void:
	var multiplier: float = needs.get_performance_multiplier()
	speed_multiplier = multiplier
	damage_multiplier = multiplier


func _on_died() -> void:
	set_controls_enabled(false)
	GameState.trigger_game_over(death_reason)
