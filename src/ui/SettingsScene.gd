class_name SettingsScene
extends Control
## 设置页（横屏 1280×720，PRISM 暗色体系）
##
## 左栏：标题 / 判定线角色 / 谱面导入
## 右栏：参数卡片（音频 · 判定 · 显示）+ 恢复默认 / 返回
##
## 关键项是「谱面延时（chart delay）」—— 也就是判定偏移 offset_ms，
## 直接由 GameScene 在开局写入 AudioClock.set_user_offset()，改动即时生效。

const W := 1280.0
const H := 720.0

var _bgm_slider: HSlider
var _sfx_slider: HSlider
var _offset_slider: HSlider
var _offset_value: Label
var _speed_slider: HSlider
var _speed_value: Label
var _delay_visual: Control          # 延时示意条（负值向左 / 正值向右）
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.BG0
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var amb := AmbientBG.new()
	amb.accent = Palette.CYAN
	amb.accent2 = Palette.PINK_HOT
	amb.glow_from = Color(0.14, 0.22, 0.36)
	amb.glow_at = Vector2(0.24, 0.40)
	amb.glow_strength = 0.24
	amb.rings = true
	amb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(amb)

	# ---- 顶部：返回 + 标题 ----
	var back := PrismUI.icon_button("←", Vector2(52, 42))
	back.position = Vector2(40, 26)
	back.pressed.connect(_on_back)
	back.set_meta("base_y", 26.0)
	back.mouse_entered.connect(func(): _hover_lift(back, -3.0))
	back.mouse_exited.connect(func(): _hover_lift(back, 0.0))
	add_child(back)

	var head := VBoxContainer.new()
	head.position = Vector2(112, 22)
	head.size = Vector2(400, 56)
	head.add_theme_constant_override("separation", 0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	head.add_child(PrismUI.italic_title("设置", 26, Palette.WHITE))
	head.add_child(PrismUI.tech_label("SETTINGS — AUDIO · JUDGEMENT · DISPLAY", 10, Palette.MUTED))

	# ---- 左栏 ----
	_build_left()
	# ---- 右栏参数卡片 ----
	_build_right()

	# ---- 底部版权 ----
	_bottom_bar()


func _build_left() -> void:
	var lv := VBoxContainer.new()
	lv.position = Vector2(40, 108)
	lv.size = Vector2(330, 520)
	lv.add_theme_constant_override("separation", 12)
	add_child(lv)

	var char_panel := PanelContainer.new()
	char_panel.add_theme_stylebox_override("panel",
		Palette.accent_left_panel(Palette.PANEL_SOLID, Palette.CYAN, 4, Vector4(16, 12, 18, 12)))
	lv.add_child(char_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 8)
	char_panel.add_child(cvb)
	cvb.add_child(PrismUI.tech_label("判定线角色  ·  CHARACTER", 11, Palette.CYAN))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	cvb.add_child(grid)

	var chars := [["linche", "林澈"], ["zero", "零"], ["suwei", "苏薇"],
		["verity", "维蒂"], ["echo", "回声"]]
	for c in chars:
		var cid: String = str(c[0])
		var b := PrismUI.slant_button(str(c[1]), Palette.CYAN, PrismUI.Btn.GHOST,
			Vector2(92, 34), 13)
		b.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			GameState.set_setting("character", cid)
			_sync_char_buttons())
		b.set_meta("char_id", cid)
		grid.add_child(b)
	_sync_char_buttons()

	var imp := PrismUI.slant_button("导入谱面 (.ppz)", Palette.AMBER, PrismUI.Btn.GHOST,
		Vector2(330, 44), 15)
	imp.pressed.connect(_on_import)
	lv.add_child(imp)

	_status = PrismUI.tech_label("就绪", 10, Palette.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(330, 40)
	lv.add_child(_status)


func _sync_char_buttons() -> void:
	var cur := str(GameState.settings.get("character", "linche"))
	for c in _find_all_buttons(self):
		if c.has_meta("char_id"):
			var on: bool = str(c.get_meta("char_id")) == cur
			PrismUI.slant_button_style(c, Palette.CYAN,
				PrismUI.Btn.SOLID if on else PrismUI.Btn.GHOST)


func _find_all_buttons(root: Control, out: Array = []) -> Array:
	for c in root.get_children():
		if c is Button:
			out.append(c)
		if c is Control:
			_find_all_buttons(c, out)
	return out


func _build_right() -> void:
	var card := PanelContainer.new()
	card.position = Vector2(402, 108)
	card.size = Vector2(W - 402 - 40, 520)
	card.add_theme_stylebox_override("panel",
		Palette.accent_top_panel(Palette.PANEL_SOLID, Palette.CYAN, 4, Vector4(26, 22, 26, 22)))
	add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 16)
	card.add_child(cv)

	# ============ 音频 ============
	cv.add_child(PrismUI.tech_label("音频  ·  AUDIO", 11, Palette.CYAN))
	_bgm_slider = _add_slider(cv, "背景音乐音量",
		float(GameState.settings["music_volume"]), 0.0, 1.0, 0.05, _fmt_pct)
	_bgm_slider.value_changed.connect(func(v: float):
		GameState.set_setting("music_volume", v)
		GameState.apply_audio())

	_sfx_slider = _add_slider(cv, "音效音量",
		float(GameState.settings["sfx_volume"]), 0.0, 1.0, 0.05, _fmt_pct)
	_sfx_slider.value_changed.connect(func(v: float):
		GameState.set_setting("sfx_volume", v)
		GameState.apply_audio())

	# ============ 判定 ============
	cv.add_child(PrismUI.tech_label("判定  ·  JUDGEMENT", 11, Palette.CYAN))

	_offset_slider = _add_slider(cv, "谱面延时（判定偏移 ms）",
		float(GameState.settings.get("offset_ms", 0.0)), -200.0, 200.0, 5.0, Callable())
	_offset_value = _last_value_label
	_offset_value.text = _fmt_ms(float(GameState.settings.get("offset_ms", 0.0)))
	_offset_slider.value_changed.connect(func(v: float):
		# 改动即时写入存档：开局时 GameScene 会 clock.set_user_offset() 读它
		GameState.set_setting("offset_ms", v)
		_offset_value.text = _fmt_ms(v)
		if _delay_visual:
			_delay_visual.queue_redraw())

	_delay_visual = Control.new()
	_delay_visual.custom_minimum_size = Vector2(0, 30)
	_delay_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_delay_visual.draw.connect(func(): _draw_delay(_delay_visual))
	cv.add_child(_delay_visual)

	var ohint := PrismUI.tech_label(
		"负值 = 谱面提前（音符偏晚时用）；正值 = 谱面延后（音符偏早时用）。改动立即保存。",
		10, Palette.DIM)
	ohint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(ohint)

	_speed_slider = _add_slider(cv, "音符速度倍率",
		float(GameState.settings["note_speed"]), 0.5, 2.0, 0.05, _fmt_times)
	_speed_slider.value_changed.connect(func(v: float):
		GameState.set_setting("note_speed", v))

	# ============ 显示 ============
	cv.add_child(PrismUI.tech_label("显示  ·  DISPLAY", 11, Palette.CYAN))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	cv.add_child(row)
	var fs_btn := PrismUI.slant_button(
		"全屏  开" if bool(GameState.settings.get("fullscreen", false)) else "全屏  关",
		Palette.CYAN, PrismUI.Btn.GHOST, Vector2(160, 40), 14)
	fs_btn.set_meta("fs_btn", true)
	fs_btn.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		var on := not bool(GameState.settings.get("fullscreen", false))
		GameState.set_setting("fullscreen", on)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on \
			else DisplayServer.WINDOW_MODE_WINDOWED)
		fs_btn.text = "全屏  开" if on else "全屏  关"
		PrismUI.slant_button_style(fs_btn, Palette.CYAN,
			PrismUI.Btn.SOLID if on else PrismUI.Btn.GHOST))
	row.add_child(fs_btn)

	var reset := PrismUI.slant_button("恢复默认", Palette.PINK_HOT, PrismUI.Btn.GHOST,
		Vector2(144, 40), 14)
	reset.pressed.connect(_on_reset)
	row.add_child(reset)

	cv.add_child(_spacer())

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_END
	cv.add_child(brow)
	var back := PrismUI.slant_button("返回主菜单  ←", Palette.CYAN, PrismUI.Btn.PRIMARY,
		Vector2(280, 52), 20)
	back.pressed.connect(_on_back)
	brow.add_child(back)


## 画谱面延时示意：中心基准线 + 随值左右移动的游标
func _draw_delay(ci: Control) -> void:
	var sz: Vector2 = ci.size
	if sz.x < 10.0:
		return
	var cy: float = sz.y * 0.5
	# 底槽
	ci.draw_rect(Rect2(0, cy - 2, sz.x, 4), Color(1, 1, 1, 0.08))
	# 中心刻度（0 ms）
	ci.draw_rect(Rect2(sz.x * 0.5 - 1, cy - 9, 2, 18), Palette.CYAN)
	# 分档刻度
	for i in range(-2, 3):
		if i == 0:
			continue
		var x: float = sz.x * 0.5 + float(i) * sz.x * 0.2
		ci.draw_rect(Rect2(x, cy - 4, 1, 8), Color(1, 1, 1, 0.20))
	var v := float(GameState.settings.get("offset_ms", 0.0))
	var k := clampf(v / 200.0, -1.0, 1.0)
	var px: float = sz.x * 0.5 + k * sz.x * 0.5
	var col: Color = Palette.PINK_HOT if v > 0.0 else (Palette.CYAN if v < 0.0 else Palette.MUTED)
	ci.draw_circle(Vector2(px, cy), 7.0, col)
	ci.draw_string(ThemeDB.fallback_font, Vector2(px + 12, cy + 4),
		_fmt_ms(v), HORIZONTAL_ALIGNMENT_LEFT, 90, 10, col)


var _last_value_label: Label


## fmt 为 Callable(func(v: float) -> String)；传 Callable() 则由调用方自行接管数值文本
func _add_slider(parent: Control, label_text: String, value: float,
		mn: float, mx: float, step: float, fmt: Callable) -> HSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	head.add_child(_flex_label(label_text, Palette.TEXT, 13))
	var v := Label.new()
	v.text = str(fmt.call(value)) if fmt.is_valid() else ""
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size = Vector2(104, 0)
	v.add_theme_font_size_override("font_size", 14)
	v.add_theme_color_override("font_color", Palette.GOLD)
	head.add_child(v)
	_last_value_label = v

	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 24)
	row.add_child(s)
	if fmt.is_valid():
		s.value_changed.connect(func(nv: float): v.text = str(fmt.call(nv)))
	return s


static func _fmt_pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))


static func _fmt_times(v: float) -> String:
	return "%.2f×" % v


func _flex_label(t: String, col: Color, size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _fmt_ms(v: float) -> String:
	return "%+.0f ms" % v


func _spacer(h: float = 0.0) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h > 0.0:
		s.custom_minimum_size = Vector2(0, h)
	else:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


func _hover_lift(b: Button, dy: float) -> void:
	var base: float = float(b.get_meta("base_y", b.position.y))
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position:y", base + dy, 0.16)


func _bottom_bar() -> void:
	var cr := Label.new()
	cr.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cr.offset_left = 44
	cr.offset_right = -44
	cr.offset_top = -26
	cr.offset_bottom = -4
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.add_theme_font_size_override("font_size", 9)
	cr.add_theme_color_override("font_color", Color(0.482, 0.514, 0.596, 0.9))
	cr.text = "Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com"
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cr)


func _on_back() -> void:
	Sfx.play_ui("ui_back")
	Music.play_music("res://assets/music/menu_bgm.ogg")
	get_tree().change_scene_to_file("res://src/ui/Main.tscn")


func _on_reset() -> void:
	Sfx.play_ui("ui_back")
	GameState.set_setting("music_volume", 0.8)
	GameState.set_setting("sfx_volume", 0.8)
	GameState.set_setting("offset_ms", 0.0)
	GameState.set_setting("note_speed", 1.0)
	_bgm_slider.value = 0.8
	_sfx_slider.value = 0.8
	_offset_slider.value = 0.0
	_speed_slider.value = 1.0
	_offset_value.text = _fmt_ms(0.0)
	GameState.apply_audio()
	if _delay_visual:
		_delay_visual.queue_redraw()
	_status.text = "已恢复默认设置"
	_status.add_theme_color_override("font_color", Palette.GREEN)


func _on_import() -> void:
	Sfx.play_ui("ui_confirm")
	_status.text = "选择 .ppz 文件（用配套制谱工具导出）"
	_status.add_theme_color_override("font_color", Palette.MUTED)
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
