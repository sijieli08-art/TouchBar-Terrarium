<div align="center">

# 🌿 TouchBar-Terrarium（Touch Bar 像素微缩生态缸）

**把吃灰的 MacBook Pro Touch Bar，改造成一个 30fps 活生生的像素微缩世界——自带自由漫游 AI 伴侣机器人、实时天气与中外节日、满载跳动冒蒸汽负载表、听歌戴耳机摇头、拖拽喂食、像素小黑猫客串、大屏控制台与 KeepRun 防休眠守护。**

[English](README.md) · [简体中文](README_CN.md) · [下载 v1.0.0 成品包](https://github.com/sijieli08-art/TouchBar-Terrarium/releases)

<br/>

![TouchBar Terrarium 动态演示](Showcase/TouchBar_Terrarium_Demo.gif)

<br/>

![TouchBar Terrarium 核心场景总览](Showcase/TouchBar_Terrarium_Banner.png)

</div>

---

## 为什么做这个项目？

很多带 Touch Bar 的 MacBook Pro 要么常年吃灰，要么左边 Emoji、中间普通图标、右边系统细线，视觉非常割裂。

**TouchBar-Terrarium** 基于开源 [MTMR](https://github.com/Toxblh/MTMR) 深度魔改，用一整块 **`2008×60` Retina 30fps 纯像素自绘画布**统一整条 Touch Bar，并配套了原生 SwiftUI **大屏控制软件**（`PixelWorld Studio.app`）和纯菜单栏**防休眠守护工具**（`KeepRun.app`）。

---

## ✨ 核心功能

### 🤖 自由漫游像素小机器人 & AI 智能体联动
- 极简米白（`#F5F2EB`）× 陶土橙（`#DC7856`）纯黑 OLED 审美，全部文字采用自绘 **5×7 纯像素点阵字体**，零灰底边框。
- **AI 编程助手状态联动**：自动同步 `THINKING...`、`RUNNING...`、`DONE!`（任务完成自动绽放庆祝烟花）。
- **直接触控互动**：摸头会开心跳起冒爱心，单击空白地板叫它走过来，长按打开 IDE。
- **随机像素零食小筐（拖拽投喂）**：按住左侧小筐里的电池、芯片、三色团子、糯米糍、小蛋糕（以及 7 种季节限定零食）直接拖到地板上松手，或单击抛物线扔出去，小机器人会立刻哒哒哒跑去吃掉！

### 🐈‍⬛ 串门小伙伴系统（内置原创像素小黑猫 + 支持自定义角色）
- 默认每 30 分钟（大屏可调 15/30/60 分钟或一键召唤），一只戴着陶土橙金铃铛项圈的**原创像素小黑猫**会踱步走进你的 Touch Bar，坐在小机器人身旁打招呼 `MEOW!`、摇尾巴，轻点它会眯眼开心冒爱心。
- **自定义任意客串角色**：只需把透明 PNG 序列帧（`idle_0..3.png`、`happy_0..1.png`，可选 `working_0..1.png`）放入 `~/Library/Application Support/KeepRun/avatar/guest/`，就能让任何你喜欢的角色来 Touch Bar 串门！

### 🌦️ 整条 2008px 无断层实时天气 & 中外节日
- 粒子无缝覆盖整条 Touch Bar 并直接与 UI 交互：
  - **冬雪 / 圣诞**：多层雪花飘落 + UI 图标顶部**覆盖像素积雪**（表盘发烫时顶上的雪还会融化）。
  - **樱花季**：4 帧翻滚像素樱花瓣 + 樱花头饰 + 图标角落落花瓣。
  - **阴雨**：斜飘像素雨丝，会在 UI 图标顶部、机器人头顶与地板溅起真实水花。
  - **中外节日**：跨年/国庆正圆烟花、春节红金瓜皮帽+飘雪烟花、中秋金黄满月+星空、万圣女巫帽+鬼火。
- **智能现实回正 & 节日叠加天气**：手动选主题后支持次日凌晨或 4 小时自动切回 `AUTO`；`AUTO` 下支持节日叠加真实降雨/降雪。

### ⚙️ 满高综合负载蒸汽表（双造型一键切换）
- 位于右侧亮度/音量键紧左侧，原生实时综合评估 **CPU + macOS 内存压力 + 机身热状态**（针对 Apple Silicon 校准）。
- 电脑重负载时，指针飙进**红区**，表盘会原地**跳动并持续喷出大团像素白蒸汽**！
- **双满高造型**：半圈汽车加速仪表盘（默认）↔ 复古圆形黄铜气压阀。
  - **单击表盘**：临时显示实时 `Cxx% Mxx%` 负载并微喷蒸汽。
  - **双击表盘**：随时触发 3.5 秒满载飙红跳动冒蒸汽测试。
  - **长按表盘**：直接切换两种表盘造型。

### 🎧 像素音律舞台（零权限识别纯音乐软件）
- 采用 macOS 原生 CoreAudio 进程音频 API（`kAudioHardwarePropertyProcessObjectList`），**零权限弹窗**精准识别 Apple Music、网易云音乐、QQ 音乐、Spotify、汽水音乐、酷狗/酷我、YesPlayMusic、VOX 等纯音乐软件，**自动过滤 B 站、Safari、Chrome（YouTube 等视频网页）**。
- 无论当前处于什么季节或节日，听歌时小机器人自动戴上像素耳机、跟着节拍**只左右轻晃脑袋**（配金色小音符），舞台底边浮现克制的暖色像素律动条。

### 🖐️ 指尖小彩蛋
- **指尖局部刮风**：手指横滑只局部扰动指尖周围的花瓣、雪花、雨丝、泡泡与蒸汽，呈现真实空气乱流，绝无“整屏滚动”违和感。
- **双击舞台 4 种像素彩蛋**：双击空白处可随机（或指定）放出 **1:1 正圆细腻 2px 像素烟花**、**可被手指吹跑的透明像素泡泡**、**斜划过夜空的星尘流星**、或**从地板长出的像素小花**。

### 🖥️ 大屏桌面控制台（`PixelWorld Studio.app`）& KeepRun 防休眠
- **PixelWorld Studio**：原生暗黑暖色 SwiftUI 大屏控制中心，与 Touch Bar 进程内 **0 毫秒实时同步**——10 主题卡片切换、天气城市配置、小黑猫召唤与自定义目录入口、表盘造型与灵敏度、双击彩蛋模式、音律开关与 KeepRun 快捷联动一应俱全。
- **KeepRun**：纯菜单栏无 Dock 图标的防休眠伴侣，支持倒计时、合盖（Clamshell）防休眠、断网监控、进程绑定、高温熔断，以及**防 Touch Bar 60 秒自动熄屏**常亮守护。

---

## 📦 一键安装（Apple Silicon 成品包）

1. 前往 [**Releases**](https://github.com/sijieli08-art/TouchBar-Terrarium/releases) 下载 `TouchBar-Terrarium-v1.0.0-macOS-arm64.zip`。
2. 解压后在终端运行自带的一键安装脚本：
   ```bash
   cd TouchBar-Terrarium-v1.0.0-macOS-arm64
   ./install.sh
   ```
3. 从 Spotlight 搜索 `PixelWorld Studio`、访达 `/Applications`、顶部菜单栏图标或 Touch Bar 沙漏里的 `STUDIO` 即可打开大屏控制台。
4. *(可选，如需防止 Touch Bar 60 秒自动熄灭)* 在「系统设置 → 隐私与安全性 → 辅助功能」中允许 `/Applications/KeepRun.app`。

---

## 🛠️ 从源码编译

```bash
git clone https://github.com/sijieli08-art/TouchBar-Terrarium.git
cd TouchBar-Terrarium

# 1. 编译安装 KeepRun
./Scripts/build_app.sh

# 2. 编译安装 CustomMTMR（30fps 像素世界 + 大屏控制台）
./Scripts/build_custom_mtmr.sh

# 3. 运行 KeepRun 单元测试（35 项全通过）
swift run KeepRunSelfTest
```

---

## 🙏 致谢与协议

- Touch Bar 底层框架基于开源项目 [**MTMR (My TouchBar My Rules)**](https://github.com/Toxblh/MTMR)（MIT License）魔改。
- 本项目采用 [MIT License](LICENSE) 开源。如果它救活了你的 Touch Bar，欢迎点个 ⭐！
