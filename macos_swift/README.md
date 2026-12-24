# QuanClash for macOS (Native SwiftUI + AppKit)

独立于 Flutter 端的原生 macOS 客户端，共享仓库 `core/` 编译出的 `QuanClashCore`（mihomo Go 内核，Unix Domain Socket 4 字节小端长度头 + JSON 协议）。

## 视觉与交互特性
- **单侧栏统一导航**：将「设置」子项收敛为左侧主导航可折叠树形子菜单（`外观与空间 / 网络与虚拟网卡 / 内核与 DNS / 云端同步 / 关于 QuanClash`）。
- **Windows 经典质感 + macOS 原生工艺**：提供瓷白柔光 / 深色丝绒 / 纯黑 OLED 三套主题与 5 款光学折射强调色；支持仪表盘轨道雷达 Hero、交互式网速悬停游标、3D 堆叠订阅卡片（Wallet Stack）、链式代理光纤双跳工作室（`dialer-proxy`）、连接检查器与真实 macOS 应用图标驱动的 AppFlow 工作室。
- **Vision Pro 光学 3D 空间设置页**：连续倒角镜面描边、指针追踪扫光反射、3D 微缩主题窗口雕塑与 visionOS 三层物理浮起立体图标。
- **原生 AppKit 集成**：顶部菜单栏实时网速 `NSStatusItem` + 磨砂 `NSPanel` 弹出窗 + 全局 `⌘K` 命令面板与全套快捷键（`⌘1`–`⌘6`、`⌘,`、`⇧⌘P`、`⇧⌘T`）。

## 本地构建与运行（仅需 Swift 5.10+ / macOS 14+）

```bash
# 1. 编译并打包为可双击运行的 QuanClash.app
chmod +x macos_swift/scripts/package_app.sh
macos_swift/scripts/package_app.sh release

# 2. 启动原生 App
open macos_swift/build/QuanClash.app
```

> 若本地已编译 `libclash/macos/QuanClashCore`，打包脚本会自动嵌入 `QuanClash.app/Contents/MacOS/QuanClashCore` 并建立真实的 Unix Socket IPC 隧道；未检测到内核二进制时应用自动以完整可交互的本地预览模式运行，也可在「设置 → 内核与 DNS」手动指定内核路径。
