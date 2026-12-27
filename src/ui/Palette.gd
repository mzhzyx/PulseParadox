class_name Palette
extends RefCounted
## 全局深色霓虹配色（Pulse Paradox）
##
## 设计基调：近黑底 + 冷光青 + 角色立绘保持浅色。
## 命名沿用旧版（PAPER=背景层 / INK=前景文字），值已翻转为深色体系，
## 因此所有 `Palette.PAPER`、`Palette.INK` 的既有引用无需改动即自动适配。
##
## 所有 UI 与游戏内矢量绘制都必须从这里取色，避免颜色散落各处。

# ---------------- 底色（原「纸面」） ----------------
const PAPER := Color(0.043, 0.051, 0.075)        # 主底 近黑蓝 #0B0D13
const PAPER_DEEP := Color(0.024, 0.029, 0.047)   # 更深（分区/镂空）
const CARD := Color(0.086, 0.098, 0.141)         # 卡片 #161924
const CARD_ALPHA := Color(0.086, 0.098, 0.141, 0.94)

# ---------------- 前景（原「墨线」） ----------------
const INK := Color(0.925, 0.949, 0.980)          # 主前景 冷白 #ECF2FA
const INK_SOFT := Color(0.549, 0.596, 0.678)     # 次要文字
const INK_FAINT := Color(0.925, 0.949, 0.980, 0.10)

# ---------------- 点缀色（深底下提亮） ----------------
const TEAL := Color(0.259, 0.839, 0.918)         # 主色 青 #42D6EA
const TEAL_LIGHT := Color(0.545, 0.910, 0.965)
const PINK := Color(0.949, 0.322, 0.545)         # 次色 洋红 #F2528B
const GOLD := Color(0.980, 0.776, 0.322)         # 强调 金 #FAC652
const VIOLET := Color(0.639, 0.545, 0.980)       # 判定线 紫 #A38BFA
const GREEN := Color(0.353, 0.878, 0.588)        # GOOD 绿

# ---------------- 判定色 ----------------
const JUDGE_PERFECT := Color(0.980, 0.776, 0.322)
const JUDGE_GREAT := Color(0.259, 0.839, 0.918)
const JUDGE_GOOD := Color(0.353, 0.878, 0.588)
const JUDGE_MISS := Color(0.937, 0.376, 0.400)

# ---------------- 文本 ----------------
const TEXT := Color(0.925, 0.949, 0.980)
const TEXT_MUTED := Color(0.549, 0.596, 0.678)
const TEXT_ON_ACCENT := Color(0.043, 0.051, 0.075)

# ---------------- 语义别名（新代码优先用这套） ----------------
const BG := PAPER
const BG_DEEP := PAPER_DEEP
const SURFACE := CARD
const STROKE := Color(0.259, 0.839, 0.918, 0.55)   # 发光描边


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
