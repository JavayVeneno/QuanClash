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
