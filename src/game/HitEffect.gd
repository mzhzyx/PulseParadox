class_name HitEffect
extends Node2D
## 命中特效：扩散环 + 迸射粒子 + 冲击线
##
## 这是"手感"的核心视觉。参数经过调校：
##  - PERFECT: 白金色，大范围，多粒子
##  - GREAT:   青色，中等
##  - GOOD:    绿色，小
##  - MISS:    红色，破碎感（收缩而非扩散）

const JUDGE_STYLE := {
	0: {  # PERFECT
		"ring": Color(0.741, 0.529, 0.161),
		"core": Color(1.0, 0.98, 0.92),
		"particles": 16,
		"speed": 420.0,
		"size": 1.35,
		"life": 0.52,
		"shock": true,
	},
	1: {  # GREAT
		"ring": Color(0.145, 0.596, 0.729),
		"core": Color(0.92, 0.98, 1.0),
		"particles": 10,
		"speed": 320.0,
		"size": 1.05,
		"life": 0.44,
		"shock": false,
	},
	2: {  # GOOD
		"ring": Color(0.180, 0.588, 0.427),
		"core": Color(0.90, 1.0, 0.92),
		"particles": 6,
		"speed": 220.0,
		"size": 0.8,
		"life": 0.36,
		"shock": false,
	},
	3: {  # MISS
		"ring": Color(0.804, 0.310, 0.353),
		"core": Color(1.0, 0.88, 0.90),
		"particles": 5,
		"speed": 120.0,
		"size": 0.6,
		"life": 0.4,
		"shock": false,
	},
}

var judgement := 0
var radius := 40.0
var _t := 0.0
var _life := 0.5
var _style := {}
var _particles: Array = []
var _rng := RandomNumberGenerator.new()

## 手绘环：单位半径的抖动形状，逐帧缩放复用（形状固定，不会雪花屏）
var _ring_unit: PackedVector2Array = PackedVector2Array()


func setup(j: int, r: float) -> void:
	judgement = j
	radius = r
	_style = JUDGE_STYLE.get(j, JUDGE_STYLE[1])
	_life = _style["life"]
	_t = 0.0
	_rng.seed = hash(Vector2(radius, j))
	_ring_unit = InkDraw.circle_pts(_rng, 1.0, 0.035, 30)
	# 生成粒子方向与初速
	var n: int = _style["particles"]
	for i in n:
		var ang := _rng.randf() * TAU
		var spd: float = _style["speed"] * _rng.randf_range(0.55, 1.25)
		_particles.append({
			"dir": Vector2(cos(ang), sin(ang)),
			"spd": spd,
			"len": _rng.randf_range(0.5, 1.0),
			"off": _rng.randf_range(0.0, 0.35),
		})
	z_index = 20


## 把单位环缩放到目标半径
func _ring(r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in _ring_unit:
		pts.append(p * r)
	return pts


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _style.is_empty():
		return
	if _ring_unit.is_empty():
		_ring_unit = InkDraw.circle_pts(_rng, 1.0, 0.035, 30)
	var p := clampf(_t / _life, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - p, 3.0)
	var ring: Color = _style["ring"]
	var core: Color = _style["core"]
	var sz: float = _style["size"]

	if judgement == 3:
		# MISS：收缩 + 破碎裂纹
		var r := radius * (1.0 - p * 0.55)
		InkDraw.stroke(self, _ring(r), Color(ring.r, ring.g, ring.b, (1.0 - p) * 0.7), 2.0, true)
		for i in 4:
			var a := _rng.randf() * TAU
			var l := radius * (0.4 + p * 0.7)
			var crack := InkDraw.line_pts(_rng, Vector2(cos(a), sin(a)) * radius * 0.35,
				Vector2(cos(a), sin(a)) * l, 1.2, 3)
			InkDraw.stroke(self, crack, Color(ring.r, ring.g, ring.b, (1.0 - p) * 0.5), 2.0)
		return

	# 扩散环（双环，错开启动）
	var r1 := radius * 0.5 + radius * 1.3 * ease_out * sz
	var a1 := (1.0 - p) * 0.85
	InkDraw.double_stroke(self, _ring(r1), Color(ring.r, ring.g, ring.b, a1), 3.5 * (1.0 - p * 0.5), Vector2(2.0, 1.5))

	var p2 := clampf((p - 0.12) / 0.88, 0.0, 1.0)
	if p2 > 0.0:
		var r2 := radius * 0.35 + radius * 0.95 * (1.0 - pow(1.0 - p2, 3.0)) * sz
		InkDraw.stroke(self, _ring(r2), Color(core.r, core.g, core.b, (1.0 - p2) * 0.5), 2.0, true)

	# 核心闪光
	var cr := radius * 0.55 * (1.0 - p) * sz
	if cr > 0.5:
		InkDraw.fill(self, _ring(cr), Color(core.r, core.g, core.b, (1.0 - p) * 0.9))

	# 迸射粒子（线性拖尾）
	for pt in _particles:
		var lp: float = clampf((p - pt["off"]) / (1.0 - pt["off"]), 0.0, 1.0)
		if lp <= 0.0:
			continue
		var d: Vector2 = pt["dir"]
		var start: float = radius * 0.4
		var end: float = start + pt["spd"] * lp * 0.18
		var tail: float = end - pt["spd"] * 0.035 * pt["len"]
		InkDraw.stroke(self, InkDraw.line_pts(_rng, d * start, d * end, 0.9, 3),
			Color(ring.r, ring.g, ring.b, (1.0 - lp) * 0.9), 2.5)
		InkDraw.stroke(self, InkDraw.line_pts(_rng, d * tail, d * end, 0.6, 2),
			Color(core.r, core.g, core.b, (1.0 - lp) * 0.95), 1.5)

	# PERFECT 额外：放射状冲击线
	if _style.get("shock", false):
		var sp := clampf((p - 0.05) / 0.6, 0.0, 1.0)
		if sp > 0.0:
			var rays := 6
			for i in rays:
				var ang := TAU * i / rays + 0.3
				var d := Vector2(cos(ang), sin(ang))
				var l0 := radius * 0.7
				var l1 := l0 + radius * 1.4 * (1.0 - pow(1.0 - sp, 2.0))
				InkDraw.stroke(self, InkDraw.line_pts(_rng, d * l0, d * l1, 1.0, 4),
					Color(ring.r, ring.g, ring.b, (1.0 - sp) * 0.7), 2.5)
