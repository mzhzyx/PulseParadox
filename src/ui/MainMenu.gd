class_name MainMenu
extends Control
## 主菜单：主页 ⇄ 章节选择（PRISM 视觉体系）
##
## 参考 E:/KimiData/kimi/tasks/2026-12-27/09-06-39-8d2802aa/PRISM_Phigros_UI.html
## 的设计语言：近黑底 + 透视网格 + 旋转环 + 空心巨字 + 斜切几何 + 圆环导航。
##
## 两屏结构（对齐参考的 screen-home / screen-chapters）：
##   HOME    左玩家卡（青左色条 + 斜切）→ 中间标语 → 右侧立绘 + 标题 → 右下圆环导航（大号 PLAY）
##   CHAPTER 横排斜切大卡片（选中放大提亮、未选中压暗）+ 背景空心巨字
##           + 底部详情区（斜体巨字标题 / 描述 / meta / 难度 chip / 开始通关按钮）
##
## 说明：所有斜切都经 tools/PrismProbe.gd 实测可用（StyleBoxFlat.skew 真斜切；
## 图片用 PrismUI.skew_cover_image 的着色器反向采样填满斜切框）。
## 剧情页不在此处 —— 仍走 StoryPlayer 的「无方框 + 手写体叠字」，用户明确要求过。

const W := 1280.0
const H := 720.0
const CARD_W := 300.0
const CARD_H := 190.0
const CARD_GAP := 24.0
const CAROUSEL_CX := 596.0        # 选中卡片中心落点
const CAROUSEL_Y := 140.0

## 章节数据（配色改为 PRISM 的鲜亮体系，保留原作角色色相）
const CHAPTERS := [
	{
		"id": "ch0", "num": "00", "title": "静默的频率", "title_en": "SILENT FREQUENCY",
		"char": "linche", "tier": 0, "level": 7,
		"desc": "2147 年。她听见了死人的心跳，然后听见了第一个不该存在的声音。",
		"color": "#35d6ff",
	},
	{
		"id": "ch1", "num": "01", "title": "边界协议", "title_en": "BOUNDARY PROTOCOL",
		"char": "suwei", "tier": 1, "level": 8,
		"desc": "零点档案被教团夺走。二十年前的实验，还有第二个人没被记录。",
		"color": "#4f8cff",
	},
	{
		"id": "ch2", "num": "02", "title": "归一", "title_en": "CONVERGENCE",
		"char": "verity", "tier": 1, "level": 10,
		"desc": "维里蒂上传到了 90%，然后停住了。剩下那 10% 不同意。",
		"color": "#ffc94a",
	},
	{
		"id": "ch3", "num": "03", "title": "裂隙行者", "title_en": "THE ONE WHO WALKS",
		"char": "echo", "tier": 2, "level": 12,
		"desc": "两条路她都能背下来。一条通向零活着，一条通向零不存在。",
		"color": "#ff4f79",
	},
	{
		"id": "ch4", "num": "04", "title": "第一次回声", "title_en": "FIRST ECHO",
		"char": "zero", "tier": 3, "level": 14,
		"desc": "两首曲子叠在一起。不是消灭谁，是让所有人同时听见彼此。",
		"color": "#c86bff",
	},
]

enum Screen { HOME, CHAPTER }

var _screen := Screen.HOME
var _sel := 0
var _t := 0.0
var _carousel_pos := 0.0

# 两屏根节点
var _home_root: Control
var _chap_root: Control

# 主页部件
var _home_hero: TextureRect
var _home_ava: TextureRect
var _home_giant: Label
var _home_chapter_line: Label
var _home_progress: Control

# 章节页部件
var _cards_layer: Control
var _card_nodes: Array = []
var _dots_layer: Control
var _bg_num: Label
var _detail_title: Label
var _detail_en: Label
var _detail_desc: Label
var _detail_meta: Label
var _detail_num: Label
var _detail_tier: Label
var _detail_tier_chip: PanelContainer
var _start_btn: Button
var _tip_label: Label
var _stat_labels: Dictionary = {}
## 轮播补间句柄：重复调用先杀掉旧的
var _car_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_common()
	_build_home()
	_build_chapters()
	_refresh_all()
	_show_screen(Screen.HOME)
	Music.play_music("res://assets/music/menu_bgm.ogg")


# ============================================================ 公共层

func _build_common() -> void:
	var bg := AmbientBG.new()
	bg.accent = Palette.CYAN
	bg.accent2 = Palette.PINK_HOT
	bg.glow_from = Color(0.16, 0.30, 0.45)
	bg.glow_at = Vector2(0.74, 0.44)
	bg.glow_strength = 0.32
	# 网格单独放章节页更合适，主页只留环与辉光
	bg.grid = true
	bg.rings = true
	add_child(bg)


func _show_screen(s: Screen) -> void:
	_screen = s
	_home_root.visible = s == Screen.HOME
	_chap_root.visible = s == Screen.CHAPTER
	if s == Screen.CHAPTER:
		_update_detail()


# ============================================================ 主页

func _build_home() -> void:
	_home_root = PrismUI.box(0, 0, W, H)
	_home_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_home_root)

	# ---- 空心巨字背景（-webkit-text-stroke 效果）----
	_home_giant = PrismUI.giant_word("PARADOX", 232, 2, Color(1, 1, 1, 0.055))
	_home_giant.position = Vector2(880, 62)
	_home_root.add_child(_home_giant)

	# ---- 右侧立绘 ----
	_home_hero = TextureRect.new()
	_home_hero.position = Vector2(742, 96)
	_home_hero.size = Vector2(452, 600)
	_home_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_home_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_home_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(_home_hero)

	# ---- 品牌标记（右上）----
	var brand := VBoxContainer.new()
	brand.position = Vector2(904, 30)
	brand.size = Vector2(336, 70)
	brand.alignment = BoxContainer.ALIGNMENT_END
	brand.add_theme_constant_override("separation", 2)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(brand)

	var logo := PrismUI.italic_title("PULSE PARADOX", 26, Palette.WHITE)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var lv := PrismUI.italic(0, 0.24)
	lv.spacing_glyph = 4
	logo.add_theme_font_override("font", lv)
	brand.add_child(logo)

	var sub := PrismUI.tech_label("RESONANCE LAYER · RHYTHM", 10, Palette.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	brand.add_child(sub)

	# ---- 左玩家卡（青左色条 + 斜切）----
	var prof := PanelContainer.new()
	prof.position = Vector2(40, 52)
	prof.size = Vector2(370, 96)
	var psb := Palette.accent_left_panel(
		Color(0.07, 0.10, 0.15, 0.92), Palette.CYAN, 4,
		Vector4(18, 12, 22, 12))
	psb.skew = Vector2(Palette.SKEW * 0.6, 0)
	prof.add_theme_stylebox_override("panel", psb)
	prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(prof)

	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 14)
	prof.add_child(ph)

	# 头像框（斜切方框 + 角色立绘头部）
	var ava := PanelContainer.new()
	ava.custom_minimum_size = Vector2(62, 62)
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(0.05, 0.08, 0.13)
	asb.border_color = Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.45)
	asb.set_border_width_all(1)
	asb.set_corner_radius_all(0)
	ava.add_theme_stylebox_override("panel", asb)
	ava.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(ava)
	var ava_tex := TextureRect.new()
	ava_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ava_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ava_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ava.add_child(ava_tex)
	_home_ava = ava_tex

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	ph.add_child(info)

	var pname := PrismUI.italic_title("RESONATOR_7263", 17, Palette.WHITE)
	info.add_child(pname)

	var stat := HBoxContainer.new()
	stat.add_theme_constant_override("separation", 18)
	info.add_child(stat)
	_add_home_stat(stat, "共振值", GameState.progress.get("resonance_total", 0), Palette.CYAN, "res")
	_add_home_stat(stat, "已通关", _cleared_count(), Palette.WHITE, "clr")

	# ---- 中部标语 ----
	var mid := VBoxContainer.new()
	mid.position = Vector2(44, 264)
	mid.size = Vector2(560, 230)
	mid.add_theme_constant_override("separation", 8)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(mid)

	# 状态 chip（青色描边 + 呼吸点）
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.06)
	csb.border_color = Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.35)
	csb.set_border_width_all(1)
	csb.content_margin_left = 10
	csb.content_margin_right = 10
	csb.content_margin_top = 5
	csb.content_margin_bottom = 5
	chip.add_theme_stylebox_override("panel", csb)
	mid.add_child(chip)
	var chip_txt := PrismUI.tech_label("● 共鸣层在线", 11, Palette.CYAN)
	chip.add_child(chip_txt)

	var slogan := PrismUI.italic_title("听见\n死人的心跳", 50, Palette.WHITE)
	slogan.add_theme_constant_override("line_spacing", -4)
	mid.add_child(slogan)

	var subline := PrismUI.tech_label("2147 · RESONANCE PROTOCOL · 5 CHAPTERS", 11, Palette.MUTED)
	mid.add_child(subline)

	var desc := Label.new()
	desc.text = "五段频率，五个不该被听见的人。\n判定线会移动、会分裂、会消失 —— 记住它，然后在它不在原地时打下去。"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(470, 0)
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.667, 0.702, 0.773))
	desc.add_theme_constant_override("line_spacing", 4)
	mid.add_child(desc)

	# ---- 上次游玩卡（粉色左条）----
	var last := PanelContainer.new()
	last.position = Vector2(44, 552)
	last.size = Vector2(404, 84)
	var lsb := Palette.accent_left_panel(
		Color(0.047, 0.063, 0.098, 0.78), Palette.PINK_HOT, 3,
		Vector4(16, 12, 18, 12))
	last.add_theme_stylebox_override("panel", lsb)
	last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(last)

	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 14)
	last.add_child(lh)

	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(60, 60)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lh.add_child(art)
	last.set_meta("art", art)

	var lvb := VBoxContainer.new()
	lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvb.alignment = BoxContainer.ALIGNMENT_CENTER
	lvb.add_theme_constant_override("separation", 3)
	lh.add_child(lvb)

	var ltitle := PrismUI.italic_title("", 18, Palette.WHITE)
	lvb.add_child(ltitle)
	last.set_meta("title", ltitle)

	_home_chapter_line = PrismUI.tech_label("", 10, Palette.MUTED)
	lvb.add_child(_home_chapter_line)

	var tier_chip := PanelContainer.new()
	tier_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tcb := StyleBoxFlat.new()
	tcb.bg_color = Palette.DIFF_EZ
	tcb.set_corner_radius_all(0)
	tcb.content_margin_left = 9
	tcb.content_margin_right = 9
	tcb.content_margin_top = 3
	tcb.content_margin_bottom = 3
	tcb.skew = Vector2(Palette.SKEW, 0)
	tier_chip.add_theme_stylebox_override("panel", tcb)
	lh.add_child(tier_chip)
	var tier_txt := PrismUI.italic_title("EZ", 15, Palette.diff_on_color(0))
	tier_chip.add_child(tier_txt)
	last.set_meta("tier_chip", tier_chip)
	last.set_meta("tier_txt", tier_txt)

	# ---- 右下圆环导航 ----
	var nav := HBoxContainer.new()
	nav.position = Vector2(772, 452)
	nav.size = Vector2(460, 150)
	nav.alignment = BoxContainer.ALIGNMENT_END
	nav.add_theme_constant_override("separation", 6)
	_home_root.add_child(nav)

	_nav_item(nav, "grid", "章节", "CHAPTER", func(): _show_screen(Screen.CHAPTER))
	_nav_item(nav, "book", "剧情", "STORY", func(): _open_story())
	_nav_item(nav, "slider", "设置", "SETTINGS", _on_settings)
	_nav_item(nav, "close", "退出", "QUIT", func(): get_tree().quit())
	_nav_play(nav)

	# ---- 底部信息条 ----
	_home_bottom_bar()


func _add_home_stat(parent: Control, label: String, value, accent: Color, id: String) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(96, 30)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var l := PrismUI.tech_label(label, 9, Palette.MUTED)
	l.position = Vector2(0, 0)
	c.add_child(l)
	var v := PrismUI.italic_title(str(value), 15, accent)
	v.position = Vector2(0, 12)
	c.add_child(v)
	# 供存档刷新时定位
	c.set_meta("stat_id", id)
	_stat_labels[id] = v


func _nav_item(parent: Control, icon: String, cn: String, en: String, cb: Callable) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(76, 132)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(c)

	# 图标用自绘矢量而非字形：字体子集裁剪后 ▦ ✕ 这类几何符号常被漏掉，
	#   显示成空白方框。自绘则与字体无关，任何字号都清晰。
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.position = Vector2(9, 0)
	b.size = Vector2(58, 58)
	var icon_draw := NavIcon.new()
	icon_draw.icon = icon
	icon_draw.position = Vector2.ZERO
	icon_draw.size = Vector2(58, 58)
	icon_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 颜色随按钮状态走：默认白，hover/pressed 青
	icon_draw.color = Palette.WHITE
	b.add_child(icon_draw)
	var n := _circle_style(Color(0.047, 0.063, 0.098, 0.72), Color(1, 1, 1, 0.22), 58, 1)
	var h := _circle_style(Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.12), Palette.CYAN, 58, 1)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", _circle_style(Color(0, 0, 0, 0), Palette.CYAN, 58, 2))
	b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
	b.pressed.connect(cb)
	b.set_meta("base_y", b.position.y)
	c.add_child(b)

	b.mouse_entered.connect(func(): icon_draw.color = Palette.CYAN)
	b.mouse_exited.connect(func(): icon_draw.color = Palette.WHITE)
	b.focus_entered.connect(func(): icon_draw.color = Palette.CYAN)
	b.focus_exited.connect(func(): icon_draw.color = Palette.WHITE)

	var cnl := PrismUI.italic_title(cn, 14, Color(1, 1, 1, 0.82))
	cnl.position = Vector2(0, 66)
	cnl.size = Vector2(76, 20)
	cnl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(cnl)

	var enl := PrismUI.tech_label(en, 8, Palette.MUTED)
	enl.position = Vector2(0, 88)
	enl.size = Vector2(76, 14)
	enl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(enl)

	# hover / 焦点上浮
	b.mouse_entered.connect(func(): _hover_lift(b, -7.0))
	b.mouse_exited.connect(func(): _hover_lift(b, 0.0))
	b.focus_entered.connect(func(): _hover_lift(b, -7.0))
	b.focus_exited.connect(func(): _hover_lift(b, 0.0))


## 导航圈里的矢量图标（自绘，不依赖字体字形）
class NavIcon:
	extends Control

	var icon := "grid"
	var color: Color = Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var s := 11.0                       # 图形半尺寸
		var w := 1.8                        # 线宽
		match icon:
			"grid":                      # 四宫格
				for dx in [-1, 1]:
					for dy in [-1, 1]:
						var o := Vector2(dx * (s * 0.28), dy * (s * 0.28))
						draw_rect(Rect2(c + o - Vector2(s * 0.5, s * 0.5), Vector2(s, s)),
							color, false, w)
			"book":                      # 书页（剧情）
				var r := Rect2(c - Vector2(s * 0.62, s * 0.5), Vector2(s * 1.24, s))
				draw_rect(r, color, false, w)
				draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), color, w)
			"slider":                    # 滑杆（设置）
				for i in range(3):
					var y := c.y - s * 0.6 + i * s * 0.6
					draw_line(Vector2(c.x - s * 0.75, y), Vector2(c.x + s * 0.75, y), color, w)
					var knob_x := c.x + (s * 0.45 if i != 1 else -s * 0.45)
					draw_circle(Vector2(knob_x, y), 2.6, color)
			"close":                     # 叉
				var e := s * 0.62
				draw_line(c - Vector2(e, e), c + Vector2(e, e), color, w + 0.4)
				draw_line(c - Vector2(e, -e), c + Vector2(e, -e), color, w + 0.4)


func _nav_play(parent: Control) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(112, 132)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(c)

	var b := Button.new()
	b.text = "▶"
	b.focus_mode = Control.FOCUS_ALL
	b.position = Vector2(14, -6)
	b.size = Vector2(84, 84)
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_color_override("font_color", Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b))
	b.add_theme_color_override("font_hover_color", Color(0.016, 0.063, 0.078))
	b.add_theme_color_override("font_pressed_color", Color(0.016, 0.063, 0.078))
	b.add_theme_stylebox_override("normal", _circle_style(Palette.WHITE, Palette.WHITE, 84, 0))
	b.add_theme_stylebox_override("hover", _circle_style(Palette.CYAN, Palette.CYAN, 84, 0))
	b.add_theme_stylebox_override("pressed", _circle_style(Palette.PINK_HOT, Palette.PINK_HOT, 84, 0))
	b.add_theme_stylebox_override("focus", _circle_style(Color(0, 0, 0, 0), Palette.CYAN, 84, 3))
	b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
	b.pressed.connect(func(): _start(false))
	b.set_meta("base_y", b.position.y)
	c.add_child(b)

	var lbl := PrismUI.italic_title("开始", 17, Palette.WHITE)
	lbl.position = Vector2(0, 92)
	lbl.size = Vector2(112, 22)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(lbl)

	b.mouse_entered.connect(func(): _hover_lift(b, -9.0))
	b.mouse_exited.connect(func(): _hover_lift(b, 0.0))
	b.focus_entered.connect(func(): _hover_lift(b, -9.0))
	b.focus_exited.connect(func(): _hover_lift(b, 0.0))


func _hover_lift(b: Button, dy: float) -> void:
	var base: float = float(b.get_meta("base_y", b.position.y))
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position:y", base + dy, 0.16)


func _circle_style(bg: Color, border: Color, dia: float, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(max(bw, 1))
	if bw == 0:
		sb.border_color = bg
	sb.set_corner_radius_all(int(dia * 0.5))
	var off := dia * 0.22
	sb.content_margin_left = off
	sb.content_margin_right = off
	sb.content_margin_top = dia * 0.12
	sb.content_margin_bottom = dia * 0.12
	return sb


func _home_bottom_bar() -> void:
	var bar := ColorRect.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -34
	bar.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.85)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(bar)

	var line := ColorRect.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -34
	line.offset_bottom = -33
	line.color = Palette.LINE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(line)

	_tip_label = PrismUI.tech_label("", 9, Palette.MUTED)
	_tip_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_tip_label.offset_left = 44
	_tip_label.offset_top = -26
	_tip_label.offset_bottom = -4
	_home_root.add_child(_tip_label)

	var cr := Label.new()
	cr.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cr.offset_left = -700
	cr.offset_right = -44
	cr.offset_top = -26
	cr.offset_bottom = -4
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cr.add_theme_font_size_override("font_size", 9)
	cr.add_theme_color_override("font_color", Color(0.482, 0.514, 0.596, 0.9))
	cr.text = "Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com"
	cr.clip_text = true
	cr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_root.add_child(cr)


# ============================================================ 章节页

func _build_chapters() -> void:
	_chap_root = PrismUI.box(0, 0, W, H)
	_chap_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_chap_root.visible = false
	add_child(_chap_root)

	# ---- 背景空心巨字（章节号，随选择切换）----
	_bg_num = PrismUI.giant_word("00", 420, 3, Color(1, 1, 1, 0.028))
	_bg_num.position = Vector2(830, 96)
	_bg_num.size = Vector2(460, 500)
	_chap_root.add_child(_bg_num)

	# ---- 顶部栏 ----
	var back := PrismUI.icon_button("←", Vector2(52, 42))
	back.position = Vector2(40, 26)
	back.pressed.connect(func():
		Sfx.play_ui("ui_back")
		_show_screen(Screen.HOME))
	back.set_meta("base_y", 26.0)
	back.mouse_entered.connect(func(): _hover_lift(back, -3.0))
	back.mouse_exited.connect(func(): _hover_lift(back, 0.0))
	_chap_root.add_child(back)

	var pt := VBoxContainer.new()
	pt.position = Vector2(112, 22)
	pt.size = Vector2(320, 56)
	pt.add_theme_constant_override("separation", 0)
	pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chap_root.add_child(pt)
	pt.add_child(PrismUI.italic_title("章节选择", 24, Palette.WHITE))
	pt.add_child(PrismUI.tech_label("CHAPTER SELECT — 5 CHAPTERS", 10, Palette.MUTED))

	var tag := PanelContainer.new()
	tag.position = Vector2(1048, 30)
	tag.size = Vector2(192, 38)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(1, 1, 1, 0.04)
	tsb.border_color = Palette.LINE
	tsb.set_border_width_all(1)
	tsb.set_corner_radius_all(0)
	tsb.content_margin_left = 14
	tsb.content_margin_right = 14
	tsb.content_margin_top = 7
	tsb.content_margin_bottom = 7
	tsb.skew = Vector2(Palette.SKEW, 0)
	tag.add_theme_stylebox_override("panel", tsb)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chap_root.add_child(tag)
	var tag_l := PrismUI.tech_label("已解锁 1 / 5", 11, Palette.MUTED)
	tag_l.name = "tag_label"
	tag.add_child(tag_l)

	# ---- 卡片层（横向排布，整体平移实现选中居中）----
	_cards_layer = Control.new()
	_cards_layer.position = Vector2(0, CAROUSEL_Y)
	_cards_layer.size = Vector2(W, CARD_H + 24)
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_chap_root.add_child(_cards_layer)

	for i in range(CHAPTERS.size()):
		var card := _make_chapter_card(i)
		card.position = Vector2(i * (CARD_W + CARD_GAP), 0)
		_cards_layer.add_child(card)
		_card_nodes.append(card)

	# ---- 指示条 ----
	_dots_layer = Control.new()
	_dots_layer.position = Vector2(0, CAROUSEL_Y + CARD_H + 32)
	_dots_layer.size = Vector2(W, 18)
	_dots_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots_layer.draw.connect(_draw_dots)
	_chap_root.add_child(_dots_layer)

	# ---- 详情区 ----
	_build_detail()

	# ---- 底部信息条（章节页也放，保持版权常驻）----
	_bottom_bar_common(_chap_root)


func _bottom_bar_common(root: Control) -> void:
	var bar := ColorRect.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -32
	bar.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)

	var cr := Label.new()
	cr.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cr.offset_left = 44
	cr.offset_right = -44
	cr.offset_top = -24
	cr.offset_bottom = -4
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.add_theme_font_size_override("font_size", 9)
	cr.add_theme_color_override("font_color", Color(0.482, 0.514, 0.596, 0.9))
	cr.text = "Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com"
	cr.clip_text = true
	cr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cr)


func _make_chapter_card(i: int) -> Control:
	var ch: Dictionary = CHAPTERS[i]
	var acc := Color.from_string(str(ch["color"]), Palette.CYAN)
	var unlocked: bool = str(ch["id"]) in GameState.progress.get("unlocked_chapters", ["ch0"])

	var card := Button.new()
	card.name = "card_%d" % i
	card.size = Vector2(CARD_W, CARD_H)
	card.focus_mode = Control.FOCUS_ALL
	card.clip_contents = true
	var st := StyleBoxFlat.new()
	st.bg_color = Palette.PANEL_SOLID
	st.border_color = Palette.LINE
	st.set_border_width_all(1)
	st.set_corner_radius_all(0)
	st.skew = Vector2(Palette.SKEW * 0.83, 0)   # skewX(-10deg)
	card.add_theme_stylebox_override("normal", st)
	var st_h := st.duplicate()
	st_h.border_color = Color(1, 1, 1, 0.5)
	card.add_theme_stylebox_override("hover", st_h)
	card.add_theme_stylebox_override("pressed", st_h)
	var st_d := st.duplicate()
	card.add_theme_stylebox_override("disabled", st_d)
	card.add_theme_stylebox_override("focus", st_h)

	# 背景画（斜切框内 cover 采样）
	var scene_path: String = str(StoryData.BACKGROUNDS.get(_bg_key(str(ch["id"])), ""))
	if ResourceLoader.exists(scene_path):
		PrismUI.skew_cover_image(card, ResourceLoader.load(scene_path),
			Vector2(CARD_W, CARD_H), 1.34, Palette.SKEW * 0.83)

	# 压暗渐变
	PrismUI.shade_overlay(card, Vector2(CARD_W, CARD_H), Color(0.02, 0.03, 0.05),
		0.10, 0.34, 0.16)

	# 顶部：徽标 + 锁定状态
	var badge := PanelContainer.new()
	badge.position = Vector2(26, 14)
	badge.size = Vector2(78, 26)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.02, 0.027, 0.043, 0.72)
	bsb.border_color = acc
	bsb.set_border_width_all(0)
	bsb.border_width_left = 3
	bsb.set_corner_radius_all(0)
	bsb.content_margin_left = 10
	bsb.content_margin_right = 8
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 4
	badge.add_theme_stylebox_override("panel", bsb)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(badge)
	var bl := PrismUI.italic_title("CH " + str(ch["num"]), 12, Palette.WHITE)
	badge.add_child(bl)

	var cnt := PanelContainer.new()
	cnt.name = "song_cnt"
	cnt.position = Vector2(178, 14)
	cnt.size = Vector2(96, 26)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.02, 0.027, 0.043, 0.6)
	csb.set_corner_radius_all(0)
	csb.content_margin_left = 9
	csb.content_margin_right = 9
	csb.content_margin_top = 4
	csb.content_margin_bottom = 4
	cnt.add_theme_stylebox_override("panel", csb)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cnt)
	var cnt_l := PrismUI.tech_label("%d SONG" % ChartLibrary.chapter_song_count(str(ch["id"])),
		9, Color(1, 1, 1, 0.85))
	cnt_l.name = "cnt_label"
	cnt.add_child(cnt_l)

	# 底部：标题 + 英文 + 进度
	var bt := VBoxContainer.new()
	bt.position = Vector2(26, 108)
	bt.size = Vector2(CARD_W - 60, 70)
	bt.add_theme_constant_override("separation", 1)
	bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bt)

	var tt := PrismUI.italic_title(str(ch["title"]), 26, Palette.WHITE)
	bt.add_child(tt)
	var en := PrismUI.tech_label(str(ch["title_en"]), 9, acc)
	bt.add_child(en)

	var prog := Control.new()
	prog.custom_minimum_size = Vector2(CARD_W - 66, 12)
	prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog.draw.connect(func(): _draw_card_progress(prog, i))
	bt.add_child(prog)

	# 锁定遮罩
	if not unlocked:
		var mask := ColorRect.new()
		mask.position = Vector2(0, 0)
		mask.size = Vector2(CARD_W, CARD_H)
		mask.color = Color(0.02, 0.027, 0.043, 0.60)
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mask)
		var lock := PrismUI.italic_title("未解锁", 22, Palette.WHITE)
		lock.position = Vector2(0, 70)
		lock.size = Vector2(CARD_W, 30)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(lock)
		var lk := PrismUI.tech_label("通关前一章后开放", 10, Palette.MUTED)
		lk.position = Vector2(0, 100)
		lk.size = Vector2(CARD_W, 16)
		lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(lk)
		card.disabled = true
	else:
		card.focus_entered.connect(func():
			Sfx.play_ui("ui_move")
			_select(i))
		card.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			_select(i))
		card.mouse_entered.connect(func():
			if not card.disabled:
				_select(i))

	card.set_meta("acc", acc)
	return card


## draw 信号不传画布，故由闭包捕获节点（ci）与索引（i）
func _draw_card_progress(ci: CanvasItem, i: int) -> void:
	var ch: Dictionary = CHAPTERS[i]
	# 进度条：底槽 + 青色填充
	var w := (CARD_W - 66.0)
	ci.draw_rect(Rect2(0, 4, w, 3), Color(1, 1, 1, 0.16))
	var ratio := _chapter_ratio(str(ch["id"]))
	if ratio > 0.0:
		var fill_w := maxf(4.0, w * ratio)
		ci.draw_rect(Rect2(0, 4, fill_w, 3), Palette.CYAN)


func _draw_dots() -> void:
	if _dots_layer.size.x < 1.0:
		return
	var n := CHAPTERS.size()
	var dw := 38.0
	var gap := 11.0
	var total := n * dw + (n - 1) * gap
	var x0 := CAROUSEL_CX - total * 0.5
	for i in range(n):
		var x := x0 + i * (dw + gap)
		if i == _sel:
			_dots_layer.draw_rect(Rect2(x, 0, dw, 4), Palette.CYAN)
		else:
			_dots_layer.draw_rect(Rect2(x, 0, dw, 4), Color(1, 1, 1, 0.18))


func _build_detail() -> void:
	var d := Control.new()
	d.position = Vector2(44, 396)
	d.size = Vector2(W - 88, 236)
	d.mouse_filter = Control.MOUSE_FILTER_PASS
	_chap_root.add_child(d)

	# 左：编号 + 标题 + 描述 + meta
	var left := Control.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(left)

	_detail_num = PrismUI.giant_word("00", 96, 2, Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.20))
	_detail_num.position = Vector2(-4, -22)
	_detail_num.size = Vector2(140, 110)
	left.add_child(_detail_num)

	_detail_title = PrismUI.italic_title("", 40, Palette.WHITE)
	_detail_title.position = Vector2(140, 4)
	left.add_child(_detail_title)

	_detail_en = PrismUI.tech_label("", 11, Palette.CYAN)
	_detail_en.position = Vector2(144, 54)
	left.add_child(_detail_en)

	_detail_desc = Label.new()
	_detail_desc.position = Vector2(0, 92)
	_detail_desc.size = Vector2(720, 70)
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 14)
	_detail_desc.add_theme_color_override("font_color", Color(0.667, 0.702, 0.773))
	_detail_desc.add_theme_constant_override("line_spacing", 5)
	_detail_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_detail_desc)

	_detail_meta = PrismUI.tech_label("", 10, Palette.MUTED)
	_detail_meta.position = Vector2(0, 154)
	left.add_child(_detail_meta)

	# 右：难度 chip + 开始按钮
	var r := HBoxContainer.new()
	r.position = Vector2(760, 40)
	r.size = Vector2(436, 130)
	r.alignment = BoxContainer.ALIGNMENT_END
	r.add_theme_constant_override("separation", 22)
	d.add_child(r)

	_detail_tier_chip = PanelContainer.new()
	_detail_tier_chip.custom_minimum_size = Vector2(106, 104)
	_detail_tier_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tcsb := Palette.accent_top_panel(Palette.PANEL_SOLID, Palette.DIFF_EZ, 5,
		Vector4(14, 14, 14, 14))
	tcsb.skew = Vector2(Palette.SKEW * 0.67, 0)
	_detail_tier_chip.add_theme_stylebox_override("panel", tcsb)
	r.add_child(_detail_tier_chip)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	_detail_tier_chip.add_child(tv)
	_detail_tier = PrismUI.italic_title("EZ", 15, Palette.DIFF_EZ)
	tv.add_child(_detail_tier)
	var tl := PrismUI.italic_title("7", 44, Palette.WHITE)
	tv.add_child(tl)
	_detail_tier_chip.set_meta("lv_label", tl)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(vb)

	_start_btn = PrismUI.slant_button("开始通关  ▶", Palette.CYAN, PrismUI.Btn.PRIMARY,
		Vector2(212, 72), 20)
	_start_btn.pressed.connect(func(): _start(false))
	vb.add_child(_start_btn)   # 容器内布局，不做位移式 hover（会被 container 覆写）

	var story_btn := PrismUI.slant_button("仅看剧情", Palette.CYAN, PrismUI.Btn.GHOST,
		Vector2(212, 42), 15)
	story_btn.pressed.connect(func(): _start(true))
	vb.add_child(story_btn)


# ============================================================ 交互

func _select(i: int) -> void:
	if i == _sel:
		return
	_sel = i
	_update_detail()
	_animate_carousel()


func _animate_carousel() -> void:
	# 杀掉上一轮补间：重复调用时两个 tween 同时改 position，卡片会停在中途
	if _car_tween and _car_tween.is_valid():
		_car_tween.kill()

	var target := CAROUSEL_CX - CARD_W * 0.5 - _sel * (CARD_W + CARD_GAP)
	_car_tween = create_tween()
	_car_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_car_tween.tween_property(_cards_layer, "position:x", target, 0.42)

	# 卡片缩放 / 明暗（与轮播用同一个 tween 的并行轨道，保证同步收尾）
	for i in range(_card_nodes.size()):
		var c: Control = _card_nodes[i]
		var sel := i == _sel
		var s := 1.0 if sel else 0.86
		_car_tween.parallel().tween_property(c, "scale", Vector2(s, s), 0.42)
		_car_tween.parallel().tween_property(c, "modulate",
			Color(1, 1, 1, 1) if sel else Color(0.62, 0.65, 0.72, 1), 0.42)
		c.z_index = 3 if sel else 0
	_dots_layer.queue_redraw()


func _update_detail() -> void:
	var ch: Dictionary = CHAPTERS[_sel]
	var acc := Color.from_string(str(ch["color"]), Palette.CYAN)
	var meta: Dictionary = StoryData.CHARACTERS.get(ch["char"], {})
	var cm := ChartLibrary.chapter_chart(str(ch["id"]))
	var song_cnt := ChartLibrary.chapter_song_count(str(ch["id"]))
	var song: String = str(cm.get("title", "—"))
	var composer: String = str(cm.get("composer", cm.get("artist", "—")))
	var tier: int = int(ch["tier"])

	_bg_num.text = str(ch["num"])
	_detail_num.text = str(ch["num"])
	_detail_title.text = str(ch["title"])
	_detail_title.add_theme_color_override("font_color", Palette.WHITE)
	_detail_en.text = str(ch["title_en"])
	_detail_en.add_theme_color_override("font_color", acc)
	_detail_desc.text = str(ch["desc"])
	_detail_meta.text = "主角 %s · %s   |   %d 首曲目   |   主线 %s — %s" % [
		meta.get("name", "—"), meta.get("name_en", ""), song_cnt, song, composer]

	_detail_tier.text = Palette.diff_name(tier)
	_detail_tier.add_theme_color_override("font_color", Palette.diff_color(tier))
	var lv: Label = _detail_tier_chip.get_meta("lv_label")
	if lv:
		lv.text = str(ch["level"])
	# 顶部色条随难度色变化
	var tcsb := Palette.accent_top_panel(Palette.PANEL_SOLID, Palette.diff_color(tier), 5,
		Vector4(14, 14, 14, 14))
	tcsb.skew = Vector2(Palette.SKEW * 0.67, 0)
	_detail_tier_chip.add_theme_stylebox_override("panel", tcsb)

	GameState.set_setting("last_chapter", str(ch["id"]))
	# 卡片缩放中心的 0 点修正（Button 缩放以左上为锚，需要设 pivot）
	for c in _card_nodes:
		c.pivot_offset = Vector2(CARD_W, CARD_H) * 0.5


func _refresh_all() -> void:
	# 主页立绘 = 当前选中角色
	var ch: Dictionary = CHAPTERS[_sel]
	_apply_home_chapter(ch)
	_animate_carousel()
	_update_detail()
	var unlocked: Array = GameState.progress.get("unlocked_chapters", ["ch0"])
	for i in range(_card_nodes.size()):
		var c: Control = _card_nodes[i]
		c.disabled = str(CHAPTERS[i]["id"]) not in unlocked
		if str(CHAPTERS[i]["id"]) not in unlocked:
			continue
		var idx := i
		if not c.focus_entered.is_connected(_on_card_focus):
			c.focus_entered.connect(_on_card_focus.bind(idx))


func _on_card_focus(i: int) -> void:
	Sfx.play_ui("ui_move")
	_select(i)


func _apply_home_chapter(ch: Dictionary) -> void:
	var meta: Dictionary = StoryData.CHARACTERS.get(ch["char"], {})
	var acc := Color.from_string(str(ch["color"]), Palette.CYAN)
	# 立绘
	var art: String = str(meta.get("art", ""))
	if art != "" and ResourceLoader.exists(art):
		_home_hero.texture = ResourceLoader.load(art)
	# 巨字背景 = 章节英文名的首词
	_home_giant.text = str(ch["title_en"]).split(" ")[0]
	# 玩家卡头像：从立绘上裁出头肩区域
	if _home_ava and art != "" and ResourceLoader.exists(art):
		var src: Texture2D = ResourceLoader.load(art)
		if src:
			_home_ava.texture = _face_crop(src, art.get_file().get_basename())
	# 上次游玩卡
	var cm := ChartLibrary.chapter_chart(str(ch["id"]))
	for c in _home_root.get_children():
		if c.has_meta("title"):
			var tl: Label = c.get_meta("title")
			tl.text = str(cm.get("title", "—"))
			_home_chapter_line.text = "CH %s · %s   |   %s" % [
				ch["num"], ch["title"], str(cm.get("composer", cm.get("artist", "")))]
			var a: TextureRect = c.get_meta("art")
			var bk: String = str(StoryData.BACKGROUNDS.get(_bg_key(str(ch["id"])), ""))
			if bk != "" and ResourceLoader.exists(bk):
				a.texture = ResourceLoader.load(bk)
			var tier := int(ch["tier"])
			var chip: PanelContainer = c.get_meta("tier_chip")
			var txt: Label = c.get_meta("tier_txt")
			if chip and txt:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Palette.diff_color(tier)
				sb.set_corner_radius_all(0)
				sb.content_margin_left = 9
				sb.content_margin_right = 9
				sb.content_margin_top = 3
				sb.content_margin_bottom = 3
				sb.skew = Vector2(Palette.SKEW, 0)
				chip.add_theme_stylebox_override("panel", sb)
				txt.text = Palette.diff_name(tier)
				txt.add_theme_color_override("font_color", Palette.diff_on_color(tier))
			break
	# 底部提示
	var n_songs := ChartLibrary.chapter_song_count(str(ch["id"]))
	_tip_label.text = "▌ 当前选中  CH %s · %s   —   %d 首曲目 · 主线 %s" % [
		ch["num"], ch["title"], n_songs, str(cm.get("title", "—"))]


## 从立绘上裁出「头肩」区域做头像。
##
## 为什么不能用固定比例：五张立绘的构图与画幅差异极大 ——
##   linche 789×1233（胸像，头占上部 38%）
##   echo   966×832 （横构图，头占上部 63%）
##   verity 832×1223（全身，头只占 23%）
## 套同一个公式必然有的是「只剩头发」、有的是「整张缩小塞不进」。
## 因此这里按角色分别给出归一化裁切框 [x0, y0, x1, y1]，再在其中取正方形。
## 用 AtlasTexture 只做区域引用，不生成新文件、不额外占显存。
const FACE_CROP := {
	"linche": Vector4(0.20, 0.010, 0.78, 0.382),
	"suwei": Vector4(0.18, 0.010, 0.82, 0.539),
	"echo": Vector4(0.20, 0.008, 0.74, 0.635),
	"zero": Vector4(0.15, 0.015, 0.79, 0.452),
	"verity": Vector4(0.38, 0.055, 0.87, 0.388),
}
const FACE_CROP_DEFAULT := Vector4(0.18, 0.012, 0.80, 0.52)


func _face_crop(src: Texture2D, key: String) -> AtlasTexture:
	var box: Vector4 = FACE_CROP.get(key, FACE_CROP_DEFAULT)
	var w := float(src.get_width())
	var h := float(src.get_height())
	var x0 := box.x * w
	var y0 := box.y * h
	var bw := (box.z - box.x) * w
	var bh := (box.w - box.y) * h
	var side := minf(bw, bh)                       # 取方形，避免拉伸
	var cx := x0 + bw * 0.5
	var cy := y0 + bh * 0.5
	var at := AtlasTexture.new()
	at.atlas = src
	at.region = Rect2(cx - side * 0.5, cy - side * 0.5, side, side)
	return at


func _start(story_only: bool) -> void:
	var ch: Dictionary = CHAPTERS[_sel]
	Sfx.play_ui("ui_confirm")
	GameState.set_setting("last_chapter", str(ch["id"]))
	# 新章节进入时清掉旧曲目定位，让 slot0 起手（避免跨章串曲）
	GameState.set_setting("last_song", "")
	GameState.set_setting("last_slot", 0)
	GameState.set_setting("story_only", story_only)
	get_tree().change_scene_to_file("res://src/story/StoryScene.tscn")


## 主页圆环导航的「剧情」按钮：直接按当前选中章节进剧情
func _open_story() -> void:
	_start(true)


func _on_settings() -> void:
	get_tree().change_scene_to_file("res://src/ui/SettingsScene.tscn")


# ============================================================ 工具

func _bg_key(chapter_id: String) -> String:
	match chapter_id:
		"ch0": return "city"
		"ch1": return "rift"
		"ch2": return "lab"
		"ch3": return "void"
		"ch4": return "sanctum"
	return "rift"


## 章节最佳成绩 → 0..1 进度
func _chapter_ratio(chapter_id: String) -> float:
	var cp: Dictionary = GameState.progress.get("chapter_progress", {}).get(chapter_id, {})
	var best: int = int(cp.get("best_score", 0))
	if best <= 0:
		return 0.0
	var cm := ChartLibrary.chapter_chart(chapter_id)
	var notes: int = int(cm.get("notes", []).size())
	if notes <= 0:
		return 0.0
	return clampf(float(best) / (float(notes) * 1000.0), 0.0, 1.0)


func _cleared_count() -> int:
	var n := 0
	var cp: Dictionary = GameState.progress.get("chapter_progress", {})
	for k in cp.keys():
		if int(cp[k].get("best_score", 0)) > 0:
			n += 1
	return n


func _process(delta: float) -> void:
	_t += delta
	# 主页立绘呼吸浮动（PRISM floatChar）
	if _home_hero and _home_root.visible:
		var dy := sin(_t * 0.95) * 7.0
		_home_hero.position.y = 96.0 + dy
	# 巨字极缓漂移
	if _home_giant and _home_root.visible:
		_home_giant.position.x = 880.0 + sin(_t * 0.25) * 10.0


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not (ev as InputEventKey).pressed:
		return
	var k := (ev as InputEventKey).keycode
	if k == KEY_ESCAPE:
		if _screen == Screen.CHAPTER:
			Sfx.play_ui("ui_back")
			_show_screen(Screen.HOME)
		else:
			get_tree().quit()
	elif _screen == Screen.CHAPTER:
		if k == KEY_LEFT:
			_select(maxi(0, _sel - 1))
		elif k == KEY_RIGHT:
			_select(mini(CHAPTERS.size() - 1, _sel + 1))
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			_start(false)
