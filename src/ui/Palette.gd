class_name Palette
extends RefCounted
## 全局配色（Pulse Paradox）
##
## 设计基调：近黑底 + 冷光青 + 角色立绘保持浅色。
## 命名沿用旧版（PAPER=背景层 / INK=前景文字），值已翻转为深色体系，
## 因此所有 `Palette.PAPER`、`Palette.INK` 的既有引用无需改动即自动适配。
##
## 所有 UI 与游戏内矢量绘制都必须从这里取色，避免颜色散落各处。
##
## 【PRISM 段】为本轮视觉改版引入的令牌：更亮的青/粉霓虹、发丝线、
## EZ/HD/IN/AT 四档难度色、斜切几何常量。旧常量一个没动，
## 因此 GameScene / NoteVisual / JudgeLineVisual 的绘制不受影响。

# ================= 旧版常量（值保持不变，游戏内绘制依赖它们） =================
const PAPER := Color(0.043, 0.051, 0.075)        # 主底 近黑蓝 #0B0D13
const PAPER_DEEP := Color(0.024, 0.029, 0.047)   # 更深（分区/镂空）
const CARD := Color(0.086, 0.098, 0.141)         # 卡片 #161924
const CARD_ALPHA := Color(0.086, 0.098, 0.141, 0.94)

const INK := Color(0.925, 0.949, 0.980)          # 主前景 冷白 #ECF2FA
const INK_SOFT := Color(0.549, 0.596, 0.678)     # 次要文字
const INK_FAINT := Color(0.925, 0.949, 0.980, 0.10)

const TEAL := Color(0.259, 0.839, 0.918)         # 主色 青 #42D6EA
const TEAL_LIGHT := Color(0.545, 0.910, 0.965)
const PINK := Color(0.949, 0.322, 0.545)         # 次色 洋红 #F2528B
const GOLD := Color(0.980, 0.776, 0.322)         # 强调 金 #FAC652
const VIOLET := Color(0.639, 0.545, 0.980)       # 判定线 紫 #A38BFA
const GREEN := Color(0.353, 0.878, 0.588)        # GOOD 绿

const JUDGE_PERFECT := Color(0.980, 0.776, 0.322)
const JUDGE_GREAT := Color(0.259, 0.839, 0.918)
const JUDGE_GOOD := Color(0.353, 0.878, 0.588)
const JUDGE_MISS := Color(0.937, 0.376, 0.400)

const TEXT := Color(0.925, 0.949, 0.980)
const TEXT_MUTED := Color(0.549, 0.596, 0.678)
const TEXT_ON_ACCENT := Color(0.043, 0.051, 0.075)

const BG := PAPER
const BG_DEEP := PAPER_DEEP
const SURFACE := CARD
const STROKE := Color(0.259, 0.839, 0.918, 0.55)   # 发光描边

# ================= PRISM 设计令牌（UI 改版专用） =================
# 参考 E:/.../PRISM_Phigros_UI.html 的 :root 变量，逐值对齐。

const BG0 := Color(0.0196, 0.0275, 0.0431)        # --bg      #05070b 最深底
const PANEL := Color(0.0549, 0.0706, 0.1098, 0.82)  # --panel   rgba(14,18,28,.82)
const PANEL_SOLID := Color(0.0471, 0.0667, 0.1059)  # #0c111b 实心卡片
const PANEL_DEEP := Color(0.0392, 0.0549, 0.0863)   # rgba(10,14,22,.62)
const LINE := Color(1.0, 1.0, 1.0, 0.13)          # --line    rgba(255,255,255,.13)
const LINE_SOFT := Color(1.0, 1.0, 1.0, 0.09)
const WHITE := Color(0.9569, 0.9647, 0.9843)      # --white   #f4f6fb
const MUTED := Color(0.5451, 0.5804, 0.6549)      # --muted   #8b94a7
const DIM := Color(0.3294, 0.3647, 0.4392)        # --dim     #545d70

const CYAN := Color(0.3412, 0.9490, 1.0)          # --cyan    #57f2ff
const PINK_HOT := Color(1.0, 0.3098, 0.6392)      # --pink    #ff4fa3
const AMBER := Color(1.0, 0.8235, 0.2902)         # --amber   #ffd24a
const RED := Color(1.0, 0.3569, 0.4157)           # --red     #ff5b6a

# 四档难度色（--ez / --hd / --in / --at）
const DIFF_EZ := Color(0.2078, 0.8392, 1.0)       # #35d6ff
const DIFF_HD := Color(1.0, 0.7882, 0.2902)       # #ffc94a
const DIFF_IN := Color(1.0, 0.3098, 0.4745)       # #ff4f79
const DIFF_AT := Color(0.7843, 0.4196, 1.0)       # #c86bff

# 斜切几何：CSS skewX(-12deg) → tan(12°)
const SKEW := 0.2126
const SKEW_SOFT := 0.105    # skewX(-6deg)，用于曲目行等较轻的斜切

# ================= 音符配色（v0.3，对齐 Phigros 类型语义） =================
# Phigros 里四类音符各有约定色，玩家靠颜色一秒识别该用什么操作：
#   Tap  → 蓝（点一下）
#   Hold → 青（按住不放，拖长条）
#   Drag → 黄（任意滑动经过，无需精确落点）
#   Flick → 粉（朝任意方向快速甩）
const NOTE_TAP := Color(0.1647, 0.8157, 1.0)      # #2AD0FF 亮蓝
const NOTE_HOLD := Color(0.3412, 0.9490, 1.0)     # #57F2FF 冰青
const NOTE_DRAG := Color(1.0, 0.8235, 0.2902)     # #FFD24A 亮黄
const NOTE_FLICK := Color(1.0, 0.3098, 0.6392)    # #FF4FA3 亮粉


## 按音符类型取色（0=TAP 1=HOLD 2=SLIDE/Drag 3=FLICK）
static func note_color(t: int) -> Color:
	match t:
		0: return NOTE_TAP
		1: return NOTE_HOLD
		2: return NOTE_DRAG
		3: return NOTE_FLICK
	return NOTE_TAP


## 四档难度色按索引取（0=EZ 1=HD 2=IN 3=AT）
static func diff_color(tier: int) -> Color:
	match tier:
		0: return DIFF_EZ
		1: return DIFF_HD
		2: return DIFF_IN
		3: return DIFF_AT
	return CYAN


## 难度档名（0=EZ 1=HD 2=IN 3=AT）
static func diff_name(tier: int) -> String:
	match tier:
		0: return "EZ"
		1: return "HD"
		2: return "IN"
		3: return "AT"
	return "EZ"


## 难度色对应的深色前景（填充时用）
static func diff_on_color(tier: int) -> Color:
	match tier:
		0: return Color(0.0196, 0.0627, 0.0941)
		1: return Color(0.0941, 0.0627, 0.0078)
		2: return Color(1, 1, 1)
		3: return Color(0.0706, 0.0157, 0.1216)
	return BG0


# ================= 兼容旧调用的样式工厂 =================

## 面板样式：深色卡 + 冷光描边 + 微弱外辉
static func card_style(bg: Color = CARD_ALPHA, border: Color = STROKE, border_w: int = 2,
		radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb


## 扁平按钮样式（无阴影，hover/pressed 由调用方覆写）
static func button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


# ================= PRISM 风格的直角样式（无圆角，PRISM 全是硬边） =================

## 硬边面板：无圆角 + 发丝描边。`accent` 给顶边/左边加一条色条。
static func prism_panel(bg: Color = PANEL_SOLID, border: Color = LINE,
		radius: int = 0, pad := Vector4(22, 18, 22, 18)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


## 顶部色条面板（对应 PRISM 的 .diff-card / .modal-box / .res-j-card）
static func accent_top_panel(bg: Color, accent: Color, bar: int = 4,
		pad := Vector4(20, 16, 20, 16)) -> StyleBoxFlat:
	var sb := prism_panel(bg, LINE, 0, pad)
	sb.border_width_top = bar
	sb.border_color = accent
	return sb


## 左侧色条面板（对应 PRISM 的 .profile-card / .last-play-card / .backlog-item）
static func accent_left_panel(bg: Color, accent: Color, bar: int = 4,
		pad := Vector4(16, 12, 18, 12)) -> StyleBoxFlat:
	var sb := prism_panel(bg, LINE, 0, pad)
	sb.border_width_left = bar
	sb.border_color = accent
	return sb


## 仅底边发丝线（对应 PRISM 的 .setting-row）
static func hairline_bottom(bg: Color = Color(0, 0, 0, 0), col: Color = LINE_SOFT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = col
	sb.border_width_bottom = 1
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


## 幽灵按钮（PRISM .slant-btn.ghost）
static func ghost_button(bg: Color = Color(1, 1, 1, 0.06), col: Color = Color(1, 1, 1, 0.22)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb
