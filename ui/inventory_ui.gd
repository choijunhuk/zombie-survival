extends CanvasLayer
## 인벤토리와 루팅 UI. 왼쪽이 플레이어, 오른쪽이 컨테이너다.
## 열려 있어도 게임은 멈추지 않는다. 열려 있는 동안 커서가 풀리고 시점은 돌지 않는다.

const DEFAULT_HINT: String = "좌클릭: 옮기기 · 우클릭: 사용/장착 · Tab 또는 Esc: 닫기"
const TYPE_NAMES: Dictionary[ItemData.Type, String] = {
	ItemData.Type.FOOD: "음식",
	ItemData.Type.DRINK: "음료",
	ItemData.Type.WEAPON: "무기",
	ItemData.Type.TOOL: "도구",
	ItemData.Type.MATERIAL: "재료",
	ItemData.Type.BAG: "가방",
}
const TYPE_COLORS: Dictionary[ItemData.Type, Color] = {
	ItemData.Type.FOOD: Color(0.74, 0.47, 0.22),
	ItemData.Type.DRINK: Color(0.32, 0.55, 0.7),
	ItemData.Type.WEAPON: Color(0.7, 0.2, 0.17),
	ItemData.Type.TOOL: Color(0.62, 0.62, 0.56),
	ItemData.Type.MATERIAL: Color(0.52, 0.43, 0.3),
	ItemData.Type.BAG: Color(0.45, 0.6, 0.4),
}

## 컨테이너에서 이만큼 멀어지면 자동으로 닫는다(m).
@export var max_container_distance: float = 3.0
@export var panel_size: Vector2 = Vector2(1040.0, 520.0)
@export var row_height: float = 30.0
@export var recipe_row_height: float = 52.0
## 무게가 한도의 이 비율을 넘으면 무게 막대가 경고색이 된다.
@export var heavy_ratio: float = 0.9
## 내구도가 이 비율 아래면 경고색으로 적는다.
@export var worn_ratio: float = 0.25

var _root: Control
var _weight_bar: ProgressBar
var _weight_fill: StyleBoxFlat
var _detail: Label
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

	# 게임은 계속 돌아가므로 뒤를 살짝만 어둡게 한다.
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

	var column := VBoxContainer.new()
	panel.add_child(column)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override(&"separation", UiTheme.PANEL_MARGIN)
	column.add_child(columns)

	var player_column: VBoxContainer = _add_column(columns, "소지품", 1.25)
	var header := player_column.get_child(0) as HBoxContainer
	_weight_label = Label.new()
	_weight_label.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_weight_label)
	_weight_bar = ProgressBar.new()
	_weight_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_weight_bar.show_percentage = false
	_weight_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weight_fill = UiTheme.make_box(UiTheme.COLOR_GOOD, Color.TRANSPARENT, 0, 0, 2)
	_weight_bar.add_theme_stylebox_override(&"fill", _weight_fill)
	player_column.add_child(_weight_bar)
	_player_list = _add_list(player_column)

	_craft_column = _add_column(columns, "제작", 1.0)
	_craft_list = _add_list(_craft_column)

	_container_column = _add_column(columns, "", 1.0)
	_container_title = (_container_column.get_child(0) as HBoxContainer).get_child(0) as Label
	_container_list = _add_list(_container_column)

	column.add_child(HSeparator.new())
	_detail = Label.new()
	_detail.text = DEFAULT_HINT
	_detail.theme_type_variation = UiTheme.DIM_LABEL
	_detail.clip_text = true
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_detail)


## 제목 줄(HBox)이 첫 자식인 세로 칸을 만든다.
func _add_column(parent: Control, title: String, stretch: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = stretch
	parent.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var label := Label.new()
	label.text = title
	label.theme_type_variation = UiTheme.HEADER_LABEL
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	return column


func _add_list(column: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 3)
	scroll.add_child(list)
	return list


func _refresh() -> void:
	if not is_open():
		return
	var player: Player = GameState.player
	if player == null:
		return
	var weight: float = player.inventory.get_total_weight()
	var capacity: float = player.inventory.get_capacity()
	_weight_label.text = "%.1f / %.1f kg" % [weight, capacity]
	_weight_bar.max_value = maxf(capacity, 0.01)
	_weight_bar.value = weight
	var heavy: bool = weight >= capacity * heavy_ratio
	_weight_fill.bg_color = UiTheme.COLOR_WARNING if heavy else UiTheme.COLOR_GOOD
	_weight_label.modulate = Color(1.0, 0.6, 0.5) if heavy else Color.WHITE
	_detail.text = DEFAULT_HINT
	_fill(_player_list, player.inventory, true)
	_fill_recipes(player)

	_container_column.visible = _container != null
	if _container != null:
		_container_title.text = _container.display_name
		_fill(_container_list, _container.inventory, false)


func _clear(list: VBoxContainer) -> void:
	for child: Node in list.get_children():
		# 눌린 버튼이 자기 신호 처리 중일 수 있어서 떼지 않고 숨긴 뒤 지운다.
		(child as Control).visible = false
		child.queue_free()


## 종류별로 묶어서 줄을 만든다. 종류가 바뀔 때마다 작은 머리글을 넣는다.
func _fill(list: VBoxContainer, inventory: InventoryComponent, player_side: bool) -> void:
	_clear(list)
	var player: Player = GameState.player
	var stacks: Array[ItemStack] = []
	for stack: ItemStack in inventory.stacks:
		if stack != null and stack.data != null:
			stacks.append(stack)
	if stacks.is_empty():
		list.add_child(_make_note("비어 있다"))
		return
	var last_type: int = -1
	for type: ItemData.Type in TYPE_NAMES:
		for stack: ItemStack in stacks:
			if stack.data.type != type:
				continue
			if last_type != int(type):
				last_type = int(type)
				var group := _make_note(TYPE_NAMES[type])
				group.add_theme_color_override(&"font_color", TYPE_COLORS[type].lightened(0.25))
				list.add_child(group)
			var equipped: bool = player_side and player.equipment.is_equipped(stack)
			list.add_child(_make_row(stack, player_side, equipped))


func _make_note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = UiTheme.DIM_LABEL
	return label


func _make_row(stack: ItemStack, player_side: bool, equipped: bool) -> Button:
	var button := Button.new()
	button.theme_type_variation = UiTheme.ROW_BUTTON
	button.custom_minimum_size = Vector2(0.0, row_height)
	button.focus_mode = Control.FOCUS_NONE
	button.clip_contents = true
	# 줄 전체 설명. 접근성 도구와 테스트에서 글자로 읽을 수 있게 남겨 둔다.
	button.tooltip_text = "%s\n%s" % [_describe(stack, equipped), _describe_actions(stack, player_side, equipped)]
	button.pressed.connect(_on_row_pressed.bind(stack, player_side))
	button.gui_input.connect(_on_row_gui_input.bind(stack, player_side))
	button.mouse_entered.connect(_show_detail.bind(_describe_detail(stack, player_side, equipped)))
	button.mouse_exited.connect(_show_detail.bind(DEFAULT_HINT))

	var row: HBoxContainer = _add_row_content(button)
	var tint := ColorRect.new()
	tint.color = TYPE_COLORS.get(stack.data.type, UiTheme.COLOR_BORDER)
	tint.custom_minimum_size = Vector2(4.0, 0.0)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tint)
	var name_label: Label = _add_cell(row, stack.data.display_name, UiTheme.COLOR_TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	if equipped:
		name_label.add_theme_color_override(&"font_color", Color(1.0, 0.9, 0.7))
		_add_cell(row, "장착 중", UiTheme.COLOR_GOOD, UiTheme.FONT_SMALL)
	var weapon := stack.data as WeaponData
	if weapon != null and not weapon.is_ranged and weapon.max_durability > 0.0:
		var worn: bool = stack.durability / weapon.max_durability < worn_ratio
		_add_cell(
			row, "내구 %d/%d" % [ceili(stack.durability), roundi(weapon.max_durability)],
			UiTheme.COLOR_WARNING if worn else UiTheme.COLOR_TEXT_DIM, UiTheme.FONT_SMALL
		)
	if stack.count > 1:
		_add_cell(row, "×%d" % stack.count, UiTheme.COLOR_TEXT)
	var weight_label: Label = _add_cell(
		row, "%.1fkg" % stack.get_weight(), UiTheme.COLOR_TEXT_DIM, UiTheme.FONT_SMALL
	)
	weight_label.custom_minimum_size = Vector2(48.0, 0.0)
	weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return button


## 버튼 안을 채우는 가로 줄. 마우스는 버튼이 받도록 전부 통과시킨다.
func _add_row_content(button: Button) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 3.0
	row.offset_right = -8.0
	row.offset_top = 3.0
	row.offset_bottom = -3.0
	return row


func _add_cell(
	parent: Control, text: String, color: Color, font_size: int = UiTheme.FONT_NORMAL
) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _fill_recipes(player: Player) -> void:
	_clear(_craft_list)
	var recipes: Array[RecipeData] = RecipeDB.get_all()
	_craft_column.visible = not recipes.is_empty()
	for recipe: RecipeData in recipes:
		if recipe == null or recipe.result == null:
			continue
		var missing: String = _describe_missing(recipe, player.inventory)
		var available: bool = recipe.can_craft(player.inventory)
		var button := Button.new()
		button.theme_type_variation = UiTheme.ROW_BUTTON
		button.custom_minimum_size = Vector2(0.0, recipe_row_height)
		button.focus_mode = Control.FOCUS_NONE
		button.clip_contents = true
		button.disabled = not available
		button.tooltip_text = recipe.describe()
		button.pressed.connect(craft.bind(recipe))
		var detail: String = recipe.describe()
		detail += " — 좌클릭: 만들기" if available else " — 만들 수 없음: " + missing
		button.mouse_entered.connect(_show_detail.bind(detail))
		button.mouse_exited.connect(_show_detail.bind(DEFAULT_HINT))

		var row: HBoxContainer = _add_row_content(button)
		var tint := ColorRect.new()
		tint.color = UiTheme.COLOR_GOOD if available else UiTheme.COLOR_BORDER_DIM
		tint.custom_minimum_size = Vector2(4.0, 0.0)
		tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tint)
		var lines := VBoxContainer.new()
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.add_theme_constant_override(&"separation", 0)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lines)
		var title: String = recipe.result.display_name
		if recipe.result_count > 1:
			title += " ×%d" % recipe.result_count
		_add_cell(lines, title, UiTheme.COLOR_TEXT if available else UiTheme.COLOR_TEXT_DISABLED)
		var needs: Label
		if available:
			needs = _add_cell(
				lines, _describe_needs(recipe), UiTheme.COLOR_TEXT_DIM, UiTheme.FONT_SMALL
			)
		else:
			needs = _add_cell(
				lines, "부족: " + missing, UiTheme.COLOR_WARNING.darkened(0.15), UiTheme.FONT_SMALL
			)
		needs.clip_text = true
		_craft_list.add_child(button)


func _get_item_name(id: StringName) -> String:
	var item: ItemData = ItemDB.get_item(id)
	return item.display_name if item != null else String(id)


func _get_ingredient_count(recipe: RecipeData, index: int) -> int:
	return recipe.ingredient_counts[index] if index < recipe.ingredient_counts.size() else 1


## 재료와 도구를 한 줄로 적는다.
func _describe_needs(recipe: RecipeData) -> String:
	var parts: PackedStringArray = []
	for i: int in range(recipe.ingredient_ids.size()):
		parts.append("%s %d" % [
			_get_item_name(recipe.ingredient_ids[i]), _get_ingredient_count(recipe, i)
		])
	if recipe.required_tool != &"":
		parts.append("도구: %s" % _get_item_name(recipe.required_tool))
	return " · ".join(parts)


## 만들 수 없는 까닭. 모자란 재료는 (가진 수/필요한 수)로 적는다.
func _describe_missing(recipe: RecipeData, inventory: InventoryComponent) -> String:
	var parts: PackedStringArray = []
	for i: int in range(recipe.ingredient_ids.size()):
		var need: int = _get_ingredient_count(recipe, i)
		var have: int = inventory.count_of(recipe.ingredient_ids[i])
		if have < need:
			parts.append("%s %d/%d" % [_get_item_name(recipe.ingredient_ids[i]), have, need])
	if recipe.required_tool != &"" and inventory.count_of(recipe.required_tool) <= 0:
		parts.append("%s 없음" % _get_item_name(recipe.required_tool))
	return ", ".join(parts)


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


## 좌클릭과 우클릭이 이 아이템에 무엇을 하는지 적는다.
func _describe_actions(stack: ItemStack, player_side: bool, equipped: bool) -> String:
	if not player_side:
		return "좌클릭: 가져오기"
	var left: String = "좌클릭: 옮길 곳 없음"
	if _container != null:
		left = "좌클릭: %s에 넣기" % _container.display_name
	var right: String = "우클릭: 쓸 수 없음"
	match stack.data.type:
		ItemData.Type.FOOD:
			right = "우클릭: 먹기"
		ItemData.Type.DRINK:
			right = "우클릭: 마시기"
		ItemData.Type.WEAPON:
			right = "우클릭: 해제" if equipped else "우클릭: 장착"
		ItemData.Type.BAG:
			right = "우클릭: 벗기" if equipped else "우클릭: 메기"
	return "%s · %s" % [left, right]


func _describe_detail(stack: ItemStack, player_side: bool, equipped: bool) -> String:
	var parts: PackedStringArray = [stack.data.display_name, str(TYPE_NAMES.get(stack.data.type, ""))]
	var food := stack.data as FoodData
	var weapon := stack.data as WeaponData
	var bag := stack.data as BagData
	if food != null:
		if food.hunger_restore > 0.0:
			parts.append("허기 +%d" % roundi(food.hunger_restore))
		if food.thirst_restore > 0.0:
			parts.append("갈증 +%d" % roundi(food.thirst_restore))
	elif weapon != null:
		parts.append("피해 %d" % roundi(weapon.damage))
	elif bag != null:
		parts.append("한도 +%dkg" % roundi(bag.capacity_bonus))
	return "%s — %s" % [" · ".join(parts), _describe_actions(stack, player_side, equipped)]


func _show_detail(text: String) -> void:
	_detail.text = text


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
