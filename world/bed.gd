class_name Bed
extends StaticBody3D
## 침대. E를 누르면 잔다.

@export var box_size: Vector3 = Vector3(1.0, 0.5, 2.0)
@export var color: Color = Color(0.35, 0.4, 0.65)


func _ready() -> void:
	collision_layer = 1 | 8
	collision_mask = 0

	var shape := BoxShape3D.new()
	shape.size = box_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	add_child(collision)

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.position = collision.position
	add_child(mesh_instance)

	var interactable := Interactable.new()
	interactable.name = "Interactable"
	interactable.prompt = "E: 잠자기"
	interactable.interacted.connect(_on_interacted)
	add_child(interactable)


func _on_interacted(player: Player) -> void:
	player.sleep.try_sleep()
