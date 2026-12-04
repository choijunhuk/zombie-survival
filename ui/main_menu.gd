class_name MainMenu
extends Control
## 메인 메뉴(M8). 새 게임, 이어하기, 종료. 화면은 코드로 만든다.

const GAME_SCENE: String = "res://main.tscn"

var new_game_button: Button
var continue_button: Button
var quit_button: Button


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# 게임 오버나 일시정지 상태에서 돌아왔을 수 있다.
	get_tree().paused = false
	_build()
	refresh()


## 세이브 유무에 맞춰 이어하기 버튼을 켜고 끈다.
func refresh() -> void:
	continue_button.disabled = not is_continue_available()


func is_continue_available() -> bool:
	var save_manager: Node = _find_save_manager()
	if save_manager == null or not save_manager.has_method(&"has_save"):
		return false
	return bool(save_manager.call(&"has_save"))


func start_new_game() -> void:
	var save_manager: Node = _find_save_manager()
	if save_manager != null and save_manager.has_method(&"start_game"):
		save_manager.call(&"start_game", false)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)


func continue_game() -> void:
	if not is_continue_available():
		return
	var save_manager: Node = _find_save_manager()
	if save_manager.has_method(&"start_game"):
		save_manager.call(&"start_game", true)


func quit_game() -> void:
	get_tree().quit()


## SaveManager 오토로드가 아직 없을 수도 있어서 이름으로 찾는다.
func _find_save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")


func _build() -> void:
	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color(0.06, 0.07, 0.08)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override(&"separation", 14)
	center.add_child(box)

	var title := Label.new()
	title.name = "Title"
	title.text = "좀비 서바이벌"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 56)
	box.add_child(title)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 30.0)
	box.add_child(gap)

	new_game_button = _add_button(box, "NewGameButton", "새 게임", start_new_game)
	continue_button = _add_button(box, "ContinueButton", "이어하기", continue_game)
	quit_button = _add_button(box, "QuitButton", "종료", quit_game)
	new_game_button.grab_focus.call_deferred()


func _add_button(parent: Control, node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(280.0, 48.0)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
