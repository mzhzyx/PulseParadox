class_name Chart
extends RefCounted
## 谱面数据模型
##
## 设计要点：
## 1. 谱面以 JSON 存储（人可读、可热更新），二进制只做缓存。
## 2. 时间以「秒」为单位，浮点精度足够（音游通常用毫秒整数，这里用 double 毫秒）。
## 3. 判定线以「归一化轨道」表示，轨道索引 0..LANES-1，对应屏幕 x 比例。
## 4. 每个音符自带 hold 时长，支持 Tap / Hold / Slide / Flick。

const LANES := 4

enum NoteType { TAP, HOLD, SLIDE, FLICK }

const NOTE_TYPE_NAME := {
	NoteType.TAP: "TAP",
	NoteType.HOLD: "HOLD",
	NoteType.SLIDE: "SLIDE",
	NoteType.FLICK: "FLICK",
}

class Note:
	var time: float = 0.0        # 判定时刻（秒）
	var lane: int = 0            # 轨道索引
	var type: int = NoteType.TAP
	var hold_time: float = 0.0    # HOLD 持续时长（秒）
	var end_time: float = 0.0    # = time + hold_time
	var judgement: int = -1      # 判定结果：-1 未判定 / 0 PERFECT / 1 GREAT / 2 GOOD / 3 MISS
	var holding: bool = false
	var hold_broken: bool = false
	## 双轨（悖论模式）标记：0=主轨, 1=副轨
	var track: int = 0
	## 音符来向（Phigros 式）：true=从判定线上方落下，false=从下方浮上
	var above: bool = true
	## 判定视觉抖动种子
	var seed: int = 0

	func _init(t: float = 0.0, l: int = 0, ty: int = NoteType.TAP, ht: float = 0.0) -> void:
		time = t
		lane = l
		type = ty
		hold_time = ht
		end_time = t + ht

	func is_hold() -> bool:
		return type == NoteType.HOLD

	func is_judged() -> bool:
		return judgement >= 0


class ChartData:
	var id: String = ""
	var title: String = ""
	var title_cn: String = ""
	var artist: String = ""
	var composer: String = ""     # 原曲作者（用于版权标注）
	var license: String = ""
	var bpm: float = 120.0
	var offset: float = 0.0       # 音频起始偏移（秒）
	var difficulty: int = 7       # 1..16
	var character: String = "linche"
	var audio_path: String = ""
	var preview_start: float = 0.0
	var notes: Array[Note] = []
	var bgm_gain_db: float = 0.0
	var story_chapter: String = ""
	var notes_count: int = 0
	## 一章多曲：曲目在本章中的槽位（0 = 主线曲，其余为附加曲）
	var slot: int = 0
	## 判定线编排（原始字典，运行时由 StageDirector 求值驱动）
	var tracks: Array = []
	## 演出事件（原始字典）
	var events: Array = []

	func duration() -> float:
		var d := 0.0
		for n in notes:
			d = maxf(d, n.end_time)
		return d


var data := ChartData.new()


func load_from_dict(d: Dictionary) -> bool:
	data = ChartData.new()
	data.id = d.get("id", "")
	data.title = d.get("title", "Untitled")
	data.title_cn = d.get("title_cn", "")
	data.artist = d.get("artist", "")
	data.composer = d.get("composer", d.get("artist", ""))
	data.license = d.get("license", "")
	data.bpm = float(d.get("bpm", 120.0))
	data.offset = float(d.get("offset", 0.0))
	data.difficulty = int(d.get("difficulty", 7))
	data.character = d.get("character", "linche")
	data.audio_path = d.get("audio", "")
	data.preview_start = float(d.get("preview_start", 0.0))
	data.story_chapter = d.get("chapter", "")
	data.bgm_gain_db = float(d.get("bgm_gain_db", 0.0))
	data.slot = int(d.get("slot", 0))
	# 判定线编排与演出事件：原样保留，运行时由 StageDirector 求值
	data.tracks = d.get("tracks", [])
	data.events = d.get("events", [])

	data.notes.clear()
	for nd in d.get("notes", []):
		var n := Note.new(
			float(nd.get("t", 0.0)),
			int(nd.get("lane", 0)),
			int(nd.get("type", NoteType.TAP)),
			float(nd.get("hold", 0.0))
		)
		n.track = int(nd.get("track", 0))
		# Phigros 式来向：默认从上方落下；"above": false 表示从判定线下方浮上
		n.above = bool(nd.get("above", true))
		n.seed = hash("%d_%d" % [int(n.time * 1000.0), n.lane])
		data.notes.append(n)

	data.notes.sort_custom(func(a, b): return a.time < b.time)
	data.notes_count = data.notes.size()
	return true


func to_dict() -> Dictionary:
	var arr := []
	for n in data.notes:
		var nd := {"t": snappedf(n.time, 0.0001), "lane": n.lane, "type": n.type}
		if n.hold_time > 0.0:
			nd["hold"] = snappedf(n.hold_time, 0.0001)
		if n.track != 0:
			nd["track"] = n.track
		if not n.above:
			nd["above"] = false
		arr.append(nd)
	return {
		"id": data.id, "title": data.title, "title_cn": data.title_cn,
		"artist": data.artist,
		"composer": data.composer, "license": data.license,
		"bpm": data.bpm, "offset": data.offset, "difficulty": data.difficulty,
		"character": data.character, "audio": data.audio_path,
		"preview_start": data.preview_start, "chapter": data.story_chapter,
		"slot": data.slot,
		"bgm_gain_db": data.bgm_gain_db, "notes": arr,
		"tracks": data.tracks, "events": data.events,
	}


## 统计：各类型音符数量
func note_type_counts() -> Dictionary:
	var c := {NoteType.TAP: 0, NoteType.HOLD: 0, NoteType.SLIDE: 0, NoteType.FLICK: 0}
	for n in data.notes:
		c[n.type] = c.get(n.type, 0) + 1
	return c


## 密度：每秒音符数（用于难度评估与 UI 展示）
func note_density() -> float:
	var dur := data.duration()
	if dur <= 0.0:
		return 0.0
	return float(data.notes.size()) / dur
