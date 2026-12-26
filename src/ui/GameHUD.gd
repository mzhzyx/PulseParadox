class_name GameHUD
extends Control
## 游戏内 HUD：分数、连击、准线、准确率、结算面板、悖论模式提示

var score_label: Label
var combo_label: Label
var accuracy_label: Label
var progress_bar: ProgressBar
var result_panel: PanelContainer
var title_label: Label
var artist_label: Label

var _result_shown := false
var _combo_pop := 0.0
var _judge_flash := 0.0
var _judge_color := Color.WHITE
var _judge_text := ""
var _paradox_banner: Control
var _paradox_t := 0.0

## 判定飘字
var _popups: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	# 顶部信息条
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.anchor_left = 0.03
	top.anchor_right = 0.97
	top.offset_top = 22
	top.offset_bottom = 108
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel", _bar_style())
	add_child(top)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(hb)

	# 左侧：曲名
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(left)

	title_label = Label.new()
	title_label.text = ""
	title_label.add_theme_font_size_override("font_size", 17)
	title_label.add_theme_color_override("font_color", Palette.TEXT)
	left.add_child(title_label)

	artist_label = Label.new()
	artist_label.text = ""
	artist_label.add_theme_font_size_override("font_size", 12)
	artist_label.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	left.add_child(artist_label)

	# 右侧：分数
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(right)

	score_label = Label.new()
	score_label.text = "0"
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_font_size_override("font_size", 30)
	score_label.add_theme_color_override("font_color", Palette.INK)
	right.add_child(score_label)

	accuracy_label = Label.new()
	accuracy_label.text = "100.00%"
	accuracy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	accuracy_label.add_theme_font_size_override("font_size", 13)
	accuracy_label.add_theme_color_override("font_color", Palette.TEAL)
	right.add_child(accuracy_label)

	# 进度条
	progress_bar = ProgressBar.new()
	progress_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	progress_bar.anchor_left = 0.03
	progress_bar.anchor_right = 0.97
	progress_bar.offset_top = 114
	progress_bar.offset_bottom = 124
	progress_bar.show_percentage = false
	progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.12)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Palette.TEAL
	fg.set_corner_radius_all(3)
	progress_bar.add_theme_stylebox_override("background", bg)
	progress_bar.add_theme_stylebox_override("fill", fg)
	add_child(progress_bar)

	# 连击
	combo_label = Label.new()
	combo_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	combo_label.anchor_left = 0.25
	combo_label.anchor_right = 0.75
	combo_label.offset_top = 210
	combo_label.offset_bottom = 320
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_label.text = ""
	combo_label.add_theme_font_size_override("font_size", 62)
	combo_label.add_theme_color_override("font_color", Palette.INK)
	combo_label.add_theme_color_override("font_shadow_color", Color(Palette.TEAL.r, Palette.TEAL.g, Palette.TEAL.b, 0.35))
	combo_label.add_theme_constant_override("shadow_outline_size", 10)
	combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(combo_label)

	# 悖论模式横幅
	_paradox_banner = Control.new()
	_paradox_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_paradox_banner.anchor_left = 0.1
	_paradox_banner.anchor_right = 0.9
	_paradox_banner.offset_top = -80
	_paradox_banner.offset_bottom = -30
	_paradox_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paradox_banner.modulate = Color(1, 1, 1, 0)
	add_child(_paradox_banner)

	var pl := Label.new()
	pl.text = "◈ PARADOX MODE ◈"
	pl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.add_theme_font_size_override("font_size", 30)
	pl.add_theme_color_override("font_color", Palette.PINK)
	pl.add_theme_color_override("font_shadow_color", Color(Palette.TEAL.r, Palette.TEAL.g, Palette.TEAL.b, 0.75))
	pl.add_theme_constant_override("shadow_outline_size", 10)
	_paradox_banner.add_child(pl)

	# 结算面板
	result_panel = PanelContainer.new()
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.anchor_left = 0.08
	result_panel.anchor_right = 0.92
	result_panel.offset_top = -280
	result_panel.offset_bottom = 280
	result_panel.visible = false
	result_panel.add_theme_stylebox_override("panel", _result_style())
	add_child(result_panel)


func _bar_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.984, 0.969, 0.937, 0.78)
	sb.border_color = Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _result_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.984, 0.969, 0.937, 0.97)
	sb.border_color = Palette.INK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	sb.shadow_color = Color(0.169, 0.184, 0.243, 0.28)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(3, 4)
	return sb


## 由 GameScene 调用
func set_song_info(song_title: String, song_artist: String) -> void:
	title_label.text = song_title
	artist_label.text = song_artist


func update_hud(score: int, combo: int, judgement: int, counts: Dictionary) -> void:
	score_label.text = str(score)
	combo_label.text = str(combo) if combo >= 2 else ""
	if combo >= 2:
		combo_label.add_theme_color_override("font_color",
			Palette.GOLD if combo >= 100 else Palette.INK)
	_combo_pop = 1.0
	_judge_flash = 1.0
	_judge_color = GameState.JUDGE_COLOR.get(judgement, Color.WHITE)
	_judge_text = GameState.JUDGE_LABEL.get(judgement, "")
	# 准确率
	var total := 0
	for k in counts.keys():
		total += counts[k]
	if total > 0:
		var w: float = (float(counts.get(0, 0)) * 1.0 + float(counts.get(1, 0)) * 0.7
			+ float(counts.get(2, 0)) * 0.35) / float(total)
		accuracy_label.text = "%.2f%%" % (w * 100.0)


func update_progress(ratio: float) -> void:
	progress_bar.value = clampf(ratio * 100.0, 0, 100)


func show_paradox() -> void:
	_paradox_t = 2.4
	Sfx.play("paradox")


func is_result_shown() -> bool:
	return _result_shown


func show_result(score: int, rank: String, accuracy: float, max_combo: int) -> void:
	if _result_shown:
		return
	_result_shown = true
	Sfx.play("chapter_clear")

	for c in result_panel.get_children():
		c.queue_free()

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	result_panel.add_child(vb)

	var rk := Label.new()
	rk.text = rank
	rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rk.add_theme_font_size_override("font_size", 90)
	rk.add_theme_color_override("font_color", Palette.GOLD)
	rk.add_theme_color_override("font_shadow_color", Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.35))
	rk.add_theme_constant_override("shadow_outline_size", 10)
	vb.add_child(rk)

	var sc := Label.new()
	sc.text = "SCORE  %d" % score
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc.add_theme_font_size_override("font_size", 26)
	sc.add_theme_color_override("font_color", Palette.TEXT)
	vb.add_child(sc)

	var ac := Label.new()
	ac.text = "ACCURACY  %.2f%%" % (accuracy * 100.0)
	ac.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ac.add_theme_font_size_override("font_size", 20)
	ac.add_theme_color_override("font_color", Palette.TEAL)
	vb.add_child(ac)

	var cb := Label.new()
	cb.text = "MAX COMBO  %d" % max_combo
	cb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb.add_theme_font_size_override("font_size", 20)
	cb.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	vb.add_child(cb)

	# 按钮
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	vb.add_child(btns)

	var retry := Button.new()
	retry.text = "重玩"
	retry.custom_minimum_size = Vector2(150, 48)
	retry.add_theme_font_size_override("font_size", 18)
	_style_light_button(retry)
	retry.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		get_tree().reload_current_scene())
	btns.add_child(retry)

	var menu := Button.new()
	menu.text = "返回主菜单"
	menu.custom_minimum_size = Vector2(190, 48)
	menu.add_theme_font_size_override("font_size", 18)
	_style_light_button(menu)
	menu.pressed.connect(func():
		Sfx.play_ui("ui_back")
		get_tree().change_scene_to_file("res://src/ui/Main.tscn"))
	btns.add_child(menu)

	result_panel.visible = true
	result_panel.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(result_panel, "modulate", Color(1, 1, 1, 1), 0.45)


func _style_light_button(b: Button) -> void:
	b.add_theme_color_override("font_color", Palette.TEXT)
	b.add_theme_color_override("font_hover_color", Palette.TEAL)
	b.add_theme_color_override("font_pressed_color", Palette.PINK)
	b.add_theme_stylebox_override("normal", Palette.button_style(Color(0.984, 0.969, 0.937, 1.0), Palette.INK))
	b.add_theme_stylebox_override("hover", Palette.button_style(Palette.PAPER, Palette.TEAL))
	b.add_theme_stylebox_override("pressed", Palette.button_style(Palette.PAPER_DEEP, Palette.PINK))
	b.add_theme_stylebox_override("focus", Palette.button_style(Color(1, 1, 1, 0.0), Palette.TEAL))


func _process(delta: float) -> void:
	_combo_pop = maxf(0.0, _combo_pop - delta * 4.0)
	if combo_label:
		var s := 1.0 + _combo_pop * 0.22
		combo_label.pivot_offset = combo_label.size * 0.5
		combo_label.scale = combo_label.scale.lerp(Vector2(s, s), delta * 14.0)

	_judge_flash = maxf(0.0, _judge_flash - delta * 3.0)
	if _judge_flash > 0.01 and combo_label:
		combo_label.add_theme_color_override("font_color",
			_judge_color.lerp(Palette.INK, 1.0 - _judge_flash))

	if _paradox_t > 0.0:
		_paradox_t -= delta
		var a := clampf(_paradox_t / 0.6, 0.0, 1.0)
		_paradox_banner.modulate = Color(1, 1, 1, a)
		_paradox_banner.scale = Vector2.ONE * (1.0 + (1.0 - a) * 0.3)
	else:
		_paradox_banner.modulate = Color(1, 1, 1, 0)
