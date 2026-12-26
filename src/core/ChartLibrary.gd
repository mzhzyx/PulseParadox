class_name ChartLibrary
extends RefCounted
## 内置谱面库：每章一首主题曲，各有独特的判定线编排
##
## 设计原则（拒绝公式化）：
##  - 每章的机制编排对应剧情节奏：序章学步 → 第一章冲突 → 第二章压迫 → 第三章迷雾 → 终章爆发
##  - 轨道运动与乐曲结构挂钩（副歌进入 = 判定线开始移动）
##  - 每 8 小节引入一个新变化，让玩家始终有新东西学
##  - 音符密度按段落能量手工编排，不做随机

## 音频兜底表
##
## 若首选音频文件缺失（例如序章的 XH 授权曲还没放入工程），
## 自动改用同气质的 CC0 曲目，并同步替换曲名与作者署名，
## 保证界面上的版权标注永远与实际播放的音频一致。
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


static func all_charts() -> Array:
	var out: Array = []
	for c in [_ch0(), _ch1(), _ch2(), _ch3(), _ch4()]:
		out.append(resolve_audio(c))
	return out


## 按章节号取谱面（含音频兜底处理）
static func chapter_chart(chapter_id: String) -> Dictionary:
	for c in all_charts():
		if str(c.get("chapter", "")) == chapter_id:
			return c
	return {}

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


# ---------------------------------------------------------------- 序章
# 机制编排：静态 → 轻微波动 → 首次平移 → 渐隐（呼应"静默"）
static func _ch0() -> Dictionary:
	return {
		"id": "ch0_unrestrained_truth",
		"title": "Unrestrained Truth",
		"title_cn": "不受约束的真相",
		"artist": "XH",
		"composer": "XH (SG)",
		"license": "授权使用（用户已获授权）",
		"bpm": 200.0,
		"offset": 0.0,
		"difficulty": 7,
		"character": "linche",
		"audio": "res://assets/music/ch0_unrestrained_truth.ogg",
		"preview_start": 30.0,
		"chapter": "ch0",
		"notes": _gen_ch0(),
		"tracks": _tracks_ch0(),
		"events": _events_ch0(),
	}


static func _gen_ch0() -> Array:
	# 前奏：留白，只有少量音在呼吸
	# 主歌：稳定四拍，偶有切分
	# 副歌：八分音符流 + 首次平移
	# 桥段：渐隐消失（呼应主题）
	# 尾奏：收束，留最后一下重音
	var n: Array = []
	var t := 0.0
	var beat := 60.0 / 200.0

	# ---- 引子（8 小节，每小节 2 音）
	for i in range(8):
		t = i * 4.0 * beat
		n.append({"t": _r(t), "lane": 0 if i % 2 == 0 else 3, "type": 0})
		n.append({"t": _r(t + 2.0 * beat), "lane": 3 if i % 2 == 0 else 0, "type": 0})

	# ---- 主歌 A（16 小节，四分音符 + 切分）
	var lanes := [0, 1, 2, 3]
	for i in range(16):
		var bar := 8.0 + i
		t = bar * 4.0 * beat
		# 每小节 4 个四分音符
		for k in range(4):
			n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
		# 第 4 小节起加入切分（反拍）
		if i >= 3:
			n.append({"t": _r(t + 3.5 * beat), "lane": lanes[(i + 2) % 4], "type": 0})
		# 每 4 小节一个 HOLD
		if i % 4 == 3:
			n.append({"t": _r(t + 2.0 * beat), "lane": (i / 4) % 4, "type": 1, "hold": _r(beat * 1.5)})

	# ---- 副歌（16 小节，八分音符 + 密集）
	for i in range(16):
		var bar := 24.0 + i
		t = bar * 4.0 * beat
		for k in range(8):
			var lane: int = lanes[(i * 3 + k * 5) % 4]
			n.append({"t": _r(t + k * 0.5 * beat), "lane": lane, "type": 0})
		# 长按铺设
		if i % 4 == 2:
			n.append({"t": _r(t + 3.0 * beat), "lane": (i + 1) % 4, "type": 1, "hold": _r(beat * 1.0)})
		# FLICK 出现在强拍
		if i % 8 == 7:
			n.append({"t": _r(t + 3.5 * beat), "lane": (i + 3) % 4, "type": 3})

	# ---- 桥段（8 小节，渐隐区域，音符变稀）
	for i in range(8):
		var bar := 40.0 + i
		t = bar * 4.0 * beat
		if i % 2 == 0:
			n.append({"t": _r(t), "lane": i % 4, "type": 0})
			n.append({"t": _r(t + 2.0 * beat), "lane": (i + 2) % 4, "type": 0})
		else:
			n.append({"t": _r(t + 1.0 * beat), "lane": (i + 1) % 4, "type": 0})
			n.append({"t": _r(t + 3.0 * beat), "lane": (i + 3) % 4, "type": 0})

	# ---- 尾奏（8 小节，收束）
	for i in range(8):
		var bar := 48.0 + i
		t = bar * 4.0 * beat
		if i < 4:
			for k in range(4):
				n.append({"t": _r(t + k * beat), "lane": lanes[(i + k) % 4], "type": 0})
		else:
			n.append({"t": _r(t), "lane": 0, "type": 0})
			n.append({"t": _r(t + 2.0 * beat), "lane": 3, "type": 0})
	# 最后一击
	n.append({"t": _r(56.0 * 4.0 * beat), "lane": 1, "type": 0})
	n.append({"t": _r(56.0 * 4.0 * beat), "lane": 2, "type": 0})
	return n


static func _tracks_ch0() -> Array:
	var beat := 60.0 / 200.0
	return [
		{
			"keyframes": [
				{"t": 0.0, "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 副歌开始：判定线开始轻微波动
				{"t": _r(24.0 * 4.0 * beat), "shape": 2, "shift": 0.0, "spread": 1.0, "wave_amp": 0.10, "wave_freq": 2.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
				# 第二段副歌：波动加剧 + 轻微平移
				{"t": _r(40.0 * 4.0 * beat), "shape": 2, "shift": 0.12, "spread": 1.0, "wave_amp": 0.22, "wave_freq": 3.0, "phase": 1.2, "flip": false, "split_amount": 0.0},
				# 尾奏：回归静止
				{"t": _r(48.0 * 4.0 * beat), "shape": 0, "shift": 0.0, "spread": 1.0, "wave_amp": 0.0, "wave_freq": 1.0, "phase": 0.0, "flip": false, "split_amount": 0.0},
			]
		}
	]


static func _events_ch0() -> Array:
	var beat := 60.0 / 200.0
	return [
		# 桥段渐隐（呼应"静默的频率"）
		{"t": _r(40.0 * 4.0 * beat), "type": 0, "duration": _r(6.0 * beat), "value": 0.85, "lane": -1},
		{"t": _r(46.0 * 4.0 * beat), "type": 0, "duration": _r(4.0 * beat), "value": 0.6, "lane": -1},
		# 尾奏脉冲
		{"t": _r(52.0 * 4.0 * beat), "type": 6, "duration": 0.0, "value": 1.0, "lane": -1},
	]


# ---------------------------------------------------------------- 第一章
# 机制：判定线开始"对峙"—— 左右分立 (SPLIT) 与收拢 (CONVERGE)
static func _ch1() -> Dictionary:
	return {
		"id": "ch1_ascend",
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
	}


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


# ---------------------------------------------------------------- 第二章
# 机制：压迫感 —— 判定线极度收窄 + 镜像 + 重力加速
static func _ch2() -> Dictionary:
	return {
		"id": "ch2_the_lab",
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
	}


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
static func _ch3() -> Dictionary:
	return {
		"id": "ch3_psychic",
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
	}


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
static func _ch4() -> Dictionary:
	return {
		"id": "ch4_lost_utopia",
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
	}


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
