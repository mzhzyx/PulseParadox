class_name MusicPlayer
extends Node
## BGM 管理：菜单音乐、游戏内音乐、剧情音乐
##
## 关键点：
##  - 菜单与游戏内用同一个 AudioStreamPlayer，但切换时做交叉淡化。
##  - 剧情段落用淡入淡出，环境音与 BGM 分层。

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _current := ""
var _fade_tween: Tween
var _playing_a := true

const FADE_TIME := 0.9

## 菜单 BGM（循环）
const MENU_BGM := "res://assets/music/menu_bgm.ogg"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player_a = AudioStreamPlayer.new()
	_player_a.bus = "Music"
	add_child(_player_a)
	_player_b = AudioStreamPlayer.new()
	_player_b.bus = "Music"
	add_child(_player_b)


## 播放音乐（path 为空则停止）
func play_music(path: String, fade := FADE_TIME, loop := true) -> void:
	if path == "" or path == _current:
		return
	if not ResourceLoader.exists(path):
		push_warning("MusicPlayer: 音频不存在 " + path)
		return

	var stream: AudioStream = ResourceLoader.load(path)
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop

	# 交叉淡化：新曲从另一路播放器开始
	var incoming := _player_b if _playing_a else _player_a
	var outgoing := _player_a if _playing_a else _player_b
	_playing_a = not _playing_a

	incoming.stream = stream
	incoming.volume_db = -40.0
	incoming.play()

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(incoming, "volume_db", 0.0, fade)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", -40.0, fade)
		_fade_tween.chain().tween_callback(outgoing.stop)

	_current = path


func stop(fade := FADE_TIME) -> void:
	var p := _player_a if _playing_a else _player_b
	if not p.playing:
		return
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(p, "volume_db", -40.0, fade)
	_fade_tween.tween_callback(p.stop)
	_current = ""


## 调整音乐音量（dB）
func set_volume_db(db: float) -> void:
	var p := _player_a if _playing_a else _player_b
	p.volume_db = db


func is_playing() -> bool:
	return (_player_a if _playing_a else _player_b).playing


## 播放 UI 试听片段（用于选曲界面的预览）
func play_preview(path: String, start: float = 0.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = ResourceLoader.load(path)
	_player_b.stream = stream
	_player_b.volume_db = 0.0
	_player_b.play(start)
	_current = ""


func stop_preview() -> void:
	_player_b.stop()
