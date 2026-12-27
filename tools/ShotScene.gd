extends Control
## 截图工具（以场景方式运行，自动加载与 _ready 均正常）
##
## 用法：
##   godot --path . res://tools/ShotScene.tscn -- <模式> [参数...]
##
## 模式 ui   : <模式> ui <场景路径> <输出名> [帧数]
## 模式 game : <模式> game <章节号> <输出名> [帧数] [跳转秒数]
## 模式 story: <模式> story <章节号> <输出名> [节点序号] [帧数]
##
## 例：
##   godot --path . res://tools/ShotScene.tscn -- ui res://src/ui/Main.tscn shot_main 60
##   godot --path . res://tools/ShotScene.tscn -- game ch1 shot_game 150
##   godot --path . res://tools/ShotScene.tscn -- game ch1 shot_stage 40 44.5
##   godot --path . res://tools/ShotScene.tscn -- story ch0 shot_story 1 60

## 横屏视口
const VIEW_W := 1280
const VIEW_H := 720

var _vp: SubViewport
var _frames := 0
var _target := 40
var _out := "res://shot.png"
var _mode := "ui"
var _args: Array = []
var _seek_to := -1.0        # 游戏模式：直接跳到歌曲指定时间再截图


func _ready() -> void:
	_args = OS.get_cmdline_user_args()
	_mode = str(_args[0]) if _args.size() >= 1 else "ui"

	_vp = SubViewport.new()
	_vp.size = Vector2i(VIEW_W, VIEW_H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	if _mode == "game":
		_setup_game()
	elif _mode == "story":
		_setup_story()
	elif _mode == "result":
		_setup_result()
	elif _mode == "chapter":
		_setup_chapter()
	elif _mode == "songs":
		_setup_songs()
	else:
		_setup_ui()


## 结算页截图：<模式> result <章节> <输出名> [帧数]
## 直接用示例数据调用 GameHUD.show_result（不必等整首歌播完）
func _setup_result() -> void:
	var chapter_id := str(_args[1]) if _args.size() >= 2 else "ch1"
	_out = "res://%s.png" % (str(_args[2]) if _args.size() >= 3 else "shot_result")
	_target = int(_args[3]) if _args.size() >= 4 else 60

	var holder := Control.new()
	holder.size = Vector2(VIEW_W, VIEW_H)
	_vp.add_child(holder)

	var chart := Chart.new()
	chart.load_from_dict(ChartLibrary.chapter_chart(chapter_id))

	var gs: Node = (load("res://src/game/GameScene.gd") as GDScript).new()
	holder.add_child(gs)
	gs.set("_screen_size", Vector2(VIEW_W, VIEW_H))

	var hud: Node = (load("res://src/ui/GameHUD.gd") as GDScript).new()
	holder.add_child(hud)
	hud.call("set_song_info", chart.data.title, "原曲作者：%s" % chart.data.composer)

	# 造一份漂亮的示例结算数据
	GameState.max_combo = 842
	GameState.current_combo = 842
	GameState.judge_counts = {0: 793, 1: 88, 2: 16, 3: 3}
	GameState.had_break = true
	var total := 900.0
	var acc := (793.0 + 88.0 * 0.7 + 16.0 * 0.3) / total
	# 本作判定分值：PERFECT 1000 / GREAT 700 / GOOD 300 / MISS 0
	var score := 793 * 1000 + 88 * 700 + 16 * 300
	await get_tree().process_frame
	hud.call("show_result", score, GameState.compute_rank(score, acc, GameState.max_combo),
		acc, GameState.max_combo, chart.data.story_chapter)


## 剧情截图：<模式> story <章节> <输出名> [节点序号] [帧数]
func _setup_story() -> void:
	var chapter_id := str(_args[1]) if _args.size() >= 2 else "ch0"
	_out = "res://%s.png" % (str(_args[2]) if _args.size() >= 3 else "shot_story")
	var node_idx := int(_args[3]) if _args.size() >= 4 else 0
	_target = int(_args[4]) if _args.size() >= 5 else 60

	# 必须包一层 Control：Control 的父节点不是 Control 时不会自动撑开，
	# 直接把 StoryPlayer 塞进 SubViewport 会让所有子面板塌成 0 尺寸
	var holder := Control.new()
	holder.size = Vector2(VIEW_W, VIEW_H)
	_vp.add_child(holder)

	var sp: Node = (load("res://src/story/StoryPlayer.gd") as GDScript).new()
	holder.add_child(sp)
	sp.call("load_chapter", chapter_id)
	# 跳到指定分镜
	for i in node_idx:
		sp.call("_next_node")
	# 旁白分镜没有台词，_show_line 会把旁白顶掉，因此只在有台词时才调用
	var idx: int = int(sp.get("_idx"))
	var all_nodes: Array = sp.get("nodes")
	var node: Dictionary = all_nodes[idx] if idx >= 0 and idx < all_nodes.size() else {}
	var lines: Array = node.get("lines", [])
	if lines.size() > 0:
		sp.call("_show_line", lines[0])
	await get_tree().process_frame
	print("[story] holder=", holder.get_rect(), " sp=", sp.get_rect(),
		" bg=", sp.get("_bg_rect").get_rect(),
		" name=", sp.get("_name_label").get_rect(),
		" name_vis=", sp.get("_name_label").visible,
		" line=", sp.get("_line_label").get_rect(),
		" line_vis=", sp.get("_line_label").visible,
		" font=", sp.call("_font") != null)


func _setup_ui() -> void:
	var scene_path := str(_args[1]) if _args.size() >= 2 else "res://src/ui/Main.tscn"
	_out = "res://%s.png" % (str(_args[2]) if _args.size() >= 3 else "shot")
	_target = int(_args[3]) if _args.size() >= 4 else 40
	var scn: PackedScene = load(scene_path)
	if scn == null:
		push_error("无法加载场景：%s" % scene_path)
		get_tree().quit(1)
		return
	_vp.add_child(scn.instantiate())


## 章节选择页：<模式> chapter <输出名> [选中下标] [帧数]
func _setup_chapter() -> void:
	_out = "res://%s.png" % (str(_args[1]) if _args.size() >= 2 else "shot_chapter")
	var sel := int(_args[2]) if _args.size() >= 3 else 1
	_target = int(_args[3]) if _args.size() >= 4 else 60

	var scn: PackedScene = load("res://src/ui/Main.tscn")
	var menu: Node = scn.instantiate()
	_vp.add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	# 先到章节页，再选到指定章节（让轮播动画跑到位）
	menu.call("_show_screen", 1)          # Screen.CHAPTER
	menu.call("_select", sel)
	menu.call("_animate_carousel")
	# 等动画（0.42s）结束再截图
	for i in range(40):
		await get_tree().process_frame


## 选曲页：<模式> songs <章节> <输出名> [帧数]
## 直接构造 ChapterFlow 并跳到选曲层（跳过剧情播放）
func _setup_songs() -> void:
	var chapter_id := str(_args[1]) if _args.size() >= 2 else "ch1"
	_out = "res://%s.png" % (str(_args[2]) if _args.size() >= 3 else "shot_songs")
	_target = int(_args[3]) if _args.size() >= 4 else 60

	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vp.add_child(holder)

	var chart := Chart.new()
	chart.load_from_dict(ChartLibrary.chapter_chart(chapter_id))

	var flow: Node = (load("res://src/ui/ChapterFlow.gd") as GDScript).new()
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(flow)
	await get_tree().process_frame
	flow.call("start", chapter_id, chart)
	await get_tree().process_frame
	# 直接跳到选曲层（剧情层只是设置了可见性，不会阻塞）
	flow.call("_show_song_select")


func _setup_game() -> void:
	var chapter_id := str(_args[1]) if _args.size() >= 2 else "ch1"
	_out = "res://%s.png" % (str(_args[2]) if _args.size() >= 3 else "shot_game")
	_target = int(_args[3]) if _args.size() >= 4 else 150
	_seek_to = float(_args[4]) if _args.size() >= 5 else -1.0

	var chart := Chart.new()
	chart.load_from_dict(ChartLibrary.chapter_chart(chapter_id))

	var player := AudioStreamPlayer.new()
	_vp.add_child(player)

	var clock := AudioClock.new()
	_vp.add_child(clock)
	clock.setup(player, "Music")
	if chart.data.audio_path != "" and ResourceLoader.exists(chart.data.audio_path):
		player.stream = ResourceLoader.load(chart.data.audio_path)

	var gs: Node = (load("res://src/game/GameScene.gd") as GDScript).new()
	_vp.add_child(gs)
	gs.call("setup", chart, clock)

	var hud: Node = (load("res://src/ui/GameHUD.gd") as GDScript).new()
	_vp.add_child(hud)
	gs.set("hud", hud)
	hud.call("set_song_info", chart.data.title, "原曲作者：%s" % chart.data.composer)

	clock.start(0.5)
	# 跳到指定歌曲时间（截图判定线编排用），冻结在该时刻
	if _seek_to >= 0.0:
		await get_tree().process_frame
		clock.seek_to(_seek_to)
		# 立刻推进一次舞台，避免首帧还未驱动
		gs.call("_update_stage", _seek_to)


func _process(_d: float) -> void:
	_frames += 1
	if _frames < _target:
		return
	_capture()


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.save_png(_out)
	print("✓ 截图已保存：", _out, "  ", img.get_width(), "x", img.get_height())
	get_tree().quit()
