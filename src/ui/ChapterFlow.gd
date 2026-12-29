class_name ChapterFlow
extends Control
## 章节流程控制：剧情 → 选曲 → 难度确认 → 演出 → 游玩 → 结算
##
## 这是把剧情与玩法缝合起来的地方。
## 一章多曲（Phigros 式）：剧情结束后先进选曲页（SongSelectPanel），
## 选曲页已内建 EZ/HD/IN/AT 四难度卡片 + 收藏筛选 + AUTO 演示开关，
## 因此不再需要独立的难度页 —— 选曲页直接返回 (song, tier, auto)。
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
var _tier := 1
var _auto_demo := false
var _game_ui: GameHUD
var _songs: Array = []
var _song_slot := 0
var _story_only := false
var _skip_story := false
var _direct_song := ""
var _select_panel: SongSelectPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func start(chapter_id_param: String, chart_data: Chart) -> void:
	chapter_id = chapter_id_param
	chart = chart_data
	_story_only = bool(GameState.settings.get("story_only", false))
	_skip_story = bool(GameState.settings.get("skip_story", false))
	GameState.set_setting("skip_story", false)
	_auto_demo = bool(GameState.settings.get("auto_demo", false))
	GameState.set_setting("auto_demo", false)
	# 收藏页直选曲目：跳过剧情与选曲，直接进该曲难度确认
	_direct_song = str(GameState.settings.get("direct_song", ""))
	GameState.set_setting("direct_song", "")
	_songs = ChartLibrary.chapter_songs(chapter_id)
	_song_slot = int(GameState.settings.get("last_slot", 0))
	_tier = GameState.diff_pref_for(str(GameState.settings.get("last_song", "")))
	_build()
	if _direct_song != "":
		var ds: Dictionary = ChartLibrary.song_chart(_direct_song)
		if not ds.is_empty():
			_on_song_chosen(ds, _tier, _auto_demo)
			# 调试直跳（user://debug_autoplay.json）：再跨过「难度确认」页，
			# 直达倒数演出 → 游玩，便于内存/性能剖析。
			if not GameState.debug_cfg.is_empty():
				_start_performance()
			return
	if _story_only or _skip_story:
		# 仅剧情 / 跳过剧情直接选曲：都不需要再走分镜
		if _story_only:
			_start_story()
		else:
			_show_song_select()
	else:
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
	# 一章多曲（或跳过剧情）：进选曲页
	_show_song_select()


## 清掉除剧情层之外的自建层（重入安全）
func _clear_layers() -> void:
	for c in get_children():
		if c is Control and c != story_player and c != clock and c != music_player:
			c.queue_free()


# ================================================================ 选曲（Phigros 式左右分栏）

func _show_song_select() -> void:
	_stage = Stage.SONG
	story_player.visible = false
	_clear_layers()

	_select_panel = SongSelectPanel.new()
	_select_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_select_panel)
	_select_panel.setup(chapter_id, _songs, {
		"title_cn": "选择曲目",
		"title_en": "SONG SELECT — CHAPTER %s · %d SONGS" % [chapter_id.to_upper(), _songs.size()],
		"accent": Color.from_string(_chapter_color(), Palette.CYAN),
	})
	_select_panel.chose.connect(_on_song_chosen)
	_select_panel.back_pressed.connect(_to_main_menu)


func _on_song_chosen(s: Dictionary, tier: int, auto_demo: bool) -> void:
	_tier = tier
	_auto_demo = auto_demo
	_song_slot = int(s.get("slot", 0))
	GameState.set_setting("last_song", str(s.get("id", "")))
	GameState.set_setting("last_slot", _song_slot)
	_clear_layers()
	chart = Chart.new()
	chart.load_from_dict(s)
	_show_difficulty()


func _chapter_color() -> String:
	match chapter_id:
		"ch0": return "#35d6ff"
		"ch1": return "#4f8cff"
		"ch2": return "#ffc94a"
		"ch3": return "#ff4f79"
		"ch4": return "#c86bff"
	return "#57f2ff"


func _to_main_menu() -> void:
	Sfx.play_ui("ui_back")
	get_tree().change_scene_to_file("res://src/ui/Main.tscn")


# ================================================================ 难度确认

## 选曲页已选定难度档，这里只做一次「本档信息 + 确认」的过渡页。
## 保留它而不是直接开打，是为了给玩家一个「确认即将游玩哪一档」的停顿，
## 同时把物量 / 谱师 / 判定线机制提示一次性交代清楚。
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

	var amb := AmbientBG.new()
	var col := Palette.diff_color(_tier)
	amb.accent = col
	amb.accent2 = Palette.PINK_HOT
	amb.glow_from = Color(0.14, 0.24, 0.38)
	amb.glow_at = Vector2(0.30, 0.42)
	amb.glow_strength = 0.26
	amb.rings = true
	amb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(amb)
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

	var lpanel := PanelContainer.new()
	lpanel.custom_minimum_size = Vector2(470, 250)
	var lpsb := Palette.accent_left_panel(
		Color(0.055, 0.075, 0.115, 0.9), col, 4, Vector4(22, 18, 28, 18))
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

	var title_cn := PrismUI.tech_label("", 12, col)
	title_cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_cn.text = "%s   ·   CHAPTER %s · SLOT %d" % [
		chart.data.title_cn if chart.data.title_cn != "" else "—",
		chapter_id.to_upper(), _song_slot]
	linfo.add_child(title_cn)

	var artist := Label.new()
	artist.text = "原曲作者：%s      谱师：%s" % [
		chart.data.composer if chart.data.composer != "" else chart.data.artist,
		ChartLibrary.charter_name(chart.to_dict())]
	artist.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	artist.add_theme_font_size_override("font_size", 15)
	artist.add_theme_color_override("font_color", Palette.MUTED)
	linfo.add_child(artist)

	var lvl := int(ChartLibrary.tier_level(chart.to_dict(), _tier))
	var meta := PrismUI.tech_label("", 13, col)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	meta.text = "BPM %.0f   ·   物量 %d   ·   %s %d" % [
		chart.data.bpm, chart.data.notes.size(), Palette.diff_name(_tier), lvl]
	linfo.add_child(meta)

	var leaf_path := PrismUI.tech_label("", 11, Palette.DIM)
	leaf_path.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var sp_now: Dictionary = GameState.progress.get("song_progress", {}).get(chart.data.id, {})
	var bnow := int(sp_now.get("best_score", 0))
	leaf_path.text = ("本曲最佳 %d  %s" % [_thousands(bnow), str(sp_now.get("best_rank", ""))]
		if bnow > 0 else "本曲尚未通关")
	linfo.add_child(leaf_path)

	# 右列：确认 / 返回
	var rcol := VBoxContainer.new()
	rcol.custom_minimum_size = Vector2(430, 0)
	rcol.alignment = BoxContainer.ALIGNMENT_CENTER
	rcol.add_theme_constant_override("separation", 14)
	vb.add_child(rcol)

	var head2 := PrismUI.italic_title("确认难度", 22, Palette.WHITE)
	head2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rcol.add_child(head2)

	var hint2 := PrismUI.tech_label(
		"NOTE SPEED %.0f%%   ·   %s" % [ChartLibrary.tier_speed_scale(_tier) * 100.0,
			"EZ 裁掉部分 Flick" if _tier == 0 else (
				"HD 原谱编排" if _tier == 1 else (
					"IN 加速 + 判定线全开" if _tier == 2 else "AT 极限档"))],
		10, Palette.MUTED)
	hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rcol.add_child(hint2)

	var go := PrismUI.slant_button("开始  ▶", col, PrismUI.Btn.PRIMARY,
		Vector2(430, 66), 22)
	go.pressed.connect(func():
		Sfx.play_ui("ui_confirm")
		_start_performance())
	rcol.add_child(go)

	var pick := PrismUI.slant_button("← 重选曲目", Palette.CYAN, PrismUI.Btn.GHOST,
		Vector2(430, 44), 15)
	pick.pressed.connect(func():
		Sfx.play_ui("ui_back")
		_show_song_select())
	rcol.add_child(pick)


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


func _start_performance() -> void:
	_stage = Stage.PERFORMANCE
	for c in get_children():
		if c is Control and c != story_player:
			c.queue_free()

	# 应用难度（按档位调整谱面与音符速度）
	_apply_difficulty(_tier)
	var speed := ChartLibrary.tier_speed_scale(_tier)
	GameState.set_setting("note_speed", speed)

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
		"%s — %s   ·   %s %d" % [chapter_id.to_upper(),
			chart.data.title_cn if chart.data.title_cn != "" else "",
			Palette.diff_name(_tier),
			int(ChartLibrary.tier_level(chart.to_dict(), _tier))],
		11, Palette.diff_color(_tier))
	song_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(song_sub)

	var count := PrismUI.italic_title("3", 110, Palette.CYAN)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(count)

	# 倒数动画（无淡入淡出：用户明确要求去掉长淡入淡出，改用直接硬切 + 缩放脉冲）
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

	_start_game()


## 按难度档调整谱面
##   EZ：裁掉部分 FLICK（读谱练习）
##   HD：原样
##   IN：谱面不变但判定速度更快（由 note_speed 承担）
##   AT：保留全部 + HOLD 尾端拉长 + 额外叠一层同轨反拍 Tap
func _apply_difficulty(tier: int) -> void:
	match tier:
		0:
			var kept: Array = []
			for i in range(chart.data.notes.size()):
				var n: Chart.Note = chart.data.notes[i]
				if n.type == Chart.NoteType.FLICK and (i % 3 == 0):
					continue
				kept.append(n)
			chart.data.notes = kept
			chart.data.notes_count = kept.size()
		3:
			var extra: Array = []
			var beat := 60.0 / maxf(1.0, chart.data.bpm)
			for n in chart.data.notes:
				if n.type == Chart.NoteType.HOLD:
					n.hold_time *= 1.25
					n.end_time = n.time + n.hold_time
				# 每隔 4 个音符，在反拍补一个 Drag，提升读谱密度
				if int(n.time / (0.5 * beat)) % 4 == 0 and n.type == Chart.NoteType.TAP:
					var d := Chart.Note.new(n.time + 0.5 * beat,
						(n.lane + 2) % 4, Chart.NoteType.SLIDE, 0.0)
					d.above = n.above
					d.seed = hash("%d_%d" % [int(d.time * 1000.0), d.lane])
					extra.append(d)
			if not extra.is_empty():
				chart.data.notes.append_array(extra)
				chart.data.notes.sort_custom(func(a, b): return a.time < b.time)
				chart.data.notes_count = chart.data.notes.size()


func _start_game() -> void:
	_stage = Stage.GAME
	for c in get_children():
		if c is Control and c != story_player:
			c.queue_free()

	var load := _build_loading_layer()
	add_child(load)

	game_scene = GameScene.new()
	game_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(game_scene)
	game_scene.setup(chart, clock)

	_game_ui = GameHUD.new()
	_game_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_game_ui)
	game_scene.hud = _game_ui

	# HUD 的 AUTO / 暂停菜单接到 GameScene 与流程控制
	_game_ui.auto_toggled.connect(func(on: bool): game_scene.set_auto(on))
	_game_ui.pause_requested.connect(func(): game_scene.request_pause())
	_game_ui.resume_requested.connect(func(): game_scene.resume())
	_game_ui.retry_requested.connect(_restart_game)
	_game_ui.finish_requested.connect(func(): game_scene.force_finish())
	_game_ui.quit_requested.connect(_to_main_menu)

	# 选曲页勾了 AUTO 演示 → 开局就开
	_game_ui.set_auto(_auto_demo)
	game_scene.set_auto(_auto_demo)

	# 加载音频
	if chart.data.audio_path != "" and ResourceLoader.exists(chart.data.audio_path):
		music_player.stream = ResourceLoader.load(chart.data.audio_path)
		music_player.volume_db = chart.data.bgm_gain_db
		music_player.bus = "Music"
	clock.set_user_offset(float(GameState.settings.get("offset_ms", 0.0)))
	clock.start(1.4)


## 重开一局：重置本局状态并重跑游玩层（不重新走剧情/选曲）
func _restart_game() -> void:
	_clear_layers()
	if clock:
		clock.stop()
	_start_performance()


## 加载页：随机游戏壁纸 + 底部 Tips（点击/按键跳过）
func _build_loading_layer() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wall := _random_wallpaper()
	if wall != "":
		bg.texture = ResourceLoader.load(wall)
	layer.add_child(bg)

	var veil := ColorRect.new()
	veil.color = Color(Palette.BG0.r, Palette.BG0.g, Palette.BG0.b, 0.74)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)

	var mark := PrismUI.italic_title("PULSE PARADOX", 30, Palette.WHITE)
	mark.position = Vector2(56, 60)
	mark.add_theme_font_override("font", PrismUI.tracked(5))
	layer.add_child(mark)

	var tip := PrismUI.tech_label(
		"▌ %s" % _random_tip(), 11, Palette.MUTED)
	tip.position = Vector2(56, H_CONST - 84)
	layer.add_child(tip)

	var tip2 := PrismUI.tech_label(
		"▌ %s" % _random_tip(), 10, Color(0.42, 0.46, 0.54))
	tip2.position = Vector2(56, H_CONST - 62)
	layer.add_child(tip2)

	var cr := PrismUI.tech_label(
		"COPYRIGHT © 2026 MZHZYX  ·  GITHUB.COM/MZHZYX  ·  QQ 2807043960  ·  ZYX7263@QQ.COM",
		9, Color(0.48, 0.51, 0.60))
	cr.position = Vector2(56, H_CONST - 36)
	layer.add_child(cr)

	return layer


const H_CONST := 720.0


## 随机游戏壁纸（章节场景图 + 立绘轮播）
func _random_wallpaper() -> String:
	var pool: Array = []
	for key in StoryData.BACKGROUNDS.keys():
		var p := str(StoryData.BACKGROUNDS[key])
		if p != "" and ResourceLoader.exists(p):
			pool.append(p)
	for key in StoryData.CHARACTERS.keys():
		var p := str(StoryData.CHARACTERS[key].get("art", ""))
		if p != "" and ResourceLoader.exists(p):
			pool.append(p)
	if pool.is_empty():
		return ""
	return str(pool[randi() % pool.size()])


const TIPS := [
	"GOOD 与 BAD 不断连击，只有 MISS 会清零连击。",
	"Flick 需要朝任意方向快速滑动，不只是点一下。",
	"Drag 音符只要手指经过该轨道就算命中。",
	"按住 Hold 到你看到进度条填满再松手。",
	"设置里可以单独调整谱面延时，手感不对就来这里校准。",
	"判定线会移动、分裂、甚至消失 —— 记住它的位置再出手。",
	"AUTO 演示可以随时开关，用来观察谱面结构。",
	"连击越高，共鸣值涨得越快；共鸣满了会进入悖论模式。",
	"EZ 会裁掉部分 Flick，用来练习读谱；AT 是极限档。",
	"每一首都单独记分，通关前一曲才解锁下一首。",
]


func _random_tip() -> String:
	return str(TIPS[randi() % TIPS.size()])


func _process(_delta: float) -> void:
	if _stage == Stage.GAME and game_scene and game_scene.hud:
		if game_scene.hud.has_method("is_result_shown") and game_scene.hud.is_result_shown():
			_stage = Stage.RESULT
