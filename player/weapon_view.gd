extends Node3D
## 카메라 앞에 보이는 무기 플레이스홀더. 휘두르는 동작, 타격음, 화면 흔들림을 맡는다.

@export var swing_time: float = 0.22
@export var swing_angle_degrees: float = 70.0
@export var shake_amount: float = 0.05

var _rest_rotation: Vector3 = Vector3.ZERO
var _mesh: MeshInstance3D
var _hit_audio: AudioStreamPlayer
var _gun_audio: AudioStreamPlayer
var _combat: PlayerCombat
var _equipment: PlayerEquipment

@onready var _camera: Camera3D = get_parent() as Camera3D


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.36, 0.22)
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, 0.75)
	box.material = material

	_mesh = MeshInstance3D.new()
	_mesh.mesh = box
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.position = Vector3(0.0, 0.0, -0.2)
	add_child(_mesh)

	_hit_audio = AudioStreamPlayer.new()
	_hit_audio.stream = PlaceholderSounds.hit()
	add_child(_hit_audio)
	_gun_audio = AudioStreamPlayer.new()
	_gun_audio.stream = PlaceholderSounds.bang()
	add_child(_gun_audio)

	rotation_degrees = Vector3(20.0, 10.0, 0.0)
	_rest_rotation = rotation

	_combat = owner.get_node("Combat") as PlayerCombat
	_combat.attacked.connect(_on_attacked)
	_equipment = owner.get_node("Equipment") as PlayerEquipment
	_equipment.equipment_changed.connect(_on_equipment_changed)
	_on_equipment_changed()


## 맨손일 때는 무기를 숨긴다.
func _on_equipment_changed() -> void:
	_mesh.visible = _equipment.weapon_stack != null


func _on_attacked(hit_count: int) -> void:
	var active: WeaponData = _combat.get_active_weapon()
	var is_gun: bool = active != null and active.is_ranged

	var swing := create_tween()
	var angle: float = deg_to_rad(15.0 if is_gun else swing_angle_degrees)
	var swung: Vector3 = _rest_rotation + Vector3(angle if is_gun else -angle, 0.0, 0.0)
	swing.tween_property(self, "rotation", swung, swing_time * 0.4)
	swing.tween_property(self, "rotation", _rest_rotation, swing_time * 0.6)

	if is_gun:
		_gun_audio.play()
	elif hit_count > 0:
		_hit_audio.play()
	if hit_count <= 0 and not is_gun:
		return
	var shake := create_tween()
	shake.tween_property(_camera, "h_offset", shake_amount, 0.04)
	shake.tween_property(_camera, "h_offset", -shake_amount, 0.04)
	shake.tween_property(_camera, "h_offset", 0.0, 0.04)
