class_name JudgeLineVisual
extends Node2D
## 判定线：角色化的视觉核心
##
## 特性：
##  - 跟随节拍呼吸
##  - 车道命中闪光
##  - 共鸣值充能条
##  - 悖论模式：判定线分裂为双线 + 色散
##
## 视觉：手绘墨线（抖动折线 + 双线勾勒），不是实心色块。

const LANE_X := [0.16, 0.383, 0.617, 0.84]

@export var line_color := Palette.TEAL
@export var beat_pulse := 0.0
@export var resonance := 0.0
@export var paradox := false
@export var lane_pulse: Array = [0.0, 0.0, 0.0, 0.0]
@export var combo_pop := 0.0

## ---- 舞台编排（由 StageDirector 每帧写入）----
## 车道归一化 X（可随判定线编排移动）
@export var stage_lane_x: Array = LANE_X
## 判定线纵向偏移（GRAVITY 等事件）
@export var stage_dy := 0.0
## 判定线整体缩放（BURST / SCALE 事件）
@export var stage_scale := 1.0
## 判定线形态：0 STATIC / 1 SHIFT / 2 WAVE / 3 CONVERGE / 4 DIVERGE
##               5 SPIRAL / 6 ZIGZAG / 7 SPLIT / 8 MERGE / 9 MIRROR
@export var stage_shape := 0
@export var stage_wave_amp := 0.0
@export var stage_wave_freq := 1.0
@export var stage_phase := 0.0
## 判定线分裂程度（SPLIT：中线分成上下两条）
@export var stage_split := 0.0
## 判定线透明度缩放（FADE / VANISH 事件；1.0 为完全不透明）
@export var line_alpha_scale := 1.0
## 脉冲强度（PULSE / BURST 事件，0..1）
@export var stage_pulse := 0.0
## 反转（REVERSE 事件：判定线翻到上方，音符从下方来）
@export var stage_reverse := false
## 冻结（FREEZE 事件：判定线停止呼吸/波动，视觉上"僵住"）
@export var stage_frozen := false

## ---- 节拍驱动（v0.3 新增：判定线随节拍轻微平移与旋转）----
## 值域 0..1，由 GameScene 按 beat_phase 写入，命中拍点时冲高再衰减。
## 平移与旋转都用同一个脉冲的两种映射，但方向/相位略作错开，
## 避免"整体像被拧了一下"的僵硬感。
@export var beat_shift := 0.0    # 纵向平移脉冲
@export var beat_rot := 0.0      # 旋转脉冲

## 平移最大位移（像素）与最大旋转角（弧度）
const BEAT_SHIFT_MAX := 13.0
const BEAT_ROT_MAX := 0.024      # ≈1.4°

var _w := 1280.0
var _h := 720.0
var _t := 0.0
var _paradox_blend := 0.0

## 判定线基准高度比例（与 GameScene.JUDGE_Y_RATIO 保持一致）
const JUDGE_Y_RATIO := 0.74
const JUDGE_Y_RATIO_REV := 0.26

## 手绘几何缓存（种子固定，逐帧复用，避免雪花屏）
var _rng := RandomNumberGenerator.new()
var _base_edge: PackedVector2Array = PackedVector2Array()
var _lane_ticks: Array = []          # 每个车道刻度的折线
var _built := false


func _ready() -> void:
	_rng.seed = 90210
	_build_geometry()


func _build_geometry() -> void:
	_rng.seed = 90210
	_base_edge = InkDraw.line_pts(_rng, Vector2(0, 0), Vector2(720, 0), 3.0, 22)
	_lane_ticks.clear()
	for i in range(Chart.LANES + 1):
		_lane_ticks.append(InkDraw.line_pts(_rng, Vector2(0, 0), Vector2(0, 1), 2.2, 5))
	_built = true


func _process(delta: float) -> void:
	_t += delta
	var target := 1.0 if paradox else 0.0
	_paradox_blend = move_toward(_paradox_blend, target, delta * 2.2)
	queue_redraw()


func _draw() -> void:
	if _w <= 0.0:
		var vp := get_viewport_rect().size
		_w = vp.x
		_h = vp.y
	if not _built:
		_build_geometry()

	var y := _h * JUDGE_Y_RATIO + stage_dy
	if stage_reverse:
		y = _h * JUDGE_Y_RATIO_REV + stage_dy
	var breathe := (1.0 + beat_pulse * 0.045 + resonance * 0.03) * stage_scale
	# FREEZE：停止呼吸与波动，判定线僵住
	if stage_frozen:
		breathe = stage_scale
	breathe *= 1.0 + stage_pulse * 0.22
	var lw := 5.0 * breathe
	# 事件控制的不透明度（FADE / VANISH）；淡出时整体一起虚化
	var alpha := clampf(line_alpha_scale, 0.0, 1.0)
	if alpha <= 0.01:
		return

	# --- 节拍驱动：整条判定线随鼓点轻微平移 + 绕自身中心旋转 ---
	# 用 draw_set_transform_matrix，框内所有绘制（槽/刻度/共鸣条/分裂线）一起动，
	# 旋转中心取判定线中点，两端便像跷跷板起伏，而非整条飘走。
	# 幅度刻意很小（13px / 1.4°）：判定容错窗口 ±0.135s ≈ ±75px，
	# 这点位移不会影响手感，纯属视觉。
	if beat_shift > 0.001 or beat_rot > 0.001:
		var pivot := Vector2(_w * 0.5, y)
		var ang := beat_rot * BEAT_ROT_MAX
		var dy := beat_shift * BEAT_SHIFT_MAX
		var pre := Transform2D(0.0, Vector2(-pivot.x, -pivot.y))
		var rot := Transform2D(ang, Vector2.ZERO)
		var post := Transform2D(0.0, pivot + Vector2(0.0, dy))
		draw_set_transform_matrix(post * rot * pre)

	# --- 判定线下方的"接收槽"：手绘虚线框 ---
	_draw_slot(y, breathe)

	# --- 判定线本体：手绘墨线（按编排形态逐段位移） ---
	_draw_main_line(y, lw, alpha)

	# --- 车道闪光（命中时对应车道泛起纸白） ---
	for i in lane_pulse.size():
		var p: float = lane_pulse[i]
		if p <= 0.01:
			continue
		var lx: float = _stage_lane_px(i)
		var half := _w / float(Chart.LANES) * 0.40
		var slot := InkDraw.rect_pts(_rng, Rect2(lx - half, y - 26.0 * breathe, half * 2.0, 52.0 * breathe), 2.0, 3)
		InkDraw.fill(self, slot, Color(1, 1, 1, 0.22 * p))
		InkDraw.double_stroke(self, slot, Color(line_color.r, line_color.g, line_color.b, 0.55 * p), 3.0)

	# --- 车道分隔刻度（跟随车道位置，形态变形时一起动） ---
	for i in range(Chart.LANES + 1):
		var x: float = _stage_edge_px(i)
		var tick: PackedVector2Array = _lane_ticks[i]
		var scaled := PackedVector2Array()
		for p in tick:
			scaled.append(Vector2(p.x + x, p.y * 40.0 * breathe + y))
		InkDraw.stroke(self, scaled, Color(line_color.r, line_color.g, line_color.b, 0.42 * alpha), 2.2)

	# --- 共鸣充能条（判定线上方细条） ---
	if resonance > 0.001:
		var cw := _w * 0.62
		var cx := (_w - cw) * 0.5
		var cy := y - 44.0 * breathe
		draw_rect(Rect2(cx, cy, cw, 5.0), Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.14))
		var grad_col := line_color.lerp(Palette.GOLD, resonance)
		draw_rect(Rect2(cx, cy, cw * resonance, 5.0), Color(grad_col.r, grad_col.g, grad_col.b, 0.95))
		if resonance >= 0.999:
			var flash := 0.5 + 0.5 * sin(_t * 18.0)
			draw_rect(Rect2(cx - 4, cy - 3, cw + 8, 11.0), Color(Palette.GOLD.r, Palette.GOLD.g, Palette.GOLD.b, 0.45 * flash))

	# --- 谱面编排的分裂（SPLIT）：中线分成上下两条 ---
	if stage_split > 0.01:
		var soff := 24.0 * stage_split
		var sc1 := line_color
		var sc2 := line_color.lerp(Palette.PINK, 0.6)
		_draw_split_line(y - soff, sc1, lw, stage_split)
		_draw_split_line(y + soff, sc2, lw, stage_split)

	# --- 悖论模式：上下分裂双线 + 色散 ---
	if _paradox_blend > 0.01:
		var off := 26.0 * _paradox_blend
		var c1 := Palette.TEAL
		var c2 := Palette.PINK
		_draw_split_line(y - off, c1, lw, _paradox_blend)
		_draw_split_line(y + off, c2, lw, _paradox_blend)
		# 中间的撕裂缝隙
		var gap := InkDraw.rect_pts(_rng, Rect2(0, y - off + lw, _w, off * 2.0 - lw * 2.0), 2.0, 8)
		InkDraw.fill(self, gap, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.28 * _paradox_blend))
		# 边缘扫描线
		for i in 8:
			var sx := fmod(_t * 220.0 + i * 90.0, _w)
			draw_rect(Rect2(sx, y - off - 12.0, 2.0, off * 2.0 + 24.0),
				Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.30 * _paradox_blend))


## 某车道的屏幕 X（跟随编排）
func _stage_lane_px(lane: int) -> float:
	if lane < 0 or lane >= stage_lane_x.size():
		return _w / float(Chart.LANES) * (float(lane) + 0.5)
	return float(stage_lane_x[lane]) * _w


## 车道边界刻度位置（0..LANES），由车道中心外推
func _stage_edge_px(edge: int) -> float:
	var lane_w := _w / float(Chart.LANES)
	var n := stage_lane_x.size()
	if n == 0:
		return lane_w * float(edge)
	if edge <= 0:
		return float(stage_lane_x[0]) * _w - lane_w * 0.5
	if edge >= n:
		return float(stage_lane_x[n - 1]) * _w + lane_w * 0.5
	return (float(stage_lane_x[edge - 1]) + float(stage_lane_x[edge])) * _w * 0.5


func _draw_main_line(y: float, lw: float, alpha: float = 1.0) -> void:
	# 主墨线：抖动折线 + 轻微上下双影
	# 判定线本体按编排形态变形（WAVE / SPIRAL / ZIGZAG 等），而非固定横线
	var pts := PackedVector2Array()
	for p in _base_edge:
		var yy := y
		var nx := p.x * (_w / 720.0)
		if stage_frozen:
			# 冻结时不波动，保持当前形态的静态基线
			pts.append(Vector2(nx, yy + p.y))
			continue
		match stage_shape:
			2:  # WAVE —— 正弦波动
				yy += sin(nx / _w * float(stage_wave_freq) * TAU + stage_phase
					+ _t * float(stage_wave_freq) * 1.6) * float(stage_wave_amp) * 46.0
			5:  # SPIRAL —— 螺旋（两端随时间起伏）
				yy += sin(_t * 1.6 + nx / _w * TAU * 1.5) * float(stage_wave_amp) * 38.0
			6:  # ZIGZAG —— 折线（三角波）
				var seg := _w / 6.0
				var ph := fmod(nx, seg) / seg
				yy += (absf(ph * 2.0 - 1.0) - 0.5) * 38.0 * (1.0 if float(stage_wave_amp) > 0.0 else 0.6)
			_:
				pass
		pts.append(Vector2(nx, yy + p.y))
	InkDraw.double_stroke(self, pts, Color(line_color.r, line_color.g, line_color.b, 0.95 * alpha), lw, Vector2(2.0, 2.0))
	# 墨色轮廓线压边，线更像"笔触"而不是"色条"
	InkDraw.stroke(self, pts, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.55 * alpha), 2.0)


func _draw_slot(y: float, breathe: float) -> void:
	# 接收槽：上下两条手绘虚线，暗示判定区但不抢视觉
	var half_h := 30.0 * breathe
	var x := 0.0
	while x < _w:
		var seg := minf(x + 46.0, _w)
		var top := InkDraw.line_pts(_rng, Vector2(x, y - half_h), Vector2(seg, y - half_h), 1.6, 4)
		var bot := InkDraw.line_pts(_rng, Vector2(x, y + half_h), Vector2(seg, y + half_h), 1.6, 4)
		InkDraw.stroke(self, top, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.26), 2.0)
		InkDraw.stroke(self, bot, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.26), 2.0)
		x += 78.0


func _draw_split_line(y: float, col: Color, lw: float, blend: float) -> void:
	var pts := PackedVector2Array()
	for p in _base_edge:
		pts.append(Vector2(p.x * (_w / 720.0), p.y + y))
	InkDraw.double_stroke(self, pts, Color(col.r, col.g, col.b, 0.85 * blend), lw, Vector2(2.0, -1.5))
