class_name ChartEvent
extends RefCounted
## 谱面事件系统：除音符外的"演出"事件
##
## 这些事件让谱面有"编排感"，而不只是音符流：
##  - FADE      音符渐隐消失（需在消失前击中）
##  - BURST     音符分裂成两个
##  - VANISH    判定线隐藏一段
##  - REVERSE   判定线反转（音符从下方来）
##  - GRAVITY   音符加速下落
##  - FREEZE    时间冻结（需要外部时间缩放）
##  - PULSE     判定线脉冲（视觉冲击）
##  - SCALE     整体缩放（收窄/放宽判定区）

enum Type { FADE, BURST, VANISH, REVERSE, GRAVITY, FREEZE, PULSE, SCALE }


class Event:
	var time: float = 0.0
	var type: int = Type.FADE
	var duration := 0.0        ## 持续时间
	var value := 0.0           ## 强度
	var lane := -1             ## -1 = 全部
	var data: Dictionary = {}

	func _init(t: float = 0.0, ty: int = Type.FADE, dur := 0.0, val := 0.0) -> void:
		time = t
		type = ty
		duration = dur
		value = val


class EventSet:
	var events: Array[Event] = []

	func add(t: float, ty: int, dur := 0.0, val := 0.0, lane := -1, data := {}) -> Event:
		var e := Event.new(t, ty, dur, val)
		e.lane = lane
		e.data = data
		events.append(e)
		events.sort_custom(func(a, b): return a.time < b.time)
		return e

	## 求某时刻某车道的活跃事件
	func active_at(time: float, lane: int) -> Array:
		var out: Array = []
		for e in events:
			if e.time > time:
				break
			if e.duration <= 0.0:
				if absf(e.time - time) < 0.05:
					out.append(e)
				continue
			if time >= e.time and time <= e.time + e.duration:
				if e.lane == -1 or e.lane == lane:
					out.append(e)
		return out

	## 事件进度（0..1）
	func progress_of(e: Event, time: float) -> float:
		if e.duration <= 0.0:
			return 1.0
		return clampf((time - e.time) / e.duration, 0.0, 1.0)

	## 该音符是否应该消失（渐隐到不可见）
	## 返回 0..1 的可见度，0 = 完全消失
	func visibility_for(note_time: float, lane: int, cur_time: float) -> float:
		var vis := 1.0
		for e in events:
			if e.type != Type.FADE:
				continue
			if e.lane != -1 and e.lane != lane:
				continue
			# 渐隐事件影响其之后的音符
			if note_time < e.time:
				continue
			if e.duration <= 0.0:
				continue
			# 只影响该事件后 duration 秒内出现的音符
			if note_time > e.time + e.duration:
				continue
			var p := progress_of(e, cur_time)
			# 音符越接近判定点，越透明
			var note_p := clampf((cur_time - e.time) / maxf(e.duration, 0.001), 0.0, 1.0)
			vis = minf(vis, 1.0 - note_p * e.value)
		return clampf(vis, 0.0, 1.0)

	## 该音符是否已"消失"（不可击中）
	func is_vanished(note_time: float, lane: int, cur_time: float) -> bool:
		for e in events:
			if e.type != Type.FADE:
				continue
			if e.lane != -1 and e.lane != lane:
				continue
			if note_time < e.time or note_time > e.time + e.duration:
				continue
			var p := progress_of(e, cur_time)
			if p >= 0.85:
				return true
		return false
