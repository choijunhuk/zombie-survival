extends Node
## 모든 소음이 지나가는 통로. 좀비는 noise_emitted를 듣는다(M2).

signal noise_emitted(position: Vector3, radius: float)


func emit_noise(position: Vector3, radius: float) -> void:
	if radius <= 0.0:
		return
	noise_emitted.emit(position, radius)
