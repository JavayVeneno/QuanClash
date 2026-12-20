import 'dart:io';
import 'dart:typed_data';

import 'appflow_platform_interface.dart';

export 'appflow_platform_interface.dart';

class AppFlowPluginClient {
  Future<List<AppFlowDiscoveredApp>> discoverInstalledApps() {
    return AppFlowPlatform.instance.discoverInstalledApps();
  }

  Future<List<AppFlowDiscoveredApp>> listRunningApps() {
    return AppFlowPlatform.instance.listRunningApps();
  }

  Future<int> launchApp(String path) {
    return AppFlowPlatform.instance.launchApp(path);
  }

  Future<AppFlowExecutableInspection> inspectExecutable(String path) {
    return AppFlowPlatform.instance.inspectExecutable(path);
  }

  Future<Uint8List?> getExecutableIcon(String path) {
    return AppFlowPlatform.instance.getExecutableIcon(path);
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
    return AppFlowPlatform.instance.startSession(
      sessionId: sessionId,
      executablePath: executablePath,
      socksPortV4: socksPortV4,
      socksPortV6: socksPortV6,
      username: username,
      password: password,
      workingDirectory: workingDirectory,
      arguments: arguments,
      excludedPids: excludedPids,
    );
  }

  Future<bool> stopSession(String sessionId) {
    return AppFlowPlatform.instance.stopSession(sessionId);
  }

  Future<bool> stopAllSessions() {
    return AppFlowPlatform.instance.stopAllSessions();
  }

  Future<AppFlowNativeSnapshot?> getSessionStatus(String sessionId) {
    return AppFlowPlatform.instance.getSessionStatus(sessionId);
  }

  Future<List<AppFlowNativeSnapshot>> getAllSessions() {
    return AppFlowPlatform.instance.getAllSessions();
  }
}

final appFlowClient = (Platform.isWindows || Platform.isMacOS)
    ? AppFlowPluginClient()
    : null;
