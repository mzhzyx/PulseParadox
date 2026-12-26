class_name StoryScene
extends Control
## 剧情入口场景：按当前选择加载谱面 → 交给 ChapterFlow 走完整流程
##
## 流程：剧情分镜 → 难度选择 → 倒数演出 → 游玩 → 结算

var flow: ChapterFlow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var chapter_id: String = GameState.settings.get("last_chapter", "ch0")

	var chart := Chart.new()
	var found := false
	for c in ChartLibrary.all_charts():
		if str(c.get("chapter", "")) == chapter_id:
			chart.load_from_dict(c)
			found = true
			break
	if not found:
		# 回退到序章
		chapter_id = "ch0"
		chart.load_from_dict(ChartLibrary.all_charts()[0])

	flow = ChapterFlow.new()
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flow)
	flow.start(chapter_id, chart)
