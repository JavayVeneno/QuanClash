// DO NOT EDIT. This is code generated via package:intl/generate_localized.dart
// This is a library that provides messages for a zh_CN locale. All the
// messages from the main program should be duplicated here with the same
// function name.

// Ignore issues from commonly used lints in this file.
// ignore_for_file:unnecessary_brace_in_string_interps, unnecessary_new
// ignore_for_file:prefer_single_quotes,comment_references, directives_ordering
// ignore_for_file:annotate_overrides,prefer_generic_function_type_aliases
// ignore_for_file:unused_import, file_names, avoid_escaping_inner_quotes
// ignore_for_file:unnecessary_string_interpolations, unnecessary_string_escapes

import 'package:intl/intl.dart';
import 'package:intl/message_lookup_by_library.dart';

final messages = new MessageLookup();

typedef String MessageIfAbsent(String messageStr, List<dynamic> args);

class MessageLookup extends MessageLookupByLibrary {
  String get localeName => 'zh_CN';

  static String m0(count) => "全部事件 (${count})";

  static String m1(count) => "异常项 (${count})";

  static String m2(name) => "为 ${name} 选择节点或代理组";

  static String m3(arch) => "仅支持 Windows x64 可执行文件（当前为 ${arch}）。";

  static String m4(target) => "已更改为「${target}」，将在下次启动时生效。";

  static String m5(target) => "所选出口「${target}」不在当前配置中，请重新选择。";

  static String m6(pid) => "PID ${pid}";

  static String m7(count) => "受管进程 ${count}";

  static String m8(count) => "已转发 ${count}";

  static String m9(count) => "未覆盖 ${count}";

  static String m10(name, target) =>
      "${name} 及其受管子进程的新建 TCP / UDP 连接正在经「${target}」转发。";

  static String m11(code) => "捕获初始化或路由失败（${code}），已终止受管进程树且未直连放行。";

  static String m12(udp, children) =>
      "检测到覆盖异常（未覆盖 UDP/QUIC：${udp}，未纳管子进程：${children}），未覆盖部分不会显示为正常代理。";

  static String m13(name) => "请先在右侧为 ${name} 选择一个 Mihomo 出口。";

  static String m14(name) => "正在启动 ${name} 并准备本地转发，就绪前不会放行连接。";

  static String m15(target) => "下次 → ${target}";

  static String m16(count) => "${count} 个运行中";

  static String m17(count) => "全部停止将断开转发，并关闭 ${count} 个本次启动的应用及其受管子进程树。";

  static String m18(name) => "停止后将断开转发，并关闭本次启动的「${name}」及其受管子进程树。";

  static String m19(count) => "${count} 天前";

  static String m20(label) => "确定删除选中的${label}吗？";

  static String m21(label) => "确定删除当前${label}吗？";

  static String m22(label) => "${label}详情";

  static String m23(time) => "快照读取时间：${time}";

  static String m24(target) => "配置目标：${target}";

  static String m25(codes) => "DNS 安全检查未通过：${codes}";

  static String m26(label) => "${label}不能为空";

  static String m27(count) => "${count} 个条目";

  static String m28(label) => "${label}当前已存在";

  static String m29(name) => "${name} 已跳过";

  static String m30(name) => "${name} 已更新";

  static String m31(name) => "正在更新 ${name}...";

  static String m32(count) => "${count} 小时前";

  static String m33(count) => "${count} 小时";

  static String m34(target) => "${target} 是一个无效的策略";

  static String m35(proxyName) => "${proxyName} 是一个无效的代理";

  static String m36(providerName) => "${providerName} 是一个无效的代理集";

  static String m37(subRule) => "${subRule} 是一个无效的SUB_RULE";

  static String m38(appName) =>
      "1. 打开 系统设置 > 隐私与安全性\n2. 选择 定位服务\n3. 在右侧列表中找到并勾选 ${appName}\n\n完成设置后，返回应用即可正常使用。感谢您的配合。";

  static String m39(count) => "${count} 分钟前";

  static String m40(count) => "${count} 个月前";

  static String m41(seconds) => "刚刚检测过，${seconds} 秒后可再次检测。";

  static String m42(host) => "自定义 · ${host}";

  static String m43(host) =>
      "仅对本次检测生效：你配置的风险服务（${host}）会收到节点的出口 IP 和请求元数据。Cloudflare 仍会收到自己的探测请求。不会自动执行。";

  static String m44(code) => "服务返回 HTTP ${code}";

  static String m45(time) => "采样时间：${time}";

  static String m46(label) => "暂无${label}";

  static String m47(label) => "${label}必须为数字";

  static String m48(label) => "${label} 必须在 1024 到 49151 之间";

  static String m49(days) => "${days} 天";

  static String m50(days) => "剩余 ${days} 天";

  static String m51(days) => "剩 ${days} 天";

  static String m52(hours) => "每 ${hours} 小时";

  static String m53(minutes) => "每 ${minutes} 分钟";

  static String m54(count) => "${count} 个节点";

  static String m55(percent) => "已用 ${percent}%";

  static String m56(succeeded, completed) =>
      "已取消纯净测试（已评分 ${succeeded}/${completed}）";

  static String m57(succeeded, total) => "纯净测试完成：${succeeded}/${total} 个节点获得评分";

  static String m58(completed, total) => "纯净测试中 (${completed}/${total}) · 点击取消";

  static String m59(name) => "已应用「${name}」";

  static String m60(name) => "删除「${name}」？";

  static String m61(name) => "「${name}」不能同时在入口和出口";

  static String m62(name) => "「${name}」是内置策略，不能作为链成员";

  static String m63(name, dialer) =>
      "出口「${name}」已有前置代理「${dialer}」，应用后将克隆副本并覆盖为当前链入口（原节点不受影响）";

  static String m64(name) => "找不到节点「${name}」（订阅或配置更新后丢失）";

  static String m65(name) => "名称「${name}」与现有节点或策略组重名";

  static String m66(count) => "有 ${count} 条规则引用了此链，删除或关闭后这些规则将失效。";

  static String m67(name) => "「${name}」有未应用的改动";

  static String m68(exit, entry) => "出口「${exit}」使用 QUIC，但入口「${entry}」未开启 UDP";

  static String m69(count) => "${count} 秒";

  static String m70(count) => "已选择 ${count} 项";

  static String m71(label) => "${label}必须为URL";

  static String m72(count) => "${count} 年前";

  final messages = _notInlinedMessages(_notInlinedMessages);
  static Map<String, Function> _notInlinedMessages(_) => <String, Function>{
    "about": MessageLookupByLibrary.simpleMessage("关于"),
    "accessControl": MessageLookupByLibrary.simpleMessage("访问控制"),
    "accessControlAllowDesc": MessageLookupByLibrary.simpleMessage(
      "只允许选中应用进入VPN",
    ),
    "accessControlDesc": MessageLookupByLibrary.simpleMessage("配置应用访问代理"),
    "accessControlNotAllowDesc": MessageLookupByLibrary.simpleMessage(
      "选中应用将会被排除在VPN之外",
    ),
    "accessControlSettings": MessageLookupByLibrary.simpleMessage("访问控制设置"),
    "account": MessageLookupByLibrary.simpleMessage("账号"),
    "action": MessageLookupByLibrary.simpleMessage("操作"),
    "action_mode": MessageLookupByLibrary.simpleMessage("切换模式"),
    "action_proxy": MessageLookupByLibrary.simpleMessage("系统代理"),
    "action_start": MessageLookupByLibrary.simpleMessage("启动/停止"),
    "action_tun": MessageLookupByLibrary.simpleMessage("虚拟网卡"),
    "action_view": MessageLookupByLibrary.simpleMessage("显示/隐藏"),
    "add": MessageLookupByLibrary.simpleMessage("添加"),
    "addProfile": MessageLookupByLibrary.simpleMessage("添加配置"),
    "addProxies": MessageLookupByLibrary.simpleMessage("添加代理"),
    "addProxyGroup": MessageLookupByLibrary.simpleMessage("添加策略组"),
    "addProxyProviders": MessageLookupByLibrary.simpleMessage("添加代理集"),
    "addRule": MessageLookupByLibrary.simpleMessage("添加规则"),
    "addSsid": MessageLookupByLibrary.simpleMessage("添加SSID"),
    "addedRules": MessageLookupByLibrary.simpleMessage("附加规则"),
    "additionalParameters": MessageLookupByLibrary.simpleMessage("附加参数"),
    "address": MessageLookupByLibrary.simpleMessage("地址"),
    "addressHelp": MessageLookupByLibrary.simpleMessage("WebDAV服务器地址"),
    "addressTip": MessageLookupByLibrary.simpleMessage("请输入有效的WebDAV地址"),
    "advanced": MessageLookupByLibrary.simpleMessage("高级"),
    "advancedConfig": MessageLookupByLibrary.simpleMessage("进阶配置"),
    "advancedConfigDesc": MessageLookupByLibrary.simpleMessage("提供多样化配置"),
    "agree": MessageLookupByLibrary.simpleMessage("同意"),
    "allowBypass": MessageLookupByLibrary.simpleMessage("允许应用绕过VPN"),
    "allowBypassDesc": MessageLookupByLibrary.simpleMessage("开启后部分应用可绕过VPN"),
    "allowLan": MessageLookupByLibrary.simpleMessage("局域网代理"),
    "allowLanDesc": MessageLookupByLibrary.simpleMessage("允许通过局域网访问代理"),
    "app": MessageLookupByLibrary.simpleMessage("应用"),
    "appAccessControl": MessageLookupByLibrary.simpleMessage("应用访问控制"),
    "appFlow": MessageLookupByLibrary.simpleMessage("应用流"),
    "appFlowActionRetry": MessageLookupByLibrary.simpleMessage("重试"),
    "appFlowActionStart": MessageLookupByLibrary.simpleMessage("启动"),
    "appFlowActionStarting": MessageLookupByLibrary.simpleMessage("启动中…"),
    "appFlowActionStop": MessageLookupByLibrary.simpleMessage("停止"),
    "appFlowActionStopping": MessageLookupByLibrary.simpleMessage("停止中…"),
    "appFlowAddApp": MessageLookupByLibrary.simpleMessage("添加应用"),
    "appFlowAddDialogTitle": MessageLookupByLibrary.simpleMessage("添加应用"),
    "appFlowAppsSubtitle": MessageLookupByLibrary.simpleMessage(
      "选择或添加需要指定出口的 Windows x64 应用",
    ),
    "appFlowAppsTitle": MessageLookupByLibrary.simpleMessage("应用"),
    "appFlowBridgeActive": MessageLookupByLibrary.simpleMessage("TCP/UDP 转发中"),
    "appFlowBridgeFailed": MessageLookupByLibrary.simpleMessage("启动失败"),
    "appFlowBridgePartial": MessageLookupByLibrary.simpleMessage("覆盖异常"),
    "appFlowBridgeStarting": MessageLookupByLibrary.simpleMessage("启动中"),
    "appFlowBridgeStopped": MessageLookupByLibrary.simpleMessage("未启动"),
    "appFlowBridgeStopping": MessageLookupByLibrary.simpleMessage("停止中"),
    "appFlowBrowseExe": MessageLookupByLibrary.simpleMessage("浏览 .exe"),
    "appFlowCopyPath": MessageLookupByLibrary.simpleMessage("复制路径"),
    "appFlowCoreRunning": MessageLookupByLibrary.simpleMessage("Mihomo 运行中"),
    "appFlowCoreStopped": MessageLookupByLibrary.simpleMessage("Mihomo 未运行"),
    "appFlowDetailsClose": MessageLookupByLibrary.simpleMessage("关闭"),
    "appFlowDetailsCopied": MessageLookupByLibrary.simpleMessage("已复制覆盖异常详情"),
    "appFlowDetailsCopy": MessageLookupByLibrary.simpleMessage("复制详情"),
    "appFlowDetailsEmpty": MessageLookupByLibrary.simpleMessage(
      "暂未捕获到更细粒度的原生事件记录。",
    ),
    "appFlowDetailsEnrolled": MessageLookupByLibrary.simpleMessage("已纳管子进程"),
    "appFlowDetailsFailClosedBanner": MessageLookupByLibrary.simpleMessage(
      "纳管失败的子进程会在恢复运行前被直接阻断（Fail-Closed），不会绕过代理直连发包。",
    ),
    "appFlowDetailsLatestNote": MessageLookupByLibrary.simpleMessage("最近一次上报"),
    "appFlowDetailsOpenLogs": MessageLookupByLibrary.simpleMessage("查看应用日志"),
    "appFlowDetailsReasonAccessDenied": MessageLookupByLibrary.simpleMessage(
      "高权限或受保护子进程无法打开注入句柄，已在启动前阻断。",
    ),
    "appFlowDetailsReasonHookFailed": MessageLookupByLibrary.simpleMessage(
      "子进程网络捕获 Hook 初始化失败，已在启动前阻断。",
    ),
    "appFlowDetailsReasonPidMismatch": MessageLookupByLibrary.simpleMessage(
      "子进程身份校验不一致，已在启动前阻断。",
    ),
    "appFlowDetailsReasonUdpUncovered": MessageLookupByLibrary.simpleMessage(
      "UDP/QUIC 数据包未能通过当前会话的 SOCKS5 UDP 通道转发。",
    ),
    "appFlowDetailsReasonUnsupportedArch": MessageLookupByLibrary.simpleMessage(
      "32 位或非 x64 子进程暂不支持注入，已在启动前阻断（无流量泄漏）。",
    ),
    "appFlowDetailsStatManaged": MessageLookupByLibrary.simpleMessage("受管进程"),
    "appFlowDetailsStatProxied": MessageLookupByLibrary.simpleMessage("已转发连接"),
    "appFlowDetailsStatUdp": MessageLookupByLibrary.simpleMessage(
      "未覆盖 UDP/QUIC",
    ),
    "appFlowDetailsStatUnmanaged": MessageLookupByLibrary.simpleMessage(
      "未纳管 / 已阻断子进程",
    ),
    "appFlowDetailsTabAll": m0,
    "appFlowDetailsTabIssues": m1,
    "appFlowDetailsTitle": MessageLookupByLibrary.simpleMessage("覆盖异常详情"),
    "appFlowEgressSubtitleEmpty": MessageLookupByLibrary.simpleMessage(
      "请先在左侧选择一个应用",
    ),
    "appFlowEgressSubtitleFor": m2,
    "appFlowEgressTitle": MessageLookupByLibrary.simpleMessage("Mihomo 出口"),
    "appFlowErrExcludedBinary": MessageLookupByLibrary.simpleMessage(
      "不能将 QuanClash 或 Mihomo 自身添加到应用流。",
    ),
    "appFlowErrFileNotFound": MessageLookupByLibrary.simpleMessage(
      "找不到指定的可执行文件。",
    ),
    "appFlowErrUnsupportedArch": m3,
    "appFlowFilterAll": MessageLookupByLibrary.simpleMessage("全部"),
    "appFlowFilterGroups": MessageLookupByLibrary.simpleMessage("代理组"),
    "appFlowFilterNodes": MessageLookupByLibrary.simpleMessage("节点"),
    "appFlowGroupSection": MessageLookupByLibrary.simpleMessage("代理组"),
    "appFlowHintDirect": MessageLookupByLibrary.simpleMessage(
      "DIRECT：该应用及其受管子进程的新建 TCP / UDP 连接将直连，不经代理节点。",
    ),
    "appFlowHintPendingChange": m4,
    "appFlowHintReject": MessageLookupByLibrary.simpleMessage(
      "REJECT：该应用及其受管子进程的新建 TCP / UDP 连接将被 Mihomo 拒绝。",
    ),
    "appFlowHintTargetMissing": m5,
    "appFlowKindGroup": MessageLookupByLibrary.simpleMessage("代理组"),
    "appFlowKindNode": MessageLookupByLibrary.simpleMessage("节点"),
    "appFlowMetricChildrenOnly": MessageLookupByLibrary.simpleMessage("子进程运行中"),
    "appFlowMetricCleaned": MessageLookupByLibrary.simpleMessage("已清理进程树"),
    "appFlowMetricNoDirect": MessageLookupByLibrary.simpleMessage("未直连"),
    "appFlowMetricPid": m6,
    "appFlowMetricProcs": m7,
    "appFlowMetricProxied": m8,
    "appFlowMetricUncovered": m9,
    "appFlowMsgActive": m10,
    "appFlowMsgFailed": m11,
    "appFlowMsgPartial": m12,
    "appFlowMsgReady": MessageLookupByLibrary.simpleMessage(
      "准备就绪，点击「启动」开始按所选出口运行该应用。",
    ),
    "appFlowMsgSelectEgress": m13,
    "appFlowMsgStarting": m14,
    "appFlowMsgStopping": MessageLookupByLibrary.simpleMessage(
      "正在断开转发，并关闭本次启动的应用及受管子进程树。",
    ),
    "appFlowNextRunChange": m15,
    "appFlowNoAppsHint": MessageLookupByLibrary.simpleMessage(
      "点击「添加应用」从已安装应用中选择，或浏览本地 .exe",
    ),
    "appFlowNoAppsTitle": MessageLookupByLibrary.simpleMessage("还没有添加应用"),
    "appFlowNoDiscoveredApps": MessageLookupByLibrary.simpleMessage(
      "未自动发现可用 x64 应用，请使用「浏览 .exe」手动选择。",
    ),
    "appFlowNoMatchingApps": MessageLookupByLibrary.simpleMessage("没有匹配的应用"),
    "appFlowNodeSection": MessageLookupByLibrary.simpleMessage("节点"),
    "appFlowPathCopied": MessageLookupByLibrary.simpleMessage("已复制应用路径"),
    "appFlowRemoveApp": MessageLookupByLibrary.simpleMessage("移除"),
    "appFlowRunningCount": m16,
    "appFlowScanInstalled": MessageLookupByLibrary.simpleMessage(
      "已安装的 Windows x64 应用",
    ),
    "appFlowScanningApps": MessageLookupByLibrary.simpleMessage("正在扫描已安装应用…"),
    "appFlowScopeDisclaimer": MessageLookupByLibrary.simpleMessage(
      "若子进程未能纳管会实时提示状态异常；停止时仅关闭本次由应用流启动的应用及受管子进程树。",
    ),
    "appFlowScopeHint": MessageLookupByLibrary.simpleMessage(
      "为已启动应用及其子进程转发 TCP / UDP（含 QUIC）连接与域名解析，独立于系统代理和 TUN。",
    ),
    "appFlowScopeSupported1": MessageLookupByLibrary.simpleMessage(
      "由应用流启动的 Windows x64 应用及其完整子进程树",
    ),
    "appFlowScopeSupported2": MessageLookupByLibrary.simpleMessage(
      "应用与子进程的新建 TCP、UDP/QUIC 连接及 Fake-IP 域名解析共用同一 Mihomo 出口",
    ),
    "appFlowScopeSupported3": MessageLookupByLibrary.simpleMessage(
      "支持多个应用同时走各自出口，独立于系统代理与 TUN",
    ),
    "appFlowScopeSupportedTitle": MessageLookupByLibrary.simpleMessage("覆盖能力"),
    "appFlowScopeToggle": MessageLookupByLibrary.simpleMessage("使用说明"),
    "appFlowScopeUnsupported1": MessageLookupByLibrary.simpleMessage(
      "UDP / QUIC 转发需上游节点支持 UDP；ICMP / Raw Socket 不走代理",
    ),
    "appFlowScopeUnsupported2": MessageLookupByLibrary.simpleMessage(
      "仅作用于从应用流启动的进程树，不影响此前已在运行的实例",
    ),
    "appFlowScopeUnsupported3": MessageLookupByLibrary.simpleMessage(
      "高权限、受保护进程及 x86 / ARM64 进程暂不支持",
    ),
    "appFlowScopeUnsupported4": MessageLookupByLibrary.simpleMessage(
      "非 Winsock 或内核直发请求不在应用层代理范围内",
    ),
    "appFlowScopeUnsupportedTitle": MessageLookupByLibrary.simpleMessage(
      "适用边界",
    ),
    "appFlowSearchApps": MessageLookupByLibrary.simpleMessage("搜索应用或路径"),
    "appFlowSearchEgress": MessageLookupByLibrary.simpleMessage("搜索节点或代理组"),
    "appFlowSelectEgressPrompt": MessageLookupByLibrary.simpleMessage(
      "请在右侧选择 Mihomo 节点或代理组",
    ),
    "appFlowStatusActive": MessageLookupByLibrary.simpleMessage("运行中"),
    "appFlowStatusFailed": MessageLookupByLibrary.simpleMessage("失败"),
    "appFlowStatusPartial": MessageLookupByLibrary.simpleMessage("部分覆盖"),
    "appFlowStatusStarting": MessageLookupByLibrary.simpleMessage("启动中"),
    "appFlowStatusStopped": MessageLookupByLibrary.simpleMessage("已停止"),
    "appFlowStatusStopping": MessageLookupByLibrary.simpleMessage("停止中"),
    "appFlowStopAll": MessageLookupByLibrary.simpleMessage("全部停止"),
    "appFlowStopAllConfirmBody": m17,
    "appFlowStopConfirmAction": MessageLookupByLibrary.simpleMessage("确认停止"),
    "appFlowStopConfirmBody": m18,
    "appFlowStopConfirmNote": MessageLookupByLibrary.simpleMessage(
      "仅结束本次由应用流启动的进程树，不会影响其他未受管的应用实例。",
    ),
    "appFlowStopConfirmTitle": MessageLookupByLibrary.simpleMessage("停止应用流"),
    "appFlowSubtitle": MessageLookupByLibrary.simpleMessage(
      "为不同应用选择 Mihomo 出口。",
    ),
    "appFlowSysProxyOff": MessageLookupByLibrary.simpleMessage("系统代理 关"),
    "appFlowSysProxyOn": MessageLookupByLibrary.simpleMessage("系统代理 开"),
    "appFlowTunOff": MessageLookupByLibrary.simpleMessage("TUN 关"),
    "appFlowTunOn": MessageLookupByLibrary.simpleMessage("TUN 开"),
    "appFlowUnsetEgress": MessageLookupByLibrary.simpleMessage("未选出口"),
    "appFlowViewDetails": MessageLookupByLibrary.simpleMessage("查看详情"),
    "appearance": MessageLookupByLibrary.simpleMessage("外观"),
    "appendSystemDns": MessageLookupByLibrary.simpleMessage("追加系统DNS"),
    "appendSystemDnsTip": MessageLookupByLibrary.simpleMessage("强制为配置附加系统DNS"),
    "application": MessageLookupByLibrary.simpleMessage("应用程序"),
    "applicationDesc": MessageLookupByLibrary.simpleMessage("修改应用程序相关设置"),
    "authorized": MessageLookupByLibrary.simpleMessage("已授权"),
    "auto": MessageLookupByLibrary.simpleMessage("自动"),
    "autoCheckUpdate": MessageLookupByLibrary.simpleMessage("自动检查更新"),
    "autoCheckUpdateDesc": MessageLookupByLibrary.simpleMessage("应用启动时自动检查更新"),
    "autoCloseConnections": MessageLookupByLibrary.simpleMessage("自动关闭连接"),
    "autoCloseConnectionsDesc": MessageLookupByLibrary.simpleMessage(
      "切换节点后自动关闭连接",
    ),
    "autoLaunch": MessageLookupByLibrary.simpleMessage("自启动"),
    "autoLaunchDesc": MessageLookupByLibrary.simpleMessage("跟随系统自启动"),
    "autoRun": MessageLookupByLibrary.simpleMessage("自动运行"),
    "autoRunDesc": MessageLookupByLibrary.simpleMessage("应用打开时自动运行"),
    "autoScroll": MessageLookupByLibrary.simpleMessage("自动滚动"),
    "autoSetSystemDns": MessageLookupByLibrary.simpleMessage("自动设置系统DNS"),
    "autoSetSystemDnsDesc": MessageLookupByLibrary.simpleMessage(
      "自动将 DNS 查询固定到当前节点，避免泄露到本地运营商。无法静态验证节点时自动回退为兼容模式。",
    ),
    "autoSpeedTest": MessageLookupByLibrary.simpleMessage("自动测速"),
    "autoSpeedTestDesc": MessageLookupByLibrary.simpleMessage(
      "启动和切换节点后自动测速，会消耗较多流量",
    ),
    "autoUpdate": MessageLookupByLibrary.simpleMessage("自动更新"),
    "autoUpdateInterval": MessageLookupByLibrary.simpleMessage("自动更新间隔（分钟）"),
    "backup": MessageLookupByLibrary.simpleMessage("备份"),
    "backupAndRestore": MessageLookupByLibrary.simpleMessage("备份与恢复"),
    "backupAndRestoreDesc": MessageLookupByLibrary.simpleMessage(
      "通过WebDAV或者文件同步数据",
    ),
    "backupSuccess": MessageLookupByLibrary.simpleMessage("备份成功"),
    "basicConfig": MessageLookupByLibrary.simpleMessage("基本配置"),
    "basicConfigDesc": MessageLookupByLibrary.simpleMessage("全局修改基本配置"),
    "basicInfo": MessageLookupByLibrary.simpleMessage("基础信息"),
    "basicStrategy": MessageLookupByLibrary.simpleMessage("基础策略"),
    "batteryOptimizationDesc": MessageLookupByLibrary.simpleMessage(
      "为保证后台运行，请关闭本应用的电池优化。点击前往设置。",
    ),
    "batteryOptimizationStatusTip": MessageLookupByLibrary.simpleMessage(
      "受系统影响，不代表一定准确",
    ),
    "behavior": MessageLookupByLibrary.simpleMessage("行为"),
    "bind": MessageLookupByLibrary.simpleMessage("绑定"),
    "blacklistMode": MessageLookupByLibrary.simpleMessage("黑名单模式"),
    "bypassDomain": MessageLookupByLibrary.simpleMessage("排除域名"),
    "bypassDomainDesc": MessageLookupByLibrary.simpleMessage("仅在系统代理启用时生效"),
    "cacheCorrupt": MessageLookupByLibrary.simpleMessage("缓存已损坏，是否清空？"),
    "cancel": MessageLookupByLibrary.simpleMessage("取消"),
    "cancelSelectAll": MessageLookupByLibrary.simpleMessage("取消全选"),
    "checkUpdate": MessageLookupByLibrary.simpleMessage("检查更新"),
    "checkUpdateError": MessageLookupByLibrary.simpleMessage("当前应用已经是最新版了"),
    "clearData": MessageLookupByLibrary.simpleMessage("清除数据"),
    "clipboardExport": MessageLookupByLibrary.simpleMessage("导出剪贴板"),
    "clipboardImport": MessageLookupByLibrary.simpleMessage("剪贴板导入"),
    "closeAllConnections": MessageLookupByLibrary.simpleMessage("关闭全部连接"),
    "color": MessageLookupByLibrary.simpleMessage("颜色"),
    "colorSchemes": MessageLookupByLibrary.simpleMessage("配色方案"),
    "columns": MessageLookupByLibrary.simpleMessage("列数"),
    "compatible": MessageLookupByLibrary.simpleMessage("兼容模式"),
    "configDataDetected": MessageLookupByLibrary.simpleMessage("检测到配置中存在数据"),
    "confirm": MessageLookupByLibrary.simpleMessage("确定"),
    "confirmClearAllData": MessageLookupByLibrary.simpleMessage("确定要清除所有数据？"),
    "confirmDeleteProxyGroup": MessageLookupByLibrary.simpleMessage(
      "确定要删除当前策略组吗？",
    ),
    "confirmExitWindow": MessageLookupByLibrary.simpleMessage("确定要退出当前窗口吗?"),
    "confirmForceCrashCore": MessageLookupByLibrary.simpleMessage("确定要强制崩溃核心？"),
    "confirmOverwriteTip": MessageLookupByLibrary.simpleMessage("确定后将会覆盖已有数据"),
    "connected": MessageLookupByLibrary.simpleMessage("已连接"),
    "connecting": MessageLookupByLibrary.simpleMessage("连接中..."),
    "connection": MessageLookupByLibrary.simpleMessage("连接"),
    "connections": MessageLookupByLibrary.simpleMessage("连接"),
    "connectionsDesc": MessageLookupByLibrary.simpleMessage("查看当前连接数据"),
    "connectivity": MessageLookupByLibrary.simpleMessage("连通性："),
    "content": MessageLookupByLibrary.simpleMessage("内容"),
    "contentNotEmpty": MessageLookupByLibrary.simpleMessage("内容不能为空"),
    "contentScheme": MessageLookupByLibrary.simpleMessage("内容主题"),
    "controlGlobalAddedRules": MessageLookupByLibrary.simpleMessage("控制全局附加规则"),
    "copy": MessageLookupByLibrary.simpleMessage("复制"),
    "copyEnvVar": MessageLookupByLibrary.simpleMessage("复制环境变量"),
    "copyInfo": MessageLookupByLibrary.simpleMessage("复制信息"),
    "copyLink": MessageLookupByLibrary.simpleMessage("复制链接"),
    "copySuccess": MessageLookupByLibrary.simpleMessage("复制成功"),
    "core": MessageLookupByLibrary.simpleMessage("内核"),
    "coreStatus": MessageLookupByLibrary.simpleMessage("核心状态"),
    "country": MessageLookupByLibrary.simpleMessage("区域"),
    "crashTest": MessageLookupByLibrary.simpleMessage("崩溃测试"),
    "crashlytics": MessageLookupByLibrary.simpleMessage("崩溃分析"),
    "crashlyticsTip": MessageLookupByLibrary.simpleMessage(
      "开启后，应用崩溃时自动上传不包含敏感信息的崩溃日志",
    ),
    "create": MessageLookupByLibrary.simpleMessage("创建"),
    "createProfile": MessageLookupByLibrary.simpleMessage("创建配置"),
    "creationTime": MessageLookupByLibrary.simpleMessage("创建时间"),
    "custom": MessageLookupByLibrary.simpleMessage("自定义"),
    "cut": MessageLookupByLibrary.simpleMessage("剪切"),
    "dark": MessageLookupByLibrary.simpleMessage("深色"),
    "dashboard": MessageLookupByLibrary.simpleMessage("仪表盘"),
    "dashboardAvailableNodes": MessageLookupByLibrary.simpleMessage("可用节点"),
    "dashboardCoverage": MessageLookupByLibrary.simpleMessage("覆盖地区"),
    "dashboardCurrentNode": MessageLookupByLibrary.simpleMessage("当前节点"),
    "dashboardNodeSpeed": MessageLookupByLibrary.simpleMessage("节点测速"),
    "data": MessageLookupByLibrary.simpleMessage("数据"),
    "dataChangedSave": MessageLookupByLibrary.simpleMessage("检测到数据有更改，是否保存"),
    "dataCollectionContent": MessageLookupByLibrary.simpleMessage(
      "本应用使用 Firebase Crashlytics 收集崩溃信息以改进应用稳定性。\n收集的数据包括设备信息和崩溃详情，不包含个人敏感数据。\n您可以在设置中关闭此功能。",
    ),
    "dataCollectionTip": MessageLookupByLibrary.simpleMessage("数据收集说明"),
    "daysAgo": m19,
    "defaultNameserver": MessageLookupByLibrary.simpleMessage("默认域名服务器"),
    "defaultNameserverDesc": MessageLookupByLibrary.simpleMessage("用于解析DNS服务器"),
    "defaultText": MessageLookupByLibrary.simpleMessage("默认"),
    "delay": MessageLookupByLibrary.simpleMessage("延迟"),
    "delayTest": MessageLookupByLibrary.simpleMessage("延迟测试"),
    "delete": MessageLookupByLibrary.simpleMessage("删除"),
    "deleteMultipTip": m20,
    "deleteTip": m21,
    "desc": MessageLookupByLibrary.simpleMessage(
      "基于ClashMeta的多平台代理客户端，简单易用，开源无广告。",
    ),
    "destination": MessageLookupByLibrary.simpleMessage("目标地址"),
    "destinationGeoIP": MessageLookupByLibrary.simpleMessage("目标地理定位"),
    "destinationIPASN": MessageLookupByLibrary.simpleMessage("目标IP ASN"),
    "details": m22,
    "detectionTip": MessageLookupByLibrary.simpleMessage(
      "这里显示的是第三方 IP API 的往返耗时，不是节点延迟。节点速度请以代理页使用测试地址测得的延迟为准。",
    ),
    "developerMode": MessageLookupByLibrary.simpleMessage("开发者模式"),
    "developerModeEnableTip": MessageLookupByLibrary.simpleMessage("开发者模式已启用。"),
    "diagnostics": MessageLookupByLibrary.simpleMessage("诊断"),
    "direct": MessageLookupByLibrary.simpleMessage("直连"),
    "disableUDP": MessageLookupByLibrary.simpleMessage("禁用UDP"),
    "disclaimer": MessageLookupByLibrary.simpleMessage("免责声明"),
    "disclaimerDesc": MessageLookupByLibrary.simpleMessage(
      "本软件仅供学习交流、科研等非商业性质的用途，严禁将本软件用于商业目的。如有任何商业行为，均与本软件无关。",
    ),
    "disconnected": MessageLookupByLibrary.simpleMessage("已断开"),
    "discoverNewVersion": MessageLookupByLibrary.simpleMessage("发现新版本"),
    "dnsAutoLeakProtectionActive": MessageLookupByLibrary.simpleMessage(
      "已开启自动防泄露：DNS 查询会固定到当前节点。",
    ),
    "dnsDesc": MessageLookupByLibrary.simpleMessage("更新DNS相关设置"),
    "dnsDiagnosticBootstrap": MessageLookupByLibrary.simpleMessage(
      "引导解析：解析器 / 代理服务器域名",
    ),
    "dnsDiagnosticDedicated": MessageLookupByLibrary.simpleMessage("独立解析器"),
    "dnsDiagnosticDescription": MessageLookupByLibrary.simpleMessage(
      "只读查看内核当前配置，不发送 DNS 探测",
    ),
    "dnsDiagnosticDirect": MessageLookupByLibrary.simpleMessage("直连流量的查询"),
    "dnsDiagnosticDisabled": MessageLookupByLibrary.simpleMessage("内核 DNS 已禁用"),
    "dnsDiagnosticInactive": MessageLookupByLibrary.simpleMessage("内核未就绪"),
    "dnsDiagnosticInactiveHint": MessageLookupByLibrary.simpleMessage(
      "需先连接并初始化内核，才能读取其 DNS 配置。",
    ),
    "dnsDiagnosticInheritance": MessageLookupByLibrary.simpleMessage("解析器继承关系"),
    "dnsDiagnosticInheritsMain": MessageLookupByLibrary.simpleMessage(
      "继承常规解析器",
    ),
    "dnsDiagnosticLimitations": MessageLookupByLibrary.simpleMessage(
      "显示内核已应用的配置，而不是尚未生效的设置。这里是配置路径，不是抓包结果；策略组仍可能选择 DIRECT。应用自带 DoH/DoT、TUN 外流量需另行实测。DNS 隐私与 IP 纯净度是不同指标。",
    ),
    "dnsDiagnosticNoEndpoint": MessageLookupByLibrary.simpleMessage("无网络端点"),
    "dnsDiagnosticNoWarnings": MessageLookupByLibrary.simpleMessage(
      "未返回警告代码，但这不能证明不存在泄漏。",
    ),
    "dnsDiagnosticNotConfigured": MessageLookupByLibrary.simpleMessage(
      "暂无生效 DNS 配置",
    ),
    "dnsDiagnosticOrdinary": MessageLookupByLibrary.simpleMessage(
      "常规查询：主解析 / fallback / 策略",
    ),
    "dnsDiagnosticPathBlocked": MessageLookupByLibrary.simpleMessage("被配置目标阻断"),
    "dnsDiagnosticPathDhcp": MessageLookupByLibrary.simpleMessage(
      "通过 DHCP 获取的解析器",
    ),
    "dnsDiagnosticPathDirect": MessageLookupByLibrary.simpleMessage("直连路径"),
    "dnsDiagnosticPathInterface": MessageLookupByLibrary.simpleMessage(
      "绑定网卡的直连路径",
    ),
    "dnsDiagnosticPathOverlay": MessageLookupByLibrary.simpleMessage(
      "Overlay 解析器，未验证为纯代理",
    ),
    "dnsDiagnosticPathProxy": MessageLookupByLibrary.simpleMessage(
      "配置为代理路径，尚非实测验证",
    ),
    "dnsDiagnosticPathRules": MessageLookupByLibrary.simpleMessage(
      "按规则路由，可能选择 DIRECT",
    ),
    "dnsDiagnosticPathSynthetic": MessageLookupByLibrary.simpleMessage(
      "合成 DNS 响应",
    ),
    "dnsDiagnosticPathSystem": MessageLookupByLibrary.simpleMessage("操作系统解析器"),
    "dnsDiagnosticReadAt": m23,
    "dnsDiagnosticReady": MessageLookupByLibrary.simpleMessage("已读取生效配置"),
    "dnsDiagnosticRefresh": MessageLookupByLibrary.simpleMessage("刷新快照"),
    "dnsDiagnosticRetryHint": MessageLookupByLibrary.simpleMessage(
      "没有当前结果。请刷新重试；旧版内核可能不支持此接口。",
    ),
    "dnsDiagnosticScope": MessageLookupByLibrary.simpleMessage(
      "这是配置快照，不是 DNS 泄漏实测结论",
    ),
    "dnsDiagnosticTarget": m24,
    "dnsDiagnosticTitle": MessageLookupByLibrary.simpleMessage("生效 DNS 路径"),
    "dnsDiagnosticUnavailable": MessageLookupByLibrary.simpleMessage(
      "DNS 诊断暂不可用",
    ),
    "dnsDiagnosticWarningBootstrap": MessageLookupByLibrary.simpleMessage(
      "引导 DNS 可直接查询，请检查显式引导端点。",
    ),
    "dnsDiagnosticWarningDirect": MessageLookupByLibrary.simpleMessage(
      "常规或直连流量解析器可直接查询。",
    ),
    "dnsDiagnosticWarningHost": MessageLookupByLibrary.simpleMessage(
      "存在系统或 DHCP 解析路径。",
    ),
    "dnsDiagnosticWarningProxy": MessageLookupByLibrary.simpleMessage(
      "已配置代理或 overlay，但未验证实际出口路径。",
    ),
    "dnsDiagnosticWarningRules": MessageLookupByLibrary.simpleMessage(
      "DNS 规则可能选择 DIRECT；遵守规则不等于仅代理。",
    ),
    "dnsDiagnosticWarningUnknown": MessageLookupByLibrary.simpleMessage(
      "存在未知或未验证路径，需进一步检查。",
    ),
    "dnsDiagnosticWarnings": MessageLookupByLibrary.simpleMessage("路径风险及限制"),
    "dnsHijacking": MessageLookupByLibrary.simpleMessage("DNS劫持"),
    "dnsMode": MessageLookupByLibrary.simpleMessage("DNS模式"),
    "dnsProxyTarget": MessageLookupByLibrary.simpleMessage("DNS 代理目标"),
    "dnsProxyTargetDesc": MessageLookupByLibrary.simpleMessage(
      "选择已存在的静态代理或策略组，不得含 DIRECT、provider 自动纳入或筛选。常规及直连流量的 DNS 均使用此目标。",
    ),
    "dnsSafetyInvalidConfig": m25,
    "dnsSafetyMode": MessageLookupByLibrary.simpleMessage("DNS 安全模式"),
    "dnsSafetyModeCompatible": MessageLookupByLibrary.simpleMessage("兼容"),
    "dnsSafetyModeCustom": MessageLookupByLibrary.simpleMessage("自定义"),
    "dnsSafetyModeDesc": MessageLookupByLibrary.simpleMessage(
      "仅代理模式要求静态纯代理目标及显式 IP 地址引导解析器。引导解析仍直连；此功能不是 DNS 泄漏实测。",
    ),
    "dnsSafetyModeProxyOnly": MessageLookupByLibrary.simpleMessage("仅代理"),
    "doYouWantToPass": MessageLookupByLibrary.simpleMessage("是否要通过"),
    "domain": MessageLookupByLibrary.simpleMessage("域名"),
    "download": MessageLookupByLibrary.simpleMessage("下载"),
    "downloadSpeed": MessageLookupByLibrary.simpleMessage("下载速度"),
    "edit": MessageLookupByLibrary.simpleMessage("编辑"),
    "editGlobalRules": MessageLookupByLibrary.simpleMessage("编辑全局规则"),
    "editProxy": MessageLookupByLibrary.simpleMessage("编辑代理"),
    "editProxyGroup": MessageLookupByLibrary.simpleMessage("编辑策略组"),
    "editRule": MessageLookupByLibrary.simpleMessage("编辑规则"),
    "editSsid": MessageLookupByLibrary.simpleMessage("编辑SSID"),
    "emptyTip": m26,
    "en": MessageLookupByLibrary.simpleMessage("英语"),
    "entries": MessageLookupByLibrary.simpleMessage("个条目"),
    "entriesCount": m27,
    "exclude": MessageLookupByLibrary.simpleMessage("从最近任务中隐藏"),
    "excludeDesc": MessageLookupByLibrary.simpleMessage("应用在后台时,从最近任务中隐藏应用"),
    "excludeProxyFilter": MessageLookupByLibrary.simpleMessage("排除节点过滤器"),
    "excludeSsids": MessageLookupByLibrary.simpleMessage("排除SSIDs"),
    "excludeSsidsDesc": MessageLookupByLibrary.simpleMessage(
      "连接到被排除SSID的WIFI时，将会自动切换应用运行状态",
    ),
    "excludeType": MessageLookupByLibrary.simpleMessage("排除类型"),
    "existsTip": m28,
    "exit": MessageLookupByLibrary.simpleMessage("退出"),
    "expand": MessageLookupByLibrary.simpleMessage("标准"),
    "expectedStatus": MessageLookupByLibrary.simpleMessage("预期状态"),
    "exportFile": MessageLookupByLibrary.simpleMessage("导出文件"),
    "exportLogs": MessageLookupByLibrary.simpleMessage("导出日志"),
    "exportSuccess": MessageLookupByLibrary.simpleMessage("导出成功"),
    "expressiveScheme": MessageLookupByLibrary.simpleMessage("表现力"),
    "externalController": MessageLookupByLibrary.simpleMessage("外部控制器"),
    "externalControllerDesc": MessageLookupByLibrary.simpleMessage(
      "开启后将可以通过9090端口控制Clash内核",
    ),
    "externalFetch": MessageLookupByLibrary.simpleMessage("外部获取"),
    "externalLink": MessageLookupByLibrary.simpleMessage("外部链接"),
    "fakeipFilter": MessageLookupByLibrary.simpleMessage("Fakeip过滤"),
    "fakeipRange": MessageLookupByLibrary.simpleMessage("Fakeip范围"),
    "fallback": MessageLookupByLibrary.simpleMessage("Fallback"),
    "fallbackDesc": MessageLookupByLibrary.simpleMessage("一般情况下使用境外DNS"),
    "fallbackFilter": MessageLookupByLibrary.simpleMessage("Fallback过滤"),
    "feedback": MessageLookupByLibrary.simpleMessage("反馈"),
    "fidelityScheme": MessageLookupByLibrary.simpleMessage("高保真"),
    "file": MessageLookupByLibrary.simpleMessage("文件"),
    "fileDesc": MessageLookupByLibrary.simpleMessage("直接上传配置文件"),
    "fileIsUpdate": MessageLookupByLibrary.simpleMessage("文件有修改，是否保存修改"),
    "findProcessMode": MessageLookupByLibrary.simpleMessage("查找进程"),
    "findProcessModeDesc": MessageLookupByLibrary.simpleMessage("开启后会有一定性能损耗"),
    "fontFamily": MessageLookupByLibrary.simpleMessage("字体"),
    "forceRestartCoreTip": MessageLookupByLibrary.simpleMessage("您确定要强制重启核心吗？"),
    "fruitSaladScheme": MessageLookupByLibrary.simpleMessage("果缤纷"),
    "general": MessageLookupByLibrary.simpleMessage("常规"),
    "geoAutoUpdate": MessageLookupByLibrary.simpleMessage("自动更新"),
    "geoAutoUpdateInterval": MessageLookupByLibrary.simpleMessage("自动更新间隔"),
    "geoAutoUpdateIntervalTip": MessageLookupByLibrary.simpleMessage(
      "自动更新间隔必须大于0",
    ),
    "geoOptions": MessageLookupByLibrary.simpleMessage("Geo 选项"),
    "geoResources": MessageLookupByLibrary.simpleMessage("Geo 资源"),
    "geoSkipped": m29,
    "geoUpdated": m30,
    "geoUpdating": m31,
    "geodataLoader": MessageLookupByLibrary.simpleMessage("Geo低内存模式"),
    "geodataLoaderDesc": MessageLookupByLibrary.simpleMessage("开启将使用Geo低内存加载器"),
    "geoipCode": MessageLookupByLibrary.simpleMessage("Geoip代码"),
    "global": MessageLookupByLibrary.simpleMessage("全局"),
    "go": MessageLookupByLibrary.simpleMessage("前往"),
    "goDownload": MessageLookupByLibrary.simpleMessage("前往下载"),
    "goToConfigureScript": MessageLookupByLibrary.simpleMessage("前往配置脚本"),
    "hasCacheChange": MessageLookupByLibrary.simpleMessage("是否缓存修改"),
    "hideFromList": MessageLookupByLibrary.simpleMessage("从列表中隐藏"),
    "host": MessageLookupByLibrary.simpleMessage("主机"),
    "hostsDesc": MessageLookupByLibrary.simpleMessage("追加Hosts"),
    "hotkeyConflict": MessageLookupByLibrary.simpleMessage("快捷键冲突"),
    "hotkeyManagement": MessageLookupByLibrary.simpleMessage("快捷键管理"),
    "hotkeyManagementDesc": MessageLookupByLibrary.simpleMessage("使用键盘控制应用程序"),
    "hours": MessageLookupByLibrary.simpleMessage("小时"),
    "hoursAgo": m32,
    "hoursCount": m33,
    "icon": MessageLookupByLibrary.simpleMessage("图片"),
    "iconRecords": MessageLookupByLibrary.simpleMessage("图标记录"),
    "iconStyle": MessageLookupByLibrary.simpleMessage("图标样式"),
    "iconUrl": MessageLookupByLibrary.simpleMessage("图标链接"),
    "ignoreBatteryOptimization": MessageLookupByLibrary.simpleMessage("忽略电池优化"),
    "import": MessageLookupByLibrary.simpleMessage("导入"),
    "importFile": MessageLookupByLibrary.simpleMessage("通过文件导入"),
    "importFromURL": MessageLookupByLibrary.simpleMessage("从URL导入"),
    "importUrl": MessageLookupByLibrary.simpleMessage("通过URL导入"),
    "includeAllProxies": MessageLookupByLibrary.simpleMessage("包含所有代理"),
    "includeAllProxiesTip": MessageLookupByLibrary.simpleMessage(
      "引入不包含策略组的所有代理，可在下方额外添加策略组",
    ),
    "includeAllProxyProviders": MessageLookupByLibrary.simpleMessage("包含所有代理集"),
    "includeAllProxyProvidersTip": MessageLookupByLibrary.simpleMessage(
      "开启后将覆盖引入的代理集",
    ),
    "infiniteTime": MessageLookupByLibrary.simpleMessage("长期有效"),
    "init": MessageLookupByLibrary.simpleMessage("初始化"),
    "inputCorrectHotkey": MessageLookupByLibrary.simpleMessage("请输入正确的快捷键"),
    "inputProxyGroupName": MessageLookupByLibrary.simpleMessage("输入策略组名称"),
    "inputRuleContent": MessageLookupByLibrary.simpleMessage("输入规则内容"),
    "intelligentSelected": MessageLookupByLibrary.simpleMessage("智能选择"),
    "internet": MessageLookupByLibrary.simpleMessage("互联网"),
    "interval": MessageLookupByLibrary.simpleMessage("间隔"),
    "intranetIP": MessageLookupByLibrary.simpleMessage("内网 IP"),
    "invalidBackupFile": MessageLookupByLibrary.simpleMessage("无效备份文件"),
    "invalidPolicy": m34,
    "invalidProxy": m35,
    "invalidProxyProvider": m36,
    "invalidSubRule": m37,
    "ipApiLatency": MessageLookupByLibrary.simpleMessage("IP API 延迟"),
    "ipcidr": MessageLookupByLibrary.simpleMessage("IP/掩码"),
    "ipv6Desc": MessageLookupByLibrary.simpleMessage("开启后将可以接收IPv6流量"),
    "ipv6InboundDesc": MessageLookupByLibrary.simpleMessage("允许IPv6入站"),
    "ja": MessageLookupByLibrary.simpleMessage("日语"),
    "justNow": MessageLookupByLibrary.simpleMessage("刚刚"),
    "keepAliveIntervalDesc": MessageLookupByLibrary.simpleMessage("TCP保持活动间隔"),
    "key": MessageLookupByLibrary.simpleMessage("键"),
    "language": MessageLookupByLibrary.simpleMessage("语言"),
    "layout": MessageLookupByLibrary.simpleMessage("布局"),
    "licenses": MessageLookupByLibrary.simpleMessage("开源许可"),
    "light": MessageLookupByLibrary.simpleMessage("浅色"),
    "links": MessageLookupByLibrary.simpleMessage("链接"),
    "list": MessageLookupByLibrary.simpleMessage("列表"),
    "listen": MessageLookupByLibrary.simpleMessage("监听"),
    "loadTest": MessageLookupByLibrary.simpleMessage("加载测试"),
    "loading": MessageLookupByLibrary.simpleMessage("加载中..."),
    "local": MessageLookupByLibrary.simpleMessage("本地"),
    "localBackupDesc": MessageLookupByLibrary.simpleMessage("备份数据到本地"),
    "locationPermission": MessageLookupByLibrary.simpleMessage("位置权限"),
    "locationPermissionDeniedMessage": MessageLookupByLibrary.simpleMessage(
      "位置权限已被拒绝，无法获取当前 Wi-Fi 名称。请前往系统设置手动开启位置权限。",
    ),
    "locationPermissionDesc": MessageLookupByLibrary.simpleMessage(
      "根据系统要求，获取Wi-Fi名称需要您授予位置权限。",
    ),
    "locationPermissionGuide": m38,
    "locationPermissionRequired": MessageLookupByLibrary.simpleMessage(
      "需要位置权限",
    ),
    "log": MessageLookupByLibrary.simpleMessage("日志"),
    "logFilterAllApps": MessageLookupByLibrary.simpleMessage("全部应用"),
    "logFilterAllLevels": MessageLookupByLibrary.simpleMessage("全部级别"),
    "logLevel": MessageLookupByLibrary.simpleMessage("日志等级"),
    "logTagAll": MessageLookupByLibrary.simpleMessage("全部"),
    "logTagApp": MessageLookupByLibrary.simpleMessage("应用"),
    "logTagAppFlow": MessageLookupByLibrary.simpleMessage("应用流"),
    "logTagCore": MessageLookupByLibrary.simpleMessage("内核"),
    "logcat": MessageLookupByLibrary.simpleMessage("日志捕获"),
    "logcatDesc": MessageLookupByLibrary.simpleMessage("禁用将会隐藏日志入口"),
    "logs": MessageLookupByLibrary.simpleMessage("日志"),
    "logsDesc": MessageLookupByLibrary.simpleMessage("日志捕获记录"),
    "logsTest": MessageLookupByLibrary.simpleMessage("日志测试"),
    "loopback": MessageLookupByLibrary.simpleMessage("回环解锁工具"),
    "loopbackDesc": MessageLookupByLibrary.simpleMessage("用于UWP回环解锁"),
    "loose": MessageLookupByLibrary.simpleMessage("宽松"),
    "matchSourceIp": MessageLookupByLibrary.simpleMessage("匹配来源IP"),
    "maxFailedTimes": MessageLookupByLibrary.simpleMessage("最大失败次数"),
    "memoryInfo": MessageLookupByLibrary.simpleMessage("内存信息"),
    "messageTest": MessageLookupByLibrary.simpleMessage("消息测试"),
    "messageTestTip": MessageLookupByLibrary.simpleMessage("这是一条消息。"),
    "min": MessageLookupByLibrary.simpleMessage("最小"),
    "minimizeOnExit": MessageLookupByLibrary.simpleMessage("退出时最小化"),
    "minimizeOnExitDesc": MessageLookupByLibrary.simpleMessage("修改系统默认退出事件"),
    "minutesAgo": m39,
    "mixedPort": MessageLookupByLibrary.simpleMessage("混合端口"),
    "mode": MessageLookupByLibrary.simpleMessage("模式"),
    "monochromeScheme": MessageLookupByLibrary.simpleMessage("单色"),
    "monthsAgo": m40,
    "more": MessageLookupByLibrary.simpleMessage("更多"),
    "name": MessageLookupByLibrary.simpleMessage("名称"),
    "nameserver": MessageLookupByLibrary.simpleMessage("域名服务器"),
    "nameserverDesc": MessageLookupByLibrary.simpleMessage("用于解析域名"),
    "nameserverPolicy": MessageLookupByLibrary.simpleMessage("域名服务器策略"),
    "nameserverPolicyDesc": MessageLookupByLibrary.simpleMessage("指定对应域名服务器策略"),
    "network": MessageLookupByLibrary.simpleMessage("网络"),
    "networkDesc": MessageLookupByLibrary.simpleMessage("修改网络相关设置"),
    "networkDetection": MessageLookupByLibrary.simpleMessage("网络检测"),
    "networkException": MessageLookupByLibrary.simpleMessage("网络异常，请检查连接后重试"),
    "networkSpeed": MessageLookupByLibrary.simpleMessage("网络速度"),
    "networkType": MessageLookupByLibrary.simpleMessage("网络类型"),
    "neutralScheme": MessageLookupByLibrary.simpleMessage("中性"),
    "noData": MessageLookupByLibrary.simpleMessage("暂无数据"),
    "noHotKey": MessageLookupByLibrary.simpleMessage("暂无快捷键"),
    "noInfo": MessageLookupByLibrary.simpleMessage("暂无信息"),
    "noLongerRemind": MessageLookupByLibrary.simpleMessage("不再提示"),
    "noNetwork": MessageLookupByLibrary.simpleMessage("无网络"),
    "noNetworkApp": MessageLookupByLibrary.simpleMessage("无网络应用"),
    "noRecords": MessageLookupByLibrary.simpleMessage("暂无记录"),
    "noResolve": MessageLookupByLibrary.simpleMessage("不解析IP"),
    "noResolveHostname": MessageLookupByLibrary.simpleMessage("不解析主机名"),
    "nodeCopyLink": MessageLookupByLibrary.simpleMessage("复制分享链接"),
    "nodeCopyName": MessageLookupByLibrary.simpleMessage("复制节点名称"),
    "nodeCopyYaml": MessageLookupByLibrary.simpleMessage("复制节点配置 (YAML)"),
    "nodeLinkCopied": MessageLookupByLibrary.simpleMessage("已复制节点分享链接"),
    "nodeNameCopied": MessageLookupByLibrary.simpleMessage("已复制节点名称"),
    "nodePasteEmpty": MessageLookupByLibrary.simpleMessage("剪贴板为空"),
    "nodePasteImport": MessageLookupByLibrary.simpleMessage("粘贴导入节点"),
    "nodePasteInvalid": MessageLookupByLibrary.simpleMessage(
      "剪贴板未识别到有效的节点链接或 Clash YAML 配置",
    ),
    "nodePasteNoProfile": MessageLookupByLibrary.simpleMessage(
      "当前没有已启用的配置文件，请先添加配置",
    ),
    "nodePasteSuccess": MessageLookupByLibrary.simpleMessage("已导入节点"),
    "nodeQualityBusy": MessageLookupByLibrary.simpleMessage("其他检测正在进行，请稍后重试。"),
    "nodeQualityCloudflareScore": MessageLookupByLibrary.simpleMessage(
      "Cloudflare 请求评分",
    ),
    "nodeQualityCloudflareScoreUnavailable":
        MessageLookupByLibrary.simpleMessage(
          "不可用：/cdn-cgi/trace 不返回 Bot Score；本应用不会推测或伪造评分。",
        ),
    "nodeQualityConcreteOnly": MessageLookupByLibrary.simpleMessage(
      "请选择具体节点；暂不支持动态切换或负载均衡组。",
    ),
    "nodeQualityCooldown": m41,
    "nodeQualityCustom": MessageLookupByLibrary.simpleMessage("自定义 API"),
    "nodeQualityCustomProvider": m42,
    "nodeQualityEdge": MessageLookupByLibrary.simpleMessage("边缘机房／国家或地区"),
    "nodeQualityEgressIp": MessageLookupByLibrary.simpleMessage("出口 IP"),
    "nodeQualityFailed": MessageLookupByLibrary.simpleMessage(
      "未知：检测不可用或失败。请手动重试；旧内核可能不支持此功能。",
    ),
    "nodeQualityInactive": MessageLookupByLibrary.simpleMessage("请先启动并初始化内核。"),
    "nodeQualityIpType": MessageLookupByLibrary.simpleMessage("IP 类型"),
    "nodeQualityMismatch": MessageLookupByLibrary.simpleMessage(
      "两家服务商看到的出口 IP 不同，不能把风险分归于 Cloudflare 检测到的 IP。",
    ),
    "nodeQualityNonResidential": MessageLookupByLibrary.simpleMessage(
      "非住宅 IP（不等于数据中心）",
    ),
    "nodeQualityNotRequested": MessageLookupByLibrary.simpleMessage("未请求"),
    "nodeQualityOk": MessageLookupByLibrary.simpleMessage("探测成功"),
    "nodeQualityOptIn": MessageLookupByLibrary.simpleMessage(
      "同时查询 IPPure 风险信息",
    ),
    "nodeQualityOptInCustom": MessageLookupByLibrary.simpleMessage("包含自定义风险检测"),
    "nodeQualityPickNode": MessageLookupByLibrary.simpleMessage(
      "请先在代理页选择一个具体节点。",
    ),
    "nodeQualityPrivacy": MessageLookupByLibrary.simpleMessage(
      "仅在本次窗口内主动开启：IPPure 会收到节点出口 IP 和请求元数据，QuanClash 不发送账户或代理凭据。Cloudflare 会收到其自身探测请求。不会自动检测。",
    ),
    "nodeQualityPrivacyCustom": m43,
    "nodeQualityProbeFootprint": MessageLookupByLibrary.simpleMessage(
      "每次手动检测按所选服务商各发送一次 HTTPS 请求：不自动重试、不复用 Cookie、不伪造浏览器指纹。第三方仍可能记录请求，无法承诺零影响。",
    ),
    "nodeQualityReasonBusy": MessageLookupByLibrary.simpleMessage(
      "同时进行的检测过多，请稍后重试",
    ),
    "nodeQualityReasonHttpStatus": m44,
    "nodeQualityReasonInactive": MessageLookupByLibrary.simpleMessage("核心未运行"),
    "nodeQualityReasonInvalidEndpoint": MessageLookupByLibrary.simpleMessage(
      "风险接口地址无效，或缺少出口 IP",
    ),
    "nodeQualityReasonInvalidResponse": MessageLookupByLibrary.simpleMessage(
      "返回内容无法解析为预期的 JSON 字段",
    ),
    "nodeQualityReasonRequestFailed": MessageLookupByLibrary.simpleMessage(
      "网络请求失败：无法建立连接或完成 TLS 握手",
    ),
    "nodeQualityReasonTimeout": MessageLookupByLibrary.simpleMessage("请求超时"),
    "nodeQualityReasonTooLarge": MessageLookupByLibrary.simpleMessage(
      "返回内容超过 256 KB 上限",
    ),
    "nodeQualityReasonUnavailable": MessageLookupByLibrary.simpleMessage(
      "当前节点无法进行此类检测",
    ),
    "nodeQualityResidential": MessageLookupByLibrary.simpleMessage("住宅 IP"),
    "nodeQualityRiskScore": MessageLookupByLibrary.simpleMessage(
      "IP 风险分（IPPure）",
    ),
    "nodeQualityRiskScoreCustom": MessageLookupByLibrary.simpleMessage(
      "IP 风险分（自定义 API）",
    ),
    "nodeQualityRun": MessageLookupByLibrary.simpleMessage("开始检测"),
    "nodeQualitySampledAt": m45,
    "nodeQualityScope": MessageLookupByLibrary.simpleMessage(
      "手动通过此节点进行 HTTPS 检测。Cloudflare 提供连通性、出口 IP 和边缘首字节时间，不代表 IP 纯净度。节点 DNS／引导解析仍可能直连；DIRECT 检测的是直连出口。",
    ),
    "nodeQualityScoreScope": MessageLookupByLibrary.simpleMessage(
      "IPPure Beta 风险信息仅供参考，不是纯净百分比、Cloudflare 评分或安全保证。缺失的分数和未验证的 IPv6 分数均显示未知。",
    ),
    "nodeQualityScoreScopeCustom": MessageLookupByLibrary.simpleMessage(
      "分数来自你配置的接口。QuanClash 会把信任/信誉分换算为风险分，但无法验证该服务的准确性。缺失的分数仍显示为未知。",
    ),
    "nodeQualityStatusFailed": MessageLookupByLibrary.simpleMessage("失败"),
    "nodeQualityStatusOk": MessageLookupByLibrary.simpleMessage("成功"),
    "nodeQualityStatusTimeout": MessageLookupByLibrary.simpleMessage("超时"),
    "nodeQualityStatusUnavailable": MessageLookupByLibrary.simpleMessage("不可用"),
    "nodeQualityTimeout": MessageLookupByLibrary.simpleMessage("未知：检测超时"),
    "nodeQualityTitle": MessageLookupByLibrary.simpleMessage("节点质量检测"),
    "nodeShare": MessageLookupByLibrary.simpleMessage("分享节点"),
    "nodeShareLink": MessageLookupByLibrary.simpleMessage("分享链接"),
    "nodeShareNotAvailable": MessageLookupByLibrary.simpleMessage(
      "无法获取该节点的详细配置",
    ),
    "nodeShareQrTooLong": MessageLookupByLibrary.simpleMessage(
      "节点配置内容过长，无法生成二维码，请直接复制文本",
    ),
    "nodeShareUnsupportedUri": MessageLookupByLibrary.simpleMessage(
      "该协议暂不支持标准分享链接，已切换为 YAML 配置",
    ),
    "nodeShareYaml": MessageLookupByLibrary.simpleMessage("Clash YAML"),
    "nodeTestDelay": MessageLookupByLibrary.simpleMessage("测试延迟"),
    "nodeYamlCopied": MessageLookupByLibrary.simpleMessage("已复制节点 YAML 配置"),
    "none": MessageLookupByLibrary.simpleMessage("无"),
    "notSelectedTip": MessageLookupByLibrary.simpleMessage("当前代理组无法选中"),
    "nullProfileDesc": MessageLookupByLibrary.simpleMessage("没有配置文件,请先添加配置文件"),
    "nullTip": m46,
    "numberTip": m47,
    "onDemand": MessageLookupByLibrary.simpleMessage("按需运行"),
    "onDemandDesc": MessageLookupByLibrary.simpleMessage("配置程序特定场景运行状态"),
    "onlyIcon": MessageLookupByLibrary.simpleMessage("仅图标"),
    "onlyStatisticsProxy": MessageLookupByLibrary.simpleMessage("仅统计代理"),
    "onlyStatisticsProxyDesc": MessageLookupByLibrary.simpleMessage(
      "开启后，将只统计代理流量",
    ),
    "openReleases": MessageLookupByLibrary.simpleMessage("打开发布页"),
    "optional": MessageLookupByLibrary.simpleMessage("可选"),
    "options": MessageLookupByLibrary.simpleMessage("选项"),
    "other": MessageLookupByLibrary.simpleMessage("其他"),
    "otherContributors": MessageLookupByLibrary.simpleMessage("其他贡献者"),
    "outboundMode": MessageLookupByLibrary.simpleMessage("出站模式"),
    "override": MessageLookupByLibrary.simpleMessage("覆写"),
    "overrideDns": MessageLookupByLibrary.simpleMessage("覆写DNS"),
    "overrideDnsDesc": MessageLookupByLibrary.simpleMessage("开启后将覆盖配置中的DNS选项"),
    "overrideMode": MessageLookupByLibrary.simpleMessage("覆写模式"),
    "overrideScript": MessageLookupByLibrary.simpleMessage("覆写脚本"),
    "overviewPhraseAfternoon": MessageLookupByLibrary.simpleMessage(
      "状态优秀，连接持续在线。",
    ),
    "overviewPhraseEvening": MessageLookupByLibrary.simpleMessage(
      "干劲十足，陪你度过夜晚。",
    ),
    "overviewPhraseMorning": MessageLookupByLibrary.simpleMessage(
      "元气满满，稳定护航新的一天。",
    ),
    "overviewPhraseNight": MessageLookupByLibrary.simpleMessage("夜深了，稳如磐石地守护。"),
    "overviewTitle": MessageLookupByLibrary.simpleMessage("运行概览"),
    "overwriteTypeCustom": MessageLookupByLibrary.simpleMessage("自定义"),
    "overwriteTypeCustomDesc": MessageLookupByLibrary.simpleMessage(
      "自定义模式，支持完全自定义修改代理组以及规则",
    ),
    "palette": MessageLookupByLibrary.simpleMessage("调色板"),
    "password": MessageLookupByLibrary.simpleMessage("密码"),
    "paste": MessageLookupByLibrary.simpleMessage("粘贴"),
    "pleaseBindWebDAV": MessageLookupByLibrary.simpleMessage("请绑定WebDAV"),
    "pleaseEnterScriptName": MessageLookupByLibrary.simpleMessage("请输入脚本名称"),
    "pleaseInputAdminPassword": MessageLookupByLibrary.simpleMessage(
      "请输入管理员密码",
    ),
    "pleaseUploadValidQrcode": MessageLookupByLibrary.simpleMessage(
      "请上传有效的二维码",
    ),
    "port": MessageLookupByLibrary.simpleMessage("端口"),
    "portConflictTip": MessageLookupByLibrary.simpleMessage("请输入不同的端口"),
    "portTip": m48,
    "preferH3Desc": MessageLookupByLibrary.simpleMessage("优先使用DOH的http/3"),
    "prerequisites": MessageLookupByLibrary.simpleMessage("前置条件"),
    "pressKeyboard": MessageLookupByLibrary.simpleMessage("请按下按键"),
    "preview": MessageLookupByLibrary.simpleMessage("预览"),
    "process": MessageLookupByLibrary.simpleMessage("进程"),
    "profile": MessageLookupByLibrary.simpleMessage("配置"),
    "profileActive": MessageLookupByLibrary.simpleMessage("使用中"),
    "profileAutoUpdate": MessageLookupByLibrary.simpleMessage("自动更新"),
    "profileAutoUpdateIntervalInvalidValidationDesc":
        MessageLookupByLibrary.simpleMessage("请输入有效间隔时间格式"),
    "profileAutoUpdateIntervalNullValidationDesc":
        MessageLookupByLibrary.simpleMessage("请输入自动更新间隔时间"),
    "profileCarouselHint": MessageLookupByLibrary.simpleMessage(
      "点击卡片展开详情，拖动或使用方向键切换",
    ),
    "profileCollapse": MessageLookupByLibrary.simpleMessage("收起详情"),
    "profileCurrentConfig": MessageLookupByLibrary.simpleMessage("当前配置"),
    "profileCurrentNode": MessageLookupByLibrary.simpleMessage("当前节点"),
    "profileDaysCount": m49,
    "profileDaysLeft": m50,
    "profileDaysLeftShort": m51,
    "profileDraftHint": MessageLookupByLibrary.simpleMessage(
      "填写名称和订阅地址，保存后自动拉取配置",
    ),
    "profileEditTitle": MessageLookupByLibrary.simpleMessage("编辑配置"),
    "profileEveryHours": m52,
    "profileEveryMinutes": m53,
    "profileExpire": MessageLookupByLibrary.simpleMessage("到期"),
    "profileHasUpdate": MessageLookupByLibrary.simpleMessage(
      "配置文件已经修改,是否关闭自动更新 ",
    ),
    "profileHideLink": MessageLookupByLibrary.simpleMessage("隐藏链接"),
    "profileImportFile": MessageLookupByLibrary.simpleMessage("从文件导入"),
    "profileInactive": MessageLookupByLibrary.simpleMessage("未使用"),
    "profileLastUpdate": MessageLookupByLibrary.simpleMessage("最后更新"),
    "profileLocalFile": MessageLookupByLibrary.simpleMessage("本地文件"),
    "profileLocalYaml": MessageLookupByLibrary.simpleMessage("本地 YAML 配置"),
    "profileManualUpdate": MessageLookupByLibrary.simpleMessage("手动更新"),
    "profileNameNullValidationDesc": MessageLookupByLibrary.simpleMessage(
      "请输入配置名称",
    ),
    "profileNew": MessageLookupByLibrary.simpleMessage("新配置"),
    "profileNoTrafficInfo": MessageLookupByLibrary.simpleMessage("未提供流量信息"),
    "profileNodeCount": MessageLookupByLibrary.simpleMessage("节点数量"),
    "profileNodeCountValue": m54,
    "profileNotLoaded": MessageLookupByLibrary.simpleMessage("切换后显示"),
    "profileOff": MessageLookupByLibrary.simpleMessage("关闭"),
    "profileOpenEditor": MessageLookupByLibrary.simpleMessage("打开完整编辑"),
    "profileRemainingDays": MessageLookupByLibrary.simpleMessage("剩余天数"),
    "profileRemainingTraffic": MessageLookupByLibrary.simpleMessage("剩余流量"),
    "profileRemote": MessageLookupByLibrary.simpleMessage("远程订阅"),
    "profileReplaceFile": MessageLookupByLibrary.simpleMessage("替换文件"),
    "profileSaveChanges": MessageLookupByLibrary.simpleMessage("保存修改"),
    "profileSetCurrent": MessageLookupByLibrary.simpleMessage("设为当前"),
    "profileShowLink": MessageLookupByLibrary.simpleMessage("显示链接"),
    "profileStrategyGroup": MessageLookupByLibrary.simpleMessage("策略组"),
    "profileSubscription": MessageLookupByLibrary.simpleMessage("订阅"),
    "profileSubscriptionUrl": MessageLookupByLibrary.simpleMessage("订阅地址"),
    "profileTapToExpand": MessageLookupByLibrary.simpleMessage("点击展开详情"),
    "profileUpdateInterval": MessageLookupByLibrary.simpleMessage("更新间隔"),
    "profileUpdateNow": MessageLookupByLibrary.simpleMessage("立即更新"),
    "profileUrlInvalidValidationDesc": MessageLookupByLibrary.simpleMessage(
      "请输入有效配置URL",
    ),
    "profileUrlNullValidationDesc": MessageLookupByLibrary.simpleMessage(
      "请输入配置URL",
    ),
    "profileUrlRequired": MessageLookupByLibrary.simpleMessage("请输入订阅地址"),
    "profileUsed": MessageLookupByLibrary.simpleMessage("已用"),
    "profileUsedPercent": m55,
    "profiles": MessageLookupByLibrary.simpleMessage("配置"),
    "profilesSort": MessageLookupByLibrary.simpleMessage("配置排序"),
    "project": MessageLookupByLibrary.simpleMessage("项目"),
    "providers": MessageLookupByLibrary.simpleMessage("提供者"),
    "proxies": MessageLookupByLibrary.simpleMessage("代理"),
    "proxiesBatchPurityCancelled": m56,
    "proxiesBatchPurityDone": m57,
    "proxiesBatchPurityEmpty": MessageLookupByLibrary.simpleMessage(
      "当前分组没有可检测的节点",
    ),
    "proxiesBatchPurityProgress": m58,
    "proxiesBatchPurityTest": MessageLookupByLibrary.simpleMessage("纯净测试"),
    "proxiesDelayTesting": MessageLookupByLibrary.simpleMessage("正在测试延迟…"),
    "proxiesEmpty": MessageLookupByLibrary.simpleMessage("代理为空"),
    "proxiesFrequent": MessageLookupByLibrary.simpleMessage("常用节点"),
    "proxiesLayoutCard": MessageLookupByLibrary.simpleMessage("按块显示"),
    "proxiesLayoutList": MessageLookupByLibrary.simpleMessage("列表显示"),
    "proxiesLocateSelected": MessageLookupByLibrary.simpleMessage("定位当前节点"),
    "proxiesOtherRegion": MessageLookupByLibrary.simpleMessage("其他地区"),
    "proxiesProviderInfo": MessageLookupByLibrary.simpleMessage("供应商信息"),
    "proxiesRecent": MessageLookupByLibrary.simpleMessage("最近使用"),
    "proxiesSortAsc": MessageLookupByLibrary.simpleMessage("升序 (ASC)"),
    "proxiesSortByDelay": MessageLookupByLibrary.simpleMessage("按延迟排序"),
    "proxiesSortByName": MessageLookupByLibrary.simpleMessage("按名称排序"),
    "proxiesSortByPurity": MessageLookupByLibrary.simpleMessage("按纯净度排序"),
    "proxiesSortDefault": MessageLookupByLibrary.simpleMessage("默认顺序"),
    "proxiesSortDesc": MessageLookupByLibrary.simpleMessage("降序 (DESC)"),
    "proxiesSortMenuTitle": MessageLookupByLibrary.simpleMessage("排序方式"),
    "proxiesSortPurity": MessageLookupByLibrary.simpleMessage("纯净度"),
    "proxiesSortPurityShort": MessageLookupByLibrary.simpleMessage("纯净"),
    "proxiesSortTooltip": MessageLookupByLibrary.simpleMessage(
      "左键升/降序 · 右键选排序方式",
    ),
    "proxiesViewAll": MessageLookupByLibrary.simpleMessage("全部节点"),
    "proxiesViewMode": MessageLookupByLibrary.simpleMessage("显示方式"),
    "proxiesViewRegion": MessageLookupByLibrary.simpleMessage("按地区分组"),
    "proxyChainAddEntry": MessageLookupByLibrary.simpleMessage("+入"),
    "proxyChainAddExit": MessageLookupByLibrary.simpleMessage("+出"),
    "proxyChainAll": MessageLookupByLibrary.simpleMessage("全部"),
    "proxyChainApplied": m59,
    "proxyChainApply": MessageLookupByLibrary.simpleMessage("应用"),
    "proxyChainApplyAndLeave": MessageLookupByLibrary.simpleMessage("应用并离开"),
    "proxyChainAvailableNodes": MessageLookupByLibrary.simpleMessage("可用节点"),
    "proxyChainDelete": MessageLookupByLibrary.simpleMessage("删除链"),
    "proxyChainDeleteConfirm": m60,
    "proxyChainDisabledDesc": MessageLookupByLibrary.simpleMessage(
      "链路数据已保留，但不再生成链组，代理页链分组已隐藏。",
    ),
    "proxyChainDisabledTitle": MessageLookupByLibrary.simpleMessage(
      "本配置已关闭链式代理",
    ),
    "proxyChainDiscard": MessageLookupByLibrary.simpleMessage("放弃"),
    "proxyChainEmptyDesc": MessageLookupByLibrary.simpleMessage(
      "把流量先送到入口，再从出口离开。每条链生成一个可被规则引用的「⛓名称」组。",
    ),
    "proxyChainEmptyTitle": MessageLookupByLibrary.simpleMessage("还没有链式代理"),
    "proxyChainEntry": MessageLookupByLibrary.simpleMessage("入口"),
    "proxyChainEntryDropHint": MessageLookupByLibrary.simpleMessage("拖入节点作为入口"),
    "proxyChainEntryDropSub": MessageLookupByLibrary.simpleMessage(
      "支持多节点自动择优 / 掉线切换",
    ),
    "proxyChainErrBothSides": m61,
    "proxyChainErrBuiltin": m62,
    "proxyChainErrCycle": MessageLookupByLibrary.simpleMessage("检测到循环引用"),
    "proxyChainErrEmptyName": MessageLookupByLibrary.simpleMessage("链名称不能为空"),
    "proxyChainErrEntryEmpty": MessageLookupByLibrary.simpleMessage(
      "入口为空：请至少放入 1 个节点",
    ),
    "proxyChainErrExitDialer": m63,
    "proxyChainErrExitEmpty": MessageLookupByLibrary.simpleMessage(
      "出口为空：请至少放入 1 个节点",
    ),
    "proxyChainErrInvalidExitType": MessageLookupByLibrary.simpleMessage(
      "出口组仅支持 fallback 或 select",
    ),
    "proxyChainErrMissingNode": m64,
    "proxyChainErrNameConflict": m65,
    "proxyChainErrProviderStrict": MessageLookupByLibrary.simpleMessage(
      "严格 DNS 模式下不支持订阅节点",
    ),
    "proxyChainExit": MessageLookupByLibrary.simpleMessage("出口"),
    "proxyChainExitDropHint": MessageLookupByLibrary.simpleMessage("拖入节点作为出口"),
    "proxyChainExitDropSub": MessageLookupByLibrary.simpleMessage(
      "支持多节点 fallback，保持出口 IP 稳定",
    ),
    "proxyChainFailureBlock": MessageLookupByLibrary.simpleMessage("阻断（推荐）"),
    "proxyChainFailureBlockDesc": MessageLookupByLibrary.simpleMessage(
      "链路不可用时断开，绝不退回直连。",
    ),
    "proxyChainFailureDirect": MessageLookupByLibrary.simpleMessage("回退为出口直连"),
    "proxyChainFailureDirectAck": MessageLookupByLibrary.simpleMessage(
      "我了解风险，允许暴露真实 IP",
    ),
    "proxyChainFailureDirectBadge": MessageLookupByLibrary.simpleMessage(
      "直连回退",
    ),
    "proxyChainFailureDirectDesc": MessageLookupByLibrary.simpleMessage(
      "入口全挂时直接连出口，出口节点将看到你的真实 IP。",
    ),
    "proxyChainFailurePolicy": MessageLookupByLibrary.simpleMessage("失败策略"),
    "proxyChainInterval": MessageLookupByLibrary.simpleMessage("间隔 (s)"),
    "proxyChainInvalid": MessageLookupByLibrary.simpleMessage("失效"),
    "proxyChainLocate": MessageLookupByLibrary.simpleMessage("定位"),
    "proxyChainManage": MessageLookupByLibrary.simpleMessage("管理链路"),
    "proxyChainNew": MessageLookupByLibrary.simpleMessage("新建链"),
    "proxyChainOnlyUdp": MessageLookupByLibrary.simpleMessage("仅 UDP"),
    "proxyChainProviderNodes": MessageLookupByLibrary.simpleMessage("订阅节点"),
    "proxyChainProviderStrictTip": MessageLookupByLibrary.simpleMessage(
      "严格 DNS 模式暂不支持订阅节点，后续提供非严格降级方案",
    ),
    "proxyChainReenable": MessageLookupByLibrary.simpleMessage("重新开启"),
    "proxyChainRelationHint": MessageLookupByLibrary.simpleMessage(
      "规则指定的链始终生效；在此切换仅影响未命中规则的默认流量。",
    ),
    "proxyChainRename": MessageLookupByLibrary.simpleMessage("重命名链"),
    "proxyChainRuleRefWarning": m66,
    "proxyChainSetCurrent": MessageLookupByLibrary.simpleMessage("设为当前"),
    "proxyChainSingleNode": MessageLookupByLibrary.simpleMessage("单节点直挂"),
    "proxyChainStaticNodes": MessageLookupByLibrary.simpleMessage("固定节点"),
    "proxyChainTitle": MessageLookupByLibrary.simpleMessage("链式代理"),
    "proxyChainTolerance": MessageLookupByLibrary.simpleMessage("容差 (ms)"),
    "proxyChainUnapplied": MessageLookupByLibrary.simpleMessage("未应用"),
    "proxyChainUnsavedDesc": MessageLookupByLibrary.simpleMessage(
      "离开后当前草稿将丢失。",
    ),
    "proxyChainUnsavedTitle": m67,
    "proxyChainUrlTestParams": MessageLookupByLibrary.simpleMessage(
      "入口 url-test 参数",
    ),
    "proxyChainWarnUdpQuic": m68,
    "proxyChainYamlPreview": MessageLookupByLibrary.simpleMessage(
      "生成的 YAML 片段",
    ),
    "proxyChains": MessageLookupByLibrary.simpleMessage("代理链"),
    "proxyDetectedAbnormal": MessageLookupByLibrary.simpleMessage(
      "检测到选中的代理存在异常",
    ),
    "proxyFilter": MessageLookupByLibrary.simpleMessage("节点过滤器"),
    "proxyGroup": MessageLookupByLibrary.simpleMessage("策略组"),
    "proxyGroupDetectedAbnormal": MessageLookupByLibrary.simpleMessage(
      "检测到当前策略组异常",
    ),
    "proxyGroupEmpty": MessageLookupByLibrary.simpleMessage("策略组为空"),
    "proxyGroupNameDuplicate": MessageLookupByLibrary.simpleMessage("策略组名称重复"),
    "proxyGroupNameEmpty": MessageLookupByLibrary.simpleMessage("策略组名称不能为空"),
    "proxyNameserver": MessageLookupByLibrary.simpleMessage("代理域名服务器"),
    "proxyNameserverDesc": MessageLookupByLibrary.simpleMessage("用于解析代理节点的域名"),
    "proxyPort": MessageLookupByLibrary.simpleMessage("代理端口"),
    "proxyProviderDetectedAbnormal": MessageLookupByLibrary.simpleMessage(
      "检测到选中的代理集存在异常",
    ),
    "proxyProviders": MessageLookupByLibrary.simpleMessage("代理集"),
    "proxyProvidersEmpty": MessageLookupByLibrary.simpleMessage("代理集为空"),
    "proxyProvidersNotEmpty": MessageLookupByLibrary.simpleMessage("代理集不能为空"),
    "proxyType": MessageLookupByLibrary.simpleMessage("代理类型"),
    "pruneCache": MessageLookupByLibrary.simpleMessage("修剪缓存"),
    "pureBlackMode": MessageLookupByLibrary.simpleMessage("纯黑模式"),
    "qrcode": MessageLookupByLibrary.simpleMessage("二维码"),
    "qrcodeDesc": MessageLookupByLibrary.simpleMessage("扫描二维码获取配置文件"),
    "quickFill": MessageLookupByLibrary.simpleMessage("一键填入"),
    "rainbowScheme": MessageLookupByLibrary.simpleMessage("彩虹"),
    "redirPort": MessageLookupByLibrary.simpleMessage("Redir端口"),
    "redo": MessageLookupByLibrary.simpleMessage("重做"),
    "remote": MessageLookupByLibrary.simpleMessage("远程"),
    "remoteBackupDesc": MessageLookupByLibrary.simpleMessage("备份数据到WebDAV"),
    "remoteDestination": MessageLookupByLibrary.simpleMessage("远程目标"),
    "remove": MessageLookupByLibrary.simpleMessage("移除"),
    "rename": MessageLookupByLibrary.simpleMessage("重命名"),
    "request": MessageLookupByLibrary.simpleMessage("请求"),
    "requests": MessageLookupByLibrary.simpleMessage("请求"),
    "requestsDesc": MessageLookupByLibrary.simpleMessage("查看最近请求记录"),
    "reset": MessageLookupByLibrary.simpleMessage("重置"),
    "resetPageChangesTip": MessageLookupByLibrary.simpleMessage(
      "当前页面存在更改，确定重置吗？",
    ),
    "resetTip": MessageLookupByLibrary.simpleMessage("确定要重置吗?"),
    "resources": MessageLookupByLibrary.simpleMessage("资源"),
    "resourcesDesc": MessageLookupByLibrary.simpleMessage("外部资源相关信息"),
    "respectRules": MessageLookupByLibrary.simpleMessage("遵守规则"),
    "respectRulesDesc": MessageLookupByLibrary.simpleMessage(
      "DNS连接跟随rules,需配置proxy-server-nameserver",
    ),
    "restart": MessageLookupByLibrary.simpleMessage("重启"),
    "restartCoreTip": MessageLookupByLibrary.simpleMessage("您确定要重启核心吗？"),
    "restore": MessageLookupByLibrary.simpleMessage("恢复"),
    "restoreAllData": MessageLookupByLibrary.simpleMessage("恢复所有数据"),
    "restoreException": MessageLookupByLibrary.simpleMessage("恢复异常"),
    "restoreFromFileDesc": MessageLookupByLibrary.simpleMessage("通过文件恢复数据"),
    "restoreFromWebDAVDesc": MessageLookupByLibrary.simpleMessage(
      "通过WebDAV恢复数据",
    ),
    "restoreOnlyConfig": MessageLookupByLibrary.simpleMessage("仅恢复配置文件"),
    "restoreStrategy": MessageLookupByLibrary.simpleMessage("恢复策略"),
    "restoreStrategyDesc": MessageLookupByLibrary.simpleMessage("恢复时如何处理现有数据"),
    "restoreStrategy_compatible": MessageLookupByLibrary.simpleMessage("兼容"),
    "restoreStrategy_override": MessageLookupByLibrary.simpleMessage("覆盖"),
    "restoreSuccess": MessageLookupByLibrary.simpleMessage("恢复成功"),
    "riskApiUrl": MessageLookupByLibrary.simpleMessage("风险 API 地址"),
    "riskApiUrlDefault": MessageLookupByLibrary.simpleMessage("IPPure（默认）"),
    "riskApiUrlDesc": MessageLookupByLibrary.simpleMessage(
      "可选：执行风险检测时改用这个 HTTPS JSON 接口，替代 IPPure。仅支持 443 端口和公网域名。在路径或查询参数中加入 ip 占位符（写法见输入框提示），即可把节点的出口 IP 传给接口。可识别 riskScore、fraud_score、trust_score 等字段；信任/信誉分会被反转，使分数始终「越高越危险」。留空则使用 IPPure。",
    ),
    "riskApiUrlInvalid": MessageLookupByLibrary.simpleMessage(
      "请输入 443 端口的 https:// 公网地址。",
    ),
    "riskIndex": MessageLookupByLibrary.simpleMessage("风险指数"),
    "riskIndexHigh": MessageLookupByLibrary.simpleMessage("高风险"),
    "riskIndexLow": MessageLookupByLibrary.simpleMessage("低风险"),
    "riskIndexMedium": MessageLookupByLibrary.simpleMessage("中风险"),
    "riskIndexNoScore": MessageLookupByLibrary.simpleMessage("无评分"),
    "riskIndexNotChecked": MessageLookupByLibrary.simpleMessage("未检测"),
    "riskIndexTapToCheck": MessageLookupByLibrary.simpleMessage("点击检测风险指数"),
    "routeAddress": MessageLookupByLibrary.simpleMessage("路由地址"),
    "routeAddressDesc": MessageLookupByLibrary.simpleMessage("配置监听路由地址"),
    "routeMode": MessageLookupByLibrary.simpleMessage("路由模式"),
    "routeMode_bypassPrivate": MessageLookupByLibrary.simpleMessage("绕过私有路由地址"),
    "routeMode_config": MessageLookupByLibrary.simpleMessage("使用配置"),
    "ru": MessageLookupByLibrary.simpleMessage("俄语"),
    "rule": MessageLookupByLibrary.simpleMessage("规则"),
    "ruleActionAndDesc": MessageLookupByLibrary.simpleMessage("逻辑规则 AND"),
    "ruleActionDomainDesc": MessageLookupByLibrary.simpleMessage("匹配完整域名"),
    "ruleActionDomainKeywordDesc": MessageLookupByLibrary.simpleMessage(
      "匹配域名关键字",
    ),
    "ruleActionDomainRegexDesc": MessageLookupByLibrary.simpleMessage(
      "通配符匹配，仅支持*和?通配符",
    ),
    "ruleActionDomainSuffixDesc": MessageLookupByLibrary.simpleMessage(
      "匹配域名后缀",
    ),
    "ruleActionDscpDesc": MessageLookupByLibrary.simpleMessage(
      "匹配DSCP标记 (仅限 tproxy udp 入站)",
    ),
    "ruleActionDstPortDesc": MessageLookupByLibrary.simpleMessage("匹配请求目标端口范围"),
    "ruleActionGeoipDesc": MessageLookupByLibrary.simpleMessage("匹配 IP 所属国家代码"),
    "ruleActionGeositeDesc": MessageLookupByLibrary.simpleMessage(
      "匹配 Geosite 内的域名",
    ),
    "ruleActionInNameDesc": MessageLookupByLibrary.simpleMessage("匹配入站名称"),
    "ruleActionInPortDesc": MessageLookupByLibrary.simpleMessage("匹配入站端口"),
    "ruleActionInTypeDesc": MessageLookupByLibrary.simpleMessage("匹配入站类型"),
    "ruleActionInUserDesc": MessageLookupByLibrary.simpleMessage(
      "匹配入站用户名，支持使用 / 分隔多个用户名",
    ),
    "ruleActionIpAsnDesc": MessageLookupByLibrary.simpleMessage("匹配 IP 所属 ASN"),
    "ruleActionIpCidr6Desc": MessageLookupByLibrary.simpleMessage(
      "匹配 IP 地址范围, IP-CIDR6 只是一个别名",
    ),
    "ruleActionIpCidrDesc": MessageLookupByLibrary.simpleMessage("匹配 IP 地址范围"),
    "ruleActionIpSuffixDesc": MessageLookupByLibrary.simpleMessage(
      "匹配 IP 后缀范围",
    ),
    "ruleActionMatchDesc": MessageLookupByLibrary.simpleMessage("匹配所有请求，无需条件"),
    "ruleActionNetworkDesc": MessageLookupByLibrary.simpleMessage("匹配TCP或者UDP"),
    "ruleActionNotDesc": MessageLookupByLibrary.simpleMessage("逻辑规则 NOT"),
    "ruleActionOrDesc": MessageLookupByLibrary.simpleMessage("逻辑规则 OR"),
    "ruleActionProcessNameDesc": MessageLookupByLibrary.simpleMessage(
      "使用进程匹配，在Android平台可以匹配包名",
    ),
    "ruleActionProcessNameRegexDesc": MessageLookupByLibrary.simpleMessage(
      "使用进程名称正则表达式匹配，在Android平台可以匹配包名",
    ),
    "ruleActionProcessPathDesc": MessageLookupByLibrary.simpleMessage(
      "使用完整进程路径匹配",
    ),
    "ruleActionProcessPathRegexDesc": MessageLookupByLibrary.simpleMessage(
      "使用进程路径正则表达式匹配",
    ),
    "ruleActionRuleSetDesc": MessageLookupByLibrary.simpleMessage(
      "引用规则集合，需配置rule-providers",
    ),
    "ruleActionSrcGeoipDesc": MessageLookupByLibrary.simpleMessage(
      "匹配来源 IP 所属国家代码",
    ),
    "ruleActionSrcIpAsnDesc": MessageLookupByLibrary.simpleMessage(
      "匹配来源 IP 所属 ASN",
    ),
    "ruleActionSrcIpCidrDesc": MessageLookupByLibrary.simpleMessage(
      "匹配来源 IP 地址范围",
    ),
    "ruleActionSrcIpSuffixDesc": MessageLookupByLibrary.simpleMessage(
      "匹配来源 IP 后缀范围",
    ),
    "ruleActionSrcPortDesc": MessageLookupByLibrary.simpleMessage("匹配请求来源端口范围"),
    "ruleActionSubRuleDesc": MessageLookupByLibrary.simpleMessage(
      "匹配至子规则,需要注意括号的使用",
    ),
    "ruleActionUidDesc": MessageLookupByLibrary.simpleMessage(
      "匹配 Linux USER ID",
    ),
    "ruleEmpty": MessageLookupByLibrary.simpleMessage("规则为空"),
    "ruleName": MessageLookupByLibrary.simpleMessage("规则名称"),
    "ruleProviders": MessageLookupByLibrary.simpleMessage("规则集"),
    "ruleSet": MessageLookupByLibrary.simpleMessage("规则集"),
    "ruleTarget": MessageLookupByLibrary.simpleMessage("规则目标"),
    "save": MessageLookupByLibrary.simpleMessage("保存"),
    "saveChanges": MessageLookupByLibrary.simpleMessage("是否保存更改？"),
    "script": MessageLookupByLibrary.simpleMessage("脚本"),
    "scriptModeDesc": MessageLookupByLibrary.simpleMessage(
      "脚本模式，使用外部扩展脚本，提供一键覆写配置的能力",
    ),
    "search": MessageLookupByLibrary.simpleMessage("搜索"),
    "seconds": MessageLookupByLibrary.simpleMessage("秒"),
    "secondsCount": m69,
    "sectionMain": MessageLookupByLibrary.simpleMessage("主要"),
    "sectionMonitor": MessageLookupByLibrary.simpleMessage("监控"),
    "sectionSystem": MessageLookupByLibrary.simpleMessage("系统"),
    "selectAll": MessageLookupByLibrary.simpleMessage("全选"),
    "selectProxies": MessageLookupByLibrary.simpleMessage("选择代理"),
    "selectProxyProviders": MessageLookupByLibrary.simpleMessage("选择代理集"),
    "selectRuleSet": MessageLookupByLibrary.simpleMessage("请选择规则集"),
    "selectSplitStrategy": MessageLookupByLibrary.simpleMessage("请选择分流策略"),
    "selectSubRule": MessageLookupByLibrary.simpleMessage("请选择子规则"),
    "selected": MessageLookupByLibrary.simpleMessage("已选择"),
    "selectedCountTitle": m70,
    "serviceRunning": MessageLookupByLibrary.simpleMessage("服务运行正常"),
    "settings": MessageLookupByLibrary.simpleMessage("设置"),
    "settingsAboutApp": MessageLookupByLibrary.simpleMessage("关于 QuanClash"),
    "settingsAccentColor": MessageLookupByLibrary.simpleMessage("颜色"),
    "settingsAccentColorDesc": MessageLookupByLibrary.simpleMessage(
      "实时同步全界面高亮色与 QuanClash 品牌图标配色",
    ),
    "settingsAccessMode": MessageLookupByLibrary.simpleMessage("访问模式"),
    "settingsAccessSource": MessageLookupByLibrary.simpleMessage("应用来源"),
    "settingsBackupLocal": MessageLookupByLibrary.simpleMessage("本地"),
    "settingsBackupNow": MessageLookupByLibrary.simpleMessage("立即备份"),
    "settingsBackupRemote": MessageLookupByLibrary.simpleMessage("WebDAV"),
    "settingsBindDav": MessageLookupByLibrary.simpleMessage("绑定"),
    "settingsCoreBinary": MessageLookupByLibrary.simpleMessage("内核文件"),
    "settingsCoreBinaryNotFound": MessageLookupByLibrary.simpleMessage(
      "未找到所选内核的可执行文件",
    ),
    "settingsCoreBundled": MessageLookupByLibrary.simpleMessage("内置"),
    "settingsCoreEngine": MessageLookupByLibrary.simpleMessage("内核引擎"),
    "settingsCoreEngineDesc": MessageLookupByLibrary.simpleMessage(
      "在 Mihomo 与可选的 Seraph Rust 内核之间切换",
    ),
    "settingsCoreResetBinary": MessageLookupByLibrary.simpleMessage("恢复内置"),
    "settingsCoreSelectBinary": MessageLookupByLibrary.simpleMessage("选择…"),
    "settingsCoreSwitching": MessageLookupByLibrary.simpleMessage("正在切换内核…"),
    "settingsCurrentCore": MessageLookupByLibrary.simpleMessage("当前内核"),
    "settingsCustomColor": MessageLookupByLibrary.simpleMessage("自定义强调色"),
    "settingsCustomColorApply": MessageLookupByLibrary.simpleMessage("应用"),
    "settingsCustomColorReset": MessageLookupByLibrary.simpleMessage("重置"),
    "settingsDesc": MessageLookupByLibrary.simpleMessage("外观、网络、内核与数据管理"),
    "settingsDns": MessageLookupByLibrary.simpleMessage("DNS 设置"),
    "settingsEditDav": MessageLookupByLibrary.simpleMessage("编辑"),
    "settingsEnterAccess": MessageLookupByLibrary.simpleMessage("配置应用访问代理"),
    "settingsEnterAdvanced": MessageLookupByLibrary.simpleMessage(
      "网络、DNS、规则与脚本",
    ),
    "settingsEnterBasic": MessageLookupByLibrary.simpleMessage("全局修改基本配置"),
    "settingsEnterResources": MessageLookupByLibrary.simpleMessage(
      "GeoIP / GeoSite 资源",
    ),
    "settingsGeneral": MessageLookupByLibrary.simpleMessage("通用"),
    "settingsImportFile": MessageLookupByLibrary.simpleMessage("从文件恢复"),
    "settingsLogLevel": MessageLookupByLibrary.simpleMessage("日志级别"),
    "settingsNetworkOptions": MessageLookupByLibrary.simpleMessage("网络选项"),
    "settingsNoDav": MessageLookupByLibrary.simpleMessage("尚未绑定 WebDAV"),
    "settingsOpenLogs": MessageLookupByLibrary.simpleMessage("打开日志"),
    "settingsResetDns": MessageLookupByLibrary.simpleMessage("重置 DNS"),
    "settingsResetHotkeys": MessageLookupByLibrary.simpleMessage("重置全部快捷键"),
    "settingsResourceActions": MessageLookupByLibrary.simpleMessage("资源操作"),
    "settingsRestoreDav": MessageLookupByLibrary.simpleMessage("从远端恢复"),
    "settingsSaveAccess": MessageLookupByLibrary.simpleMessage("保存访问控制"),
    "settingsSpatialDepth": MessageLookupByLibrary.simpleMessage("3D 景深效果"),
    "settingsSpatialDepthDesc": MessageLookupByLibrary.simpleMessage(
      "光学折射描边、环境柔光与悬停微景深视差",
    ),
    "settingsSubAbout": MessageLookupByLibrary.simpleMessage("关于 QuanClash"),
    "settingsSubAppearance": MessageLookupByLibrary.simpleMessage("外观与空间"),
    "settingsSubCore": MessageLookupByLibrary.simpleMessage("内核与 DNS"),
    "settingsSubNetwork": MessageLookupByLibrary.simpleMessage("网络与虚拟网卡"),
    "settingsSubSync": MessageLookupByLibrary.simpleMessage("云端同步"),
    "settingsSyncDav": MessageLookupByLibrary.simpleMessage("同步到远端"),
    "settingsTextScale": MessageLookupByLibrary.simpleMessage("文字大小"),
    "settingsTextScaleLarge": MessageLookupByLibrary.simpleMessage("大"),
    "settingsTextScaleSmall": MessageLookupByLibrary.simpleMessage("小"),
    "settingsThemeColor": MessageLookupByLibrary.simpleMessage("品牌色"),
    "settingsThemeOled": MessageLookupByLibrary.simpleMessage("纯黑 OLED"),
    "show": MessageLookupByLibrary.simpleMessage("显示"),
    "shrink": MessageLookupByLibrary.simpleMessage("紧凑"),
    "silentLaunch": MessageLookupByLibrary.simpleMessage("静默启动"),
    "silentLaunchDesc": MessageLookupByLibrary.simpleMessage("后台启动"),
    "size": MessageLookupByLibrary.simpleMessage("尺寸"),
    "socksPort": MessageLookupByLibrary.simpleMessage("Socks端口"),
    "sort": MessageLookupByLibrary.simpleMessage("排序"),
    "source": MessageLookupByLibrary.simpleMessage("来源"),
    "sourceIp": MessageLookupByLibrary.simpleMessage("源IP"),
    "specialProxy": MessageLookupByLibrary.simpleMessage("特殊代理"),
    "specialRules": MessageLookupByLibrary.simpleMessage("特殊规则"),
    "speedStatistics": MessageLookupByLibrary.simpleMessage("网速统计"),
    "speedTestFailed": MessageLookupByLibrary.simpleMessage("测速失败"),
    "speedTestInactive": MessageLookupByLibrary.simpleMessage("请先启动内核再测速"),
    "speedTestRunning": MessageLookupByLibrary.simpleMessage("测速中…"),
    "speedTestTapToRun": MessageLookupByLibrary.simpleMessage("点击测速"),
    "splitStrategy": MessageLookupByLibrary.simpleMessage("分流策略"),
    "splitStrategyNotEmpty": MessageLookupByLibrary.simpleMessage("分流策略不能为空"),
    "ssidsEmpty": MessageLookupByLibrary.simpleMessage("SSIDs为空"),
    "stackMode": MessageLookupByLibrary.simpleMessage("栈模式"),
    "standard": MessageLookupByLibrary.simpleMessage("标准"),
    "standardModeDesc": MessageLookupByLibrary.simpleMessage(
      "标准模式，覆写基本配置，提供简单追加规则能力",
    ),
    "start": MessageLookupByLibrary.simpleMessage("启动"),
    "startVpn": MessageLookupByLibrary.simpleMessage("正在启动VPN..."),
    "startup": MessageLookupByLibrary.simpleMessage("启动"),
    "status": MessageLookupByLibrary.simpleMessage("状态"),
    "statusDesc": MessageLookupByLibrary.simpleMessage("关闭后将使用系统DNS"),
    "stop": MessageLookupByLibrary.simpleMessage("暂停"),
    "stopVpn": MessageLookupByLibrary.simpleMessage("正在停止VPN..."),
    "style": MessageLookupByLibrary.simpleMessage("风格"),
    "subRule": MessageLookupByLibrary.simpleMessage("子规则"),
    "subRuleEmpty": MessageLookupByLibrary.simpleMessage("子规则为空"),
    "subRuleNotEmpty": MessageLookupByLibrary.simpleMessage("子规则不能为空"),
    "submit": MessageLookupByLibrary.simpleMessage("提交"),
    "suspended": MessageLookupByLibrary.simpleMessage("挂起中..."),
    "sync": MessageLookupByLibrary.simpleMessage("同步"),
    "system": MessageLookupByLibrary.simpleMessage("系统"),
    "systemApp": MessageLookupByLibrary.simpleMessage("系统应用"),
    "systemProxy": MessageLookupByLibrary.simpleMessage("系统代理"),
    "systemProxyDesc": MessageLookupByLibrary.simpleMessage("设置系统代理"),
    "tab": MessageLookupByLibrary.simpleMessage("标签页"),
    "tabAnimation": MessageLookupByLibrary.simpleMessage("选项卡动画"),
    "tabAnimationDesc": MessageLookupByLibrary.simpleMessage("仅在移动视图中有效"),
    "tapToAuthorize": MessageLookupByLibrary.simpleMessage("点击授权"),
    "tcpConcurrent": MessageLookupByLibrary.simpleMessage("TCP并发"),
    "tcpConcurrentDesc": MessageLookupByLibrary.simpleMessage("开启后允许TCP并发"),
    "testInterval": MessageLookupByLibrary.simpleMessage("测试间隔"),
    "testUrl": MessageLookupByLibrary.simpleMessage("测速链接"),
    "testWhenUsed": MessageLookupByLibrary.simpleMessage("使用时测试"),
    "textScale": MessageLookupByLibrary.simpleMessage("文本缩放"),
    "theme": MessageLookupByLibrary.simpleMessage("主题"),
    "themeColor": MessageLookupByLibrary.simpleMessage("主题色彩"),
    "themeDesc": MessageLookupByLibrary.simpleMessage("设置深色模式，调整色彩"),
    "themeMode": MessageLookupByLibrary.simpleMessage("主题模式"),
    "tight": MessageLookupByLibrary.simpleMessage("紧凑"),
    "time": MessageLookupByLibrary.simpleMessage("时间"),
    "timeout": MessageLookupByLibrary.simpleMessage("超时"),
    "tip": MessageLookupByLibrary.simpleMessage("提示"),
    "toggle": MessageLookupByLibrary.simpleMessage("切换"),
    "tonalSpotScheme": MessageLookupByLibrary.simpleMessage("调性点缀"),
    "tools": MessageLookupByLibrary.simpleMessage("工具"),
    "tproxyPort": MessageLookupByLibrary.simpleMessage("Tproxy端口"),
    "traffic": MessageLookupByLibrary.simpleMessage("流量"),
    "trafficUsage": MessageLookupByLibrary.simpleMessage("流量统计"),
    "tun": MessageLookupByLibrary.simpleMessage("虚拟网卡"),
    "tunDesc": MessageLookupByLibrary.simpleMessage("仅在管理员模式生效"),
    "turnOff": MessageLookupByLibrary.simpleMessage("关闭"),
    "turnOn": MessageLookupByLibrary.simpleMessage("开启"),
    "undo": MessageLookupByLibrary.simpleMessage("撤销"),
    "unifiedDelay": MessageLookupByLibrary.simpleMessage("统一延迟"),
    "unifiedDelayDesc": MessageLookupByLibrary.simpleMessage("去除握手等额外延迟"),
    "unknown": MessageLookupByLibrary.simpleMessage("未知"),
    "unknownNetworkError": MessageLookupByLibrary.simpleMessage("未知网络错误"),
    "unnamed": MessageLookupByLibrary.simpleMessage("未命名"),
    "update": MessageLookupByLibrary.simpleMessage("更新"),
    "upload": MessageLookupByLibrary.simpleMessage("上传"),
    "uploadSpeed": MessageLookupByLibrary.simpleMessage("上传速度"),
    "url": MessageLookupByLibrary.simpleMessage("URL"),
    "urlDesc": MessageLookupByLibrary.simpleMessage("通过URL获取配置文件"),
    "urlTip": m71,
    "useHosts": MessageLookupByLibrary.simpleMessage("使用Hosts"),
    "useSystemHosts": MessageLookupByLibrary.simpleMessage("使用系统Hosts"),
    "userAgent": MessageLookupByLibrary.simpleMessage("用户代理"),
    "value": MessageLookupByLibrary.simpleMessage("值"),
    "version": MessageLookupByLibrary.simpleMessage("版本"),
    "vibrantScheme": MessageLookupByLibrary.simpleMessage("活力"),
    "view": MessageLookupByLibrary.simpleMessage("查看"),
    "vpnConfigChangeDetected": MessageLookupByLibrary.simpleMessage(
      "检测到VPN相关配置改动",
    ),
    "vpnEnableDesc": MessageLookupByLibrary.simpleMessage(
      "通过VpnService自动路由系统所有流量",
    ),
    "vpnTip": MessageLookupByLibrary.simpleMessage("重启VPN后改变生效"),
    "webDAVConfiguration": MessageLookupByLibrary.simpleMessage("WebDAV配置"),
    "webRtcModeBlock": MessageLookupByLibrary.simpleMessage("严格阻断"),
    "webRtcModeOff": MessageLookupByLibrary.simpleMessage("关闭"),
    "webRtcModeProxy": MessageLookupByLibrary.simpleMessage("仅走代理"),
    "webRtcNeedsTunHint": MessageLookupByLibrary.simpleMessage(
      "未开启 TUN，请开启虚拟网卡（或用应用流启动浏览器）以接管浏览器 UDP",
    ),
    "webRtcProtection": MessageLookupByLibrary.simpleMessage("防 WebRTC 泄露"),
    "webRtcProtectionDesc": MessageLookupByLibrary.simpleMessage(
      "无需安装浏览器插件，由客户端内核直接拦截 STUN/TURN 探测（需配合虚拟网卡 TUN 或应用流接管 UDP）",
    ),
    "webRtcStatusBlock": MessageLookupByLibrary.simpleMessage(
      "严格阻断所有 STUN/TURN 探测，零 WebRTC 公网 IP 泄露",
    ),
    "webRtcStatusOff": MessageLookupByLibrary.simpleMessage("未拦截 WebRTC 流量"),
    "webRtcStatusProxy": MessageLookupByLibrary.simpleMessage(
      "STUN/TURN 强制经代理节点出口（保留通话功能，隐藏真实运营商 IP）",
    ),
    "whitelistMode": MessageLookupByLibrary.simpleMessage("白名单模式"),
    "yearsAgo": m72,
    "zh_CN": MessageLookupByLibrary.simpleMessage("中文简体"),
  };
}
