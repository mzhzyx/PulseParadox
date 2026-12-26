# Pulse Paradox / 脉搏悖论

> 一款设定在「共鸣层」世界观下的 Android 音游 —— 手绘漫画风 × 浅色纸面 × 非公式化动态判定线。

**Copyright © 2026 mzhzyx (GitHub: [mzhzyx](https://github.com/mzhzyx))**

联系：QQ 2807043960 · zyx7263@qq.com

---

## 下载

| 产物 | 说明 |
|---|---|
| [PulseParadox-v0.1.2.apk](https://github.com/mzhzyx/PulseParadox/releases/latest) | Android 安装包（arm64-v8a，约 122 MB，发布密钥签名） |
| [PulseParadoxChartEditor.exe](https://github.com/mzhzyx/PulseParadoxChartEditor/releases) | 制谱工具（Windows x64，需与同名 `.pck` 同目录） |

最新版本与历史版本见 [Releases](https://github.com/mzhzyx/PulseParadox/releases)。

---

## 概述

《脉搏悖论》是一款 4 轨手机音游，世界观与《Phigros》《Arcaea》同属「近未来 / 异质空间」类设定，
但叙事重心在**人与共鸣层的长期共生关系**上，为长期运营预留了完整的章节骨架。

核心体验：

- **手绘漫画风美术** — 角色立绘、场景、UI 全部为手绘线稿质感，浅色纸面主题
- **非公式化判定线** — 判定线会移动、消失、分裂、旋转、镜像，而非固定横线
- **共鸣值与悖论模式** — 连击累积触发双轨分裂，进入高密度谱面区间
- **漫画分镜剧情** — 以分镜 + 人物对话推进，章节化叙事

---

## 玩法

| 系统 | 说明 |
|---|---|
| 音符 | TAP / HOLD / SLIDE / FLICK 四种，4 轨 |
| 判定窗口 | PERFECT ±45ms · GREAT ±90ms · GOOD ±135ms |
| 判定线形态 | STATIC / SHIFT / WAVE / CONVERGE / DIVERGE / SPIRAL / ZIGZAG / SPLIT / MERGE / MIRROR |
| 演出事件 | FADE / BURST / VANISH / REVERSE / GRAVITY / FREEZE / PULSE / SCALE |
| 共鸣值 | 连击累积至 1.0 触发悖论模式（双轨分裂） |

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

产物：`build/PulseParadox.apk`（包名 `com.mzhzyx.pulseparadox`，版本 0.1.2，arm64-v8a）。

---

## 美术资产

角色立绘由 **AI 生成**（浅色调手绘漫画风提示词），白底原图经
`tools/Cutout.gd` 抠图为透明 PNG（梯度屏障 + 连通性 flood fill + 墙膨胀 + 羽化，
专治「白角色 / 白大衣站白背景」）。场景图、UI 图标由 `tools/GenHandDrawn.gd` 离线生成。

```bash
godot --headless --path PulseParadox --script res://tools/Cutout.gd
```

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
