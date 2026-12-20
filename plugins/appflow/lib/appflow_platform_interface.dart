import 'dart:typed_data';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'appflow_method_channel.dart';

class AppFlowDiscoveredApp {
  final String name;
  final String executablePath;
  final String bundlePath;
  final String publisher;

  const AppFlowDiscoveredApp({
    required this.name,
    required this.executablePath,
    this.bundlePath = '',
    this.publisher = '',
  });

  factory AppFlowDiscoveredApp.fromMap(Map<Object?, Object?> map) {
    return AppFlowDiscoveredApp(
      name: (map['name'] as String?) ?? '',
      executablePath: (map['executablePath'] as String?) ?? '',
      bundlePath: (map['bundlePath'] as String?) ?? '',
      publisher: (map['publisher'] as String?) ?? '',
    );
  }
}

class AppFlowExecutableInspection {
  final bool exists;
  final bool supportedX64;
  final String arch;
  final String canonicalPath;
  final String displayName;
  final String errorCode;

  const AppFlowExecutableInspection({
    required this.exists,
    required this.supportedX64,
    required this.arch,
    required this.canonicalPath,
    required this.displayName,
    required this.errorCode,
  });

  factory AppFlowExecutableInspection.fromMap(Map<Object?, Object?> map) {
    return AppFlowExecutableInspection(
      exists: (map['exists'] as bool?) ?? false,
      supportedX64: (map['supportedX64'] as bool?) ?? false,
      arch: (map['arch'] as String?) ?? 'unknown',
      canonicalPath: (map['canonicalPath'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? '',
      errorCode: (map['errorCode'] as String?) ?? '',
    );
  }
}

class AppFlowDiagnosticEvent {
  final int seq;
  final String level;
  final String message;

  const AppFlowDiagnosticEvent({
    required this.seq,
    required this.level,
    required this.message,
  });

  factory AppFlowDiagnosticEvent.fromMap(Map<Object?, Object?> map) {
    return AppFlowDiagnosticEvent(
      seq: (map['seq'] as int?) ?? 0,
      level: (map['level'] as String?) ?? 'info',
      message: (map['message'] as String?) ?? '',
    );
  }
}

class AppFlowNativeSnapshot {
  final String sessionId;
  final String status;
  final int rootPid;
  final bool rootAlive;
  final int managedProcessCount;
  final int proxiedTcpCount;
  final int blockedTcpCount;
  final int uncoveredUdpCount;
  final int managedChildCount;
  final int failedChildCount;
  final String coverageNote;
  final String errorStage;
  final String errorCode;
  final String errorMessage;
  final bool exitedNaturally;
  final List<AppFlowDiagnosticEvent> recentEvents;

  const AppFlowNativeSnapshot({
    required this.sessionId,
    required this.status,
    this.rootPid = 0,
    this.rootAlive = false,
    this.managedProcessCount = 0,
    this.proxiedTcpCount = 0,
    this.blockedTcpCount = 0,
    this.uncoveredUdpCount = 0,
    this.managedChildCount = 0,
    this.failedChildCount = 0,
    this.coverageNote = '',
    this.errorStage = '',
    this.errorCode = '',
    this.errorMessage = '',
    this.exitedNaturally = false,
    this.recentEvents = const [],
  });

  factory AppFlowNativeSnapshot.fromMap(Map<Object?, Object?> map) {
    final rawEvents = map['recentEvents'];
    final events = <AppFlowDiagnosticEvent>[];
    if (rawEvents is List) {
      for (final item in rawEvents) {
        if (item is Map) {
          events.add(AppFlowDiagnosticEvent.fromMap(item));
        }
      }
    }
    return AppFlowNativeSnapshot(
      sessionId: (map['sessionId'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'stopped',
      rootPid: (map['rootPid'] as int?) ?? 0,
      rootAlive: (map['rootAlive'] as bool?) ?? false,
      managedProcessCount: (map['managedProcessCount'] as int?) ?? 0,
      proxiedTcpCount: (map['proxiedTcpCount'] as int?) ?? 0,
      blockedTcpCount: (map['blockedTcpCount'] as int?) ?? 0,
      uncoveredUdpCount: (map['uncoveredUdpCount'] as int?) ?? 0,
      managedChildCount: (map['managedChildCount'] as int?) ?? 0,
      failedChildCount: (map['failedChildCount'] as int?) ?? 0,
      coverageNote: (map['coverageNote'] as String?) ?? '',
      errorStage: (map['errorStage'] as String?) ?? '',
      errorCode: (map['errorCode'] as String?) ?? '',
      errorMessage: (map['errorMessage'] as String?) ?? '',
      exitedNaturally: (map['exitedNaturally'] as bool?) ?? false,
      recentEvents: List.unmodifiable(events),
    );
  }
}

class AppFlowStartResult {
  final bool ok;
  final AppFlowNativeSnapshot snapshot;

  const AppFlowStartResult({
    required this.ok,
    required this.snapshot,
  });

  factory AppFlowStartResult.fromMap(Map<Object?, Object?> map) {
    final rawSnap = map['snapshot'];
    return AppFlowStartResult(
      ok: (map['ok'] as bool?) ?? false,
      snapshot: rawSnap is Map
          ? AppFlowNativeSnapshot.fromMap(rawSnap)
          : const AppFlowNativeSnapshot(sessionId: '', status: 'failed'),
    );
  }
}

abstract class AppFlowPlatform extends PlatformInterface {
  AppFlowPlatform() : super(token: _token);

  static final Object _token = Object();

  static AppFlowPlatform _instance = MethodChannelAppFlow();

  static AppFlowPlatform get instance => _instance;

  static set instance(AppFlowPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<List<AppFlowDiscoveredApp>> discoverInstalledApps() {
    throw UnimplementedError(
      'discoverInstalledApps() has not been implemented.',
    );
  }

  Future<List<AppFlowDiscoveredApp>> listRunningApps() async {
    return const [];
  }

  Future<int> launchApp(String path) async {
    return 0;
  }

  Future<AppFlowExecutableInspection> inspectExecutable(String path) {
    throw UnimplementedError('inspectExecutable() has not been implemented.');
  }

  Future<Uint8List?> getExecutableIcon(String path) {
    throw UnimplementedError('getExecutableIcon() has not been implemented.');
  }

  Future<AppFlowStartResult> startSession({
    required String sessionId,
    required String executablePath,
    required int socksPortV4,
    int socksPortV6 = 0,
    required String username,
    required String password,
    String workingDirectory = '',
    String arguments = '',
    List<int> excludedPids = const [],
  }) {
    throw UnimplementedError('startSession() has not been implemented.');
  }

  Future<bool> stopSession(String sessionId) {
    throw UnimplementedError('stopSession() has not been implemented.');
  }

  Future<bool> stopAllSessions() {
    throw UnimplementedError('stopAllSessions() has not been implemented.');
  }

  Future<AppFlowNativeSnapshot?> getSessionStatus(String sessionId) {
    throw UnimplementedError('getSessionStatus() has not been implemented.');
  }

  Future<List<AppFlowNativeSnapshot>> getAllSessions() {
    throw UnimplementedError('getAllSessions() has not been implemented.');
  }
}
