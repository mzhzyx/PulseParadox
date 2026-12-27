class_name ResonanceBackground
extends Control
## 共鸣层背景：动态波形环 + 粒子 + 扫描线
##
## 性能：全部用 _draw() 矢量绘制，避免纹理。用 draw_polyline 画波形环。
##
## 视觉：深色底 + 发光矢量 —— 网格、环、粒子均为抖动折线，非完美几何。

var _phase := 0.0
var _t := 0.0
var _resonance := 0.0
var _rings: Array = []
var _particles: Array = []
var _rng := RandomNumberGenerator.new()
var _size := Vector2(1280, 720)   # 横屏默认；实际随视口尺寸自适应

## 手绘几何缓存
var _grid_v: Array = []      # 竖线折线
var _grid_h: Array = []      # 横线折线
var _ring_cache: Array = []  # 每层的基准形状（半径 1.0 的单位抖动环）
var _built_size := Vector2.ZERO   # 构建几何时的屏幕尺寸（尺寸变了必须重建）


func _ready() -> void:
	_rng.seed = 20261226
	resized.connect(_on_resize)
	_on_resize()


func _on_resize() -> void:
	_size = get_viewport_rect().size
	_build_particles()
	_build_geometry()


func _build_geometry() -> void:
	_rng.seed = 777
	# 网格线：每条都是抖动的折线
	_grid_v.clear()
	_grid_h.clear()
	var step := 90.0
	var x := 0.0
	while x <= _size.x + step:
		_grid_v.append(InkDraw.line_pts(_rng, Vector2(x, 0), Vector2(x, _size.y), 1.5, 6))
		x += step
	var y := 0.0
	while y <= _size.y + step:
		_grid_h.append(InkDraw.line_pts(_rng, Vector2(0, y), Vector2(_size.x, y), 1.5, 6))
		y += step
	# 基准环：单位半径的抖动环，按半径缩放复用
	_ring_cache.clear()
	for i in 3:
		_ring_cache.append(InkDraw.circle_pts(_rng, 1.0, 0.020, 56))
	_built_size = _size


func _build_particles() -> void:
	_particles.clear()
	for i in 90:
		_particles.append({
			"p": _rng.randf(),
			"spd": _rng.randf_range(0.008, 0.045),
			"r": _rng.randf_range(0.6, 2.6),
			"x": _rng.randf(),
			"hue": _rng.randf(),
		})


func update_bg(phase: float, song_t: float, resonance: float) -> void:
	_phase = phase
	_resonance = resonance
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if _size.x <= 0.0:
		_size = get_viewport_rect().size
	# 尺寸变化后必须重建几何，否则环半径/网格范围会失真
	if _built_size != _size:
		_build_geometry()
	var cx := _size.x * 0.5
	var cy := _size.y * 0.42
	var base_r := minf(_size.x, _size.y) * 0.22

	# 深色底
	draw_rect(Rect2(Vector2.ZERO, _size), Palette.PAPER)

	# 背景层：深层网格（冷光淡线，随相位平移）
	_draw_grid()

	# 共鸣环（3 层）
	for i in 3:
		_draw_ring(cx, cy, base_r * (1.0 + i * 0.55), i)

	# 粒子
	_draw_particles()

	# 扫描线
	_draw_scanlines()


func _draw_grid() -> void:
	var step := 90.0
	var a := 0.075 + _resonance * 0.05
	var col := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, a)
	var off := fmod(_phase * 14.0, step)

	for line in _grid_v:
		var p: PackedVector2Array = line
		var moved := PackedVector2Array()
		for v in p:
			moved.append(Vector2(v.x + off, v.y))
		InkDraw.stroke(self, moved, col, 1.0)
	for line in _grid_h:
		var p: PackedVector2Array = line
		var moved := PackedVector2Array()
		for v in p:
			moved.append(Vector2(v.x, v.y + off))
		InkDraw.stroke(self, moved, col, 1.0)


func _draw_ring(cx: float, cy: float, radius: float, layer: int) -> void:
	var segs := 56
	var amp := (26.0 + _resonance * 46.0) / float(layer + 1)
	var base_col: Color = [Palette.TEAL, Palette.PINK, Palette.VIOLET][layer]
	var col := Color(base_col.r, base_col.g, base_col.b, 0.30 - layer * 0.07 + _resonance * 0.18)

	var unit: PackedVector2Array = _ring_cache[layer]
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var u: Vector2 = unit[i % unit.size()]
		var ang := TAU * i / float(segs)
		# 多频叠加，形成"音频波形"感
		var w := sin(ang * 6.0 + _phase * 2.4 + layer) * 0.5
		w += sin(ang * 11.0 - _phase * 3.1) * 0.3
		w += sin(ang * 19.0 + _phase * 1.7) * 0.2
		var r := radius + w * amp
		# 叠加基准抖动形状，保留手绘轮廓
		pts.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r) + u * radius * 0.012)
	InkDraw.double_stroke(self, pts, col, 2.0 + layer * 0.6, Vector2(1.5, 1.0))

	# 第二层反向
	var pts2 := PackedVector2Array()
	for i in range(segs + 1):
		var u: Vector2 = unit[i % unit.size()]
		var ang := -TAU * i / float(segs)
		var w := sin(ang * 8.0 - _phase * 2.0 + layer * 2.0) * 0.45
		w += sin(ang * 14.0 + _phase * 2.6) * 0.25
		var r := radius * 0.82 + w * amp * 0.7
		pts2.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r) + u * radius * 0.010)
	InkDraw.stroke(self, pts2, Color(col.r, col.g, col.b, col.a * 0.55), 1.8)


func _draw_particles() -> void:
	for p in _particles:
		p["p"] = fmod(float(p["p"]) + float(p["spd"]) * 0.016, 1.0)
		var y: float = (1.0 - float(p["p"])) * _size.y
		var x: float = float(p["x"]) * _size.x + sin(_t * 0.6 + float(p["p"]) * 12.0) * 22.0
		var c := Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, 0.22)
		if p["hue"] > 0.7:
			c = Color(Palette.PINK.r, Palette.PINK.g, Palette.PINK.b, 0.30)
		draw_circle(Vector2(x, y), p["r"], c)


func _draw_scanlines() -> void:
	# 深色横纹（极淡冷光线，模拟 CRT 扫描）
	var a := 0.030
	var y := 0.0
	while y < _size.y:
		draw_rect(Rect2(0, y, _size.x, 1.0), Color(Palette.INK.r, Palette.INK.g, Palette.INK.b, a))
		y += 4.0
	# 移动亮带
	var sy := fmod(_t * 90.0, _size.y)
	draw_rect(Rect2(0, sy, _size.x, 40.0), Color(Palette.TEAL_LIGHT.r, Palette.TEAL_LIGHT.g, Palette.TEAL_LIGHT.b, 0.10))
