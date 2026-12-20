import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'appflow_platform_interface.dart';

class MethodChannelAppFlow extends AppFlowPlatform {
  @visibleForTesting
  final methodChannel = const MethodChannel('appflow');

  @override
  Future<List<AppFlowDiscoveredApp>> discoverInstalledApps() async {
    final result = await methodChannel.invokeMethod<List<Object?>>(
      'discoverInstalledApps',
    );
    if (result == null) {
      return const [];
    }
    return result
        .whereType<Map<Object?, Object?>>()
        .map(AppFlowDiscoveredApp.fromMap)
        .where((item) => item.executablePath.isNotEmpty)
        .toList();
  }

  @override
  Future<List<AppFlowDiscoveredApp>> listRunningApps() async {
    try {
      final result = await methodChannel.invokeMethod<List<Object?>>(
        'listRunningApps',
      );
      if (result == null) return const [];
      return result
          .whereType<Map<Object?, Object?>>()
          .map(AppFlowDiscoveredApp.fromMap)
          .where((item) => item.executablePath.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<int> launchApp(String path) async {
    try {
      return await methodChannel.invokeMethod<int>(
            'launchApp',
            {'path': path},
          ) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<AppFlowExecutableInspection> inspectExecutable(String path) async {
    final result = await methodChannel.invokeMethod<Map<Object?, Object?>>(
      'inspectExecutable',
      {'path': path},
    );
    if (result == null) {
      return const AppFlowExecutableInspection(
        exists: false,
        supportedX64: false,
        arch: 'unknown',
        canonicalPath: '',
        displayName: '',
        errorCode: 'platform_unavailable',
      );
    }
    return AppFlowExecutableInspection.fromMap(result);
  }

  @override
  Future<Uint8List?> getExecutableIcon(String path) async {
    return methodChannel.invokeMethod<Uint8List>(
      'getExecutableIcon',
      {'path': path},
    );
  }

  @override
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
  }) async {
    final result = await methodChannel.invokeMethod<Map<Object?, Object?>>(
      'startSession',
      {
        'sessionId': sessionId,
        'executablePath': executablePath,
        'workingDirectory': workingDirectory,
        'arguments': arguments,
        'socksPortV4': socksPortV4,
        'socksPortV6': socksPortV6,
        'username': username,
        'password': password,
        'excludedPids': excludedPids,
      },
    );
    if (result == null) {
      return AppFlowStartResult(
        ok: false,
        snapshot: AppFlowNativeSnapshot(
          sessionId: sessionId,
          status: 'failed',
          errorStage: 'platform',
          errorCode: 'empty_response',
          errorMessage: 'Windows capture backend returned an empty response.',
        ),
      );
    }
    return AppFlowStartResult.fromMap(result);
  }

  @override
  Future<bool> stopSession(String sessionId) async {
    return await methodChannel.invokeMethod<bool>(
          'stopSession',
          {'sessionId': sessionId},
        ) ??
        false;
  }

  @override
  Future<bool> stopAllSessions() async {
    return await methodChannel.invokeMethod<bool>('stopAllSessions') ?? false;
  }

  @override
  Future<AppFlowNativeSnapshot?> getSessionStatus(String sessionId) async {
    final result = await methodChannel.invokeMethod<Map<Object?, Object?>>(
      'getSessionStatus',
      {'sessionId': sessionId},
    );
    if (result == null) {
      return null;
    }
    return AppFlowNativeSnapshot.fromMap(result);
  }

  @override
  Future<List<AppFlowNativeSnapshot>> getAllSessions() async {
    final result = await methodChannel.invokeMethod<List<Object?>>(
      'getAllSessions',
    );
    if (result == null) {
      return const [];
    }
    return result
        .whereType<Map<Object?, Object?>>()
        .map(AppFlowNativeSnapshot.fromMap)
        .toList();
  }
}
