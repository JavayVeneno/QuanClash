<div align="center">

# QuanClash

A Windows & Android proxy client built on mihomo.

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/JavayVeneno/QuanClash)](https://github.com/JavayVeneno/QuanClash/releases)
[![GitHub stars](https://img.shields.io/github/stars/JavayVeneno/QuanClash?style=flat)](https://github.com/JavayVeneno/QuanClash/stargazers)

[简体中文](README_zh_CN.md)

</div>

<p align="center">
  <img src="snapshots/quanclash-dashboard.png" alt="QuanClash Windows desktop dashboard" width="920">
</p>

## What is QuanClash?

QuanClash is a cross-platform proxy client for **Windows** and **Android** built on
[mihomo](https://github.com/MetaCubeX/mihomo) (Clash.Meta).

- **On Windows**, it is a desktop-first client with a Windows 11 Fluent title bar,
  frosted-glass visual system, adaptive top/side navigation, fixed dashboard layout,
  a tray panel that starts, stops and switches nodes without opening the main window,
  and **AppFlow** for per-application Mihomo egress routing.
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
- **One-handed Mobile v4 on Android.** Single-surface globe canvas plus Liquid Glass
  L-Dock navigation instead of nested tab clutter.
- **DNS safety by design.** Explicit `compatible`, `proxyOnly` and `custom` modes
  plus a read-only DNS path diagnostic on both Windows and Android.
- **Real engineering.** Go mihomo core, Rust Windows helper, native C++ Windows x64 AppFlow plugin, framed IPC over named
  pipes, 800+ Flutter tests and automated Windows + Android GitHub Actions CI.

## Platform support

| Platform | Status |
|---|---|
| Windows | Primary desktop target; built and tested in CI for every release (installer + portable zip) |
| Android | Primary mobile target (Mobile v4); built in CI for every release (split-per-ABI APKs) |
| macOS, Linux | Buildable from the same codebase (inherited from FlClash), not currently tested or published |

## Features

- **AppFlow (Windows):** Per-application node/group routing with child-process
  inheritance, TCP + UDP/QUIC, Fake-IP DNS, installed-app discovery, and inline
  latency & purity checks.
- **Proxy Chains:** Per-profile multi-hop entry/exit groups or single-node links,
  with the active chain shown on Desktop and Android in Rule and Global modes.
- **Windows Desktop:** Frosted-glass UI, Windows 11 Fluent title bar, light/dark/pure-black
  themes, adaptive navigation, fixed dashboard and a pop-up tray panel.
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
[![Download for Android](https://img.shields.io/badge/Download-Android-3DDC84?logo=android&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)

Builds are published on the
[Releases](https://github.com/JavayVeneno/QuanClash/releases) page. Each release ships
Windows (installer + portable zip) and Android (`arm64-v8a`, `armeabi-v7a`, `x86_64` APKs).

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
   - **macOS:** install `appdmg` (`npm install -g appdmg`).

## Project layout

- `lib/` — Flutter application (Windows desktop UI, Android Mobile v4, managers, providers, core transport).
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
Windows AppFlow per-app routing, Proxy Chains, Android Mobile v4 single-surface
redesign, DNS safety configuration and diagnostics, node-quality checks,
incremental connection inspection and TrafficClass groundwork.
The git history records the details.
