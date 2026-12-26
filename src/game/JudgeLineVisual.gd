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

var _w := 720.0
var _h := 1280.0
var _t := 0.0
var _paradox_blend := 0.0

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

	var y := _h * 0.78
	var breathe := 1.0 + beat_pulse * 0.045 + resonance * 0.03
	var lw := 5.0 * breathe

	# --- 判定线下方的"接收槽"：手绘虚线框 ---
	_draw_slot(y, breathe)

	# --- 判定线本体：手绘墨线 ---
	_draw_main_line(y, lw)

	# --- 车道闪光（命中时对应车道泛起纸白） ---
	for i in lane_pulse.size():
		var p: float = lane_pulse[i]
		if p <= 0.01:
			continue
		var lx: float = LANE_X[i] * _w
		var half := _w / float(Chart.LANES) * 0.40
		var slot := InkDraw.rect_pts(_rng, Rect2(lx - half, y - 26.0 * breathe, half * 2.0, 52.0 * breathe), 2.0, 3)
		InkDraw.fill(self, slot, Color(1, 1, 1, 0.22 * p))
		InkDraw.double_stroke(self, slot, Color(line_color.r, line_color.g, line_color.b, 0.55 * p), 3.0)

	# --- 车道分隔刻度（短竖线，不贯穿） ---
	for i in range(Chart.LANES + 1):
		var x := _w / float(Chart.LANES) * float(i)
		var tick: PackedVector2Array = _lane_ticks[i]
		var scaled := PackedVector2Array()
		for p in tick:
			scaled.append(Vector2(p.x + x, p.y * 40.0 * breathe + y))
		InkDraw.stroke(self, scaled, Color(line_color.r, line_color.g, line_color.b, 0.42), 2.2)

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


func _draw_main_line(y: float, lw: float) -> void:
	# 主墨线：抖动折线 + 轻微上下双影
	var pts := PackedVector2Array()
	for p in _base_edge:
		pts.append(Vector2(p.x * (_w / 720.0), p.y + y))
	InkDraw.double_stroke(self, pts, Color(line_color.r, line_color.g, line_color.b, 0.95), lw, Vector2(2.0, 2.0))
	# 墨色轮廓线压边，线更像"笔触"而不是"色条"
	InkDraw.stroke(self, pts, Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.55), 2.0)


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
