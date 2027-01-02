// DO NOT EDIT. This is code generated via package:intl/generate_localized.dart
// This is a library that provides messages for a en locale. All the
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
  String get localeName => 'en';

  static String m0(count) => "All events (${count})";

  static String m1(count) => "Issues (${count})";

  static String m2(name) => "Choose a node or proxy group for ${name}";

  static String m3(arch) =>
      "Only Windows x64 executables are supported (${arch}).";

  static String m4(target) =>
      "Changed to \"${target}\". Takes effect on next start.";

  static String m5(target) =>
      "Selected egress \"${target}\" is missing from the current profile.";

  static String m6(pid) => "PID ${pid}";

  static String m7(count) => "${count} proc(s)";

  static String m8(count) => "TCP ${count}";

  static String m9(count) => "Uncovered ${count}";

  static String m10(name, target) =>
      "New TCP & UDP connections from ${name} and its managed children route through \"${target}\".";

  static String m11(code) =>
      "Capture failed (${code}); managed process tree terminated with no direct fallback.";

  static String m12(udp, children) =>
      "Coverage issue detected (uncovered UDP/QUIC: ${udp}, unmanaged children: ${children}); uncovered traffic is not proxied.";

  static String m13(name) => "Select a Mihomo egress on the right for ${name}.";

  static String m14(name) =>
      "Starting ${name} and preparing local forwarding before resuming.";

  static String m15(target) => "Next start: ${target}";

  static String m16(count) => "${count} running";

  static String m17(count) =>
      "Stopping all will disconnect forwarding and close ${count} launched app(s) and their managed child process trees.";

  static String m18(name) =>
      "Stopping will disconnect forwarding and close \"${name}\" along with its managed child process tree.";

  static String m19(count) =>
      "${Intl.plural(count, one: '1 day ago', other: '${count} days ago')}";

  static String m20(label) =>
      "Are you sure you want to delete the selected ${label}?";

  static String m21(label) =>
      "Are you sure you want to delete the current ${label}?";

  static String m22(label) => "${label} details";

  static String m23(time) => "Snapshot read at ${time}";

  static String m24(target) => "Configured target: ${target}";

  static String m25(codes) => "DNS safety check failed: ${codes}";

  static String m26(label) => "${label} cannot be empty";

  static String m27(count) => "${count} entries";

  static String m28(label) => "Current ${label} already exists";

  static String m29(name) => "${name} skipped";

  static String m30(name) => "${name} updated";

  static String m31(name) => "Updating ${name}...";

  static String m32(count) =>
      "${Intl.plural(count, one: '1 hour ago', other: '${count} hours ago')}";

  static String m33(count) => "${count} hours";

  static String m34(target) => "${target} is an invalid policy";

  static String m35(proxyName) => "${proxyName} is an invalid proxy";

  static String m36(providerName) =>
      "${providerName} is an invalid proxy provider";

  static String m37(subRule) => "${subRule} is an invalid SUB_RULE";

  static String m38(appName) =>
      "1. Open System Settings > Privacy & Security\n2. Choose Location Services\n3. Find and check ${appName} in the right list\n\nAfter completing the setup, return to the app and use it normally. Thank you for your cooperation.";

  static String m39(count) =>
      "${Intl.plural(count, one: '1 minute ago', other: '${count} minutes ago')}";

  static String m40(count) =>
      "${Intl.plural(count, one: '1 month ago', other: '${count} months ago')}";

  static String m41(seconds) => "Checked recently. Try again in ${seconds}s.";

  static String m42(host) => "Custom · ${host}";

  static String m43(host) =>
      "Opt-in for this dialog only: your configured risk service (${host}) receives the node\'s egress IP and request metadata. Cloudflare receives its own probe. Nothing runs automatically.";

  static String m44(code) => "The service returned HTTP ${code}";

  static String m45(time) => "Sampled at ${time}";

  static String m46(label) => "No ${label} yet";

  static String m47(label) => "${label} must be a number";

  static String m48(label) => "${label} must be between 1024 and 49151";

  static String m49(days) => "${days} days";

  static String m50(days) => "${days} days left";

  static String m51(days) => "${days} d left";

  static String m52(hours) => "Every ${hours} h";

  static String m53(minutes) => "Every ${minutes} min";

  static String m54(count) => "${count} nodes";

  static String m55(percent) => "Used ${percent}%";

  static String m56(succeeded, completed) =>
      "Purity check cancelled (${succeeded}/${completed} scored)";

  static String m57(succeeded, total) =>
      "Purity check finished: ${succeeded}/${total} scored";

  static String m58(completed, total) =>
      "Purity testing (${completed}/${total}) · Click to cancel";

  static String m59(name) => "Applied \"${name}\"";

  static String m60(name) => "Delete chain \"${name}\"?";

  static String m61(name) => "\"${name}\" cannot be in both entry and exit";

  static String m62(name) =>
      "\"${name}\" is a built-in policy and cannot be used in a chain";

  static String m63(name, dialer) =>
      "Exit \"${name}\" already has dialer-proxy \"${dialer}\"; the cloned chain exit will override it with this chain's entry";

  static String m64(name) => "Node \"${name}\" not found in current profile";

  static String m65(name) =>
      "Name \"${name}\" conflicts with an existing proxy or group";

  static String m66(count) =>
      "Referenced by ${count} rule(s). Removing or disabling this chain will break those rules.";

  static String m67(name) => "Unapplied changes in \"${name}\"";

  static String m68(exit, entry) =>
      "Exit \"${exit}\" uses QUIC, but entry \"${entry}\" does not support UDP";

  static String m69(count) => "${count} seconds";

  static String m70(count) => "${count} items have been selected";

  static String m71(label) => "${label} must be a url";

  static String m72(count) =>
      "${Intl.plural(count, one: '1 year ago', other: '${count} years ago')}";

  final messages = _notInlinedMessages(_notInlinedMessages);
  static Map<String, Function> _notInlinedMessages(_) => <String, Function>{
    "about": MessageLookupByLibrary.simpleMessage("About"),
    "accessControl": MessageLookupByLibrary.simpleMessage("AccessControl"),
    "accessControlAllowDesc": MessageLookupByLibrary.simpleMessage(
      "Only allow selected app to enter VPN",
    ),
    "accessControlDesc": MessageLookupByLibrary.simpleMessage(
      "Configure application access proxy",
    ),
    "accessControlNotAllowDesc": MessageLookupByLibrary.simpleMessage(
      "The selected application will be excluded from VPN",
    ),
    "accessControlSettings": MessageLookupByLibrary.simpleMessage(
      "Access Control Settings",
    ),
    "account": MessageLookupByLibrary.simpleMessage("Account"),
    "action": MessageLookupByLibrary.simpleMessage("Action"),
    "action_mode": MessageLookupByLibrary.simpleMessage("Switch mode"),
    "action_proxy": MessageLookupByLibrary.simpleMessage("System proxy"),
    "action_start": MessageLookupByLibrary.simpleMessage("Start/Stop"),
    "action_tun": MessageLookupByLibrary.simpleMessage("TUN"),
    "action_view": MessageLookupByLibrary.simpleMessage("Show/Hide"),
    "add": MessageLookupByLibrary.simpleMessage("Add"),
    "addProfile": MessageLookupByLibrary.simpleMessage("Add Profile"),
    "addProxies": MessageLookupByLibrary.simpleMessage("Add proxies"),
    "addProxyGroup": MessageLookupByLibrary.simpleMessage("Add proxy group"),
    "addProxyProviders": MessageLookupByLibrary.simpleMessage(
      "Add proxy providers",
    ),
    "addRule": MessageLookupByLibrary.simpleMessage("Add rule"),
    "addSsid": MessageLookupByLibrary.simpleMessage("Add SSID"),
    "addedRules": MessageLookupByLibrary.simpleMessage("Added rules"),
    "additionalParameters": MessageLookupByLibrary.simpleMessage(
      "Additional parameters",
    ),
    "address": MessageLookupByLibrary.simpleMessage("Address"),
    "addressHelp": MessageLookupByLibrary.simpleMessage(
      "WebDAV server address",
    ),
    "addressTip": MessageLookupByLibrary.simpleMessage(
      "Please enter a valid WebDAV address",
    ),
    "advanced": MessageLookupByLibrary.simpleMessage("Advanced"),
    "advancedConfig": MessageLookupByLibrary.simpleMessage(
      "Advanced configuration",
    ),
    "advancedConfigDesc": MessageLookupByLibrary.simpleMessage(
      "Provide diverse configuration options",
    ),
    "agree": MessageLookupByLibrary.simpleMessage("Agree"),
    "allowBypass": MessageLookupByLibrary.simpleMessage(
      "Allow applications to bypass VPN",
    ),
    "allowBypassDesc": MessageLookupByLibrary.simpleMessage(
      "Some apps can bypass VPN when turned on",
    ),
    "allowLan": MessageLookupByLibrary.simpleMessage("AllowLan"),
    "allowLanDesc": MessageLookupByLibrary.simpleMessage(
      "Allow access proxy through the LAN",
    ),
    "app": MessageLookupByLibrary.simpleMessage("App"),
    "appAccessControl": MessageLookupByLibrary.simpleMessage(
      "App access control",
    ),
    "appFlow": MessageLookupByLibrary.simpleMessage("AppFlow"),
    "appFlowActionRetry": MessageLookupByLibrary.simpleMessage("Retry"),
    "appFlowActionStart": MessageLookupByLibrary.simpleMessage("Start"),
    "appFlowActionStarting": MessageLookupByLibrary.simpleMessage(
      "Starting...",
    ),
    "appFlowActionStop": MessageLookupByLibrary.simpleMessage("Stop"),
    "appFlowActionStopping": MessageLookupByLibrary.simpleMessage(
      "Stopping...",
    ),
    "appFlowAddApp": MessageLookupByLibrary.simpleMessage("Add App"),
    "appFlowAddDialogTitle": MessageLookupByLibrary.simpleMessage(
      "Add Application",
    ),
    "appFlowAppsSubtitle": MessageLookupByLibrary.simpleMessage(
      "Select or add Windows x64 apps to assign an egress",
    ),
    "appFlowAppsTitle": MessageLookupByLibrary.simpleMessage("Applications"),
    "appFlowBridgeActive": MessageLookupByLibrary.simpleMessage(
      "TCP/UDP forwarding",
    ),
    "appFlowBridgeFailed": MessageLookupByLibrary.simpleMessage("Start failed"),
    "appFlowBridgePartial": MessageLookupByLibrary.simpleMessage(
      "Coverage issue",
    ),
    "appFlowBridgeStarting": MessageLookupByLibrary.simpleMessage("Starting"),
    "appFlowBridgeStopped": MessageLookupByLibrary.simpleMessage("Not started"),
    "appFlowBridgeStopping": MessageLookupByLibrary.simpleMessage("Stopping"),
    "appFlowBrowseExe": MessageLookupByLibrary.simpleMessage("Browse .exe"),
    "appFlowCopyPath": MessageLookupByLibrary.simpleMessage("Copy path"),
    "appFlowCoreRunning": MessageLookupByLibrary.simpleMessage(
      "Mihomo Running",
    ),
    "appFlowCoreStopped": MessageLookupByLibrary.simpleMessage(
      "Mihomo Stopped",
    ),
    "appFlowDetailsClose": MessageLookupByLibrary.simpleMessage("Close"),
    "appFlowDetailsCopied": MessageLookupByLibrary.simpleMessage(
      "Coverage details copied",
    ),
    "appFlowDetailsCopy": MessageLookupByLibrary.simpleMessage("Copy details"),
    "appFlowDetailsEmpty": MessageLookupByLibrary.simpleMessage(
      "No detailed native events captured yet.",
    ),
    "appFlowDetailsEnrolled": MessageLookupByLibrary.simpleMessage(
      "Enrolled child process",
    ),
    "appFlowDetailsFailClosedBanner": MessageLookupByLibrary.simpleMessage(
      "Child processes that fail enrollment are terminated before resuming (Fail-Closed), so they do not bypass your proxy.",
    ),
    "appFlowDetailsLatestNote": MessageLookupByLibrary.simpleMessage(
      "Latest reported issue",
    ),
    "appFlowDetailsOpenLogs": MessageLookupByLibrary.simpleMessage(
      "Open app logs",
    ),
    "appFlowDetailsReasonAccessDenied": MessageLookupByLibrary.simpleMessage(
      "Elevated or protected child process could not be opened for injection and was blocked before startup.",
    ),
    "appFlowDetailsReasonHookFailed": MessageLookupByLibrary.simpleMessage(
      "Failed to initialize network capture hook in child process; blocked before startup.",
    ),
    "appFlowDetailsReasonPidMismatch": MessageLookupByLibrary.simpleMessage(
      "Child process identity verification failed; blocked before startup.",
    ),
    "appFlowDetailsReasonUdpUncovered": MessageLookupByLibrary.simpleMessage(
      "UDP/QUIC datagram could not be forwarded through the session SOCKS5 UDP relay.",
    ),
    "appFlowDetailsReasonUnsupportedArch": MessageLookupByLibrary.simpleMessage(
      "32-bit / non-x64 child process is not supported for injection and was blocked before startup (no traffic leak).",
    ),
    "appFlowDetailsStatManaged": MessageLookupByLibrary.simpleMessage(
      "Managed processes",
    ),
    "appFlowDetailsStatProxied": MessageLookupByLibrary.simpleMessage(
      "Proxied TCP",
    ),
    "appFlowDetailsStatUdp": MessageLookupByLibrary.simpleMessage(
      "Uncovered UDP/QUIC",
    ),
    "appFlowDetailsStatUnmanaged": MessageLookupByLibrary.simpleMessage(
      "Blocked children",
    ),
    "appFlowDetailsTabAll": m0,
    "appFlowDetailsTabIssues": m1,
    "appFlowDetailsTitle": MessageLookupByLibrary.simpleMessage(
      "Coverage details",
    ),
    "appFlowEgressSubtitleEmpty": MessageLookupByLibrary.simpleMessage(
      "Select an application first",
    ),
    "appFlowEgressSubtitleFor": m2,
    "appFlowEgressTitle": MessageLookupByLibrary.simpleMessage("Mihomo Egress"),
    "appFlowErrExcludedBinary": MessageLookupByLibrary.simpleMessage(
      "QuanClash and Mihomo binaries cannot be added to AppFlow.",
    ),
    "appFlowErrFileNotFound": MessageLookupByLibrary.simpleMessage(
      "Executable file was not found.",
    ),
    "appFlowErrUnsupportedArch": m3,
    "appFlowFilterAll": MessageLookupByLibrary.simpleMessage("All"),
    "appFlowFilterGroups": MessageLookupByLibrary.simpleMessage("Groups"),
    "appFlowFilterNodes": MessageLookupByLibrary.simpleMessage("Nodes"),
    "appFlowGroupSection": MessageLookupByLibrary.simpleMessage("Proxy Groups"),
    "appFlowHintDirect": MessageLookupByLibrary.simpleMessage(
      "DIRECT: New TCP & UDP connections from this app and its managed children connect directly.",
    ),
    "appFlowHintPendingChange": m4,
    "appFlowHintReject": MessageLookupByLibrary.simpleMessage(
      "REJECT: New TCP & UDP connections from this app and its managed children are rejected by Mihomo.",
    ),
    "appFlowHintTargetMissing": m5,
    "appFlowKindGroup": MessageLookupByLibrary.simpleMessage("Group"),
    "appFlowKindNode": MessageLookupByLibrary.simpleMessage("Node"),
    "appFlowMetricChildrenOnly": MessageLookupByLibrary.simpleMessage(
      "Children active",
    ),
    "appFlowMetricCleaned": MessageLookupByLibrary.simpleMessage(
      "Tree cleaned",
    ),
    "appFlowMetricNoDirect": MessageLookupByLibrary.simpleMessage(
      "No direct fallback",
    ),
    "appFlowMetricPid": m6,
    "appFlowMetricProcs": m7,
    "appFlowMetricProxied": m8,
    "appFlowMetricUncovered": m9,
    "appFlowMsgActive": m10,
    "appFlowMsgFailed": m11,
    "appFlowMsgPartial": m12,
    "appFlowMsgReady": MessageLookupByLibrary.simpleMessage(
      "Ready. Click Start to launch this app with the selected egress.",
    ),
    "appFlowMsgSelectEgress": m13,
    "appFlowMsgStarting": m14,
    "appFlowMsgStopping": MessageLookupByLibrary.simpleMessage(
      "Stopping forwarding and closing the launched app and its managed child tree.",
    ),
    "appFlowNextRunChange": m15,
    "appFlowNoAppsHint": MessageLookupByLibrary.simpleMessage(
      "Click \"Add App\" to pick an installed x64 app or browse for an .exe",
    ),
    "appFlowNoAppsTitle": MessageLookupByLibrary.simpleMessage(
      "No applications added yet",
    ),
    "appFlowNoDiscoveredApps": MessageLookupByLibrary.simpleMessage(
      "No launchable x64 apps found automatically. Use \"Browse .exe\".",
    ),
    "appFlowNoMatchingApps": MessageLookupByLibrary.simpleMessage(
      "No matching applications",
    ),
    "appFlowNodeSection": MessageLookupByLibrary.simpleMessage("Nodes"),
    "appFlowPathCopied": MessageLookupByLibrary.simpleMessage("Path copied"),
    "appFlowRemoveApp": MessageLookupByLibrary.simpleMessage("Remove"),
    "appFlowRunningCount": m16,
    "appFlowScanInstalled": MessageLookupByLibrary.simpleMessage(
      "Installed Windows x64 apps",
    ),
    "appFlowScanningApps": MessageLookupByLibrary.simpleMessage(
      "Scanning installed applications...",
    ),
    "appFlowScopeDisclaimer": MessageLookupByLibrary.simpleMessage(
      "Any child process that cannot be enrolled is surfaced immediately; stopping closes only the app and child tree launched by AppFlow.",
    ),
    "appFlowScopeHint": MessageLookupByLibrary.simpleMessage(
      "Routes TCP, UDP/QUIC, and DNS for launched apps and their child processes, independent of System Proxy and TUN.",
    ),
    "appFlowScopeSupported1": MessageLookupByLibrary.simpleMessage(
      "Windows x64 apps and their full descendant process tree launched via AppFlow",
    ),
    "appFlowScopeSupported2": MessageLookupByLibrary.simpleMessage(
      "New TCP, UDP/QUIC connections, and Fake-IP DNS resolution share the same Mihomo egress",
    ),
    "appFlowScopeSupported3": MessageLookupByLibrary.simpleMessage(
      "Multiple apps can run concurrently with separate egresses, independent of System Proxy and TUN",
    ),
    "appFlowScopeSupportedTitle": MessageLookupByLibrary.simpleMessage(
      "Included",
    ),
    "appFlowScopeToggle": MessageLookupByLibrary.simpleMessage("How it works"),
    "appFlowScopeUnsupported1": MessageLookupByLibrary.simpleMessage(
      "UDP/QUIC requires UDP support on the chosen upstream node; ICMP / raw sockets are not proxied",
    ),
    "appFlowScopeUnsupported2": MessageLookupByLibrary.simpleMessage(
      "Applies to process trees launched from AppFlow without affecting already-running instances",
    ),
    "appFlowScopeUnsupported3": MessageLookupByLibrary.simpleMessage(
      "Elevated, protected, and x86 / ARM64 processes are not currently supported",
    ),
    "appFlowScopeUnsupported4": MessageLookupByLibrary.simpleMessage(
      "Non-Winsock or kernel-level network paths are outside user-mode app routing",
    ),
    "appFlowScopeUnsupportedTitle": MessageLookupByLibrary.simpleMessage(
      "Notes & boundaries",
    ),
    "appFlowSearchApps": MessageLookupByLibrary.simpleMessage(
      "Search app or path",
    ),
    "appFlowSearchEgress": MessageLookupByLibrary.simpleMessage(
      "Search node or proxy group",
    ),
    "appFlowSelectEgressPrompt": MessageLookupByLibrary.simpleMessage(
      "Choose a Mihomo node or proxy group on the right",
    ),
    "appFlowStatusActive": MessageLookupByLibrary.simpleMessage("Running"),
    "appFlowStatusFailed": MessageLookupByLibrary.simpleMessage("Failed"),
    "appFlowStatusPartial": MessageLookupByLibrary.simpleMessage("Partial"),
    "appFlowStatusStarting": MessageLookupByLibrary.simpleMessage("Starting"),
    "appFlowStatusStopped": MessageLookupByLibrary.simpleMessage("Stopped"),
    "appFlowStatusStopping": MessageLookupByLibrary.simpleMessage("Stopping"),
    "appFlowStopAll": MessageLookupByLibrary.simpleMessage("Stop All"),
    "appFlowStopAllConfirmBody": m17,
    "appFlowStopConfirmAction": MessageLookupByLibrary.simpleMessage("Stop"),
    "appFlowStopConfirmBody": m18,
    "appFlowStopConfirmNote": MessageLookupByLibrary.simpleMessage(
      "Only processes launched and owned by AppFlow will be closed; unrelated instances are unaffected.",
    ),
    "appFlowStopConfirmTitle": MessageLookupByLibrary.simpleMessage(
      "Stop AppFlow",
    ),
    "appFlowSubtitle": MessageLookupByLibrary.simpleMessage(
      "Choose a Mihomo egress for each application.",
    ),
    "appFlowSysProxyOff": MessageLookupByLibrary.simpleMessage(
      "System Proxy Off",
    ),
    "appFlowSysProxyOn": MessageLookupByLibrary.simpleMessage(
      "System Proxy On",
    ),
    "appFlowTunOff": MessageLookupByLibrary.simpleMessage("TUN Off"),
    "appFlowTunOn": MessageLookupByLibrary.simpleMessage("TUN On"),
    "appFlowUnsetEgress": MessageLookupByLibrary.simpleMessage("No egress"),
    "appFlowViewDetails": MessageLookupByLibrary.simpleMessage("View details"),
    "appearance": MessageLookupByLibrary.simpleMessage("Appearance"),
    "appendSystemDns": MessageLookupByLibrary.simpleMessage(
      "Append System DNS",
    ),
    "appendSystemDnsTip": MessageLookupByLibrary.simpleMessage(
      "Forcefully append system DNS to the configuration",
    ),
    "application": MessageLookupByLibrary.simpleMessage("Application"),
    "applicationDesc": MessageLookupByLibrary.simpleMessage(
      "Modify application related settings",
    ),
    "authorized": MessageLookupByLibrary.simpleMessage("Authorized"),
    "auto": MessageLookupByLibrary.simpleMessage("Auto"),
    "autoCheckUpdate": MessageLookupByLibrary.simpleMessage(
      "Auto check updates",
    ),
    "autoCheckUpdateDesc": MessageLookupByLibrary.simpleMessage(
      "Auto check for updates when the app starts",
    ),
    "autoCloseConnections": MessageLookupByLibrary.simpleMessage(
      "Auto close connections",
    ),
    "autoCloseConnectionsDesc": MessageLookupByLibrary.simpleMessage(
      "Auto close connections after change node",
    ),
    "autoLaunch": MessageLookupByLibrary.simpleMessage("Auto launch"),
    "autoLaunchDesc": MessageLookupByLibrary.simpleMessage(
      "Follow the system self startup",
    ),
    "autoRun": MessageLookupByLibrary.simpleMessage("AutoRun"),
    "autoRunDesc": MessageLookupByLibrary.simpleMessage(
      "Auto run when the application is opened",
    ),
    "autoScroll": MessageLookupByLibrary.simpleMessage("Auto scroll"),
    "autoSetSystemDns": MessageLookupByLibrary.simpleMessage(
      "Auto set system DNS",
    ),
    "autoSetSystemDnsDesc": MessageLookupByLibrary.simpleMessage(
      "Pin DNS queries to the current proxy to keep them off your local ISP. Falls back to compatible mode when the node cannot be statically verified.",
    ),
    "autoSpeedTest": MessageLookupByLibrary.simpleMessage("Auto speed test"),
    "autoSpeedTestDesc": MessageLookupByLibrary.simpleMessage(
      "Tests on startup and after switching nodes; uses significant data",
    ),
    "autoUpdate": MessageLookupByLibrary.simpleMessage("Auto update"),
    "autoUpdateInterval": MessageLookupByLibrary.simpleMessage(
      "Auto update interval (minutes)",
    ),
    "backup": MessageLookupByLibrary.simpleMessage("Backup"),
    "backupAndRestore": MessageLookupByLibrary.simpleMessage(
      "Backup and Restore",
    ),
    "backupAndRestoreDesc": MessageLookupByLibrary.simpleMessage(
      "Sync data via WebDAV or files",
    ),
    "backupSuccess": MessageLookupByLibrary.simpleMessage("Backup success"),
    "basicConfig": MessageLookupByLibrary.simpleMessage("Basic configuration"),
    "basicConfigDesc": MessageLookupByLibrary.simpleMessage(
      "Modify the basic configuration globally",
    ),
    "basicInfo": MessageLookupByLibrary.simpleMessage("Basic info"),
    "basicStrategy": MessageLookupByLibrary.simpleMessage("Basic strategy"),
    "batteryOptimizationDesc": MessageLookupByLibrary.simpleMessage(
      "To ensure background operation, please disable battery optimization for this app. Tap to go to settings.",
    ),
    "batteryOptimizationStatusTip": MessageLookupByLibrary.simpleMessage(
      "Affected by the system, this status may not always be accurate.",
    ),
    "behavior": MessageLookupByLibrary.simpleMessage("Behavior"),
    "bind": MessageLookupByLibrary.simpleMessage("Bind"),
    "blacklistMode": MessageLookupByLibrary.simpleMessage("Blacklist mode"),
    "bypassDomain": MessageLookupByLibrary.simpleMessage("Bypass domain"),
    "bypassDomainDesc": MessageLookupByLibrary.simpleMessage(
      "Only takes effect when the system proxy is enabled",
    ),
    "cacheCorrupt": MessageLookupByLibrary.simpleMessage(
      "The cache is corrupt. Do you want to clear it?",
    ),
    "cancel": MessageLookupByLibrary.simpleMessage("Cancel"),
    "cancelSelectAll": MessageLookupByLibrary.simpleMessage(
      "Cancel select all",
    ),
    "checkUpdate": MessageLookupByLibrary.simpleMessage("Check for updates"),
    "checkUpdateError": MessageLookupByLibrary.simpleMessage(
      "The current application is already the latest version",
    ),
    "clearData": MessageLookupByLibrary.simpleMessage("Clear Data"),
    "clipboardExport": MessageLookupByLibrary.simpleMessage("Export clipboard"),
    "clipboardImport": MessageLookupByLibrary.simpleMessage("Clipboard import"),
    "closeAllConnections": MessageLookupByLibrary.simpleMessage(
      "Close all connections",
    ),
    "color": MessageLookupByLibrary.simpleMessage("Color"),
    "colorSchemes": MessageLookupByLibrary.simpleMessage("Color schemes"),
    "columns": MessageLookupByLibrary.simpleMessage("Columns"),
    "compatible": MessageLookupByLibrary.simpleMessage("Compatibility mode"),
    "configDataDetected": MessageLookupByLibrary.simpleMessage(
      "Data detected in configuration",
    ),
    "confirm": MessageLookupByLibrary.simpleMessage("Confirm"),
    "confirmClearAllData": MessageLookupByLibrary.simpleMessage(
      "Are you sure you want to clear all data?",
    ),
    "confirmDeleteProxyGroup": MessageLookupByLibrary.simpleMessage(
      "Are you sure you want to delete the current proxy group?",
    ),
    "confirmExitWindow": MessageLookupByLibrary.simpleMessage(
      "Are you sure you want to exit the current window?",
    ),
    "confirmForceCrashCore": MessageLookupByLibrary.simpleMessage(
      "Are you sure you want to force crash the core?",
    ),
    "confirmOverwriteTip": MessageLookupByLibrary.simpleMessage(
      "Existing data will be overwritten after confirmation",
    ),
    "connected": MessageLookupByLibrary.simpleMessage("Connected"),
    "connecting": MessageLookupByLibrary.simpleMessage("Connecting..."),
    "connection": MessageLookupByLibrary.simpleMessage("Connection"),
    "connections": MessageLookupByLibrary.simpleMessage("Connections"),
    "connectionsDesc": MessageLookupByLibrary.simpleMessage(
      "View current connections data",
    ),
    "connectivity": MessageLookupByLibrary.simpleMessage("Connectivity："),
    "content": MessageLookupByLibrary.simpleMessage("Content"),
    "contentNotEmpty": MessageLookupByLibrary.simpleMessage(
      "Content cannot be empty",
    ),
    "contentScheme": MessageLookupByLibrary.simpleMessage("Content"),
    "controlGlobalAddedRules": MessageLookupByLibrary.simpleMessage(
      "Control global added rules",
    ),
    "copy": MessageLookupByLibrary.simpleMessage("Copy"),
    "copyEnvVar": MessageLookupByLibrary.simpleMessage(
      "Copying environment variables",
    ),
    "copyInfo": MessageLookupByLibrary.simpleMessage("Copy info"),
    "copyLink": MessageLookupByLibrary.simpleMessage("Copy link"),
    "copySuccess": MessageLookupByLibrary.simpleMessage("Copy success"),
    "core": MessageLookupByLibrary.simpleMessage("Core"),
    "coreStatus": MessageLookupByLibrary.simpleMessage("Core status"),
    "country": MessageLookupByLibrary.simpleMessage("Country"),
    "crashTest": MessageLookupByLibrary.simpleMessage("Crash test"),
    "crashlytics": MessageLookupByLibrary.simpleMessage("Crash Analysis"),
    "crashlyticsTip": MessageLookupByLibrary.simpleMessage(
      "When enabled, automatically uploads crash logs without sensitive information when the app crashes",
    ),
    "create": MessageLookupByLibrary.simpleMessage("Create"),
    "createProfile": MessageLookupByLibrary.simpleMessage("Create Profile"),
    "creationTime": MessageLookupByLibrary.simpleMessage("Creation time"),
    "custom": MessageLookupByLibrary.simpleMessage("Custom"),
    "cut": MessageLookupByLibrary.simpleMessage("Cut"),
    "dark": MessageLookupByLibrary.simpleMessage("Dark"),
    "dashboard": MessageLookupByLibrary.simpleMessage("Dashboard"),
    "dashboardAvailableNodes": MessageLookupByLibrary.simpleMessage(
      "Available nodes",
    ),
    "dashboardCoverage": MessageLookupByLibrary.simpleMessage("Coverage"),
    "dashboardCurrentNode": MessageLookupByLibrary.simpleMessage(
      "Current node",
    ),
    "dashboardNodeSpeed": MessageLookupByLibrary.simpleMessage("Node speed"),
    "data": MessageLookupByLibrary.simpleMessage("Data"),
    "dataChangedSave": MessageLookupByLibrary.simpleMessage(
      "Data changes detected, do you want to save?",
    ),
    "dataCollectionContent": MessageLookupByLibrary.simpleMessage(
      "This app uses Firebase Crashlytics to collect crash information to improve app stability.\nThe collected data includes device information and crash details, but does not contain personal sensitive data.\nYou can disable this feature in settings.",
    ),
    "dataCollectionTip": MessageLookupByLibrary.simpleMessage(
      "Data Collection Notice",
    ),
    "daysAgo": m19,
    "defaultNameserver": MessageLookupByLibrary.simpleMessage(
      "Default nameserver",
    ),
    "defaultNameserverDesc": MessageLookupByLibrary.simpleMessage(
      "For resolving DNS server",
    ),
    "defaultText": MessageLookupByLibrary.simpleMessage("Default"),
    "delay": MessageLookupByLibrary.simpleMessage("Delay"),
    "delayTest": MessageLookupByLibrary.simpleMessage("Delay Test"),
    "delete": MessageLookupByLibrary.simpleMessage("Delete"),
    "deleteMultipTip": m20,
    "deleteTip": m21,
    "desc": MessageLookupByLibrary.simpleMessage(
      "A multi-platform proxy client based on ClashMeta, simple and easy to use, open-source and ad-free.",
    ),
    "destination": MessageLookupByLibrary.simpleMessage("Destination"),
    "destinationGeoIP": MessageLookupByLibrary.simpleMessage(
      "Destination GeoIP",
    ),
    "destinationIPASN": MessageLookupByLibrary.simpleMessage(
      "Destination IPASN",
    ),
    "details": m22,
    "detectionTip": MessageLookupByLibrary.simpleMessage(
      "This is the round-trip time to the third-party IP API, not the proxy node delay. The proxy-page delay test measures the selected node against the configured test URL and is authoritative for node speed.",
    ),
    "developerMode": MessageLookupByLibrary.simpleMessage("Developer mode"),
    "developerModeEnableTip": MessageLookupByLibrary.simpleMessage(
      "Developer mode is enabled.",
    ),
    "diagnostics": MessageLookupByLibrary.simpleMessage("Diagnostics"),
    "direct": MessageLookupByLibrary.simpleMessage("Direct"),
    "disableUDP": MessageLookupByLibrary.simpleMessage("Disable UDP"),
    "disclaimer": MessageLookupByLibrary.simpleMessage("Disclaimer"),
    "disclaimerDesc": MessageLookupByLibrary.simpleMessage(
      "This software is only used for non-commercial purposes such as learning exchanges and scientific research. It is strictly prohibited to use this software for commercial purposes. Any commercial activity, if any, has nothing to do with this software.",
    ),
    "disconnected": MessageLookupByLibrary.simpleMessage("Disconnected"),
    "discoverNewVersion": MessageLookupByLibrary.simpleMessage(
      "Discover the new version",
    ),
    "dnsAutoLeakProtectionActive": MessageLookupByLibrary.simpleMessage(
      "Auto leak protection is on: DNS queries are pinned to the current node.",
    ),
    "dnsDesc": MessageLookupByLibrary.simpleMessage(
      "Update DNS related settings",
    ),
    "dnsDiagnosticBootstrap": MessageLookupByLibrary.simpleMessage(
      "Bootstrap: resolver / proxy hostnames",
    ),
    "dnsDiagnosticDedicated": MessageLookupByLibrary.simpleMessage(
      "Dedicated resolvers",
    ),
    "dnsDiagnosticDescription": MessageLookupByLibrary.simpleMessage(
      "Inspect the configuration currently installed in the core; no DNS probes",
    ),
    "dnsDiagnosticDirect": MessageLookupByLibrary.simpleMessage(
      "Direct-traffic queries",
    ),
    "dnsDiagnosticDisabled": MessageLookupByLibrary.simpleMessage(
      "Core DNS is disabled",
    ),
    "dnsDiagnosticInactive": MessageLookupByLibrary.simpleMessage(
      "Core not ready",
    ),
    "dnsDiagnosticInactiveHint": MessageLookupByLibrary.simpleMessage(
      "Connect and initialize the core before reading its DNS configuration.",
    ),
    "dnsDiagnosticInheritance": MessageLookupByLibrary.simpleMessage(
      "Resolver inheritance",
    ),
    "dnsDiagnosticInheritsMain": MessageLookupByLibrary.simpleMessage(
      "Inherits ordinary resolvers",
    ),
    "dnsDiagnosticLimitations": MessageLookupByLibrary.simpleMessage(
      "Shows the active core configuration, not pending settings. Routes are configured paths, not captured packets. Proxy groups may choose DIRECT. Application-owned DoH/DoT and traffic outside TUN need separate testing. DNS privacy is separate from IP reputation.",
    ),
    "dnsDiagnosticNoEndpoint": MessageLookupByLibrary.simpleMessage(
      "No network endpoint",
    ),
    "dnsDiagnosticNoWarnings": MessageLookupByLibrary.simpleMessage(
      "No warning codes returned; this does not prove the absence of leaks.",
    ),
    "dnsDiagnosticNotConfigured": MessageLookupByLibrary.simpleMessage(
      "No active DNS configuration",
    ),
    "dnsDiagnosticOrdinary": MessageLookupByLibrary.simpleMessage(
      "Ordinary queries: main / fallback / policy",
    ),
    "dnsDiagnosticPathBlocked": MessageLookupByLibrary.simpleMessage(
      "Blocked by configured target",
    ),
    "dnsDiagnosticPathDhcp": MessageLookupByLibrary.simpleMessage(
      "Resolver obtained through DHCP",
    ),
    "dnsDiagnosticPathDirect": MessageLookupByLibrary.simpleMessage(
      "Direct path",
    ),
    "dnsDiagnosticPathInterface": MessageLookupByLibrary.simpleMessage(
      "Interface-bound direct path",
    ),
    "dnsDiagnosticPathOverlay": MessageLookupByLibrary.simpleMessage(
      "Overlay resolver; not verified proxy-only",
    ),
    "dnsDiagnosticPathProxy": MessageLookupByLibrary.simpleMessage(
      "Configured proxy path; not empirically verified",
    ),
    "dnsDiagnosticPathRules": MessageLookupByLibrary.simpleMessage(
      "Rules-routed; may select DIRECT",
    ),
    "dnsDiagnosticPathSynthetic": MessageLookupByLibrary.simpleMessage(
      "Synthetic DNS response",
    ),
    "dnsDiagnosticPathSystem": MessageLookupByLibrary.simpleMessage(
      "Host system resolver",
    ),
    "dnsDiagnosticReadAt": m23,
    "dnsDiagnosticReady": MessageLookupByLibrary.simpleMessage(
      "Active configuration read",
    ),
    "dnsDiagnosticRefresh": MessageLookupByLibrary.simpleMessage(
      "Refresh snapshot",
    ),
    "dnsDiagnosticRetryHint": MessageLookupByLibrary.simpleMessage(
      "No current result. Refresh to retry; an older core may not support this action.",
    ),
    "dnsDiagnosticScope": MessageLookupByLibrary.simpleMessage(
      "Configuration snapshot, not a DNS leak verdict",
    ),
    "dnsDiagnosticTarget": m24,
    "dnsDiagnosticTitle": MessageLookupByLibrary.simpleMessage(
      "Active DNS paths",
    ),
    "dnsDiagnosticUnavailable": MessageLookupByLibrary.simpleMessage(
      "DNS diagnostic unavailable",
    ),
    "dnsDiagnosticWarningBootstrap": MessageLookupByLibrary.simpleMessage(
      "Bootstrap DNS can query directly. Review the explicit bootstrap endpoints.",
    ),
    "dnsDiagnosticWarningDirect": MessageLookupByLibrary.simpleMessage(
      "An ordinary or direct-traffic resolver can query directly.",
    ),
    "dnsDiagnosticWarningHost": MessageLookupByLibrary.simpleMessage(
      "System or DHCP resolver path is present.",
    ),
    "dnsDiagnosticWarningProxy": MessageLookupByLibrary.simpleMessage(
      "A proxy or overlay is configured, but its actual egress has not been verified.",
    ),
    "dnsDiagnosticWarningRules": MessageLookupByLibrary.simpleMessage(
      "DNS rules may select DIRECT; respecting rules is not proxy-only.",
    ),
    "dnsDiagnosticWarningUnknown": MessageLookupByLibrary.simpleMessage(
      "An unknown or unverified path requires further inspection.",
    ),
    "dnsDiagnosticWarnings": MessageLookupByLibrary.simpleMessage(
      "Path warnings and limitations",
    ),
    "dnsHijacking": MessageLookupByLibrary.simpleMessage("DNS hijacking"),
    "dnsMode": MessageLookupByLibrary.simpleMessage("DNS mode"),
    "dnsProxyTarget": MessageLookupByLibrary.simpleMessage("DNS proxy target"),
    "dnsProxyTargetDesc": MessageLookupByLibrary.simpleMessage(
      "Use an existing static proxy or group without DIRECT, provider auto-inclusion or filtering. Ordinary and direct-traffic DNS use this target.",
    ),
    "dnsSafetyInvalidConfig": m25,
    "dnsSafetyMode": MessageLookupByLibrary.simpleMessage("DNS safety mode"),
    "dnsSafetyModeCompatible": MessageLookupByLibrary.simpleMessage(
      "Compatible",
    ),
    "dnsSafetyModeCustom": MessageLookupByLibrary.simpleMessage("Custom"),
    "dnsSafetyModeDesc": MessageLookupByLibrary.simpleMessage(
      "Proxy-only requires a static all-proxy target and explicit IP-address bootstrap resolvers. Bootstrap is direct; this is not a DNS leak test.",
    ),
    "dnsSafetyModeProxyOnly": MessageLookupByLibrary.simpleMessage(
      "Proxy only",
    ),
    "doYouWantToPass": MessageLookupByLibrary.simpleMessage(
      "Do you want to pass",
    ),
    "domain": MessageLookupByLibrary.simpleMessage("Domain"),
    "download": MessageLookupByLibrary.simpleMessage("Download"),
    "downloadSpeed": MessageLookupByLibrary.simpleMessage("Download speed"),
    "edit": MessageLookupByLibrary.simpleMessage("Edit"),
    "editGlobalRules": MessageLookupByLibrary.simpleMessage(
      "Edit global rules",
    ),
    "editProxy": MessageLookupByLibrary.simpleMessage("Edit proxy"),
    "editProxyGroup": MessageLookupByLibrary.simpleMessage("Edit proxy group"),
    "editRule": MessageLookupByLibrary.simpleMessage("Edit rule"),
    "editSsid": MessageLookupByLibrary.simpleMessage("Edit SSID"),
    "emptyTip": m26,
    "en": MessageLookupByLibrary.simpleMessage("English"),
    "entries": MessageLookupByLibrary.simpleMessage(" entries"),
    "entriesCount": m27,
    "exclude": MessageLookupByLibrary.simpleMessage("Hidden from recent tasks"),
    "excludeDesc": MessageLookupByLibrary.simpleMessage(
      "When the app is in the background, the app is hidden from the recent task",
    ),
    "excludeProxyFilter": MessageLookupByLibrary.simpleMessage(
      "Exclude proxy filter",
    ),
    "excludeSsids": MessageLookupByLibrary.simpleMessage("Exclude SSIDs"),
    "excludeSsidsDesc": MessageLookupByLibrary.simpleMessage(
      "When connected to an excluded SSID Wi-Fi, the app running state will be automatically switched.",
    ),
    "excludeType": MessageLookupByLibrary.simpleMessage("Exclude type"),
    "existsTip": m28,
    "exit": MessageLookupByLibrary.simpleMessage("Exit"),
    "expand": MessageLookupByLibrary.simpleMessage("Standard"),
    "expectedStatus": MessageLookupByLibrary.simpleMessage("Expected status"),
    "exportFile": MessageLookupByLibrary.simpleMessage("Export file"),
    "exportLogs": MessageLookupByLibrary.simpleMessage("Export logs"),
    "exportSuccess": MessageLookupByLibrary.simpleMessage("Export Success"),
    "expressiveScheme": MessageLookupByLibrary.simpleMessage("Expressive"),
    "externalController": MessageLookupByLibrary.simpleMessage(
      "ExternalController",
    ),
    "externalControllerDesc": MessageLookupByLibrary.simpleMessage(
      "Once enabled, the Clash kernel can be controlled on port 9090",
    ),
    "externalFetch": MessageLookupByLibrary.simpleMessage("External fetch"),
    "externalLink": MessageLookupByLibrary.simpleMessage("External link"),
    "fakeipFilter": MessageLookupByLibrary.simpleMessage("Fakeip filter"),
    "fakeipRange": MessageLookupByLibrary.simpleMessage("Fakeip range"),
    "fallback": MessageLookupByLibrary.simpleMessage("Fallback"),
    "fallbackDesc": MessageLookupByLibrary.simpleMessage(
      "Generally use offshore DNS",
    ),
    "fallbackFilter": MessageLookupByLibrary.simpleMessage("Fallback filter"),
    "feedback": MessageLookupByLibrary.simpleMessage("Feedback"),
    "fidelityScheme": MessageLookupByLibrary.simpleMessage("Fidelity"),
    "file": MessageLookupByLibrary.simpleMessage("File"),
    "fileDesc": MessageLookupByLibrary.simpleMessage("Directly upload profile"),
    "fileIsUpdate": MessageLookupByLibrary.simpleMessage(
      "The file has been modified. Do you want to save the changes?",
    ),
    "findProcessMode": MessageLookupByLibrary.simpleMessage("Find process"),
    "findProcessModeDesc": MessageLookupByLibrary.simpleMessage(
      "There is a certain performance loss after opening",
    ),
    "fontFamily": MessageLookupByLibrary.simpleMessage("FontFamily"),
    "forceRestartCoreTip": MessageLookupByLibrary.simpleMessage(
      "Are you sure you want to force restart the core?",
    ),
    "fruitSaladScheme": MessageLookupByLibrary.simpleMessage("FruitSalad"),
    "general": MessageLookupByLibrary.simpleMessage("General"),
    "geoAutoUpdate": MessageLookupByLibrary.simpleMessage("Auto Update"),
    "geoAutoUpdateInterval": MessageLookupByLibrary.simpleMessage(
      "Auto Update Interval",
    ),
    "geoAutoUpdateIntervalTip": MessageLookupByLibrary.simpleMessage(
      "Auto update interval must be greater than 0",
    ),
    "geoOptions": MessageLookupByLibrary.simpleMessage("Geo Options"),
    "geoResources": MessageLookupByLibrary.simpleMessage("Geo Resources"),
    "geoSkipped": m29,
    "geoUpdated": m30,
    "geoUpdating": m31,
    "geodataLoader": MessageLookupByLibrary.simpleMessage(
      "Geo Low Memory Mode",
    ),
    "geodataLoaderDesc": MessageLookupByLibrary.simpleMessage(
      "Enabling will use the Geo low memory loader",
    ),
    "geoipCode": MessageLookupByLibrary.simpleMessage("Geoip code"),
    "global": MessageLookupByLibrary.simpleMessage("Global"),
    "go": MessageLookupByLibrary.simpleMessage("Go"),
    "goDownload": MessageLookupByLibrary.simpleMessage("Go to download"),
    "goToConfigureScript": MessageLookupByLibrary.simpleMessage(
      "Go to configure script",
    ),
    "hasCacheChange": MessageLookupByLibrary.simpleMessage(
      "Do you want to cache the changes?",
    ),
    "hideFromList": MessageLookupByLibrary.simpleMessage("Hide from list"),
    "host": MessageLookupByLibrary.simpleMessage("Host"),
    "hostsDesc": MessageLookupByLibrary.simpleMessage("Add Hosts"),
    "hotkeyConflict": MessageLookupByLibrary.simpleMessage("Hotkey conflict"),
    "hotkeyManagement": MessageLookupByLibrary.simpleMessage(
      "Hotkey Management",
    ),
    "hotkeyManagementDesc": MessageLookupByLibrary.simpleMessage(
      "Use keyboard to control applications",
    ),
    "hours": MessageLookupByLibrary.simpleMessage("hours"),
    "hoursAgo": m32,
    "hoursCount": m33,
    "icon": MessageLookupByLibrary.simpleMessage("Icon"),
    "iconRecords": MessageLookupByLibrary.simpleMessage("Icon records"),
    "iconStyle": MessageLookupByLibrary.simpleMessage("Icon style"),
    "iconUrl": MessageLookupByLibrary.simpleMessage("Icon URL"),
    "ignoreBatteryOptimization": MessageLookupByLibrary.simpleMessage(
      "Ignore Battery Optimization",
    ),
    "import": MessageLookupByLibrary.simpleMessage("Import"),
    "importFile": MessageLookupByLibrary.simpleMessage("Import from file"),
    "importFromURL": MessageLookupByLibrary.simpleMessage("Import from URL"),
    "importUrl": MessageLookupByLibrary.simpleMessage("Import from URL"),
    "includeAllProxies": MessageLookupByLibrary.simpleMessage(
      "Include all proxies",
    ),
    "includeAllProxiesTip": MessageLookupByLibrary.simpleMessage(
      "Import all proxies not containing proxy groups, additional proxy groups can be added below",
    ),
    "includeAllProxyProviders": MessageLookupByLibrary.simpleMessage(
      "Include all proxy providers",
    ),
    "includeAllProxyProvidersTip": MessageLookupByLibrary.simpleMessage(
      "When enabled, it will override the imported proxy providers",
    ),
    "infiniteTime": MessageLookupByLibrary.simpleMessage("Long term effective"),
    "init": MessageLookupByLibrary.simpleMessage("Init"),
    "inputCorrectHotkey": MessageLookupByLibrary.simpleMessage(
      "Please enter the correct hotkey",
    ),
    "inputProxyGroupName": MessageLookupByLibrary.simpleMessage(
      "Input proxy group name",
    ),
    "inputRuleContent": MessageLookupByLibrary.simpleMessage(
      "Input rule content",
    ),
    "intelligentSelected": MessageLookupByLibrary.simpleMessage(
      "Intelligent selection",
    ),
    "internet": MessageLookupByLibrary.simpleMessage("Internet"),
    "interval": MessageLookupByLibrary.simpleMessage("Interval"),
    "intranetIP": MessageLookupByLibrary.simpleMessage("Intranet IP"),
    "invalidBackupFile": MessageLookupByLibrary.simpleMessage(
      "Invalid backup file",
    ),
    "invalidPolicy": m34,
    "invalidProxy": m35,
    "invalidProxyProvider": m36,
    "invalidSubRule": m37,
    "ipApiLatency": MessageLookupByLibrary.simpleMessage("IP API latency"),
    "ipcidr": MessageLookupByLibrary.simpleMessage("Ipcidr"),
    "ipv6Desc": MessageLookupByLibrary.simpleMessage(
      "When turned on it will be able to receive IPv6 traffic",
    ),
    "ipv6InboundDesc": MessageLookupByLibrary.simpleMessage(
      "Allow IPv6 inbound",
    ),
    "ja": MessageLookupByLibrary.simpleMessage("Japanese"),
    "justNow": MessageLookupByLibrary.simpleMessage("Just now"),
    "keepAliveIntervalDesc": MessageLookupByLibrary.simpleMessage(
      "Tcp keep alive interval",
    ),
    "key": MessageLookupByLibrary.simpleMessage("Key"),
    "language": MessageLookupByLibrary.simpleMessage("Language"),
    "layout": MessageLookupByLibrary.simpleMessage("Layout"),
    "licenses": MessageLookupByLibrary.simpleMessage("Licenses"),
    "light": MessageLookupByLibrary.simpleMessage("Light"),
    "links": MessageLookupByLibrary.simpleMessage("Links"),
    "list": MessageLookupByLibrary.simpleMessage("List"),
    "listen": MessageLookupByLibrary.simpleMessage("Listen"),
    "loadTest": MessageLookupByLibrary.simpleMessage("Load test"),
    "loading": MessageLookupByLibrary.simpleMessage("Loading..."),
    "local": MessageLookupByLibrary.simpleMessage("Local"),
    "localBackupDesc": MessageLookupByLibrary.simpleMessage(
      "Backup local data to local",
    ),
    "locationPermission": MessageLookupByLibrary.simpleMessage(
      "Location Permission",
    ),
    "locationPermissionDeniedMessage": MessageLookupByLibrary.simpleMessage(
      "Location permission was denied, so the current Wi-Fi name cannot be obtained. Please open location permission manually in system settings.",
    ),
    "locationPermissionDesc": MessageLookupByLibrary.simpleMessage(
      "According to system requirements, obtaining the Wi-Fi name requires you to grant location permission.",
    ),
    "locationPermissionGuide": m38,
    "locationPermissionRequired": MessageLookupByLibrary.simpleMessage(
      "Location Permission Required",
    ),
    "log": MessageLookupByLibrary.simpleMessage("Log"),
    "logFilterAllApps": MessageLookupByLibrary.simpleMessage("All apps"),
    "logFilterAllLevels": MessageLookupByLibrary.simpleMessage("All levels"),
    "logLevel": MessageLookupByLibrary.simpleMessage("LogLevel"),
    "logTagAll": MessageLookupByLibrary.simpleMessage("All"),
    "logTagApp": MessageLookupByLibrary.simpleMessage("App"),
    "logTagAppFlow": MessageLookupByLibrary.simpleMessage("AppFlow"),
    "logTagCore": MessageLookupByLibrary.simpleMessage("Core"),
    "logcat": MessageLookupByLibrary.simpleMessage("Logcat"),
    "logcatDesc": MessageLookupByLibrary.simpleMessage(
      "Disabling will hide the log entry",
    ),
    "logs": MessageLookupByLibrary.simpleMessage("Logs"),
    "logsDesc": MessageLookupByLibrary.simpleMessage("Log capture records"),
    "logsTest": MessageLookupByLibrary.simpleMessage("Logs test"),
    "loopback": MessageLookupByLibrary.simpleMessage("Loopback unlock tool"),
    "loopbackDesc": MessageLookupByLibrary.simpleMessage(
      "Used for UWP loopback unlocking",
    ),
    "loose": MessageLookupByLibrary.simpleMessage("Loose"),
    "matchSourceIp": MessageLookupByLibrary.simpleMessage("Match source IP"),
    "maxFailedTimes": MessageLookupByLibrary.simpleMessage("Max failed times"),
    "memoryInfo": MessageLookupByLibrary.simpleMessage("Memory info"),
    "messageTest": MessageLookupByLibrary.simpleMessage("Message test"),
    "messageTestTip": MessageLookupByLibrary.simpleMessage(
      "This is a message.",
    ),
    "min": MessageLookupByLibrary.simpleMessage("Min"),
    "minimizeOnExit": MessageLookupByLibrary.simpleMessage("Minimize on exit"),
    "minimizeOnExitDesc": MessageLookupByLibrary.simpleMessage(
      "Modify the default system exit event",
    ),
    "minutesAgo": m39,
    "mixedPort": MessageLookupByLibrary.simpleMessage("Mixed Port"),
    "mode": MessageLookupByLibrary.simpleMessage("Mode"),
    "monochromeScheme": MessageLookupByLibrary.simpleMessage("Monochrome"),
    "monthsAgo": m40,
    "more": MessageLookupByLibrary.simpleMessage("More"),
    "name": MessageLookupByLibrary.simpleMessage("Name"),
    "nameserver": MessageLookupByLibrary.simpleMessage("Nameserver"),
    "nameserverDesc": MessageLookupByLibrary.simpleMessage(
      "For resolving domain",
    ),
    "nameserverPolicy": MessageLookupByLibrary.simpleMessage(
      "Nameserver policy",
    ),
    "nameserverPolicyDesc": MessageLookupByLibrary.simpleMessage(
      "Specify the corresponding nameserver policy",
    ),
    "network": MessageLookupByLibrary.simpleMessage("Network"),
    "networkDesc": MessageLookupByLibrary.simpleMessage(
      "Modify network-related settings",
    ),
    "networkDetection": MessageLookupByLibrary.simpleMessage(
      "Network detection",
    ),
    "networkException": MessageLookupByLibrary.simpleMessage(
      "Network exception, please check your connection and try again",
    ),
    "networkSpeed": MessageLookupByLibrary.simpleMessage("Network speed"),
    "networkType": MessageLookupByLibrary.simpleMessage("Network type"),
    "neutralScheme": MessageLookupByLibrary.simpleMessage("Neutral"),
    "noData": MessageLookupByLibrary.simpleMessage("No data"),
    "noHotKey": MessageLookupByLibrary.simpleMessage("No HotKey"),
    "noInfo": MessageLookupByLibrary.simpleMessage("No info"),
    "noLongerRemind": MessageLookupByLibrary.simpleMessage(
      "Don\'t remind again",
    ),
    "noNetwork": MessageLookupByLibrary.simpleMessage("No network"),
    "noNetworkApp": MessageLookupByLibrary.simpleMessage("No network APP"),
    "noRecords": MessageLookupByLibrary.simpleMessage("No records"),
    "noResolve": MessageLookupByLibrary.simpleMessage("No resolve IP"),
    "noResolveHostname": MessageLookupByLibrary.simpleMessage(
      "No resolve hostname",
    ),
    "nodeCopyLink": MessageLookupByLibrary.simpleMessage("Copy share link"),
    "nodeCopyName": MessageLookupByLibrary.simpleMessage("Copy node name"),
    "nodeCopyYaml": MessageLookupByLibrary.simpleMessage(
      "Copy node config (YAML)",
    ),
    "nodeLinkCopied": MessageLookupByLibrary.simpleMessage("Share link copied"),
    "nodeNameCopied": MessageLookupByLibrary.simpleMessage("Node name copied"),
    "nodePasteEmpty": MessageLookupByLibrary.simpleMessage(
      "Clipboard is empty",
    ),
    "nodePasteImport": MessageLookupByLibrary.simpleMessage(
      "Paste & import node",
    ),
    "nodePasteInvalid": MessageLookupByLibrary.simpleMessage(
      "No valid node link or Clash YAML config found in clipboard",
    ),
    "nodePasteNoProfile": MessageLookupByLibrary.simpleMessage(
      "No active profile to import into",
    ),
    "nodePasteSuccess": MessageLookupByLibrary.simpleMessage(
      "Imported node(s)",
    ),
    "nodeQualityBusy": MessageLookupByLibrary.simpleMessage(
      "Other checks are running. Retry shortly.",
    ),
    "nodeQualityCloudflareScore": MessageLookupByLibrary.simpleMessage(
      "Cloudflare request score",
    ),
    "nodeQualityCloudflareScoreUnavailable": MessageLookupByLibrary.simpleMessage(
      "Unavailable: /cdn-cgi/trace does not return a Bot Score; this app does not estimate or fabricate one.",
    ),
    "nodeQualityConcreteOnly": MessageLookupByLibrary.simpleMessage(
      "Select a concrete node. Mutable or load-balancing groups are not supported.",
    ),
    "nodeQualityCooldown": m41,
    "nodeQualityCustom": MessageLookupByLibrary.simpleMessage("Custom API"),
    "nodeQualityCustomProvider": m42,
    "nodeQualityEdge": MessageLookupByLibrary.simpleMessage("Edge / country"),
    "nodeQualityEgressIp": MessageLookupByLibrary.simpleMessage("Egress IP"),
    "nodeQualityFailed": MessageLookupByLibrary.simpleMessage(
      "Unknown: check unavailable or failed. Retry manually; older cores may not support this feature.",
    ),
    "nodeQualityInactive": MessageLookupByLibrary.simpleMessage(
      "Start and initialize the core before checking.",
    ),
    "nodeQualityIpType": MessageLookupByLibrary.simpleMessage("IP type"),
    "nodeQualityMismatch": MessageLookupByLibrary.simpleMessage(
      "The providers observed different egress IPs. Do not attribute the risk score to the Cloudflare IP.",
    ),
    "nodeQualityNonResidential": MessageLookupByLibrary.simpleMessage(
      "Non-residential (not necessarily a data center)",
    ),
    "nodeQualityNotRequested": MessageLookupByLibrary.simpleMessage(
      "Not requested",
    ),
    "nodeQualityOk": MessageLookupByLibrary.simpleMessage("Probe succeeded"),
    "nodeQualityOptIn": MessageLookupByLibrary.simpleMessage(
      "Include IPPure risk check",
    ),
    "nodeQualityOptInCustom": MessageLookupByLibrary.simpleMessage(
      "Include custom risk check",
    ),
    "nodeQualityPickNode": MessageLookupByLibrary.simpleMessage(
      "Select a concrete proxy on the Proxies page first.",
    ),
    "nodeQualityPrivacy": MessageLookupByLibrary.simpleMessage(
      "Opt-in for this dialog only: IPPure receives the node\'s egress IP and request metadata. No account or proxy credentials are sent by QuanClash. Cloudflare receives its own probe. Nothing runs automatically.",
    ),
    "nodeQualityPrivacyCustom": m43,
    "nodeQualityProbeFootprint": MessageLookupByLibrary.simpleMessage(
      "Each manual check sends one HTTPS request per selected provider: no automatic retries, no shared cookies and no spoofed browser fingerprint. Third parties may still log it; zero impact cannot be guaranteed.",
    ),
    "nodeQualityReasonBusy": MessageLookupByLibrary.simpleMessage(
      "Too many checks are running, try again shortly",
    ),
    "nodeQualityReasonHttpStatus": m44,
    "nodeQualityReasonInactive": MessageLookupByLibrary.simpleMessage(
      "The core is not running",
    ),
    "nodeQualityReasonInvalidEndpoint": MessageLookupByLibrary.simpleMessage(
      "The risk endpoint is invalid, or no egress IP is available",
    ),
    "nodeQualityReasonInvalidResponse": MessageLookupByLibrary.simpleMessage(
      "The response did not contain the expected JSON fields",
    ),
    "nodeQualityReasonRequestFailed": MessageLookupByLibrary.simpleMessage(
      "Request failed: no connection or TLS handshake",
    ),
    "nodeQualityReasonTimeout": MessageLookupByLibrary.simpleMessage(
      "The request timed out",
    ),
    "nodeQualityReasonTooLarge": MessageLookupByLibrary.simpleMessage(
      "The response exceeded the 256 KB limit",
    ),
    "nodeQualityReasonUnavailable": MessageLookupByLibrary.simpleMessage(
      "This node cannot run this check",
    ),
    "nodeQualityResidential": MessageLookupByLibrary.simpleMessage(
      "Residential",
    ),
    "nodeQualityRiskScore": MessageLookupByLibrary.simpleMessage(
      "IP risk score (IPPure)",
    ),
    "nodeQualityRiskScoreCustom": MessageLookupByLibrary.simpleMessage(
      "IP risk score (custom API)",
    ),
    "nodeQualityRun": MessageLookupByLibrary.simpleMessage("Check now"),
    "nodeQualitySampledAt": m45,
    "nodeQualityScope": MessageLookupByLibrary.simpleMessage(
      "Manual HTTPS checks through this node. Cloudflare measures reachability, egress IP and edge TTFB, not IP purity. Adapter DNS/bootstrap may still be direct. DIRECT tests your direct connection.",
    ),
    "nodeQualityScoreScope": MessageLookupByLibrary.simpleMessage(
      "IPPure Beta risk data is advisory, not a purity percentage, a Cloudflare score or a security guarantee. Missing or unverified IPv6 scores remain unknown.",
    ),
    "nodeQualityScoreScopeCustom": MessageLookupByLibrary.simpleMessage(
      "This score comes from the endpoint you configured. QuanClash normalizes trust or reputation values to a risk scale but cannot verify the service\'s accuracy. Missing scores remain unknown.",
    ),
    "nodeQualityStatusFailed": MessageLookupByLibrary.simpleMessage("Failed"),
    "nodeQualityStatusOk": MessageLookupByLibrary.simpleMessage("OK"),
    "nodeQualityStatusTimeout": MessageLookupByLibrary.simpleMessage("Timeout"),
    "nodeQualityStatusUnavailable": MessageLookupByLibrary.simpleMessage(
      "Unavailable",
    ),
    "nodeQualityTimeout": MessageLookupByLibrary.simpleMessage(
      "Unknown: check timed out",
    ),
    "nodeQualityTitle": MessageLookupByLibrary.simpleMessage("Node quality"),
    "nodeShare": MessageLookupByLibrary.simpleMessage("Share node"),
    "nodeShareLink": MessageLookupByLibrary.simpleMessage("Share link"),
    "nodeShareNotAvailable": MessageLookupByLibrary.simpleMessage(
      "Node configuration is unavailable",
    ),
    "nodeShareQrTooLong": MessageLookupByLibrary.simpleMessage(
      "Payload is too long for a QR code; copy the text directly",
    ),
    "nodeShareUnsupportedUri": MessageLookupByLibrary.simpleMessage(
      "This protocol has no standard share URI; showing Clash YAML instead",
    ),
    "nodeShareYaml": MessageLookupByLibrary.simpleMessage("Clash YAML"),
    "nodeTestDelay": MessageLookupByLibrary.simpleMessage("Test latency"),
    "nodeYamlCopied": MessageLookupByLibrary.simpleMessage(
      "Node YAML config copied",
    ),
    "none": MessageLookupByLibrary.simpleMessage("none"),
    "notSelectedTip": MessageLookupByLibrary.simpleMessage(
      "The current proxy group cannot be selected.",
    ),
    "nullProfileDesc": MessageLookupByLibrary.simpleMessage(
      "No profile, Please add a profile",
    ),
    "nullTip": m46,
    "numberTip": m47,
    "onDemand": MessageLookupByLibrary.simpleMessage("On Demand"),
    "onDemandDesc": MessageLookupByLibrary.simpleMessage(
      "Configure the program running state for specific scenarios",
    ),
    "onlyIcon": MessageLookupByLibrary.simpleMessage("Icon"),
    "onlyStatisticsProxy": MessageLookupByLibrary.simpleMessage(
      "Only statistics proxy",
    ),
    "onlyStatisticsProxyDesc": MessageLookupByLibrary.simpleMessage(
      "When turned on, only statistics proxy traffic",
    ),
    "openReleases": MessageLookupByLibrary.simpleMessage("Open releases page"),
    "optional": MessageLookupByLibrary.simpleMessage("Optional"),
    "options": MessageLookupByLibrary.simpleMessage("Options"),
    "other": MessageLookupByLibrary.simpleMessage("Other"),
    "otherContributors": MessageLookupByLibrary.simpleMessage(
      "Other contributors",
    ),
    "outboundMode": MessageLookupByLibrary.simpleMessage("Outbound mode"),
    "override": MessageLookupByLibrary.simpleMessage("Override"),
    "overrideDns": MessageLookupByLibrary.simpleMessage("Override Dns"),
    "overrideDnsDesc": MessageLookupByLibrary.simpleMessage(
      "Turning it on will override the DNS options in the profile",
    ),
    "overrideMode": MessageLookupByLibrary.simpleMessage("Override mode"),
    "overrideScript": MessageLookupByLibrary.simpleMessage("Override script"),
    "overviewPhraseAfternoon": MessageLookupByLibrary.simpleMessage(
      "Going strong, staying connected.",
    ),
    "overviewPhraseEvening": MessageLookupByLibrary.simpleMessage(
      "Still going strong through the evening.",
    ),
    "overviewPhraseMorning": MessageLookupByLibrary.simpleMessage(
      "Fresh start, steady protection all day.",
    ),
    "overviewPhraseNight": MessageLookupByLibrary.simpleMessage(
      "Late night, rock-solid protection.",
    ),
    "overviewTitle": MessageLookupByLibrary.simpleMessage("Overview"),
    "overwriteTypeCustom": MessageLookupByLibrary.simpleMessage("Custom"),
    "overwriteTypeCustomDesc": MessageLookupByLibrary.simpleMessage(
      "Custom mode, fully customize proxy groups and rules",
    ),
    "palette": MessageLookupByLibrary.simpleMessage("Palette"),
    "password": MessageLookupByLibrary.simpleMessage("Password"),
    "paste": MessageLookupByLibrary.simpleMessage("Paste"),
    "pleaseBindWebDAV": MessageLookupByLibrary.simpleMessage(
      "Please bind WebDAV",
    ),
    "pleaseEnterScriptName": MessageLookupByLibrary.simpleMessage(
      "Please enter a script name",
    ),
    "pleaseInputAdminPassword": MessageLookupByLibrary.simpleMessage(
      "Please enter the admin password",
    ),
    "pleaseUploadValidQrcode": MessageLookupByLibrary.simpleMessage(
      "Please upload a valid QR code",
    ),
    "port": MessageLookupByLibrary.simpleMessage("Port"),
    "portConflictTip": MessageLookupByLibrary.simpleMessage(
      "Please enter a different port",
    ),
    "portTip": m48,
    "preferH3Desc": MessageLookupByLibrary.simpleMessage(
      "Prioritize the use of DOH\'s http/3",
    ),
    "prerequisites": MessageLookupByLibrary.simpleMessage("Prerequisites"),
    "pressKeyboard": MessageLookupByLibrary.simpleMessage(
      "Please press the keyboard.",
    ),
    "preview": MessageLookupByLibrary.simpleMessage("Preview"),
    "process": MessageLookupByLibrary.simpleMessage("Process"),
    "profile": MessageLookupByLibrary.simpleMessage("Profile"),
    "profileActive": MessageLookupByLibrary.simpleMessage("In use"),
    "profileAutoUpdate": MessageLookupByLibrary.simpleMessage("Auto update"),
    "profileAutoUpdateIntervalInvalidValidationDesc":
        MessageLookupByLibrary.simpleMessage(
          "Please input a valid interval time format",
        ),
    "profileAutoUpdateIntervalNullValidationDesc":
        MessageLookupByLibrary.simpleMessage(
          "Please enter the auto update interval time",
        ),
    "profileCarouselHint": MessageLookupByLibrary.simpleMessage(
      "Tap a card for details; drag or use arrow keys to switch",
    ),
    "profileCollapse": MessageLookupByLibrary.simpleMessage("Collapse"),
    "profileCurrentConfig": MessageLookupByLibrary.simpleMessage("Current"),
    "profileCurrentNode": MessageLookupByLibrary.simpleMessage("Current node"),
    "profileDaysCount": m49,
    "profileDaysLeft": m50,
    "profileDaysLeftShort": m51,
    "profileDraftHint": MessageLookupByLibrary.simpleMessage(
      "Enter a name and subscription URL; the config is fetched on save",
    ),
    "profileEditTitle": MessageLookupByLibrary.simpleMessage("Edit profile"),
    "profileEveryHours": m52,
    "profileEveryMinutes": m53,
    "profileExpire": MessageLookupByLibrary.simpleMessage("Expires"),
    "profileHasUpdate": MessageLookupByLibrary.simpleMessage(
      "The profile has been modified. Do you want to disable auto update?",
    ),
    "profileHideLink": MessageLookupByLibrary.simpleMessage("Hide link"),
    "profileImportFile": MessageLookupByLibrary.simpleMessage("Import file"),
    "profileInactive": MessageLookupByLibrary.simpleMessage("Not in use"),
    "profileLastUpdate": MessageLookupByLibrary.simpleMessage("Last update"),
    "profileLocalFile": MessageLookupByLibrary.simpleMessage("Local file"),
    "profileLocalYaml": MessageLookupByLibrary.simpleMessage("Local YAML"),
    "profileManualUpdate": MessageLookupByLibrary.simpleMessage("Manual"),
    "profileNameNullValidationDesc": MessageLookupByLibrary.simpleMessage(
      "Please input the profile name",
    ),
    "profileNew": MessageLookupByLibrary.simpleMessage("New profile"),
    "profileNoTrafficInfo": MessageLookupByLibrary.simpleMessage(
      "No traffic info",
    ),
    "profileNodeCount": MessageLookupByLibrary.simpleMessage("Nodes"),
    "profileNodeCountValue": m54,
    "profileNotLoaded": MessageLookupByLibrary.simpleMessage(
      "Shown after switching",
    ),
    "profileOff": MessageLookupByLibrary.simpleMessage("Off"),
    "profileOpenEditor": MessageLookupByLibrary.simpleMessage(
      "Open full editor",
    ),
    "profileRemainingDays": MessageLookupByLibrary.simpleMessage("Days left"),
    "profileRemainingTraffic": MessageLookupByLibrary.simpleMessage(
      "Remaining",
    ),
    "profileRemote": MessageLookupByLibrary.simpleMessage("Remote"),
    "profileReplaceFile": MessageLookupByLibrary.simpleMessage("Replace file"),
    "profileSaveChanges": MessageLookupByLibrary.simpleMessage("Save changes"),
    "profileSetCurrent": MessageLookupByLibrary.simpleMessage("Set as current"),
    "profileShowLink": MessageLookupByLibrary.simpleMessage("Show link"),
    "profileStrategyGroup": MessageLookupByLibrary.simpleMessage("Group"),
    "profileSubscription": MessageLookupByLibrary.simpleMessage("Subscription"),
    "profileSubscriptionUrl": MessageLookupByLibrary.simpleMessage(
      "Subscription URL",
    ),
    "profileTapToExpand": MessageLookupByLibrary.simpleMessage(
      "Tap for details",
    ),
    "profileUpdateInterval": MessageLookupByLibrary.simpleMessage("Interval"),
    "profileUpdateNow": MessageLookupByLibrary.simpleMessage("Update now"),
    "profileUrlInvalidValidationDesc": MessageLookupByLibrary.simpleMessage(
      "Please input a valid profile URL",
    ),
    "profileUrlNullValidationDesc": MessageLookupByLibrary.simpleMessage(
      "Please input the profile URL",
    ),
    "profileUrlRequired": MessageLookupByLibrary.simpleMessage(
      "Enter a subscription URL",
    ),
    "profileUsed": MessageLookupByLibrary.simpleMessage("Used"),
    "profileUsedPercent": m55,
    "profiles": MessageLookupByLibrary.simpleMessage("Profiles"),
    "profilesSort": MessageLookupByLibrary.simpleMessage("Profiles sort"),
    "project": MessageLookupByLibrary.simpleMessage("Project"),
    "providers": MessageLookupByLibrary.simpleMessage("Providers"),
    "proxies": MessageLookupByLibrary.simpleMessage("Proxies"),
    "proxiesBatchPurityCancelled": m56,
    "proxiesBatchPurityDone": m57,
    "proxiesBatchPurityEmpty": MessageLookupByLibrary.simpleMessage(
      "No testable nodes in current group",
    ),
    "proxiesBatchPurityProgress": m58,
    "proxiesBatchPurityTest": MessageLookupByLibrary.simpleMessage(
      "Purity test",
    ),
    "proxiesDelayTesting": MessageLookupByLibrary.simpleMessage(
      "Testing latency...",
    ),
    "proxiesEmpty": MessageLookupByLibrary.simpleMessage("Proxies is empty"),
    "proxiesFrequent": MessageLookupByLibrary.simpleMessage("Frequently used"),
    "proxiesLayoutCard": MessageLookupByLibrary.simpleMessage("Card view"),
    "proxiesLayoutList": MessageLookupByLibrary.simpleMessage("List view"),
    "proxiesLocateSelected": MessageLookupByLibrary.simpleMessage(
      "Locate current node",
    ),
    "proxiesOtherRegion": MessageLookupByLibrary.simpleMessage("Other regions"),
    "proxiesProviderInfo": MessageLookupByLibrary.simpleMessage(
      "Provider info",
    ),
    "proxiesRecent": MessageLookupByLibrary.simpleMessage("Recent"),
    "proxiesSortAsc": MessageLookupByLibrary.simpleMessage("Ascending (ASC)"),
    "proxiesSortByDelay": MessageLookupByLibrary.simpleMessage(
      "Sort by latency",
    ),
    "proxiesSortByName": MessageLookupByLibrary.simpleMessage("Sort by name"),
    "proxiesSortByPurity": MessageLookupByLibrary.simpleMessage(
      "Sort by purity",
    ),
    "proxiesSortDefault": MessageLookupByLibrary.simpleMessage("Default order"),
    "proxiesSortDesc": MessageLookupByLibrary.simpleMessage(
      "Descending (DESC)",
    ),
    "proxiesSortMenuTitle": MessageLookupByLibrary.simpleMessage("Sort by"),
    "proxiesSortPurity": MessageLookupByLibrary.simpleMessage("Purity"),
    "proxiesSortPurityShort": MessageLookupByLibrary.simpleMessage("Purity"),
    "proxiesSortTooltip": MessageLookupByLibrary.simpleMessage(
      "Left-click: ASC/DESC · Right-click: Sort by",
    ),
    "proxiesViewAll": MessageLookupByLibrary.simpleMessage("All nodes"),
    "proxiesViewMode": MessageLookupByLibrary.simpleMessage("View"),
    "proxiesViewRegion": MessageLookupByLibrary.simpleMessage(
      "Group by region",
    ),
    "proxyChainAddEntry": MessageLookupByLibrary.simpleMessage("+In"),
    "proxyChainAddExit": MessageLookupByLibrary.simpleMessage("+Out"),
    "proxyChainAll": MessageLookupByLibrary.simpleMessage("All"),
    "proxyChainApplied": m59,
    "proxyChainApply": MessageLookupByLibrary.simpleMessage("Apply"),
    "proxyChainApplyAndLeave": MessageLookupByLibrary.simpleMessage(
      "Apply & Leave",
    ),
    "proxyChainAvailableNodes": MessageLookupByLibrary.simpleMessage(
      "Available Nodes",
    ),
    "proxyChainDelete": MessageLookupByLibrary.simpleMessage("Delete Chain"),
    "proxyChainDeleteConfirm": m60,
    "proxyChainDisabledDesc": MessageLookupByLibrary.simpleMessage(
      "Your chain drafts are preserved, but chain groups will not be generated.",
    ),
    "proxyChainDisabledTitle": MessageLookupByLibrary.simpleMessage(
      "Proxy chains disabled for this profile",
    ),
    "proxyChainDiscard": MessageLookupByLibrary.simpleMessage("Discard"),
    "proxyChainEmptyDesc": MessageLookupByLibrary.simpleMessage(
      "Route traffic through an entry hop and out via an exit hop. Rules can reference the generated chain group directly.",
    ),
    "proxyChainEmptyTitle": MessageLookupByLibrary.simpleMessage(
      "No proxy chains yet",
    ),
    "proxyChainEntry": MessageLookupByLibrary.simpleMessage("Entry"),
    "proxyChainEntryDropHint": MessageLookupByLibrary.simpleMessage(
      "Drag nodes here as Entry",
    ),
    "proxyChainEntryDropSub": MessageLookupByLibrary.simpleMessage(
      "Multiple nodes form a group with auto failover",
    ),
    "proxyChainErrBothSides": m61,
    "proxyChainErrBuiltin": m62,
    "proxyChainErrCycle": MessageLookupByLibrary.simpleMessage(
      "Cycle detected in dialer-proxy path",
    ),
    "proxyChainErrEmptyName": MessageLookupByLibrary.simpleMessage(
      "Chain name cannot be empty",
    ),
    "proxyChainErrEntryEmpty": MessageLookupByLibrary.simpleMessage(
      "Entry is empty: add at least 1 node",
    ),
    "proxyChainErrExitDialer": m63,
    "proxyChainErrExitEmpty": MessageLookupByLibrary.simpleMessage(
      "Exit is empty: add at least 1 node",
    ),
    "proxyChainErrInvalidExitType": MessageLookupByLibrary.simpleMessage(
      "Exit group only supports fallback or select",
    ),
    "proxyChainErrMissingNode": m64,
    "proxyChainErrNameConflict": m65,
    "proxyChainErrProviderStrict": MessageLookupByLibrary.simpleMessage(
      "Provider nodes are not allowed under strict DNS mode",
    ),
    "proxyChainExit": MessageLookupByLibrary.simpleMessage("Exit"),
    "proxyChainExitDropHint": MessageLookupByLibrary.simpleMessage(
      "Drag nodes here as Exit",
    ),
    "proxyChainExitDropSub": MessageLookupByLibrary.simpleMessage(
      "Multiple nodes use fallback to keep egress IP stable",
    ),
    "proxyChainFailureBlock": MessageLookupByLibrary.simpleMessage(
      "Block (Recommended)",
    ),
    "proxyChainFailureBlockDesc": MessageLookupByLibrary.simpleMessage(
      "Drop traffic when unavailable; never fall back to DIRECT.",
    ),
    "proxyChainFailureDirect": MessageLookupByLibrary.simpleMessage(
      "Fallback to direct exit",
    ),
    "proxyChainFailureDirectAck": MessageLookupByLibrary.simpleMessage(
      "I understand this exposes my real IP",
    ),
    "proxyChainFailureDirectBadge": MessageLookupByLibrary.simpleMessage(
      "Direct Fallback",
    ),
    "proxyChainFailureDirectDesc": MessageLookupByLibrary.simpleMessage(
      "Connect directly to exit when entry fails. Exposes your real IP to the exit server.",
    ),
    "proxyChainFailurePolicy": MessageLookupByLibrary.simpleMessage(
      "Failure Policy",
    ),
    "proxyChainInterval": MessageLookupByLibrary.simpleMessage("Interval (s)"),
    "proxyChainInvalid": MessageLookupByLibrary.simpleMessage("Invalid"),
    "proxyChainLocate": MessageLookupByLibrary.simpleMessage("Locate"),
    "proxyChainManage": MessageLookupByLibrary.simpleMessage("Manage Chains"),
    "proxyChainNew": MessageLookupByLibrary.simpleMessage("New Chain"),
    "proxyChainOnlyUdp": MessageLookupByLibrary.simpleMessage("UDP only"),
    "proxyChainProviderNodes": MessageLookupByLibrary.simpleMessage(
      "Providers",
    ),
    "proxyChainProviderStrictTip": MessageLookupByLibrary.simpleMessage(
      "Provider nodes are not supported under strict DNS mode yet.",
    ),
    "proxyChainReenable": MessageLookupByLibrary.simpleMessage("Enable"),
    "proxyChainRelationHint": MessageLookupByLibrary.simpleMessage(
      "Rule-matched traffic always uses its assigned chain; selecting a chain here only affects default unmatched traffic.",
    ),
    "proxyChainRename": MessageLookupByLibrary.simpleMessage("Rename Chain"),
    "proxyChainRuleRefWarning": m66,
    "proxyChainSetCurrent": MessageLookupByLibrary.simpleMessage(
      "Set as current",
    ),
    "proxyChainSingleNode": MessageLookupByLibrary.simpleMessage("Direct link"),
    "proxyChainStaticNodes": MessageLookupByLibrary.simpleMessage("Static"),
    "proxyChainTitle": MessageLookupByLibrary.simpleMessage("Proxy Chains"),
    "proxyChainTolerance": MessageLookupByLibrary.simpleMessage(
      "Tolerance (ms)",
    ),
    "proxyChainUnapplied": MessageLookupByLibrary.simpleMessage("Unapplied"),
    "proxyChainUnsavedDesc": MessageLookupByLibrary.simpleMessage(
      "Leaving now will discard your draft changes.",
    ),
    "proxyChainUnsavedTitle": m67,
    "proxyChainUrlTestParams": MessageLookupByLibrary.simpleMessage(
      "Entry url-test Parameters",
    ),
    "proxyChainWarnUdpQuic": m68,
    "proxyChainYamlPreview": MessageLookupByLibrary.simpleMessage(
      "Generated YAML Preview",
    ),
    "proxyChains": MessageLookupByLibrary.simpleMessage("Proxy chains"),
    "proxyDetectedAbnormal": MessageLookupByLibrary.simpleMessage(
      "Detected selected proxies are abnormal",
    ),
    "proxyFilter": MessageLookupByLibrary.simpleMessage("Proxy filter"),
    "proxyGroup": MessageLookupByLibrary.simpleMessage("Proxy group"),
    "proxyGroupDetectedAbnormal": MessageLookupByLibrary.simpleMessage(
      "Detected current proxy group is abnormal",
    ),
    "proxyGroupEmpty": MessageLookupByLibrary.simpleMessage(
      "Proxy group is empty",
    ),
    "proxyGroupNameDuplicate": MessageLookupByLibrary.simpleMessage(
      "Proxy group name is duplicate",
    ),
    "proxyGroupNameEmpty": MessageLookupByLibrary.simpleMessage(
      "Proxy group name cannot be empty",
    ),
    "proxyNameserver": MessageLookupByLibrary.simpleMessage("Proxy nameserver"),
    "proxyNameserverDesc": MessageLookupByLibrary.simpleMessage(
      "Domain for resolving proxy nodes",
    ),
    "proxyPort": MessageLookupByLibrary.simpleMessage("ProxyPort"),
    "proxyProviderDetectedAbnormal": MessageLookupByLibrary.simpleMessage(
      "Detected selected proxy providers are abnormal",
    ),
    "proxyProviders": MessageLookupByLibrary.simpleMessage("Proxy providers"),
    "proxyProvidersEmpty": MessageLookupByLibrary.simpleMessage(
      "Proxy providers is empty",
    ),
    "proxyProvidersNotEmpty": MessageLookupByLibrary.simpleMessage(
      "Proxy providers cannot be empty",
    ),
    "proxyType": MessageLookupByLibrary.simpleMessage("Proxy type"),
    "pruneCache": MessageLookupByLibrary.simpleMessage("Prune cache"),
    "pureBlackMode": MessageLookupByLibrary.simpleMessage("Pure black mode"),
    "qrcode": MessageLookupByLibrary.simpleMessage("QR code"),
    "qrcodeDesc": MessageLookupByLibrary.simpleMessage(
      "Scan QR code to obtain profile",
    ),
    "quickFill": MessageLookupByLibrary.simpleMessage("Quick fill"),
    "rainbowScheme": MessageLookupByLibrary.simpleMessage("Rainbow"),
    "redirPort": MessageLookupByLibrary.simpleMessage("Redir Port"),
    "redo": MessageLookupByLibrary.simpleMessage("redo"),
    "remote": MessageLookupByLibrary.simpleMessage("Remote"),
    "remoteBackupDesc": MessageLookupByLibrary.simpleMessage(
      "Backup local data to WebDAV",
    ),
    "remoteDestination": MessageLookupByLibrary.simpleMessage(
      "Remote destination",
    ),
    "remove": MessageLookupByLibrary.simpleMessage("Remove"),
    "rename": MessageLookupByLibrary.simpleMessage("Rename"),
    "request": MessageLookupByLibrary.simpleMessage("Request"),
    "requests": MessageLookupByLibrary.simpleMessage("Requests"),
    "requestsDesc": MessageLookupByLibrary.simpleMessage(
      "View recently request records",
    ),
    "reset": MessageLookupByLibrary.simpleMessage("Reset"),
    "resetPageChangesTip": MessageLookupByLibrary.simpleMessage(
      "The current page has changes. Are you sure you want to reset?",
    ),
    "resetTip": MessageLookupByLibrary.simpleMessage("Make sure to reset"),
    "resources": MessageLookupByLibrary.simpleMessage("Resources"),
    "resourcesDesc": MessageLookupByLibrary.simpleMessage(
      "External resource related info",
    ),
    "respectRules": MessageLookupByLibrary.simpleMessage("Respect rules"),
    "respectRulesDesc": MessageLookupByLibrary.simpleMessage(
      "DNS connection following rules, need to configure proxy-server-nameserver",
    ),
    "restart": MessageLookupByLibrary.simpleMessage("Restart"),
    "restartCoreTip": MessageLookupByLibrary.simpleMessage(
      "Are you sure you want to restart the core?",
    ),
    "restore": MessageLookupByLibrary.simpleMessage("Restore"),
    "restoreAllData": MessageLookupByLibrary.simpleMessage("Restore all data"),
    "restoreException": MessageLookupByLibrary.simpleMessage(
      "Recovery exception",
    ),
    "restoreFromFileDesc": MessageLookupByLibrary.simpleMessage(
      "Restore data via file",
    ),
    "restoreFromWebDAVDesc": MessageLookupByLibrary.simpleMessage(
      "Restore data via WebDAV",
    ),
    "restoreOnlyConfig": MessageLookupByLibrary.simpleMessage(
      "Restore configuration files only",
    ),
    "restoreStrategy": MessageLookupByLibrary.simpleMessage("Restore strategy"),
    "restoreStrategyDesc": MessageLookupByLibrary.simpleMessage(
      "How existing data is handled on restore",
    ),
    "restoreStrategy_compatible": MessageLookupByLibrary.simpleMessage(
      "Compatible",
    ),
    "restoreStrategy_override": MessageLookupByLibrary.simpleMessage(
      "Override",
    ),
    "restoreSuccess": MessageLookupByLibrary.simpleMessage("Restore success"),
    "riskApiUrl": MessageLookupByLibrary.simpleMessage("Risk API URL"),
    "riskApiUrlDefault": MessageLookupByLibrary.simpleMessage(
      "IPPure (default)",
    ),
    "riskApiUrlDesc": MessageLookupByLibrary.simpleMessage(
      "Optional HTTPS JSON endpoint used instead of IPPure when the risk check runs. Only port 443 and a public host are accepted. Add an ip placeholder in the path or query (see the field hint) to receive the node\'s egress IP. Fields such as riskScore, fraud_score and trust_score are recognized; trust or reputation scores are inverted so a higher value always means more risk. Leave empty to use IPPure.",
    ),
    "riskApiUrlInvalid": MessageLookupByLibrary.simpleMessage(
      "Enter a public https:// URL on port 443.",
    ),
    "riskIndex": MessageLookupByLibrary.simpleMessage("Risk index"),
    "riskIndexHigh": MessageLookupByLibrary.simpleMessage("High risk"),
    "riskIndexLow": MessageLookupByLibrary.simpleMessage("Low risk"),
    "riskIndexMedium": MessageLookupByLibrary.simpleMessage("Medium risk"),
    "riskIndexNoScore": MessageLookupByLibrary.simpleMessage("No score"),
    "riskIndexNotChecked": MessageLookupByLibrary.simpleMessage("Not checked"),
    "riskIndexTapToCheck": MessageLookupByLibrary.simpleMessage(
      "Tap to check the risk index",
    ),
    "routeAddress": MessageLookupByLibrary.simpleMessage("Route address"),
    "routeAddressDesc": MessageLookupByLibrary.simpleMessage(
      "Config listen route address",
    ),
    "routeMode": MessageLookupByLibrary.simpleMessage("Route mode"),
    "routeMode_bypassPrivate": MessageLookupByLibrary.simpleMessage(
      "Bypass private route address",
    ),
    "routeMode_config": MessageLookupByLibrary.simpleMessage("Use config"),
    "ru": MessageLookupByLibrary.simpleMessage("Russian"),
    "rule": MessageLookupByLibrary.simpleMessage("Rule"),
    "ruleActionAndDesc": MessageLookupByLibrary.simpleMessage(
      "Logical rule AND",
    ),
    "ruleActionDomainDesc": MessageLookupByLibrary.simpleMessage(
      "Match full domain",
    ),
    "ruleActionDomainKeywordDesc": MessageLookupByLibrary.simpleMessage(
      "Match domain keyword",
    ),
    "ruleActionDomainRegexDesc": MessageLookupByLibrary.simpleMessage(
      "Wildcard match, only supports * and ? wildcards",
    ),
    "ruleActionDomainSuffixDesc": MessageLookupByLibrary.simpleMessage(
      "Match domain suffix",
    ),
    "ruleActionDscpDesc": MessageLookupByLibrary.simpleMessage(
      "Match DSCP mark (tproxy udp inbound only)",
    ),
    "ruleActionDstPortDesc": MessageLookupByLibrary.simpleMessage(
      "Match request target port range",
    ),
    "ruleActionGeoipDesc": MessageLookupByLibrary.simpleMessage(
      "Match IP\'s country code",
    ),
    "ruleActionGeositeDesc": MessageLookupByLibrary.simpleMessage(
      "Match domains within Geosite",
    ),
    "ruleActionInNameDesc": MessageLookupByLibrary.simpleMessage(
      "Match inbound name",
    ),
    "ruleActionInPortDesc": MessageLookupByLibrary.simpleMessage(
      "Match inbound port",
    ),
    "ruleActionInTypeDesc": MessageLookupByLibrary.simpleMessage(
      "Match inbound type",
    ),
    "ruleActionInUserDesc": MessageLookupByLibrary.simpleMessage(
      "Match inbound username, supports multiple usernames separated by /",
    ),
    "ruleActionIpAsnDesc": MessageLookupByLibrary.simpleMessage(
      "Match IP\'s ASN",
    ),
    "ruleActionIpCidr6Desc": MessageLookupByLibrary.simpleMessage(
      "Match IP address range, IP-CIDR6 is just an alias",
    ),
    "ruleActionIpCidrDesc": MessageLookupByLibrary.simpleMessage(
      "Match IP address range",
    ),
    "ruleActionIpSuffixDesc": MessageLookupByLibrary.simpleMessage(
      "Match IP suffix range",
    ),
    "ruleActionMatchDesc": MessageLookupByLibrary.simpleMessage(
      "Match all requests, no conditions needed",
    ),
    "ruleActionNetworkDesc": MessageLookupByLibrary.simpleMessage(
      "Match TCP or UDP",
    ),
    "ruleActionNotDesc": MessageLookupByLibrary.simpleMessage(
      "Logical rule NOT",
    ),
    "ruleActionOrDesc": MessageLookupByLibrary.simpleMessage("Logical rule OR"),
    "ruleActionProcessNameDesc": MessageLookupByLibrary.simpleMessage(
      "Match using process name, matches package name on Android",
    ),
    "ruleActionProcessNameRegexDesc": MessageLookupByLibrary.simpleMessage(
      "Match using process name regex, matches package name on Android",
    ),
    "ruleActionProcessPathDesc": MessageLookupByLibrary.simpleMessage(
      "Match using full process path",
    ),
    "ruleActionProcessPathRegexDesc": MessageLookupByLibrary.simpleMessage(
      "Match using process path regex",
    ),
    "ruleActionRuleSetDesc": MessageLookupByLibrary.simpleMessage(
      "Reference rule set, requires rule-providers configuration",
    ),
    "ruleActionSrcGeoipDesc": MessageLookupByLibrary.simpleMessage(
      "Match source IP\'s country code",
    ),
    "ruleActionSrcIpAsnDesc": MessageLookupByLibrary.simpleMessage(
      "Match source IP\'s ASN",
    ),
    "ruleActionSrcIpCidrDesc": MessageLookupByLibrary.simpleMessage(
      "Match source IP address range",
    ),
    "ruleActionSrcIpSuffixDesc": MessageLookupByLibrary.simpleMessage(
      "Match source IP suffix range",
    ),
    "ruleActionSrcPortDesc": MessageLookupByLibrary.simpleMessage(
      "Match request source port range",
    ),
    "ruleActionSubRuleDesc": MessageLookupByLibrary.simpleMessage(
      "Match to sub-rule, pay attention to the use of parentheses",
    ),
    "ruleActionUidDesc": MessageLookupByLibrary.simpleMessage(
      "Match Linux USER ID",
    ),
    "ruleEmpty": MessageLookupByLibrary.simpleMessage("Rule is empty"),
    "ruleName": MessageLookupByLibrary.simpleMessage("Rule name"),
    "ruleProviders": MessageLookupByLibrary.simpleMessage("Rule providers"),
    "ruleSet": MessageLookupByLibrary.simpleMessage("Rule set"),
    "ruleTarget": MessageLookupByLibrary.simpleMessage("Rule target"),
    "save": MessageLookupByLibrary.simpleMessage("Save"),
    "saveChanges": MessageLookupByLibrary.simpleMessage(
      "Do you want to save the changes?",
    ),
    "script": MessageLookupByLibrary.simpleMessage("Script"),
    "scriptModeDesc": MessageLookupByLibrary.simpleMessage(
      "Script mode, use external extension scripts, provide one-click override configuration capability",
    ),
    "search": MessageLookupByLibrary.simpleMessage("Search"),
    "seconds": MessageLookupByLibrary.simpleMessage("Seconds"),
    "secondsCount": m69,
    "sectionMain": MessageLookupByLibrary.simpleMessage("Main"),
    "sectionMonitor": MessageLookupByLibrary.simpleMessage("Monitor"),
    "sectionSystem": MessageLookupByLibrary.simpleMessage("System"),
    "selectAll": MessageLookupByLibrary.simpleMessage("Select all"),
    "selectProxies": MessageLookupByLibrary.simpleMessage("Select proxies"),
    "selectProxyProviders": MessageLookupByLibrary.simpleMessage(
      "Select proxy providers",
    ),
    "selectRuleSet": MessageLookupByLibrary.simpleMessage(
      "Please select rule set",
    ),
    "selectSplitStrategy": MessageLookupByLibrary.simpleMessage(
      "Please select split strategy",
    ),
    "selectSubRule": MessageLookupByLibrary.simpleMessage(
      "Please select sub rule",
    ),
    "selected": MessageLookupByLibrary.simpleMessage("Selected"),
    "selectedCountTitle": m70,
    "serviceRunning": MessageLookupByLibrary.simpleMessage("Service running"),
    "settings": MessageLookupByLibrary.simpleMessage("Settings"),
    "settingsAboutApp": MessageLookupByLibrary.simpleMessage("About QuanClash"),
    "settingsAccentColor": MessageLookupByLibrary.simpleMessage("Color"),
    "settingsAccentColorDesc": MessageLookupByLibrary.simpleMessage(
      "Syncs interface highlights and the QuanClash brand icon in real time",
    ),
    "settingsAccessMode": MessageLookupByLibrary.simpleMessage("Access mode"),
    "settingsAccessSource": MessageLookupByLibrary.simpleMessage("App source"),
    "settingsBackupLocal": MessageLookupByLibrary.simpleMessage("Local"),
    "settingsBackupNow": MessageLookupByLibrary.simpleMessage("Back up now"),
    "settingsBackupRemote": MessageLookupByLibrary.simpleMessage("WebDAV"),
    "settingsBindDav": MessageLookupByLibrary.simpleMessage("Bind"),
    "settingsCoreBinary": MessageLookupByLibrary.simpleMessage("Core binary"),
    "settingsCoreBinaryNotFound": MessageLookupByLibrary.simpleMessage(
      "Selected core binary not found",
    ),
    "settingsCoreBundled": MessageLookupByLibrary.simpleMessage("Bundled"),
    "settingsCoreEngine": MessageLookupByLibrary.simpleMessage("Core engine"),
    "settingsCoreEngineDesc": MessageLookupByLibrary.simpleMessage(
      "Switch between Mihomo and the optional Seraph Rust kernel",
    ),
    "settingsCoreResetBinary": MessageLookupByLibrary.simpleMessage(
      "Use bundled",
    ),
    "settingsCoreSelectBinary": MessageLookupByLibrary.simpleMessage("Select…"),
    "settingsCoreSwitching": MessageLookupByLibrary.simpleMessage(
      "Switching core engine…",
    ),
    "settingsCurrentCore": MessageLookupByLibrary.simpleMessage("Current core"),
    "settingsCustomColor": MessageLookupByLibrary.simpleMessage(
      "Custom Accent Color",
    ),
    "settingsCustomColorApply": MessageLookupByLibrary.simpleMessage("Apply"),
    "settingsCustomColorReset": MessageLookupByLibrary.simpleMessage("Reset"),
    "settingsDesc": MessageLookupByLibrary.simpleMessage(
      "Appearance, network, core and data",
    ),
    "settingsDns": MessageLookupByLibrary.simpleMessage("DNS settings"),
    "settingsEditDav": MessageLookupByLibrary.simpleMessage("Edit"),
    "settingsEnterAccess": MessageLookupByLibrary.simpleMessage(
      "Configure per-app proxy access",
    ),
    "settingsEnterAdvanced": MessageLookupByLibrary.simpleMessage(
      "Network, DNS, rules and scripts",
    ),
    "settingsEnterBasic": MessageLookupByLibrary.simpleMessage(
      "Edit global basic configuration",
    ),
    "settingsEnterResources": MessageLookupByLibrary.simpleMessage(
      "GeoIP / GeoSite resources",
    ),
    "settingsGeneral": MessageLookupByLibrary.simpleMessage("General"),
    "settingsImportFile": MessageLookupByLibrary.simpleMessage(
      "Restore from file",
    ),
    "settingsLogLevel": MessageLookupByLibrary.simpleMessage("Log level"),
    "settingsNetworkOptions": MessageLookupByLibrary.simpleMessage(
      "Network options",
    ),
    "settingsNoDav": MessageLookupByLibrary.simpleMessage("WebDAV not bound"),
    "settingsOpenLogs": MessageLookupByLibrary.simpleMessage("Open logs"),
    "settingsResetDns": MessageLookupByLibrary.simpleMessage("Reset DNS"),
    "settingsResetHotkeys": MessageLookupByLibrary.simpleMessage(
      "Reset all shortcuts",
    ),
    "settingsResourceActions": MessageLookupByLibrary.simpleMessage(
      "Resource actions",
    ),
    "settingsRestoreDav": MessageLookupByLibrary.simpleMessage(
      "Restore from remote",
    ),
    "settingsSaveAccess": MessageLookupByLibrary.simpleMessage(
      "Save access control",
    ),
    "settingsSpatialDepth": MessageLookupByLibrary.simpleMessage(
      "3D Spatial Depth",
    ),
    "settingsSpatialDepthDesc": MessageLookupByLibrary.simpleMessage(
      "Refractive crystal bevels, ambient glow, and subtle hover parallax",
    ),
    "settingsSubAbout": MessageLookupByLibrary.simpleMessage("About QuanClash"),
    "settingsSubAppearance": MessageLookupByLibrary.simpleMessage("Appearance"),
    "settingsSubCore": MessageLookupByLibrary.simpleMessage("Core & DNS"),
    "settingsSubNetwork": MessageLookupByLibrary.simpleMessage("Network & TUN"),
    "settingsSubSync": MessageLookupByLibrary.simpleMessage("Cloud Sync"),
    "settingsSyncDav": MessageLookupByLibrary.simpleMessage("Sync to remote"),
    "settingsTextScale": MessageLookupByLibrary.simpleMessage("Text size"),
    "settingsTextScaleLarge": MessageLookupByLibrary.simpleMessage("A+"),
    "settingsTextScaleSmall": MessageLookupByLibrary.simpleMessage("A-"),
    "settingsThemeColor": MessageLookupByLibrary.simpleMessage("Brand color"),
    "settingsThemeOled": MessageLookupByLibrary.simpleMessage(
      "Pure Black OLED",
    ),
    "show": MessageLookupByLibrary.simpleMessage("Show"),
    "shrink": MessageLookupByLibrary.simpleMessage("Shrink"),
    "silentLaunch": MessageLookupByLibrary.simpleMessage("SilentLaunch"),
    "silentLaunchDesc": MessageLookupByLibrary.simpleMessage(
      "Start in the background",
    ),
    "size": MessageLookupByLibrary.simpleMessage("Size"),
    "socksPort": MessageLookupByLibrary.simpleMessage("Socks Port"),
    "sort": MessageLookupByLibrary.simpleMessage("Sort"),
    "source": MessageLookupByLibrary.simpleMessage("Source"),
    "sourceIp": MessageLookupByLibrary.simpleMessage("Source IP"),
    "specialProxy": MessageLookupByLibrary.simpleMessage("Special proxy"),
    "specialRules": MessageLookupByLibrary.simpleMessage("special rules"),
    "speedStatistics": MessageLookupByLibrary.simpleMessage("Speed statistics"),
    "speedTestFailed": MessageLookupByLibrary.simpleMessage(
      "Speed test failed",
    ),
    "speedTestInactive": MessageLookupByLibrary.simpleMessage(
      "Start the core before testing",
    ),
    "speedTestRunning": MessageLookupByLibrary.simpleMessage("Testing…"),
    "speedTestTapToRun": MessageLookupByLibrary.simpleMessage("Tap to test"),
    "splitStrategy": MessageLookupByLibrary.simpleMessage("Split strategy"),
    "splitStrategyNotEmpty": MessageLookupByLibrary.simpleMessage(
      "Split strategy cannot be empty",
    ),
    "ssidsEmpty": MessageLookupByLibrary.simpleMessage("SSIDs is empty"),
    "stackMode": MessageLookupByLibrary.simpleMessage("Stack mode"),
    "standard": MessageLookupByLibrary.simpleMessage("Standard"),
    "standardModeDesc": MessageLookupByLibrary.simpleMessage(
      "Standard mode, override basic configuration, provide simple rule addition capability",
    ),
    "start": MessageLookupByLibrary.simpleMessage("Start"),
    "startVpn": MessageLookupByLibrary.simpleMessage("Starting VPN..."),
    "startup": MessageLookupByLibrary.simpleMessage("Startup"),
    "status": MessageLookupByLibrary.simpleMessage("Status"),
    "statusDesc": MessageLookupByLibrary.simpleMessage(
      "System DNS will be used when turned off",
    ),
    "stop": MessageLookupByLibrary.simpleMessage("Stop"),
    "stopVpn": MessageLookupByLibrary.simpleMessage("Stopping VPN..."),
    "style": MessageLookupByLibrary.simpleMessage("Style"),
    "subRule": MessageLookupByLibrary.simpleMessage("Sub rule"),
    "subRuleEmpty": MessageLookupByLibrary.simpleMessage("Sub rule is empty"),
    "subRuleNotEmpty": MessageLookupByLibrary.simpleMessage(
      "Sub rule cannot be empty",
    ),
    "submit": MessageLookupByLibrary.simpleMessage("Submit"),
    "suspended": MessageLookupByLibrary.simpleMessage("Suspended..."),
    "sync": MessageLookupByLibrary.simpleMessage("Sync"),
    "system": MessageLookupByLibrary.simpleMessage("System"),
    "systemApp": MessageLookupByLibrary.simpleMessage("System APP"),
    "systemProxy": MessageLookupByLibrary.simpleMessage("System proxy"),
    "systemProxyDesc": MessageLookupByLibrary.simpleMessage(
      "Attach HTTP proxy to VpnService",
    ),
    "tab": MessageLookupByLibrary.simpleMessage("Tab"),
    "tabAnimation": MessageLookupByLibrary.simpleMessage("Tab animation"),
    "tabAnimationDesc": MessageLookupByLibrary.simpleMessage(
      "Effective only in mobile view",
    ),
    "tapToAuthorize": MessageLookupByLibrary.simpleMessage("Tap to authorize"),
    "tcpConcurrent": MessageLookupByLibrary.simpleMessage("TCP concurrent"),
    "tcpConcurrentDesc": MessageLookupByLibrary.simpleMessage(
      "Enabling it will allow TCP concurrency",
    ),
    "testInterval": MessageLookupByLibrary.simpleMessage("Test interval"),
    "testUrl": MessageLookupByLibrary.simpleMessage("Test url"),
    "testWhenUsed": MessageLookupByLibrary.simpleMessage("Test when used"),
    "textScale": MessageLookupByLibrary.simpleMessage("Text Scaling"),
    "theme": MessageLookupByLibrary.simpleMessage("Theme"),
    "themeColor": MessageLookupByLibrary.simpleMessage("Theme color"),
    "themeDesc": MessageLookupByLibrary.simpleMessage(
      "Set dark mode,adjust the color",
    ),
    "themeMode": MessageLookupByLibrary.simpleMessage("Theme mode"),
    "tight": MessageLookupByLibrary.simpleMessage("Tight"),
    "time": MessageLookupByLibrary.simpleMessage("Time"),
    "timeout": MessageLookupByLibrary.simpleMessage("Timeout"),
    "tip": MessageLookupByLibrary.simpleMessage("tip"),
    "toggle": MessageLookupByLibrary.simpleMessage("Toggle"),
    "tonalSpotScheme": MessageLookupByLibrary.simpleMessage("TonalSpot"),
    "tools": MessageLookupByLibrary.simpleMessage("Tools"),
    "tproxyPort": MessageLookupByLibrary.simpleMessage("Tproxy Port"),
    "traffic": MessageLookupByLibrary.simpleMessage("Traffic"),
    "trafficUsage": MessageLookupByLibrary.simpleMessage("Traffic usage"),
    "tun": MessageLookupByLibrary.simpleMessage("TUN"),
    "tunDesc": MessageLookupByLibrary.simpleMessage(
      "only effective in administrator mode",
    ),
    "turnOff": MessageLookupByLibrary.simpleMessage("Turn Off"),
    "turnOn": MessageLookupByLibrary.simpleMessage("Turn On"),
    "undo": MessageLookupByLibrary.simpleMessage("undo"),
    "unifiedDelay": MessageLookupByLibrary.simpleMessage("Unified delay"),
    "unifiedDelayDesc": MessageLookupByLibrary.simpleMessage(
      "Remove extra delays such as handshaking",
    ),
    "unknown": MessageLookupByLibrary.simpleMessage("Unknown"),
    "unknownNetworkError": MessageLookupByLibrary.simpleMessage(
      "Unknown network error",
    ),
    "unnamed": MessageLookupByLibrary.simpleMessage("Unnamed"),
    "update": MessageLookupByLibrary.simpleMessage("Update"),
    "upload": MessageLookupByLibrary.simpleMessage("Upload"),
    "uploadSpeed": MessageLookupByLibrary.simpleMessage("Upload speed"),
    "url": MessageLookupByLibrary.simpleMessage("URL"),
    "urlDesc": MessageLookupByLibrary.simpleMessage(
      "Obtain profile through URL",
    ),
    "urlTip": m71,
    "useHosts": MessageLookupByLibrary.simpleMessage("Use hosts"),
    "useSystemHosts": MessageLookupByLibrary.simpleMessage("Use system hosts"),
    "userAgent": MessageLookupByLibrary.simpleMessage("User-Agent"),
    "value": MessageLookupByLibrary.simpleMessage("Value"),
    "version": MessageLookupByLibrary.simpleMessage("Version"),
    "vibrantScheme": MessageLookupByLibrary.simpleMessage("Vibrant"),
    "view": MessageLookupByLibrary.simpleMessage("View"),
    "vpnConfigChangeDetected": MessageLookupByLibrary.simpleMessage(
      "VPN configuration change detected",
    ),
    "vpnEnableDesc": MessageLookupByLibrary.simpleMessage(
      "Auto routes all system traffic through VpnService",
    ),
    "vpnTip": MessageLookupByLibrary.simpleMessage(
      "Changes take effect after restarting the VPN",
    ),
    "webDAVConfiguration": MessageLookupByLibrary.simpleMessage(
      "WebDAV configuration",
    ),
    "webRtcModeBlock": MessageLookupByLibrary.simpleMessage("Block"),
    "webRtcModeOff": MessageLookupByLibrary.simpleMessage("Off"),
    "webRtcModeProxy": MessageLookupByLibrary.simpleMessage("Proxy"),
    "webRtcNeedsTunHint": MessageLookupByLibrary.simpleMessage(
      "Enable TUN (or launch browser via AppFlow) so UDP STUN packets pass through QuanClash",
    ),
    "webRtcProtection": MessageLookupByLibrary.simpleMessage(
      "WebRTC Leak Prevention",
    ),
    "webRtcProtectionDesc": MessageLookupByLibrary.simpleMessage(
      "Intercept browser STUN/TURN UDP probes at the client level without browser extensions (requires TUN or AppFlow)",
    ),
    "webRtcStatusBlock": MessageLookupByLibrary.simpleMessage(
      "STUN/TURN probes strictly rejected (zero WebRTC public IP leak)",
    ),
    "webRtcStatusOff": MessageLookupByLibrary.simpleMessage(
      "WebRTC STUN/TURN traffic is not intercepted",
    ),
    "webRtcStatusProxy": MessageLookupByLibrary.simpleMessage(
      "STUN/TURN routed through active proxy (hides ISP IP while keeping calls working)",
    ),
    "whitelistMode": MessageLookupByLibrary.simpleMessage("Whitelist mode"),
    "yearsAgo": m72,
    "zh_CN": MessageLookupByLibrary.simpleMessage("Simplified Chinese"),
  };
}
