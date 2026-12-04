extends Node3D
## 1인칭 무기 뷰모델. 장착한 아이템 id에 맞는 모양을 기본 도형으로 만들고,
## 휘두르기·밀치기·반동·흔들림·교체 동작과 타격음, 화면 흔들림을 맡는다.

@export_group("Placement")
## 손잡이를 쥔 손의 기본 위치(카메라 기준).
@export var rest_position: Vector3 = Vector3(0.33, -0.33, -0.5)

@export_group("Attack")
@export var swing_time: float = 0.34
@export var push_time: float = 0.3
@export var recoil_time: float = 0.24
@export var shake_amount: float = 0.05
@export var miss_volume_db: float = -8.0

@export_group("Motion")
## 가만히 있을 때 숨 쉬듯 떠다니는 크기(m)와 빠르기.
@export var sway_amount: float = 0.004
@export var sway_speed: float = 1.4
## 카메라 걸음 흔들림을 무기가 얼마나 늦게 따라가는지(0이면 화면에 붙어 있다).
@export var bob_scale: float = 0.7
## 시점을 돌릴 때 무기가 뒤처지는 정도(각속도 1rad/s당 라디안)와 한계.
@export var turn_lag: float = 0.02
@export var turn_lag_max_degrees: float = 7.0
@export var turn_lag_smoothing: float = 10.0

@export_group("Switch")
@export var switch_time: float = 0.14
@export var lower_distance: float = 0.32
@export var lower_tilt_degrees: float = 35.0

const WOOD := Color(0.62, 0.44, 0.26)
const TAPE := Color(0.16, 0.14, 0.13)
const STEEL := Color(0.55, 0.56, 0.6)
const IRON := Color(0.13, 0.13, 0.15)
const GUNMETAL := Color(0.2, 0.21, 0.24)
const SKIN := Color(0.82, 0.62, 0.48)
const SLEEVE := Color(0.24, 0.3, 0.26)

## 교체 동작에서 무기를 내린 정도(0~1). 트윈이 바꾼다.
var _lower: float = 0.0
var _shown_id: StringName = &"__none__"
var _model_offset: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _lag: Vector2 = Vector2.ZERO
var _last_yaw: float = 0.0
var _last_pitch: float = 0.0

var _pivot: Node3D
var _anim: Node3D
var _model: Node3D
var _muzzle_flash: MeshInstance3D
var _attack_tween: Tween
var _switch_tween: Tween
var _hit_audio: AudioStreamPlayer
var _gun_audio: AudioStreamPlayer
var _miss_audio: AudioStreamPlayer
var _combat: PlayerCombat
var _equipment: PlayerEquipment
var _effects: CameraEffects

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _head: Node3D = _camera.get_parent() as Node3D
@onready var _body: Node3D = owner as Node3D


func _ready() -> void:
	position = Vector3.ZERO
	_pivot = Node3D.new()
	add_child(_pivot)
	_anim = Node3D.new()
	_pivot.add_child(_anim)

	_hit_audio = _make_audio(PlaceholderSounds.hit())
	_gun_audio = _make_audio(PlaceholderSounds.bang())
	_miss_audio = _make_audio(PlaceholderSounds.whoosh())
	_miss_audio.volume_db = miss_volume_db

	_effects = _camera.get_node_or_null("CameraEffects") as CameraEffects
	_combat = owner.get_node("Combat") as PlayerCombat
	_combat.attacked.connect(_on_attacked)
	_equipment = owner.get_node("Equipment") as PlayerEquipment
	_equipment.equipment_changed.connect(_on_equipment_changed)

	_last_yaw = _body.rotation.y
	_last_pitch = _head.rotation.x
	_rebuild_model()


func _process(delta: float) -> void:
	_time += delta
	_update_turn_lag(delta)

	var offset: Vector3 = rest_position + _model_offset
	# 숨 쉬듯 느리게 떠다닌다.
	offset.x += sin(_time * sway_speed) * sway_amount
	offset.y += sin(_time * sway_speed * 2.0) * sway_amount * 0.6
	if _effects != null:
		var bob: Vector2 = _effects.get_bob_offset()
		offset.x -= bob.x * bob_scale
		offset.y -= bob.y * bob_scale
	offset.x += _lag.x * 0.25
	offset.y += _lag.y * 0.25
	offset.y -= lower_distance * _lower

	_pivot.position = offset
	_pivot.rotation = Vector3(
		_lag.y - deg_to_rad(lower_tilt_degrees) * _lower, _lag.x, _lag.x * 0.5
	)


## 시점 회전 속도를 읽어, 무기가 회전 반대쪽으로 살짝 뒤처지게 한다.
func _update_turn_lag(delta: float) -> void:
	if delta <= 0.0:
		return
	var yaw: float = _body.rotation.y
	var pitch: float = _head.rotation.x
	var yaw_speed: float = wrapf(yaw - _last_yaw, -PI, PI) / delta
	var pitch_speed: float = (pitch - _last_pitch) / delta
	_last_yaw = yaw
	_last_pitch = pitch

	var limit: float = deg_to_rad(turn_lag_max_degrees)
	var target := Vector2(
		clampf(-yaw_speed * turn_lag, -limit, limit),
		clampf(-pitch_speed * turn_lag, -limit, limit)
	)
	_lag = _lag.lerp(target, 1.0 - exp(-turn_lag_smoothing * delta))


func _target_id() -> StringName:
	var stack: ItemStack = _equipment.weapon_stack
	if stack == null or stack.data == null:
		return &""
	return stack.data.id


## 무기가 바뀌면 내렸다가 새 무기를 들어 올린다.
func _on_equipment_changed() -> void:
	if _target_id() == _shown_id:
		return
	if _switch_tween != null:
		_switch_tween.kill()
	_switch_tween = create_tween()
	_switch_tween.tween_property(self, "_lower", 1.0, switch_time * (1.0 - _lower)).set_ease(
		Tween.EASE_IN
	)
	_switch_tween.tween_callback(_rebuild_model)
	_switch_tween.tween_property(self, "_lower", 0.0, switch_time * 1.4).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)


func _on_attacked(hit_count: int) -> void:
	var active: WeaponData = _combat.get_active_weapon()
	var is_gun: bool = active != null and active.is_ranged

	if is_gun:
		_play_recoil()
		_gun_audio.play()
	elif active != null:
		_play_swing()
	else:
		_play_push()

	if not is_gun:
		if hit_count > 0:
			_hit_audio.play()
		else:
			_miss_audio.pitch_scale = randf_range(0.92, 1.08)
			_miss_audio.play()
	if hit_count > 0 or is_gun:
		_shake_camera()


func _shake_camera() -> void:
	if _effects != null:
		_effects.add_shake(shake_amount)
		return
	var shake := create_tween()
	shake.tween_property(_camera, "h_offset", shake_amount, 0.04)
	shake.tween_property(_camera, "h_offset", -shake_amount, 0.04)
	shake.tween_property(_camera, "h_offset", 0.0, 0.04)


func _restart_attack_tween() -> Tween:
	if _attack_tween != null:
		_attack_tween.kill()
	_attack_tween = create_tween()
	return _attack_tween


## 오른쪽 위로 살짝 젖혔다가 왼쪽 아래로 크게 벤다.
func _play_swing() -> void:
	var tween: Tween = _restart_attack_tween()
	_pose(tween, Vector3(0.06, 0.08, 0.05), Vector3(24.0, -22.0, -16.0), swing_time * 0.2, Tween.EASE_OUT)
	_pose(tween, Vector3(-0.3, 0.0, -0.1), Vector3(6.0, 58.0, 30.0), swing_time * 0.25, Tween.EASE_IN)
	_pose(tween, Vector3.ZERO, Vector3.ZERO, swing_time * 0.55, Tween.EASE_IN_OUT)


## 두 손을 앞으로 쭉 내밀었다가 거둔다.
func _play_push() -> void:
	var tween: Tween = _restart_attack_tween()
	_pose(tween, Vector3(0.0, 0.1, -0.3), Vector3(-12.0, 0.0, 0.0), push_time * 0.3, Tween.EASE_OUT)
	_pose(tween, Vector3.ZERO, Vector3.ZERO, push_time * 0.7, Tween.EASE_IN_OUT)


## 총구가 튀어 올랐다가 제자리로 돌아온다.
func _play_recoil() -> void:
	var tween: Tween = _restart_attack_tween()
	_pose(tween, Vector3(0.0, 0.02, 0.07), Vector3(16.0, 0.0, 0.0), recoil_time * 0.15, Tween.EASE_OUT)
	_pose(tween, Vector3.ZERO, Vector3.ZERO, recoil_time * 0.85, Tween.EASE_OUT)
	if _muzzle_flash != null:
		_muzzle_flash.visible = true
		var flash: MeshInstance3D = _muzzle_flash
		get_tree().create_timer(0.06).timeout.connect(_hide_flash.bind(flash))


func _hide_flash(flash: MeshInstance3D) -> void:
	if is_instance_valid(flash):
		flash.visible = false


## 공격 동작의 한 구간. 위치와 회전(도)을 함께 움직인다.
func _pose(
	tween: Tween, target_position: Vector3, target_degrees: Vector3, duration: float,
	ease_type: Tween.EaseType
) -> void:
	var radians := Vector3(
		deg_to_rad(target_degrees.x), deg_to_rad(target_degrees.y), deg_to_rad(target_degrees.z)
	)
	tween.tween_property(_anim, "position", target_position, duration).set_trans(
		Tween.TRANS_QUAD
	).set_ease(ease_type)
	tween.parallel().tween_property(_anim, "rotation", radians, duration).set_trans(
		Tween.TRANS_QUAD
	).set_ease(ease_type)


# --- 모델 만들기 ---


func _rebuild_model() -> void:
	if _model != null:
		_model.queue_free()
	_muzzle_flash = null
	_shown_id = _target_id()
	_model = Node3D.new()
	_anim.add_child(_model)

	match _shown_id:
		&"":
			_build_fists()
		&"pistol":
			_build_pistol()
		&"frying_pan":
			_build_pan()
		&"spiked_bat":
			_build_bat(true)
		_:
			# 모르는 무기는 방망이 모양으로 보여 준다.
			_build_bat(false)


## 손잡이 + 굵어지는 몸통. 원점은 손이 쥐는 자리, 길이는 +Y 방향이다.
func _build_bat(spiked: bool) -> void:
	_model_offset = Vector3.ZERO
	var weapon: Node3D = _add_holder(Vector3(-70.0, 3.0, 8.0))
	var wood: StandardMaterial3D = _material(WOOD, 0.75, 0.0)
	var tape: StandardMaterial3D = _material(TAPE, 0.9, 0.0)

	_add_part(weapon, _cylinder(0.027, 0.027, 0.022), wood, Vector3(0.0, -0.1, 0.0))
	_add_part(weapon, _cylinder(0.017, 0.017, 0.28), tape, Vector3(0.0, 0.05, 0.0))
	_add_part(weapon, _cylinder(0.033, 0.017, 0.24), wood, Vector3(0.0, 0.31, 0.0))
	_add_part(weapon, _cylinder(0.033, 0.033, 0.25), wood, Vector3(0.0, 0.555, 0.0))
	_add_part(weapon, _cylinder(0.024, 0.033, 0.02), wood, Vector3(0.0, 0.69, 0.0))

	if spiked:
		var steel: StandardMaterial3D = _material(STEEL, 0.35, 0.8)
		var heights: Array[float] = [0.47, 0.52, 0.57, 0.61, 0.65]
		for i: int in range(heights.size()):
			# 몸통을 가로지르는 못. 높이마다 방향을 돌려 박는다.
			_add_part(
				weapon, _cylinder(0.003, 0.006, 0.14), steel,
				Vector3(0.0, heights[i], 0.0), Vector3(0.0, i * 67.0, 90.0)
			)

	_add_fist(weapon, Vector3.ZERO, Vector3(0.075, 0.085, 0.085))
	_add_forearm(Vector3(0.0, -0.01, 0.01), Vector3(0.1, -0.14, 0.3))


## 손잡이 + 납작한 원판.
func _build_pan() -> void:
	_model_offset = Vector3(0.0, 0.0, 0.0)
	var weapon: Node3D = _add_holder(Vector3(-58.0, 14.0, -12.0))
	var iron: StandardMaterial3D = _material(IRON, 0.5, 0.6)
	var inner: StandardMaterial3D = _material(IRON.lightened(0.12), 0.4, 0.6)
	var tape: StandardMaterial3D = _material(TAPE, 0.9, 0.0)

	_add_part(weapon, _cylinder(0.014, 0.016, 0.2), tape, Vector3(0.0, 0.0, 0.0))
	_add_part(weapon, _box(Vector3(0.022, 0.1, 0.012)), iron, Vector3(0.0, 0.14, 0.0))
	# 원판은 축을 눕혀서, 넓은 면이 옆을 보게 한다.
	_add_part(
		weapon, _cylinder(0.13, 0.115, 0.04, 20), iron,
		Vector3(0.0, 0.31, 0.0), Vector3(90.0, 0.0, 0.0)
	)
	_add_part(
		weapon, _cylinder(0.115, 0.115, 0.006, 20), inner,
		Vector3(0.0, 0.31, 0.019), Vector3(90.0, 0.0, 0.0)
	)

	_add_fist(weapon, Vector3.ZERO, Vector3(0.075, 0.085, 0.085))
	_add_forearm(Vector3(0.0, -0.01, 0.01), Vector3(0.1, -0.14, 0.3))


## 손잡이 + 슬라이드. 총구는 -Z 방향이다.
func _build_pistol() -> void:
	_model_offset = Vector3(-0.09, 0.1, -0.05)
	var weapon: Node3D = _add_holder(Vector3(3.0, 5.0, 0.0))
	var metal: StandardMaterial3D = _material(GUNMETAL, 0.4, 0.7)
	var dark: StandardMaterial3D = _material(TAPE, 0.8, 0.1)

	_add_part(weapon, _box(Vector3(0.03, 0.036, 0.19)), metal, Vector3(0.0, 0.03, -0.055))
	_add_part(weapon, _box(Vector3(0.026, 0.022, 0.15)), dark, Vector3(0.0, 0.004, -0.06))
	_add_part(weapon, _box(Vector3(0.028, 0.1, 0.042)), dark, Vector3(0.0, -0.045, 0.02), Vector3(14.0, 0.0, 0.0))
	_add_part(weapon, _box(Vector3(0.006, 0.008, 0.008)), dark, Vector3(0.0, 0.052, -0.14))
	_add_part(weapon, _box(Vector3(0.014, 0.008, 0.008)), dark, Vector3(0.0, 0.052, 0.03))
	_add_part(weapon, _cylinder(0.007, 0.007, 0.012), dark, Vector3(0.0, 0.032, -0.153), Vector3(90.0, 0.0, 0.0))

	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.albedo_color = Color(1.0, 0.85, 0.45)
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.035
	flash_mesh.height = 0.07
	flash_mesh.radial_segments = 8
	flash_mesh.rings = 4
	_muzzle_flash = _add_part(weapon, flash_mesh, flash_material, Vector3(0.0, 0.032, -0.19))
	_muzzle_flash.scale = Vector3(1.0, 1.0, 1.8)
	_muzzle_flash.visible = false

	_add_fist(weapon, Vector3(0.0, -0.055, 0.025), Vector3(0.07, 0.085, 0.07))
	_add_forearm(Vector3(0.0, -0.07, 0.04), Vector3(0.08, -0.1, 0.3))


## 맨손. 두 주먹을 화면 아래 양쪽에 둔다.
func _build_fists() -> void:
	_model_offset = Vector3(-0.07, 0.03, 0.04)
	# 왼손은 화면 중심을 기준으로 오른손과 대칭이다.
	var left_x: float = -2.0 * (rest_position.x + _model_offset.x)
	var hands: Node3D = _add_holder(Vector3(-10.0, 0.0, 0.0))
	_add_fist(hands, Vector3.ZERO, Vector3(0.085, 0.09, 0.1))
	_add_fist(hands, Vector3(left_x, 0.0, 0.0), Vector3(0.085, 0.09, 0.1))
	_add_forearm(Vector3(0.0, -0.01, 0.03), Vector3(0.08, -0.12, 0.3))
	_add_forearm(Vector3(left_x, -0.01, 0.03), Vector3(-0.08, -0.12, 0.3))


## 무기 부품을 담는, 기본 자세로 기울인 노드.
func _add_holder(degrees: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.rotation_degrees = degrees
	_model.add_child(holder)
	return holder


func _add_fist(parent: Node3D, at: Vector3, size: Vector3) -> void:
	_add_part(parent, _box(size), _material(SKIN, 0.8, 0.0), at)


## 주먹에서 화면 밖(아래·뒤쪽)으로 뻗는 소매 달린 팔.
func _add_forearm(from: Vector3, direction: Vector3) -> void:
	var length: float = 0.42
	var along: Vector3 = direction.normalized()
	var arm: MeshInstance3D = _add_part(
		_model, _box(Vector3(0.07, 0.07, length)), _material(SLEEVE, 0.9, 0.0),
		from + along * (length * 0.5 + 0.03)
	)
	arm.basis = Basis.looking_at(along)


func _add_part(
	parent: Node3D, mesh: Mesh, material: Material, at: Vector3,
	degrees: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	part.rotation_degrees = degrees
	parent.add_child(part)
	return part


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cylinder(top: float, bottom: float, height: float, segments: int = 12) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _make_audio(stream: AudioStream) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	add_child(audio)
	return audio
