enum AppFlowSessionStatus {
  stopped,
  starting,
  active,
  partial,
  stopping,
  failed,
}

enum AppFlowTargetKind { group, node, direct, reject }

class AppFlowApp {
  final String id;
  final String name;
  final String executablePath;
  final String? targetProxy;
  final int colorValue;

  const AppFlowApp({
    required this.id,
    required this.name,
    required this.executablePath,
    this.targetProxy,
    this.colorValue = 0xFF6C5CE7,
  });

  AppFlowApp copyWith({
    String? id,
    String? name,
    String? executablePath,
    String? targetProxy,
    bool clearTargetProxy = false,
    int? colorValue,
  }) {
    return AppFlowApp(
      id: id ?? this.id,
      name: name ?? this.name,
      executablePath: executablePath ?? this.executablePath,
      targetProxy: clearTargetProxy ? null : (targetProxy ?? this.targetProxy),
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'executablePath': executablePath,
    'targetProxy': targetProxy,
    'colorValue': colorValue,
  };

  static AppFlowApp? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    final executablePath = json['executablePath'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        executablePath is! String ||
        executablePath.isEmpty) {
      return null;
    }
    final rawTarget = json['targetProxy'];
    final rawColor = json['colorValue'];
    return AppFlowApp(
      id: id,
      name: name,
      executablePath: executablePath,
      targetProxy: rawTarget is String && rawTarget.trim().isNotEmpty
          ? rawTarget.trim()
          : null,
      colorValue: rawColor is int ? rawColor : _defaultColorForName(name),
    );
  }

  static int defaultColorForName(String name) => _defaultColorForName(name);

  static int _defaultColorForName(String name) {
    const palette = [
      0xFF6C5CE7,
      0xFF4285F4,
      0xFF0F9D9A,
      0xFF5865F2,
      0xFF2AABEE,
      0xFF1DB954,
      0xFF007ACC,
      0xFFE67E22,
    ];
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return palette[hash % palette.length];
  }

  @override
  bool operator ==(Object other) {
    return other is AppFlowApp &&
        other.id == id &&
        other.name == name &&
        other.executablePath == executablePath &&
        other.targetProxy == targetProxy &&
        other.colorValue == colorValue;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, executablePath, targetProxy, colorValue);
}

class AppFlowTargetOption {
  final String name;
  final AppFlowTargetKind kind;
  final String subtitle;
  final int? delay;

  const AppFlowTargetOption({
    required this.name,
    required this.kind,
    required this.subtitle,
    this.delay,
  });

  @override
  bool operator ==(Object other) {
    return other is AppFlowTargetOption &&
        other.name == name &&
        other.kind == kind &&
        other.subtitle == subtitle &&
        other.delay == delay;
  }

  @override
  int get hashCode => Object.hash(name, kind, subtitle, delay);
}

class AppFlowEventRecord {
  final int seq;
  final String level;
  final String message;

  const AppFlowEventRecord({
    required this.seq,
    required this.level,
    required this.message,
  });

  bool get isUnmanagedChild => message.startsWith('child_unmanaged ');

  bool get isEnrolledChild => message.startsWith('child_enrolled ');

  bool get isUncoveredUdp => message.startsWith('uncovered UDP/QUIC');

  bool get isIssue =>
      isUnmanagedChild ||
      isUncoveredUdp ||
      level == 'warning' ||
      level == 'error';

  int? get pid {
    final raw = _field('pid');
    return raw == null ? null : int.tryParse(raw);
  }

  String? get image {
    final match = RegExp(
      r'(?:^|\s)image=(.+?)(?=\s+(?:stage|reason|mode|win32)=|$)',
    ).firstMatch(message);
    final value = match?.group(1)?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  String? get reason => _field('reason');

  String? get stage => _field('stage');

  String? get mode => _field('mode');

  String? get win32Error => _field('win32');

  String? _field(String key) {
    final match = RegExp('(?:^|\\s)$key=([^\\s]+)').firstMatch(message);
    return match?.group(1);
  }

  @override
  bool operator ==(Object other) {
    return other is AppFlowEventRecord &&
        other.seq == seq &&
        other.level == level &&
        other.message == message;
  }

  @override
  int get hashCode => Object.hash(seq, level, message);
}

class AppFlowSessionState {
  final String appId;
  final String sessionId;
  final AppFlowSessionStatus status;
  final String? activeTargetProxy;
  final int rootPid;
  final bool rootAlive;
  final int managedProcessCount;
  final int proxiedTcpCount;
  final int blockedTcpCount;
  final int uncoveredUdpCount;
  final int managedChildCount;
  final int failedChildCount;
  final DateTime? startedAt;
  final String coverageNote;
  final String errorStage;
  final String errorCode;
  final String errorMessage;
  final int configEpoch;
  final List<AppFlowEventRecord> recentEvents;

  const AppFlowSessionState({
    required this.appId,
    this.sessionId = '',
    this.status = AppFlowSessionStatus.stopped,
    this.activeTargetProxy,
    this.rootPid = 0,
    this.rootAlive = false,
    this.managedProcessCount = 0,
    this.proxiedTcpCount = 0,
    this.blockedTcpCount = 0,
    this.uncoveredUdpCount = 0,
    this.managedChildCount = 0,
    this.failedChildCount = 0,
    this.startedAt,
    this.coverageNote = '',
    this.errorStage = '',
    this.errorCode = '',
    this.errorMessage = '',
    this.configEpoch = 0,
    this.recentEvents = const [],
  });

  bool get isRunning =>
      status == AppFlowSessionStatus.active ||
      status == AppFlowSessionStatus.partial;

  bool get isBusy =>
      status == AppFlowSessionStatus.starting ||
      status == AppFlowSessionStatus.stopping;

  bool get isLive => isRunning || isBusy;

  AppFlowSessionState copyWith({
    String? appId,
    String? sessionId,
    AppFlowSessionStatus? status,
    String? activeTargetProxy,
    bool clearActiveTargetProxy = false,
    int? rootPid,
    bool? rootAlive,
    int? managedProcessCount,
    int? proxiedTcpCount,
    int? blockedTcpCount,
    int? uncoveredUdpCount,
    int? managedChildCount,
    int? failedChildCount,
    DateTime? startedAt,
    bool clearStartedAt = false,
    String? coverageNote,
    String? errorStage,
    String? errorCode,
    String? errorMessage,
    int? configEpoch,
    List<AppFlowEventRecord>? recentEvents,
  }) {
    return AppFlowSessionState(
      appId: appId ?? this.appId,
      sessionId: sessionId ?? this.sessionId,
      status: status ?? this.status,
      activeTargetProxy: clearActiveTargetProxy
          ? null
          : (activeTargetProxy ?? this.activeTargetProxy),
      rootPid: rootPid ?? this.rootPid,
      rootAlive: rootAlive ?? this.rootAlive,
      managedProcessCount: managedProcessCount ?? this.managedProcessCount,
      proxiedTcpCount: proxiedTcpCount ?? this.proxiedTcpCount,
      blockedTcpCount: blockedTcpCount ?? this.blockedTcpCount,
      uncoveredUdpCount: uncoveredUdpCount ?? this.uncoveredUdpCount,
      managedChildCount: managedChildCount ?? this.managedChildCount,
      failedChildCount: failedChildCount ?? this.failedChildCount,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      coverageNote: coverageNote ?? this.coverageNote,
      errorStage: errorStage ?? this.errorStage,
      errorCode: errorCode ?? this.errorCode,
      errorMessage: errorMessage ?? this.errorMessage,
      configEpoch: configEpoch ?? this.configEpoch,
      recentEvents: recentEvents ?? this.recentEvents,
    );
  }
}
