# Pulse Paradox / 脉搏悖论

> 一款设定在「共鸣层」世界观下的 Android 音游 —— 手绘漫画风 × 浅色纸面 × 非公式化动态判定线。

**Copyright © 2026 mzhzyx (GitHub: [mzhzyx](https://github.com/mzhzyx))**

联系：QQ 2807043960 · zyx7263@qq.com

---

## 下载

| 产物 | 说明 |
|---|---|
| [PulseParadox-v0.1.1.apk](https://github.com/mzhzyx/PulseParadox/releases) | Android 安装包（arm64-v8a，约 119 MB） |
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

产物：`build/PulseParadox.apk`（包名 `com.mzhzyx.pulseparadox`，版本 0.1.1，arm64-v8a）。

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
