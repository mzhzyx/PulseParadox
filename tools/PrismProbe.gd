extends Control
## PRISM 渲染技法探针：一次性验证 4 种关键手法在 gl_compatibility 下是否可用
##
## 用法: godot --path . res://tools/PrismProbe.tscn
## 输出: res://shot_probe.png
##
## 待验证：
##   1. StyleBoxFlat.skew 是否真能斜切（含描边）→ 决定所有斜切卡片/按钮的实现方式
##   2. FontVariation.variation_transform 是否真能切变字形 → 决定「斜体巨字」的实现方式
##   3. 透明填充 + font_outline_size → 空心描边巨字
##   4. 着色器按 UV.y 上色 → 渐变文字（评级字）

const W := 1280
const H := 720

var _vp: SubViewport
var _frames := 0

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	var bg := ColorRect.new()
	bg.color = Palette.BG0
	bg.size = Vector2(W, H)
	_vp.add_child(bg)

	_probe_stylebox_skew()
	_probe_font_shear()
	_probe_outline_text()
	_probe_gradient_text()
	_probe_polygon_skew()

func _label(text: String, x: float, y: float, size: int = 14, col: Color = Palette.MUTED) -> void:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	_vp.add_child(l)

# ---- 1. StyleBoxFlat.skew ----
func _probe_stylebox_skew() -> void:
	_label("1. StyleBoxFlat.skew = Vector2(0.2126, 0)", 30, 20)

	var p := PanelContainer.new()
	p.position = Vector2(40, 46)
	p.size = Vector2(200, 60)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.34, 0.95, 1.0, 0.35)
	sb.border_color = Palette.CYAN
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(0)
	sb.skew = Vector2(0.2126, 0)
	p.add_theme_stylebox_override("panel", sb)
	var inner := Label.new()
	inner.text = "skewed"
	inner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_theme_color_override("font_color", Palette.WHITE)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(inner)
	_vp.add_child(p)

	# 负值对照：确认符号方向
	var p2 := PanelContainer.new()
	p2.position = Vector2(270, 46)
	p2.size = Vector2(200, 60)
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(1.0, 0.31, 0.64, 0.35)
	sb2.border_color = Palette.PINK_HOT
	sb2.set_border_width_all(2)
	sb2.skew = Vector2(-0.2126, 0)
	p2.add_theme_stylebox_override("panel", sb2)
	_vp.add_child(p2)

# ---- 2. FontVariation 切变（斜体） ----
func _probe_font_shear() -> void:
	_label("2. FontVariation.variation_transform 切变 (右应为斜体, 左为正体)", 30, 125)

	var base: Font = load("res://assets/fonts/SourceHanSansCN-Subset.otf")

	var l1 := Label.new()
	l1.text = "RESONANCE 共鸣层"
	l1.position = Vector2(40, 150)
	l1.add_theme_font_override("font", base)
	l1.add_theme_font_size_override("font_size", 34)
	l1.add_theme_color_override("font_color", Palette.WHITE)
	_vp.add_child(l1)

	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.24, 1.0), Vector2.ZERO)

	var l2 := Label.new()
	l2.text = "RESONANCE 共鸣层"
	l2.position = Vector2(40, 194)
	l2.add_theme_font_override("font", fv)
	l2.add_theme_font_size_override("font_size", 34)
	l2.add_theme_color_override("font_color", Palette.CYAN)
	_vp.add_child(l2)

# ---- 3. 空心描边巨字 ----
func _probe_outline_text() -> void:
	_label("3. font_color 透明 + font_outline_size → 空心描边巨字", 30, 250)

	var l := Label.new()
	l.text = "PRISM"
	l.position = Vector2(40, 272)
	l.add_theme_font_override("font", load("res://assets/fonts/SourceHanSansCN-Subset.otf"))
	l.add_theme_font_size_override("font_size", 90)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0))
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.30))
	l.add_theme_constant_override("outline_size", 3)
	_vp.add_child(l)

# ---- 4. 渐变文字 ----
func _probe_gradient_text() -> void:
	_label("4. 着色器按 UV.y 上色 → 渐变文字", 30, 400)

	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec4 top_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 bot_color : source_color = vec4(0.34, 0.95, 1.0, 1.0);
void fragment() {
	float a = COLOR.a;
	COLOR = vec4(mix(bot_color.rgb, top_color.rgb, UV.y), a);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("top_color", Color(1, 1, 1))
	mat.set_shader_parameter("bot_color", Palette.CYAN)

	var l := Label.new()
	l.text = "SS"
	l.position = Vector2(40, 420)
	l.add_theme_font_override("font", load("res://assets/fonts/SourceHanSansCN-Subset.otf"))
	l.add_theme_font_size_override("font_size", 150)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.material = mat
	_vp.add_child(l)

# ---- 5. 手绘平行四边形（对照组） ----
func _probe_polygon_skew() -> void:
	_label("5. draw_colored_polygon 手绘平行四边形（对照组，应与 1 一致）", 700, 20)

	var c := Control.new()
	c.position = Vector2(700, 46)
	c.size = Vector2(200, 60)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var pts := _skew_quad(Rect2(Vector2.ZERO, c.size), 0.2126)
		c.draw_colored_polygon(pts, Color(0.34, 0.95, 1.0, 0.35))
		var closed := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		c.draw_polyline(closed, Palette.CYAN, 2.0, true))
	_vp.add_child(c)

func _skew_quad(r: Rect2, k: float) -> PackedVector2Array:
	var off := r.size.y * k
	return PackedVector2Array([
		Vector2(r.position.x + off, r.position.y),
		Vector2(r.position.x + r.size.x + off, r.position.y),
		Vector2(r.position.x + r.size.x, r.position.y + r.size.y),
		Vector2(r.position.x, r.position.y + r.size.y),
	])

func _process(_d: float) -> void:
	_frames += 1
	if _frames < 30:
		return
	_capture()

func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.save_png("res://shot_probe.png")
	print("✓ probe saved")
	get_tree().quit()
