# Pulse Paradox / 脉搏悖论

> 一款设定在「共鸣层」世界观下的 Android 音游 —— **横屏 1280×720 · 深色霓虹 UI · 浅色角色立绘 · 非公式化动态判定线**。

**Copyright © 2026 mzhzyx (GitHub: [mzhzyx](https://github.com/mzhzyx))**

联系：QQ 2807043960 · zyx7263@qq.com

---

## 下载

| 产物 | 说明 |
|---|---|
| [PulseParadox-v0.2.0.apk](https://github.com/mzhzyx/PulseParadox/releases/latest) | Android 安装包（arm64-v8a + x86_64 双架构，约 157 MB，发布密钥签名） |
| [PulseParadoxChartEditor.exe](https://github.com/mzhzyx/PulseParadoxChartEditor/releases) | 制谱工具（Windows x64，需与同名 `.pck` 同目录） |

最新版本与历史版本见 [Releases](https://github.com/mzhzyx/PulseParadox/releases)。

> **v0.2.0**：章节结构升级为 Phigros 式「一章多曲」——第一章含 3 首曲目，
>  每章 slot 0 为主线曲（随章节解锁），slot N 需通关同章 slot N-1；
>  新增单曲独立成绩与解锁链。APK 补出 x86_64 架构，便于在 Android 模拟器上直接验证。

---

## 概述

《脉搏悖论》是一款 4 轨手机音游，世界观与《Phigros》《Arcaea》同属「近未来 / 异质空间」类设定，
但叙事重心在**人与共鸣层的长期共生关系**上，为长期运营预留了完整的章节骨架。

核心体验：

- **横屏音游** — 视口 1280×720，判定线置于屏幕 3/4 处，音符从判定线**两侧**来（上方下落 / 下方上浮）
- **深色霓虹 UI** — 近黑蓝底 + 冷光青主色 + 洋红点缀；**唯独角色立绘保持浅色**，形成明暗对照
- **手绘漫画风立绘** — 角色边线做淡（细+宽双半径羽化），下半身自然渐隐"没画完"，留白给台词与场景
- **非公式化判定线** — 判定线会移动、消失、分裂、旋转、镜像，而非固定横线
- **共鸣值与悖论模式** — 连击累积触发双轨分裂，进入高密度谱面区间
- **无框漫画分镜剧情** — 对话**不用对话框**，手写体径直叠在立绘上，以分镜推进叙事

---

## 玩法

| 系统 | 说明 |
|---|---|
| 视口 | 横屏 1280×720（`handheld/orientation=0`），`canvas_items` 拉伸 + `expand` 适配 |
| 章节结构 | **一章多曲**：每章含多首曲目，slot 0 为主线曲（随章节解锁），slot N 需通关同章 slot N-1 |
| 选曲页 | 斜切曲目卡横排（曲绘背景 + SLOT 徽标 + 难度 chip + 单曲成绩 / 锁定遮罩），整排居中 |
| 音符 | TAP / HOLD / SLIDE / FLICK 四种，4 轨 |
| 音符来向 | `above` 字段决定从判定线上方下落还是下方上浮（Phigros 习惯） |
| 判定窗口 | PERFECT ±45ms · GREAT ±90ms · GOOD ±135ms |
| 判定线形态 | STATIC / SHIFT / WAVE / CONVERGE / DIVERGE / SPIRAL / ZIGZAG / SPLIT / MERGE / MIRROR |
| 演出事件 | FADE / BURST / VANISH / REVERSE / GRAVITY / FREEZE / PULSE / SCALE |
| 共鸣值 | 连击累积至 1.0 触发悖论模式（双轨分裂） |
| 成绩 | 章节汇总最高分 + **单曲独立成绩**（`song_progress`：best_score / best_rank / cleared） |
| 结算页 | 评级 / 分数 / ACC / Max Combo / 逐档判定计数 / FC·AP 标记 / NEW BEST 对比 |

---

## 工程结构

```
PulseParadox/
├── src/
│   ├── core/       谱面模型、判定、导入、压缩包解析
│   ├── game/       游玩场景、判定线视觉、音符视觉、命中特效、手绘绘制层
│   ├── story/      剧情数据、剧情播放器
│   ├── ui/         主菜单、HUD、章节流、设置、调色板
│   └── audio/      音乐与音效播放
├── tools/          离线资产生成与截图工具（Godot 脚本，非运行时）
├── assets/         美术、音乐、音效、谱面、UI 资源
└── docs/           设计文档
```

### 运行时手绘绘制层

`src/game/InkDraw.gd` 提供带随机抖动的几何生成器（圆 / 椭圆 / 线 / 矩形 / 菱形 / 带状），
配合 `stroke` / `fill` / `double_stroke` / `ink_shape` 实现**双线勾勒**的手绘笔触质感。
抖动形状**只生成一次并缓存**，逐帧复用，避免帧间噪声。

### 判定线编排系统（本作核心机制）

谱面不只是音符流，还有一整层**舞台编排**，由三个类串起来：

```
ChartLibrary / .ppz 谱面数据
        │
        ├── tracks : 判定线关键帧（形态 / 平移 / 间距 / 波形 / 分裂）
        └── events : 演出事件（渐隐 / 爆闪 / 消失 / 反转 / 重力 / 冻结 / 脉冲 / 缩放）
                │
        Chart.gd（保留原始字典，随导入导出完整往返）
                │
        StageDirector.gd（运行时求值）
                │  evaluate(t) → {shape, shift, spread, split, alpha, dy, scale, pulse, reverse, ...}
                ├── lane_x(lane, t)     车道归一化 X（判定线与音符共用）
                └── note_visibility(...) FADE 事件下音符可见度
                │
        GameScene._update_stage(t)（每帧驱动）
                ├── JudgeLineVisual  形态变形 / 双线分裂 / 淡出 / 反转 / 纵向偏移
                └── NoteVisual       音符跟随车道位置，REVERSE 时自下而上
```

关键点：**判定线与音符共用同一套车道坐标**，所以判定线波动、分裂、镜像时，
音符会跟着一起动，而不是钉在原地。

求值细节：

- 关键帧之间用 `smoothstep` 插值，移动不突兀；
- 多轨道时取 `split_amount` 最高的一条作主判定线（SPLIT 时才真正分成两条）；
- `_events` 对瞬时事件（`duration <= 0`）按 0.6 秒窗口做 ease-out，
  避免"事件一闪而过看不见效果"。

自动化验证见 `tools/E2EChartTest.tscn`（15 项断言：音符/元信息/tracks/events 往返
＋ `StageDirector` 在 STATIC / ZIGZAG / BURST / PULSE 各时刻的求值）。

---

## 构建

### 环境要求

- Godot **4.8-stable**（GL Compatibility 渲染）
- JDK **17**
- Android SDK（build-tools 36.1.0 / platforms android-36）

### 桌面运行

```bash
godot --path PulseParadox
```

## 构建 Android APK

```bash
godot --headless --path PulseParadox --export-release "Android" "build/PulseParadox.apk"
```

产物：`build/PulseParadox.apk`（包名 `com.mzhzyx.pulseparadox`，版本 0.2.0，arm64-v8a + x86_64）。

### 在 Android 模拟器上验证（可选）

`tools/android/run_avd.py` 负责创建 / 启动一台**降配** x86_64 AVD（RAM 1024MB · 2 核 · 1280×720 · swiftshader 软渲染），
刻意适配低配开发机；AVD 数据落在 `E:\AndroidSDK\avd`，不占用系统盘。

```bash
python tools/android/run_avd.py --create     # 首次创建（会按上表降配 config.ini）
python tools/android/run_avd.py --start      # 启动并等待 boot（约 2 分钟）
adb install -r build/PulseParadox.apk
adb shell monkey -p com.mzhzyx.pulseparadox -c android.intent.category.LAUNCHER 1
python tools/android/run_avd.py --shot shot_emu.png   # 截取模拟器画面
python tools/android/run_avd.py --stop
```

> 依赖：`E:\AndroidSDK`（platform-tools + emulator + `system-images;android-34;google_apis;x86_64` + 便携 JDK 17），
>  可先跑 `tools/android/bootstrap_sdk.py` 一次性装好。
>
> 两个易踩点：
>  * 启动 Activity 是 `com.godot.game.GodotAppLauncher`（**不是** `GodotApp`，写错会抛 Binder 异常）；
>  * 首次启动会弹系统「Viewing full screen」提示挡住画面，
>    执行 `adb shell settings put secure immersive_mode_confirmations confirmed` 可永久消除。

---

## 美术资产

角色立绘由 **AI 生成**（浅色调手绘漫画风提示词），白底原图经
`tools/Cutout.gd` 抠图为透明 PNG（梯度屏障 + 连通性 flood fill + 墙膨胀 + 羽化，
专治「白角色 / 白大衣站白背景」）。场景图、UI 图标由 `tools/GenHandDrawn.gd` 离线生成。

```bash
godot --headless --path PulseParadox --script res://tools/Cutout.gd
```

### 资源处理流水线

深色主题确定后，美术资源需要一整套后处理，统一走 `tools/build_art.sh`：

```bash
bash tools/build_art.sh
```

| 步骤 | 脚本 | 作用 |
|---|---|---|
| 1 | `tools/GenHandDrawn.gd` | 程序化生成场景背景（1280×720 深色霓虹：city / rift / lab / sanctum）与 UI 图标 |
| 2 | `tools/darken_ui_assets.py` | 图标由「浅底深图案」反相为「透明底提亮图案」，适配深色主题 |
| 3 | `tools/soften_portraits.py` | 立绘淡边（细 1.2px + 宽 7px 双半径羽化取混合）+ 下半身 ease-in 渐隐；只改 alpha 不改 RGB，保住浅色 |

> `GenHandDrawn._chars()` 已改为直接返回，**不再程序化生成立绘** —— 避免重跑流水线时把 AI 立绘覆盖成矢量图。
> 立绘原图同时备份在 `assets/art/portrait/portrait_src_bak/`，`soften_portraits.py` 幂等，始终从备份读原图。

### 手写体字体

剧情台词使用 **Ma Shan Zheng（马善政楷书）**（Google Fonts，**OFL 1.1，开源可商用**）。

原始字体 5.59 MB，经子集化降到 696 KB：

```bash
python tools/make_handwriting_font.py
```

字符集从 `src/story/StoryData.gd` 全部台词 + 所有 `.gd` 字符串字面量 + UI 常用字收集（约 1074 字）。

---

## 制谱工具

独立的 Godot 4.8 项目，源码在 [PulseParadoxChartEditor](https://github.com/mzhzyx/PulseParadoxChartEditor)。
可视化编排判定线关键帧、四轨音符与演出事件，导出 `.ppz` 谱面包（ZIP），游戏主菜单可直接导入。

---

## 版权与致谢

本项目代码以 **MIT License** 开源。

美术、音乐、音效、字体等第三方素材的来源与授权详见
[`assets/music/CREDITS.md`](assets/music/CREDITS.md) 与 [`assets/sfx/CREDITS.md`](assets/sfx/CREDITS.md)。

`Unrestrained Truth — XH (SG)` 由原作者**单独授权**使用，不在通用开源许可范围内。

---

Copyright © 2026 mzhzyx · [github.com/mzhzyx](https://github.com/mzhzyx)
