class_name ChapterFlow
extends Control
## 章节流程控制：剧情 → 曲目 → 难度 → 演出 → 游玩 → 结算
##
## 这是把剧情与玩法缝合起来的地方。
## 一章多曲（Phigros 式）：剧情结束后先选曲目，再选难度。
##
## 若 story_only（主页「剧情」按钮进入）：跳过曲目/难度/游玩，只播剧情。

signal flow_finished

enum Stage { STORY, SONG, DIFFICULTY, PERFORMANCE, GAME, RESULT }

var chart: Chart
var clock: AudioClock
var story_player: StoryPlayer
var game_scene: GameScene
var music_player: AudioStreamPlayer

var chapter_id := "ch0"
var _stage := Stage.STORY
var _difficulty := 0
var _game_ui: GameHUD
var _songs: Array = []
var _song_slot := 0
var _story_only := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func start(chapter_id_param: String, chart_data: Chart) -> void:
	chapter_id = chapter_id_param
	chart = chart_data
	_story_only = bool(GameState.settings.get("story_only", false))
	_songs = ChartLibrary.chapter_songs(chapter_id)
	_song_slot = int(GameState.settings.get("last_slot", 0))
	_build()
	_start_story()


func _build() -> void:
	# 音频播放器（游戏内）
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	clock = AudioClock.new()
	add_child(clock)
	clock.setup(music_player, "Music")

	# 剧情层
	story_player = StoryPlayer.new()
	story_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(story_player)
	story_player.finished.connect(_on_story_finished)


func _start_story() -> void:
	_stage = Stage.STORY
	story_player.visible = true
	story_player.load_chapter(chapter_id)
	Music.stop(0.6)
	Music.play_music("res://assets/music/story_bgm.ogg", 1.2)


func _on_story_finished() -> void:
	if _story_only:
		get_tree().change_scene_to_file("res://src/ui/Main.tscn")
		return
	# 一章多曲：先看是否需要选曲
	if _songs.size() > 1:
		_show_song_select()
	else:
		_show_difficulty()


## 清掉除剧情层之外的自建层（重入安全）
func _clear_layers() -> void:
	for c in get_children():
		if c is Control and c != story_player and c != clock and c != music_player:
			c.queue_free()


# ================================================================ 选曲

func _show_song_select() -> void:
	_stage = Stage.SONG
	story_player.visible = false
	_clear_layers()

	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	# 斜切标题块
	var head := PanelContainer.new()
	head.position = Vector2(56, 34)
	head.size = Vector2(420, 62)
	var hs := Palette.accent_left_panel(
		Color(0.07, 0.10, 0.15, 0.9), Palette.CYAN, 4, Vector4(20, 12, 26, 12))
	hs.skew = Vector2(Palette.SKEW * 0.6, 0)
	head.add_theme_stylebox_override("panel", hs)
	layer.add_child(head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	hv.add_child(PrismUI.italic_title("选择曲目", 24, Palette.WHITE))
	hv.add_child(PrismUI.tech_label(
		"CHAPTER %s — %d SONGS" % [chapter_id.to_upper(), _songs.size()], 10, Palette.MUTED))

	# 卡片横排（尺寸按曲目数自适应，整体水平居中）
	#   可用纵向区间 124..470，底部信息条随后续卡片底边浮动，
	#   避免「少曲时卡片贴左空一片」或「卡片变高后压住文字」。
	var n := _songs.size()
	var card_h: float = CARD_H
	var card_w: float = CARD_W
	var gap: float = 18.0 if n <= 4 else 12.0
	var total: float = card_w * float(n) + gap * float(maxi(0, n - 1))
	# 整排水平居中；超宽时从左起排（不会超出 1280 太多，暂不做换行）
	var row_x: float = maxf(40.0, (W_CONST - total) * 0.5)
	var row := HBoxContainer.new()
	row.position = Vector2(row_x, 124)
	row.size = Vector2(total, card_h)
	row.add_theme_constant_override("separation", int(gap))
	layer.add_child(row)
	var cards_bottom := 124.0 + card_h

	var tip_y := maxf(492.0, cards_bottom + 20.0)
	var rt := Label.new()
	rt.position = Vector2(56, tip_y)
	rt.add_theme_font_size_override("font_size", 13)
	rt.add_theme_color_override("font_color", Color(0.667, 0.702, 0.773))
	rt.text = "通关前一曲后解锁下一首。"
	layer.add_child(rt)

	var back := PrismUI.slant_button("← 返回主菜单", Palette.CYAN, PrismUI.Btn.GHOST,
		Vector2(190, 42), 14)
	back.position = Vector2(W_CONST - 246, tip_y + 4)
	back.pressed.connect(_to_main_menu)
	layer.add_child(back)

	var title_l := PrismUI.italic_title("", 34, Palette.WHITE)
	title_l.position = Vector2(56, tip_y + 36)
	layer.add_child(title_l)
	var meta_l := PrismUI.tech_label("", 12, Palette.MUTED)
	meta_l.position = Vector2(56, tip_y + 86)
	layer.add_child(meta_l)
	layer.set_meta("title_l", title_l)
	layer.set_meta("meta_l", meta_l)

	for i in range(_songs.size()):
		var s: Dictionary = _songs[i]
		var slot := int(s.get("slot", i))
		var sid := str(s.get("id", ""))
		var unlocked := GameState.song_unlocked(chapter_id, sid, slot)
		var card := PrismUI.slant_button("", Palette.CYAN, PrismUI.Btn.GHOST,
			Vector2(card_w, card_h), 16)
		card.disabled = not unlocked
		_style_song_card(card, s, unlocked, Vector2(card_w, card_h))
		if unlocked:
			card.pressed.connect(func():
				Sfx.play_ui("ui_confirm")
				_start_performance_from(s))
			card.mouse_entered.connect(func():
				title_l.text = "%s  ·  %s" % [str(s.get("title", "")), str(s.get("title_cn", ""))]
				_write_song_meta(meta_l, s))
		row.add_child(card)

	# 预填第一首
	if _songs.size() > 0:
		var s0: Dictionary = _songs[0]
		title_l.text = "%s  ·  %s" % [str(s0.get("title", "")), str(s0.get("title_cn", ""))]
		_write_song_meta(meta_l, s0)


const W_CONST := 1280.0


## 卡片尺寸固定 —— 卡内各元素（徽标 / 难度 chip / 标题 / 成绩）的
##   横纵坐标都是按 268×340 调过并目视验证过的，改成自适应会让元素错位。
##   少曲时的问题（右侧大面积空白）靠「整排水平居中」解决，不动卡片本身。
const CARD_W := 268.0
const CARD_H := 340.0


func _write_song_meta(l: Label, s: Dictionary) -> void:
	l.text = "原作者 %s   |   BPM %.0f   |   %s   |   等级 %d" % [
		str(s.get("composer", s.get("artist", "—"))),
		float(s.get("bpm", 120.0)),
		Palette.diff_name(_tier_of(int(s.get("difficulty", 8)))),
		int(s.get("difficulty", 8))]


func _tier_of(level: int) -> int:
	if level <= 8: return 0
	if level <= 12: return 1
	if level <= 15: return 2
	return 3


func _style_song_card(card: Button, s: Dictionary, unlocked: bool, sz: Vector2) -> void:
	var tier := _tier_of(int(s.get("difficulty", 8)))
	var acc: Color = Palette.diff_color(tier)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.PANEL_SOLID
	sb.border_color = Palette.LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.skew = Vector2(Palette.SKEW * 0.5, 0)
	if not unlocked:
		sb.bg_color = Color(0.031, 0.039, 0.055)
	card.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.border_color = acc
	card.add_theme_stylebox_override("hover", sbh)
	card.add_theme_stylebox_override("pressed", sbh)
	card.add_theme_stylebox_override("focus", sbh)
	card.add_theme_stylebox_override("disabled", sb)
	card.clip_contents = false

	# 背景场景画（斜切采样）
	var bkey := _chapter_background_key()
	var bpath: String = str(StoryData.BACKGROUNDS.get(bkey, ""))
	if ResourceLoader.exists(bpath):
		var tex: Texture2D = ResourceLoader.load(bpath)
		var img := PrismUI.skew_cover_image(card, tex, sz, 1.5, Palette.SKEW * 0.5)
		if not unlocked:
			img.modulate = Color(0.5, 0.5, 0.55, 0.55)
	PrismUI.shade_overlay(card, sz, Color(0.02, 0.03, 0.05), 0.06, 0.42, 0.10,
		Palette.SKEW * 0.5)

	# 底部标题（贴着卡底往上排，随卡高浮动）
	var txt_w := sz.x - 36.0
	var ty := sz.y - 104.0
	var tt := PrismUI.italic_title(str(s.get("title", "")), 20, Palette.WHITE)
	tt.position = Vector2(18, ty)
	tt.size = Vector2(txt_w, 26)
	tt.clip_text = true
	tt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tt)

	var cn := PrismUI.tech_label(str(s.get("title_cn", "")), 11, acc)
	cn.position = Vector2(18, ty + 28)
	cn.size = Vector2(txt_w, 16)
	cn.clip_text = true
	cn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cn)

	var au := PrismUI.tech_label(str(s.get("composer", s.get("artist", ""))), 9,
		Color(0.62, 0.65, 0.72))
	au.position = Vector2(18, ty + 48)
	au.size = Vector2(txt_w, 14)
	au.clip_text = true
	au.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	au.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(au)

	# 成绩 / 锁定
	if not unlocked:
		var mask := ColorRect.new()
		mask.position = Vector2.ZERO
		mask.size = sz
		mask.color = Color(0.016, 0.024, 0.035, 0.72)
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mask)
		var mid_y := sz.y * 0.42
		var lk := PrismUI.italic_title("未解锁", 20, Color(1, 1, 1, 0.86))
		lk.position = Vector2(0, mid_y)
		lk.size = Vector2(sz.x, 28)
		lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(lk)
		var lk2 := PrismUI.tech_label("须先通关上一曲", 10, Palette.MUTED)
		lk2.position = Vector2(0, mid_y + 30)
		lk2.size = Vector2(sz.x, 16)
		lk2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(lk2)
		return

	var sp: Dictionary = GameState.progress.get("song_progress", {}).get(
		str(s.get("id", "")), {})
	var best := int(sp.get("best_score", 0))
	var rank := str(sp.get("best_rank", ""))
	var info := PrismUI.tech_label(
		("BEST %d  %s" % [best, rank]) if best > 0 else "尚未通关", 10,
		Palette.CYAN if best > 0 else Palette.DIM)
	info.position = Vector2(18, sz.y - 24.0)
	card.add_child(info)


func _start_performance_from(s: Dictionary) -> void:
	_song_slot = int(s.get("slot", 0))
	GameState.set_setting("last_song", str(s.get("id", "")))
	GameState.set_setting("last_slot", _song_slot)
	_clear_layers()
	# 换谱
	chart = Chart.new()
	chart.load_from_dict(s)
	_show_difficulty()


func _to_main_menu() -> void:
	Sfx.play_ui("ui_back")
	get_tree().change_scene_to_file("res://src/ui/Main.tscn")


func _on_story_finished_old() -> void:
	_show_difficulty()


# ================================================================ 难度

func _show_difficulty() -> void:
	_stage = Stage.DIFFICULTY
	story_player.visible = false
	_clear_layers()
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	# 背景氛围层（沿用章节配色 + 光斑）
	var amb := AmbientBG.new()
	amb.accent = Palette.CYAN
	amb.accent2 = Palette.PINK_HOT
	amb.glow_from = Color(0.14, 0.24, 0.38)
	amb.glow_at = Vector2(0.30, 0.42)
	amb.glow_strength = 0.26
	amb.rings = true
	amb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(amb)

	# 空心巨字背景（曲目英文名首词）
	amb.add_child(_giant_for(chart))

	var vb := HBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.anchor_left = 0.06
	vb.anchor_right = 0.94
	vb.anchor_top = 0.5
	vb.anchor_bottom = 0.5
	vb.offset_top = -196
	vb.offset_bottom = 196
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 44)
	layer.add_child(vb)

	# 左列：曲目信息（斜切左条面板）
	var lpanel := PanelContainer.new()
	lpanel.custom_minimum_size = Vector2(470, 250)
	var lpsb := Palette.accent_left_panel(
		Color(0.055, 0.075, 0.115, 0.9), Palette.CYAN, 4, Vector4(22, 18, 28, 18))
	lpsb.skew = Vector2(Palette.SKEW * 0.45, 0)
	lpanel.add_theme_stylebox_override("panel", lpsb)
	vb.add_child(lpanel)

	var linfo := VBoxContainer.new()
	linfo.alignment = BoxContainer.ALIGNMENT_CENTER
	linfo.add_theme_constant_override("separation", 9)
	lpanel.add_child(linfo)

	var title := PrismUI.italic_title(chart.data.title, 40, Palette.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	linfo.add_child(title)

	var title_cn := PrismUI.tech_label("", 12, Palette.CYAN)
	title_cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_cn.text = "CHAPTER %s   ·   SLOT %d" % [chapter_id.to_upper(), _song_slot]
	linfo.add_child(title_cn)

	var artist := Label.new()
	artist.text = "原曲作者：%s" % (chart.data.composer if chart.data.composer != "" else chart.data.artist)
	artist.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	artist.add_theme_font_size_override("font_size", 15)
	artist.add_theme_color_override("font_color", Palette.MUTED)
	linfo.add_child(artist)

	var meta := PrismUI.tech_label("", 13, Palette.CYAN)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	meta.text = "BPM %.0f   ·   音符 %d   ·   等级 %d" % [
		chart.data.bpm, chart.data.notes.size(), chart.data.difficulty]
	linfo.add_child(meta)

	var leaf_path := PrismUI.tech_label("", 11, Palette.DIM)
	leaf_path.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var sp_now: Dictionary = GameState.progress.get("song_progress", {}).get(chart.data.id, {})
	var bnow := int(sp_now.get("best_score", 0))
	leaf_path.text = ("本曲最佳 %d  %s" % [bnow, str(sp_now.get("best_rank", ""))]
		if bnow > 0 else "本曲尚未通关")
	linfo.add_child(leaf_path)

	# 右列：难度按钮（斜切 SOLID/PRIMARY 组）
	var rdiff := VBoxContainer.new()
	rdiff.custom_minimum_size = Vector2(430, 0)
	rdiff.alignment = BoxContainer.ALIGNMENT_CENTER
	rdiff.add_theme_constant_override("separation", 10)
	vb.add_child(rdiff)

	var diff_title := PrismUI.italic_title("选择难度", 22, Palette.WHITE)
	diff_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rdiff.add_child(diff_title)

	var diffs := [
		["EZ  简单", 0.82, 0.55, Palette.DIFF_EZ],
		["HD  普通", 1.0, 0.8, Palette.DIFF_HD],
		["IN  困难", 1.12, 1.0, Palette.DIFF_IN],
	]
	for d in diffs:
		var b: Button = PrismUI.slant_button(str(d[0]), Color(d[3]),
			PrismUI.Btn.SOLID, Vector2(430, 54), 19)
		b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
		b.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			_difficulty = int(float(d[1]) * 100)
			GameState.set_setting("diff_tier", 0 if float(d[1]) < 0.9 else (1 if float(d[1]) < 1.05 else 2))
			_start_performance(float(d[1]), float(d[2])))
		rdiff.add_child(b)

	var back: Button = PrismUI.slant_button("← 返回", Palette.CYAN, PrismUI.Btn.GHOST,
		Vector2(430, 42), 14)
	back.pressed.connect(func():
		Sfx.play_ui("ui_back")
		get_tree().change_scene_to_file("res://src/ui/Main.tscn"))
	rdiff.add_child(back)


## 难度页背景空心巨字
func _giant_for(ct: Chart) -> Label:
	var word := ct.data.title.split(" ")[0]
	var g := PrismUI.giant_word(word, 300, 3, Color(1, 1, 1, 0.035))
	g.position = Vector2(700, 130)
	g.size = Vector2(540, 420)
	return g


## 各章节对应的演出背景
func _chapter_background_key() -> String:
	match chapter_id:
		"ch0": return "city"
		"ch1": return "rift"
		"ch2": return "lab"
		"ch3": return "void"
		"ch4": return "sanctum"
	return "rift"


func _style_light_button(b: Button) -> void:
	b.add_theme_color_override("font_color", Palette.TEXT)
	b.add_theme_color_override("font_hover_color", Palette.TEAL)
	b.add_theme_color_override("font_pressed_color", Palette.PAPER_DEEP)
	b.add_theme_stylebox_override("normal", Palette.button_style(Palette.CARD, Palette.STROKE))
	b.add_theme_stylebox_override("hover", Palette.button_style(Palette.PAPER_DEEP, Palette.TEAL))
	b.add_theme_stylebox_override("pressed", Palette.button_style(Palette.PINK, Palette.PINK))
	b.add_theme_stylebox_override("focus", Palette.button_style(Color(0, 0, 0, 0), Palette.TEAL))


func _start_performance(note_speed: float, sfx_gain: float) -> void:
	_stage = Stage.PERFORMANCE
	# 移除难度层
	for c in get_children():
		if c is Control and c != story_player:
			c.queue_free()

	# 应用难度（谱面调整：简单减少音符，普通原样，困难增加）
	_apply_difficulty(note_speed)
	GameState.set_setting("note_speed", note_speed)

	# 演出层：倒数 + 标题
	var perf := Control.new()
	perf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(perf)

	var bg := TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.70, 0.82, 0.95, 0.35)
	perf.add_child(bg)
	var scene_bg: String = str(StoryData.BACKGROUNDS.get(_chapter_background_key(), ""))
	if scene_bg != "" and ResourceLoader.exists(scene_bg):
		bg.texture = ResourceLoader.load(scene_bg)

	var veil := ColorRect.new()
	veil.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	perf.add_child(veil)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	perf.add_child(vb)

	var song_title := PrismUI.italic_title(chart.data.title, 46, Palette.WHITE)
	song_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(song_title)

	var song_sub := PrismUI.tech_label(
		"%s — %s   ·   %s" % [chapter_id.to_upper(),
			chart.data.title_cn if chart.data.title_cn != "" else "",
			Palette.diff_name(_tier_of(chart.data.difficulty))],
		11, Palette.CYAN)
	song_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(song_sub)

	var count := PrismUI.italic_title("3", 110, Palette.CYAN)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(count)

	# 倒数动画
	var n := 3
	while n > 0:
		count.text = str(n)
		count.scale = Vector2(1.5, 1.5)
		count.pivot_offset = count.size * 0.5
		var tw := create_tween()
		tw.tween_property(count, "scale", Vector2(2.1, 2.1), 0.28)
		tw.tween_property(count, "scale", Vector2(2.1, 2.1), 0.22)
		Sfx.play("ui_move", 0.8)
		await get_tree().create_timer(0.5).timeout
		n -= 1
	count.text = "GO"
	Sfx.play("ui_confirm")
	await get_tree().create_timer(0.45).timeout

	# 开始游戏
	_start_game(sfx_gain)


func _apply_difficulty(note_speed: float) -> void:
	# EASY: 移除部分 FLICK 与 HOLD 尾部音符
	if note_speed < 0.9:
		var kept: Array = []
		for i in range(chart.data.notes.size()):
			var n: Chart.Note = chart.data.notes[i]
			if n.type == Chart.NoteType.FLICK and (i % 3 == 0):
				continue
			kept.append(n)
		chart.data.notes = kept
		chart.data.notes_count = kept.size()
	# HARD: 给 HOLD 加长尾
	elif note_speed > 1.05:
		for n in chart.data.notes:
			if n.type == Chart.NoteType.HOLD:
				n.hold_time *= 1.25
				n.end_time = n.time + n.hold_time


func _start_game(sfx_gain: float) -> void:
	_stage = Stage.GAME
	for c in get_children():
		if c is Control and c != story_player:
			c.queue_free()

	game_scene = GameScene.new()
	game_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(game_scene)
	game_scene.setup(chart, clock)

	_game_ui = GameHUD.new()
	_game_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_game_ui)
	game_scene.hud = _game_ui

	# 加载音频
	if chart.data.audio_path != "" and ResourceLoader.exists(chart.data.audio_path):
		music_player.stream = ResourceLoader.load(chart.data.audio_path)
		music_player.volume_db = chart.data.bgm_gain_db
		music_player.bus = "Music"
	clock.set_user_offset(float(GameState.settings.get("offset_ms", 0.0)))
	clock.start(2.2)

	# 暂停/恢复
	_set_pause_ability(true)


func _set_pause_ability(enabled: bool) -> void:
	pass


func _process(_delta: float) -> void:
	if _stage == Stage.GAME and game_scene and game_scene.hud:
		if game_scene.hud.has_method("is_result_shown") and game_scene.hud.is_result_shown():
			_stage = Stage.RESULT
