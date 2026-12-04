class_name WeaponData
extends ItemData
## 무기 정의. 현재 내구도는 ItemStack에 있다.

@export var damage: float = 20.0
## 타격이 닿는 거리(m). 설계서의 range. GDScript 내장 함수 이름과 겹쳐서 reach로 둔다.
@export var reach: float = 1.6
## 전방 부채꼴 각도(도). 좌우 합계.
@export var arc_degrees: float = 90.0
@export var stamina_cost: float = 10.0
@export var noise_radius: float = 6.0
@export var max_durability: float = 50.0
## 맞은 좀비가 밀려나는 초기 속도(m/s).
@export var knockback: float = 4.0
## 다음 공격까지의 시간(초).
@export var cooldown: float = 0.7
@export var is_ranged: bool = false
