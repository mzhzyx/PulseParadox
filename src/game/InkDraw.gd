class_name InkDraw
extends RefCounted
## 运行时手绘绘制工具
##
## 静态美术（PNG）是像素级手绘，但游戏内矢量图形若直接用
## draw_rect / draw_circle，会呈现"程序矢量"的塑料感。
## 这里提供一组"带手抖的"几何生成器：
##  - 圆 / 椭圆 / 菱形 / 矩形 / 直线 都能生成带随机抖动的折线
##  - 抖动一次生成并缓存，逐帧复用（否则画面会像雪花屏）
##
## 用法：
##   var pts := InkDraw.circle_pts(rng, 40.0, 2.4, 26)
##   InkDraw.stroke(ci, pts, Palette.INK, 3.0)
##   InkDraw.fill(ci, pts, Palette.TEAL)


## 生成带抖动的圆（抖动沿半径方向，保持凸性，填充安全）
static func circle_pts(rng: RandomNumberGenerator, r: float, wobble: float,
		segs: int = 26) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs):
		var a := TAU * i / float(segs)
		var rr := r + rng.randf_range(-wobble, wobble)
		pts.append(Vector2(cos(a) * rr, sin(a) * rr))
	return pts


## 带抖动的椭圆
static func ellipse_pts(rng: RandomNumberGenerator, rx: float, ry: float, wobble: float,
		segs: int = 26) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs):
		var a := TAU * i / float(segs)
		var j := rng.randf_range(-wobble, wobble)
		pts.append(Vector2(cos(a) * (rx + j), sin(a) * (ry + j)))
	return pts


## 带抖动的直线（中间抖、端点不抖，符合真实运笔）
static func line_pts(rng: RandomNumberGenerator, a: Vector2, b: Vector2, wobble: float,
		segs: int = 8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		var w := sin(t * PI)
		p += Vector2(rng.randf_range(-wobble, wobble), rng.randf_range(-wobble, wobble)) * w
		pts.append(p)
	return pts


## 带抖动的矩形（4 边各自抖动）
static func rect_pts(rng: RandomNumberGenerator, r: Rect2, wobble: float,
		segs: int = 4) -> PackedVector2Array:
	var p0 := r.position
	var p1 := r.position + Vector2(r.size.x, 0)
	var p2 := r.position + r.size
	var p3 := r.position + Vector2(0, r.size.y)
	var pts := PackedVector2Array()
	pts.append_array(line_pts(rng, p0, p1, wobble, segs))
	pts.append_array(line_pts(rng, p1, p2, wobble, segs))
	pts.append_array(line_pts(rng, p2, p3, wobble, segs))
	pts.append_array(line_pts(rng, p3, p0, wobble, segs))
	pts.append(pts[0])
	return pts


## 带抖动的菱形
static func diamond_pts(rng: RandomNumberGenerator, r: float, squash: float,
		wobble: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var base := [Vector2(0, -r), Vector2(r * squash, 0), Vector2(0, r), Vector2(-r * squash, 0)]
	for p in base:
		pts.append(p + Vector2(rng.randf_range(-wobble, wobble), rng.randf_range(-wobble, wobble)))
	pts.append(pts[0])
	return pts


## 描边（折线）。closed=true 时自动闭合（补回首点）
static func stroke(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float,
		closed: bool = false) -> void:
	if pts.size() < 2:
		return
	if closed and pts[0] != pts[pts.size() - 1]:
		var closed_pts := PackedVector2Array(pts)
		closed_pts.append(pts[0])
		ci.draw_polyline(closed_pts, color, width, true)
	else:
		ci.draw_polyline(pts, color, width, true)


## 填充（多边形）
static func fill(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	ci.draw_colored_polygon(pts, color)


## 双线勾勒：同一形状画两遍，第二遍略微偏移并更淡
## 这是手绘最关键的质感来源 —— 真实笔触不会完全重合
static func double_stroke(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float,
		offset: Vector2 = Vector2(1.5, 1.2)) -> void:
	if pts.size() < 2:
		return
	stroke(ci, pts, color, width, false)
	var shifted := PackedVector2Array()
	for p in pts:
		shifted.append(p + offset)
	ci.draw_polyline(shifted, Color(color.r, color.g, color.b, color.a * 0.45), width * 0.7, true)


## 双线勾勒并填充（先填后描，中心点实、边缘松）
static func ink_shape(ci: CanvasItem, pts: PackedVector2Array, fill_color: Color,
		line_color: Color, width: float = 3.0) -> void:
	fill(ci, pts, fill_color)
	double_stroke(ci, pts, line_color, width)


## 水平"手绘带"：上下两条抖动的边组成的闭合多边形
## 用于判定线底衬、能量带
static func band_pts(rng: RandomNumberGenerator, x0: float, x1: float, y: float,
		height: float, wobble: float, segs: int = 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var x := lerpf(x0, x1, t)
		var w := sin(t * PI)
		top.append(Vector2(x, y - height * 0.5 + rng.randf_range(-wobble, wobble) * w))
		bot.append(Vector2(x, y + height * 0.5 + rng.randf_range(-wobble, wobble) * w))
	pts.append_array(top)
	for i in range(bot.size() - 1, -1, -1):
		pts.append(bot[i])
	return pts
