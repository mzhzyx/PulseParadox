extends SceneTree
## 生成浅色纸感主题资源 res://assets/ui/theme.tres
##
## 默认字体使用内置的思源黑体子集（OFL 1.1），
## 保证中文与 UI 符号在 Android 上正常显示。

const FONT_PATH := "res://assets/fonts/SourceHanSansCN-Subset.otf"
const OUT_PATH := "res://assets/ui/theme.tres"

const PAPER := Color(0.949, 0.929, 0.886)
const PAPER_DEEP := Color(0.902, 0.876, 0.827)
const CARD := Color(0.984, 0.969, 0.937)
const INK := Color(0.169, 0.184, 0.243)
const INK_SOFT := Color(0.400, 0.420, 0.478)
const TEAL := Color(0.145, 0.596, 0.729)
const PINK := Color(0.847, 0.290, 0.510)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui")

	var theme := Theme.new()
	theme.default_font_size = 18

	# ---- 默认字体 ----
	if ResourceLoader.exists(FONT_PATH):
		var f: Font = ResourceLoader.load(FONT_PATH)
		if f:
			theme.default_font = f
			print("默认字体：", f.get_font_name())
	else:
		push_warning("未找到字体 %s，中文将无法显示" % FONT_PATH)

	# ---- Label ----
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_outline_color", "Label", CARD)

	# ---- Button ----
	theme.set_stylebox("normal", "Button", _btn(CARD, INK))
	theme.set_stylebox("hover", "Button", _btn(PAPER, TEAL))
	theme.set_stylebox("pressed", "Button", _btn(PAPER_DEEP, PINK))
	theme.set_stylebox("focus", "Button", _btn(Color(1, 1, 1, 0), TEAL))
	theme.set_stylebox("disabled", "Button", _btn(Color(PAPER, 0.6), Color(0.6, 0.62, 0.66)))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", TEAL)
	theme.set_color("font_pressed_color", "Button", PINK)
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.58, 0.62))
	theme.set_font_size("font_size", "Button", 18)

	# ---- Panel ----
	theme.set_stylebox("panel", "Panel", _panel(CARD, INK))
	theme.set_stylebox("panel", "PanelContainer", _panel(CARD, INK))

	# ---- ProgressBar ----
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(INK.r, INK.g, INK.b, 0.12)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = TEAL
	fg.set_corner_radius_all(3)
	theme.set_stylebox("background", "ProgressBar", bg)
	theme.set_stylebox("fill", "ProgressBar", fg)

	# ---- LineEdit ----
	theme.set_stylebox("normal", "LineEdit", _panel(CARD, INK))
	theme.set_stylebox("focus", "LineEdit", _panel(CARD, TEAL))
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("caret_color", "LineEdit", TEAL)

	# ---- ScrollBar / 滑块 ----
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = INK_SOFT
	grabber.set_corner_radius_all(4)
	var scroll_bg := StyleBoxFlat.new()
	scroll_bg.bg_color = Color(INK.r, INK.g, INK.b, 0.08)
	scroll_bg.set_corner_radius_all(4)
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber)

	var err := ResourceSaver.save(theme, OUT_PATH)
	if err == OK:
		print("已生成主题：", OUT_PATH)
	else:
		push_error("主题生成失败：%d" % err)
	quit()


func _btn(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _panel(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
