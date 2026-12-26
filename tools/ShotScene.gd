extends Control
## 截图工具（以场景方式运行，自动加载与 _ready 均正常）
##
## 用法：
##   godot --path . res://tools/ShotScene.tscn -- <模式> [参数...]
##
## 模式 ui   : <模式> ui <场景路径> <输出名> [帧数]
## 模式 game : <模式> game <章节号> <输出名> [帧数] [跳转秒数]
##
## 例：
##   godot --path . res://tools/ShotScene.tscn -- ui res://src/ui/Main.tscn shot_main 60
##   godot --path . res://tools/ShotScene.tscn -- game ch1 shot_game 150
##   godot --path . res://tools/ShotScene.tscn -- game ch1 shot_stage 40 44.5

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
	_vp.size = Vector2i(720, 1280)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	if _mode == "game":
		_setup_game()
	elif _mode == "story":
		_setup_story()
	else:
		_setup_ui()


## 剧情截图：<模式> story <章节> <输出名> [节点序号] [帧数]
func _setup_story() -> void:
	var chapter_id := str(_args[1]) if _args.size() >= 2 else "ch0"
	_out = "res://%s.png" % (str(_args[2]) if _args.size() >= 3 else "shot_story")
	var node_idx := int(_args[3]) if _args.size() >= 4 else 0
	_target = int(_args[4]) if _args.size() >= 5 else 60

	# 必须包一层 Control：Control 的父节点不是 Control 时不会自动撑开，
	# 直接把 StoryPlayer 塞进 SubViewport 会让所有子面板塌成 0 尺寸
	var holder := Control.new()
	holder.size = Vector2(720, 1280)
	_vp.add_child(holder)

	var sp: Node = (load("res://src/story/StoryPlayer.gd") as GDScript).new()
	holder.add_child(sp)
	sp.call("load_chapter", chapter_id)
	# 跳到指定分镜
	for i in node_idx:
		sp.call("_next_node")
	# 旁白分镜没有台词，_show_line 会把旁白面板换掉，因此只在有台词时才调用
	var line: Dictionary = sp.call("_current_line")
	if not line.is_empty():
		sp.call("_show_line", line)
	await get_tree().process_frame
	print("[story] holder=", holder.get_rect(), " sp=", sp.get_rect(),
		" bg=", sp.get("_bg_rect").get_rect(),
		" dlg=", sp.get("_dialog_box").get_rect(),
		" dlg_vis=", sp.get("_dialog_box").visible,
		" name=", sp.get("_name_box").get_rect(),
		" name_vis=", sp.get("_name_box").visible)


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
