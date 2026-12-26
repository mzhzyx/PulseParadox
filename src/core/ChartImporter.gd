class_name ChartImporter
extends RefCounted
## 谱面导入：读取 .ppz 谱面包（ZIP 格式）
##
## .ppz 内含：
##   chart.json   谱面数据（音符 / 轨道 / 事件）
##   meta.json    元信息（标题 / 原作者 / 授权）
##   audio.xxx    音频文件（wav / ogg / mp3）
##
## 导入后音频会被释放到 user:// 目录，供游戏播放。

const AUDIO_DIR := "user://imported_audio"


func load_ppz(path: String) -> Chart:
	if not FileAccess.file_exists(path):
		push_warning("ChartImporter: 文件不存在 %s" % path)
		return null

	var entries := ZipUtil.read_zip(path)
	if entries.is_empty():
		push_warning("ChartImporter: 无法解析 ZIP %s" % path)
		return null

	# 找 chart.json
	var chart_bytes: PackedByteArray = entries.get("chart.json", PackedByteArray())
	if chart_bytes.is_empty():
		# 兼容子目录写法
		for k in entries.keys():
			if str(k).ends_with("chart.json"):
				chart_bytes = entries[k]
				break
	if chart_bytes.is_empty():
		push_warning("ChartImporter: 包内缺少 chart.json")
		return null

	var parser := JSON.new()
	if parser.parse(chart_bytes.get_string_from_utf8()) != OK:
		push_warning("ChartImporter: chart.json 解析失败")
		return null
	var d: Dictionary = parser.data
	if d.has("chart") and d["chart"] is Dictionary:
		d = d["chart"]

	# 元信息合并
	for k in entries.keys():
		if str(k).ends_with("meta.json"):
			var mp := JSON.new()
			if mp.parse(entries[k].get_string_from_utf8()) == OK and mp.data is Dictionary:
				for mk in (mp.data as Dictionary).keys():
					if not d.has(mk):
						d[mk] = mp.data[mk]

	# 音频释放到 user://
	var audio_name := str(d.get("audio", ""))
	if audio_name == "":
		for k in entries.keys():
			var lk := str(k).to_lower()
			if lk.ends_with(".wav") or lk.ends_with(".ogg") or lk.ends_with(".mp3"):
				audio_name = str(k)
				break
	if audio_name != "" and entries.has(audio_name):
		DirAccess.make_dir_recursive_absolute(AUDIO_DIR)
		var ext := audio_name.get_extension()
		var out_path := AUDIO_DIR.path_join("%s.%s" % [d.get("id", "imported"), ext])
		var out := FileAccess.open(out_path, FileAccess.WRITE)
		if out != null:
			out.store_buffer(entries[audio_name])
			out.close()
			d["audio"] = out_path

	var chart := Chart.new()
	if not chart.load_from_dict(d):
		return null
	return chart


## 列出 user://imported_audio 下的已导入音频
func list_imported() -> Array:
	var out: Array = []
	var dir := DirAccess.open(AUDIO_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		out.append(AUDIO_DIR.path_join(f))
	return out
