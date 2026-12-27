class_name GameScene
extends Control
## 主游戏场景：判定线、音符、输入、背景动效
##
## 手感要点：
##  - 音符判定时间来自 AudioClock（音频位置），不是帧时间。
##  - 输入用「按下瞬间的歌曲时间」判定，而非帧末时间，减少一帧误差。
##  - 判定线在音符到达前会随节拍呼吸，给玩家预备感。

const LANE_X := [0.16, 0.383, 0.617, 0.84]
## 横屏 1280×720：判定线放在屏幕 3/4 处（Phigros 习惯），上方留出下落空间
const JUDGE_Y_RATIO := 0.74
## 反转（REVERSE）时判定线翻到 1/4 处，音符自下而上
const JUDGE_Y_RATIO_REV := 0.26
const BASE_SPEED := 560.0      # 像素/秒（note_speed=1.0）；横屏高度更小，速度下调
var note_layer: Node2D
var fx_layer: Node2D
var judge_line: JudgeLineVisual
var bg_layer: ResonanceBackground
var hud: Control

var chart: Chart
var clock: AudioClock
var judge: Judge
var stage: StageDirector

var _notes: Array[Chart.Note] = []
var _visuals: Array[NoteVisual] = []
var _pool: Array[NoteVisual] = []
var _fx_pool: Array[HitEffect] = []

var _lane_rects: Array[Rect2] = []
var _screen_size := Vector2(1280, 720)

## 背景
var _bg_phase := 0.0
var _bg_speed := 0.0

## 判定线呼吸
var _beat_phase := 0.0
var _lane_pulse: Array[float] = [0.0, 0.0, 0.0, 0.0]

## 分数飘字
var _popup_queue: Array = []

## 输入
var _touch_lane := -1
var _touch_start_pos := Vector2.ZERO
var _touch_time := 0.0
var _touch_moved := false

## 统计
var _hit_count := {0: 0, 1: 0, 2: 0, 3: 0}
var _combo_display := 0
var _combo_pop := 0.0


func setup(c: Chart, clk: AudioClock) -> void:
	_build_nodes()
	chart = c
	clock = clk

	# 舞台导演：把谱面的判定线关键帧 / 演出事件接进运行时
	stage = StageDirector.new()
	stage.build(c.data.tracks, c.data.events)
	NoteVisual.stage = stage

	judge = Judge.new()
	add_child(judge)
	judge.setup(chart, clock)
	judge.note_judged.connect(_on_note_judged)
	judge.hold_broken.connect(_on_hold_broken)

	GameState.reset_session()
	GameState.chart_title = chart.data.title
	GameState.chart_artist = chart.data.artist
	GameState.song_length = clock.duration()

	_build_lane_rects()
	_spawn_notes()
	_load_character_style(chart.data.character)


func _build_lane_rects() -> void:
	_lane_rects.clear()
	var w := _screen_size.x
	var h := _screen_size.y
	var lane_w := w / float(Chart.LANES)
	for i in Chart.LANES:
		_lane_rects.append(Rect2(i * lane_w, 0, lane_w, h))


## 按谱面编排更新判定线形态与车道位置
func _update_stage(t: float) -> void:
	if stage == null or judge_line == null:
		return
	var ev := stage.evaluate(t)

	# 车道归一化 X（判定线与音符共用）
	var lane_x: Array = []
	for i in Chart.LANES:
		lane_x.append(stage.lane_x(i, t, NoteVisual.LANE_X[i]))
	NoteVisual.stage_lane_x = lane_x

	if not stage.has_tracks():
		return

	judge_line.set("stage_lane_x", lane_x)
	judge_line.set("stage_shape", int(ev["shape"]))
	judge_line.set("stage_wave_amp", float(ev["wave_amp"]))
	judge_line.set("stage_wave_freq", float(ev["wave_freq"]))
	judge_line.set("stage_phase", float(ev["phase"]))
	judge_line.set("stage_split", float(ev["split_amount"]))
	judge_line.set("stage_dy", float(ev["line_dy"]))
	judge_line.set("stage_scale", float(ev["line_scale"]))
	judge_line.set("line_alpha_scale", float(ev["line_alpha"]))
	judge_line.set("stage_pulse", float(ev["pulse"]))
	judge_line.set("stage_reverse", bool(ev["reverse"]))
	judge_line.set("stage_frozen", bool(ev["frozen"]))
	NoteVisual.stage_reverse = bool(ev["reverse"])

	# 反转时判定线移到上半屏，音符改为自下而上
	var line_y := _screen_size.y * (JUDGE_Y_RATIO_REV if bool(ev["reverse"]) else JUDGE_Y_RATIO) \
		+ float(ev["line_dy"])
	for v in _visuals:
		if is_instance_valid(v):
			v.hit_y = line_y


func _spawn_notes() -> void:
	var lane_w := _screen_size.x / float(Chart.LANES)
	var base_y := _screen_size.y * JUDGE_Y_RATIO
	for n in chart.data.notes:
		var v := NoteVisual.new()
		note_layer.add_child(v)
		v.configure(n, n.time, BASE_SPEED * float(GameState.settings["note_speed"]),
			base_y, lane_w)
		_visuals.append(v)


func _load_character_style(char_id: String) -> void:
	# 浅色纸面主题下，判定线用"淡彩"而非"深色"，否则会压成实心色块
	var line_color := Palette.TEAL
	match char_id:
		"zero":
			line_color = Palette.VIOLET
		"suwei":
			line_color = Color(0.353, 0.510, 0.749)
		"verity":
			line_color = Color(0.612, 0.400, 0.702)
		"echo":
			line_color = Palette.GREEN
	judge_line.set("line_color", line_color)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_nodes()
	_screen_size = get_viewport_rect().size
	resized.connect(_on_resize)
	_build_lane_rects()
	if chart:
		_respawn_at_current()


## 本场景由代码动态创建（不在 .tscn 里），因此节点在这里搭
func _build_nodes() -> void:
	if note_layer != null:
		return
	bg_layer = ResonanceBackground.new()
	bg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg_layer)

	note_layer = Node2D.new()
	add_child(note_layer)

	judge_line = JudgeLineVisual.new()
	add_child(judge_line)

	fx_layer = Node2D.new()
	add_child(fx_layer)


func _on_resize() -> void:
	_screen_size = get_viewport_rect().size
	_build_lane_rects()


func _respawn_at_current() -> void:
	for v in _visuals:
		v.queue_free()
	_visuals.clear()
	_spawn_notes()


func _process(delta: float) -> void:
	if clock == null:
		return
	var t := clock.judgement_time()
	NoteVisual.time_source = t

	# 背景
	_bg_phase += delta * (0.35 + absf(t) * 0.02)
	_bg_speed = t
	if bg_layer.has_method("update_bg"):
		bg_layer.update_bg(_bg_phase, _bg_speed, GameState.current_resonance)

	# 判定线呼吸：跟随 BPM
	var bpm := chart.data.bpm if chart else 120.0
	_beat_phase = fmod(t * bpm / 60.0, 1.0)
	var beat_pulse := pow(1.0 - _beat_phase, 3.0)
	judge_line.set("beat_pulse", beat_pulse)
	judge_line.set("resonance", GameState.current_resonance)
	judge_line.set("paradox", GameState.paradox_mode)

	# 舞台编排：按谱面关键帧求值，驱动判定线形态与车道位置
	_update_stage(t)

	# 判定
	judge.update(t)

	# 音符视觉
	for i in range(_visuals.size() - 1, -1, -1):
		var v: NoteVisual = _visuals[i]
		if not is_instance_valid(v):
			_visuals.remove_at(i)
			continue
		if v.note and v.note.is_judged() and not v._judged:
			v.set_judged()

	# 判定线车道闪光衰减
	for i in _lane_pulse.size():
		_lane_pulse[i] = maxf(0.0, _lane_pulse[i] - delta * 3.2)
	judge_line.set("lane_pulse", _lane_pulse)

	# 连击数字弹跳
	_combo_pop = maxf(0.0, _combo_pop - delta * 3.5)
	judge_line.set("combo_pop", _combo_pop)

	# 飘字
	_update_popups(delta)

	# 结束判定
	if clock.is_finished() and t > clock.duration() - 0.1:
		_finish()


# ---------------------------------------------------------------- 输入

func _unhandled_input(event: InputEvent) -> void:
	if clock == null or not clock.is_running():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_lane = _lane_at(event.position)
			_touch_start_pos = event.position
			_touch_time = clock.judgement_time()
			_touch_moved = false
			if _touch_lane >= 0:
				judge.press(_touch_lane, _touch_time)
				_lane_pulse[_touch_lane] = 1.0
				_combo_pop = 1.0
		else:
			if _touch_lane >= 0:
				judge.release(_touch_lane, clock.judgement_time())
			_touch_lane = -1

	elif event is InputEventScreenDrag:
		if _touch_lane >= 0 and not _touch_moved:
			var d: Vector2 = event.position - _touch_start_pos
			if d.length() > 44.0:
				_touch_moved = true
				var now := clock.judgement_time()
				judge.swipe(_touch_lane, now, d.normalized())
				_lane_pulse[_touch_lane] = 1.0
				# 滑动后重置起点，允许连续滑动判定
				_touch_start_pos = event.position

	elif event is InputEventKey and event.pressed and not event.echo:
		# 桌面调试：D F J K 对应 4 轨
		var lane := -1
		match event.keycode:
			KEY_D: lane = 0
			KEY_F: lane = 1
			KEY_J: lane = 2
			KEY_K: lane = 3
		if lane >= 0:
			judge.press(lane, clock.judgement_time())
			_lane_pulse[lane] = 1.0
			_combo_pop = 1.0

	elif event is InputEventKey and not event.pressed:
		var lane := -1
		match event.keycode:
			KEY_D: lane = 0
			KEY_F: lane = 1
			KEY_J: lane = 2
			KEY_K: lane = 3
		if lane >= 0:
			judge.release(lane, clock.judgement_time())


func _lane_at(pos: Vector2) -> int:
	# 命中区必须跟随编排后的车道位置：音符画在哪儿，玩家就点哪儿。
	# 若仍按固定均分区域判定，判定线/车道一旦移动，玩家点显示位置就判不中。
	# 音游以容错优先：整个屏幕归属到"最近的车道"。
	var n := NoteVisual.stage_lane_x.size()
	if n > 0:
		var x := pos.x / _screen_size.x
		var best := 0
		var best_d := 1e9
		for i in n:
			var d := absf(x - float(NoteVisual.stage_lane_x[i]))
			if d < best_d:
				best_d = d
				best = i
		return best
	# 回退：固定均分区域
	for i in _lane_rects.size():
		if _lane_rects[i].has_point(pos):
			return i
	return -1


# ---------------------------------------------------------------- 判定回调

func _on_note_judged(note: Chart.Note, j: int) -> void:
	_hit_count[j] = _hit_count.get(j, 0) + 1
	GameState.report_judgement(j, note.type)

	# 特效：位置跟随编排后的车道与判定线（否则判定线移动后特效会飘在屏幕外）
	var lx: float = float(NoteVisual.LANE_X[note.lane])
	if NoteVisual.stage_lane_x.size() > note.lane:
		lx = float(NoteVisual.stage_lane_x[note.lane])
	var x: float = lx * _screen_size.x
	var y := _screen_size.y * (JUDGE_Y_RATIO_REV if NoteVisual.stage_reverse else JUDGE_Y_RATIO)
	_spawn_effect(x, y, j)

	# 判定文字
	_popup(JUDGE_TEXT.get(j, ""), Vector2(x, y - 90), GameState.JUDGE_COLOR[j], j == 0)

	# 屏幕震动
	if j == 0:
		_shake(3.0)
	elif j == 3:
		_shake(7.0)

	if hud.has_method("update_hud"):
		hud.update_hud(GameState.current_score, GameState.current_combo, j, _hit_count)

	# 悖论模式触发
	if GameState.paradox_mode and not _paradox_announced:
		_paradox_announced = true
		if hud.has_method("show_paradox"):
			hud.show_paradox()


var _paradox_announced := false

const JUDGE_TEXT := {
	0: "PERFECT",
	1: "GREAT",
	2: "GOOD",
	3: "MISS",
}


func _on_hold_broken(note: Chart.Note) -> void:
	GameState.current_combo = 0
	GameState.resonance_changed.emit(GameState.current_resonance)


func _spawn_effect(x: float, y: float, j: int) -> void:
	var fx: HitEffect
	if _fx_pool.is_empty():
		fx = HitEffect.new()
		fx_layer.add_child(fx)
	else:
		fx = _fx_pool.pop_back()
	fx.position = Vector2(x, y)
	fx.setup(j, _screen_size.x * 0.075)
	fx.visible = true
	fx.set_process(true)


func _shake(amount: float) -> void:
	var tw := create_tween()
	var base := position
	tw.tween_property(self, "position", base + Vector2(randf_range(-amount, amount), randf_range(-amount, amount)), 0.04)
	tw.tween_property(self, "position", base, 0.08)


# ---------------------------------------------------------------- 飘字

func _popup(text: String, pos: Vector2, color: Color, big := false) -> void:
	_popup_queue.append({"text": text, "pos": pos, "color": color, "t": 0.0, "big": big})


func _update_popups(delta: float) -> void:
	var i := _popup_queue.size() - 1
	while i >= 0:
		var p: Dictionary = _popup_queue[i]
		p["t"] = p["t"] + delta
		if p["t"] > 0.75:
			_popup_queue.remove_at(i)
		i -= 1


func _draw() -> void:
	# 飘字绘制
	var theme := ThemeDB.get_project_theme()
	var font: Font = theme.default_font if theme != null and theme.default_font != null else ThemeDB.fallback_font
	for p in _popup_queue:
		var t: float = p["t"]
		var alpha := clampf(1.0 - t / 0.75, 0.0, 1.0)
		var rise := -40.0 * (1.0 - pow(1.0 - t / 0.75, 2.0))
		var col: Color = p["color"]
		col.a = alpha
		var txt: String = str(p["text"])
		var fsize := 64 if p.get("big", false) else 48
		var origin: Vector2 = p["pos"] + Vector2(-60, rise)
		draw_string_outline(font, origin, txt, HORIZONTAL_ALIGNMENT_CENTER, 120, fsize, 6,
			Color(Palette.PAPER_DEEP.r, Palette.PAPER_DEEP.g, Palette.PAPER_DEEP.b, alpha * 0.9))
		draw_string(font, origin, txt, HORIZONTAL_ALIGNMENT_CENTER, 120, fsize, col)


func _finish() -> void:
	if clock:
		clock.stop()
	var acc := judge.accuracy() if judge else 1.0
	var rank := GameState.compute_rank(GameState.current_score, acc, GameState.max_combo)
	# 一章多曲：单曲成绩 + 章节汇总双写，解锁下一首
	GameState.record_song_result(chart.data.id, chart.data.story_chapter,
		GameState.current_score, rank)
	if hud.has_method("show_result"):
		hud.show_result(GameState.current_score, rank, acc, GameState.max_combo,
			chart.data.story_chapter)
