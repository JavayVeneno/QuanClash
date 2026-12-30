# Changelog

QuanClash is a modified version of [FlClash](https://github.com/chen08209/FlClash).
The upstream changelog up to v0.8.94 is preserved in the git history; this file
records the changes made in this fork.

## v0.1.2

### Added

- **Cross-Platform Proxy Node Sharing (macOS, Windows & Android):** Right-click any proxy node card or list row on macOS and Windows (or long-press / right-click on Android Mobile v4) to share nodes via scannable QR code, standard share URI (`vless`, `vmess`, `ss`, `ssr`, `trojan`, `hysteria2`, `hysteria`, `tuic`, `anytls`, `socks5`, `http`, `https`, and `wireguard`), or Clash YAML, copy node name/link/config, and paste-import nodes directly from the clipboard into the active profile.
- **Desktop Frosted-Glass Profile Folder:** Redesigned desktop profile management as a single frosted-glass folder with fanned cards, hover interactions, profile pop-outs, inline editing, double-click activation, and responsive folder/card geometry.
- **Unified Frosted-Glass Proxy Toolbar (Flutter Desktop & Native macOS Swift):** Integrated inline-expanding search orb, borderless glass ribbon without dividers or inner button frames, single-button region/all and card/list toggles, latency/name/purity sorting (left-click ASC/DESC, right-click dimension menu), and merged delay test and purity test controls.
- **Opt-In Batch IPPure Purity Test:** Added an explicit purity test (`providers: ["ippure"]` only, skipping Cloudflare and custom risk APIs) across testable nodes in the current group with bounded concurrency of 2, automatic skipping of fresh scored nodes, live progress counter, click-to-cancel, and risk-score ASC/DESC sorting (resolving chained proxy targets when applicable).

### Changed

- **Node Quality Freshness Window:** Added a 10-minute freshness window for node quality and risk results; expired scores are excluded from node cards, dashboard summaries, and purity sorting.
- **Unified Monochrome Vector Icons:** Aligned toolbar icons (including the refined Möbius ribbon, folder, 3×3 dot matrix, and slanted solid bolt) across Flutter desktop and native macOS Swift (`macos_swift/`).
- **Localization & CI:** Updated English, Simplified Chinese, Japanese, and Russian localization resources and pinned `riverpod_lint` for CI stability.

### Fixed

- Fixed desktop proxy node right-click context menu positioning under window chrome and nested navigators.
- Added fallback resolution for chained proxy node sharing via runtime `config.yaml` lookup and `dialer-proxy` synthesis.
- Fixed responsive desktop profile fan-card left-edge clipping and expanded profile card header overflow.
- Removed the redundant `ProxiesSettingDialog` and bottom-right floating delay test button.

### Privacy Note

IPPure checks run only when explicitly triggered by the user. Requests carry the node egress IP and standard HTTPS metadata; QuanClash never sends account credentials or proxy authentication info. Risk scores are advisory relative comparisons and do not constitute a fixed purity percentage or security guarantee.

## v0.1.1

### Added

- **Built-in WebRTC leak protection (Windows & Android):** Stop real-IP leaks from browsers without installing extensions, with three modes (`Off`, `Proxy Only`, `Strict Block`) in Network settings.
- **Redesigned Windows Settings & Customization:** Sub-menu sidebar layout aligned with macOS, visual Light / Dark / OLED theme cards, 5 preset accent spheres plus a custom color picker, 3D depth toggle, live Windows taskbar & in-app icon tinting synced to your accent color, and smooth sliding switches and segmented controls.
- **Narrow-window Floating Bottom Bar (Windows):** Adaptive bottom navigation pill when the desktop window is resized narrow.

### Changed

- **Windows Proxies Toolbar:** Unified frosted action capsule and cleaner popup menu styling.
- **macOS Interface Polish:** Removed the distracting top overline highlight on segmented controls.
- **Unified `v0.1.1` Release Pipeline:** Tagging a release now builds and publishes Windows, macOS (`arm64` & `amd64`), and Android packages together with one `SHA256SUMS`.
- **Documentation & Previews:** Rewrote `README.md` and `README_zh_CN.md` around real mocked screenshots and animated GIFs across Windows, macOS, and Android.

## v0.1.0

### Added

- **macOS Native Swift Client (`arm64` & `amd64`):** Brand-new native SwiftUI + AppKit macOS desktop client (`QuanClash.app`, bundling Mihomo `QuanClashCore` and Geo databases) featuring:
  - **Core Workflows:** Real-time Dashboard (live speed curve, traffic donut, node speed test, network & egress IP risk probes), Proxies (region grouping, floating region rail, card/list layouts, current-group delay test, locate selected), 3D Stacked Subscription Profiles Carousel (URL & local YAML import, refresh, edit, YAML preview), Dual-Hop Proxy Chains Workbench (drag-and-drop entry/exit orchestration, live validation, strict-DNS-safe YAML merge), Connections monitor, and macOS VIF (`utun`) per-app AppFlow routing.
  - **Native macOS Experience:** Compact two-line stacked menu bar speed readout with inline quick node/group switching popover, single-window lifecycle with minimize-to-menu-bar & silent launch, `⌘K` Command Palette, WebDAV two-way sync & local backup/restore (`Merge` / `Overwrite`), editable proxy port & bypass domains, and built-in Core log viewer.
  - **Adaptive Appearance & Fluid Motion:** Light / Dark / OLED spatial themes, Frosted Refractive Lens + Top Spotlight fluid segmented controls and sidebar navigation, custom HSB / Hex / Eyedropper (`NSColorSampler`) accent color picker that dynamically tints in-app icons, the live macOS Dock icon, and `/Applications/QuanClash.app`, plus low-memory footprint optimizations (`GOGC`/`GOMEMLIMIT`, bounded thumbnail caches, lazy popover teardown, and occlusion-aware telemetry).
- **Windows AppFlow (应用流):** Per-application Mihomo node/group egress routing for Windows x64 applications, supporting concurrent multi-app sessions, TCP + UDP/QUIC (`SOCKS5 UDP ASSOCIATE`) and in-process Fake-IP DNS forwarding, recursive child-process inheritance, installed app discovery with native icons, and inline latency & node-quality checks — completely independent of Windows System Proxy and TUN.

## v0.0.5

### Added

- **Proxy Chains (Desktop & Android Mobile v4):** Support multi-hop entry/exit groups (or single-node direct links) stored per profile, with static strict-DNS-safe config generation, Möbius strip branding, Dashboard/tray/mobile active-chain display, and Rule/Global mode support.
- **Mobile v4 Globe Interaction:** Added horizontal swipe rotation with inertia on the 3D dot-matrix globe.

### Fixed

- **Mobile v4 Globe Orientation:** Corrected the sphere coordinate projection so East-West and Asia/China coastlines render without mirror inversion.

## v0.0.4

### Added

- **Android Mobile v4 single-surface redesign:**
  - Interactive 3D dot-matrix globe (Natural Earth 110m land dots & country borders) with swipe-up to connect / swipe-down to disconnect and smooth 900ms animated geo tracking that rotates the active proxy city to the front.
  - Obsidian-Amethyst glass floating QuanClash hub icon with real cloud silhouette and dynamic mode-specific golden accent (crescent for Rule, 360° halo for Global, minimal spark point for Direct).
  - iOS-26-inspired **Liquid Glass L-Dock** on long press: slide horizontally across the 4-slot floating capsule (`Proxy`, `Config`, `Monitor`, `Settings`) or slide vertically across the 3-mode rail (`Global`, `Rule`, `Direct`) with live icon preview and haptic feedback.
  - Full Dark (`#000000` OLED), Light (Porcelain Glass), and Follow System theme support with dynamic Android navigation bar styling.
  - Android-wide **Liquid Glass switches** featuring an oversized transparent glass lens bloom during press and horizontal drag.
  - Desktop feature parity across modular frosted bottom sheets: Proxy search, sort (`Default / Delay / Name`), region grouping, one-tap expand/collapse all, batch delay test, inline node risk score & quality inspection, external providers; Config CRUD menu (`Update / Edit / Preview YAML / Overwrite / Delete`) & auto-update interval picker; dedicated Monitor telemetry sheet (`Connections`, `Requests`, `Logs`, `DNS Diagnostic`); Settings parity (`On-Demand / Wi-Fi Exclude`, `Advanced Config`, custom `riskApiUrl`, `Backup & Restore`, `Geo Resources`, `About & Update`).
- **Android CI & Release Pipeline:** Enabled automated Android APK builds (`arm64-v8a`, `armeabi-v7a`, `x86_64`) in GitHub Actions alongside Windows builds, with conditional signing and Firebase config handling.

### Changed

- **Windows 11 Fluent title bar:** Refined title bar height (`38px`), silky vertical gradient surface, whisper-thin bottom hairline, pixel-aligned `10×10` native geometric minimize/maximize/restore/close glyphs, and live `isMaximizedProvider` state synchronization.

### Fixed

- Android: Opening `Config > Edit Profile` no longer freezes (properly wrapped in `BaseScaffold`).
- Android: Replaced legacy upstream status-bar & Quick Settings tile notification icons (`ic_service.xml` / `ic.xml`) with the monochrome QuanClash cloud + crescent vector icon.

## v0.0.3

### Added

- A configurable risk endpoint: point the risk check at any public HTTPS JSON
  service, with `{ip}` filled in from the probed egress IP. Risk-style fields
  are used as-is; trust/reputation fields are inverted, and 0-1 ratios are
  scaled to 0-100. When a response carries both kinds of signal the worse of
  the two is reported, so a quiet abuse ratio cannot hide a mediocre
  reputation and vice versa.
- Failed checks state why they failed: HTTP status, connection or TLS failure,
  unparsable response, oversized response, timeout, or an invalid endpoint.

### Fixed

- The interface switched to English after opening Settings > About in a
  non-English language.
- The tray panel ignored the configured language.
- The About page reported a stale version and offered no way to check for
  updates.

### Changed

- The dashboard card that measures the IP API round trip is labelled "IP API
  latency" and explains how it differs from the proxy delay on the node list.

## v0.0.2

### Added

- DNS safety: derive `proxy-server-nameserver-policy` from the proxy-server
  names, pin the bootstrap resolver to an encrypted IP literal, and cover proxy
  providers when repairing the DNS configuration.
- Node speed test on the dashboard, with download and upload probes against
  `speed.cloudflare.com`.
- Core version reported over IPC and shown on the About page.
- Direct-connection fallback for subscription updates: when the proxied path
  fails at the connection layer, the request is retried once without the proxy.

### Fixed

- Crash with `Unsupported operation: Infinity or NaN toInt` in the logs and
  proxy lists when the scroll position became non-finite.
- Dashboard notification for the benign unified-delay "failed to get the second
  response" probe.

### Changed

- The bypass-domain editor is a centered dialog instead of a drawer page.
- Removed upstream brand references from packaging metadata, CI and the macOS
  test host.

## v0.0.1

- Rebrand to QuanClash: application identity, icons, bundle identifiers and
  packaging.
- Redesigned desktop interface: frosted-glass visual system, top icon
  navigation, fixed dashboard layout.
- DNS leak protection and a read-only DNS path diagnostic.
- Standalone tray panel window for starting, stopping and switching nodes.
