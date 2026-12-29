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

## 结算分数滚动（v0.3）：从 0 冲到最终分，带轻微超调回弹
var _rank_label: Label
var _roll_label: Label
var _rank_pop := 0.0
var _roll_from := 0.0
var _roll_to := 0.0
var _roll_cur := 0.0

## AUTO 开关（右上角；可随时接管手动）
var auto_btn: Button
var _auto_state := false
signal auto_toggled(on: bool)

## 暂停菜单（ESC / 暂停键弹出：继续 / 重开 / 立即结算 / 退出）
var pause_menu: Control
var _pause_open := false
signal pause_requested
signal resume_requested
signal retry_requested
signal finish_requested
signal quit_requested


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

	_build_pause_button()
	_build_auto_button()
	_build_pause_menu()


## 左上角暂停按钮（触屏用户没有 ESC，必须给可点入口）
func _build_pause_button() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	holder.offset_left = 18
	holder.offset_right = 66
	holder.offset_top = 92
	holder.offset_bottom = 140
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)

	var b := Button.new()
	b.text = "❚❚"
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_NONE
	var sb := Palette.ghost_button(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.22))
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", Palette.ghost_button(
		Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.14), Palette.CYAN))
	b.add_theme_stylebox_override("pressed", Palette.ghost_button(
		Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.25), Palette.CYAN))
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", Palette.TEXT)
	b.add_theme_color_override("font_hover_color", Palette.CYAN)
	b.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		pause_requested.emit())
	holder.add_child(b)


## AUTO 演示开关（右上角）。开启后 GameScene 自动判定，玩家可随时接管。
func _build_auto_button() -> void:
	# 放在分数下方一行、右上角；用 mouse_filter STOP 保证能点到（HUD 主体是 IGNORE）
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	holder.anchor_left = 1.0
	holder.anchor_right = 1.0
	holder.offset_left = -160
	holder.offset_right = -20
	holder.offset_top = 86
	holder.offset_bottom = 128
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)

	auto_btn = Button.new()
	auto_btn.text = "AUTO  关"
	auto_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	auto_btn.add_theme_font_size_override("font_size", 14)
	auto_btn.focus_mode = Control.FOCUS_NONE
	_style_auto_button(auto_btn, false)
	auto_btn.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		set_auto(not _auto_state)
		auto_toggled.emit(_auto_state))
	holder.add_child(auto_btn)


func _style_auto_button(b: Button, on: bool) -> void:
	var col := Palette.PINK_HOT if on else Palette.MUTED
	var sb := Palette.ghost_button(
		Color(col.r, col.g, col.b, 0.18 if on else 0.07),
		Color(col.r, col.g, col.b, 0.85 if on else 0.30))
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", Palette.ghost_button(
		Color(col.r, col.g, col.b, 0.28), col))
	b.add_theme_stylebox_override("pressed", Palette.ghost_button(
		Color(col.r, col.g, col.b, 0.40), col))
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", col if on else Palette.TEXT_MUTED)
	b.add_theme_color_override("font_hover_color", Palette.WHITE)


## 程序化切换 AUTO（HUD 按钮与外部调用共用一个入口）
func set_auto(on: bool) -> void:
	_auto_state = on
	if auto_btn:
		auto_btn.text = "AUTO  开" if on else "AUTO  关"
		_style_auto_button(auto_btn, on)


func is_auto() -> bool:
	return _auto_state


## 暂停菜单：半透明遮罩 + 居中硬边面板 + 四个纵向按钮
func _build_pause_menu() -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.visible = false
	pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pause_menu)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.78)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu.add_child(veil)

	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -170
	box.offset_right = 170
	box.offset_top = -168
	box.offset_bottom = 168
	box.add_theme_stylebox_override("panel",
		Palette.accent_top_panel(Palette.PANEL_SOLID, Palette.CYAN, 4,
			Vector4(28, 26, 28, 26)))
	pause_menu.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(vb)

	var head := PrismUI.italic_title("暂  停", 30, Palette.WHITE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)

	var hint := PrismUI.tech_label("PAUSED  ·  ESC 继续", 11, Palette.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vb.add_child(spacer)

	_pause_button(vb, "继续游戏", Palette.CYAN, func(): resume_requested.emit())
	_pause_button(vb, "重新开始", Palette.AMBER, func(): retry_requested.emit())
	_pause_button(vb, "立即结算", Palette.PINK_HOT, func(): finish_requested.emit())
	_pause_button(vb, "退出谱面", Palette.MUTED, func(): quit_requested.emit())


func _pause_button(parent: Control, text: String, col: Color, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280, 52)
	b.add_theme_font_size_override("font_size", 18)
	PrismUI.slant_button_style(b, col, PrismUI.Btn.SOLID)
	b.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		cb.call())
	parent.add_child(b)


func open_pause_menu() -> void:
	if _pause_open:
		return
	_pause_open = true
	# 暂停时收起 AUTO 按钮，避免误触
	if auto_btn:
		auto_btn.get_parent().visible = false
	pause_menu.visible = true
	pause_menu.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(pause_menu, "modulate", Color(1, 1, 1, 1), 0.18)


func close_pause_menu() -> void:
	if not _pause_open:
		return
	_pause_open = false
	if auto_btn:
		auto_btn.get_parent().visible = true
	pause_menu.visible = false


func is_pause_open() -> bool:
	return _pause_open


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
	# 准确率：与得分权重同源（PERFECT 1.0 / GOOD 0.65 / BAD 0.30 / MISS 0）
	var total := 0
	for k in counts.keys():
		total += int(counts[k])
	if total > 0:
		var w := 0.0
		for i in GameState.ACC_WEIGHT.size():
			w += float(counts.get(i, 0)) * float(GameState.ACC_WEIGHT[i])
		accuracy_label.text = "%.2f%%" % (w / float(total) * 100.0)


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
	rk.add_theme_font_size_override("font_size", 108 if rank != "φ" else 124)
	var rank_col := _rank_color(rank)
	rk.add_theme_color_override("font_color", rank_col)
	rk.add_theme_color_override("font_shadow_color",
		Color(rank_col.r, rank_col.g, rank_col.b, 0.45))
	rk.add_theme_constant_override("shadow_outline_size", 14)
	lcol.add_child(rk)
	# 评级入场：从放大回弹（在 _process 里缓动，pivot 依赖实际 layout 后的尺寸）
	_rank_label = rk
	_rank_pop = 1.0

	var sc := Label.new()
	sc.text = "0"
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc.add_theme_font_size_override("font_size", 40)
	sc.add_theme_color_override("font_color", Palette.TEXT)
	lcol.add_child(sc)
	# 分数滚动：从 0 滚到最终值（Phigros 结算的核心手感）
	_roll_label = sc
	sc.text = _thousands(0)
	_roll_from = 0.0
	_roll_to = float(score)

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

	# 四档判定逐项计数：PERFECT / GOOD / BAD / MISS（对齐 Phigros）
	var counts: Dictionary = GameState.judge_counts
	for i in 4:
		rcol.add_child(_stat_row(GameState.JUDGE_LABEL[i], "%d" % int(counts.get(i, 0)),
			GameState.JUDGE_COLOR[i]))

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


## 评级配色（Phigros 习惯：φ 最高，往低档转冷色；F 用警示红）
func _rank_color(rank: String) -> Color:
	match rank:
		"φ": return Palette.GOLD
		"V": return Color(1.0, 0.647, 0.290)   # 橙金，仅次于 φ
		"S": return Palette.TEAL
		"A": return Palette.CYAN
		"B": return Palette.GREEN
		"C": return Color(0.478, 0.647, 0.800)  # 冷蓝
		"F": return Palette.JUDGE_MISS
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

	_update_result_anim(delta)


## 结算动画：评级放大回弹 + 分数滚动。
## 用「缓出 + 轻微超调」而不是线性插值，滚动才有冲劲。
func _update_result_anim(delta: float) -> void:
	if _rank_label and _rank_pop > 0.0:
		_rank_pop = maxf(0.0, _rank_pop - delta * 2.2)
		# ease-out-back：1.1 倍轻微冲过再回收
		var k := 1.0 - _rank_pop
		var over := sin(k * PI) * 0.14
		var s := 1.0 + _rank_pop * 0.9 + over
		_rank_label.pivot_offset = _rank_label.size * 0.5
		_rank_label.scale = Vector2(s, s)

	if _roll_label:
		if _roll_cur < _roll_to:
			# 剩余距离越大滚得越快，尾段自然收慢
			var remain := _roll_to - _roll_cur
			var step := maxf(remain * delta * 5.5, float(_roll_to) * delta * 1.6)
			_roll_cur = minf(_roll_to, _roll_cur + step)
			_roll_label.text = _thousands(int(round(_roll_cur)))
		elif _roll_label.text != _thousands(int(_roll_to)):
			_roll_label.text = _thousands(int(_roll_to))


## 千分位分隔（结算分数 859400 → 859,400，读感才像 Phigros）
static func _thousands(v: int) -> String:
	var t := str(absi(v))
	var out := ""
	var c := 0
	for i in range(t.length() - 1, -1, -1):
		out = t[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out
