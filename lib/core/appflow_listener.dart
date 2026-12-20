/// Typed models for QuanClash AppFlow private loopback Mihomo listeners.
class AppFlowListenerGrant {
  final String sessionId;
  final String targetProxy;
  final String listenAddr;
  final int portV4;
  final int portV6;
  final String username;
  final String password;
  final int configEpoch;

  const AppFlowListenerGrant({
    required this.sessionId,
    required this.targetProxy,
    required this.listenAddr,
    required this.portV4,
    required this.portV6,
    required this.username,
    required this.password,
    required this.configEpoch,
  });

  factory AppFlowListenerGrant.fromJson(Map<String, dynamic> json) {
    final sessionId = json['sessionId'];
    final targetProxy = json['targetProxy'];
    final listenAddr = json['listenAddr'];
    final portV4 = json['portV4'];
    final portV6 = json['portV6'];
    final username = json['username'];
    final password = json['password'];
    final configEpoch = json['configEpoch'];

    if (sessionId is! String ||
        sessionId.isEmpty ||
        targetProxy is! String ||
        targetProxy.isEmpty ||
        listenAddr is! String ||
        listenAddr != '127.0.0.1' ||
        portV4 is! int ||
        portV4 <= 0 ||
        portV4 > 65535 ||
        username is! String ||
        username.isEmpty ||
        password is! String ||
        password.isEmpty) {
      throw const FormatException('Invalid AppFlow listener grant');
    }

    final parsedPortV6 = portV6 is int && portV6 > 0 && portV6 <= 65535
        ? portV6
        : 0;
    final parsedEpoch = configEpoch is int && configEpoch >= 0
        ? configEpoch
        : 0;

    return AppFlowListenerGrant(
      sessionId: sessionId,
      targetProxy: targetProxy,
      listenAddr: listenAddr,
      portV4: portV4,
      portV6: parsedPortV6,
      username: username,
      password: password,
      configEpoch: parsedEpoch,
    );
  }
}

class AppFlowCoreListenerStatus {
  final String sessionId;
  final String targetProxy;
  final int portV4;
  final int portV6;
  final bool active;
  final String invalidReason;

  const AppFlowCoreListenerStatus({
    required this.sessionId,
    required this.targetProxy,
    required this.portV4,
    required this.portV6,
    required this.active,
    this.invalidReason = '',
  });

  factory AppFlowCoreListenerStatus.fromJson(Map<String, dynamic> json) {
    final sessionId = json['sessionId'];
    final targetProxy = json['targetProxy'];
    final active = json['active'];
    if (sessionId is! String ||
        sessionId.isEmpty ||
        targetProxy is! String ||
        active is! bool) {
      throw const FormatException('Invalid AppFlow listener status');
    }
    return AppFlowCoreListenerStatus(
      sessionId: sessionId,
      targetProxy: targetProxy,
      portV4: (json['portV4'] is int) ? json['portV4'] as int : 0,
      portV6: (json['portV6'] is int) ? json['portV6'] as int : 0,
      active: active,
      invalidReason: (json['invalidReason'] is String)
          ? json['invalidReason'] as String
          : '',
    );
  }
}

class AppFlowCoreListenersSnapshot {
  final bool coreActive;
  final int configEpoch;
  final List<AppFlowCoreListenerStatus> listeners;

  const AppFlowCoreListenersSnapshot({
    required this.coreActive,
    required this.configEpoch,
    required this.listeners,
  });

  factory AppFlowCoreListenersSnapshot.fromJson(Map<String, dynamic> json) {
    final coreActive = json['coreActive'];
    final rawListeners = json['listeners'];
    if (coreActive is! bool || rawListeners is! List) {
      throw const FormatException('Invalid AppFlow listeners snapshot');
    }
    final items = <AppFlowCoreListenerStatus>[];
    for (final raw in rawListeners) {
      if (raw is Map<String, dynamic>) {
        items.add(AppFlowCoreListenerStatus.fromJson(raw));
      } else if (raw is Map) {
        items.add(
          AppFlowCoreListenerStatus.fromJson(Map<String, dynamic>.from(raw)),
        );
      }
    }
    return AppFlowCoreListenersSnapshot(
      coreActive: coreActive,
      configEpoch: (json['configEpoch'] is int)
          ? json['configEpoch'] as int
          : 0,
      listeners: List.unmodifiable(items),
    );
  }
}

/// Typed models for macOS dynamic process-tree AppFlow rules evaluated inside
/// Mihomo's TUN (utun) tunnel without restarting or dropping connections.
class AppFlowRuleSpec {
  final String sessionId;
  final String appName;
  final String bundlePath;
  final String executablePath;
  final String targetProxy;
  final bool includeChildren;
  final bool enabled;

  const AppFlowRuleSpec({
    required this.sessionId,
    this.appName = '',
    this.bundlePath = '',
    required this.executablePath,
    required this.targetProxy,
    this.includeChildren = true,
    this.enabled = true,
  });

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'appName': appName,
    'bundlePath': bundlePath,
    'executablePath': executablePath,
    'targetProxy': targetProxy,
    'includeChildren': includeChildren,
    'enabled': enabled,
  };
}

class AppFlowCoreRuleStatus {
  final String sessionId;
  final String appName;
  final String bundlePath;
  final String executablePath;
  final String targetProxy;
  final bool includeChildren;
  final bool enabled;
  final bool active;
  final String invalidReason;
  final int matchedTcpCount;
  final int matchedUdpCount;
  final int lastMatchedUnixMs;
  final String lastMatchedProcess;

  const AppFlowCoreRuleStatus({
    required this.sessionId,
    this.appName = '',
    this.bundlePath = '',
    this.executablePath = '',
    required this.targetProxy,
    this.includeChildren = true,
    this.enabled = true,
    required this.active,
    this.invalidReason = '',
    this.matchedTcpCount = 0,
    this.matchedUdpCount = 0,
    this.lastMatchedUnixMs = 0,
    this.lastMatchedProcess = '',
  });

  factory AppFlowCoreRuleStatus.fromJson(Map<String, dynamic> json) {
    final sessionId = json['sessionId'];
    final targetProxy = json['targetProxy'];
    final active = json['active'];
    if (sessionId is! String ||
        sessionId.isEmpty ||
        targetProxy is! String ||
        active is! bool) {
      throw const FormatException('Invalid AppFlow rule status');
    }
    return AppFlowCoreRuleStatus(
      sessionId: sessionId,
      appName: (json['appName'] is String) ? json['appName'] as String : '',
      bundlePath: (json['bundlePath'] is String)
          ? json['bundlePath'] as String
          : '',
      executablePath: (json['executablePath'] is String)
          ? json['executablePath'] as String
          : '',
      targetProxy: targetProxy,
      includeChildren: (json['includeChildren'] is bool)
          ? json['includeChildren'] as bool
          : true,
      enabled: (json['enabled'] is bool) ? json['enabled'] as bool : true,
      active: active,
      invalidReason: (json['invalidReason'] is String)
          ? json['invalidReason'] as String
          : '',
      matchedTcpCount: (json['matchedTcpCount'] is int)
          ? json['matchedTcpCount'] as int
          : 0,
      matchedUdpCount: (json['matchedUdpCount'] is int)
          ? json['matchedUdpCount'] as int
          : 0,
      lastMatchedUnixMs: (json['lastMatchedUnixMs'] is int)
          ? json['lastMatchedUnixMs'] as int
          : 0,
      lastMatchedProcess: (json['lastMatchedProcess'] is String)
          ? json['lastMatchedProcess'] as String
          : '',
    );
  }
}

class AppFlowCoreRulesSnapshot {
  final bool coreActive;
  final int configEpoch;
  final List<AppFlowCoreRuleStatus> rules;

  const AppFlowCoreRulesSnapshot({
    required this.coreActive,
    required this.configEpoch,
    required this.rules,
  });

  factory AppFlowCoreRulesSnapshot.fromJson(Map<String, dynamic> json) {
    final coreActive = json['coreActive'];
    final rawRules = json['rules'];
    if (coreActive is! bool || rawRules is! List) {
      throw const FormatException('Invalid AppFlow rules snapshot');
    }
    final items = <AppFlowCoreRuleStatus>[];
    for (final raw in rawRules) {
      if (raw is Map<String, dynamic>) {
        items.add(AppFlowCoreRuleStatus.fromJson(raw));
      } else if (raw is Map) {
        items.add(
          AppFlowCoreRuleStatus.fromJson(Map<String, dynamic>.from(raw)),
        );
      }
    }
    return AppFlowCoreRulesSnapshot(
      coreActive: coreActive,
      configEpoch: (json['configEpoch'] is int)
          ? json['configEpoch'] as int
          : 0,
      rules: List.unmodifiable(items),
    );
  }
}
