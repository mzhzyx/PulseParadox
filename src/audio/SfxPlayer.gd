class_name SfxPlayer
extends Node
## 音效管理：池化 AudioStreamPlayer，避免播放时创建节点
##
## 音游音效设计要点：
##  - 判定音必须极短（< 80ms），否则会盖住下一个音符的节奏感。
##  - 音高随连击上升，给出正反馈（类似 osu! 的 combo 音）。
##  - MISS 音独立，走 SFX 总线。

const POOL_SIZE := 12

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _bank: Dictionary = {}       # name -> AudioStream
var _bank_pitch: Dictionary = {}  # name -> base pitch

## 音效库定义（文件名 → 资源路径）
const BANK_PATHS := {
	"tap": "res://assets/sfx/tap.ogg",
	"tap_perfect": "res://assets/sfx/tap_perfect.ogg",
	"tap_great": "res://assets/sfx/tap_great.ogg",
	"tap_good": "res://assets/sfx/tap_good.ogg",
	"miss": "res://assets/sfx/miss.ogg",
	"combo_up": "res://assets/sfx/combo_up.ogg",
	"ui_move": "res://assets/sfx/ui_move.ogg",
	"ui_confirm": "res://assets/sfx/ui_confirm.ogg",
	"ui_back": "res://assets/sfx/ui_back.ogg",
	"paradox": "res://assets/sfx/paradox.ogg",
	"chapter_clear": "res://assets/sfx/chapter_clear.ogg",
	"page": "res://assets/sfx/page.ogg",
}


func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	_load_bank()


func _load_bank() -> void:
	for key in BANK_PATHS.keys():
		var path: String = BANK_PATHS[key]
		if not ResourceLoader.exists(path):
			continue
		var s := ResourceLoader.load(path)
		if s is AudioStream:
			_bank[key] = s
			_bank_pitch[key] = 1.0


func has(name: String) -> bool:
	return _bank.has(name)


## 播放音效。pitch 为音高倍率
func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _bank.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = _bank[name]
	p.pitch_scale = clampf(pitch * _bank_pitch.get(name, 1.0), 0.25, 3.0)
	p.volume_db = volume_db
	p.play()


## 判定音：按判定等级播放，并随连击升调
func play_judgement(judgement: int, combo: int) -> void:
	var step := clampi(combo / 25, 0, 11)
	# 每 25 连击升一个半音，最高 +11 半音（约 +6 个音阶）
	var pitch := pow(2.0, step / 24.0)
	match judgement:
		0: play("tap_perfect", pitch)
		1: play("tap_great", pitch)
		2: play("tap_good", pitch)
		3: play("miss")


## 播放 UI 点击（带轻微音高随机化，避免机械感）
func play_ui(name: String = "ui_confirm") -> void:
	var jitter := randf_range(-0.04, 0.04)
	play(name, 1.0 + jitter)
