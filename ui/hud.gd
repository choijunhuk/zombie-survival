extends CanvasLayer
## HUD. 조준점, 수치 막대, 시계, 상호작용 안내, 피격 표시, 메시지, 게임 오버를 그린다.
## 노드는 전부 코드로 만든다.

const BAR_LABELS: Dictionary[StringName, String] = {
	&"health": "체력",
	&"stamina": "기력",
	&"hunger": "허기",
	&"thirst": "갈증",
	&"fatigue": "피로",
}
const BAR_COLORS: Dictionary[StringName, Color] = {
	&"health": Color(0.7, 0.2, 0.17),
	&"stamina": Color(0.8, 0.7, 0.32),
	&"hunger": Color(0.74, 0.47, 0.22),
	&"thirst": Color(0.32, 0.55, 0.7),
	&"fatigue": Color(0.54, 0.45, 0.66),
}

@export var flash_alpha: float = 0.35
@export var flash_time: float = 0.5
@export var message_time: float = 4.0
## 메시지가 사라지기 직전에 흐려지는 시간(초).
@export var message_fade_time: float = 0.6
## 수치가 이 비율 아래로 내려가면 막대가 경고색으로 깜빡인다.
@export var low_ratio: float = 0.25
## 경고 깜빡임 속도(초당 라디안).
@export var pulse_speed: float = 6.0
@export var bar_size: Vector2 = Vector2(150.0, 9.0)
## 화면 가장자리에서 띄우는 거리(px).
@export var screen_margin: float = 16.0
## 피격 방향 표시의 두께(px).
@export var edge_thickness: float = 110.0
@export var crosshair_gap: float = 5.0
@export var crosshair_length: float = 5.0
@export var game_over_fade_time: float = 1.2
## 중앙 메시지의 위쪽 위치(px).
@export var message_top: float = 96.0
## 상호작용 안내가 화면 아래에서 떨어진 거리(px).
@export var prompt_bottom: float = 100.0

var _root: Control
var _bars: Dictionary[StringName, ProgressBar] = {}
var _bar_fills: Dictionary[StringName, StyleBoxFlat] = {}
var _bar_names: Dictionary[StringName, Label] = {}
var _edges: Dictionary[StringName, TextureRect] = {}
var _crosshair: Control
var _day: Label
var _clock: Label
var _status: Label
var _status_plate: PanelContainer
var _prompt_plate: PanelContainer
var _prompt_rows: VBoxContainer
var _prompt_text: String = ""
var _message: Label
var _flash: ColorRect
var _fade: ColorRect
var _game_over: Control
var _game_over_reason: Label
var _game_over_days: Label
var _player: Player = null
var _message_left: float = 0.0
var _pulse_time: float = 0.0


func _ready() -> void:
	add_to_group(&"hud")
	_build()
	GameState.game_over_triggered.connect(_on_game_over)
	GameState.day_survived.connect(_on_day_survived)
	TimeManager.minute_passed.connect(_on_minute_passed)
	# 플레이어가 먼저 준비되도록 한 프레임 미룬다.
	_bind_player.call_deferred()


func _process(delta: float) -> void:
	_pulse_time += delta
	if GameState.is_game_over:
		_set_prompt("")
	elif _player != null and is_instance_valid(_player):
		_set_prompt(_player.interaction.get_prompt_text())
	if _message_left > 0.0:
		_message_left -= delta
		_message.modulate.a = clampf(_message_left / maxf(message_fade_time, 0.01), 0.0, 1.0)
		if _message_left <= 0.0:
			_message.text = ""
	_update_warnings()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if GameState.is_game_over and key.keycode == KEY_R:
		GameState.restart()


func show_message(text: String, seconds: float = -1.0) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	_message_left = seconds if seconds > 0.0 else message_time


func get_message_text() -> String:
	return _message.text


func is_game_over_visible() -> bool:
	return _game_over.visible


## 수면 중 화면을 어둡게 한다. 0이면 평소 화면.
func set_fade(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, 0.4)


# --- 구성 ---

func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_fade = _add_full_rect(Color(0.0, 0.0, 0.0, 0.0))
	_flash = _add_full_rect(Color(0.6, 0.0, 0.0, 1.0))
	_flash.modulate.a = 0.0
	_edges[&"front"] = _add_edge(Control.PRESET_TOP_WIDE, Vector2(0.5, 0.0), Vector2(0.5, 1.0))
	_edges[&"back"] = _add_edge(Control.PRESET_BOTTOM_WIDE, Vector2(0.5, 1.0), Vector2(0.5, 0.0))
	_edges[&"left"] = _add_edge(Control.PRESET_LEFT_WIDE, Vector2(0.0, 0.5), Vector2(1.0, 0.5))
	_edges[&"right"] = _add_edge(Control.PRESET_RIGHT_WIDE, Vector2(1.0, 0.5), Vector2(0.0, 0.5))

	_build_crosshair()
	_build_bars()
	_build_info()
	_build_prompt()
	_build_message()
	_build_game_over()


func _build_crosshair() -> void:
	_crosshair = Control.new()
	_crosshair.custom_minimum_size = Vector2(32.0, 32.0)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


## 어두운 테두리를 먼저 깔아서 밝은 배경에서도 보이게 한다.
func _draw_crosshair() -> void:
	var center: Vector2 = _crosshair.size * 0.5
	var targeting: bool = not _prompt_text.is_empty()
	var color: Color = Color(1.0, 0.86, 0.6, 0.95) if targeting else Color(0.95, 0.95, 0.9, 0.8)
	var shadow := Color(0.0, 0.0, 0.0, 0.55)
	var gap: float = crosshair_gap + (1.5 if targeting else 0.0)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var from: Vector2 = center + direction * gap
		var to: Vector2 = center + direction * (gap + crosshair_length)
		_crosshair.draw_line(from - direction, to + direction, shadow, 4.0)
		_crosshair.draw_line(from, to, color, 2.0)
	_crosshair.draw_circle(center, 2.5, shadow)
	_crosshair.draw_circle(center, 1.5, color)


func _build_bars() -> void:
	var plate := PanelContainer.new()
	plate.theme_type_variation = UiTheme.PLATE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(plate)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 3)
	plate.add_child(column)
	for key: StringName in BAR_LABELS:
		_add_bar(column, key)
	plate.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, int(screen_margin)
	)


func _add_bar(parent: Control, key: StringName) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var label := Label.new()
	label.text = BAR_LABELS[key]
	label.theme_type_variation = UiTheme.HUD_LABEL
	label.add_theme_font_size_override(&"font_size", UiTheme.FONT_SMALL)
	label.custom_minimum_size = Vector2(32.0, 0.0)
	row.add_child(label)
	var bar := ProgressBar.new()
	# 체력은 조금 더 두껍게 그려서 한눈에 구분되게 한다.
	var height: float = bar_size.y + (4.0 if key == &"health" else 0.0)
	bar.custom_minimum_size = Vector2(bar_size.x, height)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: StyleBoxFlat = UiTheme.make_box(BAR_COLORS[key], Color.TRANSPARENT, 0, 0, 2)
	bar.add_theme_stylebox_override(&"fill", fill)
	row.add_child(bar)
	_bars[key] = bar
	_bar_fills[key] = fill
	_bar_names[key] = label


## 오른쪽 위: 날짜와 시각, 그 아래 상태 이상.
func _build_info() -> void:
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(info)
	info.anchor_left = 1.0
	info.anchor_right = 1.0
	info.offset_left = -320.0 - screen_margin
	info.offset_right = -screen_margin
	info.offset_top = screen_margin
	info.offset_bottom = 320.0

	var clock_plate := PanelContainer.new()
	clock_plate.theme_type_variation = UiTheme.PLATE
	clock_plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	clock_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(clock_plate)
	var clock_row := HBoxContainer.new()
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_row.add_theme_constant_override(&"separation", 10)
	clock_plate.add_child(clock_row)
	_day = Label.new()
	_day.add_theme_color_override(&"font_color", UiTheme.COLOR_TEXT_DIM)
	_day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clock_row.add_child(_day)
	_clock = Label.new()
	_clock.add_theme_font_size_override(&"font_size", UiTheme.FONT_HEADER)
	clock_row.add_child(_clock)

	_status_plate = PanelContainer.new()
	_status_plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	_status_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_plate.add_theme_stylebox_override(
		&"panel", UiTheme.make_box(Color(0.16, 0.03, 0.03, 0.78), UiTheme.COLOR_ACCENT, 1, 8)
	)
	_status_plate.visible = false
	info.add_child(_status_plate)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_theme_color_override(&"font_color", Color(1.0, 0.62, 0.55))
	_status_plate.add_child(_status)


## 가운데 아래: 상호작용 안내. 내용에 맞춰 크기가 줄도록 가운데 정렬 컨테이너에 넣는다.
func _build_prompt() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	holder.offset_top = -prompt_bottom - 100.0
	holder.offset_bottom = -prompt_bottom
	_prompt_plate = PanelContainer.new()
	_prompt_plate.theme_type_variation = UiTheme.PLATE
	_prompt_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_plate.visible = false
	holder.add_child(_prompt_plate)
	_prompt_rows = VBoxContainer.new()
	_prompt_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_rows.add_theme_constant_override(&"separation", 5)
	_prompt_plate.add_child(_prompt_rows)


func _build_message() -> void:
	_message = Label.new()
	_message.theme_type_variation = UiTheme.HUD_LABEL
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override(&"font_size", 30)
	_message.add_theme_constant_override(&"outline_size", 8)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_message.offset_top = message_top
	_message.offset_bottom = message_top + 44.0


func _build_game_over() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0.06, 0.0, 0.0, 0.8)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	_root.add_child(overlay)
	_game_over = overlay
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	center.add_child(column)

	var title := Label.new()
	title.text = "당신은 죽었다"
	title.theme_type_variation = UiTheme.HUD_LABEL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", UiTheme.FONT_TITLE)
	title.add_theme_color_override(&"font_color", Color(0.78, 0.16, 0.13))
	column.add_child(title)
	var line := ColorRect.new()
	line.color = Color(0.5, 0.12, 0.1, 0.8)
	line.custom_minimum_size = Vector2(420.0, 2.0)
	column.add_child(line)
	_game_over_reason = Label.new()
	_game_over_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_reason.add_theme_font_size_override(&"font_size", UiTheme.FONT_HEADER)
	column.add_child(_game_over_reason)
	_game_over_days = Label.new()
	_game_over_days.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_days.add_theme_color_override(&"font_color", UiTheme.COLOR_TEXT_DIM)
	column.add_child(_game_over_days)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 18.0)
	column.add_child(gap)
	var hint: HBoxContainer = _make_key_row("R: 다시 시작")
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(hint)


func _add_full_rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(rect)
	return rect


## 화면 가장자리에서 안쪽으로 옅어지는 붉은 띠.
func _add_edge(preset: Control.LayoutPreset, from: Vector2, to: Vector2) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.8, 0.0, 0.0, 0.9))
	gradient.set_color(1, Color(0.8, 0.0, 0.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 32
	texture.height = 32
	texture.fill_from = from
	texture.fill_to = to
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.custom_minimum_size = Vector2(edge_thickness, edge_thickness)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.0
	_root.add_child(rect)
	rect.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	return rect


## "E: 문 열기" 같은 줄을 키 칸 + 설명으로 만든다. 키가 없으면 글자만 넣는다.
func _make_key_row(line: String) -> HBoxContainer:
	var split: int = line.find(": ")
	if split > 0 and split <= 6:
		return UiTheme.make_key_row(line.substr(0, split), line.substr(split + 2), true)
	return UiTheme.make_key_row("", line, true)


# --- 갱신 ---

func _set_prompt(text: String) -> void:
	if text == _prompt_text:
		return
	_prompt_text = text
	for child: Node in _prompt_rows.get_children():
		_prompt_rows.remove_child(child)
		child.queue_free()
	_prompt_plate.visible = not text.is_empty()
	for line: String in text.split("\n", false):
		_prompt_rows.add_child(_make_key_row(line))
	_crosshair.queue_redraw()


## 낮은 수치의 막대와 감염 표시를 깜빡이게 한다.
func _update_warnings() -> void:
	var wave: float = 0.5 + 0.5 * sin(_pulse_time * pulse_speed)
	for key: StringName in _bars:
		var bar: ProgressBar = _bars[key]
		var low: bool = bar.max_value > 0.0 and bar.value / bar.max_value < low_ratio
		var base: Color = BAR_COLORS[key]
		if not low:
			_bar_fills[key].bg_color = base
			_bar_names[key].modulate = Color.WHITE
		elif key == &"stamina":
			# 기력은 달릴 때마다 바닥나므로 색만 바꾸고 깜빡이지 않는다.
			_bar_fills[key].bg_color = base.darkened(0.35)
		else:
			_bar_fills[key].bg_color = UiTheme.COLOR_WARNING.lerp(Color(1.0, 0.75, 0.6), wave * 0.6)
			_bar_names[key].modulate = Color(1.0, 0.45 + 0.3 * wave, 0.4 + 0.3 * wave)
	if _status_plate.visible:
		_status_plate.modulate.a = 0.75 + 0.25 * wave


func _bind_player() -> void:
	_player = GameState.player
	if _player == null:
		return
	_player.health.health_changed.connect(_on_health_changed)
	_player.health.damaged.connect(_on_player_damaged)
	_player.stamina_changed.connect(_on_stamina_changed)
	_player.needs.needs_changed.connect(_refresh_needs)
	_player.infection.infected_changed.connect(_on_infected_changed)
	_on_health_changed(_player.health.health, _player.health.max_health)
	_on_stamina_changed(_player.stamina, _player.max_stamina)
	_refresh_needs()
	_refresh_status()
	_on_minute_passed(TimeManager.elapsed_minutes)


func _on_health_changed(current: float, maximum: float) -> void:
	_bars[&"health"].max_value = maximum
	_bars[&"health"].value = current


func _on_stamina_changed(value: float, max_value: float) -> void:
	_bars[&"stamina"].max_value = max_value
	_bars[&"stamina"].value = value


func _refresh_needs() -> void:
	_bars[&"hunger"].value = _player.needs.hunger
	_bars[&"thirst"].value = _player.needs.thirst
	_bars[&"fatigue"].value = _player.needs.fatigue
	_refresh_status()


func _on_infected_changed(_infected: bool) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var lines: PackedStringArray = []
	if _player.infection.is_infected:
		lines.append("감염됨 · %d시간 남음" % ceili(_player.infection.get_hours_left()))
	if _player.needs.is_exhausted():
		lines.append("탈진")
	if _player.needs.hunger <= 0.0:
		lines.append("굶주림")
	if _player.needs.thirst <= 0.0:
		lines.append("탈수")
	_status.text = "\n".join(lines)
	_status_plate.visible = not lines.is_empty()


func _on_minute_passed(_elapsed: int) -> void:
	_day.text = "%d일차" % TimeManager.get_day()
	_clock.text = TimeManager.get_clock_text()
	_refresh_status()


func _on_player_damaged(_amount: float, from_position: Vector3) -> void:
	_pulse(_flash, flash_alpha)
	if from_position == Vector3.ZERO or _player == null:
		return
	var local: Vector3 = _player.global_transform.basis.inverse() * (
		from_position - _player.global_position
	)
	var key: StringName
	if absf(local.x) > absf(local.z):
		key = &"right" if local.x > 0.0 else &"left"
	else:
		key = &"front" if local.z < 0.0 else &"back"
	_pulse(_edges[key], 1.0)


func _pulse(item: CanvasItem, alpha: float) -> void:
	item.modulate.a = alpha
	var tween := create_tween()
	tween.tween_property(item, "modulate:a", 0.0, flash_time)


func _on_day_survived(day: int) -> void:
	show_message("%d일차 생존" % day, 6.0)


func _on_game_over(reason: String) -> void:
	_game_over_reason.text = reason
	_game_over_days.text = "%d일차에 쓰러졌다 · 생존 %d일" % [
		TimeManager.get_day(), GameState.days_survived
	]
	# 죽은 뒤에는 조준점과 안내를 치워서 화면을 비운다.
	_crosshair.visible = false
	_message.text = ""
	_message_left = 0.0
	_game_over.modulate.a = 0.0
	_game_over.visible = true
	var tween := create_tween()
	tween.tween_property(_game_over, "modulate:a", 1.0, game_over_fade_time)
