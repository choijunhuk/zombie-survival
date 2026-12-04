class_name MainMenu
extends Control
## 메인 메뉴(M8). 새 게임, 이어하기, 종료. 화면은 코드로 만든다.

const GAME_SCENE: String = "res://main.tscn"

@export var button_size: Vector2 = Vector2(300.0, 46.0)
## 메뉴와 조작 안내 사이 간격(px).
@export var column_gap: int = 90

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
	background.color = Color(0.045, 0.05, 0.05)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	add_child(_make_glow())

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var columns := HBoxContainer.new()
	columns.name = "Columns"
	columns.add_theme_constant_override(&"separation", column_gap)
	center.add_child(columns)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override(&"separation", 12)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(box)

	var title := Label.new()
	title.name = "Title"
	title.text = "좀비 서바이벌"
	title.add_theme_font_size_override(&"font_size", UiTheme.FONT_TITLE)
	title.add_theme_color_override(&"font_color", Color(0.9, 0.87, 0.8))
	box.add_child(title)

	var line := ColorRect.new()
	line.color = UiTheme.COLOR_ACCENT
	line.custom_minimum_size = Vector2(0.0, 3.0)
	box.add_child(line)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = "먹고, 숨고, 막아라. 하루라도 더 버텨라."
	subtitle.theme_type_variation = UiTheme.DIM_LABEL
	subtitle.add_theme_font_size_override(&"font_size", UiTheme.FONT_NORMAL)
	box.add_child(subtitle)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 26.0)
	box.add_child(gap)

	new_game_button = _add_button(box, "NewGameButton", "새 게임", start_new_game)
	continue_button = _add_button(box, "ContinueButton", "이어하기", continue_game)
	quit_button = _add_button(box, "QuitButton", "종료", quit_game)
	new_game_button.grab_focus.call_deferred()

	var controls_panel := PanelContainer.new()
	controls_panel.name = "Controls"
	controls_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls_panel.add_child(UiTheme.make_controls_list())
	columns.add_child(controls_panel)


## 화면 가운데가 아주 옅게 붉은, 가장자리가 어두운 배경.
func _make_glow() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.2, 0.07, 0.06, 0.55))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.55)
	texture.fill_to = Vector2(1.0, 0.55)
	texture.width = 128
	texture.height = 128
	var glow := TextureRect.new()
	glow.name = "Glow"
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return glow


func _add_button(parent: Control, node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = button_size
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(action)
	parent.add_child(button)
	return button
