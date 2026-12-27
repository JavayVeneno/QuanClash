<div align="center">

# QuanClash

基于 mihomo 的 Windows、macOS（原生 Swift）与 Android 跨端代理客户端。

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/JavayVeneno/QuanClash)](https://github.com/JavayVeneno/QuanClash/releases)
[![GitHub stars](https://img.shields.io/github/stars/JavayVeneno/QuanClash?style=flat)](https://github.com/JavayVeneno/QuanClash/stargazers)

[English](README.md)

</div>

<p align="center">
  <img src="snapshots/quanclash-dashboard.png" alt="QuanClash Windows 桌面端仪表盘" width="920">
</p>

## 项目简介

QuanClash 是一个面向 **Windows**、**macOS** 与 **Android** 的代理客户端，数据面使用
[mihomo](https://github.com/MetaCubeX/mihomo)（Clash.Meta）：

- **Windows 桌面端**：围绕窗口、托盘和桌面工作流打造，提供 Windows 11 Fluent
  质感标题栏、应用内毛玻璃视觉体系、自适应顶部/侧边导航、固定仪表盘布局、无需打开主窗口即可启停与切节点的托盘面板，以及全新的 **应用流（AppFlow）**——按应用分别指定 Mihomo 出口。
- **macOS 原生桌面端（SwiftUI + AppKit）**：位于 `macos_swift/`，专为 macOS 从零打造的原生客户端，具备空间景深视觉体系、顶部菜单栏紧凑双行网速与内嵌快速切节点小面板、3D 堆叠订阅配置轮播、可视化拖拽链式代理工作台、基于 VIF（`utun`）的应用流分流，以及可同步联动界面图标、真实 Dock 与 `/Applications` 图标的自定义取色器。
- **Android 移动端（Mobile v4）**：以单画布 3D 点阵地球、黑曜暗紫琉璃主控球与
  **液态玻璃 L-Dock 正交滑动坞**为核心，在保留极简单手操控的同时提供与桌面端完整对齐的毛玻璃功能面板。

本项目是 [FlClash](https://github.com/chen08209/FlClash) 的修改版本，继续采用
GPL-3.0 许可证，上游署名与修改说明见 [NOTICE](NOTICE)。

## 应用流（AppFlow · Windows 桌面端）

<p align="center">
  <img src="snapshots/quanclash-appflow.gif" alt="QuanClash Windows 应用流（AppFlow）演示" width="920">
</p>

无需开启系统代理或 TUN，即可为不同 Windows x64 应用分别绑定现有 Mihomo 节点或代理组，并自动接管其子进程树：

- **多应用并行分流**：可同时启动多个应用（如 Edge 走日本节点、Chrome 走德国节点、Git Bash 走香港节点），互不干扰，且完全不改动 Windows 全局代理、DNS 或系统路由。
- **TCP + UDP/QUIC + 进程内 Fake-IP DNS**：复用 Mihomo 私有回环 SOCKS5（TCP + `UDP ASSOCIATE`）入站，覆盖 HTTP/3 QUIC 与普通 UDP 流量，并通过进程内共享 Fake-IP 将域名交给所选出口远程解析。
- **递归子进程继承**：浏览器多进程沙箱、命令行派生子进程均自动继承主应用出口，无需逐个配置。
- **便捷选节点**：出口列表内置一键批量测速、单节点快捷测速与节点质量/纯净度风险检测。

适用范围与边界：

- 仅限由 QuanClash 启动的 Windows x64 应用及其子进程；不支持附加已运行进程，也不支持 32 位/ARM64 与提权或受保护进程。
- UDP/QUIC 需要所选节点支持 UDP；节点不支持时，该应用的 UDP 会失败或回退 TCP，不会退回直连。
- DNS 接管覆盖 Winsock 的 `getaddrinfo` 系列路径；使用自带 DoH/DoT 或私有解析的应用可能绕过域名接管，但其连接仍走所选出口。
- 检测到同类浏览器已有实例时，会以独立配置目录启动，登录态与书签和日常浏览器分离。

## macOS 原生客户端（SwiftUI + AppKit）

专为 macOS 打造的纯原生客户端（`macos_swift/`），内置 Go `QuanClashCore`（mihomo）内核与 Geo 规则库，同时提供 Apple Silicon（`arm64`）与 Intel（`amd64`）安装包：

- **桌面端功能完整对齐**：实时仪表盘（网速曲线、流量环形图、节点测速、网络与出口 IP 风险检测）、按地区分组与浮动字母索引条的代理页（支持卡片/列表切换、当前组测速与定位已选）、带丝滑弹簧过渡的 3D 堆叠订阅配置轮播、可视化拖拽双跳链式代理工作台、实时连接监控以及 VIF（`utun`）应用级分流。
- **菜单栏优先体验**：顶部菜单栏紧凑双行上传/下载网速显示、展开即切代理组/节点的小面板、严格单窗口与关闭最小化到菜单栏、静默启动以及 `⌘K` 全局命令面板。
- **磨砂聚光动效与全图标实时调色**：浅色 / 深色 / OLED 空间主题、磨砂折射透镜 + 聚光追踪流体切换控件，内置 HSB / Hex / 屏幕吸管取色器，切换强调色时同步实时改变界面图标、系统 Dock 图标与 `/Applications/QuanClash.app` 图标。
- **低内存占用设计**：有界缩略图缓存、弹窗关闭即时释放、窗口隐藏自动暂停高频动画与轮询，并为内置 Go 内核注入 `GOGC` / `GOMEMLIMIT` 防止高负载内存飙升。

## Android 移动端（Mobile v4）

<p align="center">
  <img src="snapshots/quanclash-mobile-v4.png" alt="QuanClash Android Mobile v4 界面展示" width="920">
</p>

- **3D 点阵地球画布**：基于 Natural Earth 110m 的 3D 点阵地球，随当前活跃代理节点地理位置实时聚焦旋转，支持上滑连接、下滑断开。
- **黑曜暗紫主控球 & 液态玻璃 L-Dock**：轻按右下角 QuanClash 琉璃云球直接切换出站模式，并呈现三种专属鎏金光效（规则新月弧、全局 360° 鎏金光环、直连极简星芒）；长按后自动向左展开液态玻璃胶囊导航（代理 / 链路 / 配置 / 监控 / 设置）、向上展开三模式滑轨（全局 / 规则 / 直连），单手拇指滑动直达。
- **深色 OLED / 浅色瓷白主题 & 液态玻璃开关**：支持纯黑 `#000000` OLED、浅色瓷白与跟随系统切换；Android 全系统开关升级为液态玻璃透明透镜滑块。
- **桌面级完整功能对齐**：毛玻璃底部面板完整覆盖代理搜索/排序/按地区分组/一键收起展开/全部测速/节点风险检测、配置导入/编辑/定时更新、实时监控与流量卡片、DNS 诊断、按需连接、备份恢复与 Geo 资源管理。

## 为什么选择 QuanClash？

- **Windows 应用流（AppFlow）**：按应用独立分流，多应用并行且互不干扰。
- **Windows 桌面优先体验**：Windows 11 Fluent 标题栏、随窗口尺寸自适应的导航布局，以及开箱即用的托盘快捷工作流。
- **macOS 原生 Swift 体验**：纯 SwiftUI + AppKit 重构，低内存常驻菜单栏，支持实时变色图标与流畅的磨砂聚光交互。
- **Android Mobile v4 单手交互**：告别层层嵌套的传统 Tab，单画布 3D 地球 + 液态玻璃 L-Dock 让高频操作一滑即达。
- **DNS 安全是设计的一部分**：全端提供显式的 `compatible`、`proxyOnly`、`custom` 安全模式及只读 DNS 路径诊断。
- **真实工程实践**：Go mihomo 内核、原生 SwiftUI/AppKit macOS 客户端、Rust Windows 辅助服务、C++ Windows x64 应用流捕获插件、命名管道 / Unix Socket IPC、800+ Flutter 与 Swift 自动化测试以及 Windows + macOS + Android GitHub Actions CI。

## 平台支持

| 平台 | 状态 |
|---|---|
| Windows | 主要桌面目标平台，每次发布均由 CI 构建并测试（安装包 + 便携压缩包） |
| macOS | 原生 SwiftUI + AppKit 桌面目标平台（`macos_swift/`），由 CI 自动测试并构建 `arm64` / `amd64` DMG |
| Android | 主要移动目标平台（Mobile v4），每次发布均由 CI 构建（分架构 APK） |
| Linux | 同一套 Flutter 代码可以构建（继承自 FlClash），目前未在 CI 测试与发布 |

## 核心功能

- **应用流（AppFlow）**：Windows 与 macOS 按应用指定节点/代理组，支持子进程继承、应用自动发现与节点测速/纯净度检测（Windows 基于独立回环 SOCKS5 + Fake-IP；macOS 基于 VIF `utun` 动态进程路由）。
- **代理链（Proxy Chains）**：按配置保存多跳入口/出口组或单节点直连，桌面端与 Android 在规则/全局模式下展示当前链路。
- **Windows 桌面端**：毛玻璃界面、Windows 11 Fluent 标题栏、浅色/深色/纯黑模式、自适应导航栏、固定仪表盘与弹出式托盘面板。
- **macOS 原生桌面端**：浅色/深色/OLED 空间主题、磨砂透镜 + 聚光追踪切换控件、自定义取色器与真实 Dock/应用程序图标联动变色、顶部双行网速与内嵌切节点小面板、WebDAV 双向同步与本地备份恢复。
- **Android 移动端**：Mobile v4 3D 点阵地球、液态玻璃 L-Dock、透明透镜液态开关、原生单色 QuanClash 状态栏与快捷磁贴图标，以及全功能毛玻璃面板。
- **核心与分流**：订阅配置管理、规则/脚本覆写、WebDAV 同步、系统代理、TUN 虚拟网卡、Android 分应用代理与按需连接。
- **DNS 与节点质量**：TCP/UDP DNS 及显式 DNS 安全模式（`compatible`、`proxyOnly`、`custom`）、只读 DNS 路径诊断，以及独立于延迟排序的手动节点质量检测（Cloudflare 与可选 IPPure）。
- **监控与可观测性**：实时连接、请求记录、运行日志、会话流量统计，以及持续演进的 TrafficClass 流量分类管线。

## 下载

[![下载 Windows 版](https://img.shields.io/badge/Download-Windows-0078D6?logo=windows&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![下载 macOS 版](https://img.shields.io/badge/Download-macOS%20(Swift)-000000?logo=apple&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![下载 Android 版](https://img.shields.io/badge/Download-Android-3DDC84?logo=android&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)

构建产物发布在 [Releases](https://github.com/JavayVeneno/QuanClash/releases)
页面，提供 Windows（安装包 / 便携 zip）、macOS 原生 Swift（`arm64` Apple Silicon / `amd64` Intel DMG）与 Android（`arm64-v8a`、`armeabi-v7a`、`x86_64` APK）。

## 构建

1. 更新子模块：

   ```bash
   git submodule update --init --recursive
   ```

2. 安装 Flutter 与 Go。CI 使用 Flutter stable（3.44.4），Go 版本以 `core/go.mod` 为准。

3. 构建目标平台：

   ```bash
   dart setup.dart android
   dart setup.dart windows
   dart setup.dart linux
   dart setup.dart macos
   ```

   - **Windows**：安装 GCC、Visual Studio C++ 构建工具（MSVC + CMake）与 Inno Setup；`plugins/rust_api` 还需要 Rust 工具链。
   - **Android**：安装 JDK 17、Android SDK/NDK，并设置 `ANDROID_NDK`。
   - **Linux**：先安装 GTK 与 keybinder 依赖：
     `sudo apt-get install libayatana-appindicator3-dev libkeybinder-3.0-dev`
   - **macOS（原生 Swift）**：在 `core/` 目录编译内核（`GOOS=darwin CGO_ENABLED=0 go build -tags=with_gvisor -o ../libclash/macos/QuanClashCore .`），再执行 `macos_swift/scripts/package_app.sh release`（需 macOS 14+ 与 Swift 5.10+）。

## 目录结构

- `lib/`：Flutter 应用（Windows 桌面端、Android Mobile v4、管理器、Provider、核心通信）。
- `macos_swift/`：macOS 原生 SwiftUI + AppKit 客户端、SPM 单元测试与 `.app` 打包脚本。
- `core/`：mihomo 内核的 Go 封装，以及 QuanClash 自有动作。
- `core/Clash.Meta/`：mihomo 子模块（GPL-3.0）。
- `plugins/`：本地 Flutter 插件（Rust API、构建工具、Windows 应用流捕获插件与平台辅助）。

## 参与贡献

欢迎提交 issue 和 pull request。构建、测试与代码生成流程见
[CONTRIBUTING.md](CONTRIBUTING.md)，社区规范见
[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)，安全漏洞请按
[SECURITY.md](SECURITY.md) 私密报告。

## 许可证与署名

QuanClash 以 **GNU General Public License v3.0** 发布，详见
[LICENSE](LICENSE) 与 [NOTICE](NOTICE)。

- 上游项目：[FlClash](https://github.com/chen08209/FlClash)，
  Copyright (C) chen08209 及贡献者，GPL-3.0。
- 数据面：[mihomo / Clash.Meta](https://github.com/MetaCubeX/mihomo)，GPL-3.0。

本分支的修改包括品牌替换、Windows 桌面界面重做、Windows 应用流（AppFlow）、macOS 原生 SwiftUI + AppKit 客户端、代理链（Proxy Chains）、Android Mobile v4 单画布重构、DNS 安全配置与诊断、节点质量检测、增量连接检查以及 TrafficClass 基础工作；具体变更记录在 git 历史中。
