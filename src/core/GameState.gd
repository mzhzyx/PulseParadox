extends Node
## 全局 Autoload：游戏状态、设置、存档、音频总线
##
## Pulse Paradox / 脉搏悖论
## Copyright (c) 2026 mzhzyx. Licensed under MIT.

signal settings_changed
signal resonance_changed(value: float)
signal combo_changed(combo: int)

const SAVE_PATH := "user://pulse_paradox_save.json"
const SETTINGS_PATH := "user://settings.json"

## 音频总线名
const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

enum Judgement { PERFECT, GREAT, GOOD, MISS }

const JUDGE_LABEL := {
	Judgement.PERFECT: "PERFECT",
	Judgement.GREAT: "GREAT",
	Judgement.GOOD: "GOOD",
	Judgement.MISS: "MISS",
}

const JUDGE_SCORE := {
	Judgement.PERFECT: 1000,
	Judgement.GREAT: 700,
	Judgement.GOOD: 300,
	Judgement.MISS: 0,
}

const JUDGE_COLOR := {
	Judgement.PERFECT: Color(0.980, 0.776, 0.322),   # 金
	Judgement.GREAT: Color(0.259, 0.839, 0.918),     # 青
	Judgement.GOOD: Color(0.353, 0.878, 0.588),      # 绿
	Judgement.MISS: Color(0.937, 0.376, 0.400),      # 红
}

var settings := {
	"music_volume": 0.8,
	"sfx_volume": 0.9,
	"offset_ms": 0.0,
	"note_speed": 1.0,
	"character": "linche",
	"fullscreen": false,
	"imported_chart_path": "",
	# 会话定位（非偏好项，但复用同一存储，便于跨场景传递）
	"last_chapter": "ch0",
	"last_song": "",
	"last_slot": 0,
	"story_only": false,
	# 各章节剧情是否已读（"ch1": true）
	"story_read": {},
	# 上次游玩难度档（0/1/2 → 简单/普通/困难）
	"diff_tier": 1,
}

## 玩家进度
var progress := {
	"unlocked_chapters": ["ch0"],
	"chapter_progress": {},      # chapter_id -> {best_score, best_rank, played}
	"song_progress": {},         # song_id -> {best_score, best_rank, played, cleared}
	"unlocked_songs": [],        # 显式解锁的曲目 id（正常流程靠前置通关自动解锁）
	"story_seen": [],            # 已读剧情节点
	"resonance_total": 0,
}

## 本局状态
var current_score := 0
var current_combo := 0
var max_combo := 0
var current_resonance := 0.0    # 0..1，共鸣值
var paradox_mode := false
var song_length := 0.0
var chart_title := ""
var chart_artist := ""
## 本局判定计数（Phigros 式结算页需要逐项统计）
var judge_counts := {0: 0, 1: 0, 2: 0, 3: 0}
## 本局是否曾断连（用于 FULL COMBO 判定）
var had_break := false

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_load_settings()
	_load_progress()
	_apply_audio()


func _process(_delta: float) -> void:
	if current_combo != 0:
		pass


# ---------------------------------------------------------------- 设置

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) == TYPE_DICTIONARY:
		for k in data.keys():
			if settings.has(k):
				settings[k] = data[k]


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(settings, "  "))
	f.close()


func set_setting(key: String, value) -> void:
	if not settings.has(key):
		return
	settings[key] = value
	save_settings()
	_apply_audio()
	settings_changed.emit()


func apply_audio() -> void:
	_apply_audio()


func _apply_audio() -> void:
	_set_bus_volume(BUS_MUSIC, settings["music_volume"])
	_set_bus_volume(BUS_SFX, settings["sfx_volume"])


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.0, 1.0)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


# ---------------------------------------------------------------- 存档

func _load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) == TYPE_DICTIONARY:
		for k in data.keys():
			progress[k] = data[k]


func save_progress() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(progress, "  "))
	f.close()


func unlock_chapter(id: String) -> void:
	if not id in progress["unlocked_chapters"]:
		progress["unlocked_chapters"].append(id)
		save_progress()


func mark_story_seen(node_id: String) -> void:
	if not node_id in progress["story_seen"]:
		progress["story_seen"].append(node_id)
		save_progress()


func record_chapter_result(chapter_id: String, score: int, rank: String) -> void:
	var cp: Dictionary = progress["chapter_progress"].get(chapter_id, {})
	var best: int = cp.get("best_score", 0)
	cp["best_score"] = maxi(best, score)
	cp["best_rank"] = rank
	cp["played"] = cp.get("played", 0) + 1
	progress["chapter_progress"][chapter_id] = cp
	progress["resonance_total"] = progress.get("resonance_total", 0) + maxi(0, score / 100)
	save_progress()


## 单曲成绩记录（一章多曲的核心：每首歌各自记分、各自解锁）
func record_song_result(song_id: String, chapter_id: String, score: int, rank: String) -> void:
	if song_id == "":
		return
	var sp: Dictionary = progress.get("song_progress", {}).get(song_id, {})
	var best: int = int(sp.get("best_score", 0))
	sp["best_score"] = maxi(best, score)
	sp["best_rank"] = rank
	sp["played"] = int(sp.get("played", 0)) + 1
	sp["cleared"] = true
	sp["chapter"] = chapter_id
	if not progress.has("song_progress"):
		progress["song_progress"] = {}
	progress["song_progress"][song_id] = sp
	progress["resonance_total"] = int(progress.get("resonance_total", 0)) + maxi(0, score / 100)
	# 章节汇总：该章全部曲目中最高分
	var cp: Dictionary = progress["chapter_progress"].get(chapter_id, {})
	if score > int(cp.get("best_score", 0)):
		var chapter_best := 0
		for k in progress["song_progress"].keys():
			var e: Dictionary = progress["song_progress"][k]
			if str(e.get("chapter", "")) == chapter_id:
				chapter_best = maxi(chapter_best, int(e.get("best_score", 0)))
		cp["best_score"] = maxi(chapter_best, score)
		cp["best_rank"] = rank
	cp["played"] = int(cp.get("played", 0)) + 1
	progress["chapter_progress"][chapter_id] = cp
	save_progress()


## 曲目是否已解锁：slot 0 跟随章节；slot N 需同章 slot N-1 已通关
func song_unlocked(chapter_id: String, song_id: String, slot: int) -> bool:
	if slot <= 0:
		return chapter_id in progress.get("unlocked_chapters", ["ch0"])
	if song_id in progress.get("unlocked_songs", []):
		return true
	var sp: Dictionary = progress.get("song_progress", {}).get(song_id, {})
	if int(sp.get("played", 0)) > 0:
		return true
	var req := ChartLibrary.song_unlock_requires(chapter_id, slot)
	if req != "":
		var rp: Dictionary = progress.get("song_progress", {}).get(req, {})
		return int(rp.get("played", 0)) > 0
	return false


# ---------------------------------------------------------------- 判定反馈

## 由判定层调用
func report_judgement(j: int, note_type: int) -> void:
	var label: String = JUDGE_LABEL[j]
	judge_counts[j] = int(judge_counts.get(j, 0)) + 1
	match j:
		Judgement.MISS:
			current_combo = 0
			had_break = true
			current_resonance = maxf(0.0, current_resonance - 0.05)
		_:
			current_combo += 1
			max_combo = maxi(max_combo, current_combo)
			current_score += JUDGE_SCORE[j]
			# 共鸣值：PERFECT 增长最快，连击有加成
			var gain := 0.012
			if j == Judgement.PERFECT:
				gain = 0.02
			elif j == Judgement.GREAT:
				gain = 0.014
			elif j == Judgement.GOOD:
				gain = 0.008
			gain *= 1.0 + minf(float(current_combo) / 100.0, 0.6)
			current_resonance = minf(1.0, current_resonance + gain)
			if current_resonance >= 1.0 and not paradox_mode:
				paradox_mode = true
	combo_changed.emit(current_combo)
	resonance_changed.emit(current_resonance)


func reset_session() -> void:
	current_score = 0
	current_combo = 0
	max_combo = 0
	current_resonance = 0.0
	paradox_mode = false
	judge_counts = {0: 0, 1: 0, 2: 0, 3: 0}
	had_break = false


## FULL COMBO / ALL PERFECT 判定（Phigros 式标记）
func combo_flags() -> Dictionary:
	var perfect: int = int(judge_counts.get(0, 0))
	var miss: int = int(judge_counts.get(3, 0))
	var bad := 0  # 本作为 4 档判定，无独立 BAD
	return {
		"full_combo": not had_break and miss == 0,
		"all_perfect": perfect > 0 and miss == 0 and int(judge_counts.get(1, 0)) == 0
			and int(judge_counts.get(2, 0)) == 0,
	}


## 依据分数与准度给出评级
func compute_rank(score: int, accuracy: float, max_combo: int) -> String:
	if accuracy >= 0.99 and max_combo > 0:
		return "SS"
	elif accuracy >= 0.97:
		return "S"
	elif accuracy >= 0.93:
		return "A"
	elif accuracy >= 0.85:
		return "B"
	elif accuracy >= 0.70:
		return "C"
	elif accuracy >= 0.50:
		return "D"
	return "E"


## 伪随机（游戏内可复现随机用）
func randf() -> float:
	return _rng.randf()


func randf_range(a: float, b: float) -> float:
	return _rng.randf_range(a, b)
