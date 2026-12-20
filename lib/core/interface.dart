import 'dart:async';
import 'dart:convert';

import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';

import 'traffic_class.dart';

mixin CoreInterface {
  Future<bool> init(InitParams params);

  Future<String> preload();

  Future<bool> shutdown(bool isUser);

  Future<bool> get isInit;

  Future<bool> forceGc();

  Future<String> validateConfig(String path);

  Future<Result> getConfig(String path);

  Future<String> asyncTestDelay(String url, String proxyName);

  Future<String> updateConfig(UpdateParams updateParams);

  Future<String> setupConfig(SetupParams setupParams);

  Future<ProxiesData> getProxies();

  Future<String> changeProxy(ChangeProxyParams changeProxyParams);

  Future<bool> startListener();

  Future<bool> stopListener();

  Future<String> getExternalProviders();

  Future<String>? getExternalProvider(String externalProviderName);

  Future<String> updateGeoData(String type);

  Future<String> sideLoadExternalProvider({
    required String providerName,
    required String data,
  });

  Future<String> updateExternalProvider(String providerName);

  FutureOr<String> getTraffic(bool onlyStatisticsProxy);

  FutureOr<String> getTotalTraffic(bool onlyStatisticsProxy);

  FutureOr<String> getCountryCode(String ip);

  FutureOr<String> getMemory();

  /// 内核自身的版本号（mihomo 分支版本），与应用版本无关。
  FutureOr<String> getVersion();

  Future<Map<String, dynamic>> getDnsDiagnostic();

  /// [riskApiUrl] selects a custom JSON risk endpoint; empty means IPPure.
  Future<Map<String, dynamic>> testNodeQuality(
    String proxyName, {
    required bool includeRisk,
    String riskApiUrl = '',
  });

  FutureOr<void> resetTraffic();

  FutureOr<void> startLog();

  FutureOr<void> stopLog();

  Future<bool> crash();

  FutureOr<String> getConnections();

  FutureOr<Map<String, dynamic>?> getConnectionUpdates(String cursor);

  Future<Map<String, dynamic>> getTrafficClassState();

  Future<Map<String, dynamic>> setTrafficClasses(
    TrafficClassConfig config,
    String expectedRevision,
  );

  Future<Map<String, dynamic>> openAppFlowListener({
    required String sessionId,
    required String targetProxy,
  });

  Future<bool> closeAppFlowListener({
    String sessionId = '',
    bool all = false,
  });

  Future<Map<String, dynamic>> getAppFlowListeners();

  Future<Map<String, dynamic>> setAppFlowRules(List<Map<String, dynamic>> rules);

  Future<Map<String, dynamic>> getAppFlowRules();

  FutureOr<bool> closeConnection(String id);

  FutureOr<String> deleteFile(String path);

  FutureOr<bool> closeConnections();

  FutureOr<bool> resetConnections();
}

abstract class CoreHandlerInterface with CoreInterface {
  Completer get completer;

  int? get coreProcessPid => null;

  FutureOr<bool> destroy();

  Future<T?> _invoke<T>({
    required ActionMethod method,
    dynamic data,
    Duration? timeout,
  }) async {
    try {
      await completer.future.timeout(const Duration(seconds: 10));
    } catch (e) {
      commonPrint.log(
        'Invoke pre ${method.name} timeout $e',
        logLevel: LogLevel.error,
      );
      return null;
    }
    return await utils.handleWatch(
      onStart: () {
        final loggedData =
            method == ActionMethod.setTrafficClasses ||
                method == ActionMethod.openAppFlowListener ||
                method == ActionMethod.setAppFlowRules
            ? '<redacted>'
            : data;
        commonPrint.log('Invoke ${method.name} ${DateTime.now()} $loggedData');
      },
      function: () async {
        return invoke<T>(method: method, data: data, timeout: timeout);
      },
      onEnd: (data, elapsedMilliseconds) {
        commonPrint.log('Invoke ${method.name} ${elapsedMilliseconds}ms');
      },
    );
  }

  Future<T?> invoke<T>({
    required ActionMethod method,
    dynamic data,
    Duration? timeout,
  });

  Future<T> parasResult<T>(ActionResult result) async {
    return switch (result.method) {
      ActionMethod.getConfig => result.toResult as T,
      _ => result.data as T,
    };
  }

  @override
  Future<bool> init(InitParams params) async {
    return await _invoke<bool>(
          method: ActionMethod.initClash,
          data: json.encode(params),
        ) ??
        false;
  }

  @override
  Future<bool> shutdown(bool isUser);

  @override
  Future<bool> get isInit async {
    return await _invoke<bool>(method: ActionMethod.getIsInit) ?? false;
  }

  @override
  Future<bool> forceGc() async {
    return await _invoke<bool>(method: ActionMethod.forceGc) ?? false;
  }

  @override
  Future<String> validateConfig(String path) async {
    return await _invoke<String>(
          method: ActionMethod.validateConfig,
          data: path,
        ) ??
        '';
  }

  @override
  Future<String> updateConfig(UpdateParams updateParams) async {
    return await _invoke<String>(
          method: ActionMethod.updateConfig,
          data: json.encode(updateParams),
        ) ??
        '';
  }

  @override
  Future<Result> getConfig(String path) async {
    final res = await _invoke(method: ActionMethod.getConfig, data: path);
    return res ?? Result.success({});
  }

  @override
  Future<String> setupConfig(SetupParams setupParams) async {
    return await _invoke<String>(
          method: ActionMethod.setupConfig,
          data: json.encode(setupParams),
        ) ??
        'Core setup did not acknowledge configuration (disconnected or timed out)';
  }

  @override
  Future<Map<String, dynamic>> getDnsDiagnostic() async {
    final result = await _invoke<Map<String, dynamic>>(
      method: ActionMethod.getDnsDiagnostic,
    );
    if (result == null) {
      throw StateError(
        'DNS diagnostic unavailable (disconnected or timed out)',
      );
    }
    return result;
  }

  @override
  Future<bool> crash() async {
    return await _invoke<bool>(method: ActionMethod.crash) ?? false;
  }

  @override
  Future<Map<String, dynamic>> testNodeQuality(
    String proxyName, {
    required bool includeRisk,
    String riskApiUrl = '',
  }) async {
    final providers = ['cloudflare'];
    final qualityUrls = <String>[];
    if (includeRisk) {
      if (riskApiUrl.isEmpty) {
        providers.add('ippure');
      } else {
        providers.add('custom');
        qualityUrls.add(riskApiUrl);
      }
    }
    final result = await _invoke<Map<String, dynamic>>(
      method: ActionMethod.testNodeQuality,
      data: json.encode({
        'proxy-name': proxyName,
        'providers': providers,
        if (qualityUrls.isNotEmpty) 'quality-urls': qualityUrls,
      }),
      timeout: const Duration(seconds: 15),
    );
    if (result == null) {
      throw StateError('Node quality unavailable (disconnected or timed out)');
    }
    return result;
  }

  @override
  Future<ProxiesData> getProxies() async {
    final data = await _invoke<Map<String, dynamic>>(
      method: ActionMethod.getProxies,
    );
    return data != null
        ? ProxiesData.fromJson(data)
        : const ProxiesData(proxies: {}, all: []);
  }

  @override
  Future<String> changeProxy(ChangeProxyParams changeProxyParams) async {
    return await _invoke<String>(
          method: ActionMethod.changeProxy,
          data: json.encode(changeProxyParams),
        ) ??
        '';
  }

  @override
  Future<String> getExternalProviders() async {
    return await _invoke<String>(method: ActionMethod.getExternalProviders) ??
        '';
  }

  @override
  Future<String> getExternalProvider(String externalProviderName) async {
    return await _invoke<String>(
          method: ActionMethod.getExternalProvider,
          data: externalProviderName,
        ) ??
        '';
  }

  @override
  Future<String> updateGeoData(String type) async {
    return await _invoke<String>(
          method: ActionMethod.updateGeoData,
          data: type,
        ) ??
        '';
  }

  @override
  Future<String> sideLoadExternalProvider({
    required String providerName,
    required String data,
  }) async {
    return await _invoke<String>(
          method: ActionMethod.sideLoadExternalProvider,
          data: json.encode({'providerName': providerName, 'data': data}),
        ) ??
        '';
  }

  @override
  Future<String> updateExternalProvider(String providerName) async {
    return await _invoke<String>(
          method: ActionMethod.updateExternalProvider,
          data: providerName,
        ) ??
        '';
  }

  @override
  Future<String> getConnections() async {
    return await _invoke<String>(method: ActionMethod.getConnections) ?? '';
  }

  @override
  Future<Map<String, dynamic>?> getConnectionUpdates(String cursor) async {
    if (cursor.isNotEmpty && !RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(cursor)) {
      throw const FormatException('Invalid connection update cursor');
    }
    return _invoke<Map<String, dynamic>>(
      method: ActionMethod.getConnectionUpdates,
      data: jsonEncode({'schemaVersion': 1, 'cursor': cursor}),
      timeout: const Duration(seconds: 5),
    );
  }

  @override
  Future<Map<String, dynamic>> getTrafficClassState() async {
    final result = await _invoke<Map<String, dynamic>>(
      method: ActionMethod.getTrafficClassState,
      timeout: const Duration(seconds: 5),
    );
    if (result == null) throw StateError('Traffic class state unavailable');
    return result;
  }

  @override
  Future<Map<String, dynamic>> setTrafficClasses(
    TrafficClassConfig config,
    String expectedRevision,
  ) async {
    final result = await _invoke<Map<String, dynamic>>(
      method: ActionMethod.setTrafficClasses,
      data: config.encodeRequest(expectedRevision),
      timeout: const Duration(seconds: 5),
    );
    if (result == null) {
      throw StateError('Traffic class write completion unknown');
    }
    return result;
  }

  @override
  Future<Map<String, dynamic>> openAppFlowListener({
    required String sessionId,
    required String targetProxy,
  }) async {
    final result = await _invoke<dynamic>(
      method: ActionMethod.openAppFlowListener,
      data: jsonEncode({
        'sessionId': sessionId,
        'targetProxy': targetProxy,
      }),
      timeout: const Duration(seconds: 5),
    );
    if (result is Map<String, dynamic>) {
      return result;
    }
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }
    if (result is String && result.isNotEmpty) {
      throw StateError(result);
    }
    throw StateError('appflow listener unavailable');
  }

  @override
  Future<bool> closeAppFlowListener({
    String sessionId = '',
    bool all = false,
  }) async {
    final result = await _invoke<dynamic>(
      method: ActionMethod.closeAppFlowListener,
      data: jsonEncode({
        'sessionId': sessionId,
        'all': all,
      }),
      timeout: const Duration(seconds: 5),
    );
    return result == true;
  }

  @override
  Future<Map<String, dynamic>> getAppFlowListeners() async {
    final result = await _invoke<dynamic>(
      method: ActionMethod.getAppFlowListeners,
      timeout: const Duration(seconds: 5),
    );
    if (result is Map<String, dynamic>) {
      return result;
    }
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }
    throw StateError('appflow listeners unavailable');
  }

  @override
  Future<Map<String, dynamic>> setAppFlowRules(
    List<Map<String, dynamic>> rules,
  ) async {
    final result = await _invoke<dynamic>(
      method: ActionMethod.setAppFlowRules,
      data: jsonEncode({'rules': rules}),
      timeout: const Duration(seconds: 5),
    );
    if (result is Map<String, dynamic>) {
      return result;
    }
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }
    if (result is String && result.isNotEmpty) {
      throw StateError(result);
    }
    throw StateError('appflow rules unavailable');
  }

  @override
  Future<Map<String, dynamic>> getAppFlowRules() async {
    final result = await _invoke<dynamic>(
      method: ActionMethod.getAppFlowRules,
      timeout: const Duration(seconds: 5),
    );
    if (result is Map<String, dynamic>) {
      return result;
    }
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }
    throw StateError('appflow rules unavailable');
  }

  @override
  Future<bool> closeConnections() async {
    return await _invoke<bool>(method: ActionMethod.closeConnections) ?? false;
  }

  @override
  Future<bool> resetConnections() async {
    return await _invoke<bool>(method: ActionMethod.resetConnections) ?? false;
  }

  @override
  Future<bool> closeConnection(String id) async {
    return await _invoke<bool>(
          method: ActionMethod.closeConnection,
          data: id,
        ) ??
        false;
  }

  @override
  Future<String> getTotalTraffic(bool onlyStatisticsProxy) async {
    return await _invoke<String>(
          method: ActionMethod.getTotalTraffic,
          data: onlyStatisticsProxy,
        ) ??
        '';
  }

  @override
  Future<String> getTraffic(bool onlyStatisticsProxy) async {
    return await _invoke<String>(
          method: ActionMethod.getTraffic,
          data: onlyStatisticsProxy,
        ) ??
        '';
  }

  @override
  Future<String> deleteFile(String path) async {
    return await _invoke<String>(method: ActionMethod.deleteFile, data: path) ??
        '';
  }

  @override
  FutureOr<void> resetTraffic() {
    _invoke(method: ActionMethod.resetTraffic);
  }

  @override
  FutureOr<void> startLog() {
    _invoke(method: ActionMethod.startLog);
  }

  @override
  FutureOr<void> stopLog() {
    _invoke<bool>(method: ActionMethod.stopLog);
  }

  @override
  Future<bool> startListener() async {
    return await _invoke<bool>(method: ActionMethod.startListener) ?? false;
  }

  @override
  Future<bool> stopListener() async {
    return await _invoke<bool>(method: ActionMethod.stopListener) ?? false;
  }

  @override
  Future<String> asyncTestDelay(String url, String proxyName) async {
    final delayParams = {
      'proxy-name': proxyName,
      'timeout': delayTestTimeoutDuration.inMilliseconds,
      'test-url': url,
    };
    return await _invoke<String>(
          method: ActionMethod.asyncTestDelay,
          data: json.encode(delayParams),
          timeout: const Duration(milliseconds: 3500),
        ) ??
        json.encode(Delay(name: proxyName, value: -1, url: url));
  }

  @override
  Future<String> getCountryCode(String ip) async {
    return await _invoke<String>(
          method: ActionMethod.getCountryCode,
          data: ip,
        ) ??
        '';
  }

  @override
  Future<String> getMemory() async {
    return await _invoke<String>(method: ActionMethod.getMemory) ?? '';
  }

  @override
  Future<String> getVersion() async {
    return await _invoke<String>(method: ActionMethod.getVersion) ?? '';
  }
}
