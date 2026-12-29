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

## 判定档位：对齐 Phigros 的 PERFECT / GOOD / BAD / MISS
## 连击规则（Phigros 一致）：PERFECT、GOOD、BAD 都不断连击，只有 MISS 断。
enum Judgement { PERFECT, GOOD, BAD, MISS }

const JUDGE_LABEL := {
	Judgement.PERFECT: "PERFECT",
	Judgement.GOOD: "GOOD",
	Judgement.BAD: "BAD",
	Judgement.MISS: "MISS",
}

## 单音符得分权重（Phigros 近似：1.0 / 0.65 / 0.30 / 0）
const JUDGE_SCORE := {
	Judgement.PERFECT: 1000,
	Judgement.GOOD: 650,
	Judgement.BAD: 300,
	Judgement.MISS: 0,
}

## 准度权重：与得分权重同源，ACC = Σ权重 / 总物量
const ACC_WEIGHT := [1.0, 0.65, 0.30, 0.0]

## 评级阈值（Phigros 习惯：φ 需 All Perfect，其余按准度切档）
## φ = 100% 准度且无 MISS / GOOD / BAD；V/S/A/B/C 按准度；F 为兜底
const RANK_THRESHOLDS := {
	"V": 0.96,
	"S": 0.92,
	"A": 0.88,
	"B": 0.80,
	"C": 0.70,
}

const JUDGE_COLOR := {
	Judgement.PERFECT: Color(1.0, 0.8235, 0.2902),   # 金
	Judgement.GOOD: Color(0.3412, 0.9490, 1.0),      # 青
	Judgement.BAD: Color(1.0, 0.3098, 0.6392),       # 粉
	Judgement.MISS: Color(1.0, 0.3569, 0.4157),      # 红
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
	# 上次游玩难度档（0=EZ 1=HD 2=IN 3=AT）
	"diff_tier": 1,
	# 收藏曲目 id 列表（收藏筛选用）
	"favorites": [],
	# 每曲上次选用的难度档：song_id -> tier
	"diff_pref": {},
	# 跳过剧情直接进选曲（主页「游戏」入口）
	"skip_story": false,
	# 跳过选曲页直接进难度确认（收藏页直选某曲时用）
	"direct_song": "",
	# 上一轮选曲页带出的 AUTO 演示开关（跨场景传给 ChapterFlow）
	"auto_demo": false,
	# 上一次实际游玩的曲目（主页「上次游玩」卡）
	"recent_song": "",
	"recent_slot": 0,
	"recent_tier": 1,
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
## 本谱面总物量（打分归一化基准，由 GameScene 在开局写入）
var chart_note_count := 0

## 调试直跳配置（仅存在 user://debug_autoplay.json 时非空）。
## 用于内存/性能剖析时跳过 UI 点击直达游玩；正式包不携带该文件 → 恒为空。
var debug_cfg: Dictionary = {}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_load_settings()
	_load_progress()
	_load_debug_cfg()
	_apply_audio()


## 读取调试直跳配置：{"song": "...", "tier": 1, "auto": true}
## 仅在 debug 构建下读取；正式包 debug_cfg 恒为空，杜绝误触发。
func _load_debug_cfg() -> void:
	if not OS.is_debug_build():
		return
	const P := "user://debug_autoplay.json"
	if not FileAccess.file_exists(P):
		return
	var f := FileAccess.open(P, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY:
		debug_cfg = d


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


# ---------------------------------------------------------------- 收藏 / 难度偏好

func is_favorite(song_id: String) -> bool:
	return song_id in settings.get("favorites", [])


## 切换收藏，返回切换后的状态
func toggle_favorite(song_id: String) -> bool:
	var favs: Array = settings.get("favorites", [])
	if song_id in favs:
		favs.erase(song_id)
	else:
		favs.append(song_id)
	settings["favorites"] = favs
	save_settings()
	settings_changed.emit()
	return song_id in favs


func favorite_count() -> int:
	return settings.get("favorites", []).size()


## 每曲上次选用的难度档（无记录时回落到全局 diff_tier）
func diff_pref_for(song_id: String) -> int:
	var prefs: Dictionary = settings.get("diff_pref", {})
	if prefs.has(song_id):
		return int(prefs[song_id])
	return int(settings.get("diff_tier", 1))


func set_diff_pref(song_id: String, tier: int) -> void:
	var prefs: Dictionary = settings.get("diff_pref", {})
	prefs[song_id] = tier
	settings["diff_pref"] = prefs
	settings["diff_tier"] = tier
	save_settings()
	settings_changed.emit()


## 记录「最近一次游玩」（主页快捷继续卡用）
func mark_recent(song_id: String, slot: int, tier: int) -> void:
	settings["recent_song"] = song_id
	settings["recent_slot"] = slot
	settings["recent_tier"] = tier
	settings["last_song"] = song_id
	settings["last_slot"] = slot
	save_settings()


# ---------------------------------------------------------------- RKS

## 单曲 RKS：Phigros 近似公式 —— 等级 + 准度系数 × 等级 × 定数权重
## 用「该曲最佳准度对应的评级」换算出 0..1 的表现系数。
static func song_rks(level: int, acc: float, cleared: bool) -> float:
	if not cleared:
		return 0.0
	var acc_pct := clampf(acc, 0.0, 1.0) * 100.0
	# 95% 以上按 (acc - 95) 的每 0.5% 折算 0.01，再叠等级权重
	var base := float(level) * ((acc_pct - 55.0) / 45.0 if acc_pct > 55.0 else 0.0)
	return maxf(0.0, base * 1.0 + float(level) * 0.4 * clampf(acc_pct / 100.0, 0.0, 1.0))


## 账号 RKS = 最佳 27 曲 RKS 的平均值（不足 27 时全部参与平均）
func account_rks() -> float:
	var best: Array = []
	var sp: Dictionary = progress.get("song_progress", {})
	var charts: Array = ChartLibrary.all_charts()
	var acc_cache := {}   # song_id -> 近似准度（按 best_score 换算）
	for c in charts:
		var sid := str(c.get("id", ""))
		var e: Dictionary = sp.get(sid, {})
		if int(e.get("best_score", 0)) <= 0:
			continue
		# 用 best_score 反推准度：score ≈ 1,000,000 × (0.9 × acc + 0.1 × combo_ratio)
		# 这里取保守近似，只用于展示 RKS，不需要精确。
		acc_cache[sid] = _score_to_acc(int(e.get("best_score", 0)))
	var lvl := 0
	for c in charts:
		var sid := str(c.get("id", ""))
		if not acc_cache.has(sid):
			continue
		lvl = int(c.get("difficulty", 8))
		best.append(song_rks(lvl, float(acc_cache[sid]), true))
	if best.is_empty():
		return 0.0
	best.sort()
	best.reverse()
	var take: int = mini(27, best.size())
	var sum := 0.0
	for i in take:
		sum += float(best[i])
	return sum / float(take)


func _score_to_acc(score: int) -> float:
	# 反推：score = 1.0e6 × (0.9 × acc + 0.1 × ratio)，ratio 未知但 ≤1。
	# 取 ratio=1 的下界估算，得到保守 acc。
	var v := float(score) / float(SCORE_MAX)
	var acc := (v - (1.0 - SCORE_NOTE_RATIO)) / SCORE_NOTE_RATIO
	return clampf(acc, 0.0, 1.0)


# ---------------------------------------------------------------- 判定反馈

## Phigros 式总分：1,000,000 = 90% 音符权重 + 10% 连击
const SCORE_MAX := 1000000
const SCORE_NOTE_RATIO := 0.90


## 由判定层调用
func report_judgement(j: int, note_type: int) -> void:
	judge_counts[j] = int(judge_counts.get(j, 0)) + 1
	# Phigros 连击规则：PERFECT / GOOD / BAD 不断连击，只有 MISS 断
	if j == Judgement.MISS:
		current_combo = 0
		had_break = true
		current_resonance = maxf(0.0, current_resonance - 0.05)
	else:
		current_combo += 1
		max_combo = maxi(max_combo, current_combo)
		# 共鸣值：PERFECT 增长最快，连击有加成
		var gain := 0.010
		if j == Judgement.PERFECT:
			gain = 0.02
		elif j == Judgement.GOOD:
			gain = 0.012
		elif j == Judgement.BAD:
			gain = 0.005
		gain *= 1.0 + minf(float(current_combo) / 100.0, 0.6)
		current_resonance = minf(1.0, current_resonance + gain)
		if current_resonance >= 1.0 and not paradox_mode:
			paradox_mode = true
	_add_score(j)
	combo_changed.emit(current_combo)
	resonance_changed.emit(current_resonance)


## 把一次判定折算成分数增量（归一化到 1,000,000 满分）
func _add_score(j: int) -> void:
	var n := maxi(1, chart_note_count)
	var note_max := float(SCORE_MAX) * SCORE_NOTE_RATIO / float(n)
	var combo_max := float(SCORE_MAX) * (1.0 - SCORE_NOTE_RATIO) / float(n)
	var gain := note_max * float(ACC_WEIGHT[j])
	# 连击分只在不断连时给，且随连击深度递增
	if j != Judgement.MISS:
		var ratio := clampf(float(current_combo) / (float(n) * 0.7), 0.0, 1.0)
		gain += combo_max * ratio
	current_score = mini(SCORE_MAX, current_score + int(round(gain)))


func reset_session() -> void:
	current_score = 0
	current_combo = 0
	max_combo = 0
	current_resonance = 0.0
	paradox_mode = false
	judge_counts = {0: 0, 1: 0, 2: 0, 3: 0}
	had_break = false

## FULL COMBO / ALL PERFECT 判定（Phigros 式标记）
## FULL COMBO = 无 MISS（PERFECT/GOOD/BAD 均不断连）
## ALL PERFECT = 全 PERFECT（对应评级 φ）
func combo_flags() -> Dictionary:
	var perfect: int = int(judge_counts.get(0, 0))
	var good: int = int(judge_counts.get(1, 0))
	var bad: int = int(judge_counts.get(2, 0))
	var miss: int = int(judge_counts.get(3, 0))
	return {
		"full_combo": not had_break and miss == 0,
		"all_perfect": perfect > 0 and good == 0 and bad == 0 and miss == 0,
		"has_miss": miss > 0,
	}


## 依据准度给出评级：φ / V / S / A / B / C
## φ 需要 All Perfect（零 MISS 零 GOOD 零 BAD）；其余按准度切档。
func compute_rank(score: int, accuracy: float, max_combo: int) -> String:
	var flags := combo_flags()
	if bool(flags["all_perfect"]) and max_combo > 0:
		return "φ"
	if accuracy >= float(RANK_THRESHOLDS["V"]):
		return "V"
	elif accuracy >= float(RANK_THRESHOLDS["S"]):
		return "S"
	elif accuracy >= float(RANK_THRESHOLDS["A"]):
		return "A"
	elif accuracy >= float(RANK_THRESHOLDS["B"]):
		return "B"
	elif accuracy >= float(RANK_THRESHOLDS["C"]):
		return "C"
	return "F"


## 伪随机（游戏内可复现随机用）
func randf() -> float:
	return _rng.randf()


func randf_range(a: float, b: float) -> float:
	return _rng.randf_range(a, b)
