class_name StoryPlayer
extends Control
## 剧情播放器：漫画分镜 + 角色对话 + 打字机效果
##
## 交互：
##  - 点击/触摸屏幕推进
##  - 打字机逐字显示，可点击跳过到完整文本
##  - 背景做 Ken Burns 缓动（缓慢推近），角色做进出场位移

signal finished

const TYPE_SPEED := 42.0        # 每秒字符数
const BG_ZOOM := 0.14           # 背景推近幅度

var nodes: Array = []
var _idx := -1
var _line_idx := 0
var _nodes: Array[Control] = []
var _bg_rect: TextureRect
var _char_layer: Control
var _name_box: PanelContainer
var _name_label: Label
var _dialog_box: PanelContainer
var _dialog_label: Label
var _narration_label: Label
var _narration_panel: PanelContainer
var _advance_hint: Label

var _type_t := 0.0
var _full_text := ""
var _typing := false
var _beat_timer := 0.0
var _pending_beat := 0
var _bg_tween: Tween
var _char_nodes: Dictionary = {}   # id -> {node, target_pos, target_scale}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	mouse_filter = Control.MOUSE_FILTER_STOP


func _build_ui() -> void:
	# 背景
	_bg_rect = TextureRect.new()
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.modulate = Color(0, 0, 0, 0)
	add_child(_bg_rect)

	# 纸面柔化层（把插画压进浅色纸调）
	var overlay := ColorRect.new()
	overlay.color = Color(0.949, 0.929, 0.886, 0.22)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# 角色层
	_char_layer = Control.new()
	_char_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_char_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_char_layer)

	# 旁白框
	_narration_panel = PanelContainer.new()
	_place(_narration_panel, 0.08, 0.92, 0.0, 0.0, 0.0, 90.0, 0.0, 260.0)
	_narration_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_panel.add_theme_stylebox_override("panel",
		Palette.card_style(Color(0.984, 0.969, 0.937, 0.93), Palette.INK, 3, 4))
	add_child(_narration_panel)

	_narration_label = Label.new()
	_narration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration_label.add_theme_font_size_override("font_size", 22)
	_narration_label.add_theme_color_override("font_color", Palette.TEXT)
	_narration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_panel.add_child(_narration_label)

	# 名字牌
	_name_box = PanelContainer.new()
	_place(_name_box, 0.06, 0.42, 1.0, 1.0, 0.0, -420.0, 0.0, -370.0)
	_name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_box.visible = false
	_name_box.add_theme_stylebox_override("panel",
		Palette.card_style(Color(0.949, 0.929, 0.886, 0.97), Palette.INK, 3, 3))
	add_child(_name_box)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_box.add_child(_name_label)

	# 对话框
	_dialog_box = PanelContainer.new()
	_place(_dialog_box, 0.04, 0.96, 1.0, 1.0, 0.0, -330.0, 0.0, -70.0)
	_dialog_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog_box.add_theme_stylebox_override("panel",
		Palette.card_style(Color(0.984, 0.969, 0.937, 0.96), Palette.INK, 3, 5))
	add_child(_dialog_box)

	_dialog_label = Label.new()
	_dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_label.add_theme_font_size_override("font_size", 24)
	_dialog_label.add_theme_color_override("font_color", Palette.TEXT)
	_dialog_box.add_child(_dialog_label)

	# 推进提示
	_advance_hint = Label.new()
	_advance_hint.text = "▼ 点击继续"
	_place(_advance_hint, 0.6, 0.96, 1.0, 1.0, 0.0, -100.0, 0.0, -76.0)
	_advance_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_advance_hint.add_theme_font_size_override("font_size", 18)
	_advance_hint.add_theme_color_override("font_color", Palette.INK_SOFT)
	_advance_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_advance_hint)


## 显式设置锚点与偏移
## 注意：set_anchors_preset 默认 keep_offsets=false，会把偏移按当前（尚未布局的）
## 尺寸烘焙进去，导致面板塌成 0 宽。这里锚点与偏移都写死。
## 参数：锚点左/右/上/下 + 偏移左/上/右/下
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


func _comic_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.169, 0.184, 0.243, 0.22)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	return sb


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
		create_tween().tween_property(_bg_rect, "modulate", Color(1, 1, 1, 1), 0.45)

	# 角色
	_setup_characters(n.get("chars", []))

	# 旁白 / 对话
	_narration_panel.visible = false
	_dialog_box.visible = false
	_name_box.visible = false
	_advance_hint.visible = false
	_typing = false
	_full_text = ""
	_dialog_label.text = ""

	# 有旁白就先显示旁白
	var nar: String = n.get("narration", "")
	if nar != "":
		_narration_panel.visible = true
		_narration_label.text = nar
		_narration_label.modulate = Color(1, 1, 1, 0)
		create_tween().tween_property(_narration_label, "modulate", Color(1, 1, 1, 1), 0.4)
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
		var cid: String = c.get("id", "")
		var meta: Dictionary = StoryData.CHARACTERS.get(cid, {})
		var art_path: String = meta.get("art", "")
		if art_path == "" or not ResourceLoader.exists(art_path):
			continue
		var tex: Texture2D = ResourceLoader.load(art_path)
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE

		# 立绘按固定高度缩放，底部对齐到"对话框上沿"
		var draw_h: float = float(c.get("height", 900.0))
		var scale: float = float(c.get("scale", 1.0))
		var tex_ratio := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var w := draw_h * tex_ratio
		tr.size = Vector2(w, draw_h)
		tr.custom_minimum_size = Vector2(w, draw_h)

		# 站位：以角色中心为基准，左右不越界
		var cx: float = float(c.get("pos", 0.5)) * vp.x
		var x := clampf(cx - w * 0.5, -w * 0.22, vp.x - w * 0.78)
		tr.position = Vector2(x, vp.y - draw_h - 190.0)

		_char_layer.add_child(tr)
		tr.scale = Vector2(scale, scale)

		# 入场：淡入 + 从下方小幅上浮
		tr.modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(tr, "modulate", Color(1, 1, 1, 1), 0.35)
		tw.tween_property(tr, "position:y", tr.position.y - 26.0, 0.45)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		_char_nodes[cid] = {"node": tr, "x": tr.position.x, "scale": scale}


func _show_line(line: Dictionary) -> void:
	var who: String = line.get("who", "")
	var text: String = line.get("text", "")
	var meta: Dictionary = StoryData.CHARACTERS.get(who, {})

	_narration_panel.visible = false
	_dialog_box.visible = true
	_name_box.visible = true

	var name_color := Color.from_string(meta.get("color", "#2B2F3E"), Palette.INK)
	_name_label.text = meta.get("name", who)
	_name_label.add_theme_color_override("font_color", name_color)
	_name_box.add_theme_stylebox_override("panel",
		Palette.card_style(Color(0.949, 0.929, 0.886, 0.97), name_color, 3, 3))

	_dialog_label.text = ""
	_full_text = text
	_type_t = 0.0
	_typing = true
	_advance_hint.visible = false

	# 对话框滑入
	_dialog_box.position.y += 24
	create_tween().tween_property(_dialog_box, "position:y", _dialog_box.position.y - 24, 0.22)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 说话者高亮
	for id in _char_nodes.keys():
		var info: Dictionary = _char_nodes[id]
		var node: Control = info["node"]
		if not is_instance_valid(node):
			continue
		var tw := create_tween()
		if id == who:
			node.modulate = Color(1.06, 1.03, 1.0, 1)
			tw.tween_property(node, "modulate", Color(1, 1, 1, 1), 0.3)
		else:
			node.modulate = Color(0.72, 0.72, 0.76, 1)


## 当前分镜的第一条台词（供工具脚本跳转到指定分镜）
func _current_line() -> Dictionary:
	if _idx < 0 or _idx >= nodes.size():
		return {}
	var lines: Array = nodes[_idx].get("lines", [])
	if lines.is_empty():
		return {}
	return lines[0]


func _process(delta: float) -> void:
	# 打字机
	if _typing:
		_type_t += delta * TYPE_SPEED
		var n := int(_type_t)
		if n >= _full_text.length():
			_dialog_label.text = _full_text
			_typing = false
			_advance_hint.visible = true
			_check_end()
		else:
			_dialog_label.text = _full_text.substr(0, n)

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


func _check_end() -> void:
	if _idx >= nodes.size():
		return
	var n: Dictionary = nodes[_idx]
	if n.get("end", false) and _line_idx >= n.get("lines", []).size() - 1:
		pass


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
		_dialog_label.text = _full_text
		_typing = false
		_advance_hint.visible = true
		return

	# 旁白阶段
	if _narration_panel.visible and not _dialog_box.visible:
		_narration_panel.visible = false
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
		var b: int = line.get("beat", 0)
		if b > 0:
			_beat_timer = b / 1000.0
	else:
		_next_node()
