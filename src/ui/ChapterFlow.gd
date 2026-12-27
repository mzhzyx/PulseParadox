class_name ChapterFlow
extends Control
## 章节流程控制：剧情 → 选难度 → 演出 → 游玩 → 结算
##
## 这是把剧情与玩法缝合起来的地方：
##  - 剧情分镜结束后，进入难度选择
##  - 选完难度，进入演出（演出前奏 + 谱面加载）
##  - 演出结束，正式开始判定

signal flow_finished

enum Stage { STORY, DIFFICULTY, PERFORMANCE, GAME, RESULT }

var chart: Chart
var clock: AudioClock
var story_player: StoryPlayer
var game_scene: GameScene
var music_player: AudioStreamPlayer

var chapter_id := "ch0"
var _stage := Stage.STORY
var _difficulty := 0
var _game_ui: GameHUD


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func start(chapter_id_param: String, chart_data: Chart) -> void:
	chapter_id = chapter_id_param
	chart = chart_data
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
	_show_difficulty()


func _show_difficulty() -> void:
	_stage = Stage.DIFFICULTY
	story_player.visible = false
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(Palette.PAPER.r, Palette.PAPER.g, Palette.PAPER.b, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	var vb := HBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.anchor_left = 0.08
	vb.anchor_right = 0.92
	vb.anchor_top = 0.5
	vb.anchor_bottom = 0.5
	vb.offset_top = -190
	vb.offset_bottom = 190
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 40)
	layer.add_child(vb)

	# 左列：曲目信息
	var linfo := VBoxContainer.new()
	linfo.custom_minimum_size = Vector2(460, 0)
	linfo.alignment = BoxContainer.ALIGNMENT_CENTER
	linfo.add_theme_constant_override("separation", 10)
	vb.add_child(linfo)

	var title := Label.new()
	title.text = chart.data.title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Palette.INK)
	linfo.add_child(title)

	var artist := Label.new()
	artist.text = "原曲作者：%s" % (chart.data.composer if chart.data.composer != "" else chart.data.artist)
	artist.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	artist.add_theme_font_size_override("font_size", 16)
	artist.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	linfo.add_child(artist)

	var meta := Label.new()
	meta.text = "BPM %.0f   ·   音符 %d   ·   难度等级 %d" % [
		chart.data.bpm, chart.data.notes.size(), chart.data.difficulty]
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", Palette.TEAL)
	linfo.add_child(meta)

	# 右列：难度按钮
	var rdiff := VBoxContainer.new()
	rdiff.custom_minimum_size = Vector2(360, 0)
	rdiff.alignment = BoxContainer.ALIGNMENT_CENTER
	rdiff.add_theme_constant_override("separation", 12)
	vb.add_child(rdiff)

	var diff_title := Label.new()
	diff_title.text = "选择难度"
	diff_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	diff_title.add_theme_font_size_override("font_size", 18)
	diff_title.add_theme_color_override("font_color", Palette.TEAL)
	rdiff.add_child(diff_title)

	var diffs := [
		["EASY  简单", 0.82, 0.55],
		["NORMAL  普通", 1.0, 0.8],
		["HARD  困难", 1.12, 1.0],
	]
	for d in diffs:
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", 20)
		_style_light_button(b)
		b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
		b.pressed.connect(func():
			Sfx.play_ui("ui_confirm")
			_difficulty = int(d[1] * 100)
			_start_performance(float(d[1]), float(d[2])))
		rdiff.add_child(b)

	var back := Button.new()
	back.text = "返回主菜单"
	back.custom_minimum_size = Vector2(0, 44)
	back.add_theme_font_size_override("font_size", 16)
	_style_light_button(back)
	back.pressed.connect(func():
		Sfx.play_ui("ui_back")
		get_tree().change_scene_to_file("res://src/ui/Main.tscn"))
	rdiff.add_child(back)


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
	veil.color = Color(Palette.PAPER.r, Palette.PAPER.g, Palette.PAPER.b, 0.55)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	perf.add_child(veil)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	perf.add_child(vb)

	var song_title := Label.new()
	song_title.text = chart.data.title
	song_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	song_title.add_theme_font_size_override("font_size", 42)
	song_title.add_theme_color_override("font_color", Palette.INK)
	vb.add_child(song_title)

	var count := Label.new()
	count.text = "3"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.add_theme_font_size_override("font_size", 96)
	count.add_theme_color_override("font_color", Palette.TEAL)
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
