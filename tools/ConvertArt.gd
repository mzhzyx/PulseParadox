@tool
extends SceneTree
## 命令行资源转换工具：JPG → PNG（裁剪 + 缩放）
## 用法: godot --headless --script res://tools/ConvertArt.gd
##
## 不依赖 Python，纯 Godot Image API。

const SRC := "res://assets/art_src/"
const OUT := "res://assets/art/"


func _init() -> void:
	var d := DirAccess.open(SRC)
	if d == null:
		printerr("源目录不存在: ", SRC)
		quit(1)
		return
	var names: Array = []
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if not d.current_is_dir() and f.get_extension().to_lower() in ["jpg", "jpeg", "png"]:
			names.append(f)
		f = d.get_next()
	d.list_dir_end()

	for n in names:
		_convert(String(n))

	print("转换完成，共处理 %d 个文件" % names.size())
	quit(0)


func _convert(filename: String) -> void:
	var src_path := SRC + filename
	var img := Image.new()
	if img.load(src_path) != OK:
		printerr("加载失败: ", src_path)
		return
	img.convert(Image.FORMAT_RGBA8)

	var base := filename.get_basename()
	var target := ""
	if base.begins_with("char_"):
		_crop(img, 768, 1024)
		target = OUT + "chars/" + base.substr(5) + ".png"
	elif base.begins_with("scene_"):
		_crop(img, 1080, 1920)
		target = OUT + "scenes/" + base.substr(6) + ".png"
	elif base.begins_with("cover_"):
		_crop(img, 1600, 900)
		target = OUT + "ui/" + base.substr(6) + ".png"
	else:
		print("跳过: ", filename)
		return

	var dir := target.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(target)
	if err == OK:
		print("✓ ", target, "  ", img.get_width(), "x", img.get_height())
	else:
		printerr("✗ 保存失败 ", target, " err=", err)


## 居中裁剪到目标比例后缩放
func _crop(img: Image, tw: int, th: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return
	var target_ratio := float(tw) / float(th)
	var cur_ratio := float(w) / float(h)
	var cw := w
	var ch := h
	if cur_ratio > target_ratio:
		cw = int(round(h * target_ratio))
	else:
		ch = int(round(w / target_ratio))
	var ox := int((w - cw) / 2)
	var oy := int((h - ch) / 2)
	cw = mini(cw, w)
	ch = mini(ch, h)
	ox = clampi(ox, 0, w - cw)
	oy = clampi(oy, 0, h - ch)
	# 切掉底部 4%，去除生成水印
	var trim_h := int(h * 0.96)
	cw = mini(cw, trim_h)
	ch = mini(ch, trim_h)
	oy = clampi(oy, 0, h - ch)
	img.get_region(Rect2i(ox, oy, cw, ch))
	img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
