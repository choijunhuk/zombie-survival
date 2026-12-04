class_name Interactable
extends Node
## 상호작용 대상에 붙이는 컴포넌트. 충돌체의 자식으로 이름을 "Interactable"로 둔다.
## 플레이어가 바라보고 E를 누르면 interacted, F를 누르면 secondary_interacted가 나간다.

signal interacted(player: Player)
signal secondary_interacted(player: Player)

## HUD에 보이는 안내. 예: "E: 문 열기"
@export var prompt: String = ""
## 두 번째 동작의 안내. 비어 있으면 표시하지 않는다.
@export var secondary_prompt: String = ""


func interact(player: Player) -> void:
	interacted.emit(player)


func interact_secondary(player: Player) -> void:
	secondary_interacted.emit(player)


func get_prompt_text() -> String:
	if secondary_prompt.is_empty():
		return prompt
	return "%s\n%s" % [prompt, secondary_prompt]
