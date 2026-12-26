extends Node
## 端到端验证：写出 .ppz → 游戏 ChartImporter 读回
##
## 用法（必须用场景模式，--script 不加载 autoload 与 class_name）：
##   godot res://tools/E2EChartTest.tscn
##
## 使用与 Chart.to_dict() 完全一致的字段名：
##   音符：{"t", "lane", "type", "hold", "track"}
##   判定线：{"keyframes": [{"t","shape","shift","spread","wave_amp","wave_freq",
##                          "phase","flip","split_amount"}]}
##   事件：{"t", "type", "duration", "value", "lane"}

var _fail := 0


func _ready() -> void:
	await get_tree().process_frame
	_run()
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	var out_dir := "user://e2e"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var ppz_path := out_dir.path_join("e2e_test.ppz")

	var chart_dict := {
		"id": "e2e_test",
		"title": "E2E Roundtrip",
		"artist": "mzhzyx",
		"composer": "mzhzyx",
		"license": "CC0",
		"bpm": 150.0,
		"offset": 0.0,
		"difficulty": 11,
		"character": "linche",
		"audio": "",
		"preview_start": 0.0,
		"chapter": "ch0",
		"bgm_gain_db": 0.0,
		"notes": [
			{"t": 1.0,  "lane": 0, "type": 0},
			{"t": 1.5,  "lane": 1, "type": 1, "hold": 0.8},
			{"t": 2.25, "lane": 2, "type": 2},
			{"t": 3.0,  "lane": 3, "type": 3},
		],
		"tracks": [{"keyframes": [
			{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0,
			 "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			{"t": 4.0, "shape": 6, "shift": 0.0, "spread": 1.2, "wave_amp": 0.4,
			 "wave_freq": 2.0, "phase": 1.0, "flip": false, "split_amount": 0.5},
		]}],
		"events": [
			{"t": 2.0, "type": 1, "duration": 0.0, "value": 1.0, "lane": -1},
			{"t": 3.5, "type": 6, "duration": 0.0, "value": 0.6, "lane": -1},
		],
	}

	var files := {"chart.json": JSON.stringify(chart_dict, "  ").to_utf8_buffer()}
	if not ZipUtil.write_zip(ppz_path, files):
		_check(false, "写 .ppz 失败")
		return
	var abs_path := ProjectSettings.globalize_path(ppz_path)
	print("[E2E] 写包: %s (%d 字节)" % [abs_path, _file_size(abs_path)])

	var importer := ChartImporter.new()
	var chart: Chart = importer.load_ppz(ppz_path)
	if chart == null:
		_check(false, "导入失败")
		return

	# ---- 1. 音符数量与元信息 ----
	var src_notes: int = chart_dict["notes"].size()
	_check(chart.data.notes_count == src_notes,
		"音符数 %d == 源 %d" % [chart.data.notes_count, src_notes])
	_check(chart.data.title == "E2E Roundtrip",
		"曲名 round-trip = %s" % chart.data.title)
	_check(chart.data.composer == "mzhzyx",
		"作者 round-trip = %s" % chart.data.composer)
	_check(chart.data.difficulty == 11,
		"难度 round-trip = %d" % chart.data.difficulty)
	_check(is_equal_approx(chart.data.bpm, 150.0),
		"BPM round-trip = %.1f" % chart.data.bpm)
	_check(chart.data.story_chapter == "ch0",
		"章节 round-trip = %s" % chart.data.story_chapter)

	# ---- 2. 音符类型与 HOLD 时长保留 ----
	var kinds := {}
	var holds := 0
	for n in chart.data.notes:
		kinds[n.type] = int(kinds.get(n.type, 0)) + 1
		if n.hold_time > 0.0:
			holds += 1
	print("[E2E] 音符类型分布：", kinds)
	_check(holds == 1, "HOLD 时长保留数 = %d（源 1）" % holds)

	# ---- 3. tracks / events 随导入保留 ----
	_check(chart.data.tracks.size() == 1,
		"tracks 保留数 = %d（源 1）" % chart.data.tracks.size())
	_check(chart.data.events.size() == 2,
		"events 保留数 = %d（源 2）" % chart.data.events.size())
	var to_d := chart.to_dict()
	_check(to_d.has("tracks") and to_d.has("events"),
		"to_dict 含 tracks/events = %s" % [to_d.has("tracks") and to_d.has("events")])

	# ---- 4. StageDirector 能否由导入数据正确求值 ----
	var sd := StageDirector.new()
	sd.build(chart.data.tracks, chart.data.events)
	_check(sd.has_tracks(), "StageDirector.has_tracks() = %s" % sd.has_tracks())
	# t=0 应为 STATIC；t>=4.0 应为 ZIGZAG
	var e0 := sd.evaluate(0.0)
	var e5 := sd.evaluate(5.0)
	_check(int(e0["shape"]) == 0, "t=0 形态 = %d（期望 0 STATIC）" % int(e0["shape"]))
	_check(int(e5["shape"]) == 6, "t=5 形态 = %d（期望 6 ZIGZAG）" % int(e5["shape"]))
	# t=2.0 有 BURST 事件 → pulse > 0
	var eb := sd.evaluate(2.05)
	_check(float(eb["pulse"]) > 0.0, "t=2.05 pulse = %.3f（BURST 生效）" % float(eb["pulse"]))
	# t=3.5 有 PULSE 事件
	var ep := sd.evaluate(3.75)
	_check(float(ep["pulse"]) > 0.0, "t=3.75 pulse = %.3f（PULSE 生效）" % float(ep["pulse"]))
	# 车道位置应随形态变化
	var lane0 := sd.lane_x(0, 5.0, 0.16)
	_check(lane0 > 0.02 and lane0 < 0.98, "t=5 lane0 X = %.3f（在合法区间）" % lane0)

	print("[E2E] ==== 结论：%s ====" % ("全部通过" if _fail == 0 else "有 %d 项失败" % _fail))


func _check(ok: bool, desc: String) -> void:
	if ok:
		print("[E2E]   ✓ ", desc)
	else:
		_fail += 1
		print("[E2E]   ✗ ", desc)


func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var n := f.get_length()
	f.close()
	return n
