extends Node
## 流程冒烟测试：主页 → 解锁章节 → 收藏页 → 选曲 → 难度 → 游玩 → 结算
## 用法：godot --headless --quit-after 400 res://tools/FlowTest.tscn

func _ready() -> void:
	await get_tree().process_frame
	var scn: PackedScene = load("res://src/ui/Main.tscn")
	var menu: Node = scn.instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[1] MainMenu 实例化 ok")
	print("    章节数 = ", menu.get("CHAPTERS").size())
	print("    已解锁 = ", GameState.progress.get("unlocked_chapters"))
	# 解锁 ch2（模拟「点击解锁」）
	GameState.unlock_chapter("ch2")
	print("[2] 解锁 ch2 后 = ", GameState.progress.get("unlocked_chapters"))
	menu.call("_build_chapters_refresh")
	await get_tree().process_frame
	await get_tree().process_frame
	print("[3] 重建章节页 ok, 卡片数 = ", (menu.get("_card_nodes") as Array).size())
	# 收藏页
	GameState.toggle_favorite("ch0_s0")
	menu.call("_show_screen", 2)   # FAVORITES
	await get_tree().process_frame
	await get_tree().process_frame
	print("[4] 收藏页 ok, 收藏数 = ", GameState.favorite_count())
	menu.call("_show_screen", 0)
	await get_tree().process_frame
	# 章节页四输入
	menu.call("_show_screen", 1)
	await get_tree().process_frame
	var sel0: int = int(menu.get("_sel"))
	menu.call("_select", 3)
	await get_tree().process_frame
	print("[5] 轮播选择 %d → %d" % [sel0, int(menu.get("_sel"))])
	# 选曲面板：直接构造
	var panel: Node = (load("res://src/ui/SongSelectPanel.gd") as GDScript).new()
	add_child(panel)
	await get_tree().process_frame
	panel.call("setup", "ch2", ChartLibrary.chapter_songs("ch2"), {
		"title_cn": "选择曲目", "title_en": "SMOKE TEST", "accent": Palette.CYAN,
	})
	await get_tree().process_frame
	print("[6] SongSelectPanel ok, 曲目数 = ", (panel.get("songs") as Array).size())
	panel.call("_select", 1)
	await get_tree().process_frame
	panel.call("_set_tier", 2)
	await get_tree().process_frame
	print("[7] 选第 2 首 / IN 档 ok, tier = ", int(panel.get("_tier")))
	# 难度确认层
	var chart := Chart.new()
	chart.load_from_dict(ChartLibrary.chapter_chart("ch2"))
	var flow: Node = (load("res://src/ui/ChapterFlow.gd") as GDScript).new()
	add_child(flow)
	await get_tree().process_frame
	flow.call("start", "ch2", chart)
	await get_tree().process_frame
	print("[8] ChapterFlow.start ok, stage = ", int(flow.get("_stage")))
	flow.call("_show_song_select")
	await get_tree().process_frame
	flow.call("_on_song_chosen", ChartLibrary.chapter_songs("ch2")[0], 1, true)
	await get_tree().process_frame
	print("[9] 选曲 → 难度确认 ok")
	# 结算数据
	GameState.chart_note_count = 500
	GameState.report_judgement(0, 0)
	GameState.report_judgement(0, 0)
	GameState.report_judgement(3, 0)
	print("[10] 判定/分数 ok, score = ", GameState.current_score,
		", combo = ", GameState.current_combo, ", rank = ", GameState.compute_rank(GameState.current_score, 0.95, GameState.current_combo))
	print("[11] RKS = %.4f" % GameState.account_rks())
	get_tree().quit()
