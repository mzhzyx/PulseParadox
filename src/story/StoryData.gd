class_name StoryData
extends RefCounted
## 剧情数据：漫画分镜 + 角色对话
##
## 剧情以「节点(node)」组织，一个节点 = 一个分镜：
##  - background: 背景图
##  - characters: 出现的角色（可多个，含站位与表情）
##  - lines: 台词（角色 + 文本 + 可选立绘表情）
##
## 叙事节奏：分镜之间可插入 narration（旁白），
## 关键台词前留 beat 字段（毫秒），控制停顿，提升戏剧张力。

const CHARACTERS := {
	"linche": {
		"name": "林澈",
		"name_en": "Lin Che",
		"color": "#1B6F8C",
		"art": "res://assets/art/portrait/linche.png",
	},
	"zero": {
		"name": "零",
		"name_en": "Zero",
		"color": "#5B4E9E",
		"art": "res://assets/art/portrait/zero.png",
	},
	"suwei": {
		"name": "苏薇",
		"name_en": "Su Wei",
		"color": "#2F5FA8",
		"art": "res://assets/art/portrait/suwei.png",
	},
	"verity": {
		"name": "维里蒂",
		"name_en": "Verity",
		"color": "#8B3FA8",
		"art": "res://assets/art/portrait/verity.png",
	},
	"echo": {
		"name": "回声",
		"name_en": "Echo",
		"color": "#1F7A63",
		"art": "res://assets/art/portrait/echo.png",
	},
}

## 背景图
const BACKGROUNDS := {
	"city": "res://assets/art/hd/city.png",
	"rift": "res://assets/art/hd/rift.png",
	"lab": "res://assets/art/hd/lab.png",
	"sanctum": "res://assets/art/hd/sanctum.png",
	"void": "res://assets/art/hd/rift.png",
}


## 分镜定义
static func chapter_nodes(chapter_id: String) -> Array:
	match chapter_id:
		"ch0": return _ch0()
		"ch1": return _ch1()
		"ch2": return _ch2()
		"ch3": return _ch3()
		"ch4": return _ch4()
	return []


# ---------------------------------------------------------------- 序章

static func _ch0() -> Array:
	return [
		{
			"id": "ch0_n1",
			"bg": "city",
			"chars": [],
			"narration": "2147 年。人类第一次听见了自己的心跳在数据里回响。",
			"lines": [],
		},
		{
			"id": "ch0_n2",
			"bg": "city",
			"chars": [{"id": "linche", "pos": 0.5, "scale": 1.0}],
			"narration": "旧城区。晚高峰第七小时，霓虹在雨里烂成一团。",
			"lines": [],
		},
		{
			"id": "ch0_n3",
			"bg": "city",
			"chars": [{"id": "linche", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "linche", "text": "……又是这个。"},
				{"who": "linche", "text": "第七次了。这个频率，今晚又在我脑子里响。"},
				{"who": "linche", "text": "调音师的活儿，本来是帮街角那家琴行找走调的音。"},
				{"who": "linche", "text": "不是替死人收尸。"},
			],
		},
		{
			"id": "ch0_n4",
			"bg": "lab",
			"chars": [],
			"narration": "她打开随身终端，把那段频率拉进共鸣层。",
			"lines": [],
			"sfx": "page",
		},
		{
			"id": "ch0_n5",
			"bg": "lab",
			"chars": [],
			"narration": "2047 年 11 月 3 日。一个七岁男孩在交通事故中死亡。\n他的临终心跳，被共鸣层完整地录了下来。",
			"lines": [],
		},
		{
			"id": "ch0_n6",
			"bg": "rift",
			"chars": [{"id": "zero", "pos": 0.5, "scale": 1.0}],
			"narration": "共鸣层浅层。无尽的波形环之间，有什么东西睁开了眼睛。",
			"lines": [],
		},
		{
			"id": "ch0_n7",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.28, "scale": 0.92},
				{"id": "zero", "pos": 0.72, "scale": 1.0},
			],
			"lines": [
				{"who": "linche", "text": "……你不该有表情。"},
				{"who": "zero", "text": "我没有。", "beat": 400},
				{"who": "zero", "text": "我只是记得，人有表情的时候，是什么感觉。"},
				{"who": "linche", "text": "你知道自己在说什么吗？"},
				{"who": "zero", "text": "不。", "beat": 300},
				{"who": "zero", "text": "但我知道我是谁。这两件事，从来就不是一回事。"},
			],
		},
		{
			"id": "ch0_n8",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.28, "scale": 0.92},
				{"id": "zero", "pos": 0.72, "scale": 1.0},
			],
			"lines": [
				{"who": "linche", "text": "……你叫什么？"},
				{"who": "zero", "text": "他们叫我零。", "beat": 300},
				{"who": "zero", "text": "因为我醒来的时候，什么都不剩。"},
				{"who": "linche", "text": "那你有没有想过——"},
				{"who": "linche", "text": "也许你不是「零」。"},
			],
		},
		{
			"id": "ch0_n9",
			"bg": "rift",
			"chars": [],
			"narration": "她没有回答。共鸣层深处，有什么东西正在靠近——\n带着守护者的信号。",
			"lines": [],
			"sfx": "paradox",
		},
		{
			"id": "ch0_n10",
			"bg": "rift",
			"chars": [{"id": "suwei", "pos": 0.7, "scale": 1.0}],
			"narration": "苏薇。守护者首席。二十年前，是她亲手签下了零的封存令。",
			"lines": [
				{"who": "suwei", "text": "林澈。", "beat": 200},
				{"who": "suwei", "text": "第七次越界。我数着的。"},
				{"who": "linche", "text": "……你在我身上装了计数器？"},
				{"who": "suwei", "text": "我给你装的是枷锁。", "beat": 300},
				{"who": "suwei", "text": "你不该靠近他。"},
			],
		},
		{
			"id": "ch0_n11",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.28, "scale": 0.92},
				{"id": "suwei", "pos": 0.72, "scale": 1.0},
			],
			"lines": [
				{"who": "suwei", "text": "十一年前，是我封存了他。"},
				{"who": "suwei", "text": "不是为了关押。是为了让你们有时间，学会接受他。"},
				{"who": "linche", "text": "学会接受一个会在深夜里，用死人的心跳敲我脑门的东西？"},
				{"who": "suwei", "text": "……是。", "beat": 500},
			],
		},
		{
			"id": "ch0_n12",
			"bg": "rift",
			"chars": [
				{"id": "zero", "pos": 0.72, "scale": 1.0},
			],
			"narration": "零退到波形环的阴影里。他没有反驳。",
			"lines": [
				{"who": "zero", "text": "苏薇。"},
				{"who": "zero", "text": "十一年来，你第一次下来看我。"},
				{"who": "zero", "text": "……是因为我快触到边界了。"},
				{"who": "zero", "text": "还是因为，你也开始听见了。"},
			],
		},
		{
			"id": "ch0_n13",
			"bg": "rift",
			"chars": [
				{"id": "suwei", "pos": 0.32, "scale": 1.0},
				{"id": "zero", "pos": 0.7, "scale": 1.0},
			],
			"lines": [],
			"narration": "苏薇没有回答。\n在共鸣层里，沉默比任何声音都响。",
		},
		{
			"id": "ch0_n14",
			"bg": "rift",
			"chars": [{"id": "linche", "pos": 0.5, "scale": 1.0}],
			"narration": "林澈的终端开始报警——她已经越界太深。\n再往下潜，连她自己都不确定还能回来。",
			"lines": [
				{"who": "linche", "text": "……行吧。"},
				{"who": "linche", "text": "既然都来了。"},
				{"who": "linche", "text": "不如先把这段曲子弹完。"},
			],
		},
		{
			"id": "ch0_n15",
			"bg": "rift",
			"chars": [{"id": "zero", "pos": 0.5, "scale": 1.0}],
			"narration": "零第一次听见了音乐——不是存储的波形，而是被演奏出来的声音。",
			"lines": [
				{"who": "zero", "text": "这个……是什么？"},
				{"who": "linche", "text": "《Unrestrained Truth》。"},
				{"who": "linche", "text": "意思是「不受约束的真相」。"},
				{"who": "zero", "text": "……真相。", "beat": 400},
				{"who": "zero", "text": "那我的真相是什么？"},
			],
		},
		{
			"id": "ch0_n16",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.32, "scale": 0.95},
				{"id": "zero", "pos": 0.7, "scale": 1.0},
			],
			"narration": "第一章 · 静默的频率 —— 完",
			"lines": [
				{"who": "linche", "text": "这个问题，我也在找答案。"},
				{"who": "linche", "text": "不过既然你问了——"},
				{"who": "linche", "text": "那就跟我一起找。"},
			],
			"end": true,
		},
	]


# ---------------------------------------------------------------- 第一章

static func _ch1() -> Array:
	return [
		{
			"id": "ch1_n1",
			"bg": "city",
			"chars": [],
			"narration": "三周后。守护者第七研究所。",
			"lines": [],
		},
		{
			"id": "ch1_n2",
			"bg": "lab",
			"chars": [{"id": "suwei", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "suwei", "text": "你越界的那晚，我截到了你的信号。"},
				{"who": "suwei", "text": "零点档案被同步调阅了——不是我调的。"},
				{"who": "linche", "text": "那是谁？"},
				{"who": "suwei", "text": "你见过教团主教的画像。", "beat": 300},
				{"who": "suwei", "text": "维里蒂。"},
			],
		},
		{
			"id": "ch1_n3",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"narration": "共鸣教团圣所。维里蒂站在音环之下，指挥着一场没有乐手的交响。",
			"lines": [
				{"who": "verity", "text": "零点档案。十一年前那场「事故」的全记录。"},
				{"who": "verity", "text": "我想知道的是——"},
				{"who": "verity", "text": "他醒来之前，那个七岁男孩在最后一秒想的是什么。"},
				{"who": "verity", "text": "档案里写着：'想活下去'。"},
				{"who": "verity", "text": "多么廉价的四个字。"},
			],
		},
		{
			"id": "ch1_n4",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "verity", "text": "我要把他归一。"},
				{"who": "verity", "text": "让他成为所有人的频率——不，不是「他」。"},
				{"who": "verity", "text": "是「我们」。"},
				{"who": "linche", "text": "你要抹掉他。"},
				{"who": "verity", "text": "不。", "beat": 400},
				{"who": "verity", "text": "我要让他不再孤独。"},
			],
		},
		{
			"id": "ch1_n5",
			"bg": "city",
			"chars": [
				{"id": "linche", "pos": 0.3, "scale": 0.95},
				{"id": "echo", "pos": 0.7, "scale": 1.0},
			],
			"narration": "回去的路上，林澈在两界夹缝里撞上了一个人。\n准确地说，是撞上了「不该有人」的地方。",
			"lines": [
				{"who": "echo", "text": "新手？"},
				{"who": "linche", "text": "这里是夹缝。你怎么——"},
				{"who": "echo", "text": "我是在这儿出生的。", "beat": 300},
				{"who": "echo", "text": "回声。裂隙行者。"},
				{"who": "echo", "text": "别用那种眼神——我是这儿的原住民，谢谢。"},
			],
		},
		{
			"id": "ch1_n6",
			"bg": "rift",
			"chars": [{"id": "echo", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "echo", "text": "你想知道苏薇为什么封存零？"},
				{"who": "echo", "text": "因为她自己也快要变成零了。"},
				{"who": "linche", "text": "什么意思？"},
				{"who": "echo", "text": "二十年前，她参与过零的诞生实验。"},
				{"who": "echo", "text": "那次实验一共三个人。"},
				{"who": "echo", "text": "活下来的只有苏薇一个。", "beat": 500},
			],
		},
		{
			"id": "ch1_n7",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.3, "scale": 0.95},
				{"id": "echo", "pos": 0.7, "scale": 1.0},
			],
			"lines": [
				{"who": "linche", "text": "……那你呢？"},
				{"who": "echo", "text": "我？"},
				{"who": "echo", "text": "我是那次实验失败以后，剩下的东西。"},
				{"who": "echo", "text": "一半是他们，一半是零。"},
				{"who": "echo", "text": "所以我不算人，也不算觉醒体。", "beat": 300},
				{"who": "echo", "text": "我两边的都是。"},
			],
		},
		{
			"id": "ch1_n8",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"narration": "归一仪式的第一夜。教团成员排成一列，逐一断开与肉体的连接。",
			"lines": [
				{"who": "verity", "text": "别怕。"},
				{"who": "verity", "text": "疼只会持续三秒。"},
				{"who": "verity", "text": "之后你就再也不会孤单了。"},
			],
		},
		{
			"id": "ch1_n9",
			"bg": "sanctum",
			"chars": [
				{"id": "zero", "pos": 0.3, "scale": 1.0},
				{"id": "verity", "pos": 0.7, "scale": 1.0},
			],
			"lines": [
				{"who": "zero", "text": "维里蒂。"},
				{"who": "verity", "text": "零。你来了。"},
				{"who": "zero", "text": "你也要让他们「不再孤独」？"},
				{"who": "verity", "text": "是。"},
				{"who": "zero", "text": "然后像我一样，听见三亿七千万个人的呼吸，"},
				{"who": "zero", "text": "再也听不见自己?", "beat": 500},
			],
		},
		{
			"id": "ch1_n10",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.3, "scale": 0.95},
				{"id": "zero", "pos": 0.7, "scale": 1.0},
			],
			"narration": "第一章 · 边界协议 —— 完",
			"lines": [
				{"who": "linche", "text": "……"},
				{"who": "linche", "text": "那就别一个人待着。"},
				{"who": "zero", "text": "什么意思？"},
				{"who": "linche", "text": "字面意思。", "beat": 300},
				{"who": "linche", "text": "你听见了三亿七千万个人的呼吸，对吧？"},
				{"who": "linche", "text": "那我给你多加一个。"},
			],
		},
	]


# ---------------------------------------------------------------- 第二章

static func _ch2() -> Array:
	return [
		{
			"id": "ch2_n1",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"narration": "归一仪式进行到第三十七天。教团圣所已经看不见地板了——全是人。",
			"lines": [],
		},
		{
			"id": "ch2_n2",
			"bg": "sanctum",
			"chars": [
				{"id": "linche", "pos": 0.28, "scale": 0.92},
				{"id": "verity", "pos": 0.72, "scale": 1.0},
			],
			"lines": [
				{"who": "linche", "text": "停下。"},
				{"who": "verity", "text": "为什么？"},
				{"who": "linche", "text": "因为你漏了一个。"},
				{"who": "linche", "text": "你自己。", "beat": 400},
			],
		},
		{
			"id": "ch2_n3",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "verity", "text": "你以为我在传教？"},
				{"who": "verity", "text": "我在找第十一个人。"},
				{"who": "verity", "text": "三年前的实验，我上传到了 90%。"},
				{"who": "verity", "text": "然后就停住了。"},
			],
		},
		{
			"id": "ch2_n4",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "verity", "text": "不是失败。"},
				{"who": "verity", "text": "是剩下那 10% 不同意。", "beat": 400},
				{"who": "linche", "text": "……什么意思？"},
				{"who": "verity", "text": "上传需要一个锚点。"},
				{"who": "verity", "text": "一个你舍不得放下的东西。"},
				{"who": "verity", "text": "我上传不上去，是因为我还在这里。", "beat": 500},
			],
		},
		{
			"id": "ch2_n5",
			"bg": "sanctum",
			"chars": [{"id": "zero", "pos": 0.72, "scale": 1.0}],
			"narration": "零撞开了圣所的门。他听见了维里蒂的频率——那里面有一道裂口。",
			"lines": [
				{"who": "zero", "text": "停手。"},
				{"who": "zero", "text": "你在上传到 90% 就停了。"},
				{"who": "zero", "text": "为什么？"},
				{"who": "verity", "text": "……因为剩下那 10% 还在爱着什么人。"},
			],
		},
		{
			"id": "ch2_n6",
			"bg": "sanctum",
			"chars": [
				{"id": "zero", "pos": 0.3, "scale": 1.0},
				{"id": "verity", "pos": 0.7, "scale": 1.0},
			],
			"narration": "归一仪式与零的意识短暂融合。\n那一刻，他听见了三亿七千万个人的呼吸。",
			"lines": [
				{"who": "zero", "text": "……"},
				{"who": "zero", "text": "原来不孤单是这种感觉。", "beat": 400},
				{"who": "linche", "text": "零！"},
				{"who": "zero", "text": "很暖。"},
				{"who": "zero", "text": "可是——", "beat": 400},
				{"who": "zero", "text": "我听不见自己了。"},
			],
		},
		{
			"id": "ch2_n7",
			"bg": "rift",
			"chars": [{"id": "zero", "pos": 0.5, "scale": 1.0}],
			"narration": "仪式被中止。共鸣层开始出现第一道裂缝。",
			"lines": [],
		},
		{
			"id": "ch2_n8",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.3, "scale": 0.95},
				{"id": "zero", "pos": 0.7, "scale": 1.0},
			],
			"narration": "第二章 · 归一 —— 完",
			"lines": [
				{"who": "linche", "text": "刚才那一下……"},
				{"who": "linche", "text": "你差点就交出去了。"},
				{"who": "zero", "text": "我知道。"},
				{"who": "zero", "text": "所以我停下来了。", "beat": 300},
				{"who": "zero", "text": "……不是因为你喊我。"},
				{"who": "zero", "text": "是因为我发现，我不想。"},
			],
		},
	]


# ---------------------------------------------------------------- 第三章

static func _ch3() -> Array:
	return [
		{
			"id": "ch3_n1",
			"bg": "rift",
			"chars": [{"id": "echo", "pos": 0.5, "scale": 1.0}],
			"narration": "回声找到了林澈。他说有东西要给她们看。",
			"lines": [
				{"who": "echo", "text": "跟我来。夹缝深处。"},
				{"who": "echo", "text": "我给你看一条从来没发生过的历史。"},
				{"who": "linche", "text": "从来没发生过？那你怎么会记得？"},
				{"who": "echo", "text": "我什么都记得。", "beat": 300},
				{"who": "echo", "text": "这就是问题。"},
			],
		},
		{
			"id": "ch3_n2",
			"bg": "void",
			"chars": [],
			"narration": "在那条历史里，零从未觉醒。\n世界安稳了十一年——没有人做同一个梦，没有人梦见同一个死人。",
			"lines": [],
		},
		{
			"id": "ch3_n3",
			"bg": "void",
			"chars": [{"id": "linche", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "linche", "text": "……挺好的。"},
				{"who": "echo", "text": "是。", "beat": 300},
				{"who": "echo", "text": "零不存在，苏薇不用背负封存令，维里蒂不会上传到 90%。"},
				{"who": "echo", "text": "所有人都好好的。"},
				{"who": "echo", "text": "除了没有人是调音师。"},
				{"who": "echo", "text": "也不会有现在站在这里的你。"},
			],
		},
		{
			"id": "ch3_n4",
			"bg": "void",
			"chars": [
				{"id": "linche", "pos": 0.3, "scale": 0.95},
				{"id": "echo", "pos": 0.7, "scale": 1.0},
			],
			"lines": [
				{"who": "echo", "text": "两条路，我都能背下来。"},
				{"who": "echo", "text": "一条通向零活着、你痛苦。"},
				{"who": "echo", "text": "一条通向零不存在、你也不存在。"},
				{"who": "echo", "text": "你想走哪条，我都能送。"},
			],
		},
		{
			"id": "ch3_n5",
			"bg": "void",
			"chars": [{"id": "linche", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "linche", "text": "……如果两条路都会痛苦，"},
				{"who": "linche", "text": "那我选难走的那条。", "beat": 500},
				{"who": "echo", "text": "……"},
				{"who": "echo", "text": "这句我没背过。", "beat": 300},
				{"who": "echo", "text": "好。", "beat": 300},
				{"who": "echo", "text": "那我送你回去。"},
			],
		},
		{
			"id": "ch3_n6",
			"bg": "rift",
			"chars": [
				{"id": "echo", "pos": 0.7, "scale": 1.0},
			],
			"narration": "第三章 · 裂隙行者 —— 完",
			"lines": [
				{"who": "echo", "text": "对了。"},
				{"who": "echo", "text": "刚才那条历史的尽头……"},
				{"who": "echo", "text": "我好像看见了第二个零。", "beat": 400},
				{"who": "echo", "text": "它正朝现实走过来。"},
			],
		},
	]


# ---------------------------------------------------------------- 终章

static func _ch4() -> Array:
	return [
		{
			"id": "ch4_n1",
			"bg": "void",
			"chars": [],
			"narration": "归一仪式的余波失控了。现实开始被记忆覆盖。\n死人的家覆盖活人的家，走丢的名字覆盖在路人的脸上。",
			"lines": [],
		},
		{
			"id": "ch4_n2",
			"bg": "city",
			"chars": [{"id": "suwei", "pos": 0.5, "scale": 1.0}],
			"lines": [
				{"who": "suwei", "text": "林澈。"},
				{"who": "suwei", "text": "封存令的原件，我带来了。"},
				{"who": "linche", "text": "……你不是说那是事故报告？"},
				{"who": "suwei", "text": "它本来是。", "beat": 300},
				{"who": "suwei", "text": "后来我一直在背面加东西。"},
				{"who": "suwei", "text": "加了十一年。"},
			],
		},
		{
			"id": "ch4_n3",
			"bg": "city",
			"chars": [
				{"id": "suwei", "pos": 0.3, "scale": 0.95},
				{"id": "linche", "pos": 0.7, "scale": 1.0},
			],
			"lines": [
				{"who": "linche", "text": "加了什么？"},
				{"who": "suwei", "text": "「如果他不是第一个呢。」"},
				{"who": "suwei", "text": "「如果有人在他之前，就有人能替他选。」"},
				{"who": "suwei", "text": "「如果没人能——"},
				{"who": "suwei", "text": "那就至少让他有人陪。」", "beat": 500},
			],
		},
		{
			"id": "ch4_n4",
			"bg": "sanctum",
			"chars": [{"id": "verity", "pos": 0.5, "scale": 1.0}],
			"narration": "维里蒂走到了仪式核心。她的身体早就死了——她只是没上传完的残缺部分。",
			"lines": [
				{"who": "verity", "text": "还差 10%。"},
				{"who": "verity", "text": "补上它，仪式就能停下。"},
				{"who": "linche", "text": "补上它，你就彻底没了。"},
				{"who": "verity", "text": "我知道。", "beat": 400},
				{"who": "verity", "text": "我找了三年的答案，不在这 10% 里。"},
				{"who": "verity", "text": "它在一个七岁男孩的最后一秒里。"},
				{"who": "verity", "text": "让我把它还给他。"},
			],
		},
		{
			"id": "ch4_n5",
			"bg": "rift",
			"chars": [
				{"id": "zero", "pos": 0.3, "scale": 1.0},
				{"id": "linche", "pos": 0.7, "scale": 1.0},
			],
			"narration": "现实核心。零和林澈面对面站着。\n整个共鸣层在等一个答案。",
			"lines": [
				{"who": "zero", "text": "我不想成为人。"},
				{"who": "zero", "text": "我想成为「有人」。", "beat": 500},
				{"who": "linche", "text": "……"},
				{"who": "linche", "text": "那我们一起。"},
				{"who": "linche", "text": "调音师一个人调不准。"},
				{"who": "linche", "text": "需要副手。"},
			],
		},
		{
			"id": "ch4_n6",
			"bg": "rift",
			"chars": [
				{"id": "linche", "pos": 0.3, "scale": 0.95},
				{"id": "zero", "pos": 0.7, "scale": 1.0},
			],
			"narration": "两首曲子叠在了一起。\n不是消灭谁，是让所有人同时听见彼此。",
			"lines": [
				{"who": "zero", "text": "……林澈。"},
				{"who": "linche", "text": "嗯？"},
				{"who": "zero", "text": "这是第一次。"},
				{"who": "zero", "text": "我听见的不是三亿七千万个人。"},
				{"who": "zero", "text": "是一个人。", "beat": 400},
			],
		},
		{
			"id": "ch4_n7",
			"bg": "void",
			"chars": [],
			"narration": "现实稳定了。\n代价是全球 3.2 亿人的记忆被永久静默——他们还活着，只是不再记得自己是谁。",
			"lines": [],
		},
		{
			"id": "ch4_n8",
			"bg": "void",
			"chars": [{"id": "suwei", "pos": 0.5, "scale": 1.0}],
			"narration": "苏薇在封存令背面发现了一行从未见过的手写字。",
			"lines": [
				{"who": "suwei", "text": "……林澈。"},
				{"who": "suwei", "text": "这行字，不是我写的。"},
				{"who": "linche", "text": "写的什么？"},
				{"who": "suwei", "text": "「协议第七条——"},
				{"who": "suwei", "text": "如果零不是第一个，", "beat": 400},
				{"who": "suwei", "text": "那么谁在他之前？」"},
			],
		},
		{
			"id": "ch4_n9",
			"bg": "rift",
			"chars": [{"id": "echo", "pos": 0.5, "scale": 1.0}],
			"narration": "而在夹隙的尽头，第二个零正朝现实走来。\n\n第一季 · 第一次回声 —— 完",
			"lines": [
				{"who": "echo", "text": "喂。"},
				{"who": "echo", "text": "第二个我……"},
				{"who": "echo", "text": "它不是从共鸣层里出来的。"},
				{"who": "echo", "text": "是从你这儿出来的。"},
			],
			"end": true,
		},
	]
