class_name UiTheme
extends RefCounted
## UI 공통 테마. 기본 폰트에 한글이 없어서 시스템 한글 폰트를 쓴다.

static var _theme: Theme = null


static func get_theme() -> Theme:
	if _theme == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(
			["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "sans-serif"]
		)
		_theme = Theme.new()
		_theme.default_font = font
		_theme.default_font_size = 18
	return _theme
