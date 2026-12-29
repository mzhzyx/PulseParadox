class_name PrismUI
extends RefCounted
## PRISM 风格 UI 构件工厂
##
## 已通过 tools/PrismProbe.gd 实测（gl_compatibility 下全部可用）：
##   ✓ StyleBoxFlat.skew            → 斜切面板/按钮
##   ✓ FontVariation.spacing_glyph  → 字距（技术感标签用）
##   ✓ font_color 透明 + outline_size   → 空心描边巨字
##   ✓ 着色器按 UV.y 混色            → 渐变文字
##
## 设计约定（对齐 PRISM 参考）：
##   · 一律硬边直角，不用圆角。
##   · 斜切统一走 SKEW（tan12°），方向与 CSS skewX(-12deg) 的「前倾」外观一致。
##   · 大写拉丁文一律加字距（tracking），做技术感标签。
##
## 【v0.3 字体规范】用户明确要求「字体不要用斜体」——
##   本作所有文字一律直立。原先的 variation_transform 斜体已全部移除，
##   斜切几何（面板/按钮的平行四边形）保留，两者是不同层面的东西：
##   斜的是形状，不是字。`italic_*` 系列函数名保留为兼容别名，实现已改为直立。

const BASE_UI_FONT := "res://assets/fonts/SourceHanSansCN-Subset.otf"

# 切变 / 字距字体缓存：FontVariation 每次 new 都会重新上传字形图集，必须复用
static var _font_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _shader_cache: Dictionary = {}


static func base_font() -> Font:
	if ResourceLoader.exists(BASE_UI_FONT):
		return ResourceLoader.load(BASE_UI_FONT)
	return null


static func hand_font() -> Font:
	# 兼容旧调用点：v0.3 起剧情不再用手写体，统一改走 base_font。
	return base_font()


## 直立字体（原斜体，v0.3 起一律不倾斜）。签名保留以兼容既有调用。
static func italic(_size_dummy_unused: int = 0, _amount: float = 0.24) -> Font:
	return base_font()


## 加字距的大写技术标签字体
static func tracked(spacing: int = 4) -> FontVariation:
	var key := "track:%d" % spacing
	if _font_cache.has(key):
		return _font_cache[key]
	var fv := FontVariation.new()
	fv.base_font = base_font()
	fv.spacing_glyph = spacing
	_font_cache[key] = fv
	return fv


## 字距（巨字标题用）；不再叠加倾斜
static func italic_tracked(_amount: float = 0.24, spacing: int = 2) -> FontVariation:
	var key := "tracked2:%d" % spacing
	if _font_cache.has(key):
		return _font_cache[key]
	var fv := FontVariation.new()
	fv.base_font = base_font()
	fv.spacing_glyph = spacing
	_font_cache[key] = fv
	return fv


# ===================== 几何 =====================

## 斜切平行四边形顶点（`r` 为轴对齐矩形，`k` = tan(倾角)，正值＝上边右移＝前倾）
static func skew_quad(r: Rect2, k: float) -> PackedVector2Array:
	var off := r.size.y * k
	return PackedVector2Array([
		Vector2(r.position.x + off, r.position.y),
		Vector2(r.position.x + r.size.x + off, r.position.y),
		Vector2(r.position.x + r.size.x, r.position.y + r.size.y),
		Vector2(r.position.x, r.position.y + r.size.y),
	])


## 闭合的斜切轮廓（用于 draw_polyline）
static func skew_outline(r: Rect2, k: float) -> PackedVector2Array:
	var q := skew_quad(r, k)
	return PackedVector2Array([q[0], q[1], q[2], q[3], q[0]])


## 斜切面板样式。`content_pad` 为四边内容边距，会自动补偿斜切带来的视觉偏移。
static func skew_style(bg: Color, border: Color, bar_top: int = 0, bar_left: int = 0,
		fit: Vector2 = Vector2(2, 2)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_border_width_all(1)
	sb.border_color = border
	sb.set_corner_radius_all(0)
	sb.skew = Vector2(Palette.SKEW * fit.y, 0.0)
	if bar_top > 0:
		sb.border_width_top = bar_top
		sb.border_color = border
	if bar_left > 0:
		sb.border_width_left = bar_left
		sb.border_color = border
	return sb


## 斜切纯背景（无描边），用于巨字背景条 / 进度填充
static func skew_fill(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(0)
	sb.skew = Vector2(Palette.SKEW, 0.0)
	return sb


# ===================== 着色器 =====================

static func _shader(code: String, key: String) -> Shader:
	if _shader_cache.has(key):
		return _shader_cache[key]
	var s := Shader.new()
	s.code = code
	_shader_cache[key] = s
	return s


## 竖直渐变文字材质（评级字用：顶部白 → 底部青）
static func gradient_material(top: Color, bottom: Color) -> ShaderMaterial:
	var key := "grad:%s:%s" % [top.to_html(), bottom.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sh := _shader("""
shader_type canvas_item;
uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 bot_color : source_color = vec4(0.34, 0.95, 1.0, 1.0);
uniform float bias : hint_range(0.0, 1.0) = 0.15;
void fragment() {
	float t = clamp((UV.y - bias) / max(1.0 - bias, 0.001), 0.0, 1.0);
	COLOR = vec4(mix(top_color.rgb, bot_color.rgb, t), COLOR.a);
}
""", "grad")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("top_color", top)
	mat.set_shader_parameter("bot_color", bottom)
	_mat_cache[key] = mat
	return mat


## 径向暗角（PRISM 的 .story-vignette / 焦点收拢）
static func add_vignette(parent: Control, strength: float = 0.62, squish: float = 1.6) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _shader("""
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.6;
uniform float squish = 1.6;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(squish, 1.0);
	float d = length(p);
	float v = smoothstep(0.22, 0.92, d);
	COLOR = vec4(0.01, 0.02, 0.03, v * strength);
}
""", "vig")
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("squish", squish)
	r.material = mat
	parent.add_child(r)
	return r


## 斜切平行四边形「内部」判定，供着色器复用
##
## 与 StyleBoxFlat.skew = Vector2(k, 0) 的几何一致：
## rect 高 h，顶边整体右移 h*k，因此点 (x, y) 位于平行四边形内
## 当且仅当 `x - (h - y) * k` 落在 [0, w]。
##
## StyleBoxFlat 只把「背景」斜切了，不会裁剪子节点；
## 所以覆盖在卡片上的图片/压暗层必须自己算这个 mask，否则会在
## 四个角上露出轴对齐的矩形边。
##
## 注意：`shader_type` 必须是着色器源码的第一条语句（gl_compatibility 下
## 否则报 "shader type not supported in OpenGL renderer"），因此这段常量
## 把 `shader_type canvas_item;` 放在最前面；拼接时后续代码里不要再写。
const SKEW_MASK_GLSL := """shader_type canvas_item;

bool in_skew(vec2 px, vec2 rs, float k) {
	float sx = px.x - (rs.y - px.y) * k;
	return sx >= 0.0 && sx <= rs.x;
}
"""


## 斜切封面图（PRISM .ch-card-inner 的反向斜切 + 平行四边形裁剪）
##
## Godot 里 StyleBoxFlat.skew 只斜切背景本身，不会带动子节点；
## TextureRect 也没有 skew 属性。因此用 ColorRect + 着色器：
## 按「局部像素 → 反向水平偏移 → cover 适配」采样纹理，
## 让图像严丝合缝地填满斜切平行四边形，且保持画面不被拉伸。
##
## `zoom` 是冗余系数：斜切会在左右各多出 h*k 的采样需求，
## 放大一点换取不留边（默认 1.35 足够 190px 高的卡片）。
##
## 用法：把返回的 ColorRect 追加为斜切 PanelContainer/Button 的子节点即可。
static func skew_cover_image(parent: Control, tex: Texture2D, size: Vector2,
		zoom: float = 1.35, k: float = Palette.SKEW, shift: Vector2 = Vector2.ZERO) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = Vector2.ZERO
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex == null:
		r.color = Palette.PANEL_SOLID
		parent.add_child(r)
		return r
	var mat := ShaderMaterial.new()
	mat.shader = _shader(SKEW_MASK_GLSL + """
uniform sampler2D tex : filter_linear, repeat_disable;
uniform vec2 rect_size = vec2(300.0, 190.0);
uniform vec2 tex_size = vec2(1280.0, 720.0);
uniform float k = 0.2126;
uniform float zoom = 1.35;
uniform vec2 shift = vec2(0.0);
void fragment() {
	vec2 px = UV * rect_size;
	if (!in_skew(px, rect_size, k)) { discard; }
	vec2 sp = vec2(px.x - (rect_size.y - px.y) * k, px.y);
	float s = max(rect_size.x / tex_size.x, rect_size.y / tex_size.y) * zoom;
	vec2 fit = tex_size * s;
	vec2 off = (fit - rect_size) * 0.5;
	vec2 uv = (sp + off) / fit + shift;
	COLOR = texture(tex, clamp(uv, vec2(0.0), vec2(1.0)));
}
""", "skewcover_mask")
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("tex_size", Vector2(tex.get_width(), tex.get_height()))
	mat.set_shader_parameter("k", k)
	mat.set_shader_parameter("zoom", zoom)
	mat.set_shader_parameter("shift", shift)
	r.material = mat
	parent.add_child(r)
	return r


## 斜切平行四边形纯色块（用着色器画，不会露出直角）
##
## 用来做锁定遮罩、卡片底色等「必须严丝合缝」的填充。
static func skew_solid(parent: Control, size: Vector2, col: Color,
		k: float = Palette.SKEW) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = Vector2.ZERO
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _shader(SKEW_MASK_GLSL + """
uniform vec4 fill_color : source_color = vec4(0.02, 0.03, 0.05, 0.8);
uniform vec2 rect_size = vec2(300.0, 190.0);
uniform float k = 0.2126;
void fragment() {
	if (!in_skew(UV * rect_size, rect_size, k)) { discard; }
	COLOR = fill_color;
}
""", "skewsolid")
	mat.set_shader_parameter("fill_color", col)
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("k", k)
	r.material = mat
	parent.add_child(r)
	return r


## 竖直渐变遮罩（PRISM 的 .ch-card-shade / 底部压暗），自动做斜切裁剪
##
## stops：顶部透明度 → 中部 → 底部不透明度。
static func shade_overlay(parent: Control, size: Vector2, bottom: Color,
		top_a: float = 0.03, mid_at: float = 0.30, mid_a: float = 0.05,
		k: float = Palette.SKEW) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _shader(SKEW_MASK_GLSL + """
uniform vec4 shade_color : source_color = vec4(0.02, 0.03, 0.04, 1.0);
uniform vec2 rect_size = vec2(300.0, 190.0);
uniform float k = 0.2126;
uniform float top_a = 0.04;
uniform float mid_at = 0.30;
uniform float mid_a = 0.06;
uniform float bot_a = 0.92;
void fragment() {
	if (!in_skew(UV * rect_size, rect_size, k)) { discard; }
	float a;
	if (UV.y > mid_at) {
		a = mix(mid_a, bot_a, (UV.y - mid_at) / max(1.0 - mid_at, 0.001));
	} else {
		a = mix(top_a, mid_a, UV.y / max(mid_at, 0.001));
	}
	COLOR = vec4(shade_color.rgb, a);
}
""", "shade_mask")
	mat.set_shader_parameter("shade_color", bottom)
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("k", k)
	mat.set_shader_parameter("top_a", top_a)
	mat.set_shader_parameter("mid_at", mid_at)
	mat.set_shader_parameter("mid_a", mid_a)
	r.material = mat
	parent.add_child(r)
	return r


## 扫描线（PRISM 的 .scanlines，极淡的 CRT 感）
static func add_scanlines(parent: Control, opacity: float = 0.022) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _shader("""
shader_type canvas_item;
uniform float opacity : hint_range(0.0, 1.0) = 0.02;
void fragment() {
	float p = fract(SCREEN_UV.y * 180.0);
	float line = p < 0.25 ? 1.0 : 0.0;
	COLOR = vec4(1.0, 1.0, 1.0, line * opacity);
}
""", "scan")
	mat.set_shader_parameter("opacity", opacity)
	r.material = mat
	parent.add_child(r)
	return r


# ===================== 文字部件 =====================

## 空心描边巨字（PRISM 的 .home-giant-word / .res-bg-word）
static func giant_word(text: String, size: int, outline: int = 2,
		col: Color = Color(1, 1, 1, 0.065), _italic: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", italic_tracked())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0))
	l.add_theme_color_override("font_outline_color", col)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 技术标签（大写 + 宽字距 + 弱色）
static func tech_label(text: String, size: int = 12, col: Color = Palette.MUTED) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", tracked(3))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 标题（PRISM 的 h2 风格；v0.3 起直立不倾斜）
static func italic_title(text: String, size: int = 34, col: Color = Palette.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", base_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 带青色辉光的文字
static func glow(label: Label, col: Color, size: int = 12) -> Label:
	label.add_theme_color_override("font_shadow_color", Color(col.r, col.g, col.b, 0.55))
	label.add_theme_constant_override("shadow_outline_size", size)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	return label


# ===================== 按钮 =====================

enum Btn { SOLID, GHOST, PRIMARY }

## PRISM .slant-btn 系列按钮。原生 Button + 斜切 StyleBoxFlat（形状斜切，
## 文字保持直立），因此焦点环、键盘操作、无障碍全部保留。
static func slant_button(text: String, accent: Color = Palette.CYAN, mode := Btn.SOLID,
		min_size := Vector2(180, 50), font_size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", font_size)
	slant_button_style(b, accent, mode)

	b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
	b.pressed.connect(func(): Sfx.play_ui("ui_confirm"))
	attach_tap_punch(b)
	return b


## 点击脉冲（点击动效）：按下瞬间缩到 0.94 再弹回 1.0。
## 用 Tween 而不是 modulate 淡入淡出 —— 后者会整块变暗，观感发飘。
static func attach_tap_punch(b: Button) -> void:
	if b.has_meta("tap_punch"):
		return
	b.set_meta("tap_punch", true)
	b.button_down.connect(func():
		if b.has_meta("_punch") and (b.get_meta("_punch") as Tween) and (b.get_meta("_punch") as Tween).is_valid():
			(b.get_meta("_punch") as Tween).kill()
		b.pivot_offset = b.size * 0.5
		var t1 := b.create_tween()
		t1.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t1.tween_property(b, "scale", Vector2(0.94, 0.94), 0.07)
		b.set_meta("_punch", t1))
	b.button_up.connect(func():
		b.pivot_offset = b.size * 0.5
		var t2 := b.create_tween()
		t2.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t2.tween_property(b, "scale", Vector2(1.0, 1.0), 0.20)
		b.set_meta("_punch", t2))


## 给「已存在的 Button」套上 PRISM 斜切按钮皮肤（尺寸/回调由调用方接管）。
static func slant_button_style(b: Button, accent: Color = Palette.CYAN,
		mode := Btn.SOLID) -> void:
	b.add_theme_font_override("font", base_font())
	b.add_theme_constant_override("outline_size", 0)
	attach_tap_punch(b)

	match mode:
		Btn.PRIMARY:
			# 实心亮底 + 深色字
			b.add_theme_color_override("font_color", Color(0.016, 0.063, 0.078))
			b.add_theme_color_override("font_hover_color", Color(0.016, 0.063, 0.078))
			b.add_theme_color_override("font_pressed_color", Color(0.016, 0.063, 0.078))
			b.add_theme_stylebox_override("normal", _btn_style(accent, accent, 0))
			b.add_theme_stylebox_override("hover", _btn_style(Palette.WHITE, Palette.WHITE, 0))
			b.add_theme_stylebox_override("pressed", _btn_style(accent.darkened(0.25), accent, 0))
			b.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0), accent, 2))
		Btn.SOLID:
			# 亮白实心（PRISM .slant-btn 默认）
			b.add_theme_color_override("font_color", Color(0.027, 0.039, 0.063))
			b.add_theme_color_override("font_hover_color", Color(0.016, 0.063, 0.078))
			b.add_theme_color_override("font_pressed_color", Color(0.016, 0.063, 0.078))
			b.add_theme_stylebox_override("normal", _btn_style(Palette.WHITE, Palette.WHITE, 0))
			b.add_theme_stylebox_override("hover", _btn_style(accent, accent, 0))
			b.add_theme_stylebox_override("pressed", _btn_style(Palette.PINK_HOT, Palette.PINK_HOT, 0))
			b.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0), accent, 2))
		_:
			# 幽灵（描边）
			b.add_theme_color_override("font_color", Palette.WHITE)
			b.add_theme_color_override("font_hover_color", accent)
			b.add_theme_color_override("font_pressed_color", accent)
			b.add_theme_stylebox_override("normal", _btn_style(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.22), 1))
			b.add_theme_stylebox_override("hover", _btn_style(Color(accent.r, accent.g, accent.b, 0.10), accent, 1))
			b.add_theme_stylebox_override("pressed", _btn_style(Color(accent.r, accent.g, accent.b, 0.22), accent, 1))
			b.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0), accent, 2))


static func _btn_style(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	# 斜切后内容框会整体偏移，补偿一半避免文字明显偏左
	var off := 50.0 * Palette.SKEW * 0.5
	sb.content_margin_left = 24.0 + off
	sb.content_margin_right = 24.0 + off
	sb.content_margin_top = 11.0
	sb.content_margin_bottom = 11.0
	sb.set_corner_radius_all(0)
	sb.set_border_width_all(max(border_w, 1))
	if border_w == 0:
		sb.border_color = bg
	sb.skew = Vector2(Palette.SKEW, 0.0)
	return sb


## 小号方框图标按钮（PRISM .icon-btn）
static func icon_button(text: String, min_size := Vector2(46, 46)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Palette.WHITE)
	b.add_theme_color_override("font_hover_color", Palette.CYAN)
	b.add_theme_color_override("font_pressed_color", Palette.CYAN)
	var n := _btn_style(Color(0.039, 0.055, 0.086, 0.65), Palette.LINE, 1)
	n.content_margin_left = 10.0
	n.content_margin_right = 10.0
	n.content_margin_top = 8.0
	n.content_margin_bottom = 8.0
	var h := _btn_style(Color(Palette.CYAN.r, Palette.CYAN.g, Palette.CYAN.b, 0.10), Palette.CYAN, 1)
	h.content_margin_left = 10.0
	h.content_margin_right = 10.0
	h.content_margin_top = 8.0
	h.content_margin_bottom = 8.0
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.039, 0.055, 0.086, 0.3), Palette.LINE_SOFT, 1))
	b.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0), Palette.CYAN, 2))
	b.focus_entered.connect(func(): Sfx.play_ui("ui_move"))
	attach_tap_punch(b)
	return b


# ===================== 容器 =====================

## 新建 Control（PRISM 全用绝对定位，不用自动布局，避免容器把斜切/巨字撑变形）
static func box(x: float, y: float, w: float, h: float, mouse_block: bool = false) -> Control:
	var c := Control.new()
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE if not mouse_block else Control.MOUSE_FILTER_STOP
	return c


## 锚定视口的容器（按渲染分辨率给出比例矩形）
static func anchor_box(rect: Rect2, mouse_block: bool = false) -> Control:
	var c := Control.new()
	c.anchor_left = rect.position.x
	c.anchor_top = rect.position.y
	c.anchor_right = rect.position.x + rect.size.x
	c.anchor_bottom = rect.position.y + rect.size.y
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE if not mouse_block else Control.MOUSE_FILTER_STOP
	return c


## 纯色块
static func rect(x: float, y: float, w: float, h: float, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## 发丝分隔线
static func hairline(x: float, y: float, w: float, col: Color = Palette.LINE) -> ColorRect:
	return rect(x, y, w, 1.0, col)


## 色标小方块（PRISM 图例里的 i 元素）
static func legend_dot(x: float, y: float, col: Color, size: float = 9.0) -> ColorRect:
	return rect(x, y, size, size, col)


## 给 ScrollContainer 的滚轮事件打穿（避免嵌套时抢滚轮）
static func fix_scroll(sc: ScrollContainer) -> ScrollContainer:
	sc.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				var vp := sc.get_viewport()
				if vp:
					vp.set_input_as_handled())
	return sc


## 逐节点应用标题字体（递归，用于不想手写每一层的场景）。v0.3 起为直立。
static func apply_italic(node: Node, _amount: float = 0.24) -> void:
	if node is Label:
		(node as Label).add_theme_font_override("font", base_font())
	for c in node.get_children():
		apply_italic(c, _amount)


## 圆形边框（环形装饰，用 line 拼）
static func ring_arc(center: Vector2, radius: float, col: Color, dash: float, gap: float,
		width: float = 2.0) -> Array:
	var segs := []
	var step := 0.6 / radius
	var ang := 0.0
	while ang < TAU:
		var a0 := ang
		var a1 := minf(ang + dash / radius, TAU)
		var pts := PackedVector2Array()
		var n := maxi(2, int((a1 - a0) / step))
		for i in range(n + 1):
			var a := a0 + (a1 - a0) * float(i) / float(n)
			pts.append(center + Vector2(cos(a), sin(a)) * radius)
		segs.append(pts)
		ang = a1 + gap / radius
	return segs


## 旋转几何光环：多圈不同半径的虚线环，随时间自转。
##
## 主页右侧立绘背后那组"旋转几何光环"就是它 —— 单个 Control 自绘，
## 不占额外节点、不依赖贴图；各圈半径 / 线宽 / 转速 / 方向都可调。
##
## 用法：`var h := PrismUI.GeoHalo.new(); h.add_to(parent, Rect2(...))`
class GeoHalo:
	extends Control

	var accent := Palette.CYAN
	var accent2 := Palette.PINK_HOT
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r0 := minf(size.x, size.y) * 0.5
		# 四圈：半径 / 虚线长 / 间隙 / 线宽 / 转速 / 方向
		var rings := [
			[1.00, 0.22, 0.10, 1.6, 0.22, 1.0, accent],
			[0.86, 0.34, 0.14, 2.2, -0.16, -1.0, accent],
			[0.71, 0.10, 0.06, 2.8, 0.30, 1.0, accent2],
			[0.58, 0.42, 0.32, 1.2, -0.40, -1.0, accent],
		]
		for rg in rings:
			var radius: float = r0 * float(rg[0])
			var dashl: float = radius * float(rg[1])
			var gap: float = radius * float(rg[2])
			var w: float = float(rg[3])
			var spd: float = float(rg[4])
			var col: Color = rg[6]
			var alpha := 0.30
			col.a = alpha
			_draw_dashed_circle(c, radius, col, dashl, gap, w, t * spd)

	# 十字准星 + 中心小环：让光环有"测量仪"的机械感
	func _draw_dashed_circle(c: Vector2, radius: float, col: Color, dashl: float,
			gap: float, w: float, phase: float) -> void:
		var circ := TAU * radius
		var unit := dashl + gap
		var n := maxi(3, int(circ / unit))
		for i in range(n):
			var a0 := phase + TAU * float(i) / float(n)
			var a1 := a0 + dashl / radius
			var seg := PackedVector2Array()
			var steps := maxi(3, int((a1 - a0) / (0.14 / radius) + 1))
			for s in range(steps + 1):
				var a := a0 + (a1 - a0) * float(s) / float(steps)
				seg.append(c + Vector2(cos(a), sin(a)) * radius)
			draw_polyline(seg, col, w, true)
