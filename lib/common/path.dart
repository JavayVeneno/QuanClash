import 'dart:async';
import 'dart:io';

import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/service.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

class AppPath {
  static AppPath? _instance;
  Completer<Directory> dataDir = Completer();
  Completer<Directory> downloadDir = Completer();
  Completer<Directory> tempDir = Completer();
  Completer<Directory> cacheDir = Completer();
  late String appDirPath;

  AppPath._internal() {
    appDirPath = join(dirname(Platform.resolvedExecutable));
    getApplicationSupportDirectory().then((value) {
      dataDir.complete(value);
    });
    getTemporaryDirectory().then((value) {
      tempDir.complete(value);
    });
    getDownloadsDirectory().then((value) {
      downloadDir.complete(value);
    });
    getApplicationCacheDirectory().then((value) {
      cacheDir.complete(value);
    });
  }

  factory AppPath() {
    _instance ??= AppPath._internal();
    return _instance!;
  }

  String get executableExtension {
    return system.isWindows ? '.exe' : '';
  }

  String get executableDirPath {
    final currentExecutablePath = Platform.resolvedExecutable;
    return dirname(currentExecutablePath);
  }

  String get defaultCorePath {
    return join(executableDirPath, 'QuanClashCore$executableExtension');
  }

  List<String> coreBinaryCandidates(CoreEngine engine, {String? customPath}) {
    final candidates = <String>[];
    final trimmedCustom = customPath?.trim() ?? '';
    if (trimmedCustom.isNotEmpty) {
      candidates.add(trimmedCustom);
    }
    final names = switch (engine) {
      CoreEngine.mihomo => ['QuanClashCore$executableExtension'],
      CoreEngine.seraph => [
        'seraph$executableExtension',
        'seraph-slim$executableExtension',
      ],
    };
    for (final name in names) {
      candidates.add(join(executableDirPath, name));
    }
    final platformDir = system.isWindows
        ? 'windows'
        : system.isMacOS
        ? 'macos'
        : 'linux';
    final cwd = Directory.current.path;
    for (final name in names) {
      candidates.add(join(cwd, 'libclash', platformDir, name));
      candidates.add(join(cwd, '..', 'libclash', platformDir, name));
      if (engine == CoreEngine.seraph) {
        if (system.isWindows) {
          candidates.add(
            join(cwd, '..', 'Seraph', 'dist', 'windows-amd64-msvc', name),
          );
          candidates.add(
            join(cwd, '..', 'Seraph', 'dist', 'windows-amd64', name),
          );
        } else {
          candidates.add(join(cwd, '..', 'Seraph', 'target', 'release', name));
        }
      }
    }
    return candidates;
  }

  String? resolveCorePath(CoreEngine engine, {String? customPath}) {
    for (final candidate in coreBinaryCandidates(
      engine,
      customPath: customPath,
    )) {
      if (File(candidate).existsSync()) {
        return candidate;
      }
    }
    return null;
  }

  String get corePath {
    return coreService?.activeCorePath ?? defaultCorePath;
  }

  String get helperPath {
    return join(executableDirPath, '$appHelperService$executableExtension');
  }

  Future<String> get downloadDirPath async {
    final directory = await downloadDir.future;
    return directory.path;
  }

  Future<String> get homeDirPath async {
    final directory = await dataDir.future;
    return directory.path;
  }

  Future<String> get databasePath async {
    final mHomeDirPath = await homeDirPath;
    return join(mHomeDirPath, 'database.sqlite');
  }

  Future<String> get backupFilePath async {
    final mHomeDirPath = await homeDirPath;
    return join(mHomeDirPath, 'backup.zip');
  }

  Future<String> get restoreDirPath async {
    final mHomeDirPath = await homeDirPath;
    return join(mHomeDirPath, 'restore');
  }

  Future<String> get tempFilePath async {
    final mTempDir = await tempDir.future;
    return join(mTempDir.path, 'temp${utils.id}');
  }

  Future<String> get lockFilePath async {
    final homeDirPath = await appPath.homeDirPath;
    return join(homeDirPath, 'QuanClash.lock');
  }

  Future<String> get configFilePath async {
    final mHomeDirPath = await homeDirPath;
    return join(mHomeDirPath, 'config.yaml');
  }

  Future<String> get sharedFilePath async {
    final mHomeDirPath = await homeDirPath;
    return join(mHomeDirPath, 'shared.json');
  }

  Future<String> get sharedPreferencesPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'shared_preferences.json');
  }

  Future<String> get profilesPath async {
    final directory = await dataDir.future;
    return join(directory.path, profilesDirectoryName);
  }

  Future<String> getProfilePath(String fileName) async {
    return join(await profilesPath, '$fileName.yaml');
  }

  Future<String> get scriptsDirPath async {
    final path = await homeDirPath;
    return join(path, 'scripts');
  }

  Future<String> getScriptPath(String fileName) async {
    final path = await scriptsDirPath;
    return join(path, '$fileName.js');
  }

  Future<String> getIconsCacheDir() async {
    final directory = await cacheDir.future;
    return join(directory.path, 'icons');
  }

  Future<String> getProvidersRootPath() async {
    final directory = await profilesPath;
    return join(directory, 'providers');
  }

  Future<String> getProvidersDirPath(String id) async {
    final directory = await profilesPath;
    return join(directory, 'providers', id);
  }

  Future<String> getProvidersFilePath(
    String id,
    String type,
    String url,
  ) async {
    final directory = await profilesPath;
    return join(directory, 'providers', id, type, url.toMd5());
  }

  Future<String> get tempPath async {
    final directory = await tempDir.future;
    return directory.path;
  }
}

final appPath = AppPath();
