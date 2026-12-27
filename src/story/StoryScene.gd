class_name StoryScene
extends Control
## 剧情入口场景：按当前选择加载谱面 → 交给 ChapterFlow 走完整流程
##
## 流程：剧情分镜 → 难度选择 → 倒数演出 → 游玩 → 结算

var flow: ChapterFlow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var chapter_id: String = str(GameState.settings.get("last_chapter", "ch0"))

	# 一章多曲：优先按上次选用曲目定位；无记录则取该章 slot 0
	var chart := Chart.new()
	var song_id: String = str(GameState.settings.get("last_song", ""))
	var d: Dictionary = ChartLibrary.song_chart(song_id) if song_id != "" else {}
	if d.is_empty() or str(d.get("chapter", "")) != chapter_id:
		d = ChartLibrary.chapter_chart(chapter_id)
	if d.is_empty():
		chapter_id = "ch0"
		d = ChartLibrary.chapter_chart("ch0")
	chart.load_from_dict(d)

	flow = ChapterFlow.new()
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flow)
	flow.start(chapter_id, chart)
