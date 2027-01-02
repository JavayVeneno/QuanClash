import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:quanclash/common/common.dart';
import 'package:quanclash/common/smart_routing.dart';
import 'package:quanclash/core/controller.dart';
import 'package:quanclash/providers/database.dart';

class SmartRoutingNotifier extends Notifier<SmartRoutingState> {
  bool _initialized = false;
  bool _disposed = false;
  Future<void>? _bootstrapFuture;

  @override
  SmartRoutingState build() {
    ref.onDispose(() => _disposed = true);
    ref.listen(profilesProvider, (prev, next) {
      unawaited(refreshAutoDiscovered());
    });
    if (!_initialized) {
      _initialized = true;
      _bootstrapFuture = Future.microtask(_bootstrap);
    }
    return const SmartRoutingState();
  }

  Future<SmartRoutingState> ensureInitialized() async {
    _bootstrapFuture ??= _bootstrap();
    await _bootstrapFuture;
    return state;
  }

  Future<File> _stateFile() async {
    final home = await appPath.homeDirPath;
    return File(p.join(home, 'smart_routing.json'));
  }

  Future<Directory> _ruleSetCacheDir() async {
    final home = await appPath.homeDirPath;
    final dir = Directory(p.join(home, 'ruleset_cache'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _bootstrap() async {
    try {
      final manifestRaw = await rootBundle.loadString(
        'assets/data/routing_manifest.json',
      );
      final manifest = parseRoutingManifestJson(manifestRaw);
      var loaded = SmartRoutingState(
        officialPacks: manifest.officialPacks,
        communityPacks: manifest.communityPacks,
        manifestUrls: manifest.manifestUrls,
      );
      final file = await _stateFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final persisted = SmartRoutingState.fromPersistedJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        loaded = loaded.copyWith(
          activePackId: persisted.activePackId,
          customPacks: persisted.customPacks,
          lastSyncedAt: persisted.lastSyncedAt,
        );
      }
      if (_disposed) return;
      state = loaded;
      unawaited(refreshAutoDiscovered());
    } catch (e) {
      if (_disposed) return;
      state = state.copyWith(lastError: '$e');
    }
  }

  Future<void> _persist() async {
    try {
      final file = await _stateFile();
      await file.safeWriteAsString(jsonEncode(state.toPersistedJson()));
    } catch (_) {}
  }

  Future<Map<String, String>> resolveCachedRuleSetPaths(RoutingPack pack) async {
    final cacheDir = await _ruleSetCacheDir();
    final map = <String, String>{};
    for (final group in pack.groups) {
      for (final rs in group.ruleSets) {
        final f = File(p.join(cacheDir.path, '${rs.name}.${rs.fileExtension}'));
        if (await f.exists() && await f.length() > 0) {
          map[rs.name] = f.path;
        }
      }
    }
    return map;
  }

  Future<void> refreshAutoDiscovered() async {
    final profiles = ref.read(profilesProvider);
    final discovered = <RoutingPack>[];
    for (final profile in profiles) {
      try {
        final config = await coreController.getConfig(profile.id);
        final pack = discoverSubscriptionRoutingPack(
          profileId: profile.id,
          profileLabel: profile.label,
          rawConfig: config,
        );
        if (pack != null) {
          discovered.add(pack);
        }
      } catch (_) {}
    }
    if (_disposed) return;
    state = state.copyWith(autoDiscoveredPacks: discovered);
  }

  Future<bool> syncFromGitHub() async {
    if (state.syncing) {
      return false;
    }
    state = state.copyWith(syncing: true, clearError: true);
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    try {
      for (final url in state.manifestUrls) {
        try {
          final resp = await dio.get<String>(
            url,
            options: Options(responseType: ResponseType.plain),
          );
          if (resp.statusCode == HttpStatus.ok &&
              resp.data != null &&
              resp.data!.trim().startsWith('{')) {
            final manifest = parseRoutingManifestJson(resp.data!);
            state = state.copyWith(
              officialPacks: manifest.officialPacks,
              communityPacks: manifest.communityPacks,
              manifestUrls: manifest.manifestUrls.isNotEmpty
                  ? manifest.manifestUrls
                  : state.manifestUrls,
              lastSyncedAt: DateTime.now().toUtc(),
              syncing: false,
              clearError: true,
            );
            await _persist();
            return true;
          }
        } catch (_) {}
      }
      state = state.copyWith(
        syncing: false,
        lastError: '无法连接 GitHub 规则目录，已保留本地离线快照',
      );
      return false;
    } finally {
      dio.close();
    }
  }

  Future<int> cacheRuleSetsForPack(RoutingPack pack) async {
    final cacheDir = await _ruleSetCacheDir();
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
    var downloaded = 0;
    try {
      for (final group in pack.groups) {
        for (final rs in group.ruleSets) {
          if (rs.url.trim().isEmpty) continue;
          try {
            final resp = await dio.get<List<int>>(
              rs.url,
              options: Options(responseType: ResponseType.bytes),
            );
            if (resp.statusCode == HttpStatus.ok &&
                resp.data != null &&
                resp.data!.isNotEmpty) {
              final target = File(
                p.join(cacheDir.path, '${rs.name}.${rs.fileExtension}'),
              );
              await target.writeAsBytes(resp.data!, flush: true);
              downloaded++;
            }
          } catch (_) {}
        }
      }
      return downloaded;
    } finally {
      dio.close();
    }
  }

  Future<void> activatePack(String packId) async {
    state = state.copyWith(activePackId: packId, clearError: true);
    await _persist();
  }

  Future<RoutingPack> forkPack(RoutingPack source, {String? customName}) async {
    final forked = forkRoutingPack(
      source,
      newId: 'custom-${snowflake.id}',
      customName: customName,
    );
    state = state.copyWith(customPacks: [...state.customPacks, forked]);
    await _persist();
    return forked;
  }

  Future<RoutingPack> addGitHubRuleUrl({
    required String name,
    required String url,
  }) async {
    final trimmedUrl = url.trim();
    String? rawContent;
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    try {
      final resp = await dio.get<String>(
        trimmedUrl,
        options: Options(responseType: ResponseType.plain),
      );
      if (resp.statusCode == HttpStatus.ok) {
        rawContent = resp.data;
      }
    } catch (_) {
      // Allow adding offline; user can sync later.
    } finally {
      dio.close();
    }
    final pack = createGitHubRoutingPack(
      id: 'gh-${snowflake.id}',
      name: name,
      url: trimmedUrl,
      rawContent: rawContent,
    );
    state = state.copyWith(customPacks: [...state.customPacks, pack]);
    await _persist();
    return pack;
  }

  Future<void> saveCustomPack(RoutingPack pack) async {
    final existingIdx = state.customPacks.indexWhere((e) => e.id == pack.id);
    final next = List<RoutingPack>.from(state.customPacks);
    if (existingIdx == -1) {
      next.add(pack);
    } else {
      next[existingIdx] = pack;
    }
    state = state.copyWith(customPacks: next);
    await _persist();
  }

  Future<void> deleteCustomPack(String packId) async {
    final next = state.customPacks.where((e) => e.id != packId).toList();
    final nextActive =
        state.activePackId == packId ? followSubscriptionRoutingPackId : state.activePackId;
    state = state.copyWith(customPacks: next, activePackId: nextActive);
    await _persist();
  }
}

final smartRoutingProvider =
    NotifierProvider<SmartRoutingNotifier, SmartRoutingState>(
      SmartRoutingNotifier.new,
    );
