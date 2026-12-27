class_name SettingsScene
extends Control
## 设置页（横屏 1280×720）：音量 / 判定偏移 / 音符速度 / 判定线角色 / 谱面导入
## 左栏：标题与角色、导入；右栏：参数卡片 + 返回。

var _music_slider: HSlider
var _sfx_slider: HSlider
var _offset_slider: HSlider
var _speed_slider: HSlider
var _offset_value: Label
var _speed_value: Label
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 顶部霓虹细带
	var top_line := ColorRect.new()
	top_line.color = Palette.STROKE
	top_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_line.offset_bottom = 3
	add_child(top_line)

	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 58
	root.offset_right = -58
	root.offset_top = 44
	root.offset_bottom = -40
	root.add_theme_constant_override("separation", 46)
	add_child(root)

	# ================= 左栏：标题 / 角色 / 导入 =================
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(368, 0)
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)

	var title := Label.new()
	title.text = "设置"
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Palette.INK)
	left.add_child(title)

	var sub := Label.new()
	sub.text = "SETTINGS"
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Palette.TEAL)
	left.add_child(sub)

	var hint := Label.new()
	hint.text = "音量 · 判定偏移 · 音符速度\n改动即时生效并自动保存"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	left.add_child(hint)

	left.add_child(_spacer(14))

	var char_title := Label.new()
	char_title.text = "判定线角色  ·  CHARACTER"
	char_title.add_theme_font_size_override("font_size", 14)
	char_title.add_theme_color_override("font_color", Palette.INK_SOFT)
	left.add_child(char_title)

	var char_grid := GridContainer.new()
	char_grid.columns = 3
	char_grid.add_theme_constant_override("h_separation", 8)
	char_grid.add_theme_constant_override("v_separation", 8)
	left.add_child(char_grid)
	var chars := [["linche", "林澈"], ["zero", "零"], ["suwei", "苏薇"],
		["verity", "维蒂"], ["echo", "回声"]]
	for c in chars:
		var b := Button.new()
		b.text = c[1]
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		_style_button(b)
		var cid: String = c[0]
		b.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			GameState.set_setting("character", cid))
		char_grid.add_child(b)

	left.add_child(_spacer(10))

	var import_btn := Button.new()
	import_btn.text = "导入谱面（.ppz）"
	import_btn.custom_minimum_size = Vector2(0, 46)
	import_btn.add_theme_font_size_override("font_size", 15)
	_style_button(import_btn)
	import_btn.pressed.connect(_on_import)
	left.add_child(import_btn)

	left.add_child(_spacer())

	_status = Label.new()
	_status.text = "就绪"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	left.add_child(_status)

	# ================= 右栏：参数卡片 + 返回 =================
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	root.add_child(right)

	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",
		Palette.card_style(Palette.CARD_ALPHA, Palette.STROKE, 2, 10))
	right.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 14)
	card.add_child(cv)

	cv.add_child(_section_label("音频  ·  AUDIO"))
	_music_slider = _add_slider(cv, "背景音乐音量",
		float(GameState.settings["music_volume"]), 0.0, 1.0, 0.05)
	_music_slider.value_changed.connect(func(v: float):
		GameState.set_setting("music_volume", v)
		GameState.apply_audio())

	_sfx_slider = _add_slider(cv, "音效音量",
		float(GameState.settings["sfx_volume"]), 0.0, 1.0, 0.05)
	_sfx_slider.value_changed.connect(func(v: float):
		GameState.set_setting("sfx_volume", v)
		GameState.apply_audio())

	cv.add_child(_spacer(4))
	cv.add_child(_section_label("判定  ·  JUDGEMENT"))

	_offset_slider = _add_slider(cv, "判定偏移（毫秒）",
		float(GameState.settings["offset_ms"]), -200.0, 200.0, 5.0)
	_offset_value = cv.get_child(cv.get_child_count() - 1).get_child(0).get_child(1)
	_offset_value.text = "%+.0f ms" % float(GameState.settings["offset_ms"])
	_offset_slider.value_changed.connect(func(v: float):
		GameState.set_setting("offset_ms", v)
		_offset_value.text = "%+.0f ms" % v)

	_speed_slider = _add_slider(cv, "音符速度",
		float(GameState.settings["note_speed"]), 0.5, 2.0, 0.05)
	_speed_value = cv.get_child(cv.get_child_count() - 1).get_child(0).get_child(1)
	_speed_value.text = "%.2f×" % float(GameState.settings["note_speed"])
	_speed_slider.value_changed.connect(func(v: float):
		GameState.set_setting("note_speed", v)
		_speed_value.text = "%.2f×" % v)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	right.add_child(bottom)

	var reset := Button.new()
	reset.text = "恢复默认"
	reset.custom_minimum_size = Vector2(160, 48)
	reset.add_theme_font_size_override("font_size", 15)
	_style_button(reset)
	reset.pressed.connect(_on_reset)
	bottom.add_child(reset)

	var back := Button.new()
	back.text = "返回主菜单"
	back.custom_minimum_size = Vector2(0, 48)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.add_theme_font_size_override("font_size", 15)
	_style_button(back)
	back.pressed.connect(func():
		Sfx.play_ui("ui_back")
		get_tree().change_scene_to_file("res://src/ui/Main.tscn"))
	bottom.add_child(back)


func _section_label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Palette.TEAL)
	return l


func _spacer(h: float = 0.0) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h > 0.0:
		s.custom_minimum_size = Vector2(0, h)
	else:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


func _add_slider(parent: Control, label_text: String, value: float,
		mn: float, mx: float, step: float) -> HSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	var l := Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Palette.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var v := Label.new()
	v.text = ""
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size = Vector2(96, 0)
	v.add_theme_font_size_override("font_size", 15)
	v.add_theme_color_override("font_color", Palette.TEAL)
	head.add_child(v)

	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 26)
	row.add_child(s)
	return s


func _style_button(b: Button) -> void:
	b.add_theme_color_override("font_color", Palette.TEXT)
	b.add_theme_color_override("font_hover_color", Palette.TEAL)
	b.add_theme_color_override("font_pressed_color", Palette.PINK)
	b.add_theme_stylebox_override("normal", Palette.button_style(Palette.CARD, Palette.INK))
	b.add_theme_stylebox_override("hover", Palette.button_style(Palette.PAPER, Palette.TEAL))
	b.add_theme_stylebox_override("pressed", Palette.button_style(Palette.PAPER_DEEP, Palette.PINK))
	b.add_theme_stylebox_override("focus", Palette.button_style(Color(1, 1, 1, 0.0), Palette.TEAL))


func _on_reset() -> void:
	Sfx.play_ui("ui_back")
	GameState.set_setting("music_volume", 0.8)
	GameState.set_setting("sfx_volume", 0.8)
	GameState.set_setting("offset_ms", 0.0)
	GameState.set_setting("note_speed", 1.0)
	_music_slider.value = 0.8
	_sfx_slider.value = 0.8
	_offset_slider.value = 0.0
	_speed_slider.value = 1.0
	GameState.apply_audio()
	_status.text = "已恢复默认设置"
	_status.add_theme_color_override("font_color", Palette.GREEN)


func _on_import() -> void:
	Sfx.play_ui("ui_confirm")
	_status.text = "选择 .ppz 文件（用配套制谱工具导出）"
	_status.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.ppz ; 谱面包"])
	picker.title = "导入谱面"
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_selected.connect(_on_file_selected)
	add_child(picker)
	picker.popup_centered(Vector2i(900, 600))


func _on_file_selected(path: String) -> void:
	var loader := ChartImporter.new()
	var chart := loader.load_ppz(path)
	if chart == null:
		_status.text = "导入失败：文件格式不正确"
		_status.add_theme_color_override("font_color", Palette.JUDGE_MISS)
		return
	_status.text = "已导入：%s —— 原作者 %s" % [chart.data.title, chart.data.composer]
	_status.add_theme_color_override("font_color", Palette.GREEN)
	GameState.set_setting("imported_chart_path", path)
