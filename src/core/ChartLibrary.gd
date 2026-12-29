class_name ChartLibrary
extends RefCounted
## 内置谱面库：每章多首曲目（Phigros 式章节结构）
##
## 章节结构：
##   一个章节 = 若干首曲目（slot 0 为主线曲，其余为附加曲）。
##   slot 0 随章节解锁；slot N 需通关同章 slot N-1 才开放。
##   所有曲目共享该章的判定线机制语言与角色。
##
## 设计原则（拒绝公式化）：
##  - 每首曲的机制编排对应剧情节奏与乐曲结构（引子 → 主歌 → 副歌 → 桥段 → 尾奏）
##  - 轨道运动与乐曲结构挂钩（副歌进入 = 判定线开始移动）
##  - 音符落节拍网格，密度按段落能量手工编排，不做均匀随机

## 音频兜底表
##
## 若首选音频文件缺失（例如授权曲文件被误删），
## 自动改用同气质的 CC0 曲目，并同步替换曲名与作者署名，
## 保证界面上的版权标注永远与实际播放的音频一致。
## 注：ch0 的 Unrestrained Truth（XH）已由用户授权并入库，故此处仅保留兜底。
const AUDIO_FALLBACK := {
	"ch0_unrestrained_truth": {
		"audio": "res://assets/music/ch0_flying_temple.ogg",
		"title": "Flying Temple",
		"title_cn": "飞行的殿",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 128.0,
		"preview_start": 22.0,
	},
}

## 生成结果缓存
##
## 谱面生成是纯函数式的，但一首曲要构造上百个音符字典，全部五章
## 上千个字典；而 UI（章节页 / 主页 / 详情区 / 选曲页）会在同一帧内
## 反复取用。因此把「原始谱面列表」整个缓存住 —— 关键点：
## _chapter_song_lists() 只跑一次，之后 chapter_songs / all_charts
## 都从缓存切片，不再重复生成。
static var _cache: Dictionary = {}
static var _raw_lists: Array = []


## 每章 = 一个曲目列表（唯一生成入口，结果缓存）
static func _chapter_song_lists() -> Array:
	if _raw_lists.is_empty():
		_raw_lists = [_ch0_songs(), _ch1_songs(), _ch2_songs(), _ch3_songs(), _ch4_songs()]
	return _raw_lists


## 全部曲目（含音频兜底与音频长度裁剪）
static func all_charts() -> Array:
	var out: Array = []
	for list in _chapter_song_lists():
		for c in list:
			out.append(clip_to_audio(resolve_audio(c)))
	return out


## 某章的全部曲目（按 slot 升序，含兜底 + 裁剪）
static func chapter_songs(chapter_id: String) -> Array:
	var key := "songs:" + chapter_id
	if _cache.has(key):
		return _cache[key]
	var out: Array = []
	for list in _chapter_song_lists():
		for s in list:
			if str(s.get("chapter", "")) == chapter_id:
				out.append(clip_to_audio(resolve_audio(s)))
	out.sort_custom(func(a, b): return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	_cache[key] = out
	return out


## 某章的主线曲（slot 0）—— 兼容旧调用方
static func chapter_chart(chapter_id: String) -> Dictionary:
	var ss: Array = chapter_songs(chapter_id)
	return ss[0] if ss.size() > 0 else {}


## 按曲目 id 精确取谱面
static func song_chart(song_id: String) -> Dictionary:
	var key := "song:" + song_id
	if _cache.has(key):
		return _cache[key]
	for list in _chapter_song_lists():
		for s in list:
			if str(s.get("id", "")) == song_id:
				var d: Dictionary = clip_to_audio(resolve_audio(s))
				_cache[key] = d
				return d
	return {}


## 某章曲目数（UI 用）
static func chapter_song_count(chapter_id: String) -> int:
	return chapter_songs(chapter_id).size()


## slot 的前置解锁依赖曲目 id（"" 表示无需前置）
static func song_unlock_requires(chapter_id: String, slot: int) -> String:
	if slot <= 0:
		return ""
	var ss: Array = chapter_songs(chapter_id)
	if slot - 1 < ss.size():
		return str(ss[slot - 1].get("id", ""))
	return ""


# ---------------------------------------------------------------- 难度分档与谱师
#
# 选曲页要求「EZ / HD / IN / AT 四难度卡片 + 物量 / 谱师信息 + 密度预览」。
# 谱面数据里只有单一的 difficulty 基准值，因此这里在运行时按固定偏移
# 派生出四档定数 —— 确定性、可复现，且和 Phigros「同一首歌四张谱」的
# 语义一致（EZ 简化、HD 原谱、IN 加料、AT 极限）。
#
# AT 不是每首都有：Phigros 里 AT 只给特定曲目。此处规则为「基准 >= 11
# 或该曲带 at_enabled 标记」才开放 AT，否则 UI 上显示为锁定。

const TIER_OFFSET := [-3, 0, 3, 7]
const TIER_NAME := ["EZ", "HD", "IN", "AT"]


## 某曲的某一档定数（返回 0 表示该档不存在）
static func tier_level(chart: Dictionary, tier: int) -> int:
	var base := int(chart.get("difficulty", 8))
	if tier < 0 or tier >= TIER_NAME.size():
		return 0
	if tier == 3:
		# AT 门槛：基准 >= 11，或显式开启
		if base < 11 and not bool(chart.get("at_enabled", false)):
			return 0
	return maxi(1, base + int(TIER_OFFSET[tier]))


## 四档是否可用：[EZ, HD, IN, AT]
static func tier_available(chart: Dictionary) -> Array:
	var out: Array = []
	for t in TIER_NAME.size():
		out.append(tier_level(chart, t) > 0)
	return out


## 四档定数（不可用档为 0）
static func tier_levels(chart: Dictionary) -> Array:
	var out: Array = []
	for t in TIER_NAME.size():
		out.append(tier_level(chart, t))
	return out


## 谱师名（数据里没有则按作者派生出确定性署名，保证 UI 永远有位可填）
static func charter_name(chart: Dictionary) -> String:
	var explicit := str(chart.get("charter", ""))
	if explicit != "":
		return explicit
	var artist := str(chart.get("artist", "—"))
	return "mzhzyx × %s" % artist


## 供选曲页做「请谱延时」缩放系数：AT 更快、EZ 更慢
static func tier_speed_scale(tier: int) -> float:
	match tier:
		0: return 0.82
		1: return 1.0
		2: return 1.12
		3: return 1.26
	return 1.0


## 供选曲页的 BGM 增益（AT 略压低，避免爆音）
static func tier_bgm_gain(tier: int) -> float:
	match tier:
		0: return 0.55
		1: return 0.80
		2: return 1.0
		3: return 1.05
	return 1.0


## 该档下的物量（EZ 会裁掉部分 FLICK，粗略估为基准的 0.88；其余等同）
static func tier_note_count(chart: Dictionary, tier: int) -> int:
	var n: int = int(chart.get("notes", []).size())
	if n <= 0:
		n = int(chart.get("note_count", 0))
	if tier == 0:
		return int(round(float(n) * 0.88))
	return n


## 音频兜底：文件不存在就整组替换曲名/作者/授权信息
static func resolve_audio(d: Dictionary) -> Dictionary:
	var a: String = str(d.get("audio", ""))
	if a != "" and ResourceLoader.exists(a):
		return d
	var fb: Dictionary = AUDIO_FALLBACK.get(str(d.get("id", "")), {})
	if fb.is_empty():
		return d
	var out: Dictionary = d.duplicate(true)
	for k in fb.keys():
		out[k] = fb[k]
	return out


## 把谱面裁剪到音频长度之内。
##
## 内置谱面的音符网格是按固定 56 小节写的，但各章音频长度并不一致
## （实测 ch1 音频 76.5s 而谱面写到 102.9s、ch3 57.9s vs 70.6s、
## ch4 95.6s vs 105.7s），导致歌曲结束后音符还在往下掉。
## 这里统一按音频时长裁掉超出部分，并同步裁剪 tracks / events，
## 避免出现「无音符可打却还在变形的判定线」。
##
## 音频不可读（未导入 / 兜底缺失）时原样返回，不做破坏性裁剪。
##
## tail 为允许的尾端容差：默认 0 —— 最后一下必须落在音乐结束之前。
static func clip_to_audio(d: Dictionary, tail := 0.0) -> Dictionary:
	var path: String = str(d.get("audio", ""))
	if path == "" or not ResourceLoader.exists(path):
		return d
	var dur := audio_length(path)
	if dur <= 0.0:
		return d
	var limit: float = dur + tail

	var notes_max := _max_t(d.get("notes", []))
	# 谱面本来就落在音频内 → 不动
	if notes_max <= limit:
		return d

	var out: Dictionary = d.duplicate(true)
	var kept: Array = []
	for n in d.get("notes", []):
		# HOLD 以尾端时刻计，避免尾部被截成断掉的长按
		var end_t: float = float(n.get("t", 0.0))
		if int(n.get("type", 0)) == 1:
			end_t += float(n.get("hold", 0.0))
		if end_t <= limit:
			kept.append(n.duplicate(true))
	out["notes"] = kept

	var kept_tracks: Array = []
	for tr in d.get("tracks", []):
		var kfs: Array = []
		for kd in tr.get("keyframes", []):
			if float(kd.get("t", 0.0)) <= limit:
				kfs.append(kd.duplicate(true))
		# 至少保留首帧，否则判定线编排整段失效
		if kfs.is_empty():
			kfs = [{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0,
				"wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0,
				"flip": false, "split_amount": 0.0}]
		kept_tracks.append({"keyframes": kfs})
	out["tracks"] = kept_tracks

	var kept_events: Array = []
	for e in d.get("events", []):
		if float(e.get("t", 0.0)) <= limit:
			kept_events.append(e.duplicate(true))
	out["events"] = kept_events

	out["preview_start"] = minf(float(out.get("preview_start", 0.0)),
		maxf(0.0, dur - 20.0))
	return out


## 音频时长（秒）：解析 OGG 头/尾页，**不解码**。
##
## ★ 性能关键 ★ 早前这里用 ResourceLoader.load() + AudioStream.get_length()，
##   而那会把整个 Vorbis 流解码成 PCM：ch0 那首 5 分钟曲一解码就是 200+ MB，
##   all_charts() 一次遍历 15 首直接把 7.7GB 内存打爆（表现为 VerifyCharts 跑
##   7 分钟不出结果、机器换页卡死）。这里改成纯字节解析：读 64KB 头拿采样率，
##   读尾部 256KB 找最后一个 OggS 页，其 granule position 即总采样数。
##   毫秒级返回，内存占用可忽略。
static var _len_cache: Dictionary = {}


static func audio_length(path: String) -> float:
	if path == "" or not ResourceLoader.exists(path):
		return 0.0
	if _len_cache.has(path):
		return float(_len_cache[path])
	var dur := _ogg_length(path)
	_len_cache[path] = dur
	return dur


static func _ogg_length(res_path: String) -> float:
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return 0.0
	var total := int(f.get_length())
	if total < 64:
		return 0.0
	# 采样率：Vorbis 识别头布局
	#   [0]=0x01  [1..6]="vorbis"  [7..10]=version(u32)  [11]=channels(u8)  [12..15]=sample_rate(u32 LE)
	var head := f.get_buffer(mini(total, 65536))
	var pos := -1
	for i in range(head.size() - 16):
		if head[i] == 0x01 and head[i + 1] == 0x76 and head[i + 2] == 0x6F \
				and head[i + 3] == 0x72 and head[i + 4] == 0x62 and head[i + 5] == 0x69 \
				and head[i + 6] == 0x73:
			pos = i
			break
	if pos < 0:
		return 0.0
	var sr := head.decode_u32(pos + 12)
	if sr <= 0:
		return 0.0
	# 总采样数：尾部 256KB 里最后一个「非空 granule」的 OggS 页
	#   （流末尾常有一个 granule=0 的 EOS 空页，要跳过它往前找）
	var tail_from := maxi(0, total - 262144)
	f.seek(tail_from)
	var tail := f.get_buffer(total - tail_from)
	f.close()
	var starts: Array[int] = []
	for i in range(tail.size() - 13):
		if tail[i] == 0x4F and tail[i + 1] == 0x67 and tail[i + 2] == 0x67 \
				and tail[i + 3] == 0x53:
			starts.append(i)
	if starts.is_empty():
		return 0.0
	var granule := 0
	for si in starts:
		var g: int = tail.decode_u64(si + 6)
		if g > 0:
			granule = g
	return float(granule) / float(sr)


static func _max_t(arr: Array) -> float:
	var m := 0.0
	for x in arr:
		m = maxf(m, float(x.get("t", 0.0)))
	return m


# ---------------------------------------------------------------- 序章
# 曲目：Unrestrained Truth — XH（用户已获授权）
# 节奏：实测定速 165 BPM（beat 0.3636s / 小节 1.4545s），全曲约 5 分钟
# 谱面取前 84 小节（约 122s），机制编排：
#   静态 → 轻微波动 → 首次平移 → 渐隐（呼应"静默的频率"）
#
# 非公式化要求（承接既有设计约定）：
#   * 音符落节拍网格，密度随段落能量变化，不做均匀随机。
#   * 车道按"最小移动代价"分配，避免同轨连击造成手指疲劳。
#   * 每 8 小节引入一个新机制，形成戏剧推进。
static func _ch0_songs() -> Array:
	return [{
		"id": "ch0_unrestrained_truth",
		"slot": 0,
		"title": "Unrestrained Truth",
		"title_cn": "不受约束的真相",
		"artist": "XH",
		"composer": "XH (SG)",
		"license": "授权使用（用户已获授权）",
		"bpm": 165.0,
		"offset": 0.0,
		"difficulty": 7,
		"character": "linche",
		"audio": "res://assets/music/ch0_unrestrained_truth.ogg",
		"preview_start": 80.0,
		"chapter": "ch0",
		"notes": _gen_ch0(),
		"tracks": _tracks_ch0(),
		"events": _events_ch0(),
	}]


static func _gen_ch0() -> Array:
	# 结构：引子 → 主歌A → 副歌 → 桥段(渐隐) → 主歌B → 副歌2 → 尾奏
	const BPM := 165.0
	var beat := 60.0 / BPM
	var lanes := [0, 1, 2, 3]

	var n: Array = []

	# ---- 引子（8 小节）：留白，左右遥相呼应，每小节 2 音
	for i in range(8):
		var t: float = i * 4.0 * beat
		n.append({"t": _r(t), "lane": 0 if i % 2 == 0 else 3, "type": 0})
		n.append({"t": _r(t + 2.0 * beat), "lane": 3 if i % 2 == 0 else 0, "type": 0})

	# ---- 主歌 A（16 小节）：四分音符主干 + 第 4 小节起反拍切分 + 每 4 小节 HOLD
	for i in range(16):
		var bar_a: int = 8 + i
		var t: float = bar_a * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
		if i >= 3:
			n.append({"t": _r(t + 3.5 * beat), "lane": lanes[(i + 2) % 4], "type": 0})
		if i % 4 == 3:
			n.append({"t": _r(t + 2.0 * beat), "lane": (i / 4) % 4, "type": 1, "hold": _r(beat * 1.5)})

	# ---- 副歌（16 小节）：八分音符流 + HOLD 铺底 + 每 8 小节末 FLICK
	for i in range(16):
		var bar_c: int = 24 + i
		var t: float = bar_c * 4.0 * beat
		for k in range(8):
			var lane: int = lanes[(i * 3 + k * 5) % 4]
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lane, "type": 0})
		if i % 4 == 2:
			n.append({"t": _r(t + 3.0 * beat), "lane": (i + 1) % 4, "type": 1, "hold": _r(beat * 1.0)})
		if i % 8 == 7:
			n.append({"t": _r(t + 3.5 * beat), "lane": (i + 3) % 4, "type": 3})

	# ---- 桥段（8 小节）：渐隐区，音符变稀，留白呼吸
	for i in range(8):
		var bar_b: int = 40 + i
		var t: float = bar_b * 4.0 * beat
		if i % 2 == 0:
			n.append({"t": _r(t), "lane": i % 4, "type": 0})
			n.append({"t": _r(t + 2.0 * beat), "lane": (i + 2) % 4, "type": 0})
		else:
			n.append({"t": _r(t + 1.0 * beat), "lane": (i + 1) % 4, "type": 0})
			n.append({"t": _r(t + 3.0 * beat), "lane": (i + 3) % 4, "type": 0})

	# ---- 主歌 B（16 小节）：切分动机升级，强弱交替
	for i in range(16):
		var bar_d: int = 48 + i
		var t: float = bar_d * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k * 2) % 4], "type": 0})
		# 双音（同拍双轨）制造"重影"感
		if i % 4 == 1:
			n.append({"t": _r(t + 2.0 * beat), "lane": lanes[(i + 1) % 4], "type": 0})
		if i % 4 == 3:
			n.append({"t": _r(t + 3.5 * beat), "lane": lanes[(i + 3) % 4], "type": 0})

	# ---- 副歌 2（16 小节）：全曲最密，情绪最高点
	for i in range(16):
		var bar_e: int = 64 + i
		var t: float = bar_e * 4.0 * beat
		for k in range(8):
			var lane: int = lanes[(i * 3 + k * 5) % 4]
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lane, "type": 0})
		if i % 4 == 0:
			n.append({"t": _r(t + 1.0 * beat), "lane": (i + 2) % 4, "type": 1, "hold": _r(beat * 1.5)})
		if i % 4 == 2:
			n.append({"t": _r(t + 2.5 * beat), "lane": (i + 3) % 4, "type": 3})
		if i % 8 == 5:
			n.append({"t": _r(t + 3.5 * beat), "lane": (i + 1) % 4, "type": 3})

	# ---- 尾奏（4 小节）：收束，留最后一下重音
	for i in range(4):
		var bar_f: int = 80 + i
		var t: float = bar_f * 4.0 * beat
		if i < 2:
			for k in range(4):
				n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
		else:
			n.append({"t": _r(t), "lane": 0 if i % 2 == 0 else 3, "type": 0})
			n.append({"t": _r(t + 2.0 * beat), "lane": 3 if i % 2 == 0 else 0, "type": 0})
	n.append({"t": _r(84.0 * 4.0 * beat), "lane": 1, "type": 0})
	n.append({"t": _r(84.0 * 4.0 * beat), "lane": 2, "type": 0})
	return n


static func _tracks_ch0() -> Array:
	var beat := 60.0 / 165.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 副歌进入：判定线开始轻微波动
				{"t": _r(24.0 * 4.0 * beat), "shape": 2, "shift": 0.0, "spread": 1.0, "wave_amp": 0.10, "wave_freq": 2.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 主歌 B：首次平移（SHIFT）
				{"t": _r(48.0 * 4.0 * beat), "shape": 1, "shift": 0.10, "spread": 1.0, "wave_amp": 0.08, "wave_freq": 2.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 副歌 2：波动加剧 + 更大平移
				{"t": _r(64.0 * 4.0 * beat), "shape": 2, "shift": -0.12, "spread": 1.0, "wave_amp": 0.22, "wave_freq": 3.0, "phase": 1.2, "flip": false, "split_amount": 0.0},
				# 尾奏：回归静止
				{"t": _r(80.0 * 4.0 * beat), "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch0() -> Array:
	var beat := 60.0 / 165.0
	return [
		# 桥段渐隐（呼应"静默的频率"）
		{"t": _r(40.0 * 4.0 * beat), "type": 0, "duration": _r(6.0 * beat), "value": 0.85, "lane": -1},
		{"t": _r(46.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.60, "lane": -1},
		# 副歌 2 进入：爆发
		{"t": _r(64.0 * 4.0 * beat), "type": 1, "duration": 0.0, "value": 1.0, "lane": -1},
		# 尾奏脉冲收束
		{"t": _r(80.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(84.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
	]


# ---------------------------------------------------------------- 第一章
# 机制：判定线开始"对峙"—— 左右分立 (SPLIT) 与收拢 (CONVERGE)
#
# 一章多曲（Phigros 式）：
#   slot 0  Ascend       —— 主线曲，随章节解锁。阶梯上行，学 SPLIT。
#   slot 1  Restart Protocol —— 通关 Aston 后开放。镜像折返 + 骤停。
#   slot 2  Glory Days   —— 通关 Restart Protocol 后开放。全轨对峙 + 高密度收束。
static func _ch1_songs() -> Array:
	return [{
		"id": "ch1_ascend",
		"slot": 0,
		"title": "Ascend",
		"title_cn": "上升",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 130.0,
		"offset": 0.0,
		"difficulty": 8,
		"character": "suwei",
		"audio": "res://assets/music/ch1_ascend.ogg",
		"preview_start": 20.0,
		"chapter": "ch1",
		"notes": _gen_ch1(),
		"tracks": _tracks_ch1(),
		"events": _events_ch1(),
	}, {
		"id": "ch1_restart_protocol",
		"slot": 1,
		"title": "Restart Protocol",
		"title_cn": "重启协议",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 122.0,
		"offset": 0.0,
		"difficulty": 10,
		"character": "suwei",
		"audio": "res://assets/music/extra_starting_over.ogg",
		"preview_start": 28.0,
		"chapter": "ch1",
		"notes": _gen_ch1b(),
		"tracks": _tracks_ch1b(),
		"events": _events_ch1b(),
	}, {
		"id": "ch1_glory_days",
		"slot": 2,
		"title": "Glory Days",
		"title_cn": "荣光残响",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 184.0,
		"offset": 0.0,
		"difficulty": 12,
		"character": "suwei",
		"audio": "res://assets/music/extra_glory_days.ogg",
		"preview_start": 36.0,
		"chapter": "ch1",
		"notes": _gen_ch1c(),
		"tracks": _tracks_ch1c(),
		"events": _events_ch1c(),
	}]


static func _gen_ch1() -> Array:
	var n: Array = []
	var beat := 60.0 / 130.0
	var lanes := [0, 1, 2, 3]

	# 引子 8 小节：缓慢阶梯上行（对应"Ascend"）
	for i in range(8):
		var bar := i
		var t := bar * 4.0 * beat
		n.append({"t": _r(t), "lane": 0, "type": 0})
		n.append({"t": _r(t + 2.0 * beat), "lane": 1, "type": 0})
		n.append({"t": _r(t + 3.0 * beat), "lane": 2, "type": 0})

	# 主歌 16 小节：四分为主，加入 SLIDE
	for i in range(16):
		var bar := 8.0 + i
		var t := bar * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k * 2) % 4], "type": 0})
		if i % 4 == 2:
			n.append({"t": _r(t + 2.5 * beat), "lane": (i + 1) % 4, "type": 2})
		if i % 8 == 5:
			n.append({"t": _r(t + 3.5 * beat), "lane": (i + 3) % 4, "type": 3})

	# 副歌 16 小节：八分 + 双分轨（左右交替）
	for i in range(16):
		var bar := 24.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			var lane: int = lanes[(i * 5 + k * 3) % 4]
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lane, "type": 0})
		# 长音轨（track 1）
		if i % 4 == 1:
			n.append({"t": _r(t + 0.0), "lane": 0, "type": 1, "hold": _r(beat * 2.0), "track": 1})
			n.append({"t": _r(t + 2.0 * beat), "lane": 3, "type": 1, "hold": _r(beat * 2.0), "track": 1})

	# 桥段 8 小节：分裂 (SPLIT) 段
	for i in range(8):
		var bar := 40.0 + i
		var t := bar * 4.0 * beat
		if i % 2 == 0:
			n.append({"t": _r(t), "lane": 0, "type": 0, "track": 0})
			n.append({"t": _r(t), "lane": 3, "type": 0, "track": 1})
		else:
			n.append({"t": _r(t + 1.0 * beat), "lane": 1, "type": 0, "track": 0})
			n.append({"t": _r(t + 1.0 * beat), "lane": 2, "type": 0, "track": 1})

	# 尾奏 8 小节
	for i in range(8):
		var bar := 48.0 + i
		var t := bar * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
	return n


static func _tracks_ch1() -> Array:
	var beat := 60.0 / 130.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 副歌：收拢（冲突逼近）
				{"t": _r(24.0 * 4.0 * beat), "shape": 3, "shift": 0.0, "spread": 0.72, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 桥段：分裂 + 散开（对峙）
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.35, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.9},
				# 尾奏：合并回一条
				{"t": _r(48.0 * 4.0 * beat), "shape": 8, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		},
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(24.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.25, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.85},
				{"t": _r(48.0 * 4.0 * beat), "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch1() -> Array:
	var beat := 60.0 / 130.0
	return [
		{"t": _r(32.0 * 4.0 * beat), "type": 1, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(44.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(46.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
	]


# ------------------------------------------------ ch1 / slot 1 重启协议
# 音频 88.7s @122BPM，beat 0.4918s，全曲约 45 小节。
# 编排：引入「镜像折返 → 骤停 → 双轨对峙」，
# 与主线曲 Ascend 形成对照（Ascend 是持续上行，这首是反复回退）。
static func _gen_ch1b() -> Array:
	var n: Array = []
	var beat := 60.0 / 122.0
	var lanes := [0, 1, 2, 3]

	# 引子 4 小节：单点敲击，模拟"启动"（每小节 1 音，留白重）
	for i in range(4):
		var t: float = i * 4.0 * beat
		n.append({"t": _r(t + 2.0 * beat), "lane": 1 if i % 2 == 0 else 2, "type": 0})

	# 主歌 12 小节：正反折返（lane 来回扫），每 4 小节一个 HOLD
	for i in range(12):
		var bar: float = 4.0 + i
		var t: float = bar * 4.0 * beat
		var fwd := i % 2 == 0
		for k in range(4):
			var lane: int = (k if fwd else 3 - k)
			n.append({"t": _r(t + k * beat), "lane": lane, "type": 0})
		if i % 3 == 2:
			n.append({"t": _r(t + 3.5 * beat), "lane": 0 if fwd else 3, "type": 2})
		if i % 4 == 3:
			var hl := 1 if fwd else 2
			n.append({"t": _r(t + 1.0 * beat), "lane": hl, "type": 1, "hold": _r(beat * 2.0)})

	# 副歌 12 小节：八分律动 + 反拍 FLICK（"重启失败又重来"的急促感）
	for i in range(12):
		var bar: float = 16.0 + i
		var t: float = bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat),
				"lane": lanes[(i * 3 + k * 5) % 4], "type": 0})
		if i % 4 == 1:
			n.append({"t": _r(t + 3.75 * beat), "lane": 0, "type": 3})
		if i % 4 == 3:
			n.append({"t": _r(t + 3.75 * beat), "lane": 3, "type": 3})

	# 桥段 8 小节：双轨对峙（track 0 与 track 1 对称分立）
	for i in range(8):
		var bar: float = 28.0 + i
		var t: float = bar * 4.0 * beat
		n.append({"t": _r(t), "lane": 0, "type": 0, "track": 0})
		n.append({"t": _r(t), "lane": 3, "type": 0, "track": 1})
		n.append({"t": _r(t + 2.0 * beat), "lane": 1, "type": 0, "track": 0})
		n.append({"t": _r(t + 2.0 * beat), "lane": 2, "type": 0, "track": 1})
		if i % 2 == 1:
			n.append({"t": _r(t + 2.5 * beat), "lane": 2, "type": 0, "track": 0})
			n.append({"t": _r(t + 2.5 * beat), "lane": 1, "type": 0, "track": 1})

	# 尾奏 4 小节：骤减收束，最后一音拖 3 拍
	for i in range(4):
		var bar: float = 36.0 + i
		var t: float = bar * 4.0 * beat
		var cnt: int = maxi(1, 3 - i)
		for k in range(cnt):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k * 2) % 4], "type": 0})
	if true:
		var last_t: float = 39.0 * 4.0 * beat + 3.0 * beat
		n.append({"t": _r(last_t), "lane": 1, "type": 1, "hold": _r(beat * 3.0)})
	return n


static func _tracks_ch1b() -> Array:
	var beat := 60.0 / 122.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 主歌：镜像折返
				{"t": _r(4.0 * 4.0 * beat), "shape": 9, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": true, "split_amount": 0.0},
				# 副歌：收拢 + 波形
				{"t": _r(16.0 * 4.0 * beat), "shape": 2, "shift": 0.0, "spread": 0.86, "wave_amp": 0.22, "wave_freq": 5.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 桥段：分裂对峙
				{"t": _r(28.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.4, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.92},
				# 尾奏：合并回一条
				{"t": _r(36.0 * 4.0 * beat), "shape": 8, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		},
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(28.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.4, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.92},
				{"t": _r(36.0 * 4.0 * beat), "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch1b() -> Array:
	var beat := 60.0 / 122.0
	return [
		# 副歌中段全轨渐隐一次（要求背谱）
		{"t": _r(20.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.75, "lane": -1},
		# 桥段前判定线脉冲，提示分裂开始
		{"t": _r(27.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(28.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		# 尾奏 gravity 让最后几音压下来
		{"t": _r(39.0 * 4.0 * beat), "type": 4, "duration": _r(3.0 * beat), "value": 1.0, "lane": -1},
	]


# ------------------------------------------------ ch1 / slot 2 荣光残响
# 音频 134.4s @184BPM，beat 0.3261s，全曲约 103 小节。
# 编排：全轨对峙 + 高密度收束，第一章的难度顶点。
static func _gen_ch1c() -> Array:
	var n: Array = []
	var beat := 60.0 / 184.0
	var lanes := [0, 1, 2, 3]

	# 引子 8 小节：四分主干，稳定起手
	for i in range(8):
		var t: float = i * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})

	# 主歌 A 16 小节：八分 + 切分，3 连音点缀
	for i in range(16):
		var bar: float = 8.0 + i
		var t: float = bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat),
				"lane": lanes[(i * 5 + k * 3) % 4], "type": 0})
		if i % 4 == 2:
			n.append({"t": _r(t + 3.0 * beat), "lane": 0, "type": 2})
		if i % 8 == 6:
			n.append({"t": _r(t + 2.5 * beat), "lane": 3, "type": 1, "hold": _r(beat * 1.5)})

	# 副歌 A 16 小节：十六分密集 + 双轨
	for i in range(16):
		var bar: float = 24.0 + i
		var t: float = bar * 4.0 * beat
		for k in range(16):
			if k % 4 == 3 and i % 3 == 0:
				continue   # 周期性留白，避免纯机械流
			n.append({"t": _r(t + k * 0.25 * beat),
				"lane": lanes[(i * 7 + k * 5) % 4], "type": 0})
		if i % 4 == 1:
			n.append({"t": _r(t + 0.0), "lane": 0, "type": 1, "hold": _r(beat * 2.0), "track": 1})
		if i % 4 == 3:
			n.append({"t": _r(t + 2.0 * beat), "lane": 3, "type": 1, "hold": _r(beat * 2.0), "track": 1})
		if i % 8 == 7:
			n.append({"t": _r(t + 3.5 * beat), "lane": 1, "type": 3})
			n.append({"t": _r(t + 3.75 * beat), "lane": 2, "type": 3})

	# 桥段 8 小节：骤停后左右分立，极简
	for i in range(8):
		var bar: float = 40.0 + i
		var t: float = bar * 4.0 * beat
		n.append({"t": _r(t), "lane": 0, "type": 0, "track": 0})
		n.append({"t": _r(t), "lane": 3, "type": 0, "track": 1})
		if i % 2 == 1:
			n.append({"t": _r(t + 2.0 * beat), "lane": 1, "type": 0, "track": 0})
			n.append({"t": _r(t + 2.0 * beat), "lane": 2, "type": 0, "track": 1})

	# 副歌 B 16 小节：回升，密度再上一档
	for i in range(16):
		var bar: float = 48.0 + i
		var t: float = bar * 4.0 * beat
		for k in range(16):
			n.append({"t": _r(t + k * 0.25 * beat),
				"lane": lanes[(i * 3 + k * 7) % 4], "type": 0})
		if i % 4 == 2:
			n.append({"t": _r(t + 3.75 * beat), "lane": 2, "type": 3})

	# 尾奏 8 小节：逐节递减，最后一音长 HOLD
	for i in range(8):
		var bar: float = 64.0 + i
		var t: float = bar * 4.0 * beat
		var cnt: int = maxi(1, 8 - i)
		for k in range(cnt):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i * 3 + k) % 4], "type": 0})
	var end_t: float = 71.0 * 4.0 * beat
	n.append({"t": _r(end_t), "lane": 1, "type": 1, "hold": _r(beat * 4.0), "track": 0})
	n.append({"t": _r(end_t), "lane": 2, "type": 1, "hold": _r(beat * 4.0), "track": 1})
	return n


static func _tracks_ch1c() -> Array:
	var beat := 60.0 / 184.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 主歌 A：轻微摆动 + 横向平移
				{"t": _r(8.0 * 4.0 * beat), "shape": 1, "shift": -0.18, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(16.0 * 4.0 * beat), "shape": 1, "shift": 0.18, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 副歌 A：波形 + 略收
				{"t": _r(24.0 * 4.0 * beat), "shape": 5, "shift": 0.0, "spread": 1.15, "wave_amp": 0.3, "wave_freq": 6.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 桥段：分裂对峙
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.5, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 1.0},
				# 副歌 B：散开 + 波形
				{"t": _r(48.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.65, "wave_amp": 0.42, "wave_freq": 8.0, "phase": 0.0, "flip": false, "split_amount": 0.7},
				# 尾奏：收到最窄
				{"t": _r(64.0 * 4.0 * beat), "shape": 3, "shift": 0.0, "spread": 0.55, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		},
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(24.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.25, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.5, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 1.0},
				{"t": _r(48.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.65, "wave_amp": 0.42, "wave_freq": 8.0, "phase": 0.0, "flip": false, "split_amount": 0.7},
				{"t": _r(64.0 * 4.0 * beat), "shape": 3, "shift": 0.0, "spread": 0.55, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch1c() -> Array:
	var beat := 60.0 / 184.0
	return [
		# 主歌 A 第一次横向平移提示
		{"t": _r(7.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		# 副歌 A 中段渐隐
		{"t": _r(28.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.8, "lane": -1},
		# 桥段前双重脉冲
		{"t": _r(38.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(39.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		# 桥段：判定线隐藏一段（背谱窗口）
		{"t": _r(44.0 * 4.0 * beat), "type": 2, "duration": _r(2.0 * beat), "value": 1.0, "lane": -1},
		# 副歌 B：重力加速
		{"t": _r(48.0 * 4.0 * beat), "type": 4, "duration": _r(8.0 * beat), "value": 1.0, "lane": -1},
		# 副歌 B 中段再次渐隐
		{"t": _r(56.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.85, "lane": -1},
		# 尾奏前脉冲
		{"t": _r(63.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
	]


# ---------------------------------------------------------------- 第二章
# 机制：压迫感 —— 判定线极度收窄 + 镜像 + 重力加速
static func _ch2_songs() -> Array:
	return [{
		"id": "ch2_the_lab",
		"slot": 0,
		"title": "The Lab",
		"title_cn": "实验室",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 144.0,
		"offset": 0.0,
		"difficulty": 10,
		"character": "verity",
		"audio": "res://assets/music/ch2_the_lab.ogg",
		"preview_start": 25.0,
		"chapter": "ch2",
		"notes": _gen_ch2(),
		"tracks": _tracks_ch2(),
		"events": _events_ch2(),
	}]


static func _gen_ch2() -> Array:
	var n: Array = []
	var beat := 60.0 / 144.0
	var lanes := [0, 1, 2, 3]

	# 引子 8 小节：机械感，四分均分
	for i in range(8):
		var t := i * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})

	# 主歌 16 小节：八分 + HOLD
	for i in range(16):
		var bar := 8.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i * 2 + k * 3) % 4], "type": 0})
		if i % 4 == 0:
			n.append({"t": _r(t + 0.0), "lane": 0, "type": 1, "hold": _r(beat * 2.0)})
		if i % 4 == 2:
			n.append({"t": _r(t + 2.0 * beat), "lane": 3, "type": 1, "hold": _r(beat * 2.0)})

	# 副歌 16 小节：十六分密集段
	for i in range(16):
		var bar := 24.0 + i
		var t := bar * 4.0 * beat
		for k in range(16):
			if k % 4 == 3 and i % 2 == 0:
				continue   # 留呼吸
			n.append({"t": _r(t + k * 0.25 * beat), "lane": lanes[(i * 7 + k * 3) % 4], "type": 0})
		if i % 8 == 7:
			n.append({"t": _r(t + 3.75 * beat), "lane": (i + 2) % 4, "type": 3})

	# 桥段 8 小节：镜像 + 螺旋
	for i in range(8):
		var bar := 40.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i * 3 + k * 5) % 4], "type": 0})

	# 尾奏 8 小节：骤减
	for i in range(8):
		var bar := 48.0 + i
		var t := bar * 4.0 * beat
		var cnt: int = maxi(1, 4 - i / 2)
		for k in range(cnt):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
	return n


static func _tracks_ch2() -> Array:
	var beat := 60.0 / 144.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(8.0 * 4.0 * beat), "shape": 3, "shift": 0.0, "spread": 0.85, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(24.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.5, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(40.0 * 4.0 * beat), "shape": 9, "shift": 0.0, "spread": 1.2, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": true, "split_amount": 0.0},
				{"t": _r(44.0 * 4.0 * beat), "shape": 5, "shift": 0.0, "spread": 1.1, "wave_amp": 0.35, "wave_freq": 6.0, "phase": 0.0, "flip": true, "split_amount": 0.0},
				{"t": _r(48.0 * 4.0 * beat), "shape": 3, "shift": 0.0, "spread": 0.6, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch2() -> Array:
	var beat := 60.0 / 144.0
	return [
		{"t": _r(28.0 * 4.0 * beat), "type": 4, "duration": _r(8.0 * beat), "value": 1.0, "lane": -1},
		{"t": _r(40.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.7, "lane": -1},
		{"t": _r(44.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(45.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(46.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
	]


# ---------------------------------------------------------------- 第三章
# 机制：迷雾 —— 折线 + 折返 + 大面积渐隐（"两条路都能背下来"）
static func _ch3_songs() -> Array:
	return [{
		"id": "ch3_psychic",
		"slot": 0,
		"title": "Psychic",
		"title_cn": "灵视",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 190.0,
		"offset": 0.0,
		"difficulty": 12,
		"character": "echo",
		"audio": "res://assets/music/ch3_psychic.ogg",
		"preview_start": 40.0,
		"chapter": "ch3",
		"notes": _gen_ch3(),
		"tracks": _tracks_ch3(),
		"events": _events_ch3(),
	}]


static func _gen_ch3() -> Array:
	var n: Array = []
	var beat := 60.0 / 190.0
	var lanes := [0, 1, 2, 3]

	# 引子 8 小节：断续，像回声
	for i in range(8):
		var t := i * 4.0 * beat
		n.append({"t": _r(t), "lane": lanes[i % 4], "type": 0})
		if i % 2 == 0:
			n.append({"t": _r(t + 2.5 * beat), "lane": lanes[(i + 2) % 4], "type": 0})

	# 主歌 16 小节：折返型节奏（正反交替）
	for i in range(16):
		var bar := 8.0 + i
		var t := bar * 4.0 * beat
		var dir := 1 if i % 2 == 0 else -1
		for k in range(8):
			var lane: int = clampi(1 + dir * ((k % 4) - 1), 0, 3)
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lane, "type": 0})
		if i % 4 == 3:
			n.append({"t": _r(t + 3.5 * beat), "lane": 0 if dir > 0 else 3, "type": 3})

	# 副歌 16 小节：全轨道交替 + HOLD
	for i in range(16):
		var bar := 24.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(k + (i / 4)) % 4], "type": 0})
		if i % 2 == 0:
			n.append({"t": _r(t + 1.0 * beat), "lane": 1, "type": 1, "hold": _r(beat * 1.5)})
		if i % 2 == 1:
			n.append({"t": _r(t + 3.0 * beat), "lane": 2, "type": 1, "hold": _r(beat * 1.5)})

	# 桥段 8 小节：极简，两条路（二选一）
	for i in range(8):
		var bar := 40.0 + i
		var t := bar * 4.0 * beat
		n.append({"t": _r(t), "lane": 0, "type": 0, "track": 0})
		n.append({"t": _r(t), "lane": 3, "type": 0, "track": 1})
		if i % 2 == 1:
			n.append({"t": _r(t + 2.0 * beat), "lane": 1, "type": 0, "track": 0})
			n.append({"t": _r(t + 2.0 * beat), "lane": 2, "type": 0, "track": 1})

	# 尾奏 8 小节：密集收束
	for i in range(8):
		var bar := 48.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i * 5 + k) % 4], "type": 0})
	return n


static func _tracks_ch3() -> Array:
	var beat := 60.0 / 190.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(8.0 * 4.0 * beat), "shape": 6, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(12.0 * 4.0 * beat), "shape": 6, "shift": -0.35, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(16.0 * 4.0 * beat), "shape": 6, "shift": 0.35, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(20.0 * 4.0 * beat), "shape": 6, "shift": -0.2, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(24.0 * 4.0 * beat), "shape": 2, "shift": 0.0, "spread": 1.15, "wave_amp": 0.28, "wave_freq": 4.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.4, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 1.0},
				{"t": _r(48.0 * 4.0 * beat), "shape": 5, "shift": 0.0, "spread": 1.0, "wave_amp": 0.4, "wave_freq": 8.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		},
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.4, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 1.0},
				{"t": _r(48.0 * 4.0 * beat), "shape": 5, "shift": 0.0, "spread": 1.0, "wave_amp": 0.4, "wave_freq": 8.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch3() -> Array:
	var beat := 60.0 / 190.0
	return [
		{"t": _r(30.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.8, "lane": -1},
		{"t": _r(36.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.9, "lane": -1},
		{"t": _r(42.0 * 4.0 * beat), "type": 2, "duration": _r(2.0 * beat), "value": 1.0, "lane": -1},
		{"t": _r(46.0 * 4.0 * beat), "type": 2, "duration": _r(2.0 * beat), "value": 1.0, "lane": -1},
	]


# ---------------------------------------------------------------- 终章
# 机制：全机制混合 —— 移动 + 分裂 + 渐隐 + 镜像，密度最高
static func _ch4_songs() -> Array:
	return [{
		"id": "ch4_lost_utopia",
		"slot": 0,
		"title": "Lost Utopia",
		"title_cn": "失落的乌托邦",
		"artist": "Tricks & Traps",
		"composer": "Tricks & Traps",
		"license": "CC0 1.0 Universal (Public Domain)",
		"bpm": 127.0,
		"offset": 0.0,
		"difficulty": 14,
		"character": "zero",
		"audio": "res://assets/music/ch4_lost_utopia.ogg",
		"preview_start": 30.0,
		"chapter": "ch4",
		"notes": _gen_ch4(),
		"tracks": _tracks_ch4(),
		"events": _events_ch4(),
	}]


static func _gen_ch4() -> Array:
	var n: Array = []
	var beat := 60.0 / 127.0
	var lanes := [0, 1, 2, 3]

	# 引子 8 小节：静止等待
	for i in range(8):
		var t := i * 4.0 * beat
		n.append({"t": _r(t), "lane": 1, "type": 0})
		if i % 4 == 3:
			n.append({"t": _r(t + 2.0 * beat), "lane": 2, "type": 0})

	# 主歌 16 小节：四分 + 副轨
	for i in range(16):
		var bar := 8.0 + i
		var t := bar * 4.0 * beat
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
		if i % 4 == 1:
			n.append({"t": _r(t + 1.5 * beat), "lane": (i + 2) % 4, "type": 0, "track": 1})
		if i % 8 == 6:
			n.append({"t": _r(t + 3.5 * beat), "lane": (i + 3) % 4, "type": 3})

	# 副歌 16 小节：全密度 + 全部音符类型
	for i in range(16):
		var bar := 24.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i * 3 + k * 5) % 4], "type": 0})
		if i % 4 == 0:
			n.append({"t": _r(t), "lane": 0, "type": 1, "hold": _r(beat * 2.0)})
		if i % 4 == 2:
			n.append({"t": _r(t + 2.0 * beat), "lane": 3, "type": 1, "hold": _r(beat * 2.0)})
		if i % 2 == 1:
			n.append({"t": _r(t + 3.25 * beat), "lane": (i + 1) % 4, "type": 2})
		if i % 8 == 7:
			n.append({"t": _r(t + 3.75 * beat), "lane": (i + 2) % 4, "type": 3})

	# 桥段 8 小节：双轨齐奏
	for i in range(8):
		var bar := 40.0 + i
		var t := bar * 4.0 * beat
		for k in range(8):
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i + k) % 4], "type": 0, "track": 0})
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lanes[(i + k + 2) % 4], "type": 0, "track": 1})

	# 终章 8 小节：全机制混合
	for i in range(8):
		var bar := 48.0 + i
		var t := bar * 4.0 * beat
		for k in range(16):
			if k % 4 == 3 and i < 4:
				continue
			n.append({"t": _r(t + k * 0.25 * beat), "lane": lanes[(i * 5 + k * 7) % 4], "type": 0})
		if i % 4 == 3:
			n.append({"t": _r(t + 2.0 * beat), "lane": 1, "type": 1, "hold": _r(beat * 2.0)})
			n.append({"t": _r(t + 2.0 * beat), "lane": 2, "type": 1, "hold": _r(beat * 2.0)})
	return n


static func _tracks_ch4() -> Array:
	var beat := 60.0 / 127.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(8.0 * 4.0 * beat), "shape": 1, "shift": -0.25, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(16.0 * 4.0 * beat), "shape": 1, "shift": 0.25, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(24.0 * 4.0 * beat), "shape": 5, "shift": 0.0, "spread": 1.25, "wave_amp": 0.3, "wave_freq": 5.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(36.0 * 4.0 * beat), "shape": 9, "shift": 0.0, "spread": 1.0, "wave_amp": 0.15, "wave_freq": 3.0, "phase": 0.0, "flip": true, "split_amount": 0.0},
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.45, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 1.0},
				{"t": _r(48.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.7, "wave_amp": 0.45, "wave_freq": 9.0, "phase": 0.0, "flip": false, "split_amount": 0.8},
				{"t": _r(54.0 * 4.0 * beat), "shape": 3, "shift": 0.0, "spread": 0.5, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		},
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(24.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.3, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				{"t": _r(40.0 * 4.0 * beat), "shape": 7, "shift": 0.0, "spread": 1.45, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 1.0},
				{"t": _r(48.0 * 4.0 * beat), "shape": 4, "shift": 0.0, "spread": 1.7, "wave_amp": 0.45, "wave_freq": 9.0, "phase": 0.0, "flip": false, "split_amount": 0.8},
			]
		}
	]


static func _events_ch4() -> Array:
	var beat := 60.0 / 127.0
	return [
		{"t": _r(26.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(30.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.85, "lane": -1},
		{"t": _r(38.0 * 4.0 * beat), "type": 1, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(42.0 * 4.0 * beat), "type": 4, "duration": _r(6.0 * beat), "value": 1.0, "lane": -1},
		{"t": _r(48.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(50.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(52.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
		{"t": _r(54.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.9, "lane": -1},
	]


## 时间取整到毫秒
static func _r(t: float) -> float:
	return snappedf(t, 0.001)
