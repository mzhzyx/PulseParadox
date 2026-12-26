class_name SettingsScene
extends Control
## 设置页：音量 / 判定偏移 / 音符速度 / 角色切换 / 谱面导入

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

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.anchor_left = 0.08
	vb.anchor_right = 0.92
	vb.offset_top = -300
	vb.offset_bottom = 300
	vb.add_theme_constant_override("separation", 14)
	add_child(vb)

	var title := Label.new()
	title.text = "设置  ·  SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Palette.INK)
	vb.add_child(title)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Palette.card_style(Palette.CARD_ALPHA, Palette.INK, 3, 6))
	vb.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	card.add_child(cv)

	_music_slider = _add_slider(cv, "背景音乐音量", float(GameState.settings["music_volume"]), 0.0, 1.0, 0.05)
	_music_slider.value_changed.connect(func(v: float):
		GameState.set_setting("music_volume", v)
		GameState.apply_audio())

	_sfx_slider = _add_slider(cv, "音效音量", float(GameState.settings["sfx_volume"]), 0.0, 1.0, 0.05)
	_sfx_slider.value_changed.connect(func(v: float):
		GameState.set_setting("sfx_volume", v)
		GameState.apply_audio())

	_offset_slider = _add_slider(cv, "判定偏移（毫秒）", float(GameState.settings["offset_ms"]), -200.0, 200.0, 5.0)
	_offset_value = cv.get_child(cv.get_child_count() - 1).get_child(0)
	_offset_slider.value_changed.connect(func(v: float):
		GameState.set_setting("offset_ms", v)
		_offset_value.text = "%+.0f ms" % v)

	_speed_slider = _add_slider(cv, "音符速度", float(GameState.settings["note_speed"]), 0.5, 2.0, 0.05)
	_speed_value = cv.get_child(cv.get_child_count() - 1).get_child(0)
	_speed_slider.value_changed.connect(func(v: float):
		GameState.set_setting("note_speed", v)
		_speed_value.text = "%.2f×" % v)

	# 角色选择
	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 8)
	cv.add_child(char_row)
	var char_label := Label.new()
	char_label.text = "判定线角色"
	char_label.custom_minimum_size = Vector2(150, 0)
	char_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	char_row.add_child(char_label)
	var chars := [["linche", "林澈"], ["zero", "零"], ["suwei", "苏薇"], ["verity", "维里蒂"], ["echo", "回声"]]
	for c in chars:
		var b := Button.new()
		b.text = c[1]
		b.custom_minimum_size = Vector2(0, 42)
		b.add_theme_font_size_override("font_size", 15)
		_style_button(b)
		var cid: String = c[0]
		b.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			GameState.set_setting("character", cid))
		char_row.add_child(b)

	# 导入谱面
	var import_btn := Button.new()
	import_btn.text = "导入谱面（.ppz）"
	import_btn.custom_minimum_size = Vector2(0, 48)
	_style_button(import_btn)
	import_btn.pressed.connect(_on_import)
	cv.add_child(import_btn)

	_status = Label.new()
	_status.text = ""
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	vb.add_child(_status)

	var back := Button.new()
	back.text = "返回主菜单"
	back.custom_minimum_size = Vector2(0, 50)
	_style_button(back)
	back.pressed.connect(func():
		Sfx.play_ui("ui_back")
		get_tree().change_scene_to_file("res://src/ui/Main.tscn"))
	vb.add_child(back)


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
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var v := Label.new()
	v.text = ""
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size = Vector2(110, 0)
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


func _on_import() -> void:
	Sfx.play_ui("ui_confirm")
	_status.text = "选择 .ppz 文件（用配套制谱工具导出）"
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
