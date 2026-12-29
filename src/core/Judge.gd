class_name Judge
extends Node
## 判定器：处理输入与音符的时间匹配
##
## 判定窗口（秒），对齐 Phigros 手感：
##   PERFECT: ±0.045
##   GOOD:    ±0.090
##   BAD:     ±0.135
##   超过 BAD 窗口且已过判定点 → MISS
##
## 连击规则（Phigros 一致）：
##   PERFECT / GOOD / BAD 都**不断连击**，只有 MISS 断。
##
## 设计：
##  - 优先匹配「离判定时间最近」的未判定音符。
##  - FLICK 需要方向/滑动；HOLD 需要按住维持。
##  - HOLD 头部判定同 TAP，尾部松开过早 → 断连（不计 MISS，扣分）。

signal note_judged(note: Chart.Note, judgement: int)
signal hold_broken(note: Chart.Note)
signal combo_updated(combo: int)

const W_PERFECT := 0.045
const W_GOOD := 0.090
const W_BAD := 0.135

var chart: Chart
var clock: AudioClock

## 每个判定轨道的按键状态
var _lane_down := {}
## 每个判定轨道的按下时间戳（用于 HOLD）
var _lane_down_time := {}
var _active_holds: Array[Chart.Note] = []

## 滑动检测：记录最近若干次滑动方向
var _swipe_dir := Vector2.ZERO
var _swipe_time := 0.0
var _last_touch_pos := Vector2.ZERO

## 判定统计
var counts := {0: 0, 1: 0, 2: 0, 3: 0}   # PERFECT/GOOD/BAD/MISS
var total_notes := 0
var accuracy_sum := 0.0

## 准度权重：PERFECT 1.0 / GOOD 0.65 / BAD 0.30 / MISS 0
const ACC_WEIGHT := [1.0, 0.65, 0.30, 0.0]


func setup(c: Chart, clk: AudioClock, lanes: int = Chart.LANES) -> void:
	chart = c
	clock = clk
	_lane_down.clear()
	_lane_down_time.clear()
	for i in lanes:
		_lane_down[i] = false
		_lane_down_time[i] = -999.0
	counts = {0: 0, 1: 0, 2: 0, 3: 0}
	total_notes = 0
	accuracy_sum = 0.0
	_active_holds.clear()


## 输入：某轨道按下
func press(lane: int, time: float) -> void:
	if lane < 0 or lane >= _lane_down.size():
		return
	_lane_down[lane] = true
	_lane_down_time[lane] = time
	_try_hit(lane, time)


## 输入：某轨道松开
func release(lane: int, time: float) -> void:
	if lane < 0 or lane >= _lane_down.size():
		return
	_lane_down[lane] = false
	# 检查该轨道上是否有正在进行的 HOLD
	for n in _active_holds.duplicate():
		if n.lane == lane and n.is_judged() and n.judgement != 3:
			# 过早松开 → 断连
			if time < n.end_time - 0.08:
				n.hold_broken = true
				_active_holds.erase(n)
				hold_broken.emit(n)
			else:
				_active_holds.erase(n)


## 输入：滑动（用于 FLICK）
func swipe(lane: int, time: float, dir: Vector2) -> void:
	_swipe_dir = dir
	_swipe_time = time
	_try_hit(lane, time, true)


## 每帧调用：处理过判定点的未命中音符，以及 HOLD 持续检测
func update(time: float) -> void:
	if chart == null:
		return
	for n in chart.data.notes:
		if n.is_judged():
			continue
		if time > n.time + W_BAD:
			# 错过
			n.judgement = 3
			_register(3, n)
	# HOLD 持续：若按住则推进进度
	for n in _active_holds:
		if n.hold_broken:
			continue
		if not _lane_down.get(n.lane, false):
			continue


## 尝试命中
func _try_hit(lane: int, time: float, is_swipe := false) -> void:
	if chart == null:
		return
	# 找最近的可判定音符
	var best: Chart.Note = null
	var best_dt := 999.0
	for n in chart.data.notes:
		if n.is_judged():
			continue
		if n.lane != lane:
			continue
		if abs(n.time - time) > W_BAD:
			continue
		# FLICK 需要滑动动作
		if n.type == Chart.NoteType.FLICK and not is_swipe:
			continue
		# 非 FLICK 音符不接受纯滑动（避免误触）
		if n.type != Chart.NoteType.FLICK and is_swipe:
			continue
		var dt := absf(n.time - time)
		if dt < best_dt:
			best_dt = dt
			best = n

	if best == null:
		return

	var j := _judge_from_delta(best_dt)
	best.judgement = j
	_register(j, best)

	if j != 3 and best.type == Chart.NoteType.HOLD:
		_active_holds.append(best)


func _judge_from_delta(dt: float) -> int:
	if dt <= W_PERFECT:
		return 0   # PERFECT
	elif dt <= W_GOOD:
		return 1   # GOOD
	elif dt <= W_BAD:
		return 2   # BAD
	return 3       # MISS


func _register(j: int, n: Chart.Note) -> void:
	counts[j] = counts.get(j, 0) + 1
	total_notes += 1
	accuracy_sum += ACC_WEIGHT[j]
	note_judged.emit(n, j)


## 准确率（0..1）
func accuracy() -> float:
	if total_notes <= 0:
		return 1.0
	return accuracy_sum / float(total_notes)


## 已判定进度
func progress_ratio() -> float:
	if chart == null or chart.data.notes_count == 0:
		return 0.0
	return float(total_notes) / float(chart.data.notes_count)
