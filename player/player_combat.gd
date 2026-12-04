class_name PlayerCombat
extends Node
## 근접 공격과 맨손 밀치기. 전방 부채꼴 안의 좀비에게 피해와 넉백을 준다.

## 공격을 휘둘렀다. hit_count는 맞은 좀비 수.
signal attacked(hit_count: int)
## 무기 내구도가 다 닳았다.
signal weapon_broke(weapon: WeaponData)

@export_group("Unarmed")
@export var push_reach: float = 1.5
@export var push_arc_degrees: float = 90.0
@export var push_knockback: float = 5.0
@export var push_stamina_cost: float = 5.0
@export var push_cooldown: float = 0.6

@export_group("Weapon")
## 타격 한 번에 닳는 내구도.
@export var durability_per_hit: float = 1.0
## 총이 닿는 최대 거리(m).
@export var gun_range: float = 60.0

## 장착한 무기 개체. null이면 맨손이다. PlayerEquipment가 바꾼다.
var equipped_stack: ItemStack = null

var _cooldown_left: float = 0.0

@onready var _player: Player = get_parent() as Player


func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack") and _player.controls_enabled and _player.look.look_enabled:
		try_attack()


func get_active_weapon() -> WeaponData:
	if equipped_stack == null:
		return null
	return equipped_stack.data as WeaponData


func try_attack() -> bool:
	if _cooldown_left > 0.0 or GameState.is_game_over:
		return false
	var active: WeaponData = get_active_weapon()
	if active != null and active.is_ranged:
		return _try_shoot(active as GunData)
	return _try_melee(active)


func _try_melee(active: WeaponData) -> bool:
	var reach: float = active.reach if active != null else push_reach
	var arc: float = active.arc_degrees if active != null else push_arc_degrees
	var cost: float = active.stamina_cost if active != null else push_stamina_cost
	var damage: float = active.damage * _player.damage_multiplier if active != null else 0.0
	var force: float = active.knockback if active != null else push_knockback

	if not _player.try_spend_stamina(cost):
		return false
	_cooldown_left = active.cooldown if active != null else push_cooldown

	var targets: Array[Zombie] = _find_targets(reach, arc)
	for zombie: Zombie in targets:
		zombie.take_hit(damage, _direction_to(zombie) * force, _player.global_position)

	if not targets.is_empty() and active != null:
		NoiseBus.emit_noise(_player.global_position, active.noise_radius)
		_wear_weapon()

	attacked.emit(targets.size())
	return true


func _try_shoot(gun: GunData) -> bool:
	if gun == null:
		return false
	if not _player.inventory.remove_items(gun.ammo_id, 1):
		get_tree().call_group(&"hud", &"show_message", "탄약이 없다", 1.5)
		_cooldown_left = 0.3
		return false
	_cooldown_left = gun.cooldown
	NoiseBus.emit_noise(_player.global_position, gun.noise_radius)

	var camera: Camera3D = _player.look.get_node("Camera3D") as Camera3D
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_transform.basis.z * gun_range
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	var hit_count: int = 0
	if not hit.is_empty():
		var zombie := hit["collider"] as Zombie
		if zombie != null:
			zombie.take_hit(gun.damage, _direction_to(zombie) * gun.knockback, _player.global_position)
			hit_count = 1
	attacked.emit(hit_count)
	return true


func _direction_to(zombie: Zombie) -> Vector3:
	return Vector3(
		zombie.global_position.x - _player.global_position.x,
		0.0,
		zombie.global_position.z - _player.global_position.z
	).normalized()


func _find_targets(reach: float, arc_degrees: float) -> Array[Zombie]:
	var origin: Vector3 = _player.global_position + Vector3.UP * 1.0
	var shape := SphereShape3D.new()
	shape.radius = reach
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, origin)
	params.collision_mask = 4

	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var forward: Vector3 = -_player.global_transform.basis.z
	var half_arc: float = deg_to_rad(arc_degrees * 0.5)
	var targets: Array[Zombie] = []

	for result: Dictionary in space.intersect_shape(params, 16):
		var zombie := result["collider"] as Zombie
		if zombie == null:
			continue
		var to_zombie := Vector3(
			zombie.global_position.x - origin.x, 0.0, zombie.global_position.z - origin.z
		)
		if to_zombie.length() > 0.05 and forward.angle_to(to_zombie) > half_arc:
			continue
		# 벽이나 닫힌 문 너머는 때리지 못한다.
		var ray := PhysicsRayQueryParameters3D.create(
			origin, zombie.global_position + Vector3.UP * 1.0, 1 | 8
		)
		if not space.intersect_ray(ray).is_empty():
			continue
		targets.append(zombie)
	return targets


func _wear_weapon() -> void:
	if equipped_stack == null:
		return
	equipped_stack.durability -= durability_per_hit
	if equipped_stack.durability <= 0.0:
		var broken := equipped_stack.data as WeaponData
		equipped_stack = null
		weapon_broke.emit(broken)
