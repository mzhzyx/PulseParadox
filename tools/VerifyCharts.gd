extends Node
## 校验内置谱面（ChartLibrary）的完整性：
##   * 各章音符数 / 时间跨度 / 类型分布
##   * 判定线关键帧与演出事件是否有序、落在音频时长内
##   * ch0 是否真正指向 Unrestrained Truth 授权曲
##
## 用法: godot --headless res://tools/VerifyCharts.tscn

var _fail := 0


func _ready() -> void:
	await get_tree().process_frame
	_run()
	get_tree().quit(1 if _fail > 0 else 0)


func _ok(cond: bool, msg: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + msg)
	if not cond:
		_fail += 1


func _run() -> void:
	var charts: Array = ChartLibrary.all_charts()
	print("[Verify] 共 %d 章 / %d 曲" % [5, charts.size()])

	# ---- 一章多曲结构断言 ----
	var chap_ids := ["ch0", "ch1", "ch2", "ch3", "ch4"]
	var ids_seen := {}
	for ch in chap_ids:
		var ss: Array = ChartLibrary.chapter_songs(ch)
		_ok(ss.size() >= 1, "%s 至少 1 曲（实为 %d）" % [ch, ss.size()])
		# slot 必须从 0 连续递增
		for i in range(ss.size()):
			var slot := int(ss[i].get("slot", -1))
			_ok(slot == i, "%s 第 %d 项 slot=%d" % [ch, i, slot])
			var sid := str(ss[i].get("id", ""))
			_ok(not ids_seen.has(sid), "%s 曲目 id 唯一：%s" % [ch, sid])
			ids_seen[sid] = true
		# slot 0 与 chapter_chart 一致
		var top := ChartLibrary.chapter_chart(ch)
		_ok(str(top.get("id", "")) == str(ss[0].get("id", "")),
			"%s 主线曲 = slot0（%s）" % [ch, str(top.get("id", ""))])
		# 前置解锁链
		for i in range(1, ss.size()):
			var req := ChartLibrary.song_unlock_requires(ch, i)
			_ok(req == str(ss[i - 1].get("id", "")),
				"%s slot%d 前置 = slot%d 的 id" % [ch, i, i - 1])
		_ok(ChartLibrary.song_unlock_requires(ch, 0) == "", "%s slot0 无前置" % ch)

	for c in charts:
		var notes: Array = c.get("notes", [])
		var tracks: Array = c.get("tracks", [])
		var events: Array = c.get("events", [])
		var ch := str(c.get("chapter", "?"))
		var tid := str(c.get("id", "?"))
		var audio := str(c.get("audio", ""))
		print("--- %s  %s  「%s」  BPM %.0f  难度 %d" % [
			ch, tid, c.get("title", ""), float(c.get("bpm", 0)), int(c.get("difficulty", 0))])

		_ok(audio != "" and ResourceLoader.exists(audio), "音频存在 %s" % audio.get_file())
		_ok(notes.size() >= 60, "音符数 %d ≥ 60" % notes.size())

		var tmin := 99999.0
		var tmax := -1.0
		var neg := 0
		var types := {}
		for n in notes:
			var t := float(n.get("t", -1))
			tmin = minf(tmin, t)
			tmax = maxf(tmax, t)
			if t < 0.0:
				neg += 1
			var ty := int(n.get("type", 0))
			types[ty] = int(types.get(ty, 0)) + 1
		_ok(neg == 0, "无非法负时间音符（%d 个）" % neg)
		_ok(tmin >= 0.0, "起始 t=%.3f ≥ 0" % tmin)
		print("     音符 t 范围 %.2f .. %.2f   类型分布 %s" % [tmin, tmax, types])

		# 音频时长（若可读）
		var dur := _audio_len(audio)
		if dur > 0:
			print("     音频时长 %.1fs" % dur)
			_ok(tmax <= dur + 0.5, "谱面终点 %.1fs 未超出音频 %.1fs" % [tmax, dur])

		if ch == "ch0":
			_ok(tid == "ch0_unrestrained_truth", "ch0 id = %s" % tid)
			_ok(audio.contains("unrestrained_truth"), "ch0 指向授权曲而非兜底曲")
			_ok(str(c.get("composer", "")).contains("XH"), "ch0 署名含 XH：%s" % c.get("composer", ""))

		# 至少要有演出事件；按音频裁剪后事件可能只剩 1 个，故下限为 1
		_ok(events.size() >= 1, "演出事件数 %d ≥ 1" % events.size())
		var ev_sorted := true
		for i in range(1, events.size()):
			if float(events[i].get("t", 0)) < float(events[i - 1].get("t", 0)):
				ev_sorted = false
		_ok(ev_sorted, "演出事件按时间有序")

		var kf_sorted := true
		var kf_count := 0
		for tr in tracks:
			var kfs: Array = tr.get("keyframes", [])
			kf_count += kfs.size()
			for i in range(1, kfs.size()):
				if float(kfs[i].get("t", 0)) < float(kfs[i - 1].get("t", 0)):
					kf_sorted = false
		_ok(kf_sorted, "判定线关键帧有序（共 %d 帧）" % kf_count)

	print("==== 结论：%s ====" % ("全部通过" if _fail == 0 else "存在 %d 处问题" % _fail))


## 音频时长：直接复用 ChartLibrary 的 OGG 头解析（不解码）。
## 早前这里用 ResourceLoader.load() 拿 AudioStream.get_length()，
##   ch0 那首 5 分钟曲一解码就是 200+ MB PCM，15 首叠加直接把 7.7GB 内存打爆并开始 swap，
##   表现就是 VerifyCharts 跑 7 分钟不出结果。现在毫秒级返回。
func _audio_len(path: String) -> float:
	return ChartLibrary.audio_length(path)
