class_name GameHUD
extends Control
## 游戏内 HUD：分数、连击、准线、准确率、结算面板、悖论模式提示
##
## 横屏布局（1280×720）：
##  - 信息条贴左右上角，中央让给判定线与音符，避免遮挡核心操作区。
##  - 结算页按 Phigros 习惯展示：评级 / 分数 / ACC / Max Combo /
##    逐档判定计数 / FC·AP 标记 / NEW BEST 对比。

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


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	# 顶部信息条（横屏：只占左上，右侧留给分数）
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	top.anchor_left = 0.0
	top.anchor_right = 0.36
	top.offset_left = 18
	top.offset_top = 14
	top.offset_bottom = 82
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

	# 右侧：分数（右上角独立，避开中央判定线区）
	var right := VBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.anchor_left = 0.62
	right.anchor_right = 0.985
	right.offset_top = 14
	right.offset_bottom = 82
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right)

	score_label = Label.new()
	score_label.text = "0"
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.add_theme_font_size_override("font_size", 32)
	score_label.add_theme_color_override("font_color", Palette.INK)
	right.add_child(score_label)

	accuracy_label = Label.new()
	accuracy_label.text = "100.00%"
	accuracy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	accuracy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accuracy_label.add_theme_font_size_override("font_size", 14)
	accuracy_label.add_theme_color_override("font_color", Palette.TEAL)
	right.add_child(accuracy_label)

	# 进度条（顶部通栏细线）
	progress_bar = ProgressBar.new()
	progress_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	progress_bar.anchor_left = 0.0
	progress_bar.anchor_right = 1.0
	progress_bar.offset_top = 0
	progress_bar.offset_bottom = 5
	progress_bar.show_percentage = false
	progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.12)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Palette.TEAL
	progress_bar.add_theme_stylebox_override("background", bg)
	progress_bar.add_theme_stylebox_override("fill", fg)
	add_child(progress_bar)

	# 连击（放在判定线下方区，不压判定线本体）
	combo_label = Label.new()
	combo_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	combo_label.anchor_left = 0.30
	combo_label.anchor_right = 0.70
	combo_label.anchor_top = 0.0
	combo_label.anchor_bottom = 0.0
	combo_label.offset_top = -78
	combo_label.offset_bottom = -8
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_label.text = ""
	combo_label.add_theme_font_size_override("font_size", 54)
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

	# 结算面板（横屏：宽而扁）
	result_panel = PanelContainer.new()
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.anchor_left = 0.17
	result_panel.anchor_right = 0.83
	result_panel.anchor_top = 0.5
	result_panel.anchor_bottom = 0.5
	result_panel.offset_top = -205
	result_panel.offset_bottom = 205
	result_panel.visible = false
	result_panel.add_theme_stylebox_override("panel", _result_style())
	add_child(result_panel)


func _bar_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.PAPER_DEEP.r, Palette.PAPER_DEEP.g, Palette.PAPER_DEEP.b, 0.82)
	sb.border_color = Palette.STROKE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _result_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.PAPER_DEEP.r, Palette.PAPER_DEEP.g, Palette.PAPER_DEEP.b, 0.96)
	sb.border_color = Palette.STROKE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.shadow_color = Color(0, 0, 0, 0.7)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 8)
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
		total += int(counts[k])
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


## 结算页：Phigros 式信息密度
## chapter_id 为可选项，传入时读取历史最佳用于 NEW BEST 对比
func show_result(score: int, rank: String, accuracy: float, max_combo: int,
		chapter_id: String = "") -> void:
	if _result_shown:
		return
	_result_shown = true
	Sfx.play("chapter_clear")

	for c in result_panel.get_children():
		c.queue_free()

	var cp: Dictionary = GameState.progress.get("chapter_progress", {}).get(chapter_id, {})
	var prev_best: int = int(cp.get("best_score", 0))
	var is_new_best := chapter_id != "" and score > prev_best
	var flags := GameState.combo_flags()

	# PanelContainer 会把「每一个」子节点都拉伸到面板整个矩形，
	# 因此内容与按钮必须收在同一个 VBox 里，否则按钮行会被撑成满屏压住数据。
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	result_panel.add_child(content)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 40)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(root)

	# —— 左列：评级 + 分数 ——
	var lcol := VBoxContainer.new()
	lcol.alignment = BoxContainer.ALIGNMENT_CENTER
	lcol.add_theme_constant_override("separation", 6)
	lcol.custom_minimum_size = Vector2(300, 0)
	root.add_child(lcol)

	var rk := Label.new()
	rk.text = rank
	rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rk.add_theme_font_size_override("font_size", 108)
	var rank_col := _rank_color(rank)
	rk.add_theme_color_override("font_color", rank_col)
	rk.add_theme_color_override("font_shadow_color",
		Color(rank_col.r, rank_col.g, rank_col.b, 0.45))
	rk.add_theme_constant_override("shadow_outline_size", 14)
	lcol.add_child(rk)

	var sc := Label.new()
	sc.text = "%d" % score
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc.add_theme_font_size_override("font_size", 40)
	sc.add_theme_color_override("font_color", Palette.TEXT)
	lcol.add_child(sc)

	if chapter_id != "":
		var nb := Label.new()
		if is_new_best and prev_best > 0:
			nb.text = "NEW BEST  (+%d)" % (score - prev_best)
			nb.add_theme_color_override("font_color", Palette.PINK)
		elif prev_best > 0:
			nb.text = "BEST  %d" % prev_best
			nb.add_theme_color_override("font_color", Palette.TEXT_MUTED)
		else:
			nb.text = "FIRST CLEAR"
			nb.add_theme_color_override("font_color", Palette.TEAL)
		nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nb.add_theme_font_size_override("font_size", 15)
		lcol.add_child(nb)

	# FC / AP 标记
	var marks := HBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_CENTER
	marks.add_theme_constant_override("separation", 10)
	lcol.add_child(marks)
	if bool(flags["all_perfect"]):
		marks.add_child(_mark_chip("ALL PERFECT", Palette.GOLD))
	elif bool(flags["full_combo"]):
		marks.add_child(_mark_chip("FULL COMBO", Palette.TEAL))

	# —— 右列：准确率 / 连击 / 逐档计数 ——
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 6)
	rcol.custom_minimum_size = Vector2(320, 0)
	rcol.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(rcol)

	rcol.add_child(_stat_row("ACCURACY", "%.2f%%" % (accuracy * 100.0), Palette.TEAL))
	rcol.add_child(_stat_row("MAX COMBO", "%d" % max_combo, Palette.TEXT))

	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 6)
	rcol.add_child(sep)

	var counts: Dictionary = GameState.judge_counts
	rcol.add_child(_stat_row("PERFECT", "%d" % int(counts.get(0, 0)), GameState.JUDGE_COLOR[0]))
	rcol.add_child(_stat_row("GREAT", "%d" % int(counts.get(1, 0)), GameState.JUDGE_COLOR[1]))
	rcol.add_child(_stat_row("GOOD", "%d" % int(counts.get(2, 0)), GameState.JUDGE_COLOR[2]))
	rcol.add_child(_stat_row("MISS", "%d" % int(counts.get(3, 0)), GameState.JUDGE_COLOR[3]))

	# —— 按钮行（普通流式布局，不再绝对定位） ——
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	content.add_child(btns)

	var retry := Button.new()
	retry.text = "重玩"
	retry.custom_minimum_size = Vector2(160, 48)
	retry.add_theme_font_size_override("font_size", 18)
	_style_dark_button(retry)
	retry.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		get_tree().reload_current_scene())
	btns.add_child(retry)

	var menu := Button.new()
	menu.text = "返回主菜单"
	menu.custom_minimum_size = Vector2(190, 48)
	menu.add_theme_font_size_override("font_size", 18)
	_style_dark_button(menu)
	menu.pressed.connect(func():
		Sfx.play_ui("ui_back")
		get_tree().change_scene_to_file("res://src/ui/Main.tscn"))
	btns.add_child(menu)

	result_panel.visible = true
	result_panel.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(result_panel, "modulate", Color(1, 1, 1, 1), 0.45)


## 评级配色（Phigros 习惯：越高的档金色越强，低档转冷色）
func _rank_color(rank: String) -> Color:
	match rank:
		"SS", "S": return Palette.GOLD
		"A": return Palette.TEAL
		"B", "C": return Palette.GREEN
		"D", "E": return Palette.JUDGE_MISS
	return Palette.INK


## 单行统计：左标签 + 右数值
func _stat_row(label: String, value: String, col: Color) -> Control:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", 22)
	v.add_theme_color_override("font_color", col)
	row.add_child(v)
	return row


## FC / AP 小标签
func _mark_chip(text: String, col: Color) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.16)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	return p


func _style_dark_button(b: Button) -> void:
	b.add_theme_color_override("font_color", Palette.TEXT)
	b.add_theme_color_override("font_hover_color", Palette.TEAL)
	b.add_theme_color_override("font_pressed_color", Palette.PAPER_DEEP)
	b.add_theme_stylebox_override("normal", Palette.button_style(Palette.CARD, Palette.STROKE))
	b.add_theme_stylebox_override("hover", Palette.button_style(Palette.PAPER_DEEP, Palette.TEAL))
	b.add_theme_stylebox_override("pressed", Palette.button_style(Palette.PINK, Palette.PINK))
	b.add_theme_stylebox_override("focus", Palette.button_style(Color(0, 0, 0, 0), Palette.TEAL))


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
