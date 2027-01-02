# QuanClash Rules Catalog (`rules/`)

此目录托管 QuanClash 官方内置的「智能路由」目录（`manifest.json`）与参考 YAML 模板（`presets/`），并作为客户端在线热更新的上游来源。

## 结构说明

- `manifest.json`：官方内置规则包与精选社区高星规则源索引：
  - **官方内置**：`quanclash-smart`（智能场景分流）、`quanclash-pure-exit`（纯净统一出口，防 IP 乱跳）
  - **社区高星精选**：
    - 默认推荐：`MetaCubeX/meta-rules-dat`（二进制 `.mrs`，Mihomo / Seraph 双内核原生支持）
    - 次高星 1：`blackmatrix7/ios_rule_script`（细粒度 Classical YAML）
    - 次高星 2：`Loyalsoldier/clash-rules`（极简经典黑白名单）
- `presets/`：人类可读、可直接复制或 Fork 编辑的 Clash/Mihomo/Seraph 规则模板。

## 离线兜底

安装包在以下路径保留与 `rules/manifest.json` 字节级一致的离线快照：
- Flutter（Windows / Android）：`assets/data/routing_manifest.json`
- macOS Swift：`macos_swift/Sources/QuanClash/Resources/routing_manifest.json`

当远程规则集尚未缓存到本机时，QuanClash 会自动使用内置 `geoFallbackRules`（`GEOSITE` / `GEOIP`）零等待启动；同步缓存后再切换为高性能 `RULE-SET`。

## 抽象出口角色占位符

自定义规则或 YAML 模板支持使用以下占位符，自动适配普通订阅与链式订阅：
- `@exit_clean`：链式订阅优先绑定落地组；普通订阅绑定主代理组
- `@entry_fast`：链式订阅优先绑定前置组；普通订阅绑定主代理组
- `@proxy`：主代理组
- `@direct`：`DIRECT`
- `@reject`：`REJECT`
