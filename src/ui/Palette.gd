class_name Palette
extends RefCounted
## 全局浅色纸感配色（Pulse Paradox）
##
## 设计基调：暖白纸面 + 深墨线 + 少量高饱和点缀色。
## 与手绘美术（assets/art/hd）保持同一套墨色体系。
##
## 所有 UI 与游戏内矢量绘制都必须从这里取色，避免颜色散落各处。

# ---------------- 纸面 ----------------
const PAPER := Color(0.949, 0.929, 0.886)        # 主纸底 #F2EDE2
const PAPER_DEEP := Color(0.902, 0.876, 0.827)   # 次纸底（分区）
const CARD := Color(0.984, 0.969, 0.937)         # 卡片 #FBF8EF
const CARD_ALPHA := Color(0.984, 0.969, 0.937, 0.95)

# ---------------- 墨线 ----------------
const INK := Color(0.169, 0.184, 0.243)          # 主墨 #2B2F3E
const INK_SOFT := Color(0.400, 0.420, 0.478)     # 淡墨
const INK_FAINT := Color(0.169, 0.184, 0.243, 0.12)

# ---------------- 点缀色 ----------------
const TEAL := Color(0.145, 0.596, 0.729)         # 主色 青 #258FAF
const TEAL_LIGHT := Color(0.361, 0.784, 0.867)
const PINK := Color(0.847, 0.290, 0.510)         # 次色 洋红
const GOLD := Color(0.741, 0.529, 0.161)         # 强调 金
const VIOLET := Color(0.451, 0.396, 0.729)       # 判定线 紫
const GREEN := Color(0.180, 0.588, 0.427)        # GOOD 绿

# ---------------- 判定色 ----------------
const JUDGE_PERFECT := Color(0.741, 0.529, 0.161)
const JUDGE_GREAT := Color(0.145, 0.596, 0.729)
const JUDGE_GOOD := Color(0.180, 0.588, 0.427)
const JUDGE_MISS := Color(0.804, 0.310, 0.353)

# ---------------- 文本 ----------------
const TEXT := Color(0.169, 0.184, 0.243)
const TEXT_MUTED := Color(0.400, 0.420, 0.478)
const TEXT_ON_ACCENT := Color(1.0, 0.996, 0.976)


## 纸面板样式：卡片底 + 墨线描边
static func card_style(bg: Color = CARD_ALPHA, border: Color = INK, border_w: int = 3,
		radius: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0.169, 0.184, 0.243, 0.18)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(2, 3)
	return sb


## 扁平按钮样式（无阴影，hover/pressed 由调用方覆写）
static func button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb
