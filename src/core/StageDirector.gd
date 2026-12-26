class_name StageDirector
extends RefCounted
## 舞台导演：把谱面的 tracks（判定线关键帧）与 events（演出事件）
## 在运行时求值为逐帧可用的参数，驱动判定线与音符位置。
##
## 这是「非公式化判定线」的运行时核心：
##  ChartTrack.TrackSet.evaluate 负责关键帧插值，
##  本类负责把形态（shape）翻译成具体的呈现参数。

## 形态枚举（与 ChartTrack.Shape 一致）
const S_STATIC := 0
const S_SHIFT := 1
const S_WAVE := 2
const S_CONVERGE := 3
const S_DIVERGE := 4
const S_SPIRAL := 5
const S_ZIGZAG := 6
const S_SPLIT := 7
const S_MERGE := 8
const S_MIRROR := 9

var _set: ChartTrack.TrackSet
var _events: Array = []
var _has_track := false


## 从谱面数据构建
func build(tracks: Array, events: Array) -> void:
	_set = ChartTrack.TrackSet.new()
	_events = events.duplicate(true)
	_has_track = false

	if tracks.is_empty():
		return

	# 兼容两种写法：
	#  1) [{"keyframes":[{...}, ...]}]        —— ChartLibrary 内置谱面
	#  2) [{...kf...}, {...kf...}]            —— 扁平关键帧列表
	for t in tracks:
		var tr := ChartTrack.Track.new()
		var kfs: Array = []
		if t is Dictionary and t.has("keyframes"):
			kfs = t["keyframes"]
		elif t is Dictionary:
			kfs = [t]
		for kd in kfs:
			if not (kd is Dictionary):
				continue
			tr.add_kf(
				float(kd.get("t", 0.0)),
				int(kd.get("shape", S_STATIC)),
				{
					"shift": float(kd.get("shift", 0.0)),
					"spread": float(kd.get("spread", 1.0)),
					"wave_amp": float(kd.get("wave_amp", 0.0)),
					"wave_freq": float(kd.get("wave_freq", 1.0)),
					"phase": float(kd.get("phase", 0.0)),
					"flip": bool(kd.get("flip", false)),
					"split_amount": float(kd.get("split_amount", 0.0)),
				})
		if not tr.keyframes.is_empty():
			_set.add_track(tr)
			_has_track = true


func has_tracks() -> bool:
	return _has_track


## 求值某时刻的舞台状态
## 返回：
##   spread       车道间距倍率
##   shift        归一化横向偏移
##   flip         左右镜像
##   split_amount 分裂程度
##   shape        形态枚举
##   wave_amp/wave_freq/phase  波形参数
##   line_alpha   判定线不透明度（由事件控制，如 VANISH）
##   line_dy      判定线纵向偏移（像素，由事件控制，如 GRAVITY）
##   line_scale   判定线整体缩放
##   frozen       是否冻结（FREEZE 事件期间）
func evaluate(time: float) -> Dictionary:
	var res := {
		"spread": 1.0,
		"shift": 0.0,
		"flip": false,
		"split_amount": 0.0,
		"shape": S_STATIC,
		"wave_amp": 0.0,
		"wave_freq": 1.0,
		"phase": 0.0,
		"line_alpha": 1.0,
		"line_dy": 0.0,
		"line_scale": 1.0,
		"frozen": false,
		"reverse": false,
		"pulse": 0.0,
	}

	if _has_track:
		# 多轨道：取分裂程度最高的一条作为主判定线；无分裂时取第一条
		var tr: ChartTrack.Track = _set.tracks[0]
		var best_split := -1.0
		for cand in _set.tracks:
			var ev_c: Dictionary = _set.evaluate(_set.tracks.find(cand), time)
			if float(ev_c["split_amount"]) > best_split:
				best_split = float(ev_c["split_amount"])
				tr = cand
		var idx := _set.tracks.find(tr)
		var ev: Dictionary = _set.evaluate(idx, time)
		for k in ev.keys():
			res[k] = ev[k]
		# 形态自带的波形参数：取最近一个已生效关键帧的值
		var amp := 0.0
		var freq := 1.0
		var ph := 0.0
		for kf in tr.keyframes:
			if kf.time <= time:
				amp = kf.wave_amp
				freq = kf.wave_freq
				ph = kf.phase
			else:
				break
		res["wave_amp"] = amp
		res["wave_freq"] = freq
		res["phase"] = ph

	# 演出事件叠加
	_apply_events(res, time)
	return res


## 演出事件：在事件持续窗口内叠加效果
func _apply_events(res: Dictionary, time: float) -> void:
	for e in _events:
		if not (e is Dictionary):
			continue
		var t := float(e.get("t", 0.0))
		var dur := float(e.get("duration", 0.0))
		var typ := int(e.get("type", -1))
		var val := float(e.get("value", 1.0))
		# 事件窗口：duration<=0 视为瞬时脉冲（影响其后 0.6 秒）
		var instant := dur <= 0.0
		var w := dur if not instant else 0.6
		if time < t or time > t + w:
			continue
		var u := (time - t) / w if w > 0.0 else 0.0

		match typ:
			0:  # FADE —— 判定线淡入/淡出
				res["line_alpha"] = minf(res["line_alpha"], maxf(0.0, 1.0 - u * val))
			1:  # BURST —— 爆闪：短暂放大（瞬时脉冲，ease-out）
				res["line_scale"] = maxf(res["line_scale"], 1.0 + 0.35 * val * pow(1.0 - u, 2.0))
				res["pulse"] = maxf(res["pulse"], val * pow(1.0 - u, 2.0))
			2:  # VANISH —— 消失
				res["line_alpha"] = minf(res["line_alpha"], maxf(0.0, 1.0 - u * 2.0 * val))
			3:  # REVERSE —— 判定线反转：音符从下方来
				res["reverse"] = true
			4:  # GRAVITY —— 纵向偏移下落
				res["line_dy"] = res["line_dy"] + u * 90.0 * val
			5:  # FREEZE —— 冻结（判定线静止不动）
				res["frozen"] = true
			6:  # PULSE —— 判定线脉冲
				if instant:
					# 瞬时脉冲：0.6 秒内一次完整起伏
					res["pulse"] = maxf(res["pulse"], val * sin(u * PI))
					res["line_scale"] = maxf(res["line_scale"], 1.0 + 0.18 * val * sin(u * PI))
				else:
					res["pulse"] = maxf(res["pulse"], val)
			7:  # SCALE —— 缩放
				res["line_scale"] = res["line_scale"] * (1.0 + (val - 1.0) * (1.0 - u))
			_:
				pass


## 计算某车道在给定时刻的归一化 X（0..1），综合判定线编排与波形
func lane_x(lane: int, time: float, base_x: float) -> float:
	var res := evaluate(time)
	var x: float = base_x

	# spread：围绕中心收缩/扩张
	x = 0.5 + (x - 0.5) * float(res["spread"])
	# shift：整体平移
	x += float(res["shift"]) * 0.18

	# 形态附加位移
	var force_flip := false
	match int(res["shape"]):
		S_WAVE:  # 正弦波动
			x += sin(time * float(res["wave_freq"]) * TAU * 0.5 + float(res["phase"])) * float(res["wave_amp"]) * 0.12
		S_CONVERGE:  # 向中心收拢
			x = 0.5 + (x - 0.5) * 0.62
		S_DIVERGE:  # 向两侧散开
			x = 0.5 + (x - 0.5) * 1.42
		S_SPIRAL:  # 螺旋：横向 + 随时间旋转的相位偏移
			var ang := time * 1.1
			x = 0.5 + (x - 0.5) * (0.85 + 0.25 * sin(ang))
		S_ZIGZAG:  # 折线：按时间在若干位置间跳变
			x += (0.06 if int(time * 2.0) % 2 == 0 else -0.06)
		S_SPLIT:  # 分裂：车道整体向外张开，配合双线
			x = 0.5 + (x - 0.5) * 1.30
		S_MERGE:  # 合并：车道向中间聚拢成单线
			x = 0.5 + (x - 0.5) * 0.78
		S_SHIFT:  # 平移：靠关键帧的 shift 驱动，这里只做小幅摆动
			x += sin(time * 0.55) * 0.05
		S_MIRROR:  # 镜像：标记由 flip 统一执行，避免双重镜像互相抵消
			force_flip = true

	if bool(res["flip"]) or force_flip:
		x = 1.0 - x

	return clampf(x, 0.02, 0.98)


## 该时刻是否处于分裂状态（SPLIT / split_amount 高）
func split_amount(time: float) -> float:
	return float(evaluate(time)["split_amount"])


## FADE 事件：某音符在当前时刻的可见度（0 表示已消失）
func note_visibility(note_time: float, lane: int, cur_time: float) -> float:
	for e in _events:
		if not (e is Dictionary):
			continue
		if int(e.get("type", -1)) != 0:
			continue
		var elane := int(e.get("lane", -1))
		if elane != -1 and elane != lane:
			continue
		var et := float(e.get("t", 0.0))
		var edur := float(e.get("duration", 0.0))
		if edur <= 0.0:
			continue
		# 只影响该事件窗口内出现的音符
		if note_time < et or note_time > et + edur:
			continue
		var val := float(e.get("value", 1.0))
		var p := clampf((cur_time - et) / edur, 0.0, 1.0)
		return clampf(1.0 - p * val, 0.0, 1.0)
	return 1.0
