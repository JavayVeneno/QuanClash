<div align="center">

# QuanClash

**简单好用、颜值在线、开箱即用的跨平台代理客户端。**

支持 **Windows**、**macOS（原生 Swift）** 与 **Android**，内置 mihomo 内核。

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/JavayVeneno/QuanClash)](https://github.com/JavayVeneno/QuanClash/releases)
[![GitHub stars](https://img.shields.io/github/stars/JavayVeneno/QuanClash?style=flat)](https://github.com/JavayVeneno/QuanClash/stargazers)
[![Download](https://img.shields.io/badge/下载-最新版本-6C5CE7)](https://github.com/JavayVeneno/QuanClash/releases/latest)

[English](README.md)

</div>

<p align="center">
  <img src="snapshots/quanclash-dashboard.png" alt="QuanClash Windows 桌面端仪表盘" width="920">
</p>

## 为什么选择 QuanClash？

- **三端各自量身打造** — 不是把同一套界面硬搬到所有平台：Windows 顺手大气、macOS 原生轻快、Android 适合单手操作，但核心体验与数据同步保持一致。
- **按应用独立分流（AppFlow）** — 想让不同软件同时走不同地区节点？不用折腾全局代理或复杂规则，点开软件就能单独指定出口。
- **外观与图标随心定制** — Windows 与 macOS 均支持浅色 / 深色 / 纯黑 OLED 外观、自由选色与景深开关；切换强调色时，软件内图标与系统任务栏 / 程序坞图标同步变色。
- **隐私保护开箱即用** — 全端内置 DNS 防泄漏设置与一键诊断；Windows 与 Android 更内置 **防 WebRTC 泄露**（关闭 / 仅走代理 / 严格阻断），无需再给浏览器装一堆插件。
- **多跳链式代理** — 可按订阅配置中转入口与落地出口，兼顾速度与出口 IP 纯净度。
- **测速与纯净度分开看** — 延迟低不代表出口干净；支持单独测试下载速度、查看出口 IP 归属与风险指数。

---

## Windows 桌面端

### 应用流（AppFlow）：不同应用，各走各的节点

<p align="center">
  <img src="snapshots/quanclash-appflow.gif" alt="QuanClash Windows 应用流演示" width="920">
</p>

不用开启系统代理或虚拟网卡（TUN），也能让多个桌面应用**同时**走各自独立的节点——例如让 Edge 走日本、Chrome 走德国、终端走香港，互不影响，也不改动系统网络设置。

- **多应用并行运行**：每个应用及其打开的子进程自动使用你指定的出口，无需重复设置。
- **浏览器账号隔离**：如果同一浏览器已经在运行，应用流会用独立资料目录启动，不打扰日常浏览器的登录态与书签。
- **选节点更直观**：内置批量测速、单节点测速与出口质量检测，挑出口一步到位。

使用小贴士：
- 仅适用于由 QuanClash 启动的 Windows x64 应用，不支持接管已经打开的程序。
- 音视频通话或 QUIC 流量需要所选节点本身支持 UDP；不支持时会自动回退或失败，不会悄悄走直连。

### 个性化设置与内置防 WebRTC 泄露

<p align="center">
  <img src="snapshots/quanclash-windows-customize.gif" alt="QuanClash Windows 外观定制与防 WebRTC 泄露演示" width="920">
</p>

- **清爽分类设置页**：与 macOS 保持一致的分类菜单，查找外观、网络、内核、同步与关于更顺手。
- **主题与全图标联动变色**：浅色、深色、纯黑 OLED 一键切换；提供 5 种精选配色和自定义取色器，改色即刻同步到整套界面、应用图标和 Windows 任务栏图标。
- **内置防 WebRTC 泄露**：在「网络与虚拟网卡」中直接选择 **关闭 / 仅走代理 / 严格阻断**，配合虚拟网卡（TUN）或应用流即可避免浏览器泄露真实公网 IP，省去安装额外浏览器插件的麻烦。
- **托盘快捷操作 & 自适应窗口**：不打开主窗口也能在托盘启停和切节点；窗口拉窄时自动收起侧栏，改为底部悬浮导航栏。

---

## macOS 原生客户端

专为 macOS 重新打造的原生客户端，启动快、占用低、交互顺手，同时提供 **Apple Silicon** 与 **Intel** 版本。

<p align="center">
  <img src="snapshots/quanclash-macos.png" alt="QuanClash macOS 原生客户端仪表盘与菜单栏面板" width="920">
</p>

<p align="center">
  <img src="snapshots/quanclash-macos.gif" alt="QuanClash macOS 页面切换与主题定制演示" width="920">
</p>

- **菜单栏常驻**：顶部菜单栏以紧凑双行显示实时上传/下载速度，点开即可切换代理模式、开关系统代理/虚拟网卡并直接换节点。
- **键盘优先**：`⌘K` 快速打开命令面板，常用页面与代理控制都有原生快捷键。
- **更直观的订阅与链路管理**：订阅以堆叠卡片直观切换，支持远程订阅与本地文件导入；链式代理支持直接拖拽节点编排中转与落地。
- **按应用分流**：配合虚拟网卡为指定 macOS 应用绑定独立出口，同样支持代理组、单节点或链式代理。
- **外观与图标同步**：浅色 / 深色 / 纯黑 OLED、景深效果开关与自定义取色器，切换颜色后同步更新界面图标、程序坞图标与「应用程序」里的图标。

---

## Android 移动端

告别层层嵌套的传统菜单，围绕**单手好操作**重新设计的移动端体验，同时保留桌面端的完整功能。

<p align="center">
  <img src="snapshots/quanclash-mobile-v4.gif" alt="QuanClash Android 交互演示" width="420">
</p>

<p align="center">
  <img src="snapshots/quanclash-mobile-v4.png" alt="QuanClash Android 浅色、快捷菜单与代理列表" width="920">
</p>

- **互动 3D 地球首页**：地球会随当前选中节点的位置平滑旋转聚焦；在地球上上滑即可连接，下滑即可断开，左右滑动自由旋转浏览。
- **一指掌控的悬浮按钮**：轻点切换模式（规则 / 全局 / 直连）；长按后向左滑直达「代理 / 链路 / 配置 / 监控 / 设置」，向上滑快速切模式，单手也能轻松操作。
- **深色 OLED 与浅色主题**：支持纯黑深色、浅色与跟随系统切换，夜间使用更护眼。
- **完整功能不缩水**：节点搜索、排序、按地区分组、一键收起/展开、全部测速、出口风险检测、链式代理、订阅定时更新、防 WebRTC 泄露、DNS 诊断、Wi-Fi 按需连接、备份恢复与规则资源管理一应俱全。

---

## 平台支持

| 平台 | 当前状态 |
|---|---|
| **Windows** | 正式支持，每次发版提供安装包与便携压缩包 |
| **macOS** | 原生客户端正式支持，提供 Apple Silicon 与 Intel 安装镜像 |
| **Android** | 正式支持，每次发版提供多架构 APK |
| **Linux** | 可从同一套 Flutter 代码自行构建，暂未发布预编译包 |

## 下载

[![下载 Windows 版](https://img.shields.io/badge/Download-Windows-0078D6?logo=windows&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![下载 macOS 版](https://img.shields.io/badge/Download-macOS-000000?logo=apple&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)
[![下载 Android 版](https://img.shields.io/badge/Download-Android-3DDC84?logo=android&logoColor=white)](https://github.com/JavayVeneno/QuanClash/releases/latest)

前往 [Releases](https://github.com/JavayVeneno/QuanClash/releases) 页面获取最新版本。每次发布均附带 `SHA256SUMS` 校验文件：

- **Windows**：`setup.exe` 安装包 / `.zip` 便携版（x64）
- **macOS**：`arm64`（Apple Silicon）/ `amd64`（Intel）`.dmg` 安装镜像
- **Android**：`arm64-v8a`（主流手机推荐）、`armeabi-v7a`、`x86_64` APK

## 从源码构建

1. 拉取子模块：

   ```bash
   git submodule update --init --recursive
   ```

2. 按需选择对应平台：

   - **Windows / Android / Linux（Flutter）**：安装 Flutter（`3.44.4`）与 Go（版本见 `core/go.mod`），然后执行：

     ```bash
     dart setup.dart windows   # 需 GCC、MSVC + CMake、Inno Setup、Rust
     dart setup.dart android   # 需 JDK 17、Android SDK / NDK
     dart setup.dart linux     # 需 GTK 与 keybinder 开发包
     ```

   - **macOS（原生 Swift）**：在 macOS 14+ 上安装 Go 与 Swift 工具链，编译内核并打包：

     ```bash
     cd core && GOOS=darwin CGO_ENABLED=0 go build -tags=with_gvisor -o ../libclash/macos/QuanClashCore . && cd ..
     chmod +x macos_swift/scripts/package_app.sh
     macos_swift/scripts/package_app.sh release
     ```

## 参与贡献与开源许可

欢迎提交 issue 或 pull request。开发与提交流程见 [CONTRIBUTING.md](CONTRIBUTING.md)，社区准则见 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)，安全问题请查看 [SECURITY.md](SECURITY.md)。

QuanClash 基于 **GNU General Public License v3.0** 开源，详见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)。

- 致谢 [FlClash](https://github.com/chen08209/FlClash)（上游项目，GPL-3.0）
- 致谢 [mihomo / Clash.Meta](https://github.com/MetaCubeX/mihomo)（代理内核，GPL-3.0）
