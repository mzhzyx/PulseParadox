extends SceneTree
## 检查默认字体是否覆盖中文字形
## 若不支持，需要在项目中内置一份开源中文字体（OFL）。

func _init() -> void:
	var f: Font = ThemeDB.fallback_font
	var samples := {
		"中文": [0x4E2D, 0x6587],   # 中文
		"脉冲悖论": [0x8109, 0x8109 - 1], # 占位
		"林澈": [0x6797, 0x6F88],   # 林澈
		"播放": [0x64AD, 0x653E],   # 播放
		"難": [0x96E3],               # 难(繁体)
		"♪": [0x266A],               # 音符
		"◆": [0x25C6],               # 菱形
		"▶": [0x25B6],               # 播放三角
		"⚙": [0x2699],               # 齿轮
	}
	for k in samples.keys():
		var codes: Array = samples[k]
		var ok := true
		var missing: Array = []
		for c in codes:
			if not f.has_char(c):
				ok = false
				missing.append(c)
		print("%s : %s %s" % [k, "OK" if ok else "MISSING", str(missing) if not ok else ""])
	print("fallback font = ", f.get_font_name(), " / ", f.get_font_style_name())
	quit()
