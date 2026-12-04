extends CanvasLayer
## 일시정지 메뉴. Esc로 열고 닫는다. 열려 있는 동안 게임이 멈춘다.
## 인벤토리가 열려 있으면 Esc는 인벤토리가 먼저 먹으므로 여기까지 오지 않는다.

const MENU_SCENE: String = "res://ui/main_menu.tscn"

@export var button_size: Vector2 = Vector2(260.0, 42.0)
## 뒤 화면을 어둡게 하는 정도.
@export var dim_alpha: float = 0.6

var _root: Control
var _status: Label
var _resume_button: Button


func _ready() -> void:
	layer = 20
	# 게임이 멈춰도 메뉴는 움직여야 한다.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func _exit_tree() -> void:
	# 메뉴가 열린 채로 씬이 바뀌어도 게임이 멈춘 채 남지 않게 한다.
	if is_open():
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	if is_open():
		close()
		get_viewport().set_input_as_handled()
	elif _can_open():
		open()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _root != null and _root.visible


func open() -> void:
	if is_open() or not _can_open():
		return
	_status.text = ""
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus.call_deferred()


func close() -> void:
	if not is_open():
		return
	_root.visible = false
	get_tree().paused = false
	var player: Player = GameState.player
	if player != null and is_instance_valid(player):
		if player.look.look_enabled and not player.look.ui_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func save_game() -> void:
	var saved: bool = SaveManager.save_game()
	_status.text = "저장했다" if saved else "저장하지 못했다"


func load_game() -> void:
	if not SaveManager.has_save():
		_status.text = "저장 파일이 없다"
		return
	if SaveManager.load_game():
		close()
		get_tree().call_group(&"hud", &"show_message", "불러왔다", 2.0)
	else:
		_status.text = "불러오지 못했다"


func go_to_main_menu() -> void:
	_root.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func quit_game() -> void:
	get_tree().quit()


# --- 내부 ---

func _can_open() -> bool:
	if GameState.is_game_over:
		return false
	var inventory_ui: Node = get_tree().get_first_node_in_group(&"inventory_ui")
	if inventory_ui != null and inventory_ui.has_method(&"is_open"):
		return not bool(inventory_ui.call(&"is_open"))
	return true


func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, dim_alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 28)
	panel.add_child(columns)

	var box := VBoxContainer.new()
	columns.add_child(box)
	var title := Label.new()
	title.text = "일시정지"
	title.theme_type_variation = UiTheme.HEADER_LABEL
	box.add_child(title)
	var line := ColorRect.new()
	line.color = UiTheme.COLOR_ACCENT
	line.custom_minimum_size = Vector2(0.0, 2.0)
	box.add_child(line)

	_resume_button = _add_button(box, "ResumeButton", "계속하기", close)
	_add_button(box, "SaveButton", "저장", save_game)
	_add_button(box, "LoadButton", "불러오기", load_game)
	_add_button(box, "MenuButton", "메인 메뉴로", go_to_main_menu)
	_add_button(box, "QuitButton", "종료", quit_game)

	_status = Label.new()
	_status.theme_type_variation = UiTheme.DIM_LABEL
	_status.custom_minimum_size = Vector2(0.0, 22.0)
	box.add_child(_status)

	var divider := ColorRect.new()
	divider.color = UiTheme.COLOR_BORDER_DIM
	divider.custom_minimum_size = Vector2(1.0, 0.0)
	columns.add_child(divider)
	columns.add_child(UiTheme.make_controls_list())


func _add_button(parent: Control, node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = button_size
	button.pressed.connect(action)
	parent.add_child(button)
	return button
