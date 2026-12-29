class_name NoteVisual
extends Node2D
## 音符视觉：下落 + 命中特效
##
## 性能考虑（Android）：
##  - 用 _draw() 画矢量图形而非 Sprite，节省纹理切换。
##  - 池化复用，避免频繁 instantiate。
##  - 命中特效独立节点，播完自毁。
##
## 视觉：手绘墨圈（抖动折线 + 双线勾勒），不是标准正圆。

const LANE_X := [0.16, 0.383, 0.617, 0.84]   # 归一化轨道 X

var note: Chart.Note = null
var judge_time := 0.0        # 判定时刻（歌曲时间）
var speed := 1.0             # 下落速度倍率
var scroll_time := 0.0       # 距离判定线的秒数
var hit_y := 0.0             # 判定线屏幕 Y
var lane_width := 120.0
var note_r := 40.0           # 音符基准半径（横屏下不能直接按车道宽算，会过大）
var visible_time := 1.6       # 提前多久出现
var color := Palette.TEAL
var hold_color := Color(Palette.VIOLET.r, Palette.VIOLET.g, Palette.VIOLET.b, 0.45)
var track_offset := 0.0       # 悖论模式副轨偏移

var _judged := false
var _hold_progress := 0.0
var _alpha := 1.0
var _stage_alpha := 1.0      # 谱面 FADE 事件导致的可见度（与命中淡出相乘）
var _from_below := false     # 本音符从判定线下方浮上（Phigros 式 notesBelow）
var _scale_pop := 1.0
var _pulse := 0.0## 手绘几何缓存（每个音符一套，随音符固定，不逐帧重抖）
var _rng := RandomNumberGenerator.new()
var _shape: PackedVector2Array = PackedVector2Array()
var _shape_ready := false


func configure(n: Chart.Note, jt: float, spd: float, hit_y_pos: float, lw: float) -> void:
	note = n
	judge_time = jt
	speed = spd
	hit_y = hit_y_pos
	lane_width = lw
	# 横屏视口只有 720 高：车道宽（320）直接当尺寸基准会让音符过大、糊成一团。
	# 取「车道宽」与「屏高」的较小基准，限制在 34..58 像素。
	note_r = clampf(minf(lw * 0.26, hit_y_pos * 0.075), 34.0, 58.0)
	_judged = false
	_hold_progress = 0.0
	_alpha = 1.0
	_scale_pop = 1.0
	_pulse = 0.0
	# 来向：谱面单独指定优先，否则跟随 REVERSE 事件（stage_reverse 在 _draw 时读取）
	_from_below = not n.above
	# 类型配色（v0.3 对齐 Phigros：Tap 蓝 / Hold 青 / Drag 黄 / Flick 粉）
	color = Palette.note_color(n.type)
	if n.type == Chart.NoteType.HOLD:
		hold_color = Color(color.r, color.g, color.b, 0.42)
	_build_shape()
	z_index = 1
	queue_redraw()


func _build_shape() -> void:
	_rng.seed = hash(note.get_instance_id()) & 0x7fffffff
	match note.type:
		Chart.NoteType.SLIDE:
			_shape = InkDraw.diamond_pts(_rng, 1.0, 0.78, 0.035)
		Chart.NoteType.FLICK:
			# Flick 用更尖锐的六角形，暗示「甩出去」的棱角感
			_shape = InkDraw.diamond_pts(_rng, 1.0, 0.92, 0.045)
		_:
			_shape = InkDraw.circle_pts(_rng, 1.0, 0.030, 24)
	_shape_ready = true


func set_judged() -> void:
	_judged = true
	queue_redraw()


func _process(delta: float) -> void:
	if note == null:
		return
	_pulse += delta
	if _judged:
		_alpha -= delta * 5.0
		if _alpha <= 0.0:
			queue_free()
			return
	# HOLD 进度：从命中时刻到尾部时间之间线性推进（原实现 clampf(1.0,0,1) 恒为 1）
	if note.type == Chart.NoteType.HOLD and _judged and not note.hold_broken:
		if note.hold_time > 0.0:
			var t := _current_song_time()
			_hold_progress = clampf((t - note.time) / note.hold_time, 0.0, 1.0)
		else:
			_hold_progress = 1.0
	queue_redraw()


func _draw() -> void:
	if note == null:
		return
	if not _shape_ready:
		_build_shape()
	# 车道位置优先取舞台编排结果（非公式化判定线会让车道随谱面移动）
	var nx: float = _lane_norm_x(note.lane)
	var x: float = nx * lane_width * float(Chart.LANES) + track_offset
	var dt := judge_time - _current_song_time()
	# 音符距判定线的距离（像素）
	var dist := dt * speed
	# 来向决定符号：默认从上方落下；本音符标记 from_below 或 REVERSE 事件时从下方浮上
	var below := _from_below != stage_reverse
	var y := hit_y + dist if below else hit_y - dist

	# 超出屏幕上下则不画（横屏：上界 -120，下界 840）
	if y < -120.0 or y > 900.0:
		return

	# FADE 事件：该音符逼近判定点时逐渐虚化（需在完全消失前击中）
	if stage != null:
		_stage_alpha = clampf(stage.note_visibility(note.time, note.lane, _current_song_time()), 0.0, 1.0)

	match note.type:
		Chart.NoteType.HOLD:
			_draw_hold(x, y)
		Chart.NoteType.SLIDE:
			_draw_slide(x, y)
		_:
			_draw_tap(x, y)


func _lane_norm_x(lane: int) -> float:
	if stage != null and stage_lane_x.size() > lane:
		return float(stage_lane_x[lane])
	return float(LANE_X[lane])


func _current_song_time() -> float:
	# 由 GameLayer 每帧写入
	return NoteVisual.time_source


static var time_source := 0.0

## 舞台编排（由 GameScene 每帧写入，供所有音符实例共享）
static var stage: StageDirector = null
static var stage_lane_x: Array = []
## REVERSE 事件：音符从判定线下方朝上飞
static var stage_reverse := false


## 把缓存的单位形状缩放到目标尺寸
func _scaled(r: float, center: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in _shape:
		pts.append(center + p * r)
	return pts


func _draw_tap(x: float, y: float) -> void:
	var pulse := 1.0 + sin(_pulse * 6.0) * 0.04
	var r := note_r * pulse
	var a := _alpha * _stage_alpha
	var c := Vector2(x, y)

	# 外圈淡光晕（发光而非实体，避免横屏下糊成一片）
	var halo := _scaled(r * 1.42, c)
	InkDraw.stroke(self, halo, Color(color.r, color.g, color.b, 0.26 * a), 7.0, true)

	# 主体：实心彩块 + 墨色勾边（Phigros 式实心，不是空心墨圈）
	var body := _scaled(r, c)
	InkDraw.fill(self, body, Color(color.r, color.g, color.b, 0.92 * a))
	InkDraw.stroke(self, body, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.85 * a), 2.4)

	# 内芯高光（偏白，制造"中心更亮"的发光感）
	var core := _scaled(r * 0.46, c)
	InkDraw.fill(self, core, Color(1, 1, 1, 0.32 * a))

	if note.type == Chart.NoteType.FLICK:
		_draw_flick_crack(c, r, a)


## Flick 的加料：粉色实心块上裂开数道裂纹（用户要求「flick 可以加点料」）
func _draw_flick_crack(c: Vector2, r: float, a: float) -> void:
	var crack_col := Color(Palette.PAPER_DEEP.r, Palette.PAPER_DEEP.g, Palette.PAPER_DEEP.b, 0.85 * a)
	var hot := Color(1, 1, 1, 0.9 * a)
	# 主裂：由中心向一侧放射（固定随机，形状不逐帧乱抖）
	var branches := 3
	for i in range(branches):
		var ang := _rng.randf_range(-PI * 0.9, PI * 0.9) + PI * 0.5 * i
		var l0 := c + Vector2(cos(ang), sin(ang)) * r * 0.10
		var l1 := c + Vector2(cos(ang), sin(ang)) * r * 0.98
		var pts := InkDraw.line_pts(_rng, l0, l1, 0.6, 4)
		InkDraw.stroke(self, pts, crack_col, 2.6)
		# 裂纹内侧提亮，做出"裂开发光"的效果
		InkDraw.stroke(self, pts, Color(color.r, color.g, color.b, 0.5 * a), 1.2)
	# 中心亮点
	InkDraw.fill(self, InkDraw.circle_pts(_rng, r * 0.16, 0.06, 10), hot)


func _draw_hold(x: float, y: float) -> void:
	var a := _alpha * _stage_alpha
	# 身体：从音符位置延伸到判定线（Phigros 式长条，两侧带描边）
	var body_h := absf(y - hit_y)
	if body_h > 0.0:
		var top := minf(y, hit_y)
		var w := maxf(7.0, note_r * 0.32)
		# 竖向带：左右两条边 + 上下封口（顺时针成环，避免自交）
		var edge_l := InkDraw.line_pts(_rng, Vector2(x - w, top), Vector2(x - w, top + body_h), 1.2, 7)
		var edge_r := InkDraw.line_pts(_rng, Vector2(x + w, top), Vector2(x + w, top + body_h), 1.2, 7)
		var quad := PackedVector2Array(edge_l)
		for i in range(edge_r.size() - 1, -1, -1):
			quad.append(edge_r[i])
		# 长条用同色半透明，命中时进度条更亮
		InkDraw.fill(self, quad, Color(hold_color.r, hold_color.g, hold_color.b, hold_color.a * a))
		InkDraw.stroke(self, edge_l, Color(color.r, color.g, color.b, 0.62 * a), 2.0)
		InkDraw.stroke(self, edge_r, Color(color.r, color.g, color.b, 0.62 * a), 2.0)
		# HOLD 进行中：从判定线往上的进度填充
		if _judged and not note.hold_broken and note.hold_time > 0.0:
			var done := clampf(_hold_progress, 0.0, 1.0)
			var seg_h := body_h * minf(done * 1.15, 1.0)
			var px := _rng.randf_range(-w * 0.3, w * 0.3)
			draw_rect(Rect2(x - w * 0.55 + px * 0.2, hit_y - seg_h, w * 1.1, seg_h),
				Color(1, 1, 1, 0.22 * a))
	# 头部（与 Tap 同款实心彩块）
	var r := note_r * 0.94
	var c := Vector2(x, y)
	var halo := _scaled(r * 1.4, c)
	InkDraw.stroke(self, halo, Color(color.r, color.g, color.b, 0.26 * a), 7.0)
	var body := _scaled(r, c)
	InkDraw.fill(self, body, Color(color.r, color.g, color.b, 0.92 * a))
	InkDraw.stroke(self, body, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.85 * a), 2.4)
	var core := _scaled(r * 0.44, c)
	InkDraw.fill(self, core, Color(1, 1, 1, 0.30 * a))


func _draw_slide(x: float, y: float) -> void:
	var a := _alpha * _stage_alpha
	var r := note_r * 0.88
	var c := Vector2(x, y)
	# Drag（菱形）实心彩块 + 描边：与 Tap 区分形状，颜色为黄
	var body := _scaled(r, c)
	InkDraw.stroke(self, body, Color(color.r, color.g, color.b, 0.28 * a), 6.0, true)
	InkDraw.fill(self, body, Color(color.r, color.g, color.b, 0.92 * a))
	InkDraw.stroke(self, body, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.85 * a), 2.4)
	# 内芯
	var core := _scaled(r * 0.50, c)
	InkDraw.fill(self, core, Color(1, 1, 1, 0.30 * a))
