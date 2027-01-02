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

  String? copyFirstExisting(String destName, List<String> candidates) {
    final destPath = p.join(destDir, destName);
    for (final candidate in candidates) {
      if (candidate.trim().isEmpty) continue;
      final file = File(candidate);
      if (!file.existsSync()) continue;
      if (p.normalize(p.absolute(file.path)) !=
          p.normalize(p.absolute(destPath))) {
        copyFile(file.path, destPath);
      }
      _log.info('Staged optional artifact: $destPath');
      return destPath;
    }
    return null;
  }

  final envSeraph = Platform.environment['SERAPH_BIN'] ?? '';
  if (platform == 'windows') {
    final seraphDest = copyFirstExisting('seraph.exe', [
      envSeraph,
      p.join(destDir, 'seraph.exe'),
      p.join(rootDir, 'libclash', 'windows', 'seraph.exe'),
      p.join(rootDir, '..', 'Seraph', 'dist', 'windows-amd64-msvc', 'seraph.exe'),
      p.join(rootDir, '..', 'Seraph', 'dist', 'windows-amd64', 'seraph.exe'),
    ]);
    if (seraphDest != null) staged.add(seraphDest);

    final slimDest = copyFirstExisting('seraph-slim.exe', [
      p.join(destDir, 'seraph-slim.exe'),
      p.join(rootDir, 'libclash', 'windows', 'seraph-slim.exe'),
      p.join(rootDir, '..', 'Seraph', 'dist', 'windows-amd64-msvc', 'seraph-slim.exe'),
      p.join(rootDir, '..', 'Seraph', 'dist', 'windows-amd64', 'seraph-slim.exe'),
    ]);
    if (slimDest != null) staged.add(slimDest);

    final envWintun = Platform.environment['SERAPH_WINTUN_DLL'] ?? '';
    copyFirstExisting('wintun.dll', [
      envWintun,
      p.join(destDir, 'wintun.dll'),
      p.join(rootDir, 'libclash', 'windows', 'wintun.dll'),
      p.join(rootDir, '..', 'Seraph', 'wintun.dll'),
    ]);
  } else {
    final seraphDest = copyFirstExisting('seraph', [
      envSeraph,
      p.join(destDir, 'seraph'),
      p.join(rootDir, 'libclash', platform, 'seraph'),
      p.join(rootDir, '..', 'Seraph', 'target', 'release', 'seraph'),
    ]);
    if (seraphDest != null) staged.add(seraphDest);
  }
  return staged;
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
