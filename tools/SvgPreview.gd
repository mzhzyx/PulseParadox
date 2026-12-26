@tool
extends SceneTree
## 把 SVG 渲染成 PNG 以便预览检查
## 用法: godot --headless --script res://tools/SvgPreview.gd

const SRC := "res://assets/art/hd/"
const OUT := "res://preview/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var files := ["linche", "zero", "suwei", "verity", "echo", "city", "rift", "logo"]
	for f in files:
		_render(f)
	print("预览生成完成")
	quit(0)


func _render(name: String) -> void:
	var path := SRC + name + ".svg"
	if not ResourceLoader.exists(path):
		print("缺少: ", path)
		return
	var tex: Texture2D = ResourceLoader.load(path)
	if tex == null:
		print("加载失败: ", path)
		return
	var img := tex.get_image()
	if img == null:
		print("无图像数据: ", path)
		return
	var target := OUT + name + ".png"
	img.save_png(target)
	print("✓ ", target, "  ", img.get_width(), "x", img.get_height())
