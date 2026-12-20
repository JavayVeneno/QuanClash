import 'package:quanclash/enum/enum.dart';

class PanelQuickProxy {
  const PanelQuickProxy({required this.name, this.delay});

  final String name;
  final int? delay;

  Map<String, dynamic> toJson() => {'name': name, 'delay': delay};

  factory PanelQuickProxy.fromJson(Map<String, dynamic> json) {
    return PanelQuickProxy(
      name: json['name'] as String? ?? '',
      delay: (json['delay'] as num?)?.toInt(),
    );
  }
}

/// 托盘面板窗口与主引擎之间同步的一份只读状态快照。
///
/// 面板运行在独立的 Flutter 引擎里,拿不到主引擎的 Riverpod 容器,因此由主
/// 引擎把渲染需要的字段序列化后推过来。
class PanelState {
  const PanelState({
    this.isStart = false,
    this.coreStatus = 'disconnected',
    this.runTime,
    this.mode = 0,
    this.port = 0,
    this.up = 0,
    this.down = 0,
    this.groupName,
    this.proxyName,
    this.delay,
    this.isChain = false,
    this.chainSummary,
    this.systemProxy = false,
    this.tun = false,
    this.locale,
    this.themeMode = 'system',
    this.primaryColor,
    this.schemeVariant = 'content',
    this.pureBlack = false,
    this.quickProxies = const [],
  });

  final bool isStart;
  final String coreStatus;
  final int? runTime;
  final int mode;
  final int port;
  final num up;
  final num down;
  final String? groupName;
  final String? proxyName;
  final int? delay;
  final bool isChain;
  final String? chainSummary;
  final bool systemProxy;
  final bool tun;

  // 外观:面板引擎需要自己搭一套和主窗口一致的 MaterialApp。
  final String? locale;
  final String themeMode;
  final int? primaryColor;
  final String schemeVariant;
  final bool pureBlack;
  final List<PanelQuickProxy> quickProxies;

  Mode get outboundMode =>
      mode >= 0 && mode < Mode.values.length ? Mode.values[mode] : Mode.rule;

  PanelState copyWith({
    bool? isStart,
    String? coreStatus,
    int? runTime,
    int? mode,
    int? port,
    num? up,
    num? down,
    String? groupName,
    String? proxyName,
    int? delay,
    bool? isChain,
    String? chainSummary,
    bool? systemProxy,
    bool? tun,
    String? locale,
    String? themeMode,
    int? primaryColor,
    String? schemeVariant,
    bool? pureBlack,
    List<PanelQuickProxy>? quickProxies,
  }) {
    return PanelState(
      isStart: isStart ?? this.isStart,
      coreStatus: coreStatus ?? this.coreStatus,
      runTime: runTime ?? this.runTime,
      mode: mode ?? this.mode,
      port: port ?? this.port,
      up: up ?? this.up,
      down: down ?? this.down,
      groupName: groupName ?? this.groupName,
      proxyName: proxyName ?? this.proxyName,
      delay: delay ?? this.delay,
      isChain: isChain ?? this.isChain,
      chainSummary: chainSummary ?? this.chainSummary,
      systemProxy: systemProxy ?? this.systemProxy,
      tun: tun ?? this.tun,
      locale: locale ?? this.locale,
      themeMode: themeMode ?? this.themeMode,
      primaryColor: primaryColor ?? this.primaryColor,
      schemeVariant: schemeVariant ?? this.schemeVariant,
      pureBlack: pureBlack ?? this.pureBlack,
      quickProxies: quickProxies ?? this.quickProxies,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'isStart': isStart,
      'coreStatus': coreStatus,
      'runTime': runTime,
      'mode': mode,
      'port': port,
      'up': up,
      'down': down,
      'groupName': groupName,
      'proxyName': proxyName,
      'delay': delay,
      'isChain': isChain,
      'chainSummary': chainSummary,
      'systemProxy': systemProxy,
      'tun': tun,
      'locale': locale,
      'themeMode': themeMode,
      'primaryColor': primaryColor,
      'schemeVariant': schemeVariant,
      'pureBlack': pureBlack,
      'quickProxies': quickProxies.map((e) => e.toJson()).toList(),
    };
  }

  factory PanelState.fromJson(Map<String, dynamic> json) {
    final rawProxies = json['quickProxies'];
    final quickProxies = <PanelQuickProxy>[];
    if (rawProxies is List) {
      for (final item in rawProxies) {
        if (item is Map) {
          final parsed = PanelQuickProxy.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (parsed.name.isNotEmpty) {
            quickProxies.add(parsed);
          }
        }
      }
    }
    return PanelState(
      isStart: json['isStart'] as bool? ?? false,
      coreStatus: json['coreStatus'] as String? ?? 'disconnected',
      runTime: (json['runTime'] as num?)?.toInt(),
      mode: (json['mode'] as num?)?.toInt() ?? 0,
      port: (json['port'] as num?)?.toInt() ?? 0,
      up: json['up'] as num? ?? 0,
      down: json['down'] as num? ?? 0,
      groupName: json['groupName'] as String?,
      proxyName: json['proxyName'] as String?,
      delay: (json['delay'] as num?)?.toInt(),
      isChain: json['isChain'] as bool? ?? false,
      chainSummary: json['chainSummary'] as String?,
      systemProxy: json['systemProxy'] as bool? ?? false,
      tun: json['tun'] as bool? ?? false,
      locale: json['locale'] as String?,
      themeMode: json['themeMode'] as String? ?? 'system',
      primaryColor: (json['primaryColor'] as num?)?.toInt(),
      schemeVariant: json['schemeVariant'] as String? ?? 'content',
      pureBlack: json['pureBlack'] as bool? ?? false,
      quickProxies: List.unmodifiable(quickProxies),
    );
  }
}

/// 面板窗口向主引擎发送的命令名。
abstract class PanelCommand {
  static const toggleStart = 'toggleStart';
  static const setMode = 'setMode';
  static const setSystemProxy = 'setSystemProxy';
  static const setTun = 'setTun';
  static const selectProxy = 'selectProxy';
  static const openMain = 'openMain';
  static const hide = 'hide';
  static const exit = 'exit';
}

/// 主引擎推送给面板窗口的方法名。
abstract class PanelEvent {
  static const state = 'state';
  static const blur = 'panel_blur';
}
