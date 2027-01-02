import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/core/interface.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path/path.dart';

class CoreController {
  static CoreController? _instance;
  late CoreHandlerInterface _interface;

  CoreController._internal() {
    if (system.isAndroid) {
      _interface = coreLib!;
    } else {
      _interface = coreService!;
    }
  }

  @visibleForTesting
  CoreController.test(this._interface);

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  factory CoreController() {
    _instance ??= CoreController._internal();
    return _instance!;
  }

  bool get isCompleted => _interface.completer.isCompleted;

  int? get coreProcessPid => _interface.coreProcessPid;

  void configureEngine(CoreEngine engine, {String? corePath}) {
    coreService?.configureEngine(engine, corePath: corePath);
  }

  Future<String> preload() {
    return _interface.preload();
  }

  static Future<void> initGeo() async {
    final homePath = await appPath.homeDirPath;
    final homeDir = Directory(homePath);
    final isExists = await homeDir.exists();
    if (!isExists) {
      await homeDir.create(recursive: true);
    }
    const geoFileNameList = [MMDB, GEOIP, GEOSITE, ASN];
    try {
      for (final geoFileName in geoFileNameList) {
        final geoFile = File(join(homePath, geoFileName));
        final isExists = await geoFile.exists();
        if (isExists) {
          continue;
        }
        final data = await rootBundle.load('assets/data/$geoFileName');
        final List<int> bytes = data.buffer.asUint8List();
        await geoFile.writeAsBytes(bytes, flush: true);
      }
    } catch (e) {
      commonPrint.log(
        'Failed to initialize geo data: $e',
        logLevel: LogLevel.error,
      );
      rethrow;
    }
  }

  Future<bool> init(int version) async {
    await initGeo();
    final homeDirPath = await appPath.homeDirPath;
    return _interface.init(InitParams(homeDir: homeDirPath, version: version));
  }

  Future<void> shutdown(bool isUser) async {
    await _interface.shutdown(isUser);
  }

  FutureOr<bool> get isInit => _interface.isInit;

  Future<String> validateConfig(String path) async {
    final res = await _interface.validateConfig(path);
    return res;
  }

  Future<String> validateConfigWithData(String data) async {
    final path = await appPath.tempFilePath;
    final file = File(path);
    await file.safeWriteAsString(data);
    final res = await _interface.validateConfig(path);
    await File(path).safeDelete();
    return res;
  }

  Future<String> updateConfig(UpdateParams updateParams) async {
    return _interface.updateConfig(updateParams);
  }

  Future<DnsDiagnostic> getDnsDiagnostic() async {
    return DnsDiagnostic.fromJson(await _interface.getDnsDiagnostic());
  }

  Future<NodeQualityResult> testNodeQuality(
    String proxyName, {
    bool includeNetwork = true,
    required bool includeRisk,
    String riskApiUrl = '',
  }) async {
    final effectiveIncludeNetwork =
        includeNetwork || (includeRisk && riskApiUrl.contains('{ip}'));
    final result = NodeQualityResult.fromJson(
      await _interface.testNodeQuality(
        proxyName,
        includeNetwork: effectiveIncludeNetwork,
        includeRisk: includeRisk,
        riskApiUrl: riskApiUrl,
      ),
    );
    if (!result.matchesRequest(
      proxyName,
      includeNetwork: effectiveIncludeNetwork,
      includeRisk: includeRisk,
      riskApiUrl: riskApiUrl,
    )) {
      throw const FormatException('Unexpected node quality response');
    }
    return result;
  }

  Future<String> setupConfig({
    required SetupParams params,
    required SetupState setupState,
    FutureOr<void> Function()? preloadInvoke,
  }) async {
    final res = await _interface.setupConfig(params);
    // Never start listeners before the core acknowledges the DNS/routing policy.
    if (res.isEmpty && preloadInvoke != null) {
      await preloadInvoke();
    }
    return res;
  }

  Future<List<Group>> getProxiesGroups({
    required ProxiesSortType sortType,
    bool sortAscending = true,
    Map<String, int> riskScoreMap = const {},
    required DelayMap delayMap,
    required Map<String, String> selectedMap,
    required String defaultTestUrl,
  }) async {
    final proxiesData = await _interface.getProxies();
    return toGroupsTask(
      ComputeGroupsState(
        proxiesData: proxiesData,
        sortType: sortType,
        sortAscending: sortAscending,
        riskScoreMap: riskScoreMap,
        delayMap: delayMap,
        selectedMap: selectedMap,
        defaultTestUrl: defaultTestUrl,
      ),
    );
  }

  FutureOr<String> changeProxy(ChangeProxyParams changeProxyParams) async {
    return await _interface.changeProxy(changeProxyParams);
  }

  Future<List<TrackerInfo>> getConnections() async {
    final res = await _interface.getConnections();
    final connectionsData = json.decode(res) as Map;
    final connectionsRaw = connectionsData['connections'] as List? ?? [];
    return connectionsRaw.map((e) => TrackerInfo.fromJson(e)).toList();
  }

  Future<ConnectionUpdatePacket> getConnectionUpdates(String cursor) async {
    final response = await _interface.getConnectionUpdates(cursor);
    if (response == null) {
      throw StateError('Connection updates unavailable');
    }
    return ConnectionUpdatePacket.fromJson(response);
  }

  Future<TrafficClassSnapshot> getTrafficClassState() async =>
      TrafficClassSnapshot.fromJson(await _interface.getTrafficClassState());

  Future<TrafficClassSnapshot> setTrafficClasses(
    TrafficClassConfig config,
    String expectedRevision,
  ) async {
    // Validate even with an injected handler, before allowing any write.
    config.encodeRequest(expectedRevision);
    final snapshot = TrafficClassSnapshot.fromJson(
      await _interface.setTrafficClasses(config, expectedRevision),
    );
    snapshot.validateAcknowledgment(config, expectedRevision);
    return snapshot;
  }

  Future<AppFlowListenerGrant> openAppFlowListener({
    required String sessionId,
    required String targetProxy,
  }) async {
    final response = await _interface.openAppFlowListener(
      sessionId: sessionId,
      targetProxy: targetProxy,
    );
    return AppFlowListenerGrant.fromJson(response);
  }

  Future<bool> closeAppFlowListener({
    String sessionId = '',
    bool all = false,
  }) async {
    return _interface.closeAppFlowListener(sessionId: sessionId, all: all);
  }

  Future<AppFlowCoreListenersSnapshot> getAppFlowListeners() async {
    final response = await _interface.getAppFlowListeners();
    return AppFlowCoreListenersSnapshot.fromJson(response);
  }

  /// The owner must invalidate before core/profile changes. This opt-in session
  /// prepares volatile config only; it does not activate traffic enforcement.
  TrafficClassSession createTrafficClassSession({
    Duration requestTimeout = const Duration(seconds: 5),
  }) => TrafficClassSession(
    read: getTrafficClassState,
    write: setTrafficClasses,
    requestTimeout: requestTimeout,
  );

  Future<LegacyConnectionSnapshot> getLegacyConnectionSnapshot() async {
    final response = jsonDecode(await _interface.getConnections());
    if (response is! Map<String, dynamic>) {
      throw const FormatException('Invalid legacy connection snapshot');
    }
    return LegacyConnectionSnapshot.fromJson(response);
  }

  /// No automatic polling or lifecycle subscriptions. The owner must invalidate
  /// this session before core/config changes and dispose it with its view.
  ConnectionInspectionSession createConnectionInspectionSession({
    Duration requestTimeout = const Duration(seconds: 5),
  }) => ConnectionInspectionSession(
    readUpdates: getConnectionUpdates,
    readLegacy: getLegacyConnectionSnapshot,
    requestTimeout: requestTimeout,
  );

  Future<void> closeConnection(String id) async {
    await _interface.closeConnection(id);
  }

  Future<void> closeConnections() async {
    await _interface.closeConnections();
  }

  Future<void> resetConnections() async {
    await _interface.resetConnections();
  }

  Future<List<ExternalProvider>> getExternalProviders() async {
    final externalProvidersRawString = await _interface.getExternalProviders();
    if (externalProvidersRawString.isEmpty) {
      return [];
    }
    final externalProviders =
        (await externalProvidersRawString.commonToJSON<List<dynamic>>())
            .map((item) => ExternalProvider.fromJson(item))
            .toList();
    return externalProviders;
  }

  Future<ExternalProvider?> getExternalProvider(
    String externalProviderName,
  ) async {
    final externalProvidersRawString = await _interface.getExternalProvider(
      externalProviderName,
    );
    if (externalProvidersRawString.isEmpty) {
      return null;
    }
    return ExternalProvider.fromJson(json.decode(externalProvidersRawString));
  }

  Future<String> updateGeoData(String type) {
    return _interface.updateGeoData(type);
  }

  Future<String> sideLoadExternalProvider({
    required String providerName,
    required String data,
  }) {
    return _interface.sideLoadExternalProvider(
      providerName: providerName,
      data: data,
    );
  }

  Future<String> updateExternalProvider({required String providerName}) async {
    return _interface.updateExternalProvider(providerName);
  }

  Future<bool> startListener() async {
    return _interface.startListener();
  }

  Future<bool> stopListener() async {
    return _interface.stopListener();
  }

  Future<Delay> getDelay(String url, String proxyName) async {
    final data = await _interface.asyncTestDelay(url, proxyName);
    return Delay.fromJson(json.decode(data));
  }

  Future<Map<String, dynamic>> getConfig(int id) async {
    final profilePath = await appPath.getProfilePath(id.toString());
    return getConfigByPath(profilePath);
  }

  dynamic _stripNullEntries(dynamic value) {
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((key, entryValue) {
        if (entryValue != null) {
          result[key.toString()] = _stripNullEntries(entryValue);
        }
      });
      return result;
    }
    if (value is List) {
      return value.map(_stripNullEntries).toList();
    }
    return value;
  }

  Future<Map<String, dynamic>> getConfigByPath(String path) async {
    final res = await _interface.getConfig(path);
    if (res.isSuccess) {
      final data = Map<String, dynamic>.from(
        _stripNullEntries(Map<String, dynamic>.from(res.data)) as Map,
      );
      if (data.containsKey('rule')) {
        data['rules'] ??= data['rule'];
        data.remove('rule');
      }
      return data;
    } else {
      throw res.message;
    }
  }

  Future<Traffic> getTraffic(bool onlyStatisticsProxy) async {
    final trafficString = await _interface.getTraffic(onlyStatisticsProxy);
    if (trafficString.isEmpty) {
      return const Traffic();
    }
    return Traffic.fromJson(json.decode(trafficString));
  }

  Future<IpInfo?> getCountryCode(String ip) async {
    final countryCode = await _interface.getCountryCode(ip);
    if (countryCode.isEmpty) {
      return null;
    }
    return IpInfo(ip: ip, countryCode: countryCode);
  }

  Future<Traffic> getTotalTraffic(bool onlyStatisticsProxy) async {
    final totalTrafficString = await _interface.getTotalTraffic(
      onlyStatisticsProxy,
    );
    if (totalTrafficString.isEmpty) {
      return const Traffic();
    }
    return Traffic.fromJson(json.decode(totalTrafficString));
  }

  Future<int> getMemory() async {
    final value = await _interface.getMemory();
    if (value.isEmpty) {
      return 0;
    }
    return int.parse(value);
  }

  /// 内核自身的版本号；内核未连接或旧内核不支持该动作时返回空串。
  Future<String> getVersion() async {
    return await _interface.getVersion();
  }

  void resetTraffic() {
    _interface.resetTraffic();
  }

  void startLog() {
    _interface.startLog();
  }

  void stopLog() {
    _interface.stopLog();
  }

  Future<void> requestGc() async {
    await _interface.forceGc();
  }

  Future<void> destroy() async {
    await _interface.destroy();
  }

  Future<void> crash() async {
    await _interface.crash();
  }

  Future<String> deleteFile(String path) async {
    return _interface.deleteFile(path);
  }
}

final coreController = CoreController();
