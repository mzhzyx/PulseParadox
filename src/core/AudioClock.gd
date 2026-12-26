class_name AudioClock
extends Node
## 音频时钟：以 AudioStreamPlayer 的播放位置为唯一时间源
##
## 原理：
##  - 不用 delta_time 累加（会漂移）。
##  - 每帧读 AudioStreamPlayer.get_playback_position() + AudioServer.get_time_since_last_mix()
##    减去启动延迟，得到歌曲内时间。
##  - 音频输出延迟由 AudioServer 输出延迟补偿（Android 上尤其重要）。

var player: AudioStreamPlayer

var _started := false
var _running := false
var _paused_at := -1.0      # 暂停时的歌曲时间
var _pause_started := 0.0   # 暂停发生的引擎时刻
var _lead_in := 0.0         # 起播前的引入延迟（秒）
var _user_offset_sec := 0.0 # 用户校准偏移（秒）
var _duration := 0.0


func setup(p: AudioStreamPlayer, bus: String = "Music") -> void:
	player = p
	player.bus = bus


## 开始播放。lead_in 为歌曲开始前的静默引入（秒）
func start(lead_in: float = 1.5) -> void:
	if player == null:
		push_error("AudioClock: player 未设置")
		return
	player.play()
	_started = true
	_running = true
	_paused_at = -1.0
	_lead_in = lead_in


## 当前歌曲时间（秒）。未开始返回 0，负值表示仍在 lead-in 阶段
func song_time() -> float:
	if not _started:
		return 0.0
	if _paused_at >= 0.0:
		return _paused_at
	if player == null:
		return 0.0
	if not player.playing:
		return _duration
	var pos := player.get_playback_position() + AudioServer.get_time_since_last_mix()
	return pos - _lead_in


## 音频总长度
func duration() -> float:
	if player != null and player.stream != null:
		return player.stream.get_length()
	return _duration


func is_running() -> bool:
	return _running and _started


func is_finished() -> bool:
	if not _started:
		return true
	if _paused_at >= 0.0:
		return false
	if player == null:
		return true
	return not player.playing


func pause() -> void:
	if not _running or _paused_at >= 0.0:
		return
	_paused_at = song_time()
	_pause_started = Time.get_ticks_msec() / 1000.0
	if player != null:
		player.stream_paused = true


func resume() -> void:
	if _paused_at < 0.0:
		return
	if player != null:
		player.stream_paused = false
	# 暂停期间音频位置不动，恢复后无需补偿时间轴；
	# 但要等 lead_in 重新走完的部分（若暂停发生在 lead-in 中）
	var pause_len := Time.get_ticks_msec() / 1000.0 - _pause_started
	_lead_in = maxf(0.0, _lead_in - pause_len)
	_paused_at = -1.0


func stop() -> void:
	if player != null:
		player.stop()
	_running = false
	_started = false
	_paused_at = -1.0
	_lead_in = 0.0


## 用户偏移设置（毫秒）
func set_user_offset(ms: float) -> void:
	_user_offset_sec = ms / 1000.0


## 判定用时间：歌曲时间 - 用户偏移（正值代表玩家需要更早按）
func judgement_time() -> float:
	return song_time() - _user_offset_sec


## 预估输出延迟（秒），Android 上用
func output_latency() -> float:
	return AudioServer.get_output_latency()


## 校准：手动微调时间轴（秒）
func calibrate(delta_sec: float) -> void:
	_lead_in = maxf(0.0, _lead_in + delta_sec)


## 跳转到指定歌曲时间并冻结时间推进（截图/调试用）
## 冻结后 song_time 恒为 t，is_finished 恒为 false，画面停在该时刻状态。
func seek_to(t: float) -> void:
	if player == null:
		return
	player.play()
	player.seek(maxf(0.0, t + _lead_in))
	_started = true
	_running = true
	_paused_at = t
