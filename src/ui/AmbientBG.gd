class_name AmbientBG
extends Control
## PRISM 氛围背景层：透视网格 + 旋转环 + 扫描线 + 暗角 + 可选脉冲辉光
##
## 对应 PRISM 的 .bg-grid / .home-rings / .home-rings2 / .scanlines / 径向渐变底。
## 整体挂在一层 Control 上，铺满全屏，mouse_filter 全 IGNORE。
##
## 用法：
##   var bg := AmbientBG.new()
##   bg.accent = Palette.CYAN
##   bg.grid = true
##   bg.rings = true
##   add_child(bg)          # 自动铺满父级

var accent := Palette.CYAN            # 主辉光色
var accent2 := Palette.PINK_HOT       # 次辉光色
var grid := true                      # 透视网格
var rings := true                     # 旋转环
var scanlines := true                 # 扫描线
var vignette := true                  # 暗角
var glow_from := Color(0.13, 0.26, 0.40, 1.0)   # 左上光斑色
var glow_at := Vector2(0.70, 0.46)    # 光斑位置（归一化）
var glow_strength := 0.30
var pulse := false                    # 是否呼吸脉动（游戏中用）

var _t := 0.0
var _ring_layer: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	# --- 底色（近黑） ---
	var base := ColorRect.new()
	base.color = Palette.BG0
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)

	# --- 两个径向光斑（用渐变着色器合成，不依赖 GPU 多重混合） ---
	var glows := ColorRect.new()
	glows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = _glow_shader()
	gm.set_shader_parameter("accent", glow_from)
	gm.set_shader_parameter("accent2", accent2)
	gm.set_shader_parameter("glow_at", glow_at)
	gm.set_shader_parameter("strength", glow_strength)
	# 呼吸：给着色器传时间
	_keeper = gm
	glows.material = gm
	add_child(glows)

	# --- 透视网格（铺在下方 60% 区域，向上收敛） ---
	if grid:
		var g := Control.new()
		g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.draw.connect(_draw_grid.bind(g))
		add_child(g)

	# --- 旋转环 ---
	if rings:
		_ring_layer = Control.new()
		_ring_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ring_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ring_layer.draw.connect(_draw_rings)
		add_child(_ring_layer)

	# --- 扫描线 ---
	if scanlines:
		PrismUI.add_scanlines(self, 0.020)

	# --- 暗角 ---
	if vignette:
		PrismUI.add_vignette(self, 0.30, 1.4)


var _keeper: ShaderMaterial


func _glow_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type canvas_item;
uniform vec4 accent : source_color = vec4(0.13, 0.26, 0.40, 1.0);
uniform vec4 accent2 : source_color = vec4(1.0, 0.31, 0.64, 1.0);
uniform vec2 glow_at = vec2(0.70, 0.46);
uniform float strength = 0.30;
void fragment() {
	float r1 = length((UV - glow_at) * vec2(1.7, 1.0));
	float g1 = smoothstep(0.62, 0.0, r1);
	float r2 = length((UV - vec2(0.18, 0.90)) * vec2(1.7, 1.0));
	float g2 = smoothstep(0.42, 0.0, r2);
	float r3 = length((UV - vec2(0.52, 0.05)) * vec2(1.9, 1.0));
	float g3 = smoothstep(0.34, 0.0, r3);
	vec3 col = accent.rgb * g1 * strength + accent2.rgb * g2 * (strength * 0.28)
		+ accent.rgb * g3 * (strength * 0.35);
	COLOR = vec4(col, max(max(g1, g2), g3));
}
"""
	return s


func _process(delta: float) -> void:
	_t += delta
	if _keeper and pulse:
		var p := 0.85 + 0.30 * sin(_t * 1.5)
		_keeper.set_shader_parameter("strength", glow_strength * p)
	if _ring_layer:
		_ring_layer.queue_redraw()
	if grid and _t < 10000.0:
		# 网格每帧重绘（成本极低：几十条线）
		for c in get_children():
			if c is Control and c.has_meta("grid"):
				c.queue_redraw()


## 透视网格：底部横向密、向上收敛；竖线等距。对应 CSS 的 perspective+rotateX。
func _draw_grid(node: Control) -> void:
	node.set_meta("grid", true)
	var sz := node.size
	if sz.x < 1.0 or sz.y < 1.0:
		return
	var horizon_y := sz.y * 0.52        # 地平线
	var vp_h := sz.y * 0.52             # 网格区高度
	var cx := sz.x * 0.5
	var col_h := Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.055)
	var col_v := Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.045)

	# 横线：透视投影（u = 1/(1+t) 型收敛）
	var rows := 16
	for i in range(rows + 1):
		var t := float(i) / float(rows)
		var yy := horizon_y + vp_h * (t * t)
		var spread := 0.10 + 0.95 * (t * t)
		var x0 := cx - sz.x * spread
		var x1 := cx + sz.x * spread
		node.draw_line(Vector2(x0, yy), Vector2(x1, yy), col_h, 1.0, true)

	# 竖线：从地平线一点向底部发散
	var cols := 12
	for i in range(cols + 1):
		var u := (float(i) / float(cols)) * 2.0 - 1.0
		var top := Vector2(cx + u * sz.x * 0.10, horizon_y)
		var bot := Vector2(cx + u * sz.x * 1.05, horizon_y + vp_h)
		node.draw_line(top, bot, col_v, 1.0, true)


## 两圈反向旋转的虚线圈 + 一个三角，对应 .home-rings / .home-rings2 / polygon
func _draw_rings() -> void:
	if _ring_layer.size.x < 1.0:
		return
	var c := _ring_layer.size * Vector2(0.72, 0.50)
	var col1 := Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.16)
	var col2 := Color(Palette.PINK_HOT.r, Palette.PINK_HOT.g, Palette.PINK_HOT.b, 0.11)
	var col3 := Color(1, 1, 1, 0.07)

	var r1 := 300.0
	var r2 := 252.0

	# 外圈：短虚线，顺时针
	_ring_dashes(_ring_layer, c, r1, col1, _t * 0.35, 26, 1.4)
	# 外圈另一段：长弧点，逆时针
	_ring_dashes(_ring_layer, c, r1 - 26.0, col2, -_t * 0.28, 10, 2.0)
	# 内圈：粗密点，慢速逆时针
	_ring_dashes(_ring_layer, c, r2, col3, -_t * 0.20, 6, 16.0)


func _ring_dashes(node: Control, c: Vector2, radius: float, col: Color,
		phase: float, seg_len: float, seg_gap: float) -> void:
	var dash_ang := seg_len / radius
	var gap_ang := seg_gap / radius
	var a := phase
	while a < TAU + phase:
		var a0 := a
		var a1 := a + dash_ang
		var steps := maxi(3, int((a1 - a0) / (0.5 / radius)) + 1)
		var pts := PackedVector2Array()
		for i in range(steps + 1):
			var ang := a0 + (a1 - a0) * float(i) / float(steps)
			pts.append(c + Vector2(cos(ang), sin(ang)) * radius)
		if pts.size() >= 2:
			node.draw_polyline(pts, col, 1.6, true)
		a = a1 + gap_ang
