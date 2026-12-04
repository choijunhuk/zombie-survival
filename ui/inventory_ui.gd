extends CanvasLayer
## 인벤토리와 루팅 UI. 왼쪽이 플레이어, 오른쪽이 컨테이너다.
## 열려 있어도 게임은 멈추지 않는다. 열려 있는 동안 커서가 풀리고 시점은 돌지 않는다.

## 컨테이너에서 이만큼 멀어지면 자동으로 닫는다(m).
@export var max_container_distance: float = 3.0

var _root: Control
var _player_list: VBoxContainer
var _container_list: VBoxContainer
var _container_column: Control
var _container_title: Label
var _weight_label: Label
var _craft_column: Control
var _craft_list: VBoxContainer
var _container: LootContainer = null


func _ready() -> void:
	add_to_group(&"inventory_ui")
	layer = 10
	_build()
	_root.visible = false


func _input(event: InputEvent) -> void:
	if GameState.is_game_over:
		return
	# 버튼이 Tab을 포커스 이동으로 먹기 전에 여기서 처리한다.
	if event.is_action_pressed(&"inventory"):
		toggle_inventory()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not is_open() or _container == null:
		return
	var player: Player = GameState.player
	if player == null or not is_instance_valid(_container):
		close()
	elif player.global_position.distance_to(_container.global_position) > max_container_distance:
		close()


func is_open() -> bool:
	return _root.visible


func toggle_inventory() -> void:
	if is_open():
		close()
	else:
		_open(null)


func open_container(container: LootContainer) -> void:
	_open(container)


func close() -> void:
	if not is_open():
		return
	_set_container(null)
	_root.visible = false
	var player: Player = GameState.player
	if player != null and is_instance_valid(player):
		player.look.ui_open = false
		if player.look.look_enabled:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## 컨테이너의 stack을 플레이어에게 옮긴다. 옮긴 개수를 돌려준다.
func move_to_player(stack: ItemStack) -> int:
	var player: Player = GameState.player
	if _container == null or player == null:
		return 0
	var moved: int = _container.inventory.transfer_to(stack, player.inventory)
	if moved == 0:
		get_tree().call_group(&"hud", &"show_message", "더 담을 수 없다", 2.0)
	return moved


func move_to_container(stack: ItemStack) -> int:
	var player: Player = GameState.player
	if _container == null or player == null:
		return 0
	return player.inventory.transfer_to(stack, _container.inventory)


func use_item(stack: ItemStack) -> bool:
	var player: Player = GameState.player
	if player == null:
		return false
	return player.equipment.use_item(stack)


func craft(recipe: RecipeData) -> bool:
	var player: Player = GameState.player
	if player == null or recipe == null:
		return false
	var crafted: bool = recipe.craft(player.inventory)
	if not crafted:
		get_tree().call_group(&"hud", &"show_message", "재료나 도구가 부족하다", 2.0)
	return crafted


# --- 내부 ---

func _open(container: LootContainer) -> void:
	var player: Player = GameState.player
	if player == null or not player.controls_enabled:
		return
	_set_container(container)
	if not player.inventory.changed.is_connected(_refresh):
		player.inventory.changed.connect(_refresh)
	if not player.equipment.equipment_changed.is_connected(_refresh):
		player.equipment.equipment_changed.connect(_refresh)
	_root.visible = true
	player.look.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func _set_container(container: LootContainer) -> void:
	if _container != null and is_instance_valid(_container):
		if _container.inventory.changed.is_connected(_refresh):
			_container.inventory.changed.disconnect(_refresh)
	_container = container
	if _container != null:
		_container.inventory.changed.connect(_refresh)


func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980.0, 460.0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	column.add_child(columns)

	var player_column: VBoxContainer = _add_column(columns, "소지품")
	_weight_label = Label.new()
	player_column.add_child(_weight_label)
	player_column.move_child(_weight_label, 1)
	_player_list = _add_list(player_column)

	_craft_column = _add_column(columns, "제작")
	_craft_list = _add_list(_craft_column)

	_container_column = _add_column(columns, "")
	_container_title = _container_column.get_child(0) as Label
	_container_list = _add_list(_container_column)

	var hint := Label.new()
	hint.text = "좌클릭: 옮기기 · 우클릭: 사용/장착 · Tab: 닫기"
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	column.add_child(hint)


func _add_column(parent: Control, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 22)
	column.add_child(label)
	return column


func _add_list(column: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(290.0, 330.0)
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _refresh() -> void:
	if not is_open():
		return
	var player: Player = GameState.player
	if player == null:
		return
	_weight_label.text = "%.1f / %.1f kg" % [
		player.inventory.get_total_weight(), player.inventory.get_capacity()
	]
	_fill(_player_list, player.inventory, true)
	_fill_recipes(player)

	_container_column.visible = _container != null
	if _container != null:
		_container_title.text = _container.display_name
		_fill(_container_list, _container.inventory, false)


func _fill(list: VBoxContainer, inventory: InventoryComponent, player_side: bool) -> void:
	for child: Node in list.get_children():
		child.queue_free()
	var player: Player = GameState.player
	for stack: ItemStack in inventory.stacks:
		var button := Button.new()
		button.text = _describe(stack, player_side and player.equipment.is_equipped(stack))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_row_pressed.bind(stack, player_side))
		button.gui_input.connect(_on_row_gui_input.bind(stack, player_side))
		list.add_child(button)


func _fill_recipes(player: Player) -> void:
	for child: Node in _craft_list.get_children():
		child.queue_free()
	var recipes: Array[RecipeData] = RecipeDB.get_all()
	_craft_column.visible = not recipes.is_empty()
	for recipe: RecipeData in recipes:
		var button := Button.new()
		button.text = recipe.describe()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.disabled = not recipe.can_craft(player.inventory)
		button.pressed.connect(craft.bind(recipe))
		_craft_list.add_child(button)


func _describe(stack: ItemStack, equipped: bool) -> String:
	var text: String = stack.data.display_name
	if stack.count > 1:
		text += " x%d" % stack.count
	text += "  %.1fkg" % stack.get_weight()
	var weapon := stack.data as WeaponData
	if weapon != null and not weapon.is_ranged:
		text += "  내구도 %d/%d" % [ceili(stack.durability), roundi(weapon.max_durability)]
	if equipped:
		text += "  [장착]"
	return text


func _on_row_pressed(stack: ItemStack, player_side: bool) -> void:
	if player_side:
		move_to_container(stack)
	else:
		move_to_player(stack)


func _on_row_gui_input(event: InputEvent, stack: ItemStack, player_side: bool) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
		return
	if player_side:
		use_item(stack)
