class_name ChartTrack
extends RefCounted
## 判定线轨道：可随时间移动、变形、分裂
##
## 设计目标：让谱面不只是"音符落在固定线上"，而是有舞台编排感。
## 一条轨道 = 一串关键帧（Keyframe），每个关键帧描述某一时刻的形态。

## 轨道形态枚举
enum Shape {
	STATIC,       ## 固定四车道
	SHIFT,        ## 整体平移（车道位置随时间左右移动）
	WAVE,         ## 正弦波动
	CONVERGE,     ## 向中心收拢
	DIVERGE,      ## 向两侧散开
	SPIRAL,       ## 螺旋
	ZIGZAG,       ## 折线
	SPLIT,        ## 中线分裂成两条
	MERGE,        ## 双线合并为单线
	MIRROR,       ## 镜像（左右车道对调）
}

const SHAPE_NAME := {
	Shape.STATIC: "STATIC",
	Shape.SHIFT: "SHIFT",
	Shape.WAVE: "WAVE",
	Shape.CONVERGE: "CONVERGE",
	Shape.DIVERGE: "DIVERGE",
	Shape.SPIRAL: "SPIRAL",
	Shape.ZIGZAG: "ZIGZAG",
	Shape.SPLIT: "SPLIT",
	Shape.MERGE: "MERGE",
	Shape.MIRROR: "MIRROR",
}


class Keyframe:
	var time: float = 0.0
	var shape: int = Shape.STATIC
	## 参数：SHIFT 用 shift, WAVE 用 wave_amp/wave_freq, CONVERGE/DIVERGE 用 spread
	var shift := 0.0          ## 归一化横向偏移（-1..1）
	var spread := 1.0         ## 车道间距倍率
	var wave_amp := 0.0
	var wave_freq := 1.0
	var phase := 0.0
	var flip := false         ## 是否镜像
	var split_amount := 0.0   ## 分裂程度 0..1

	func _init(t: float = 0.0, sh: int = Shape.STATIC) -> void:
		time = t
		shape = sh


class Track:
	var keyframes: Array[Keyframe] = []
	var enabled := true
	## 该轨道覆盖的时间范围
	var start_time := 0.0
	var end_time := 0.0
	## 移动判定线时，音符的 x 需要跟随轨道
	var affects_lanes := true

	## 添加一个关键帧。params 可传 shift / spread / wave_amp / wave_freq / phase /
	## flip / split_amount，未给出的参数保持默认。
	func add_kf(t: float, shape: int, params: Dictionary = {}) -> Keyframe:
		var kf := Keyframe.new(t, shape)
		for k in params.keys():
			if k in kf:
				kf.set(k, params[k])
		if keyframes.is_empty():
			start_time = t
		else:
			start_time = minf(start_time, t)
		keyframes.append(kf)
		keyframes.sort_custom(func(a, b): return a.time < b.time)
		end_time = maxf(end_time, t)
		return kf


## 轨道管理器：按时间求值
class TrackSet:
	var tracks: Array[Track] = []

	func add_track(t: Track) -> void:
		tracks.append(t)

	func clear() -> void:
		tracks.clear()

	## 在给定时间求某条轨道的形态参数
	## 返回 {shift, spread, flip, split_amount, shape}
	func evaluate(track_index: int, time: float) -> Dictionary:
		var res := {"shift": 0.0, "spread": 1.0, "flip": false, "split_amount": 0.0, "shape": Shape.STATIC}
		if track_index < 0 or track_index >= tracks.size():
			return res
		var tr: Track = tracks[track_index]
		if tr.keyframes.is_empty():
			return res

		# 找到当前所处的关键帧区间
		var cur: Keyframe = tr.keyframes[0]
		var nxt: Keyframe = null
		for i in range(tr.keyframes.size()):
			if tr.keyframes[i].time <= time:
				cur = tr.keyframes[i]
				if i + 1 < tr.keyframes.size():
					nxt = tr.keyframes[i + 1]
				else:
					nxt = null
			else:
				break

		var t0 := cur.time
		var t1 := t0 + 1.0 if nxt == null else nxt.time
		var u := 0.0
		if t1 > t0:
			u = clampf((time - t0) / (t1 - t0), 0.0, 1.0)
		# smoothstep 让移动更自然
		u = u * u * (3.0 - 2.0 * u)

		res["shape"] = cur.shape
		res["shift"] = lerpf(cur.shift, nxt.shift if nxt else cur.shift, u)
		res["spread"] = lerpf(cur.spread, nxt.spread if nxt else cur.spread, u)
		res["split_amount"] = lerpf(cur.split_amount, nxt.split_amount if nxt else cur.split_amount, u)
		res["flip"] = cur.flip
		return res

	## 计算某时刻某车道的横向位置（归一化 0..1）
	func lane_x(track_index: int, lane: int, time: float, base_x: float) -> float:
		var ev := evaluate(track_index, time)
		var spread: float = ev["spread"]
		var shift: float = ev["shift"]
		var flip: bool = ev["flip"]

		# 基础车道位置
		var lx: float = base_x
		# spread 围绕中心收缩/扩张
		var center := 0.5
		lx = center + (lx - center) * spread
		# shift 整体平移
		lx += shift * 0.18
		# flip 镜像
		if flip:
			lx = 1.0 - lx
		return clampf(lx, 0.02, 0.98)

	## 该时间点有效的轨道数量（SPLIT 时返回 2）
	func active_track_count(time: float) -> int:
		var c := 0
		for i in tracks.size():
			var ev := evaluate(i, time)
			if ev["split_amount"] > 0.5:
				c += 1
		return c
