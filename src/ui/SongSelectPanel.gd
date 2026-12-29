class_name SongSelectPanel
extends Control
## 选曲页（Phigros 式左右分栏）—— 主菜单与章节流程共用
##
## 左栏：白色高亮选中曲目的曲目列表（可滚动）+ 难度筛选（EZ/HD/IN/AT）+ 收藏筛选
## 右栏：大图曲绘 / BPM·时长·物量·谱师信息 / 四难度卡片 / 音符密度预览图 /
##       收藏与 AUTO 演示开关 / 开始按钮
##
## 设计取舍：
##  - 列表行在 ScrollContainer 里，每个活动的行是独立 Button（可键盘/手柄聚焦）。
##  - 难度筛选作用于「列表可见性」，不改变谱面；四难度卡片决定实际进入的难度档。
##  - 密度预览用桶统计绘制成条状图，桶数固定 64，与曲长无关（不同曲目可比）。
##  - 曲绘由章节场景图 + 角色色相叠加而成，避免为 15 首歌各做一张图。

signal chose(song: Dictionary, tier: int, auto_demo: bool)
signal back_pressed

const W := 1280.0
const H := 720.0

## 左栏几何
const LIST_X := 40.0
const LIST_Y := 130.0
const LIST_W := 404.0
const LIST_H := 512.0
const ROW_H := 62.0

## 右栏几何
const ART_X := 476.0
const ART_Y := 130.0
const ART_W := 372.0
const ART_H := 300.0

var chapter_id := "ch0"
var songs: Array = []
var title_cn := ""
var title_en := ""
var accent := Palette.CYAN
var show_back := true
var cross_chapter := false       # 收藏视图：曲目来自多个章节

var _sel := 0
var _tier := 1                   # 0=EZ 1=HD 2=IN 3=AT
var _filter_tier := -1           # 难度筛选：-1=全部
var _fav_only := false
var _auto_demo := false

var _rows: Array = []            # 列表行 Button
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _empty_hint: Label

# 右栏可刷新部件
var _art_frame: Control
var _title_l: Label
var _sub_l: Label
var _meta_l: Label
var _duration_l: Label
var _charter_l: Label
var _diff_cards: Array = []
var _density: Control
var _fav_btn: Button
var _auto_btn: Button
var _start_btn: Button
var _best_l: Label
var _hint_l: Label

var _drag_start := Vector2.ZERO
var _dragged := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 入口：填充数据并搭 UI
func setup(chapter: String, chapter_songs: Array, opts: Dictionary = {}) -> void:
	chapter_id = chapter
	songs = chapter_songs
	title_cn = str(opts.get("title_cn", "选择曲目"))
	title_en = str(opts.get("title_en", "SONG SELECT"))
	accent = opts.get("accent", Palette.CYAN)
	show_back = bool(opts.get("show_back", true))
	cross_chapter = bool(opts.get("cross_chapter", false))
	# 初始选中：上次游玩的曲目 → 否则第一首可用的
	_sel = 0
	var last_id := str(GameState.settings.get("last_song", ""))
	for i in songs.size():
		if str(songs[i].get("id", "")) == last_id:
			_sel = i
			break
	_tier = _preferred_tier()
	_build()
	_refresh()


## 默认难度档：优先本曲上次选用，其次全局
func _preferred_tier() -> int:
	var sid := ""
	if _sel < songs.size():
		sid = str(songs[_sel].get("id", ""))
	var t := GameState.diff_pref_for(sid)
	return clampi(t, 0, 3)


# ================================================================ 搭 UI

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var amb := AmbientBG.new()
	amb.accent = accent
	amb.accent2 = Palette.PINK_HOT
	amb.glow_from = Color(0.14, 0.22, 0.36)
	amb.glow_at = Vector2(0.72, 0.42)
	amb.glow_strength = 0.22
	amb.rings = false
	amb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(amb)

	_build_header()
	_build_left_list()
	_build_right_panel()
	_build_footer()


func _build_header() -> void:
	var head := PanelContainer.new()
	head.position = Vector2(LIST_X, 34)
	head.size = Vector2(430, 66)
	var hs := Palette.accent_left_panel(
		Color(0.055, 0.075, 0.115, 0.92), accent, 4, Vector4(20, 12, 26, 12))
	hs.skew = Vector2(Palette.SKEW * 0.6, 0)
	head.add_theme_stylebox_override("panel", hs)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 1)
	head.add_child(hv)
	hv.add_child(PrismUI.italic_title(title_cn, 24, Palette.WHITE))
	hv.add_child(PrismUI.tech_label(title_en, 10, Palette.MUTED))


func _build_left_list() -> void:
	# —— 筛选行（难度筛选 + 收藏筛选）——
	var fr := HBoxContainer.new()
	fr.position = Vector2(LIST_X, 104)
	fr.size = Vector2(LIST_W, 22)
	fr.add_theme_constant_override("separation", 6)
	add_child(fr)

	var tier_names := ["全部", "EZ", "HD", "IN", "AT"]
	for i in tier_names.size():
		var t := i - 1            # 0 → -1(全部)
		var col: Color = Palette.CYAN if t < 0 else Palette.diff_color(t)
		var b := PrismUI.slant_button(str(tier_names[i]), col, PrismUI.Btn.GHOST,
			Vector2(64, 22), 11)
		b.set_meta("filter_tier", t)
		b.set_meta("is_filter", true)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			Sfx.play_ui("ui_move")
			_set_filter_tier(t))
		fr.add_child(b)

	var fav := PrismUI.slant_button("★ 收藏", Palette.PINK_HOT, PrismUI.Btn.GHOST,
		Vector2(88, 22), 11)
	fav.focus_mode = Control.FOCUS_NONE
	fav.pressed.connect(func():
		Sfx.play_ui("ui_move")
		_fav_only = not _fav_only
		_sync_filter_buttons()
		_refresh())
	fr.add_child(fav)

	# —— 列表 ——
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(LIST_X, LIST_Y)
	_scroll.size = Vector2(LIST_W, LIST_H)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list_box)

	_empty_hint = PrismUI.tech_label("没有符合条件的曲目", 13, Palette.MUTED)
	_empty_hint.position = Vector2(LIST_X + 12, LIST_Y + 30)
	_empty_hint.visible = false
	add_child(_empty_hint)

	for i in songs.size():
		var row := _make_row(i)
		_list_box.add_child(row)
		_rows.append(row)
	_scroll.set_meta("scroll", true)


func _make_row(i: int) -> Control:
	var s: Dictionary = songs[i]
	var sid := str(s.get("id", ""))
	var ch_id := str(s.get("chapter", chapter_id))
	var slot := int(s.get("slot", i))
	var unlocked := GameState.song_unlocked(ch_id, sid, slot)

	var row := Button.new()
	row.custom_minimum_size = Vector2(LIST_W - 18, ROW_H)
	row.focus_mode = Control.FOCUS_ALL
	row.clip_contents = true
	row.add_theme_font_override("font", PrismUI.base_font())
	row.set_meta("idx", i)

	# 斜切行底（PRISM 风格：轻微斜切 + 左侧色条）
	var n := _row_style(Color(1, 1, 1, 0.032), Color(1, 1, 1, 0.10), 0)
	row.add_theme_stylebox_override("normal", n)
	row.add_theme_stylebox_override("hover", _row_style(Color(1, 1, 1, 0.075), Color(1, 1, 1, 0.20), 0))
	row.add_theme_stylebox_override("pressed", _row_style(Color(1, 1, 1, 0.075), accent, 0))
	row.add_theme_stylebox_override("focus", _row_style(Color(1, 1, 1, 0.075), accent, 0))
	row.add_theme_stylebox_override("disabled", _row_style(Color(0, 0, 0, 0.18), Color(1, 1, 1, 0.06), 0))

	# 左侧难度色条
	var bar := ColorRect.new()
	bar.name = "bar"
	bar.position = Vector2(0, 6)
	bar.size = Vector2(3, ROW_H - 12)
	bar.color = Palette.diff_color(_tier_of_tier(s, _tier))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)

	# 序号
	var num := PrismUI.tech_label("%02d" % (i + 1), 11, Palette.DIM)
	num.name = "num"
	num.position = Vector2(14, 8)
	row.add_child(num)

	# 曲名（中/英两行）
	var t1 := PrismUI.italic_title(str(s.get("title", "—")), 18, Palette.WHITE)
	t1.name = "t1"
	t1.position = Vector2(46, 6)
	t1.size = Vector2(LIST_W - 150, 24)
	t1.clip_text = true
	t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(t1)

	var t2 := PrismUI.tech_label(str(s.get("title_cn", "")), 10, Palette.MUTED)
	t2.name = "t2"
	t2.position = Vector2(47, 30)
	t2.size = Vector2(LIST_W - 150, 14)
	t2.clip_text = true
	t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(t2)

	# 右侧：难度徽标 + 收藏星
	var lv := PrismUI.tech_label("%d" % int(ChartLibrary.tier_level(s, _tier)), 13,
		Palette.diff_color(clampi(_tier, 0, 3)))
	lv.name = "lv"
	lv.position = Vector2(LIST_W - 106, 10)
	lv.size = Vector2(40, 18)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(lv)

	var star := PrismUI.tech_label("★" if GameState.is_favorite(sid) else "☆", 14,
		Palette.PINK_HOT if GameState.is_favorite(sid) else Palette.DIM)
	star.name = "star"
	star.position = Vector2(LIST_W - 58, 9)
	row.add_child(star)

	# 锁定遮罩
	if not unlocked:
		var lk := PrismUI.tech_label("未解锁 · 先通关上一曲", 10, Color(0.9, 0.6, 0.5))
		lk.name = "lk"
		lk.position = Vector2(LIST_W - 210, 32)
		lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lk.size = Vector2(180, 14)
		row.add_child(lk)
		row.disabled = true
	else:
		row.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			_select(i))
		row.focus_entered.connect(func():
			Sfx.play_ui("ui_move")
			_select(i))
		row.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
				_select(i))
		# 悬停仅高亮不切换（选中由点击/键盘决定，避免列表乱跳）
	return row


func _row_style(bg: Color, border: Color, bar_left: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_left = maxi(bar_left, 1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	sb.skew = Vector2(Palette.SKEW_SOFT, 0)
	return sb


func _tier_of_tier(_s: Dictionary, tier: int) -> int:
	return clampi(tier, 0, 2)


func _build_right_panel() -> void:
	# —— 曲绘框 ——
	_art_frame = Control.new()
	_art_frame.position = Vector2(ART_X, ART_Y)
	_art_frame.size = Vector2(ART_W, ART_H)
	_art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art_frame)

	var art_border := Control.new()
	art_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_border.draw.connect(func(): _draw_art_border(art_border, ART_W, ART_H))
	_art_frame.add_child(art_border)
	# 曲绘本体（每次换曲重建）
	var art_holder := Control.new()
	art_holder.name = "art_holder"
	art_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_frame.add_child(art_holder)

	# —— 标题 / 元信息 ——
	_title_l = PrismUI.italic_title("", 34, Palette.WHITE)
	_title_l.position = Vector2(ART_X + ART_W + 34, ART_Y + 2)
	add_child(_title_l)

	_sub_l = PrismUI.tech_label("", 11, accent)
	_sub_l.position = Vector2(ART_X + ART_W + 36, ART_Y + 46)
	add_child(_sub_l)

	_meta_l = PrismUI.tech_label("", 11, Palette.MUTED)
	_meta_l.position = Vector2(ART_X + ART_W + 36, ART_Y + 70)
	add_child(_meta_l)

	_duration_l = PrismUI.tech_label("", 11, Palette.MUTED)
	_duration_l.position = Vector2(ART_X + ART_W + 36, ART_Y + 90)
	add_child(_duration_l)

	_charter_l = PrismUI.tech_label("", 11, Palette.MUTED)
	_charter_l.position = Vector2(ART_X + ART_W + 36, ART_Y + 110)
	add_child(_charter_l)

	_best_l = PrismUI.tech_label("", 11, Palette.CYAN)
	_best_l.position = Vector2(ART_X + ART_W + 36, ART_Y + 134)
	add_child(_best_l)

	# —— 四难度卡片 ——
	var dc := HBoxContainer.new()
	dc.position = Vector2(ART_X, ART_Y + ART_H + 12)
	dc.size = Vector2(W - ART_X - 40, 96)
	dc.add_theme_constant_override("separation", 12)
	add_child(dc)
	for t in 4:
		var card := _make_diff_card(t)
		dc.add_child(card)
		_diff_cards.append(card)

	# —— 密度预览 ——
	var dtitle := PrismUI.tech_label("NOTE DENSITY  ·  谱面音符密度预览", 10, Palette.MUTED)
	dtitle.position = Vector2(ART_X, ART_Y + ART_H + 114)
	add_child(dtitle)

	_density = Control.new()
	_density.position = Vector2(ART_X, ART_Y + ART_H + 134)
	_density.size = Vector2(W - ART_X - 40, 52)
	_density.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_density.draw.connect(func(): _draw_density(_density))
	add_child(_density)


func _draw_art_border(ci: CanvasItem, w: float, h: float) -> void:
	# 斜切外框 + 四角标记
	var quad := PrismUI.skew_quad(Rect2(0, 0, w, h), Palette.SKEW * 0.4)
	ci.draw_polyline(PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]]),
		Color(accent.r, accent.g, accent.b, 0.55), 2.0, true)


func _make_diff_card(t: int) -> Control:
	var col := Palette.diff_color(t)
	var b := PanelContainer.new()
	b.custom_minimum_size = Vector2(0, 82)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := Palette.prism_panel(Palette.PANEL_SOLID, Palette.LINE, 0, Vector4(16, 10, 16, 10))
	sb.border_width_top = 4
	sb.border_color = col
	sb.skew = Vector2(Palette.SKEW * 0.5, 0)
	b.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)

	var nm := PrismUI.italic_title(Palette.diff_name(t), 15, col)
	nm.name = "nm"
	vb.add_child(nm)
	var lv := PrismUI.italic_title("—", 26, Palette.WHITE)
	lv.name = "lv"
	vb.add_child(lv)
	var st := PrismUI.tech_label("", 9, Palette.MUTED)
	st.name = "st"
	vb.add_child(st)
	vb.add_theme_constant_override("separation", 0)

	# 用透明 Button 覆盖，接管点击（PanelContainer 自身不可点）
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_ALL
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.add_theme_stylebox_override("normal", _hover_style(col, false))
	hit.add_theme_stylebox_override("hover", _hover_style(col, true))
	hit.add_theme_stylebox_override("pressed", _hover_style(col, true))
	hit.add_theme_stylebox_override("focus", _hover_style(col, true))
	hit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_set_tier(t))
	hit.focus_entered.connect(func():
		Sfx.play_ui("ui_move")
		_set_tier(t))
	b.add_child(hit)
	b.set_meta("tier", t)
	return b


func _hover_style(col: Color, on: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.12 if on else 0.0)
	sb.border_color = col if on else Color(0, 0, 0, 0)
	sb.set_border_width_all(2 if on else 1)
	sb.set_corner_radius_all(0)
	sb.skew = Vector2(Palette.SKEW * 0.5, 0)
	return sb


func _build_footer() -> void:
	var fy := 656.0

	_fav_btn = PrismUI.slant_button("☆ 收藏", Palette.PINK_HOT, PrismUI.Btn.GHOST,
		Vector2(132, 38), 14)
	_fav_btn.position = Vector2(ART_X, fy)
	_fav_btn.pressed.connect(_toggle_fav)
	add_child(_fav_btn)

	_auto_btn = PrismUI.slant_button("AUTO 演示 · 关", Palette.AMBER, PrismUI.Btn.GHOST,
		Vector2(190, 38), 14)
	_auto_btn.position = Vector2(ART_X + 144, fy)
	_auto_btn.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		_auto_demo = not _auto_demo
		_sync_auto_btn())
	add_child(_auto_btn)

	_hint_l = PrismUI.tech_label("", 10, Palette.DIM)
	_hint_l.position = Vector2(LIST_X, fy + 14)
	_hint_l.size = Vector2(ART_X - LIST_X - 16, 16)
	_hint_l.clip_text = true
	_hint_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_hint_l)

	if show_back:
		var back := PrismUI.slant_button("← 返回", Palette.CYAN, PrismUI.Btn.GHOST,
			Vector2(140, 38), 14)
		back.position = Vector2(W - 324, fy)
		back.pressed.connect(func():
			Sfx.play_ui("ui_back")
			Music.stop_preview()
			back_pressed.emit())
		add_child(back)

	_start_btn = PrismUI.slant_button("开始 ▶", accent, PrismUI.Btn.PRIMARY,
		Vector2(168, 44), 18)
	_start_btn.position = Vector2(W - 176, fy - 3)
	_start_btn.pressed.connect(_launch)
	add_child(_start_btn)


# ================================================================ 刷新

func _sync_filter_buttons() -> void:
	for c in get_children():
		if c is Button and c.has_meta("is_filter"):
			var t: int = int(c.get_meta("filter_tier"))
			var col: Color = Palette.CYAN if t < 0 else Palette.diff_color(t)
			var mode := PrismUI.Btn.SOLID if t == _filter_tier else PrismUI.Btn.GHOST
			PrismUI.slant_button_style(c, col, mode)
	# 收藏按钮状态
	if _fav_btn:
		_fav_btn.text = "★ 已收藏筛选" if _fav_only else "☆ 收藏筛选"
		PrismUI.slant_button_style(_fav_btn, Palette.PINK_HOT,
			PrismUI.Btn.SOLID if _fav_only else PrismUI.Btn.GHOST)


func _sync_auto_btn() -> void:
	if _auto_btn == null:
		return
	_auto_btn.text = "AUTO 演示 · 开" if _auto_demo else "AUTO 演示 · 关"
	PrismUI.slant_button_style(_auto_btn, Palette.AMBER,
		PrismUI.Btn.SOLID if _auto_demo else PrismUI.Btn.GHOST)


func _set_filter_tier(t: int) -> void:
	if _filter_tier == t:
		return
	_filter_tier = t
	_sync_filter_buttons()
	_refresh()


func _set_tier(t: int) -> void:
	var s: Dictionary = songs[_sel] if _sel < songs.size() else {}
	if not s.is_empty() and int(ChartLibrary.tier_level(s, t)) <= 0:
		Sfx.play("paradox")
		_hint_l.text = "▌ 该曲目没有 %s 难度" % Palette.diff_name(t)
		return
	_tier = t
	if not s.is_empty():
		GameState.set_diff_pref(str(s.get("id", "")), t)
	Sfx.play_ui("ui_move")
	_refresh()


func _select(i: int) -> void:
	if i < 0 or i >= songs.size():
		return
	if _sel == i:
		return
	_sel = i
	_tier = _preferred_tier()
	_refresh()


func _toggle_fav() -> void:
	if _sel >= songs.size():
		return
	var sid := str(songs[_sel].get("id", ""))
	var on := GameState.toggle_favorite(sid)
	Sfx.play_ui("ui_confirm")
	_hint_l.text = "▌ 已加入收藏：%s" % str(songs[_sel].get("title", "")) if on \
		else "▌ 已取消收藏：%s" % str(songs[_sel].get("title", ""))
	_refresh()


## 全量刷新：列表可见性 + 行内数值 + 右栏
func _refresh() -> void:
	_apply_row_filter()
	_sync_auto_btn()
	_refresh_right()


func _row_visible(r: Control) -> bool:
	var i: int = int(r.get_meta("idx"))
	var s: Dictionary = songs[i]
	if _fav_only and not GameState.is_favorite(str(s.get("id", ""))):
		return false
	if _filter_tier >= 0 and int(ChartLibrary.tier_level(s, _filter_tier)) <= 0:
		return false
	return true


func _apply_row_filter() -> void:
	var shown := 0
	var first_shown := -1
	for r in _list_box.get_children():
		var vis := _row_visible(r)
		r.visible = vis
		if vis:
			shown += 1
			if first_shown < 0:
				first_shown = int(r.get_meta("idx"))
	_empty_hint.visible = shown == 0
	# 当前选中被筛掉 → 跳到第一个可见项
	if shown > 0 and _sel < _rows.size() and _sel < songs.size() and not _row_visible(_rows[_sel]):
		_sel = first_shown
		_tier = _preferred_tier()
	# 高亮
	for r in _rows:
		var i: int = int(r.get_meta("idx"))
		var s: Dictionary = songs[i]
		var unlocked := GameState.song_unlocked(str(s.get("chapter", chapter_id)),
			str(s.get("id", "")), int(s.get("slot", i)))
		var selected := i == _sel
		var bg: Color = Color(1, 1, 1, 0.94) if selected else Color(1, 1, 1, 0.032)
		var bd: Color = Color(1, 1, 1, 0.94) if selected else Color(1, 1, 1, 0.10)
		var st := _row_style(bg, bd, 0)
		if not unlocked:
			st = _row_style(Color(0, 0, 0, 0.30) if not selected else Color(1, 1, 1, 0.62),
				Color(1, 1, 1, 0.10), 0)
		r.add_theme_stylebox_override("normal", st)
		# 选中时文字反色（白底黑字，Phigros 的选择行就是白底）
		var t1: Label = r.get_node_or_null("t1")
		var t2: Label = r.get_node_or_null("t2")
		var num: Label = r.get_node_or_null("num")
		var star: Label = r.get_node_or_null("star")
		var lv: Label = r.get_node_or_null("lv")
		var bar: ColorRect = r.get_node_or_null("bar")
		var txt := Palette.BG0 if selected else Palette.WHITE
		var mut := Color(0.20, 0.24, 0.32) if selected else Palette.MUTED
		if t1:
			t1.add_theme_color_override("font_color", txt)
		if t2:
			t2.add_theme_color_override("font_color", mut)
		if num:
			num.add_theme_color_override("font_color",
				Color(0.35, 0.40, 0.50) if selected else Palette.DIM)
		if star:
			var fav := GameState.is_favorite(str(s.get("id", "")))
			star.text = "★" if fav else "☆"
			star.add_theme_color_override("font_color",
				Palette.PINK_HOT if fav else (Color(0.45, 0.50, 0.58) if selected else Palette.DIM))
		if lv:
			lv.text = "%d" % int(ChartLibrary.tier_level(s, _tier))
			lv.add_theme_color_override("font_color",
				Color(0.10, 0.12, 0.18) if selected else Palette.diff_color(clampi(_tier, 0, 2)))
		if bar:
			bar.color = Palette.diff_color(clampi(_tier, 0, 2))


func _refresh_right() -> void:
	if _sel >= songs.size():
		# 空集合（如收藏页一首未收藏）：右栏留空，避免读到空 Dictionary
		_title_l.text = "—"
		_sub_l.text = ""
		_meta_l.text = ""
		_duration_l.text = ""
		_charter_l.text = ""
		_best_l.text = ""
		_density.queue_redraw()
		return
	var s: Dictionary = songs[_sel]
	var sid := str(s.get("id", ""))
	var ch_id := str(s.get("chapter", chapter_id))

	# —— 曲绘 ——
	_build_art(s)

	# —— 文案 ——
	_title_l.text = str(s.get("title", "—"))
	_sub_l.text = "%s   |   CH %s · SLOT %d" % [
		str(s.get("title_cn", "")), ch_id.to_upper(), int(s.get("slot", 0))]
	_sub_l.add_theme_color_override("font_color",
		Color.from_string(str(_chapter_color(ch_id)), accent))

	var bpm := float(s.get("bpm", 120.0))
	var notes := ChartLibrary.tier_note_count(s, _tier)
	var dur := ChartLibrary.audio_length(str(s.get("audio", "")))
	_meta_l.text = "BPM %.0f      ·      物量 %d      ·      等级 %d" % [
		bpm, notes, int(ChartLibrary.tier_level(s, _tier))]
	_duration_l.text = "时长 %s" % _fmt_time(dur)
	_charter_l.text = "谱师 %s" % ChartLibrary.charter_name(s)

	var sp: Dictionary = GameState.progress.get("song_progress", {}).get(sid, {})
	var best := int(sp.get("best_score", 0))
	_best_l.text = ("历史最佳 %s  %s  ·  游玩 %d 次" % [
		_thousands(best), str(sp.get("best_rank", "")), int(sp.get("played", 0))]) \
		if best > 0 else "尚未通关"

	# —— 难度卡片 ——
	var avail := ChartLibrary.tier_available(s)
	for t in 4:
		var card: Control = _diff_cards[t]
		var col := Palette.diff_color(t)
		var lv: Label = card.find_child("lv", true, false)
		var nm: Label = card.find_child("nm", true, false)
		var st: Label = card.find_child("st", true, false)
		var lvl := int(ChartLibrary.tier_level(s, t))
		var has := bool(avail[t])
		var chosen := t == _tier
		# 卡片底：选中档亮色顶边更粗 + 背景提亮，未选暗淡
		var sb := Palette.prism_panel(
			Color(col.r, col.g, col.b, 0.16) if chosen else Palette.PANEL_SOLID,
			col if chosen else Palette.LINE, 0, Vector4(16, 10, 16, 10))
		sb.border_width_top = 6 if chosen else 4
		sb.border_color = col
		sb.skew = Vector2(Palette.SKEW * 0.5, 0)
		card.add_theme_stylebox_override("panel", sb)
		if nm:
			nm.add_theme_color_override("font_color", col)
		if lv:
			lv.text = ("%d" % lvl) if has else "—"
			lv.add_theme_color_override("font_color",
				Palette.WHITE if has else Palette.DIM)
		if st:
			if not has:
				st.text = "未开放"
				st.add_theme_color_override("font_color", Palette.DIM)
			else:
				var cleared := int(GameState.progress.get("song_progress", {}).get(
					sid + "_t%d" % t, {}).get("best_score", 0))
				st.text = "本档最佳 %s" % _thousands(cleared) if cleared > 0 else "尚未通关"
				st.add_theme_color_override("font_color",
					Palette.MUTED if cleared <= 0 else Palette.CYAN)
		card.modulate = Color(1, 1, 1, 1) if has else Color(0.62, 0.64, 0.70, 1)

	# —— 收藏 / AUTO / 提示 ——
	_fav_btn.text = "★ 已收藏" if GameState.is_favorite(sid) else "☆ 收藏"
	PrismUI.slant_button_style(_fav_btn, Palette.PINK_HOT,
		PrismUI.Btn.SOLID if GameState.is_favorite(sid) else PrismUI.Btn.GHOST)
	_hint_l.text = "▌ %s" % _tier_desc(_tier, s)

	_density.queue_redraw()

	# 试听：选中曲目自动播放前奏片段（换曲才重启，同曲不打断）
	var audio := str(s.get("audio", ""))
	if audio != _preview_path and audio != "" and ResourceLoader.exists(audio):
		_preview_path = audio
		Music.play_preview(audio, float(s.get("preview_start", 0.0)))


var _preview_path := ""


func _tier_desc(t: int, s: Dictionary) -> String:
	var sid := str(s.get("id", ""))
	var base := "物量 %d · 音符速度 %.0f%%" % [
		ChartLibrary.tier_note_count(s, t), ChartLibrary.tier_speed_scale(t) * 100.0]
	match t:
		0: return base + " — EZ 裁掉部分 Flick，适合读谱练习"
		1: return base + " — HD 原谱，作者编排的基准难度"
		2: return base + " — IN 加速 + 判定线编排全开"
		3: return base + " — AT 极限档，仅高难曲目开放"
	return base


func _build_art(s: Dictionary) -> void:
	var holder: Control = _art_frame.get_node_or_null("art_holder")
	if holder == null:
		return
	for c in holder.get_children():
		c.queue_free()

	var ch_id := str(s.get("chapter", chapter_id))
	var key := _bg_key(ch_id)
	var path: String = str(StoryData.BACKGROUNDS.get(key, ""))
	if path != "" and ResourceLoader.exists(path):
		PrismUI.skew_cover_image(holder, ResourceLoader.load(path),
			Vector2(ART_W, ART_H), 1.3, Palette.SKEW * 0.4)
	# 叠加角色立绘（右侧半身，透明度低当剪影用）
	var char_meta: Dictionary = StoryData.CHARACTERS.get(str(s.get("character", "")), {})
	var art: String = str(char_meta.get("art", ""))
	if art != "" and ResourceLoader.exists(art):
		var tr := TextureRect.new()
		tr.texture = ResourceLoader.load(art)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(ART_W * 0.30, 0)
		tr.size = Vector2(ART_W * 0.70, ART_H)
		tr.modulate = Color(1, 1, 1, 0.48)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
	# 底部压暗 + 曲名水印
	PrismUI.shade_overlay(holder, Vector2(ART_W, ART_H), Color(0.02, 0.03, 0.05),
		0.06, 0.46, 0.14, Palette.SKEW * 0.4)
	var wm := PrismUI.italic_title(str(s.get("title", "")), 22, Color(1, 1, 1, 0.86))
	wm.position = Vector2(20, ART_H - 46)
	wm.size = Vector2(ART_W - 30, 28)
	wm.clip_text = true
	wm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(wm)
	var wm2 := PrismUI.tech_label("%s" % str(s.get("composer", s.get("artist", ""))), 9,
		Color(1, 1, 1, 0.55))
	wm2.position = Vector2(21, ART_H - 22)
	wm2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(wm2)
	# 渐变蒙版：AS 等稀有档位色描边
	var edge := PanelContainer.new()
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color(0, 0, 0, 0)
	esb.border_color = Color(accent.r, accent.g, accent.b, 0.45)
	esb.set_border_width_all(1)
	esb.set_corner_radius_all(0)
	esb.skew = Vector2(Palette.SKEW * 0.4, 0)
	edge.add_theme_stylebox_override("panel", esb)
	holder.add_child(edge)


func _draw_density(ci: CanvasItem) -> void:
	if _sel >= songs.size():
		return
	var s: Dictionary = songs[_sel]
	var sz: Vector2 = _density.size
	var notes: Array = s.get("notes", [])
	var dur := ChartLibrary.audio_length(str(s.get("audio", "")))
	if dur <= 0.0:
		dur = maxf(1.0, float(notes.size()) / 2.0)
	var buckets := 64
	var cnt := []
	cnt.resize(buckets)
	for i in buckets:
		cnt[i] = 0
	var peak := 1
	for n in notes:
		var t := float(n.get("t", 0.0))
		var b := clampi(int(t / dur * float(buckets)), 0, buckets - 1)
		cnt[b] = int(cnt[b]) + 1
		peak = maxi(peak, int(cnt[b]))
	# 底槽
	ci.draw_rect(Rect2(0, sz.y - 3, sz.x, 3), Color(1, 1, 1, 0.10))
	var bw := sz.x / float(buckets)
	for i in buckets:
		var v: float = float(cnt[i]) / float(peak)
		var h: float = maxf(2.0, v * (sz.y - 12.0))
		var x := float(i) * bw
		var y := sz.y - 3 - h
		# 颜色按密度梯度：稀疏青 → 密集粉
		var col := Palette.CYAN.lerp(Palette.PINK_HOT, clampf(v, 0.0, 1.0))
		ci.draw_rect(Rect2(x + 1, y, maxf(1.0, bw - 2), h), col)
	# 平均线
	var total := maxi(1, notes.size())
	var avg := float(total) / float(buckets)
	var ah := maxf(2.0, (avg / float(peak)) * (sz.y - 12.0))
	ci.draw_line(Vector2(0, sz.y - 3 - ah), Vector2(sz.x, sz.y - 3 - ah),
		Color(1, 1, 1, 0.55), 1.0)
	ci.draw_string(ThemeDB.fallback_font, Vector2(2, 10),
		"峰值 %d / 桶" % peak, HORIZONTAL_ALIGNMENT_LEFT, 96, 9, Color(1, 1, 1, 0.42))


# ================================================================ 启动

func _launch() -> void:
	if _sel >= songs.size():
		return
	var s: Dictionary = songs[_sel]
	var sid := str(s.get("id", ""))
	if not GameState.song_unlocked(str(s.get("chapter", chapter_id)), sid, int(s.get("slot", 0))):
		Sfx.play("paradox")
		_hint_l.text = "▌ 该曲目尚未解锁 —— 先通关上一首"
		return
	Music.stop_preview()
	Sfx.play_ui("ui_confirm")
	GameState.set_diff_pref(sid, _tier)
	GameState.set_setting("last_song", sid)
	GameState.set_setting("last_slot", int(s.get("slot", 0)))
	chose.emit(s, _tier, _auto_demo)


# ================================================================ 输入（滚轮 / 触屏滑动 / 方向键）

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		var k := (ev as InputEventKey).keycode
		if k == KEY_UP:
			_step(-1)
			get_viewport().set_input_as_handled()
		elif k == KEY_DOWN:
			_step(1)
			get_viewport().set_input_as_handled()
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			_launch()
			get_viewport().set_input_as_handled()
		elif k == KEY_ESCAPE and show_back:
			Music.stop_preview()
			back_pressed.emit()
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_step(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_step(1)
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			_drag_start = st.position
			_dragged = false
		else:
			if not _dragged and st.position.y < LIST_Y:
				_step(-1) if st.position.x < W * 0.5 else _step(1)
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		# 横向滑动切换曲目（列表在左侧，右侧滑动无意义）
		var dx := sd.position.x - _drag_start.x
		if absf(dx) > absf(sd.position.y - _drag_start.y) and absf(dx) > 48.0:
			_step(-1 if dx > 0 else 1)
			_drag_start = sd.position
			_dragged = true


## 在「可见的曲目」之间步进，跳过被筛掉的
func _step(d: int) -> void:
	var vis: Array = []
	for r in _list_box.get_children():
		if r.visible:
			vis.append(int(r.get_meta("idx")))
	if vis.is_empty():
		return
	var pos := 0
	for i in vis.size():
		if int(vis[i]) == _sel:
			pos = i
			break
	var np := clampi(pos + d, 0, vis.size() - 1)
	_select(int(vis[np]))
	# 让选中项滚进视野
	if _scroll:
		var row_h := float(ROW_H + 4)
		var top := float(pos) * row_h
		var vh := _scroll.size.y
		if np * row_h < _scroll.scroll_vertical:
			_scroll.scroll_vertical = int(np * row_h)
		elif (np + 1) * row_h > _scroll.scroll_vertical + vh:
			_scroll.scroll_vertical = int((np + 1) * row_h - vh + 8)


func _exit_tree() -> void:
	Music.stop_preview()


# ================================================================ 工具

func _chapter_color(ch_id: String) -> String:
	match ch_id:
		"ch0": return "#35d6ff"
		"ch1": return "#4f8cff"
		"ch2": return "#ffc94a"
		"ch3": return "#ff4f79"
		"ch4": return "#c86bff"
	return "#57f2ff"


func _bg_key(chapter: String) -> String:
	match chapter:
		"ch0": return "city"
		"ch1": return "rift"
		"ch2": return "lab"
		"ch3": return "void"
		"ch4": return "sanctum"
	return "rift"


func _fmt_time(sec: float) -> String:
	if sec <= 0.0:
		return "—"
	var m := int(sec) / 60
	var s := int(sec) % 60
	return "%d:%02d" % [m, s]


func _thousands(v: int) -> String:
	var t := str(v)
	var out := ""
	var c := 0
	for i in range(t.length() - 1, -1, -1):
		out = t[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out

