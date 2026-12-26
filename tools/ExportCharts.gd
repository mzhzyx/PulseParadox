extends SceneTree
## 把内置谱面库导出为 res://assets/charts/*.json
##
## 作用：
##  - 让内置谱面以标准 .ppz 同款 JSON 结构落盘，方便制谱工具参考与二次编辑
##  - 提供游戏内"导入谱面"的默认模板

const OUT_DIR := "res://assets/charts"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for c in ChartLibrary.all_charts():
		var ch: Chart = Chart.new()
		if not ch.load_from_dict(c):
			push_error("谱面解析失败：%s" % str(c.get("id", "?")))
			continue
		var d := ch.to_dict()
		d["tracks"] = c.get("tracks", [])
		d["events"] = c.get("events", [])
		var fname := "%s.json" % str(c.get("chapter", "chart"))
		var path := OUT_DIR.path_join(fname)
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			push_error("无法写入：%s" % path)
			continue
		f.store_string(JSON.stringify(d, "  "))
		f.close()
		print("✓ %s  (%d 音符)  原作者：%s" % [fname, ch.data.notes_count, ch.data.composer])
	print("谱面导出完成")
	quit()
