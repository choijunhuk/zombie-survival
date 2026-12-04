class_name UiTheme
extends RefCounted
## UI 공통 테마. 기본 폰트에 한글이 없어서 시스템 한글 폰트를 쓴다.
## 어둡고 채도가 낮은 생존 호러 분위기. 모든 UI가 get_theme()으로 가져다 쓴다.

# --- 색 ---
const COLOR_TEXT := Color(0.86, 0.84, 0.78)
const COLOR_TEXT_DIM := Color(0.62, 0.6, 0.55)
const COLOR_TEXT_DISABLED := Color(0.42, 0.41, 0.38)
const COLOR_PANEL := Color(0.075, 0.08, 0.075, 0.94)
const COLOR_PLATE := Color(0.04, 0.045, 0.04, 0.62)
const COLOR_BORDER := Color(0.3, 0.29, 0.25)
const COLOR_BORDER_DIM := Color(0.2, 0.2, 0.18)
const COLOR_BUTTON := Color(0.14, 0.145, 0.135)
const COLOR_BUTTON_HOVER := Color(0.22, 0.2, 0.17)
const COLOR_BUTTON_PRESSED := Color(0.32, 0.12, 0.1)
const COLOR_ACCENT := Color(0.66, 0.2, 0.16)
const COLOR_WARNING := Color(0.9, 0.3, 0.24)
const COLOR_GOOD := Color(0.56, 0.68, 0.42)
const COLOR_OUTLINE := Color(0.0, 0.0, 0.0, 0.85)

# --- 글자 크기 ---
const FONT_SMALL: int = 14
const FONT_NORMAL: int = 17
const FONT_HEADER: int = 22
const FONT_TITLE: int = 60

# --- 간격 ---
const SPACING: int = 8
const PANEL_MARGIN: int = 16
const CORNER_RADIUS: int = 3

## 테마 변형 이름. theme_type_variation에 넣어 쓴다.
const PLATE: StringName = &"PlatePanel"
const HUD_LABEL: StringName = &"HudLabel"
const DIM_LABEL: StringName = &"DimLabel"
const HEADER_LABEL: StringName = &"HeaderLabel"
const KEY_PLATE: StringName = &"KeyPlate"
const ROW_BUTTON: StringName = &"RowButton"

## 조작 안내. [키, 설명] 순서.
const CONTROLS: Array[Array] = [
	["WASD", "이동"],
	["Shift", "달리기"],
	["Ctrl", "살금"],
	["좌클릭", "공격"],
	["E", "상호작용"],
	["F", "판자 붙이기"],
	["Tab", "인벤토리"],
	["Esc", "일시정지"],
	["F6", "저장"],
	["F9", "불러오기"],
]

static var _theme: Theme = null


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build_theme()
	return _theme


## 단색 상자 스타일을 만든다. HUD 막대처럼 개별 색이 필요한 곳에서도 쓴다.
static func make_box(
	background: Color, border: Color = Color.TRANSPARENT, border_width: int = 0,
	margin: int = 0, radius: int = CORNER_RADIUS
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(float(margin))
	box.anti_aliasing = false
	return box


## 키 이름 칸 + 설명 한 줄. outlined면 설명에 외곽선을 둘러 게임 화면 위에서도 읽힌다.
static func make_key_row(key: String, text: String, outlined: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not key.is_empty():
		var key_plate := PanelContainer.new()
		key_plate.theme_type_variation = KEY_PLATE
		key_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var key_label := Label.new()
		key_label.text = key
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_label.add_theme_color_override(&"font_color", Color(0.08, 0.08, 0.07))
		key_label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
		key_plate.add_child(key_label)
		row.add_child(key_plate)
	var label := Label.new()
	label.text = text
	if outlined:
		label.theme_type_variation = HUD_LABEL
	row.add_child(label)
	return row


## 조작 안내 목록. 메인 메뉴와 일시정지 메뉴가 같이 쓴다.
static func make_controls_list() -> VBoxContainer:
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 6)
	var title := Label.new()
	title.text = "조작"
	title.theme_type_variation = DIM_LABEL
	list.add_child(title)
	for entry: Array in CONTROLS:
		var row: HBoxContainer = make_key_row(str(entry[0]), str(entry[1]))
		# 키 칸의 너비를 맞춰 설명이 한 줄로 정렬되게 한다.
		(row.get_child(0) as Control).custom_minimum_size = Vector2(72.0, 0.0)
		list.add_child(row)
	return list


static func _build_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(
		["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "sans-serif"]
	)
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = FONT_NORMAL
	_style_labels(theme)
	_style_panels(theme)
	_style_buttons(theme)
	_style_bars(theme)
	_style_scroll(theme)
	return theme


static func _style_labels(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", COLOR_TEXT)
	theme.set_color(&"font_shadow_color", &"Label", Color(0.0, 0.0, 0.0, 0.5))
	theme.set_constant(&"shadow_offset_x", &"Label", 1)
	theme.set_constant(&"shadow_offset_y", &"Label", 1)
	theme.set_constant(&"line_spacing", &"Label", 2)

	# 밝은 바닥 위에서도 읽히도록 외곽선을 두른 HUD용 글자.
	theme.set_type_variation(HUD_LABEL, &"Label")
	theme.set_color(&"font_outline_color", HUD_LABEL, COLOR_OUTLINE)
	theme.set_constant(&"outline_size", HUD_LABEL, 5)

	theme.set_type_variation(DIM_LABEL, &"Label")
	theme.set_color(&"font_color", DIM_LABEL, COLOR_TEXT_DIM)
	theme.set_font_size(&"font_size", DIM_LABEL, FONT_SMALL)

	theme.set_type_variation(HEADER_LABEL, &"Label")
	theme.set_font_size(&"font_size", HEADER_LABEL, FONT_HEADER)

	theme.set_color(&"font_color", &"TooltipLabel", COLOR_TEXT)
	theme.set_font_size(&"font_size", &"TooltipLabel", FONT_SMALL)
	theme.set_stylebox(&"panel", &"TooltipPanel", make_box(COLOR_PANEL, COLOR_BORDER, 1, 6))


static func _style_panels(theme: Theme) -> void:
	var panel: StyleBoxFlat = make_box(COLOR_PANEL, COLOR_BORDER, 1, PANEL_MARGIN)
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	panel.shadow_size = 8
	theme.set_stylebox(&"panel", &"PanelContainer", panel)
	theme.set_stylebox(&"panel", &"Panel", panel)

	# HUD용 반투명 받침.
	theme.set_type_variation(PLATE, &"PanelContainer")
	theme.set_stylebox(&"panel", PLATE, make_box(COLOR_PLATE, Color(0.0, 0.0, 0.0, 0.5), 1, 8))

	# 키 이름을 강조하는 작은 칸.
	theme.set_type_variation(KEY_PLATE, &"PanelContainer")
	var key_box: StyleBoxFlat = make_box(Color(0.74, 0.71, 0.62), Color(0.1, 0.1, 0.09), 1, 0)
	key_box.content_margin_left = 7.0
	key_box.content_margin_right = 7.0
	key_box.content_margin_top = 0.0
	key_box.content_margin_bottom = 1.0
	theme.set_stylebox(&"panel", KEY_PLATE, key_box)

	theme.set_constant(&"separation", &"VBoxContainer", SPACING)
	theme.set_constant(&"separation", &"HBoxContainer", SPACING)
	theme.set_constant(&"separation", &"HSeparator", SPACING)
	var line := StyleBoxLine.new()
	line.color = COLOR_BORDER_DIM
	theme.set_stylebox(&"separator", &"HSeparator", line)


static func _style_buttons(theme: Theme) -> void:
	_apply_button_boxes(theme, &"Button", 10, 2)
	theme.set_color(&"font_color", &"Button", COLOR_TEXT)
	theme.set_color(&"font_hover_color", &"Button", Color(1.0, 0.97, 0.9))
	theme.set_color(&"font_pressed_color", &"Button", Color(1.0, 0.97, 0.9))
	theme.set_color(&"font_focus_color", &"Button", COLOR_TEXT)
	theme.set_color(&"font_disabled_color", &"Button", COLOR_TEXT_DISABLED)

	# 목록의 한 줄. 테두리가 옅고 여백이 좁다.
	theme.set_type_variation(ROW_BUTTON, &"Button")
	_apply_button_boxes(theme, ROW_BUTTON, 4, 0)


static func _apply_button_boxes(
	theme: Theme, type: StringName, margin: int, accent_width: int
) -> void:
	var normal: StyleBoxFlat = make_box(COLOR_BUTTON, COLOR_BORDER_DIM, 1, margin)
	var hover: StyleBoxFlat = make_box(COLOR_BUTTON_HOVER, COLOR_BORDER, 1, margin)
	var pressed: StyleBoxFlat = make_box(COLOR_BUTTON_PRESSED, COLOR_ACCENT, 1, margin)
	var disabled: StyleBoxFlat = make_box(
		Color(0.1, 0.1, 0.1, 0.7), Color(0.15, 0.15, 0.14), 1, margin
	)
	var focus: StyleBoxFlat = make_box(Color.TRANSPARENT, COLOR_ACCENT, 1, margin)
	if accent_width > 0:
		# 올려놓으면 왼쪽에 붉은 띠가 생긴다.
		hover.border_width_left = accent_width + 1
		hover.border_color = COLOR_ACCENT
		pressed.border_width_left = accent_width + 1
	theme.set_stylebox(&"normal", type, normal)
	theme.set_stylebox(&"hover", type, hover)
	theme.set_stylebox(&"pressed", type, pressed)
	theme.set_stylebox(&"disabled", type, disabled)
	theme.set_stylebox(&"focus", type, focus)


static func _style_bars(theme: Theme) -> void:
	theme.set_stylebox(
		&"background", &"ProgressBar", make_box(Color(0.0, 0.0, 0.0, 0.6), COLOR_BORDER_DIM, 1, 0, 2)
	)
	theme.set_stylebox(&"fill", &"ProgressBar", make_box(Color(0.5, 0.5, 0.45), Color.TRANSPARENT, 0, 0, 2))
	theme.set_color(&"font_color", &"ProgressBar", COLOR_TEXT)
	theme.set_font_size(&"font_size", &"ProgressBar", FONT_SMALL)


static func _style_scroll(theme: Theme) -> void:
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		theme.set_stylebox(&"scroll", type, make_box(Color(0.0, 0.0, 0.0, 0.35), Color.TRANSPARENT, 0, 3, 2))
		theme.set_stylebox(&"grabber", type, make_box(Color(0.32, 0.31, 0.27), Color.TRANSPARENT, 0, 3, 2))
		theme.set_stylebox(&"grabber_highlight", type, make_box(Color(0.45, 0.43, 0.37), Color.TRANSPARENT, 0, 3, 2))
		theme.set_stylebox(&"grabber_pressed", type, make_box(COLOR_ACCENT, Color.TRANSPARENT, 0, 3, 2))
