import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

import 'environment.dart';
import 'error.dart';
import 'go_builder.dart';
import 'logging.dart';
import 'options.dart';
import 'rust_builder.dart';
import 'target.dart';
import 'util.dart';

final _log = Logger('build_tool');

String _rootDir = '.';

String _findProjectRoot() {
  var dir = Directory.current;
  while (true) {
    if (File(p.join(dir.path, 'pubspec.yaml')).existsSync() &&
        File(p.join(dir.path, 'core')).existsSync()) {
      return dir.path;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  return Directory.current.path;
}

Future<String> _hostGoArch() async {
  if (Platform.isWindows) {
    final pa = Platform.environment['PROCESSOR_ARCHITECTURE'] ?? 'AMD64';
    return pa.toUpperCase() == 'ARM64' ? 'arm64' : 'amd64';
  }
  final result = await Process.run('uname', ['-m']);
  final machine = (result.stdout as String).trim();
  if (machine == 'aarch64') return 'arm64';
  if (machine == 'x86_64') return 'amd64';
  return machine;
}

abstract class BuildCommand extends Command {
  Future<void> runBuildCommand();

  @override
  Future<void> run() async {
    await runBuildCommand();
  }
}

class BuildAndroidCommand extends BuildCommand {
  BuildAndroidCommand() {
    argParser.addOption(
      'arch',
      valueHelp: 'arm,arm64,amd64',
      help: 'Target architecture (omit to build all)',
    );
    argParser.addOption(
      'target-platform',
      valueHelp: 'android-arm,android-arm64,android-x64',
      help: 'Flutter target platform list (omit to build all)',
    );
  }

  @override
  final name = 'android';

  @override
  final description = 'Build Android Go core (c-shared library)';

  @override
  Future<void> runBuildCommand() async {
    final archName = argResults?['arch'] as String?;
    final flutterTargetPlatforms = argResults?['target-platform'] as String?;
    final config = BuildConfig.load(rootDir: _rootDir);

    final targets = Target.resolveAndroidTargets(
      archName: archName,
      flutterTargetPlatforms: flutterTargetPlatforms,
    );

    final builder = GoBuilder(rootDir: _rootDir, config: config);
    final corePaths = await builder.buildAll(targets);

    _log.info('Build complete: $corePaths');
  }
}

class BuildLinuxCommand extends BuildCommand {
  BuildLinuxCommand() {
    argParser.addOption(
      'arch',
      valueHelp: 'arm64,amd64',
      help: 'Target architecture (default: auto-detect)',
    );
  }

  @override
  final name = 'linux';

  @override
  final description = 'Build Linux Go core (executable)';

  @override
  Future<void> runBuildCommand() async {
    final archName = argResults?['arch'] as String?;
    final config = BuildConfig.load(rootDir: _rootDir);

    final arch = archName ?? await _hostGoArch();
    final targets =
        Target.forPlatform('linux').where((t) => t.goarch == arch).toList();

    if (targets.isEmpty) {
      throw BuildException('Invalid arch: $arch');
    }

    final builder = GoBuilder(rootDir: _rootDir, config: config);
    final corePaths = await builder.buildAll(targets);
    _stageOptionalSeraphBinaries(_rootDir, config.outputDir, 'linux');

    _log.info('Build complete: $corePaths');
  }
}

class BuildWindowsCommand extends BuildCommand {
  BuildWindowsCommand() {
    argParser.addOption(
      'arch',
      valueHelp: 'amd64,arm64',
      help: 'Target architecture (default: auto-detect)',
    );
  }

  @override
  final name = 'windows';

  @override
  final description = 'Build Windows Go core + Rust helper';

  @override
  Future<void> runBuildCommand() async {
    final archName = argResults?['arch'] as String?;
    final debug = Environment.isDebug;
    final config = BuildConfig.load(rootDir: _rootDir);

    final arch = archName ?? await _hostGoArch();
    final targets =
        Target.forPlatform('windows').where((t) => t.goarch == arch).toList();

    if (targets.isEmpty) {
      throw BuildException('Invalid arch: $arch');
    }

    final goBuilder = GoBuilder(rootDir: _rootDir, config: config);
    final corePaths = await goBuilder.buildAll(targets);
    final optionalSeraphPaths = _stageOptionalSeraphBinaries(
      _rootDir,
      config.outputDir,
      'windows',
    );

    _log.info('Build mode: ${debug ? 'debug' : 'release'}');

    if (debug) {
      // A build must never stop a running service. A locked output is an error;
      // use BUILDKIT_OUTPUT_DIR to build alongside the installed helper.
      final rustBuilder = RustBuilder(rootDir: _rootDir, config: config);
      await rustBuilder.build(targets.first, '', release: false);
    } else {
      final coreSha256 = await calcSha256(corePaths.first);
      final extraTokens = <String>[];
      for (final seraphPath in optionalSeraphPaths) {
        extraTokens.add(await calcSha256(seraphPath));
      }
      final rustBuilder = RustBuilder(rootDir: _rootDir, config: config);
      await rustBuilder.build(
        targets.first,
        coreSha256,
        extraTokens: extraTokens,
      );
      final combinedToken = [coreSha256, ...extraTokens].join(',');
      final hashData = jsonEncode({'CORE_SHA256': combinedToken});
      await File(p.join(
        _rootDir,
        config.outputDir,
        'windows',
        'core_sha256.json',
      )).writeAsString(hashData);
      if (Platform.environment['BUILDKIT_OUTPUT_DIR']?.isNotEmpty != true) {
        await File(p.join(_rootDir, 'core_sha256.json'))
            .writeAsString(hashData);
      }
    }

    _log.info('Build complete: $corePaths');
  }
}

class BuildMacosCommand extends BuildCommand {
  BuildMacosCommand() {
    argParser.addOption(
      'arch',
      valueHelp: 'arm64,amd64',
      help: 'Target architecture (default: auto-detect)',
    );
  }

  @override
  final name = 'macos';

  @override
  final description = 'Build macOS Go core (executable)';

  @override
  Future<void> runBuildCommand() async {
    final archName = argResults?['arch'] as String?;
    final config = BuildConfig.load(rootDir: _rootDir);

    final arch = archName ?? await _hostGoArch();
    final targets =
        Target.forPlatform('darwin').where((t) => t.goarch == arch).toList();

    if (targets.isEmpty) {
      throw BuildException('Invalid arch: $arch');
    }

    final builder = GoBuilder(rootDir: _rootDir, config: config);
    final corePaths = await builder.buildAll(targets);
    _stageOptionalSeraphBinaries(_rootDir, config.outputDir, 'macos');

    _log.info('Build complete: $corePaths');
  }
}

List<String> _stageOptionalSeraphBinaries(
  String rootDir,
  String outputDir,
  String platform,
) {
  final destDir = p.join(outputDir, platform);
  ensureDir(destDir);
  final staged = <String>[];

  final envSeraph = (Platform.environment['SERAPH_BIN'] ?? '').trim();
  final pullLatest = Platform.environment['SERAPH_PULL_LATEST'] != '0';
  if (envSeraph.isEmpty && pullLatest) {
    _ensureLatestSiblingSeraph(rootDir, platform);
  }

  String? copyNewestExisting(
    String destName,
    List<String> candidates, {
    String? explicitPath,
    String? syncCachePath,
  }) {
    final destPath = p.join(destDir, destName);
    String? selectedPath;
    if (explicitPath != null &&
        explicitPath.trim().isNotEmpty &&
        File(explicitPath).existsSync()) {
      selectedPath = explicitPath;
    } else {
      DateTime? bestModified;
      for (final candidate in candidates) {
        if (candidate.trim().isEmpty) continue;
        final file = File(candidate);
        if (!file.existsSync()) continue;
        final modified = file.statSync().modified;
        if (bestModified == null || modified.isAfter(bestModified)) {
          bestModified = modified;
          selectedPath = file.path;
        }
      }
    }
    if (selectedPath == null) return null;

    if (p.normalize(p.absolute(selectedPath)) !=
        p.normalize(p.absolute(destPath))) {
      copyFile(selectedPath, destPath);
    }
    if (syncCachePath != null &&
        syncCachePath.trim().isNotEmpty &&
        p.normalize(p.absolute(selectedPath)) !=
            p.normalize(p.absolute(syncCachePath))) {
      final cacheFile = File(syncCachePath);
      final srcModified = File(selectedPath).statSync().modified;
      if (!cacheFile.existsSync() ||
          srcModified.isAfter(cacheFile.statSync().modified)) {
        ensureDir(p.dirname(syncCachePath));
        copyFile(selectedPath, syncCachePath);
      }
    }
    _log.info('Staged optional artifact: $destPath (from $selectedPath)');
    return destPath;
  }

  if (platform == 'windows') {
    final seraphCache = p.join(rootDir, 'libclash', 'windows', 'seraph.exe');
    final seraphDest = copyNewestExisting(
      'seraph.exe',
      [
        p.join(rootDir, '..', 'Seraph', 'target', 'release', 'seraph.exe'),
        p.join(
          rootDir,
          '..',
          'Seraph',
          'dist',
          'windows-amd64-msvc',
          'seraph.exe',
        ),
        p.join(rootDir, '..', 'Seraph', 'dist', 'windows-amd64', 'seraph.exe'),
        seraphCache,
        p.join(destDir, 'seraph.exe'),
      ],
      explicitPath: envSeraph,
      syncCachePath: seraphCache,
    );
    if (seraphDest != null) staged.add(seraphDest);

    final slimCache = p.join(rootDir, 'libclash', 'windows', 'seraph-slim.exe');
    final slimDest = copyNewestExisting(
      'seraph-slim.exe',
      [
        p.join(
          rootDir,
          '..',
          'Seraph',
          'dist',
          'windows-amd64-msvc',
          'seraph-slim.exe',
        ),
        p.join(
          rootDir,
          '..',
          'Seraph',
          'dist',
          'windows-amd64',
          'seraph-slim.exe',
        ),
        slimCache,
        p.join(destDir, 'seraph-slim.exe'),
      ],
      syncCachePath: slimCache,
    );
    if (slimDest != null) staged.add(slimDest);

    final envWintun = (Platform.environment['SERAPH_WINTUN_DLL'] ?? '').trim();
    final wintunCache = p.join(rootDir, 'libclash', 'windows', 'wintun.dll');
    copyNewestExisting(
      'wintun.dll',
      [
        p.join(rootDir, '..', 'Seraph', 'wintun.dll'),
        wintunCache,
        p.join(destDir, 'wintun.dll'),
      ],
      explicitPath: envWintun,
      syncCachePath: wintunCache,
    );
  } else {
    final seraphCache = p.join(rootDir, 'libclash', platform, 'seraph');
    final seraphDest = copyNewestExisting(
      'seraph',
      [
        if (platform == 'macos')
          p.join(rootDir, '..', 'Seraph', 'dist', 'macos-arm64', 'seraph'),
        p.join(rootDir, '..', 'Seraph', 'target', 'release', 'seraph'),
        seraphCache,
        p.join(destDir, 'seraph'),
      ],
      explicitPath: envSeraph,
      syncCachePath: seraphCache,
    );
    if (seraphDest != null) staged.add(seraphDest);
  }
  return staged;
}

void _ensureLatestSiblingSeraph(String rootDir, String platform) {
  final seraphDir = p.join(rootDir, '..', 'Seraph');
  if (!Directory(p.join(seraphDir, '.git')).existsSync()) {
    return;
  }
  final env = <String, String>{
    ...Platform.environment,
    'GIT_TERMINAL_PROMPT': '0',
  };
  try {
    final status = Process.runSync(
      'git',
      ['-C', seraphDir, 'status', '--porcelain'],
      environment: env,
    );
    if (status.exitCode == 0 && (status.stdout as String).trim().isEmpty) {
      _log.info('Pulling latest Seraph kernel source from origin/main...');
      final pull = Process.runSync(
        'git',
        ['-C', seraphDir, '-c', 'http.version=HTTP/1.1', 'pull', '--ff-only', 'origin', 'main'],
        environment: env,
      );
      if (pull.exitCode != 0) {
        _log.warning('Failed to pull Seraph (continuing with local HEAD): ${pull.stderr}');
      }
    } else {
      _log.info('Seraph working tree is dirty; skipping git pull.');
    }

    final headLog = Process.runSync(
      'git',
      ['-C', seraphDir, 'log', '-1', '--format=%ct'],
      environment: env,
    );
    final commitEpoch = int.tryParse((headLog.stdout as String).trim()) ?? 0;

    final candidatePaths = platform == 'windows'
        ? [
            p.join(seraphDir, 'target', 'release', 'seraph.exe'),
            p.join(seraphDir, 'dist', 'windows-amd64-msvc', 'seraph.exe'),
            p.join(seraphDir, 'dist', 'windows-amd64', 'seraph.exe'),
          ]
        : [
            if (platform == 'macos')
              p.join(seraphDir, 'dist', 'macos-arm64', 'seraph'),
            p.join(seraphDir, 'target', 'release', 'seraph'),
          ];
    DateTime? newestModified;
    for (final candidate in candidatePaths) {
      final f = File(candidate);
      if (!f.existsSync()) continue;
      final modified = f.statSync().modified;
      if (newestModified == null || modified.isAfter(newestModified)) {
        newestModified = modified;
      }
    }
    final newestEpoch = newestModified == null
        ? 0
        : newestModified.millisecondsSinceEpoch ~/ 1000;
    if (newestModified == null || newestEpoch < commitEpoch) {
      final cargoCheck = Process.runSync(
        'cargo',
        ['--version'],
        environment: env,
        runInShell: Platform.isWindows,
      );
      if (cargoCheck.exitCode == 0) {
        _log.info('Building latest Seraph release binary in $seraphDir...');
        final build = Process.runSync(
          'cargo',
          ['build', '--release', '--bin', 'seraph'],
          workingDirectory: seraphDir,
          environment: env,
          runInShell: Platform.isWindows,
        );
        if (build.exitCode != 0) {
          _log.warning('cargo build for Seraph failed: ${build.stderr}');
        }
      } else {
        _log.warning('cargo not found; cannot rebuild stale Seraph binary.');
      }
    }
  } catch (e) {
    _log.warning('Failed checking latest Seraph kernel: $e');
  }
}

Future<void> runMain(List<String> args) async {
  try {
    initLogging();

    final runner = CommandRunner('build_tool', 'QuanClash build tool')
      ..argParser.addOption(
        'root-dir',
        valueHelp: '<path>',
        help: 'Project root directory (default: auto-detect)',
      )
      ..addCommand(BuildAndroidCommand())
      ..addCommand(BuildLinuxCommand())
      ..addCommand(BuildWindowsCommand())
      ..addCommand(BuildMacosCommand());

    final topResults = runner.parse(args);
    _rootDir = (topResults['root-dir'] as String?) ?? _findProjectRoot();
    await runner.run(args);
  } on BuildException catch (e) {
    _log.severe(e.toString());
    exit(1);
  } on CommandFailedException catch (e) {
    _log.severe(e.toString());
    exit(1);
  } on UsageException catch (e) {
    stderr.writeln(e.toString());
    exit(1);
  } catch (e, s) {
    _log.severe(kDoubleSeparator);
    _log.severe('Build failed with unexpected error:');
    _log.severe(kSeparator);
    _log.severe('$e');
    _log.severe(kSeparator);
    _log.severe('$s');
    _log.severe(kDoubleSeparator);
    exit(1);
  }
}
