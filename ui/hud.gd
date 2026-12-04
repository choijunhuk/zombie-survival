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

@export var flash_alpha: float = 0.35
@export var flash_time: float = 0.5
@export var message_time: float = 4.0

var _root: Control
var _bars: Dictionary[StringName, ProgressBar] = {}
var _edges: Dictionary[StringName, ColorRect] = {}
var _clock: Label
var _status: Label
var _prompt: Label
var _message: Label
var _flash: ColorRect
var _fade: ColorRect
var _game_over: Control
var _game_over_reason: Label
var _player: Player = null
var _message_left: float = 0.0


func _ready() -> void:
	add_to_group(&"hud")
	_build()
	GameState.game_over_triggered.connect(_on_game_over)
	GameState.day_survived.connect(_on_day_survived)
	TimeManager.minute_passed.connect(_on_minute_passed)
	# 플레이어가 먼저 준비되도록 한 프레임 미룬다.
	_bind_player.call_deferred()


func _process(delta: float) -> void:
	if _player != null and is_instance_valid(_player):
		_prompt.text = _player.interaction.get_prompt_text()
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			_message.text = ""


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if GameState.is_game_over and key.keycode == KEY_R:
		GameState.restart()


func show_message(text: String, seconds: float = -1.0) -> void:
	_message.text = text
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
	_flash = _add_full_rect(Color(0.7, 0.0, 0.0, 0.0))
	_edges[&"front"] = _add_edge(Control.PRESET_TOP_WIDE)
	_edges[&"back"] = _add_edge(Control.PRESET_BOTTOM_WIDE)
	_edges[&"left"] = _add_edge(Control.PRESET_LEFT_WIDE)
	_edges[&"right"] = _add_edge(Control.PRESET_RIGHT_WIDE)

	var crosshair := ColorRect.new()
	crosshair.color = Color(1.0, 1.0, 1.0, 0.8)
	crosshair.custom_minimum_size = Vector2(4.0, 4.0)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

	var bars := VBoxContainer.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(bars)
	for key: StringName in BAR_LABELS:
		_bars[key] = _add_bar(bars, BAR_LABELS[key])
	bars.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16
	)

	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(info)
	_clock = Label.new()
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(_clock)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	info.add_child(_status)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	_prompt = _add_centered_label(Control.PRESET_CENTER_BOTTOM, Vector2(0.0, -110.0), 20)
	_message = _add_centered_label(Control.PRESET_CENTER_TOP, Vector2(0.0, 90.0), 36)

	_game_over = ColorRect.new()
	(_game_over as ColorRect).color = Color(0.0, 0.0, 0.0, 0.65)
	_game_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.visible = false
	_root.add_child(_game_over)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.add_child(center)
	var column := VBoxContainer.new()
	center.add_child(column)
	var title := Label.new()
	title.text = "게임 오버"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	column.add_child(title)
	_game_over_reason = Label.new()
	_game_over_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_game_over_reason)
	var hint := Label.new()
	hint.text = "R 키로 다시 시작"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _add_full_rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(rect)
	return rect


func _add_edge(preset: Control.LayoutPreset) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.85, 0.0, 0.0, 0.0)
	rect.custom_minimum_size = Vector2(18.0, 18.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rect)
	rect.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	return rect


func _add_bar(parent: Control, text: String) -> ProgressBar:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(48.0, 0.0)
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(170.0, 14.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	return bar


func _add_centered_label(preset: Control.LayoutPreset, offset: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	label.position += offset
	return label


# --- 갱신 ---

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
		lines.append("감염됨: %d시간 남음" % ceili(_player.infection.get_hours_left()))
	if _player.needs.is_exhausted():
		lines.append("탈진")
	if _player.needs.hunger <= 0.0:
		lines.append("굶주림")
	if _player.needs.thirst <= 0.0:
		lines.append("탈수")
	_status.text = "\n".join(lines)


func _on_minute_passed(_elapsed: int) -> void:
	_clock.text = "%d일차 %s" % [TimeManager.get_day(), TimeManager.get_clock_text()]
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
	_pulse(_edges[key], 0.8)


func _pulse(rect: ColorRect, alpha: float) -> void:
	rect.color.a = alpha
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 0.0, flash_time)


func _on_day_survived(day: int) -> void:
	show_message("%d일차 생존" % day, 6.0)


func _on_game_over(reason: String) -> void:
	_game_over_reason.text = reason
	_game_over.visible = true
