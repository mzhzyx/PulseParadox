@tool
extends EditorScript
## 资源转换工具：把 FoxToken 生成的 JPG 裁剪/缩放为游戏用的 PNG
## 在 Godot 编辑器中运行（File → Run）即可批量处理。
##
## 处理内容：
##  - 立绘：居中裁剪为 3:4 比例，宽度 768
##  - 场景：裁剪为 9:16 比例，宽度 1080
##  - 封面：16:9，宽度 1600

const SRC_DIR := "user://art_src/"
const OUT_DIR := "res://assets/art/"


func _run() -> void:
	var dlg := DirAccess.open(SRC_DIR)
	if dlg == null:
		print("源目录不存在: ", SRC_DIR)
		return
	dlg.list_dir_begin()
	var f := dlg.get_next()
	while f != "":
		if not dlg.current_is_dir():
			_process_file(SRC_DIR.path_join(f), f)
		f = dlg.get_next()
	dlg.list_dir_end()


func _process_file(src_path: String, filename: String) -> void:
	var img := Image.new()
	if img.load(src_path) != OK:
		print("加载失败: ", src_path)
		return

	var name := filename.get_basename()
	var ext := filename.get_extension().to_lower()

	if name.begins_with("char_"):
		_crop_to(img, 768, 1024)   # 3:4 立绘
		_save(img, OUT_DIR + "chars/" + name.replace("char_", "") + ".png")
	elif name.begins_with("scene_"):
		_crop_to(img, 1080, 1920)  # 9:16 场景
		_save(img, OUT_DIR + "scenes/" + name.replace("scene_", "") + ".png")
	elif name.begins_with("cover_"):
		_crop_to(img, 1600, 900)   # 16:9 封面
		_save(img, OUT_DIR + "ui/" + name.replace("cover_", "") + ".png")
	else:
		print("跳过未分类文件: ", filename)


## 居中裁剪到目标尺寸（保持比例，先裁剪再缩放）
func _crop_to(img: Image, tw: int, th: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var target_ratio := float(tw) / float(th)
	var cur_ratio := float(w) / float(h)

	var cw := w
	var ch := h
	if cur_ratio > target_ratio:
		cw = int(h * target_ratio)
	else:
		ch = int(w / target_ratio)

	var ox := int((w - cw) / 2)
	var oy := int((h - ch) / 2)
	img.get_region(Rect2i(ox, oy, cw, ch))
	img.resize(tw, th, Image.INTERPOLATE_LANCZOS)


func _save(img: Image, path: String) -> void:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(path)
	if err == OK:
		print("已保存: ", path, "  ", img.get_width(), "x", img.get_height())
	else:
		print("保存失败: ", path, "  err=", err)
