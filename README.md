<div align="center">

# QuanClash

**Fast, clean, and ready-to-use proxy client for Windows, macOS, and Android.**

Built with dedicated native experiences on every platform, powered by mihomo.

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/JavayVeneno/QuanClash)](https://github.com/JavayVeneno/QuanClash/releases)
[![GitHub stars](https://img.shields.io/github/stars/JavayVeneno/QuanClash?style=flat)](https://github.com/JavayVeneno/QuanClash/stargazers)
[![Download](https://img.shields.io/badge/Download-Latest-6C5CE7)](https://github.com/JavayVeneno/QuanClash/releases/latest)

[简体中文](README_zh_CN.md)

</div>

<p align="center">
  <img src="snapshots/quanclash-dashboard.png" alt="QuanClash Windows desktop dashboard" width="920">
</p>

## Why QuanClash?

- **Built for each platform** — Windows feels crisp and capable, macOS is a lightweight native Swift app, and Android is designed for one-handed use — while keeping your core workflows consistent across devices.
- **Per-app routing (AppFlow)** — Send different apps through different regions at the same time without changing global proxy settings or writing complex rules.
- **Custom look & live icon tinting** — Both Windows and macOS support Light, Dark, and pure-black OLED themes, a depth toggle, and custom accent colors that tint your in-app icons and your taskbar / Dock icon in real time.
- **Privacy without extra plugins** — Built-in DNS safety checks across all platforms, plus built-in **WebRTC leak protection** on Windows and Android (`Off / Proxy Only / Strict Block`) so you no longer need separate browser extensions.
- **Multi-hop Proxy Chains** — Pair entry and exit nodes per subscription to balance speed and clean egress IPs.
- **Speed & IP purity checked separately** — Low ping does not always mean a clean IP. Run real download tests and inspect exit IP reputation independently from latency.

---

## Windows Desktop

### AppFlow: A different exit for every app

<p align="center">
  <img src="snapshots/quanclash-appflow.gif" alt="QuanClash Windows AppFlow demo" width="920">
</p>

Route multiple desktop apps through different nodes **at the same time** without turning on System Proxy or TUN — for example, Edge via Japan, Chrome via Germany, and your terminal via Hong Kong — without touching Windows network settings.

- **Side-by-side multi-app routing**: Each launched app and its child processes stay on the exit you picked.
- **Clean browser isolation**: When the same browser is already open, AppFlow starts an isolated profile so your everyday logins and bookmarks stay untouched.
- **Quick node selection**: Batch latency tests, single-node checks, and IP risk badges sit right inside the picker.

Good to know:
- Applies to Windows x64 apps launched from QuanClash (already-running apps cannot be attached).
- Voice/video calls and QUIC require a node that supports UDP; otherwise UDP fails or falls back instead of bypassing to direct.

### Personalization & built-in WebRTC protection

<p align="center">
  <img src="snapshots/quanclash-windows-customize.gif" alt="QuanClash Windows appearance customization and WebRTC protection demo" width="920">
</p>

- **Clean categorized Settings**: Matches macOS with organized sections for Appearance, Network, Core & DNS, Sync, and About.
- **Live accent & icon tinting**: Switch between Light, Dark, and pure-black OLED, choose from 5 preset spheres or pick any custom color — the entire UI, app icon, and Windows taskbar icon update immediately.
- **Built-in WebRTC leak protection**: Pick **Off**, **Proxy Only**, or **Strict Block** right in Network settings (with TUN or AppFlow active) to stop browsers from exposing your real public IP — no browser extensions required.
- **Tray-first & window-adaptive**: Start, stop, and switch nodes from the tray panel without opening the main window. When resized narrow, the sidebar automatically shifts into a floating bottom bar.

---

## macOS Native Client

Written specifically for macOS in native Swift — fast to launch, light on memory, and shipped for both **Apple Silicon** and **Intel**.

<p align="center">
  <img src="snapshots/quanclash-macos.png" alt="QuanClash macOS native dashboard and menu bar popover" width="920">
</p>

<p align="center">
  <img src="snapshots/quanclash-macos.gif" alt="QuanClash macOS navigation and theme demo" width="920">
</p>

- **Menu bar first**: A compact two-line live upload/download speed indicator sits in the menu bar; click it to toggle modes, System Proxy, or TUN and switch nodes inline.
- **Keyboard friendly**: Press `⌘K` to jump anywhere or run quick actions from the command palette.
- **Visual subscriptions & drag-and-drop chains**: Browse subscriptions as stacked cards (remote URLs or local files), and drag nodes directly into entry and exit slots to build Proxy Chains.
- **Per-app routing**: Assign individual macOS apps to a specific group, node, or chain when TUN is enabled.
- **Synced appearance & icons**: Light, Dark, and pure-black OLED themes, a depth toggle, and custom accent colors that dynamically update in-app icons, the Dock icon, and the icon in Applications.

---

## Android Mobile

Designed from the ground up for **comfortable one-handed use** without stripping away desktop features.

<p align="center">
  <img src="snapshots/quanclash-mobile-v4.gif" alt="QuanClash Android interactive demo" width="420">
</p>

<p align="center">
  <img src="snapshots/quanclash-mobile-v4.png" alt="QuanClash Android light theme, quick menu, and proxy sheet" width="920">
</p>

- **Interactive 3D globe home**: The globe smoothly rotates toward your active node's region. Swipe up to connect, swipe down to disconnect, or spin it freely with your thumb.
- **One-handed floating hub**: Tap to switch modes (`Rule / Global / Direct`). Press and hold, then slide left for `Proxies / Chains / Config / Monitor / Settings`, or slide up to pick a mode directly.
- **Dark OLED & Light themes**: Pure-black OLED, clean Light, or Follow System.
- **Full desktop parity**: Search, sort, group by region, batch latency tests, IP risk checks, Proxy Chains, scheduled subscription updates, WebRTC leak protection, DNS diagnostics, Wi-Fi On-Demand rules, backups, and Geo resources.

---

## Platform support

| Platform | Status |
|---|---|
| **Windows** | Officially supported; installer and portable zip published with every release |
| **macOS** | Officially supported native client; Apple Silicon and Intel DMGs published |
| **Android** | Officially supported; split-ABI APKs published with every release |
| **Linux** | Buildable from the same Flutter codebase; prebuilt binaries not currently published |

## Download

[![Download for Windows](https://img.shields.io/badge/Download-Windows-0078D6?logo=windows&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![Download for macOS](https://img.shields.io/badge/Download-macOS-000000?logo=apple&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![Download for Android](https://img.shields.io/badge/Download-Android-3DDC84?logo=android&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)

Grab the latest build from [Releases](https://github.com/JavayVeneno/QuanClash/releases). Every release includes `SHA256SUMS`:

- **Windows**: `setup.exe` installer and portable `.zip` (`x64`)
- **macOS**: `arm64` (Apple Silicon) and `amd64` (Intel) `.dmg`
- **Android**: `arm64-v8a` (recommended for most phones), `armeabi-v7a`, and `x86_64` APKs

## Build from source

1. Initialize submodules:

   ```bash
   git submodule update --init --recursive
   ```

2. Build for your platform:

   - **Windows / Android / Linux (Flutter)**: Install Flutter (`3.44.4`) and Go (see `core/go.mod`), then run:

     ```bash
     dart setup.dart windows   # requires GCC, MSVC + CMake, Inno Setup, Rust
     dart setup.dart android   # requires JDK 17, Android SDK & NDK
     dart setup.dart linux     # requires GTK and keybinder dev packages
     ```

   - **macOS (Native Swift)**: On macOS 14+ with Go and Swift installed:

     ```bash
     cd core && GOOS=darwin CGO_ENABLED=0 go build -tags=with_gvisor -o ../libclash/macos/QuanClashCore . && cd ..
     chmod +x macos_swift/scripts/package_app.sh
     macos_swift/scripts/package_app.sh release
     ```

## Contributing & License

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the development workflow, [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for community expectations, and [SECURITY.md](SECURITY.md) for reporting vulnerabilities.

QuanClash is open source under the **GNU General Public License v3.0**. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

- Upstream project: [FlClash](https://github.com/chen08209/FlClash) (GPL-3.0)
- Proxy core: [mihomo / Clash.Meta](https://github.com/MetaCubeX/mihomo) (GPL-3.0)
