<div align="center">

# QuanClash

A Windows, macOS (Native Swift) & Android proxy client built on mihomo.

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/JavayVeneno/QuanClash)](https://github.com/JavayVeneno/QuanClash/releases)
[![GitHub stars](https://img.shields.io/github/stars/JavayVeneno/QuanClash?style=flat)](https://github.com/JavayVeneno/QuanClash/stargazers)

[简体中文](README_zh_CN.md)

</div>

<p align="center">
  <img src="snapshots/quanclash-dashboard.png" alt="QuanClash Windows desktop dashboard" width="920">
</p>

## What is QuanClash?

QuanClash is a cross-platform proxy client for **Windows**, **macOS**, and **Android** built on
[mihomo](https://github.com/MetaCubeX/mihomo) (Clash.Meta).

- **On Windows**, it is a desktop-first client with a Windows 11 Fluent title bar,
  frosted-glass visual system, adaptive top/side navigation, fixed dashboard layout,
  a tray panel that starts, stops and switches nodes without opening the main window,
  and **AppFlow** for per-application Mihomo egress routing.
- **On macOS**, it is a dedicated **Native SwiftUI + AppKit** client (`macos_swift/`)
  tailored to macOS with spatial glass aesthetics, a compact two-line menu bar speed
  readout & inline node switcher, 3D stacked subscription cards, a drag-and-drop
  Dual-Hop Proxy Chains workbench, VIF (`utun`) per-app AppFlow routing, and dynamic
  accent tinting that updates both in-app icons and the live macOS Dock / `/Applications` icon.
- **On Android**, **Mobile v4** reimagines the mobile client around a single-surface
  3D dot-matrix globe canvas, an Obsidian-Amethyst QuanClash floating hub with an
  orthogonal **Liquid Glass L-Dock**, and desktop-parity frosted modal sheets.

The project is a modified version of [FlClash](https://github.com/chen08209/FlClash).
It keeps the GPL-3.0 license and documents the upstream attribution in
[NOTICE](NOTICE).

## AppFlow (Windows Desktop Per-App Routing)

<p align="center">
  <img src="snapshots/quanclash-appflow.gif" alt="QuanClash Windows AppFlow demo" width="920">
</p>

Assign different existing Mihomo nodes or proxy groups to individual Windows x64 applications — completely independent of Windows System Proxy and TUN:

- **Concurrent Multi-App Egresses.** Run multiple applications simultaneously on separate Mihomo nodes or proxy groups (for example, Edge via Japan, Chrome via Germany, and Git Bash via Hong Kong) without altering Windows proxy, DNS, or route settings.
- **TCP + UDP/QUIC + In-Process Fake-IP DNS.** Uses per-session loopback Mihomo SOCKS5 (`CONNECT` + `UDP ASSOCIATE`) listeners with random credentials to route new TCP and UDP/QUIC traffic and resolve domains remotely via in-process Fake-IP mapping.
- **Recursive Child Inheritance.** Multi-process browsers and CLI descendants automatically inherit the launched app's egress without per-child setup.
- **Integrated Speed & Purity Checks.** Test latency individually or in batch and inspect node quality / IPPure risk badges right inside the egress picker.

Scope and limits:

- Windows x64 applications launched by QuanClash and their descendants only. Attaching to already-running processes, 32-bit/ARM64 processes, and elevated or protected processes are not supported.
- UDP/QUIC requires the selected egress to support UDP. When it does not, the app's UDP fails or falls back to TCP — it never falls through to a direct connection.
- DNS interception covers the Winsock `getaddrinfo` family. Apps using their own DoH/DoT or private resolver may bypass domain interception, but their connections still use the selected egress.
- When an instance of the same browser is already running, the session launches it with an isolated profile directory, so logins and bookmarks stay separate from the everyday browser.

## macOS Native Swift Client

Built from scratch with SwiftUI + AppKit (`macos_swift/`) and bundled with the Go `QuanClashCore` (mihomo) binary and Geo databases for both Apple Silicon (`arm64`) and Intel (`amd64`):

- **Desktop Parity & Native Ergonomics.** Real-time Dashboard (speed curve, traffic donut, node speed test, network & egress IP risk checks), region-grouped Proxies with floating region rail & card/list views, 3D stacked subscription carousel with smooth spring transitions, Dual-Hop Proxy Chains drag-and-drop workbench, live Connections monitor, and VIF (`utun`) per-app AppFlow routing.
- **Menu Bar First.** Compact two-line stacked upload/download menu bar speed indicator, expandable inline group/node switcher popover, single-window lifecycle, silent launch, minimize-to-menu-bar, and `⌘K` Command Palette.
- **Adaptive Glass & Dynamic Icon Tinting.** Light / Dark / OLED spatial themes, Frosted Refractive Lens + Top Spotlight fluid switchers, and a custom HSB / Hex / Eyedropper (`NSColorSampler`) accent picker that dynamically tints in-app icons, the live macOS Dock icon, and `/Applications/QuanClash.app`.
- **Lean Memory Footprint.** Bounded thumbnail caches, lazy menu bar popover teardown, occlusion-aware telemetry/animation pausing, and `GOGC` / `GOMEMLIMIT` core heap caps.

## Android Mobile v4

<p align="center">
  <img src="snapshots/quanclash-mobile-v4.png" alt="QuanClash Android Mobile v4 showcase" width="920">
</p>

- **3D Dot-Matrix Globe.** Natural Earth 110m dot-matrix sphere that smoothly tracks
  the active proxy node's geography, with swipe-up to connect and swipe-down to disconnect.
- **Obsidian-Amethyst Hub & Liquid Glass L-Dock.** Tap the floating QuanClash orb to
  switch outbound modes (each mode reflects a distinct gold rim: crescent for Rule,
  360° halo for Global, minimal spark for Direct). Long-press to expand a Liquid Glass
  capsule rail horizontally (`Proxy / Chains / Config / Monitor / Settings`) and a mode rail
  vertically (`Global / Rule / Direct`) for one-handed thumb sliding.
- **Dark OLED & Light Porcelain Themes.** Pure `#000000` OLED dark mode, Light
  Porcelain mode, and Follow System switching, paired with Android-wide Liquid Glass
  transparent-lens switches.
- **Desktop Feature Parity.** Frosted modal sheets cover Proxy search, sorting, region
  grouping, expand/collapse all, batch latency tests and node risk checks; Config
  import, editor and auto-update scheduling; Monitor telemetry, DNS path diagnostics,
  On-Demand rules, Backup & Restore, and Geo resources.

## Why QuanClash?

- **Windows AppFlow per-app routing.** Independent egress per app, concurrently and
  without System Proxy or TUN.
- **Desktop-first on Windows.** Windows 11 Fluent title bar, top navigation in normal
  windows, side rail when maximized, and a tray-first workflow.
- **Native SwiftUI + AppKit on macOS.** Dedicated macOS client with menu-bar-first workflow, dynamic accent & real Dock/Applications icon tinting, and low memory overhead.
- **One-handed Mobile v4 on Android.** Single-surface globe canvas plus Liquid Glass
  L-Dock navigation instead of nested tab clutter.
- **DNS safety by design.** Explicit `compatible`, `proxyOnly` and `custom` modes
  plus a read-only DNS path diagnostic across desktop and mobile.
- **Real engineering.** Go mihomo core, native SwiftUI/AppKit macOS app, Rust Windows helper, native C++ Windows x64 AppFlow plugin, framed IPC over named
  pipes / Unix sockets, 800+ Flutter & Swift tests, and automated Windows + macOS + Android GitHub Actions CI.

## Platform support

| Platform | Status |
|---|---|
| Windows | Primary desktop target; built and tested in CI for every release (installer + portable zip) |
| macOS | Native SwiftUI + AppKit desktop target (`macos_swift/`); built and tested in CI (`arm64` & `amd64` DMGs) |
| Android | Primary mobile target (Mobile v4); built in CI for every release (split-per-ABI APKs) |
| Linux | Buildable from the same Flutter codebase (inherited from FlClash), not currently tested or published |

## Features

- **AppFlow (Windows & macOS):** Per-application node/group routing with child-process
  inheritance, installed-app discovery, and inline latency & quality checks (Windows via
  private loopback SOCKS5 + Fake-IP; macOS via VIF `utun` dynamic tunnel router).
- **Proxy Chains:** Per-profile multi-hop entry/exit groups or single-node links,
  with the active chain shown on Desktop and Android in Rule and Global modes.
- **Windows Desktop:** Frosted-glass UI, Windows 11 Fluent title bar, light/dark/pure-black
  themes, adaptive navigation, fixed dashboard and a pop-up tray panel.
- **macOS Native Swift:** Spatial Light/Dark/OLED themes, fluid Frosted Lens + Spotlight
  controls, custom color picker with live Dock & `/Applications` icon tinting, two-line
  menu bar speed indicator with quick node switcher, WebDAV two-way sync, and local backup/restore.
- **Android Mobile v4:** 3D dot-matrix globe, Liquid Glass L-Dock, Liquid Glass switches,
  monochrome QuanClash VPN status-bar & Quick Settings tile icons, and full-parity
  frosted sheets.
- **Core & Routing:** Subscription profiles, rule/script overrides, WebDAV sync,
  system proxy, TUN mode, per-app proxy (Android), and On-Demand Wi-Fi rules.
- **DNS & Quality:** TCP/UDP DNS with explicit DNS safety modes
  (`compatible`, `proxyOnly`, `custom`), read-only DNS path diagnostic, and manual
  node-quality checks (Cloudflare and opt-in IPPure) separate from latency ranking.
- **Telemetry:** Real-time connections, request logs, runtime logs, traffic breakdown,
  and incremental TrafficClass inspection.

## Download

[![Download for Windows](https://img.shields.io/badge/Download-Windows-0078D6?logo=windows&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![Download for macOS](https://img.shields.io/badge/Download-macOS%20(Swift)-000000?logo=apple&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![Download for Android](https://img.shields.io/badge/Download-Android-3DDC84?logo=android&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)

Builds are published on the
[Releases](https://github.com/JavayVeneno/QuanClash/releases) page. Releases ship
Windows (installer + portable zip), macOS Native Swift (`arm64` Apple Silicon + `amd64` Intel DMGs), and Android (`arm64-v8a`, `armeabi-v7a`, `x86_64` APKs).

## Build

1. Update submodules:

   ```bash
   git submodule update --init --recursive
   ```

2. Install Flutter and Go. CI uses Flutter stable (3.44.4) and the Go version declared
   in `core/go.mod`.

3. Build the app for your target platform:

   ```bash
   dart setup.dart android
   dart setup.dart windows
   dart setup.dart linux
   dart setup.dart macos
   ```

   - **Windows:** install GCC, Visual Studio C++ build tools (MSVC + CMake) and Inno Setup; `plugins/rust_api` also requires a Rust toolchain.
   - **Android:** install JDK 17, Android SDK and NDK, and set `ANDROID_NDK`.
   - **Linux:** install GTK and keybinder dependencies:
     `sudo apt-get install libayatana-appindicator3-dev libkeybinder-3.0-dev`
   - **macOS (Native Swift):** build `QuanClashCore` in `core/` (`GOOS=darwin CGO_ENABLED=0 go build -tags=with_gvisor -o ../libclash/macos/QuanClashCore .`) and run `macos_swift/scripts/package_app.sh release` (requires macOS 14+ & Swift 5.10+).

## Project layout

- `lib/` — Flutter application (Windows desktop UI, Android Mobile v4, managers, providers, core transport).
- `macos_swift/` — Native macOS SwiftUI + AppKit client, SPM unit tests, and `.app` packaging scripts.
- `core/` — Go wrapper around the mihomo core plus QuanClash-specific actions.
- `core/Clash.Meta/` — mihomo submodule (GPL-3.0).
- `plugins/` — local Flutter plugins (Rust API, setup/build tooling, the Windows AppFlow capture plugin and platform helpers).

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md)
for the build, test and code-generation workflow, [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
for community expectations, and [SECURITY.md](SECURITY.md) for reporting
vulnerabilities privately.

## License and attribution

QuanClash is free software under the **GNU General Public License v3.0**. See
[LICENSE](LICENSE) and [NOTICE](NOTICE).

- Upstream project: [FlClash](https://github.com/chen08209/FlClash),
  Copyright (C) chen08209 and contributors, GPL-3.0.
- Data plane: [mihomo / Clash.Meta](https://github.com/MetaCubeX/mihomo),
  GPL-3.0.

Changes made in this fork include rebranding, the Windows desktop UI redesign,
Windows AppFlow per-app routing, the native macOS SwiftUI + AppKit client, Proxy Chains, Android Mobile v4 single-surface
redesign, DNS safety configuration and diagnostics, node-quality checks,
incremental connection inspection and TrafficClass groundwork.
The git history records the details.
