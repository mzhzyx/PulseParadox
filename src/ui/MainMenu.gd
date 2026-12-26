class_name MainMenu
extends Control
## 主菜单：标题、章节选择、设置入口
##
## 视觉：浅色纸面 + 墨线卡片（参考官方章节页的斜切/分格语言）
## 章节卡片直接标注曲名与原作者署名。

const CHAPTERS := [
	{
		"id": "ch0", "num": "00", "title": "静默的频率", "title_en": "SILENT FREQUENCY",
		"char": "linche", "difficulty": 5,
		"desc": "2147 年。她听见了死人的心跳，然后听见了第一个不该存在的声音。",
		"color": "#1B6F8C",
	},
	{
		"id": "ch1", "num": "01", "title": "边界协议", "title_en": "BOUNDARY PROTOCOL",
		"char": "suwei", "difficulty": 7,
		"desc": "零点档案被教团夺走。二十年前的实验，还有第二个人没被记录。",
		"color": "#2F5FA8",
	},
	{
		"id": "ch2", "num": "02", "title": "归一", "title_en": "CONVERGENCE",
		"char": "verity", "difficulty": 9,
		"desc": "维里蒂上传到了 90%，然后停住了。剩下那 10% 不同意。",
		"color": "#8B3FA8",
	},
	{
		"id": "ch3", "num": "03", "title": "裂隙行者", "title_en": "THE ONE WHO WALKS",
		"char": "echo", "difficulty": 11,
		"desc": "两条路她都能背下来。一条通向零活着，一条通向零不存在。",
		"color": "#1F7A63",
	},
	{
		"id": "ch4", "num": "04", "title": "第一次回声", "title_en": "FIRST ECHO",
		"char": "zero", "difficulty": 13,
		"desc": "两首曲子叠在一起。不是消灭谁，是让所有人同时听见彼此。",
		"color": "#5B4E9E",
	},
]

var _bg: TextureRect
var _logo: Label
var _subtitle: Label
var _chapter_list: VBoxContainer
var _panel: PanelContainer
var _t := 0.0
var _char_sprite: TextureRect
var _char_name: Label
var _char_desc: Label
var _char_composer: Label
var _status_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh_chapters()
	# 默认选中第一章，右侧展示面板不留空
	if CHAPTERS.size() > 0:
		_show_chapter(CHAPTERS[0])
	Music.play_music("res://assets/music/menu_bgm.ogg")


func _build() -> void:
	# 纸面底
	var base := ColorRect.new()
	base.color = Palette.PAPER
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)

	# 背景插画（压成极淡的水印）
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.modulate = Color(1, 1, 1, 0.13)
	add_child(_bg)

	var cover_path := "res://assets/art/hd/city.png"
	if ResourceLoader.exists(cover_path):
		_bg.texture = ResourceLoader.load(cover_path)

	# 顶部标题区
	var title_box := VBoxContainer.new()
	title_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_box.anchor_left = 0.06
	title_box.anchor_right = 0.94
	title_box.offset_top = 40
	title_box.offset_bottom = 270
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 4)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)

	# 标题横幅（手绘波纹带）
	var banner_path := "res://assets/art/hd/logo.png"
	if ResourceLoader.exists(banner_path):
		var banner := TextureRect.new()
		banner.texture = ResourceLoader.load(banner_path)
		banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		banner.custom_minimum_size = Vector2(0, 120)
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_box.add_child(banner)

	_logo = Label.new()
	_logo.text = "PULSE  PARADOX"
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo.add_theme_font_size_override("font_size", 54)
	_logo.add_theme_color_override("font_color", Palette.INK)
	_logo.add_theme_color_override("font_shadow_color", Color(Palette.TEAL.r, Palette.TEAL.g, Palette.TEAL.b, 0.55))
	_logo.add_theme_constant_override("shadow_offset_x", 0)
	_logo.add_theme_constant_override("shadow_offset_y", 0)
	_logo.add_theme_constant_override("shadow_outline_size", 12)
	title_box.add_child(_logo)

	_subtitle = Label.new()
	_subtitle.text = "脉 搏 悖 论   ·   RESONANCE  LAYER"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 19)
	_subtitle.add_theme_color_override("font_color", Palette.TEAL)
	title_box.add_child(_subtitle)

	# 左侧章节列表
	_chapter_list = VBoxContainer.new()
	_chapter_list.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_chapter_list.anchor_left = 0.06
	_chapter_list.anchor_right = 0.56
	_chapter_list.offset_top = 280
	_chapter_list.offset_bottom = 980
	_chapter_list.add_theme_constant_override("separation", 10)
	add_child(_chapter_list)

	# 右侧角色展示面板
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.anchor_left = 0.60
	_panel.anchor_right = 0.94
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = 300
	_panel.offset_bottom = -180
	_panel.clip_contents = true
	_panel.add_theme_stylebox_override("panel", _tech_panel_style())
	add_child(_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	_panel.add_child(pv)

	_char_sprite = TextureRect.new()
	_char_sprite.custom_minimum_size = Vector2(0, 420)
	_char_sprite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_char_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_char_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pv.add_child(_char_sprite)

	_char_name = Label.new()
	_char_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_char_name.add_theme_font_size_override("font_size", 26)
	pv.add_child(_char_name)

	_char_composer = Label.new()
	_char_composer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_char_composer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_char_composer.add_theme_font_size_override("font_size", 12)
	_char_composer.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	pv.add_child(_char_composer)

	_char_desc = Label.new()
	_char_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_char_desc.add_theme_font_size_override("font_size", 15)
	_char_desc.add_theme_color_override("font_color", Palette.TEXT)
	_char_desc.add_theme_constant_override("line_spacing", 4)
	pv.add_child(_char_desc)

	# 底部按钮行
	var bottom := HBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.anchor_left = 0.06
	bottom.anchor_right = 0.94
	bottom.offset_top = -140
	bottom.offset_bottom = -70
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 20)
	add_child(bottom)

	_mk_button(bottom, "▶  开始游戏", _on_start)
	_mk_button(bottom, "设置", _on_settings, "res://assets/ui/icons/gear.png")
	_mk_button(bottom, "退出", func(): get_tree().quit(), "res://assets/ui/icons/exit.png")

	_status_label = Label.new()
	_status_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status_label.anchor_left = 0.06
	_status_label.anchor_right = 0.94
	_status_label.offset_top = -60
	_status_label.offset_bottom = -32
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	add_child(_status_label)

	# 版权/联系方式标注（常驻最底部）
	var copyright := Label.new()
	copyright.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	copyright.anchor_left = 0.02
	copyright.anchor_right = 0.98
	copyright.offset_top = -26
	copyright.offset_bottom = -6
	copyright.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copyright.add_theme_font_size_override("font_size", 10)
	copyright.add_theme_color_override("font_color", Color(0.55, 0.57, 0.62, 0.85))
	copyright.text = "Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com"
	copyright.clip_text = true
	copyright.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(copyright)


func _tech_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.984, 0.969, 0.937, 0.93)
	sb.border_color = Palette.INK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0.169, 0.184, 0.243, 0.16)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	return sb


func _mk_button(parent: Control, text: String, cb: Callable, icon_path: String = "") -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170, 52)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", Palette.TEXT)
	b.add_theme_color_override("font_hover_color", Palette.TEAL)
	b.add_theme_color_override("font_pressed_color", Palette.PINK)
	b.add_theme_stylebox_override("normal", Palette.button_style(Color(0.984, 0.969, 0.937, 0.95), Palette.INK))
	b.add_theme_stylebox_override("hover", Palette.button_style(Color(0.949, 0.929, 0.886, 1.0), Palette.TEAL))
	b.add_theme_stylebox_override("pressed", Palette.button_style(Color(0.910, 0.886, 0.839, 1.0), Palette.PINK))
	b.add_theme_stylebox_override("focus", Palette.button_style(Color(1, 1, 1, 0.0), Palette.TEAL))
	b.pressed.connect(cb)
	b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
	if icon_path != "" and ResourceLoader.exists(icon_path):
		b.icon = ResourceLoader.load(icon_path)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 26)
	parent.add_child(b)


func _refresh_chapters() -> void:
	for c in _chapter_list.get_children():
		c.queue_free()
	var unlocked: Array = GameState.progress.get("unlocked_chapters", ["ch0"])
	for ch in CHAPTERS:
		_chapter_list.add_child(_make_chapter_row(ch, ch["id"] in unlocked))


func _make_chapter_row(ch: Dictionary, unlocked: bool) -> Control:
	var chart_meta := ChartLibrary.chapter_chart(str(ch["id"]))
	var song: String = str(chart_meta.get("title", "—"))
	var composer: String = str(chart_meta.get("composer", chart_meta.get("artist", "—")))

	var b := Button.new()
	# 曲名/作者完整信息放 tooltip，卡片内只放章节名与难度，避免窄卡片反复截断
	b.tooltip_text = "本关曲目：%s — %s" % [song, composer]
	b.custom_minimum_size = Vector2(0, 86)
	b.disabled = not unlocked
	b.flat = false
	b.add_theme_stylebox_override("normal",
		_chapter_style(Palette.CARD_ALPHA if unlocked else Color(0.949, 0.929, 0.886, 0.7),
			Palette.INK if unlocked else Color(0.6, 0.62, 0.66)))
	b.add_theme_stylebox_override("hover", _chapter_style(Palette.CARD_ALPHA, Palette.TEAL))
	b.add_theme_stylebox_override("pressed", _chapter_style(Palette.PAPER, Palette.PINK))
	b.add_theme_stylebox_override("disabled",
		_chapter_style(Color(0.949, 0.929, 0.886, 0.7), Color(0.6, 0.62, 0.66)))
	b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
	b.pressed.connect(func(): _on_chapter_pressed(ch))

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 14
	hb.offset_right = -14
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)

	# 章节色标
	var chip := ColorRect.new()
	chip.color = Color.from_string(ch["color"], Palette.INK)
	chip.custom_minimum_size = Vector2(5, 0)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(chip)

	var num := Label.new()
	num.text = ch["num"]
	num.add_theme_font_size_override("font_size", 32)
	num.add_theme_color_override("font_color", Color.from_string(ch["color"], Palette.INK))
	num.custom_minimum_size = Vector2(56, 0)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(num)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	# 卡片可用宽度约 160px，"中文 + 英文"挤一行必然被截断，
	# 拆成中文一行、英文一行；数字编号已独立成列，不再重复
	var title := Label.new()
	title.text = ch["title"]
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Palette.TEXT if unlocked else Color(0.55, 0.58, 0.62))
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(title)

	var title_en := Label.new()
	title_en.text = ch["title_en"]
	title_en.add_theme_font_size_override("font_size", 11)
	title_en.add_theme_color_override("font_color",
		Palette.INK_SOFT if unlocked else Color(0.62, 0.64, 0.68))
	title_en.clip_text = true
	title_en.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(title_en)

	# 曲名/作者在右下角角色信息卡里已有完整展示，此处只留难度，避免重复被截断
	var meta := Label.new()
	var diff: int = ch["difficulty"]
	var stars := ""
	for i in range(13):
		stars += "◆" if i < diff else "◇"
	meta.text = "难度 %s" % stars
	meta.add_theme_font_size_override("font_size", 10)
	meta.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	meta.clip_text = true
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(meta)

	if not unlocked:
		var lock := TextureRect.new()
		lock.texture = _load_tex("res://assets/ui/icons/lock.png")
		lock.custom_minimum_size = Vector2(26, 26)
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lock.modulate = Color(0.55, 0.5, 0.52, 0.9)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lock)

	return b


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path)
	return null


func _chapter_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _on_chapter_pressed(ch: Dictionary) -> void:
	Sfx.play_ui("ui_confirm")
	_show_chapter(ch)


func _show_chapter(ch: Dictionary) -> void:
	var meta: Dictionary = StoryData.CHARACTERS.get(ch["char"], {})
	var chart_meta := ChartLibrary.chapter_chart(str(ch["id"]))
	var song: String = str(chart_meta.get("title", "—"))
	var composer: String = str(chart_meta.get("composer", chart_meta.get("artist", "—")))
	_char_name.text = "%s   %s" % [meta.get("name", ""), meta.get("name_en", "")]
	_char_name.add_theme_color_override("font_color", Color.from_string(ch["color"], Palette.INK))
	_char_composer.text = "本关曲目：%s —— 原作者 %s" % [song, composer]
	_char_desc.text = ch["desc"]
	var art: String = meta.get("art", "")
	if art != "" and ResourceLoader.exists(art):
		_char_sprite.texture = ResourceLoader.load(art)
	# 保存待选章节
	GameState.set_setting("last_chapter", ch["id"])
	_status_label.text = "准备进入：%s / %s" % [ch["title"], song]


func _on_start() -> void:
	Sfx.play_ui("ui_confirm")
	get_tree().change_scene_to_file("res://src/story/StoryScene.tscn")


func _on_settings() -> void:
	Sfx.play_ui("ui_confirm")
	get_tree().change_scene_to_file("res://src/ui/SettingsScene.tscn")


func _process(delta: float) -> void:
	_t += delta
	if _logo:
		# 呼吸辉光
		var glow := 0.35 + 0.30 * sin(_t * 1.6)
		_logo.add_theme_color_override("font_shadow_color",
			Color(Palette.TEAL.r, Palette.TEAL.g, Palette.TEAL.b, glow))
	if _bg:
		# 缓慢推近
		_bg.pivot_offset = _bg.size * 0.5
		_bg.scale = _bg.scale.lerp(Vector2(1.06, 1.06), delta * 0.6)
