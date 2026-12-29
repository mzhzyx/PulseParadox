class_name StoryPlayer
extends Control
## 剧情播放器：漫画分镜 + 无框科技体台词
##
## 交互：
##  - 点击/触摸屏幕推进
##  - 打字机逐字显示，可点击跳过到完整文本
##  - 背景做 Ken Burns 缓动（缓慢推近），角色做进出场位移
##
## 视觉（v0.3 改版）：
##  - **取消所有对话框/名字牌**：台词用科技体（思源黑体子集）直接打在立绘上。
##  - 文字带墨色描边 + 轻微投影，保证在浅色立绘与深色场景图上都清晰可读。
##  - 说话者名单独挂在台词左上角，无底无框，仅一支小笔触。
##  - 未发言角色降低亮度并轻微退后，突出当前说话者。
##
## 字体说明：原先用的马善政楷书（手写体）被用户判定「不符合科技感风格」，
## v0.3 起统一改用与全 UI 一致的思源黑体子集，且不倾斜。

signal finished

const TYPE_SPEED := 42.0        # 每秒字符数
const BG_ZOOM := 0.14           # 背景推近幅度
## 剧情台词字体：与全 UI 一致的科技体（直立、无衬线）
const TECH_FONT := "res://assets/fonts/SourceHanSansCN-Subset.otf"

## 台词区（归一化视口坐标，横屏布局：文字压在立绘下三分之一处）
const TEXT_LEFT := 0.055
const TEXT_RIGHT := 0.945
const TEXT_TOP := 0.60
const TEXT_BOTTOM := 0.94
## 旁白行（居中偏上，压住场景）
const NAR_TOP := 0.14
const NAR_BOTTOM := 0.42

var nodes: Array = []
var _idx := -1
var _line_idx := 0
var _bg_rect: TextureRect
var _char_layer: Control
var _name_label: Label
var _line_label: Label
var _narration_label: Label
var _advance_hint: Label
var _scrim: ColorRect

var _tech_font: FontFile
var _type_t := 0.0
var _full_text := ""
var _typing := false
var _beat_timer := 0.0
var _bg_tween: Tween
var _char_nodes: Dictionary = {}   # id -> {node, scale}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_tech_font()
	_build_ui()
	mouse_filter = Control.MOUSE_FILTER_STOP


## 科技体：项目子集，缺失则回退主题字体（不崩）
func _load_tech_font() -> void:
	if ResourceLoader.exists(TECH_FONT):
		var res: Resource = ResourceLoader.load(TECH_FONT)
		if res is FontFile:
			_tech_font = res


func _font() -> Font:
	if _tech_font != null:
		return _tech_font
	var th := ThemeDB.get_project_theme()
	if th != null and th.default_font != null:
		return th.default_font
	return ThemeDB.fallback_font


func _build_ui() -> void:
	# 背景
	_bg_rect = TextureRect.new()
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.modulate = Color(1, 1, 1, 0)
	add_child(_bg_rect)

	# 暗角层：把场景压暗，让浅色立绘与手写文字跳出来
	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.color = Color(Palette.PAPER_DEEP.r, Palette.PAPER_DEEP.g, Palette.PAPER_DEEP.b, 0.30)
	add_child(_scrim)

	# 角色层
	_char_layer = Control.new()
	_char_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_char_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_char_layer)

	# —— 旁白：无框，居中，手写体，带墨描边 ——
	_narration_label = Label.new()
	_narration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration_label.add_theme_font_override("font", _font())
	_narration_label.add_theme_font_size_override("font_size", 46)
	_narration_label.add_theme_color_override("font_color", Palette.TEXT)
	_narration_label.add_theme_color_override("font_outline_color", Palette.PAPER_DEEP)
	_narration_label.add_theme_constant_override("outline_size", 10)
	_narration_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_narration_label.add_theme_constant_override("shadow_offset_x", 0)
	_narration_label.add_theme_constant_override("shadow_offset_y", 3)
	_narration_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_narration_label, TEXT_LEFT, TEXT_RIGHT, NAR_TOP, NAR_BOTTOM, 0, 0, 0, 0)
	add_child(_narration_label)

	# —— 说话者名：无底无框，小字号，挂在台词区左上 ——
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", _font())
	_name_label.add_theme_font_size_override("font_size", 34)
	_name_label.add_theme_color_override("font_color", Palette.TEAL)
	_name_label.add_theme_color_override("font_outline_color", Palette.PAPER_DEEP)
	_name_label.add_theme_constant_override("outline_size", 8)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_name_label, TEXT_LEFT, 0.62, TEXT_TOP, TEXT_TOP, 0, -52, 0, -8)
	add_child(_name_label)

	# —— 台词：无框，直接叠在立绘上 ——
	_line_label = Label.new()
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_line_label.add_theme_font_override("font", _font())
	_line_label.add_theme_font_size_override("font_size", 42)
	_line_label.add_theme_color_override("font_color", Palette.TEXT)
	_line_label.add_theme_color_override("font_outline_color", Palette.PAPER_DEEP)
	_line_label.add_theme_constant_override("outline_size", 12)
	_line_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.60))
	_line_label.add_theme_constant_override("shadow_offset_x", 0)
	_line_label.add_theme_constant_override("shadow_offset_y", 3)
	_line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_line_label, TEXT_LEFT, TEXT_RIGHT, TEXT_TOP, TEXT_BOTTOM, 0, 0, 0, 0)
	add_child(_line_label)

	# 推进提示
	_advance_hint = Label.new()
	_advance_hint.text = "▼"
	_advance_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_advance_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_advance_hint.add_theme_font_override("font", _font())
	_advance_hint.add_theme_font_size_override("font_size", 28)
	_advance_hint.add_theme_color_override("font_color", Palette.TEAL)
	_advance_hint.add_theme_color_override("font_outline_color", Palette.PAPER_DEEP)
	_advance_hint.add_theme_constant_override("outline_size", 6)
	_advance_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_advance_hint, 0.78, TEXT_RIGHT, TEXT_TOP, TEXT_BOTTOM, 0, 0, 0, 0)
	add_child(_advance_hint)


## 显式设置锚点与偏移
## 注意：set_anchors_preset 默认 keep_offsets=false，会把偏移按当前（尚未布局的）
## 尺寸烘焙进去，导致面板塌成 0 宽。这里锚点与偏移都写死。
func _place(c: Control, al: float, ar: float, at: float, ab: float,
		ol: float, ot: float, orb: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_right = ar
	c.anchor_top = at
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orb
	c.offset_bottom = ob


func load_chapter(chapter_id: String) -> void:
	nodes = StoryData.chapter_nodes(chapter_id)
	_idx = -1
	_next_node()


func _next_node() -> void:
	_idx += 1
	if _idx >= nodes.size():
		finished.emit()
		return
	var n: Dictionary = nodes[_idx]
	_line_idx = 0

	# 背景
	var bg_path: String = StoryData.BACKGROUNDS.get(n.get("bg", "city"), "")
	if bg_path and ResourceLoader.exists(bg_path):
		var tex: Texture2D = ResourceLoader.load(bg_path)
		_bg_rect.texture = tex
		_bg_rect.scale = Vector2(1.0, 1.0)
		_bg_rect.pivot_offset = _bg_rect.size * 0.5
		if _bg_tween and _bg_tween.is_valid():
			_bg_tween.kill()
		_bg_tween = create_tween()
		_bg_tween.tween_property(_bg_rect, "scale", Vector2(1.0 + BG_ZOOM, 1.0 + BG_ZOOM), 6.0)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_bg_rect.modulate = Color(1, 1, 1, 0)
		create_tween().tween_property(_bg_rect, "modulate", Color(1, 1, 1, 1), 0.14)

	# 角色
	_setup_characters(n.get("chars", []))

	# 文案区复位
	_narration_label.visible = false
	_name_label.visible = false
	_line_label.visible = false
	_advance_hint.visible = false
	_typing = false
	_full_text = ""
	_line_label.text = ""

	# 有旁白就先显示旁白
	var nar: String = str(n.get("narration", ""))
	if nar != "":
		_narration_label.visible = true
		_narration_label.text = nar
		_narration_label.modulate = Color(1, 1, 1, 0)
		create_tween().tween_property(_narration_label, "modulate", Color(1, 1, 1, 1), 0.13)
		return

	# 有台词
	var lines: Array = n.get("lines", [])
	if lines.size() > 0:
		_show_line(lines[0])
	else:
		_advance_hint.visible = true


func _setup_characters(chars: Array) -> void:
	# 移除旧角色
	for id in _char_nodes.keys():
		var info: Dictionary = _char_nodes[id]
		var node: Control = info["node"]
		if is_instance_valid(node):
			node.queue_free()
	_char_nodes.clear()

	var vp := get_viewport_rect().size
	for c in chars:
		var cid: String = str(c.get("id", ""))
		var meta: Dictionary = StoryData.CHARACTERS.get(cid, {})
		var art_path: String = str(meta.get("art", ""))
		if art_path == "" or not ResourceLoader.exists(art_path):
			continue
		var tex: Texture2D = ResourceLoader.load(art_path)
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE

		# 横屏：立绘本就比竖屏矮，按视口高度比例定尺寸，底部略微出血
		var draw_h: float = float(c.get("height", vp.y * 0.86))
		# 横屏视口高度只有 720，保守上限防止立绘过高顶到画面外
		draw_h = minf(draw_h, vp.y * 1.02)
		var scale: float = float(c.get("scale", 1.0))
		var tex_ratio := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var w := draw_h * tex_ratio
		tr.size = Vector2(w, draw_h)
		tr.custom_minimum_size = Vector2(w, draw_h)

		# 站位：以角色中心为基准，左右不越界
		var cx: float = float(c.get("pos", 0.5)) * vp.x
		var x := clampf(cx - w * 0.5, -w * 0.30, vp.x - w * 0.70)
		# 底部略低于屏幕下沿，让立绘"站"在画面里而不是浮着
		tr.position = Vector2(x, vp.y - draw_h + vp.y * 0.06)

		_char_layer.add_child(tr)
		tr.scale = Vector2(scale, scale)

		# 入场：淡入 + 从下方小幅上浮
		tr.modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(tr, "modulate", Color(1, 1, 1, 1), 0.12)
		tw.tween_property(tr, "position:y", tr.position.y - 26.0, 0.45)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		_char_nodes[cid] = {"node": tr, "scale": scale}


func _show_line(line: Dictionary) -> void:
	var who: String = str(line.get("who", ""))
	var text: String = str(line.get("text", ""))
	var meta: Dictionary = StoryData.CHARACTERS.get(who, {})

	_narration_label.visible = false
	_line_label.visible = true

	# 无名旁白（who 为空）不显示名字
	var name_color := Color.from_string(str(meta.get("color", "#42D6EA")), Palette.TEAL)
	if who != "" and meta.size() > 0:
		_name_label.visible = true
		_name_label.text = str(meta.get("name", who))
		_name_label.add_theme_color_override("font_color", name_color)
	else:
		_name_label.visible = false

	_line_label.text = ""
	_full_text = text
	_type_t = 0.0
	_typing = true
	_advance_hint.visible = false

	# 台词淡入（无滑框，纯文字渐显）
	_line_label.modulate = Color(1, 1, 1, 0)
	create_tween().tween_property(_line_label, "modulate", Color(1, 1, 1, 1), 0.10)

	# 说话者高亮 / 其他人压暗退后
	for id in _char_nodes.keys():
		var info: Dictionary = _char_nodes[id]
		var node: Control = info["node"]
		if not is_instance_valid(node):
			continue
		var base_scale: float = float(info.get("scale", 1.0))
		var tw := create_tween()
		tw.set_parallel(true)
		if id == who:
			node.modulate = Color(1, 1, 1, 1)
			node.z_index = 2
			tw.tween_property(node, "modulate", Color(1, 1, 1, 1), 0.12)
			tw.tween_property(node, "scale", Vector2(base_scale, base_scale), 0.14)
		else:
			node.z_index = 1
			tw.tween_property(node, "modulate", Color(0.55, 0.58, 0.64, 1), 0.28)
			tw.tween_property(node, "scale", Vector2(base_scale * 0.96, base_scale * 0.96), 0.28)


func _process(delta: float) -> void:
	# 打字机
	if _typing:
		_type_t += delta * TYPE_SPEED
		var n := int(_type_t)
		if n >= _full_text.length():
			_line_label.text = _full_text
			_typing = false
			_advance_hint.visible = true
		else:
			_line_label.text = _full_text.substr(0, n)

	# 打字机音效
	if _typing and randf() < 0.25:
		Sfx.play("tap", randf_range(1.4, 1.7), -12.0)

	# beat 停顿
	if _beat_timer > 0.0:
		_beat_timer -= delta
		if _beat_timer <= 0.0:
			_advance_hint.visible = true

	# 提示闪烁
	if _advance_hint.visible:
		_advance_hint.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 300.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_advance()
	elif event is InputEventMouseButton and event.pressed:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_advance()
			get_viewport().set_input_as_handled()


func _advance() -> void:
	# 打字中 → 立即显示完整
	if _typing:
		_type_t = _full_text.length()
		_line_label.text = _full_text
		_typing = false
		_advance_hint.visible = true
		return

	# 旁白阶段
	if _narration_label.visible and not _line_label.visible:
		_narration_label.visible = false
		var n: Dictionary = nodes[_idx]
		var lines: Array = n.get("lines", [])
		if lines.size() > 0:
			_show_line(lines[0])
			_line_idx = 1
		else:
			_advance_hint.visible = true
		return

	# 对话推进
	var n2: Dictionary = nodes[_idx]
	var lines2: Array = n2.get("lines", [])
	if _line_idx < lines2.size():
		var line: Dictionary = lines2[_line_idx]
		_show_line(line)
		_line_idx += 1
		# beat 停顿
		var b: int = int(line.get("beat", 0))
		if b > 0:
			_beat_timer = b / 1000.0
	else:
		_next_node()
