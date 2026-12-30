<div align="center">

# 🌿 TouchBar-Terrarium

**Turn your forgotten MacBook Pro Touch Bar into a living 30fps pixel-art terrarium — with a free-roaming AI coding pet, real-time weather & holidays, an overheating steam load gauge, music headphones, drag-to-feed snacks, a desktop Control Studio, and an anti-sleep guard.**

[English](README.md) · [简体中文](README_CN.md) · [Download v1.0.0 Release](https://github.com/sijieli08-art/TouchBar-Terrarium/releases)

<br/>

![TouchBar Terrarium Animated Demo](Showcase/TouchBar_Terrarium_Demo.gif)

<br/>

![TouchBar Terrarium Feature Showcase](Showcase/TouchBar_Terrarium_Banner.png)

</div>

---

## Why TouchBar-Terrarium?

Most MacBook Pro Touch Bars sit unused—or look visually fragmented with mixed emojis, system icons, and static gray buttons.

**TouchBar-Terrarium** replaces the entire `2008×60` Retina OLED strip with a **single unified 30fps native CoreGraphics pixel-art canvas** (built on a custom fork of open-source [MTMR](https://github.com/Toxblh/MTMR)), paired with a native SwiftUI **big-screen Control Studio** (`PixelWorld Studio.app`) and **KeepRun** (a menu-bar-only anti-sleep, clamshell, network & Touch Bar keep-awake utility).

---

## ✨ Highlights

### 🤖 Living Pixel Companion & AI Agent Bridge
- **Free-roaming pixel robot** on a Minimal Cream (`#F5F2EB`) + Terracotta Orange (`#DC7856`) OLED canvas using a custom **5×7 pixel bitmap font**.
- **AI Coding Agent Hooks**: Syncs live with coding agents (`THINKING...`, `RUNNING...`, `DONE!` + celebratory fireworks).
- **Interactive Touch**: Tap the robot to pet it (hearts + jump), tap empty floor to summon it, long-press to open your IDE.
- **Drag-to-Feed Random Snack Basket**: Hold & drag snacks (`battery`, `token chip`, `dango`, `mochi`, `cake`, plus 7 seasonal exclusives) out of the left woven basket onto the floor—or quick-tap to toss them in an arc—and watch the robot sprint over and chomp them!

### 🐈‍⬛ Visiting Guest Cameo (Built-in Pixel Black Cat + Custom PNG Support)
- Every ~30 minutes (or on demand from the Studio), an original hand-drawn **Pixel Black Cat** trots onto your Touch Bar, sits beside the robot (`MEOW!`), swishes its tail, purrs when tapped, and strolls away.
- **Bring Your Own Guest**: Drop transparent PNG frames (`idle_0..3.png`, `happy_0..1.png`, optional `working_0..1.png`) into `~/Library/Application Support/KeepRun/avatar/guest/` to bring **any custom pixel character** into your terrarium!

### 🌦️ Full-Width Real-Time Weather & Global Holidays
- Seamless particle engine covering **all 2008 physical pixels**—weather flows *over* and interacts *with* UI controls:
  - **Snow / Christmas**: Multi-layer snowflakes + crisp white **snow caps resting on UI icons** (which melt off the steam gauge when your Mac heats up!).
  - **Sakura Season**: Tumbling 4-frame cherry blossom petals + blossom headband + petals resting on icons.
  - **Rain**: Diagonal rain streaks splashing directly off UI icon tops, the robot's head, and the OLED floor.
  - **Holidays**: New Year / National Day fireworks, Lunar New Year snow + red-gold fireworks, Mid-Autumn golden full moon + twinkling stars, Halloween glowing wisps.
- **Smart Auto-Revert & Holiday+Weather Overlay**: Manually preview any theme and auto-revert to real-world `AUTO` the next morning (or after 4h); optionally layer real rain/snow on top of festival themes.

### ⚙️ Max-Size Composite Steam Load Gauge
- Sits right next to brightness/volume controls and monitors **CPU + macOS Memory Pressure + Thermal State** in real time (calibrated for Apple Silicon Macs).
- When your Mac works hard, the needle slams into **RED**, and the entire gauge **bounces and puffs rising white pixel steam clouds**!
- **Two Full-Height Styles**: Half-circle car tachometer (default) ↔ Vintage circular brass pressure valve.
  - **Tap**: View live `Cxx% Mxx%` readout + quick steam hiss.
  - **Double-tap**: Trigger a 3.5s full-load redline steam demo anytime.
  - **Long-press**: Toggle between Tachometer and Brass Valve.

### 🎧 Music Visualizer & Headphones (Zero Permissions!)
- Uses macOS CoreAudio Process Object API (`kAudioHardwarePropertyProcessObjectList`) to detect **dedicated music players only** (Apple Music, Spotify, NetEase Cloud Music, QQ Music, VOX, TIDAL, Qobuz, YesPlayMusic, etc.)—automatically ignoring browsers & video apps (YouTube, Bilibili, Safari, Chrome).
- Works across **every season/theme**: the robot puts on pixel headphones, gently sways its head to the beat with a floating golden `♪`, and lights up minimal warm pixel equalizer bars along the floor.

### 🖐️ Tactile Finger Toys
- **Localized Finger Wind**: Swipe across the Touch Bar to locally swirl only the petals, snowflakes, raindrops, bubbles, or steam right under your fingertip—no whole-screen scrolling illusion.
- **Double-Tap Stage Toys**: Double-tap empty space to launch **1:1 round crisp 2px pixel fireworks**, **iridescent floating pixel bubbles** (blowable with finger wind!), **diagonal stardust shooting stars**, or **sprouting pixel floor flowers** (random or locked to your favorite in Studio).

### 🖥️ Big-Screen Control Studio (`PixelWorld Studio.app`) & KeepRun
- **PixelWorld Studio**: Native dark SwiftUI desktop console with **0ms in-process sync** to your Touch Bar—10-theme visual picker, weather city setup, guest cameo summon & custom folder shortcut, gauge style & sensitivity, double-tap toy picker, music filter, and KeepRun quick actions.
- **KeepRun (`KeepRun.app`)**: Pure menu-bar-only (`LSUIElement`) anti-sleep utility with countdown timers, clamshell (lid-closed) guard, network monitor, process watcher, thermal cutoff, and **Touch Bar Always-Awake** mode (prevents the 60s macOS Touch Bar auto-dim).

---

## 📦 Quick Install (Prebuilt Apple Silicon macOS)

1. Download **`TouchBar-Terrarium-v1.0.0-macOS-arm64.zip`** from [**Releases**](https://github.com/sijieli08-art/TouchBar-Terrarium/releases).
2. Unzip and run the included installer script:
   ```bash
   cd TouchBar-Terrarium-v1.0.0-macOS-arm64
   ./install.sh
   ```
3. Open **PixelWorld Studio** from Spotlight, `/Applications/PixelWorld Studio.app`, the menu bar icon, or the Touch Bar hourglass (`STUDIO`).
4. *(Optional, for Touch Bar Always-Awake)* Grant **Accessibility** permission to `/Applications/KeepRun.app` in *System Settings → Privacy & Security → Accessibility*.

> **Requirements:** macOS 12+ on a MacBook Pro with Touch Bar (prebuilt release targets Apple Silicon `arm64`; Intel Macs can build from source via Xcode).

---

## 🛠️ Build From Source

```bash
git clone https://github.com/sijieli08-art/TouchBar-Terrarium.git
cd TouchBar-Terrarium

# 1. Build & install KeepRun (menu-bar anti-sleep + Touch Bar keep-awake)
./Scripts/build_app.sh

# 2. Build & install CustomMTMR (30fps PixelWorld + PixelWorld Studio)
./Scripts/build_custom_mtmr.sh

# 3. Run KeepRun unit tests (35 tests)
swift run KeepRunSelfTest
```

---

## 🗺️ Architecture

| Component | Path | Role |
| :--- | :--- | :--- |
| **PixelWorld Engine** | `CustomMTMR/MTMR/Widgets/PixelWorldBarItem.swift` | 30fps `2008×60` CoreGraphics pixel canvas, physics, weather, gauges, guest cameo & touch gestures |
| **Desktop Control Studio** | `CustomMTMR/MTMR/Widgets/PixelWorldStudio.swift` | Native SwiftUI big-screen control center with live telemetry & 0ms in-process sync |
| **KeepRun App** | `Sources/KeepRun/` & `Sources/KeepRunApp/` | Menu-bar-only anti-sleep, clamshell, network, process & Touch Bar keep-awake daemon |
| **Weather Helper CLI** | `Sources/KeepRunAvatar/main.swift` | Lightweight background weather fetcher (`wttr.in`) writing local JSON cache |
| **Agent Hook Script** | `Scripts/agy_avatar_hook.sh` | Lifecycle hook bridging AI coding agents (`thinking`/`working`/`done`) to the robot |

---

## 🙏 Credits & License

- Built on top of the awesome open-source [**MTMR (My TouchBar My Rules)**](https://github.com/Toxblh/MTMR) by Anton Palgunov (MIT License).
- Released under the [MIT License](LICENSE).

<div align="center">
  <sub>If this revived your MacBook's Touch Bar, consider dropping a ⭐!</sub>
</div>
