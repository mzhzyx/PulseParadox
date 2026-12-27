extends SceneTree
## 音频体检：列出 assets/music 下全部 ogg 的时长与规格
## 用法: godot --path . --headless --script res://tools/DumpAudio.gd [--filter xxx]

func _init() -> void:
	var dir := DirAccess.open("res://assets/music")
	if dir == null:
		print("!! 打不开 assets/music")
		quit()
	var names: Array = []
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if f.ends_with(".ogg"):
			names.append(f)
		f = dir.get_next()
	dir.list_dir_end()
	names.sort()

	for n in names:
		var p := "res://assets/music/" + str(n)
		var st: AudioStream = ResourceLoader.load(p)
		if st == null:
			print("%-34s  !! 加载失败" % n)
			continue
		var ln := st.get_length()
		var bars := 0.0
		print("%-34s  %7.2f s   %5.1f bars@120   import=%s" % [
			n, ln, ln / 2.0, str(st.get_class())])
	quit()
