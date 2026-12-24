# QuanClash macOS (Native SwiftUI · Liquid Glass)

原生 SwiftUI 实现的 macOS 客户端，直接复用仓库根目录 `core/` 中的 Go / Mihomo 独立代理内核（通过本地 TCP Loopback + 4 字节小端长度前缀 JSON 帧协议通信）。

## 特性亮点

- **原生 macOS 26 (Tahoe) Liquid Glass**：在 Xcode 26 / macOS 26 上自动启用原生 `.glassEffect()`、`GlassEffectContainer`、`.glassEffectID()` 融合动画、`.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` 与系统原生 `NavigationSplitView` 浮动毛玻璃侧边栏；在 macOS 14/15 自动优雅降级为 `.ultraThinMaterial`。
- **完整功能覆盖**：仪表盘（含 Swift Charts 实时速率曲线）、代理节点（地区/全部、网格/列表、并发测速、Cloudflare + IPPure 节点质量检测）、链式代理编辑器、macOS 应用分流（AppFlow · utun）、配置订阅管理（URL 订阅 / 本地 YAML / 校验编辑）、连接监控与实时日志、`⌘K` 命令面板、原生 `MenuBarExtra` 托盘弹窗与偏好设置。
- **零侵入共享内核**：完全独立于 Windows / Android Flutter 前端。

## 本地开发与打包（macOS）

```bash
# 1. 使用 Xcode 26 打开工程
open macos-swiftui/Package.swift

# 2. 运行核心协议单元测试
cd macos-swiftui && swift test

# 3. 一键编译 Go 内核 + SwiftUI Release + 打包 DMG
cd macos-swiftui && bash scripts/build-dmg.sh
```

打包产物位于 `macos-swiftui/dist/QuanClash-SwiftUI-macos-<arch>.dmg`。
