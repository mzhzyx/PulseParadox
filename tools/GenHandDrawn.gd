@tool
extends SceneTree
## 手绘漫画风 PNG 渲染器（像素级，Godot Image API）
## 用法: godot --headless --script res://tools/GenHandDrawn.gd
##
## 不用 SVG —— Godot 的 SVG 导入器不支持滤镜/渐变，效果不可控。
## 这里直接逐像素绘制：
##  - 抗锯齿粗线（距离场 + 软阈值）
##  - 纸张底色 + 网点纹理
##  - 扫描线填充多边形
##  - 极简脸部（几笔线条，不画瞳孔白底）
##
## 文字不烧进图片，由运行时 Label + SystemFont 渲染（支持中文且清晰）。

const OUT := "res://assets/art/hd/"
const PORTRAIT_OUT := "res://assets/art/portrait/"

const PAPER := Color(0.968, 0.953, 0.918)
const INK := Color(0.110, 0.102, 0.094)
const INK_SOFT := Color(0.271, 0.251, 0.220)
const SKIN := Color(0.984, 0.969, 0.941)


class Ink:
	var w: int
	var h: int
	var px: PackedFloat32Array

	func _init(width: int, height: int) -> void:
		w = width
		h = height
		px = PackedFloat32Array()
		px.resize(width * height * 4)

	## source-over 合成（含 alpha 通道）
	func blend(x: int, y: int, c: Color, a: float) -> void:
		if x < 0 or y < 0 or x >= w or y >= h or a <= 0.0:
			return
		a = minf(a, 1.0)
		var i := (y * w + x) * 4
		var da := px[i + 3]
		var inv := 1.0 - a
		var out_a := a + da * inv
		if out_a <= 0.0:
			px[i] = 0.0
			px[i + 1] = 0.0
			px[i + 2] = 0.0
			px[i + 3] = 0.0
			return
		var wsrc := a / out_a
		var wdst := da * inv / out_a
		px[i] = c.r * wsrc + px[i] * wdst
		px[i + 1] = c.g * wsrc + px[i + 1] * wdst
		px[i + 2] = c.b * wsrc + px[i + 2] * wdst
		px[i + 3] = out_a

	func to_image() -> Image:
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				var i := (y * w + x) * 4
				img.set_pixel(x, y, Color(
					clampf(px[i], 0, 1), clampf(px[i + 1], 0, 1),
					clampf(px[i + 2], 0, 1), clampf(px[i + 3], 0, 1)))
		return img


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DirAccess.make_dir_recursive_absolute(PORTRAIT_OUT)
	DirAccess.make_dir_recursive_absolute("res://assets/ui/")
	_chars()
	_scenes()
	_logo()
	_icon()
	_icons()
	print("手绘资源生成完成")
	quit(0)


## UI 图标：齿轮 / 电源 / 锁，全部用墨线手绘，保持同一套视觉语言
func _icons() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui/icons")
	_icon_gear()
	_icon_exit()
	_icon_lock()


func _icon_gear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var S := 96
	var ink := Ink.new(S, S)
	paper_base(ink, rng)
	var c := Vector2(48, 48)
	# 齿
	for i in range(8):
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(c.x, c.y)
		stroke_line(ink, p + d * 26.0, p + d * 40.0, 8.0, INK, 1.0)
	# 主体环
	stroke_circle(ink, c, 26.0, 7.0, INK)
	stroke_circle(ink, c, 10.0, 6.0, INK)
	for i in range(6):
		var a2 := TAU * i / 6.0 + 0.3
		stroke_line(ink, c + Vector2(cos(a2), sin(a2)) * 12.0,
			c + Vector2(cos(a2), sin(a2)) * 24.0, 4.0, INK, 0.7)
	_save(ink, "res://assets/ui/icons/gear.png")


func _icon_exit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4243
	var S := 96
	var ink := Ink.new(S, S)
	paper_base(ink, rng)
	var c := Vector2(48, 52)
	# 电源环（留缺口）
	var segs := 40
	for i in range(segs):
		if i >= 9 and i <= 15:
			continue
		var a1 := TAU * i / float(segs) - PI * 0.5
		var a2 := TAU * (i + 1) / float(segs) - PI * 0.5
		stroke_line(ink, c + Vector2(cos(a1), sin(a1)) * 28.0,
			c + Vector2(cos(a2), sin(a2)) * 28.0, 7.0, INK, 1.0)
	# 竖杆
	stroke_line(ink, Vector2(48, 14), Vector2(48, 50), 8.0, INK, 1.0)
	_save(ink, "res://assets/ui/icons/exit.png")


func _icon_lock() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4244
	var S := 96
	var ink := Ink.new(S, S)
	paper_base(ink, rng)
	# 锁梁
	for i in range(28):
		var a := PI * i / 27.0
		var p1 := Vector2(48 - 18 + cos(a) * 18, 46 - sin(a) * 22)
		var p2 := Vector2(48 - 18 + cos(a + PI / 27.0) * 18, 46 - sin(a + PI / 27.0) * 22)
		stroke_line(ink, p1, p2, 6.0, INK, 1.0)
	# 锁体
	var body := [Vector2(22, 46), Vector2(74, 46), Vector2(74, 84), Vector2(22, 84)]
	hand_poly(ink, body, 6.0, INK, rng, 1.4, 1.0)
	fill_poly(ink, ellipse_pts(Vector2(48, 64), 6.0, 8.0, 14), INK)
	_save(ink, "res://assets/ui/icons/lock.png")


## 应用图标：纸底 + 墨线圈 + 青蓝共振核心 + 放射线
func _icon() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 991227
	var S := 512
	var ink := Ink.new(S, S)
	paper_base(ink, rng)

	var c := Vector2(256, 256)
	var teal := Color(0.145, 0.596, 0.729)
	var pink := Color(0.847, 0.290, 0.510)

	# 放射线
	for i in range(28):
		var ang := TAU * i / 28.0 + 0.11
		var a := c + Vector2(cos(ang), sin(ang)) * 120.0
		var b := c + Vector2(cos(ang), sin(ang)) * 470.0
		stroke_line(ink, a, b, 2.0, INK, 0.10)

	# 波形环
	for ring in range(3):
		var pts := PackedVector2Array()
		for i in range(120):
			var ang := TAU * i / 120.0
			var w := sin(ang * 6.0 + ring * 1.3) * 13.0 + sin(ang * 11.0 - ring) * 7.0
			var r := 150.0 + ring * 34.0 + w
			pts.append(c + Vector2(cos(ang) * r, sin(ang) * r))
		var col: Color = [teal, pink, teal][ring]
		for i in range(pts.size()):
			stroke_line(ink, pts[i], pts[(i + 1) % pts.size()], 4.0 - ring * 0.7, col, 0.9 - ring * 0.16)

	# 核心
	fill_poly(ink, ellipse_pts(c, 62.0, 62.0, 40), SKIN)
	stroke_circle(ink, c, 62.0, 6.0, INK)
	fill_poly(ink, ellipse_pts(c, 30.0, 30.0, 28), teal)
	stroke_circle(ink, c, 30.0, 4.0, INK)
	fill_poly(ink, ellipse_pts(c, 12.0, 12.0, 18), SKIN)

	# 外框
	var border := [Vector2(14, 14), Vector2(S - 14, 14), Vector2(S - 14, S - 14), Vector2(14, S - 14)]
	hand_poly(ink, border, 5.0, INK, rng, 3.0, 1.0)

	_save(ink, "res://assets/ui/icon.png")


# ---------------------------------------------------------------- 原语

static func stroke_line(ink: Ink, a: Vector2, b: Vector2, width: float, color: Color, alpha := 1.0) -> void:
	var minx := int(floor(minf(a.x, b.x) - width - 2))
	var maxx := int(ceil(maxf(a.x, b.x) + width + 2))
	var miny := int(floor(minf(a.y, b.y) - width - 2))
	var maxy := int(ceil(maxf(a.y, b.y) + width + 2))
	var ab := b - a
	var len2 := ab.length_squared()
	for y in range(maxi(0, miny), mini(ink.h, maxy + 1)):
		for x in range(maxi(0, minx), mini(ink.w, maxx + 1)):
			var p := Vector2(x + 0.5, y + 0.5)
			var t := 0.0
			if len2 > 0.0:
				t = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			var cov := clampf(width * 0.5 + 0.5 - d, 0.0, 1.0)
			if cov > 0.0:
				ink.blend(x, y, color, cov * alpha)


static func fill_poly(ink: Ink, pts: Array, color: Color, alpha := 1.0) -> void:
	if pts.size() < 3:
		return
	var miny := int(floor(_min_of(pts, "y")))
	var maxy := int(ceil(_max_of(pts, "y")))
	for y in range(maxi(0, miny), mini(ink.h, maxy + 1)):
		var sy := y + 0.5
		var xs: Array = []
		for i in range(pts.size()):
			var p1: Vector2 = pts[i]
			var p2: Vector2 = pts[(i + 1) % pts.size()]
			if (p1.y <= sy and p2.y > sy) or (p2.y <= sy and p1.y > sy):
				var t := (sy - p1.y) / (p2.y - p1.y)
				xs.append(p1.x + t * (p2.x - p1.x))
		xs.sort()
		var i2 := 0
		while i2 + 1 < xs.size():
			var x0 := int(round(xs[i2]))
			var x1 := int(round(xs[i2 + 1]))
			for x in range(maxi(0, x0), mini(ink.w, x1 + 1)):
				ink.blend(x, y, color, alpha)
			i2 += 2


static func _min_of(pts: Array, axis: String) -> float:
	var v := INF
	for p in pts:
		v = minf(v, p.y if axis == "y" else p.x)
	return v


static func _max_of(pts: Array, axis: String) -> float:
	var v := -INF
	for p in pts:
		v = maxf(v, p.y if axis == "y" else p.x)
	return v


static func hand_line(ink: Ink, a: Vector2, b: Vector2, width: float, color: Color,
		rng: RandomNumberGenerator, wobble := 1.6, segs := 6, alpha := 1.0) -> void:
	var pts: Array = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		var w := sin(t * PI)
		p += Vector2(rng.randf_range(-wobble, wobble), rng.randf_range(-wobble, wobble))
		pts.append(p)
	for i in range(pts.size() - 1):
		stroke_line(ink, pts[i], pts[i + 1], width, color, alpha)


static func hand_poly(ink: Ink, pts: Array, width: float, color: Color,
		rng: RandomNumberGenerator, wobble := 2.0, alpha := 1.0) -> void:
	var jpts: Array = []
	for p in pts:
		jpts.append(p + Vector2(rng.randf_range(-wobble, wobble), rng.randf_range(-wobble, wobble)))
	for i in range(jpts.size()):
		stroke_line(ink, jpts[i], jpts[(i + 1) % jpts.size()], width, color, alpha)


static func hand_shape(ink: Ink, pts: Array, fill: Color, stroke: Color, width: float,
		rng: RandomNumberGenerator, wobble := 2.0, alpha := 1.0) -> void:
	var jpts: Array = []
	for p in pts:
		jpts.append(p + Vector2(rng.randf_range(-wobble, wobble), rng.randf_range(-wobble, wobble)))
	fill_poly(ink, jpts, fill, alpha)
	for i in range(jpts.size()):
		stroke_line(ink, jpts[i], jpts[(i + 1) % jpts.size()], width, stroke)


static func ellipse_pts(c: Vector2, rx: float, ry: float, n: int = 28) -> Array:
	var out: Array = []
	for i in range(n):
		var ang := TAU * i / float(n)
		out.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
	return out


## Catmull-Rom 平滑：把控制点转成平滑曲线采样点
## 闭合曲线时 wrap = true
static func smooth(ctrl: Array, samples := 64, closed := true) -> Array:
	var n := ctrl.size()
	if n < 3:
		return ctrl
	var out: Array = []
	var seg_count := n if closed else n - 1
	for i in range(seg_count):
		var p0: Vector2 = ctrl[(i - 1 + n) % n] if closed else ctrl[maxi(0, i - 1)]
		var p1: Vector2 = ctrl[i % n]
		var p2: Vector2 = ctrl[(i + 1) % n]
		var p3: Vector2 = ctrl[(i + 2) % n] if closed else ctrl[mini(n - 1, i + 2)]
		var steps: int = maxi(2, samples / seg_count)
		for s in range(steps):
			var t := float(s) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			var pt := 0.5 * ((2.0 * p1) + (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			out.append(pt)
	if not closed:
		out.append(ctrl[n - 1])
	return out


## 平滑曲线描边
static func stroke_smooth(ink: Ink, pts: Array, width: float, color: Color, alpha := 1.0, closed := true) -> void:
	var m := pts.size()
	if m < 2:
		return
	var count := m if closed else m - 1
	for i in range(count):
		stroke_line(ink, pts[i], pts[(i + 1) % m], width, color, alpha)


## 平滑曲线填充 + 描边
static func fill_smooth(ink: Ink, pts: Array, fill: Color, stroke: Color, width: float, alpha := 1.0) -> void:
	fill_poly(ink, pts, fill, alpha)
	stroke_smooth(ink, pts, width, stroke)


static func stroke_circle(ink: Ink, c: Vector2, r: float, width: float, color: Color, alpha := 1.0) -> void:
	var n := 28
	for i in range(n):
		var a1 := c + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r
		var a2 := c + Vector2(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n)) * r
		stroke_line(ink, a1, a2, width, color, alpha)


static func halftone(ink: Ink, x0: int, y0: int, x1: int, y1: int, color: Color,
		spacing: float, radius: float, alpha := 1.0) -> void:
	var y := y0
	while y < y1:
		var x := x0
		while x < x1:
			fill_poly(ink, ellipse_pts(Vector2(x, y), radius, radius, 8), color, alpha)
			x += spacing
		y += spacing


static func paper_base(ink: Ink, rng: RandomNumberGenerator) -> void:
	for y in range(ink.h):
		for x in range(ink.w):
			var n := rng.randf_range(-0.010, 0.010)
			ink.blend(x, y, Color(PAPER.r + n, PAPER.g + n, PAPER.b + n), 1.0)


## ---------------------------------------------------------------- 排线 / 笔锋

## 点是否在多边形内（射线法）
static func point_in_poly(pts: Array, p: Vector2) -> bool:
	var inside := false
	var j := pts.size() - 1
	for i in range(pts.size()):
		var pi: Vector2 = pts[i]
		var pj: Vector2 = pts[j]
		if ((pi.y > p.y) != (pj.y > p.y)) and \
				p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x:
			inside = not inside
		j = i
	return inside


## 沿一条直线画一段带抖动的墨线
static func _hatch_run(ink: Ink, a: Vector2, b: Vector2, width: float,
		color: Color, alpha: float, rng: RandomNumberGenerator) -> void:
	var segs := maxi(2, int(a.distance_to(b) / 9.0))
	var pts: Array = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		if rng:
			p += Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))
		pts.append(p)
	for i in range(pts.size() - 1):
		stroke_line(ink, pts[i], pts[i + 1], width, color, alpha)


## 多边形内排线（漫画阴影）
## mask 非空时，阴影只出现在 pts ∩ mask 的交集里，避免溢出轮廓
static func hatch(ink: Ink, pts: Array, angle: float, spacing: float, width: float,
		color: Color, alpha := 0.45, rng: RandomNumberGenerator = null,
		mask: Array = []) -> void:
	if pts.size() < 3 or spacing <= 0.0:
		return
	var minx := _min_of(pts, "x")
	var maxx := _max_of(pts, "x")
	var miny := _min_of(pts, "y")
	var maxy := _max_of(pts, "y")
	var dir := Vector2(cos(angle), sin(angle))
	var nrm := Vector2(-dir.y, dir.x)
	var c := Vector2((minx + maxx) * 0.5, (miny + maxy) * 0.5)
	var span: float = (maxx - minx) + (maxy - miny)
	var step := 3.0
	var d := -span
	while d <= span:
		var p0 := c + nrm * d
		var run_start := -1.0
		var t := -span
		while t <= span:
			var p := p0 + dir * t
			var inside := point_in_poly(pts, p)
			if inside and mask.size() > 2:
				inside = point_in_poly(mask, p)
			if inside:
				if run_start < 0.0:
					run_start = t
			elif run_start >= 0.0:
				_hatch_run(ink, p0 + dir * run_start, p0 + dir * t, width, color, alpha, rng)
				run_start = -1.0
			t += step
		if run_start >= 0.0:
			_hatch_run(ink, p0 + dir * run_start, p0 + dir * span, width, color, alpha, rng)
		d += spacing


## 变宽度笔触：首尾收锋，模拟毛笔/针管笔
static func stroke_taper(ink: Ink, pts: Array, w0: float, w1: float,
		color: Color, alpha := 1.0) -> void:
	var m := pts.size()
	if m < 2:
		return
	for i in range(m - 1):
		var t := float(i) / float(m - 2) if m > 2 else 0.0
		stroke_line(ink, pts[i], pts[i + 1], lerpf(w0, w1, t), color, alpha)


## 平滑曲线 + 变宽度笔触
static func taper_smooth(ink: Ink, ctrl: Array, samples: int, w0: float, w1: float,
		color: Color, closed := false, alpha := 1.0) -> void:
	var pts := smooth(ctrl, samples, closed)
	stroke_taper(ink, pts, w0, w1, color, alpha)


## 双线勾勒：主线 + 一条略微偏移的淡线（手绘复线质感）
## 注意 closed 必须显式指定：默认 false，否则开曲线会被首尾相连拉出横线
static func twin_line(ink: Ink, pts: Array, width: float, color: Color,
		offset: Vector2, rng: RandomNumberGenerator, alpha := 1.0,
		closed := false) -> void:
	stroke_smooth(ink, pts, width, color, alpha, closed)
	var shifted: Array = []
	for p in pts:
		shifted.append(Vector2(p) + offset + Vector2(
			rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)))
	stroke_smooth(ink, shifted, width * 0.6, color, alpha * 0.45, closed)


# ---------------------------------------------------------------- 角色

## 立绘：项目已改用 AI 生成的写实立绘（assets/art/portrait/*.png，
## 原图备份在 portrait_src_bak/）。此处不再程序化产出，仅保留 _draw_character
## 供其他工具复用；直接运行本脚本不会覆盖立绘。
func _chars() -> void:
	return


func _chars_disabled() -> void:
	var defs := [
		{
			"file": "linche", "name": "林澈", "en": "LIN CHE",
			"hair_cap": [Vector2(150, 202), Vector2(152, 142), Vector2(186, 96),
				Vector2(240, 76), Vector2(296, 96), Vector2(328, 142), Vector2(330, 202)],
			"hair_bangs": [Vector2(330, 202), Vector2(318, 180), Vector2(304, 152),
				Vector2(280, 180), Vector2(254, 148), Vector2(228, 180),
				Vector2(202, 148), Vector2(176, 180), Vector2(150, 202)],
			"hair_fill": Color(0.169, 0.184, 0.243), "accent": Color(0.184, 0.659, 0.784),
			"accent2": Color(0.847, 0.290, 0.510),
			"cloth": Color(0.816, 0.831, 0.851),
			"hood": true, "headphone": true, "eyes": "sharp",
		},
		{
			"file": "zero", "name": "零", "en": "ZERO",
			"hair_cap": [Vector2(146, 206), Vector2(148, 138), Vector2(186, 90),
				Vector2(240, 68), Vector2(298, 90), Vector2(334, 138), Vector2(336, 206)],
			"hair_bangs": [Vector2(336, 206), Vector2(322, 178), Vector2(306, 148),
				Vector2(282, 182), Vector2(252, 144), Vector2(226, 184),
				Vector2(198, 146), Vector2(172, 182), Vector2(146, 206)],
			"hair_fill": Color(0.886, 0.875, 0.918), "accent": Color(0.482, 0.420, 0.769),
			"accent2": Color(1, 1, 1),
			"cloth": Color(0.902, 0.894, 0.914),
			"hood": false, "headphone": false, "eyes": "blank",
		},
		{
			"file": "suwei", "name": "苏薇", "en": "SU WEI",
			"hair_cap": [Vector2(150, 200), Vector2(154, 142), Vector2(188, 98),
				Vector2(240, 78), Vector2(294, 98), Vector2(326, 142), Vector2(330, 200)],
			"hair_bangs": [Vector2(330, 200), Vector2(316, 178), Vector2(302, 150),
				Vector2(278, 180), Vector2(252, 146), Vector2(226, 182),
				Vector2(200, 148), Vector2(176, 180), Vector2(150, 200)],
			"hair_fill": Color(0.706, 0.729, 0.769), "accent": Color(0.353, 0.498, 0.710),
			"accent2": Color(0.184, 0.659, 0.784),
			"cloth": Color(0.855, 0.878, 0.914),
			"hood": false, "headphone": false, "eyes": "sharp", "collar": true,
		},
		{
			"file": "verity", "name": "维里蒂", "en": "VERITY",
			"hair_cap": [Vector2(144, 210), Vector2(146, 136), Vector2(184, 88),
				Vector2(240, 66), Vector2(300, 88), Vector2(338, 136), Vector2(340, 210)],
			"hair_bangs": [Vector2(340, 210), Vector2(324, 180), Vector2(308, 146),
				Vector2(284, 184), Vector2(252, 142), Vector2(224, 186),
				Vector2(196, 144), Vector2(170, 182), Vector2(144, 210)],
			"hair_fill": Color(0.835, 0.812, 0.867), "accent": Color(0.608, 0.420, 0.769),
			"accent2": Color(0.788, 0.580, 0.212),
			"cloth": Color(0.902, 0.875, 0.898),
			"hood": false, "headphone": false, "eyes": "blind", "staff": true, "long_hair": true,
		},
		{
			"file": "echo", "name": "回声", "en": "ECHO",
			"hair_cap": [Vector2(150, 202), Vector2(152, 140), Vector2(186, 96),
				Vector2(240, 76), Vector2(296, 96), Vector2(328, 140), Vector2(332, 200)],
			"hair_bangs": [Vector2(332, 200), Vector2(318, 178), Vector2(304, 150),
				Vector2(280, 180), Vector2(254, 146), Vector2(228, 182),
				Vector2(202, 148), Vector2(176, 180), Vector2(150, 202)],
			"hair_fill": Color(0.200, 0.227, 0.298), "accent": Color(0.247, 0.659, 0.580),
			"accent2": Color(0.788, 0.541, 0.243),
			"cloth": Color(0.871, 0.859, 0.835),
			"hood": true, "headphone": false, "eyes": "hetero", "scar": true,
		},
	]
	for d in defs:
		_gen_char(d)


## 剧情用立绘：透明背景、去边框、去名牌，只留角色本身
## 供 StoryPlayer 直接叠在场景图上
func _gen_portrait(d: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(d["file"]) + "_p")
	var W := 480
	var H := 640
	var ink := Ink.new(W, H)
	# 不铺纸底 —— 保持透明
	_draw_character(ink, d, rng)
	_save(ink, PORTRAIT_OUT + str(d["file"]) + ".png")


## 角色主体绘制（透明背景，供立绘复用）
##
## 构图：简洁胸像 —— 头肩占满画布，不画斗篷/长袍
## 绘制顺序：后发 → 兜帽背 → 身体 → 领口 → 脖子 → 头 → 耳 → 五官 → 头发 → 配件 → 徽记
## 手绘要点：
##  - 轮廓用双线勾勒（主线 + 偏移淡线），避免"矢量图"死板
##  - 阴影用排线（hatch），保留纸面呼吸感
##  - 上眼睑用变宽度笔触：内眼角细、外眼角粗
func _draw_character(ink: Ink, d: Dictionary, rng: RandomNumberGenerator) -> void:
	var accent: Color = d["accent"]
	var accent2: Color = d["accent2"]
	var hair_fill: Color = d["hair_fill"]
	var cloth: Color = d.get("cloth", Color(0.859, 0.835, 0.792))
	var eyes_style: String = d.get("eyes", "sharp")

	# 面部基准
	var cx := 240.0
	var chin_y := 302.0
	var eye_y := 212.0
	var eye_dx := 36.0
	var eye_w := 26.0
	var eye_h := 15.0

	var face_ctrl: Array = [
		Vector2(240, 92), Vector2(296, 108), Vector2(326, 152), Vector2(334, 202),
		Vector2(322, 252), Vector2(288, 288), Vector2(240, 302), Vector2(192, 288),
		Vector2(158, 252), Vector2(146, 202), Vector2(154, 152), Vector2(184, 108)
	]
	var face_pts := smooth(face_ctrl, 110, true)

	var hood := bool(d.get("hood", false))

	# ---------------------------------------------------------------- 后发（长发，最底层）
	if d.get("long_hair", false):
		for s: float in [-1.0, 1.0]:
			var hx: float = cx + s * 118.0
			var lock := smooth([
				Vector2(cx + s * 96, 168), Vector2(hx, 250), Vector2(hx + s * 8, 380),
				Vector2(hx + s * 2, 500), Vector2(cx + s * 70, 486), Vector2(cx + s * 72, 340),
				Vector2(cx + s * 78, 210)
			], 70, true)
			fill_smooth(ink, lock, hair_fill, INK, 3.0)
			hatch(ink, lock, s * 1.15, 11.0, 1.4, INK, 0.14, rng,
				smooth([Vector2(hx, 250), Vector2(hx + s * 8, 380), Vector2(hx + s * 2, 500),
					Vector2(cx + s * 52, 500), Vector2(cx + s * 56, 300)], 50, true))

	# ---------------------------------------------------------------- 身体（肩线清晰的胸像，不再是馒头）
	var body_ctrl: Array = [
		Vector2(74, 640), Vector2(82, 552), Vector2(112, 472), Vector2(162, 424),
		Vector2(222, 396), Vector2(258, 396), Vector2(318, 424), Vector2(368, 472),
		Vector2(398, 552), Vector2(406, 640)
	]
	var body_pts := smooth(body_ctrl, 90, false)
	fill_poly(ink, body_pts, cloth)
	# 右肩暗面排线
	hatch(ink, body_pts, -1.18, 9.0, 1.5, INK, 0.17, rng,
		smooth([Vector2(258, 396), Vector2(318, 424), Vector2(368, 472), Vector2(398, 552),
			Vector2(406, 640), Vector2(300, 640), Vector2(302, 440)], 60, true))
	# 左肩受光高光
	hatch(ink, body_pts, -1.18, 11.0, 1.3, Color(1, 1, 1), 0.32, rng,
		smooth([Vector2(162, 424), Vector2(222, 396), Vector2(244, 440), Vector2(244, 540),
			Vector2(196, 512), Vector2(150, 462)], 50, true))
	# 肩线
	twin_line(ink, smooth([Vector2(140, 494), Vector2(186, 430), Vector2(238, 398)], 40, false),
		2.2, INK_SOFT, Vector2(1.6, 2.0), rng, 0.75)
	twin_line(ink, smooth([Vector2(340, 494), Vector2(294, 430), Vector2(242, 398)], 40, false),
		2.2, INK_SOFT, Vector2(-1.6, 2.0), rng, 0.75)
	# 手臂分界
	twin_line(ink, smooth([Vector2(142, 500), Vector2(140, 570), Vector2(146, 640)], 40, false),
		2.2, INK_SOFT, Vector2(1.4, 1.4), rng, 0.7)
	twin_line(ink, smooth([Vector2(338, 500), Vector2(340, 570), Vector2(334, 640)], 40, false),
		2.2, INK_SOFT, Vector2(-1.4, 1.4), rng, 0.7)
	# 衣褶（短促）
	for i in range(2):
		var fx := 212.0 + i * 34.0
		hand_line(ink, Vector2(fx, 486.0 + i * 12.0), Vector2(fx - 8.0, 560.0),
			1.6, INK_SOFT, rng, 1.2, 6, 0.45)

	# ---------------------------------------------------------------- 领口
	var v_ctrl: Array = [Vector2(202, 372), Vector2(240, 418), Vector2(278, 372),
		Vector2(266, 358), Vector2(240, 396), Vector2(214, 358)]
	fill_smooth(ink, smooth(v_ctrl, 46, true), cloth.darkened(0.26), INK, 2.4)
	if d.get("collar", false):
		var col_ctrl: Array = [Vector2(196, 368), Vector2(240, 412), Vector2(284, 368),
			Vector2(292, 444), Vector2(240, 424), Vector2(188, 444)]
		fill_smooth(ink, smooth(col_ctrl, 56, true), Color(0.800, 0.831, 0.878), INK, 2.8)

	# ---------------------------------------------------------------- 脖子（在头之下绘制）
	var neck_ctrl: Array = [Vector2(214, 268), Vector2(266, 268), Vector2(270, 384), Vector2(210, 384)]
	var neck_pts := smooth(neck_ctrl, 46, true)
	fill_smooth(ink, neck_pts, SKIN, INK, 3.0)
	# 下颌投影
	hatch(ink, neck_pts, 0.20, 7.0, 1.3, INK, 0.22, rng,
		smooth([Vector2(210, 384), Vector2(270, 384), Vector2(268, 312), Vector2(212, 312)], 30, true))
	# 斜方肌
	hand_line(ink, Vector2(214, 288), Vector2(178, 372), 1.8, INK_SOFT, rng, 1.0, 5, 0.65)
	hand_line(ink, Vector2(266, 288), Vector2(302, 372), 1.8, INK_SOFT, rng, 1.0, 5, 0.65)

	# ---------------------------------------------------------------- 头
	fill_poly(ink, face_pts, SKIN)
	# 右侧暗面
	hatch(ink, face_pts, -1.0, 10.0, 1.3, INK, 0.10, rng,
		smooth([Vector2(304, 128), Vector2(334, 202), Vector2(322, 252), Vector2(288, 288),
			Vector2(288, 210)], 40, true))
	twin_line(ink, face_pts, 3.2, INK, Vector2(1.8, 1.4), rng, 1.0, true)

	# 耳朵
	for s: float in [-1.0, 1.0]:
		var ear_c := Vector2(cx + s * 90.0, 210.0)
		var ear_ctrl: Array = [
			ear_c + Vector2(0, -16), ear_c + Vector2(s * 11, -2),
			ear_c + Vector2(s * 8, 14), ear_c + Vector2(-s * 4, 9)
		]
		fill_smooth(ink, smooth(ear_ctrl, 26, true), SKIN, INK, 2.4)
		hand_line(ink, ear_c + Vector2(s * 3, -7), ear_c + Vector2(s * 6, 7),
			1.5, INK_SOFT, rng, 0.5, 3, 0.8)

	# ---------------------------------------------------------------- 五官
	twin_line(ink, smooth([Vector2(186, 186), Vector2(206, 176), Vector2(230, 180)], 26, false),
		2.6, INK, Vector2(1.0, 1.6), rng)
	twin_line(ink, smooth([Vector2(250, 180), Vector2(274, 176), Vector2(294, 186)], 26, false),
		2.6, INK, Vector2(-1.0, 1.6), rng)

	if eyes_style == "blind":
		var visor: Array = [Vector2(176, 200), Vector2(240, 192), Vector2(304, 200),
			Vector2(302, 224), Vector2(240, 230), Vector2(178, 224)]
		fill_smooth(ink, smooth(visor, 50, true), Color(0.804, 0.769, 0.859), INK, 2.6)
		for i in range(4):
			var hx := 190.0 + i * 33.0
			hand_line(ink, Vector2(hx, 198), Vector2(hx - 6.0, 228), 1.2, INK_SOFT, rng, 0.6, 4, 0.5)
	else:
		_draw_eye(ink, Vector2(cx - eye_dx, eye_y), eye_w, eye_h,
			INK, accent2, eyes_style == "hetero", rng)
		_draw_eye(ink, Vector2(cx + eye_dx, eye_y), eye_w, eye_h,
			INK, accent, eyes_style == "hetero", rng)

	# 鼻（一笔带过）
	hand_line(ink, Vector2(236, 246), Vector2(246, 258), 1.7, INK_SOFT, rng, 0.5, 3, 0.9)
	# 嘴
	twin_line(ink, smooth([Vector2(226, 274), Vector2(240, 280), Vector2(254, 274)], 26, false),
		2.0, INK, Vector2(0.8, 1.4), rng)

	# ---------------------------------------------------------------- 头发
	var cap: Array = d["hair_cap"]
	var bangs: Array = d["hair_bangs"]
	var cap_pts := smooth(cap, 84, false)

	var hair_poly: Array = []
	hair_poly.append_array(cap_pts)
	for i in range(1, bangs.size()):
		hair_poly.append(bangs[i])
	fill_poly(ink, hair_poly, hair_fill)
	twin_line(ink, cap_pts, 3.4, INK, Vector2(1.6, 1.2), rng, 1.0, false)
	for i in range(bangs.size() - 1):
		stroke_line(ink, bangs[i], bangs[i + 1], 3.0, INK)

	# 发丝：从头顶向额发末端发散（起点同向递减，避免交叉成 X）
	var strand := hair_fill.lightened(0.42) if hair_fill.get_luminance() < 0.5 else hair_fill.darkened(0.30)
	for i in range(bangs.size() - 2):
		var tip: Vector2 = bangs[i + 1]
		var src := Vector2(lerpf(296.0, 190.0, float(i) / float(maxi(1, bangs.size() - 3))), 82.0)
		var strand_ctrl: Array = [src, src.lerp(tip, 0.5) + Vector2(4, 10), tip]
		twin_line(ink, smooth(strand_ctrl, 26, false), 1.4, strand, Vector2(1.0, 1.0), rng, 0.55)
	# 头顶高光
	stroke_smooth(ink, smooth([
		Vector2(198, 118), Vector2(228, 92), Vector2(266, 92), Vector2(296, 112)
	], 30, false), 2.2, Color(1, 1, 1, 0.5), 1.0, false)

	# 鬓发（面部两侧垂下的发绺，让轮廓不"秃"）
	for s: float in [-1.0, 1.0]:
		var side_lock := smooth([
			Vector2(cx + s * 104, 150), Vector2(cx + s * 116, 216),
			Vector2(cx + s * 110, 282), Vector2(cx + s * 96, 302)
		], 50, false)
		taper_smooth(ink, side_lock, 50, 12.0, 8.0, hair_fill, false)
		twin_line(ink, side_lock, 2.4, INK, Vector2(s * 1.2, 1.4), rng, 0.9, false)

	# ---------------------------------------------------------------- 配件
	if d.get("headphone", false):
		var band := smooth([
			Vector2(336, 196), Vector2(330, 132), Vector2(292, 92), Vector2(240, 80),
			Vector2(188, 92), Vector2(150, 132), Vector2(144, 196)
		], 70, false)
		twin_line(ink, band, 5.0, INK, Vector2(1.6, 1.6), rng, 1.0, false)
		fill_smooth(ink, smooth([
			Vector2(318, 200), Vector2(348, 214), Vector2(352, 248), Vector2(334, 272),
			Vector2(308, 258)
		], 32, true), Color(0.898, 0.890, 0.871), INK, 3.0)
		fill_poly(ink, ellipse_pts(Vector2(328, 234), 8.0, 8.0, 14), accent)
		stroke_circle(ink, Vector2(328, 234), 8.0, 2.0, INK)

	if d.get("scar", false):
		hand_line(ink, Vector2(298, 168), Vector2(308, 220), 2.4, accent, rng, 1.0, 4)
		hand_line(ink, Vector2(292, 190), Vector2(306, 188), 1.8, accent, rng, 0.8, 3)

	if d.get("staff", false):
		twin_line(ink, smooth([
			Vector2(430, 640), Vector2(424, 520), Vector2(418, 400), Vector2(414, 330)
		], 60, false), 4.2, INK, Vector2(1.6, 1.6), rng, 1.0, false)
		fill_poly(ink, ellipse_pts(Vector2(414, 308), 24.0, 24.0, 26), SKIN)
		stroke_circle(ink, Vector2(414, 308), 24.0, 3.0, INK)
		fill_poly(ink, ellipse_pts(Vector2(414, 308), 11.0, 11.0, 18), accent2)
		stroke_circle(ink, Vector2(414, 308), 11.0, 2.0, INK)
		for i in range(3):
			var ta := TAU * i / 3.0 - 0.6
			hand_line(ink, Vector2(414, 308) + Vector2(cos(ta), sin(ta)) * 30.0,
				Vector2(414, 308) + Vector2(cos(ta + 0.5), sin(ta + 0.5)) * 30.0,
				1.8, accent, rng, 0.8, 4)

	# ---------------------------------------------------------------- 胸口徽记
	hand_line(ink, Vector2(240, 430), Vector2(240, 566), 2.0, INK_SOFT, rng, 1.0, 8)
	fill_poly(ink, ellipse_pts(Vector2(240, 484), 15.0, 15.0, 22), SKIN)
	stroke_circle(ink, Vector2(240, 484), 15.0, 2.6, INK)
	fill_poly(ink, ellipse_pts(Vector2(240, 484), 7.0, 7.0, 16), accent)
	for i in range(4):
		var ta2 := TAU * i / 4.0 + 0.78
		hand_line(ink, Vector2(240, 484) + Vector2(cos(ta2), sin(ta2)) * 20.0,
			Vector2(240, 484) + Vector2(cos(ta2), sin(ta2)) * 29.0, 1.8, accent2, rng, 0.9, 4)

## 单只眼睛：眼白 + 上眼睑（变宽笔触）+ 瞳孔 + 高光 + 下眼睑
func _draw_eye(ink: Ink, c: Vector2, w: float, h: float, iris: Color,
		iris2: Color, hetero: bool, rng: RandomNumberGenerator) -> void:
	fill_poly(ink, ellipse_pts(c, w, h, 20), Color(0.996, 0.992, 0.980))
	var pupil_c := c + Vector2(0, h * 0.08)
	fill_poly(ink, ellipse_pts(pupil_c, w * 0.46, h * 0.78, 16), iris)
	if hetero:
		fill_poly(ink, ellipse_pts(pupil_c, w * 0.46, h * 0.78, 16), iris2)
	stroke_circle(ink, pupil_c, w * 0.46, 1.4, INK, 0.45)
	fill_poly(ink, ellipse_pts(pupil_c + Vector2(-w * 0.20, -h * 0.30),
		w * 0.17, h * 0.24, 10), Color(1, 1, 1, 0.95))
	var lid := [
		c + Vector2(-w, h * 0.20), c + Vector2(-w * 0.56, -h * 0.74),
		c + Vector2(0, -h * 1.06), c + Vector2(w * 0.56, -h * 0.74),
		c + Vector2(w, h * 0.20)
	]
	taper_smooth(ink, lid, 28, 1.6, 3.6, INK, false)
	var low := [
		c + Vector2(-w * 0.86, h * 0.42), c + Vector2(0, h * 0.62),
		c + Vector2(w * 0.86, h * 0.42)
	]
	taper_smooth(ink, low, 24, 1.5, 1.0, INK_SOFT, false, 0.9)
	hand_line(ink, c + Vector2(w * 0.92, h * 0.05), c + Vector2(w * 1.22, -h * 0.30),
		2.2, INK, rng, 0.5, 3)
func _gen_char(d: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(d["file"])
	var W := 480
	var H := 640
	var ink := Ink.new(W, H)
	paper_base(ink, rng)

	_draw_character(ink, d, rng)

	# 网点 + 边框
	halftone(ink, 0, 0, W, H, INK, 6.0, 0.85, 0.09)
	var border := [Vector2(12, 12), Vector2(W - 12, 12), Vector2(W - 12, H - 12), Vector2(12, H - 12)]
	hand_poly(ink, border, 2.4, INK, rng, 2.0, 0.75)

	# 名牌底
	fill_poly(ink, [Vector2(16, H - 76), Vector2(196, H - 76), Vector2(196, H - 18), Vector2(16, H - 18)], SKIN)
	hand_poly(ink, [Vector2(16, H - 76), Vector2(196, H - 76), Vector2(196, H - 18), Vector2(16, H - 18)],
		2.2, INK, rng, 1.2, 1.0)
	for i in range(4):
		var ly := H - 66.0 + i * 14.0
		var lx := 26.0 + (i % 2) * 6.0
		stroke_line(ink, Vector2(lx, ly), Vector2(186.0 - (i % 3) * 9.0, ly), 2.0, INK, 1.0)

	_save(ink, OUT + str(d["file"]) + ".png")


# ---------------------------------------------------------------- 场景

func _scenes() -> void:
	_scene_city()
	_scene_rift()
	_scene_lab()
	_scene_sanctum()


# ---------------------------------------------------------------- 场景（横屏 1280×720 深色）

## 深色底：自上而下的暗渐变 + 细微噪点（替代浅色纸面底）
static func dark_base(ink: Ink, rng: RandomNumberGenerator,
		top := Color(0.024, 0.031, 0.051),
		bottom := Color(0.086, 0.098, 0.149)) -> void:
	for y in range(ink.h):
		var t := float(y) / maxf(1.0, float(ink.h - 1))
		var c := top.lerp(bottom, t)
		var n := rng.randf_range(-0.006, 0.006)
		for x in range(ink.w):
			ink.blend(x, y, Color(c.r + n, c.g + n, c.b + n), 1.0)


## 辉光点：中心亮、边缘淡的软圆（深色场景的主要光源语言）
static func glow_dot(ink: Ink, c: Vector2, r: float, color: Color, alpha := 1.0) -> void:
	if r <= 0.0:
		return
	var ri := int(ceil(r))
	for y in range(maxi(0, int(c.y) - ri), mini(ink.h, int(c.y) + ri + 1)):
		for x in range(maxi(0, int(c.x) - ri), mini(ink.w, int(c.x) + ri + 1)):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d > r:
				continue
			ink.blend(x, y, color, pow(1.0 - d / r, 2.2) * alpha)


func _scene_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1001
	var W := 1280
	var H := 720
	var ink := Ink.new(W, H)
	dark_base(ink, rng)
	var teal := Color(0.259, 0.839, 0.918)
	var pink := Color(0.949, 0.322, 0.545)
	var horizon := 460.0

	# 三层楼群剪影：越近越暗、越高，形成纵深
	var layers := [
		{"y": horizon, "h": [90.0, 200.0], "w": [46.0, 92.0],
			"fill": Color(0.110, 0.129, 0.188), "lit": false},
		{"y": horizon + 66.0, "h": [130.0, 290.0], "w": [60.0, 116.0],
			"fill": Color(0.078, 0.094, 0.145), "lit": true},
		{"y": horizon + 146.0, "h": [170.0, 350.0], "w": [78.0, 146.0],
			"fill": Color(0.047, 0.059, 0.094), "lit": true},
	]
	for li in range(layers.size()):
		var L: Dictionary = layers[li]
		var x := -60.0
		while x < W + 60.0:
			var bw: float = rng.randf_range(L["w"][0], L["w"][1])
			var bh: float = rng.randf_range(L["h"][0], L["h"][1])
			var base_y: float = L["y"]
			var pts: Array = [Vector2(x, base_y), Vector2(x, base_y - bh),
				Vector2(x + bw, base_y - bh), Vector2(x + bw, base_y)]
			fill_poly(ink, pts, L["fill"])
			for i in range(pts.size()):
				stroke_line(ink, pts[i], pts[(i + 1) % pts.size()], 1.2,
					Color(0.549, 0.596, 0.678), 0.09 + li * 0.04)
			# 近景层点亮窗户
			if bool(L["lit"]):
				var cols := int(maxf(2.0, bw / 20.0))
				var rows := int(maxf(2.0, bh / 28.0))
				for r in range(rows):
					for c2 in range(cols):
						if rng.randf() < 0.45:
							continue
						var wx := x + 9.0 + c2 * (bw - 18.0) / maxf(1.0, float(cols))
						var wy := base_y - bh + 12.0 + r * (bh - 24.0) / maxf(1.0, float(rows))
						var cc := teal if rng.randf() < 0.72 else pink
						glow_dot(ink, Vector2(wx, wy), rng.randf_range(2.5, 5.5), cc,
							rng.randf_range(0.30, 0.85))
			x += bw + rng.randf_range(6.0, 26.0)

	# 地平线辉光带
	for i in range(64):
		var gy := horizon - 32.0 + float(i)
		stroke_line(ink, Vector2(0, gy), Vector2(W, gy), 6.0, teal,
			0.10 * (1.0 - absf(float(i) - 32.0) / 32.0))
	# 背景扫描细线
	for i in range(24):
		var ly := rng.randf_range(0.0, horizon)
		stroke_line(ink, Vector2(0, ly), Vector2(W, ly), 1.0, teal, 0.045)
	_save(ink, OUT + "city.png")


func _scene_rift() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1002
	var W := 1280
	var H := 720
	var ink := Ink.new(W, H)
	dark_base(ink, rng, Color(0.031, 0.027, 0.055), Color(0.106, 0.086, 0.157))
	var violet := Color(0.639, 0.545, 0.980)
	var pink := Color(0.949, 0.322, 0.545)
	var c := Vector2(640, 360)

	glow_dot(ink, c, 155.0, violet, 0.26)
	glow_dot(ink, c, 78.0, Color(0.925, 0.949, 0.980), 0.30)

	# 同心扰动环：裂隙的涟漪
	for ring in range(6):
		var rr := 110.0 + ring * 86.0
		var pts: Array = []
		for i in range(150):
			var ang := TAU * i / 150.0
			var w := sin(ang * 6.0 + ring * 1.4) * 22.0 + sin(ang * 13.0 - ring) * 12.0
			pts.append(c + Vector2(cos(ang) * (rr + w), sin(ang) * (rr + w) * 0.56))
		var col := violet if ring % 2 == 0 else pink
		for i in range(pts.size()):
			stroke_line(ink, pts[i], pts[(i + 1) % pts.size()], 2.2 + ring * 0.4,
				col, 0.60 - ring * 0.08)

	# 浮空碎片
	for i in range(30):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(150.0, 620.0)
		var f := c + Vector2(cos(ang) * rad, sin(ang) * rad * 0.55)
		var sz := rng.randf_range(7.0, 24.0)
		var poly: Array = [Vector2(f.x, f.y - sz), Vector2(f.x + sz * 0.7, f.y),
			Vector2(f.x, f.y + sz), Vector2(f.x - sz * 0.7, f.y)]
		fill_poly(ink, poly, Color(0.157, 0.141, 0.227), rng.randf_range(0.5, 0.9))
		for k in range(poly.size()):
			stroke_line(ink, poly[k], poly[(k + 1) % poly.size()], 1.4, violet,
				rng.randf_range(0.22, 0.55))
	_save(ink, OUT + "rift.png")


func _scene_lab() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1003
	var W := 1280
	var H := 720
	var ink := Ink.new(W, H)
	dark_base(ink, rng, Color(0.020, 0.027, 0.043), Color(0.075, 0.090, 0.133))
	var accent := Color(0.353, 0.647, 0.925)
	var vp := Vector2(640, 320)

	# 透视网格（实验室纵深）
	for i in range(13):
		var t := float(i) / 12.0
		stroke_line(ink, vp, Vector2(lerpf(-200, W + 200, t), H + 60), 1.2, accent, 0.15)
	for i in range(7):
		var ly := vp.y + pow(float(i) / 6.0, 1.8) * (H + 120.0 - vp.y)
		stroke_line(ink, Vector2(-40, ly), Vector2(W + 40, ly), 1.2, accent, 0.13)

	# 中央环形装置
	for ring in range(3):
		var rr := 90.0 + ring * 60.0
		var pts: Array = []
		for i in range(90):
			var ang := TAU * i / 90.0
			pts.append(vp + Vector2(cos(ang) * rr, sin(ang) * rr * 0.9))
		for i in range(pts.size()):
			stroke_line(ink, pts[i], pts[(i + 1) % pts.size()], 2.4, accent,
				0.40 - ring * 0.08)
	glow_dot(ink, vp, 66.0, accent, 0.22)

	# 前景培养舱
	for i in range(6):
		var px := 70.0 + i * 212.0
		var pw := 116.0
		var pts2: Array = [Vector2(px, 692), Vector2(px, 430),
			Vector2(px + pw, 430), Vector2(px + pw, 692)]
		fill_poly(ink, pts2, Color(0.055, 0.071, 0.110), 0.85)
		for k in range(pts2.size()):
			stroke_line(ink, pts2[k], pts2[(k + 1) % pts2.size()], 2.0, accent, 0.28)
		glow_dot(ink, Vector2(px + pw * 0.5, 464), 15.0, accent, 0.42)
		for b in range(5):
			glow_dot(ink, Vector2(rng.randf_range(px + 18.0, px + pw - 18.0),
				rng.randf_range(505.0, 665.0)), rng.randf_range(2.0, 4.0), accent, 0.20)
	_save(ink, OUT + "lab.png")


func _scene_sanctum() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1004
	var W := 1280
	var H := 720
	var ink := Ink.new(W, H)
	dark_base(ink, rng, Color(0.043, 0.035, 0.020), Color(0.125, 0.102, 0.055))
	var gold := Color(0.980, 0.776, 0.322)
	var c := Vector2(640, 400)

	glow_dot(ink, c, 190.0, gold, 0.18)

	# 螺旋环
	for ring in range(7):
		var pts: Array = []
		for i in range(140):
			var t := float(i) / 140.0
			var ang := t * TAU * 2.0 + ring * 0.55
			var rr := 90.0 + t * 430.0 + ring * 8.0
			pts.append(Vector2(c.x + cos(ang) * rr, c.y + sin(ang) * rr * 0.52))
		for i in range(pts.size()):
			if i + 1 >= pts.size():
				continue
			stroke_line(ink, pts[i], pts[i + 1], 2.0, gold, 0.48 - ring * 0.05)

	# 中央音叉（世界观核心符号）
	var fork: Array = [Vector2(612, 470), Vector2(612, 320), Vector2(640, 292),
		Vector2(668, 320), Vector2(668, 470)]
	for i in range(fork.size() - 1):
		stroke_line(ink, fork[i], fork[i + 1], 5.0, Color(0.925, 0.949, 0.980), 0.85)
	glow_dot(ink, Vector2(640, 330), 26.0, gold, 0.32)

	# 地面光带
	stroke_line(ink, Vector2(-20, 640), Vector2(W + 20, 636), 2.0, gold, 0.32)
	_save(ink, OUT + "sanctum.png")


# ---------------------------------------------------------------- Logo（纯图形）
func _logo() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2002
	var W := 1200
	var H := 520
	var ink := Ink.new(W, H)
	paper_base(ink, rng)

	var cols := [Color(0.184, 0.659, 0.784), Color(0.847, 0.290, 0.510),
		Color(0.608, 0.420, 0.769), Color(0.247, 0.659, 0.580)]
	for ring in range(4):
		var pts: Array = []
		for i in range(110):
			var ang := TAU * i / 110.0
			var w := sin(ang * 7.0 + ring) * 30.0 + sin(ang * 15.0 - ring * 2.0) * 16.0
			pts.append(Vector2(600 + cos(ang) * (300 + ring * 130 + w), 250 + sin(ang) * (175 + ring * 78 + w * 0.6)))
		for i in range(pts.size()):
			stroke_line(ink, pts[i], pts[(i + 1) % pts.size()], 2.6 + ring * 0.5, cols[ring], 0.5 - ring * 0.09)

	# 手绘装饰线（文字位置预留）
	hand_line(ink, Vector2(300, 392), Vector2(900, 388), 5.0, cols[0], rng, 3.0, 12)
	hand_line(ink, Vector2(340, 410), Vector2(860, 406), 2.6, cols[1], rng, 3.0, 12)
	halftone(ink, 0, 0, W, H, INK, 7.0, 0.85, 0.07)
	_save(ink, OUT + "logo.png")


func _save(ink: Ink, path: String) -> void:
	var img := ink.to_image()
	img.save_png(path)
	print("✓ ", path, "  ", img.get_width(), "x", img.get_height())
