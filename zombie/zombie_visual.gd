class_name ZombieVisual
extends Node3D
## 좀비의 겉모습. 기본 도형으로 사람 모양을 만들고, 부모 Zombie의 속도/상태/체력 신호만 보고 움직인다.
## 메시와 재질은 모든 좀비가 공유하고, 색/피격 번쩍임/사라짐은 인스턴스 유니폼으로 따로 준다.

const SHADER_CODE: String = """
shader_type spatial;
instance uniform vec3 tint : source_color = vec3(0.5, 0.5, 0.5);
instance uniform float flash = 0.0;
instance uniform float dissolve = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.22, 0.15);

void fragment() {
	if (dissolve > 0.0) {
		float n = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (n < dissolve) {
			discard;
		}
	}
	ALBEDO = mix(tint, flash_color, flash);
	EMISSION = flash_color * flash * 0.8;
	ROUGHNESS = 0.95;
}
"""

const HIP_HEIGHT: float = 0.82
const LEG_LENGTH: float = 0.82
const ARM_LENGTH: float = 0.62
const HIP_OFFSET: float = 0.1
## 어깨 위치(Upper 기준).
const SHOULDER: Vector3 = Vector3(0.27, 0.56, 0.0)
const SHIRT_COLORS: Array[Color] = [
	Color(0.42, 0.2, 0.18), Color(0.2, 0.28, 0.4), Color(0.4, 0.38, 0.3),
	Color(0.25, 0.33, 0.24), Color(0.45, 0.42, 0.44), Color(0.3, 0.22, 0.34),
]
const PANTS_COLORS: Array[Color] = [
	Color(0.14, 0.16, 0.24), Color(0.2, 0.17, 0.13), Color(0.12, 0.12, 0.13), Color(0.22, 0.24, 0.2),
]

@export_group("Variation")
## 키 배율의 흔들림 폭(±).
@export var height_variation: float = 0.08
@export var skin_color: Color = Color(0.47, 0.56, 0.4)
@export var tint_variation: float = 0.12

@export_group("Walk")
## 이 속도(m/s)에서 팔다리 흔들림이 최대가 된다.
@export var walk_reference_speed: float = 1.2
## 1m 움직일 때 걸음 위상이 도는 양(rad).
@export var stride_rate: float = 5.2
@export var leg_swing: float = 0.55
@export var arm_swing: float = 0.3
## 몸이 좌우로 기우뚱하는 각(rad).
@export var body_sway: float = 0.09
@export var body_bob: float = 0.035
## 평소 구부정한 정도(rad).
@export var slouch: float = 0.14

@export_group("Pose")
## 쫓을 때 팔을 앞으로 드는 각(rad).
@export var arm_raise_angle: float = 1.15
@export var arm_raise_speed: float = 3.0
@export var chase_lean: float = 0.16
@export var breath_rate: float = 1.7
@export var breath_amount: float = 0.03

@export_group("Reactions")
@export var lunge_duration: float = 0.35
@export var lunge_lean: float = 0.45
@export var lunge_reach: float = 0.22
@export var flash_duration: float = 0.18
@export var stagger_duration: float = 0.35
@export var stagger_angle: float = 0.3

@export_group("Death")
## 쓰러지는 데 걸리는 시간(초). 남은 시간 동안 가라앉으며 사라진다.
@export var fall_duration: float = 0.45
@export var sink_depth: float = 0.35

@export_group("LOD")
## 이보다 멀면 한 프레임 걸러 한 번만 갱신한다.
@export var half_rate_distance: float = 18.0
@export var lod_check_interval: float = 0.5

static var _material: ShaderMaterial = null
static var _torso_mesh: BoxMesh = null
static var _head_mesh: BoxMesh = null
static var _eyes_mesh: BoxMesh = null
static var _arm_mesh: BoxMesh = null
static var _leg_mesh: BoxMesh = null

var _zombie: Zombie = null
var _rig: Node3D = null
var _upper: Node3D = null
var _torso: MeshInstance3D = null
var _head: MeshInstance3D = null
var _arm_left: MeshInstance3D = null
var _arm_right: MeshInstance3D = null
var _leg_left: MeshInstance3D = null
var _leg_right: MeshInstance3D = null
var _parts: Array[MeshInstance3D] = []

var _phase: float = 0.0
var _time: float = 0.0
var _move: float = 0.0
var _raise: float = 0.0
var _raise_target: float = 0.08
var _lunge: float = 0.0
var _flash: float = 0.0
var _stagger: float = 0.0
var _stagger_side: float = 1.0
var _dead: bool = false
var _death_time: float = 0.0
var _death_linger: float = 1.0
var _far: bool = false
var _half_rate: bool = false
var _skip_frame: bool = false
var _skipped_delta: float = 0.0
var _lod_timer: float = 0.0
# 좀비마다 다른 버릇.
var _limp: float = 1.0
var _arm_bias: float = 1.0
var _head_tilt: float = 0.0


func _ready() -> void:
	_zombie = get_parent() as Zombie
	_ensure_shared_resources()
	_build()
	_randomize_look()
	if _zombie == null:
		set_process(false)
		return
	_zombie.state_changed.connect(_on_state_changed)
	_zombie.struck.connect(_on_struck)
	var health := _zombie.get_node("HealthComponent") as HealthComponent
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_time = randf() * 10.0
	_phase = randf() * TAU
	_lod_timer = randf() * lod_check_interval
	_animate(0.0)


func _process(delta: float) -> void:
	if _dead:
		_update_death(delta)
		return
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = lod_check_interval
		var distance: float = _zombie.player_distance()
		_far = distance > _zombie.far_distance
		_half_rate = distance > half_rate_distance
	# 멀면 멈춘다(설계 7장). 번쩍임이 남아 있으면 그것만 마저 끝낸다.
	if _far and _flash <= 0.0:
		return
	if _half_rate:
		_skip_frame = not _skip_frame
		if _skip_frame:
			_skipped_delta = delta
			return
		delta += _skipped_delta
		_skipped_delta = 0.0
	_animate(delta)


# --- 만들기 ---

static func _ensure_shared_resources() -> void:
	if _material != null:
		return
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	_torso_mesh = _box(Vector3(0.42, 0.6, 0.22))
	_head_mesh = _box(Vector3(0.24, 0.26, 0.24))
	_eyes_mesh = _box(Vector3(0.17, 0.05, 0.02))
	_arm_mesh = _box(Vector3(0.11, ARM_LENGTH, 0.11))
	_leg_mesh = _box(Vector3(0.15, LEG_LENGTH, 0.16))


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _material
	return mesh


func _build() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_upper = Node3D.new()
	_upper.name = "Upper"
	_upper.position = Vector3(0.0, HIP_HEIGHT, 0.0)
	_rig.add_child(_upper)

	_torso = _add_part(_upper, _torso_mesh, Vector3(0.0, 0.3, 0.0))
	# 그림자는 몸통만 드리운다.
	_torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_head = _add_part(_upper, _head_mesh, Vector3(0.0, 0.75, -0.02))
	var eyes: MeshInstance3D = _add_part(_head, _eyes_mesh, Vector3(0.0, 0.03, -0.125))
	eyes.set_instance_shader_parameter(&"tint", Color(0.05, 0.01, 0.01))
	_arm_left = _add_part(_upper, _arm_mesh, Vector3.ZERO)
	_arm_right = _add_part(_upper, _arm_mesh, Vector3.ZERO)
	_leg_left = _add_part(_rig, _leg_mesh, Vector3.ZERO)
	_leg_right = _add_part(_rig, _leg_mesh, Vector3.ZERO)


func _add_part(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	_parts.append(part)
	return part


func _randomize_look() -> void:
	scale = Vector3.ONE * (1.0 + randf_range(-height_variation, height_variation))
	var skin: Color = _vary(skin_color)
	var shirt: Color = _vary(SHIRT_COLORS[randi() % SHIRT_COLORS.size()])
	var pants: Color = _vary(PANTS_COLORS[randi() % PANTS_COLORS.size()])
	_head.set_instance_shader_parameter(&"tint", skin)
	_arm_left.set_instance_shader_parameter(&"tint", skin)
	_arm_right.set_instance_shader_parameter(&"tint", skin)
	_torso.set_instance_shader_parameter(&"tint", shirt)
	_leg_left.set_instance_shader_parameter(&"tint", pants)
	_leg_right.set_instance_shader_parameter(&"tint", pants)
	_limp = randf_range(0.45, 1.0)
	_arm_bias = randf_range(0.75, 1.1)
	_head_tilt = randf_range(-0.25, 0.25)
	_stagger_side = 1.0 if randf() < 0.5 else -1.0


func _vary(color: Color) -> Color:
	var value: float = 1.0 + randf_range(-tint_variation, tint_variation)
	var shift: float = randf_range(-tint_variation, tint_variation) * 0.25
	return Color(
		clampf(color.r * value + shift, 0.0, 1.0),
		clampf(color.g * value, 0.0, 1.0),
		clampf(color.b * value - shift, 0.0, 1.0)
	)


# --- 움직임 ---

func _animate(delta: float) -> void:
	var velocity: Vector3 = _zombie.velocity
	var speed: float = sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
	var move_target: float = minf(speed / walk_reference_speed, 1.4)
	_move = lerpf(_move, move_target, minf(delta * 8.0, 1.0))
	_phase += speed * stride_rate * delta
	_time += delta
	_raise = move_toward(_raise, _raise_target, arm_raise_speed * delta)
	if _lunge > 0.0:
		_lunge = maxf(_lunge - delta / lunge_duration, 0.0)
	if _stagger > 0.0:
		_stagger = maxf(_stagger - delta / stagger_duration, 0.0)
	if _flash > 0.0:
		_flash = maxf(_flash - delta / flash_duration, 0.0)
		_set_all(&"flash", _flash)

	var step: float = sin(_phase)
	var breath: float = sin(_time * breath_rate)
	var lunge: float = sin(_lunge * PI)
	var stagger: float = _stagger * _stagger

	# 온몸: 좌우 기우뚱, 위아래 출렁임, 피격 시 뒤로 젖혀짐, 타격 시 앞으로 내지름.
	_rig.transform = Transform3D(
		Basis.from_euler(Vector3(
			stagger * stagger_angle,
			stagger * 0.25 * _stagger_side,
			step * body_sway * _move + sin(_time * 0.8) * 0.015
		)),
		Vector3(0.0, absf(cos(_phase)) * body_bob * _move, stagger * 0.1 - lunge * lunge_reach)
	)
	# 상체: 구부정하게 숙이고, 쫓을 때와 타격할 때 더 숙인다.
	_upper.rotation = Vector3(
		-(slouch + chase_lean * _raise + lunge * lunge_lean) + breath * breath_amount * 0.4,
		step * 0.12 * _move,
		-step * body_sway * 0.5 * _move
	)
	_torso.scale = Vector3(1.0, 1.0, 1.0 + breath * breath_amount)
	_head.rotation = Vector3(
		0.2 - _raise * 0.25 + breath * breath_amount,
		0.0,
		_head_tilt + sin(_time * 0.6) * 0.06
	)

	var raise: float = _raise * arm_raise_angle + lunge * 0.5
	var arm_step: float = step * arm_swing * _move * (1.0 - _raise * 0.6)
	var sag: float = breath * breath_amount
	_pose_limb(_arm_left, Vector3(-SHOULDER.x, SHOULDER.y, 0.0), raise * _arm_bias + arm_step + sag, -0.1, ARM_LENGTH)
	_pose_limb(_arm_right, SHOULDER, raise * (1.85 - _arm_bias) - arm_step - sag, 0.1, ARM_LENGTH)
	var leg_step: float = step * leg_swing * _move
	_pose_limb(_leg_left, Vector3(-HIP_OFFSET, HIP_HEIGHT, 0.0), -leg_step, 0.0, LEG_LENGTH)
	_pose_limb(_leg_right, Vector3(HIP_OFFSET, HIP_HEIGHT, 0.0), leg_step * _limp, 0.0, LEG_LENGTH)


## 관절(pivot)을 축으로 팔다리를 돌린다. 양의 angle_x가 앞(-Z)으로 드는 방향이다.
func _pose_limb(limb: MeshInstance3D, pivot: Vector3, angle_x: float, angle_z: float, length: float) -> void:
	var limb_basis: Basis = Basis.from_euler(Vector3(angle_x, 0.0, angle_z))
	limb.transform = Transform3D(limb_basis, pivot - limb_basis.y * (length * 0.5))


func _update_death(delta: float) -> void:
	_death_time += delta
	var fall: float = clampf(_death_time / fall_duration, 0.0, 1.0)
	var sink_time: float = maxf(_death_linger - fall_duration, 0.05)
	var sink: float = clampf((_death_time - fall_duration) / sink_time, 0.0, 1.0)
	# 뒤로 넘어간 뒤 바닥으로 가라앉으며 흩어진다.
	_rig.transform = Transform3D(
		Basis.from_euler(Vector3(fall * fall * PI * 0.5, 0.0, _stagger_side * fall * 0.2)),
		Vector3(0.0, 0.12 * fall - sink * sink_depth, 0.0)
	)
	_upper.rotation = Vector3(-slouch * (1.0 - fall), 0.0, 0.0)
	var flop: float = fall * 0.9
	_pose_limb(_arm_left, Vector3(-SHOULDER.x, SHOULDER.y, 0.0), _raise * arm_raise_angle * (1.0 - fall), -0.1 - flop, ARM_LENGTH)
	_pose_limb(_arm_right, SHOULDER, _raise * arm_raise_angle * (1.0 - fall), 0.1 + flop, ARM_LENGTH)
	if _flash > 0.0:
		_flash = maxf(_flash - delta / flash_duration, 0.0)
		_set_all(&"flash", _flash)
	if sink > 0.0:
		_set_all(&"dissolve", sink)
	if _death_time >= _death_linger:
		set_process(false)


func _set_all(parameter: StringName, value: float) -> void:
	for part: MeshInstance3D in _parts:
		part.set_instance_shader_parameter(parameter, value)


# --- 신호 ---

func _on_state_changed(new_state: StringName) -> void:
	match new_state:
		&"Chase", &"Attack":
			_raise_target = 1.0
		&"Break":
			_raise_target = 0.85
		&"Investigate":
			_raise_target = 0.25
		_:
			_raise_target = 0.08


func _on_struck() -> void:
	_lunge = 1.0


func _on_damaged(_amount: float, _from_position: Vector3) -> void:
	_flash = 1.0
	_stagger = 1.0
	_stagger_side = -_stagger_side
	_set_all(&"flash", _flash)


func _on_died() -> void:
	_dead = true
	_death_time = 0.0
	_death_linger = _zombie.death_linger
	_flash = 1.0
	_set_all(&"flash", _flash)
