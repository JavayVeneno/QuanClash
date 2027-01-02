import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/core.dart';

import 'interface.dart';
import 'transport.dart';

class CoreService extends CoreHandlerInterface {
  static CoreService? _instance;

  late final IPCCoreTransport _transport;

  Completer<bool> _shutdownCompleter = Completer();

  final Map<String, Completer> _callbackCompleterMap = {};

  Process? _process;

  CoreEngine _activeEngine = CoreEngine.mihomo;

  String? _activeCorePath;

  CoreEngine get activeEngine => _activeEngine;

  String get activeCorePath => _activeCorePath ?? appPath.defaultCorePath;

  void configureEngine(CoreEngine engine, {String? corePath}) {
    _activeEngine = engine;
    if (corePath != null && corePath.trim().isNotEmpty) {
      _activeCorePath = corePath.trim();
    } else {
      _activeCorePath = appPath.resolveCorePath(engine) ?? appPath.defaultCorePath;
    }
  }

  factory CoreService() {
    _instance ??= CoreService._internal();
    return _instance!;
  }

  CoreService._internal() {
    _transport = IPCCoreTransport(
      address: system.isWindows ? windowsPipeName : unixSocketPath,
    );
    _initServer();
  }

  Future<void> handleResult(ActionResult result) async {
    // Drop the entry as soon as the response arrives. Connection snapshots can
    // be large; keeping them until the timeout watchdog fired retained them for
    // minutes and dominated the UI isolate's RSS.
    final id = result.id;
    final completer = id == null || id.isEmpty
        ? null
        : _callbackCompleterMap.remove(id);
    final data = await parasResult(result);
    if (id?.isEmpty == true) {
      coreEventManager.sendEvent(CoreEvent.fromJson(result.data));
    }
    if (completer?.isCompleted == true) {
      return;
    }
    completer?.complete(data);
  }

  Future<void> _initServer() async {
    await _transport.init();

    _transport.onDisconnect = () {
      _handleInvokeCrashEvent();
      if (!_shutdownCompleter.isCompleted) {
        _shutdownCompleter.complete(true);
      }
    };

    _transport.dataStream
        .transform(uint8ListToListIntConverter)
        .transform(utf8.decoder)
        .listen(
          (data) async {
            try {
              final dataJson = await data.trim().commonToJSON<dynamic>();
              handleResult(ActionResult.fromJson(dataJson));
            } catch (e) {
              commonPrint.log(
                'Failed to parse transport data: $e',
                logLevel: LogLevel.error,
              );
            }
          },
          onError: (error) {
            commonPrint.log(
              'Transport data stream error: $error',
              logLevel: LogLevel.error,
            );
          },
        );
  }

  void _handleInvokeCrashEvent() {
    coreEventManager.sendEvent(
      const CoreEvent(type: CoreEventType.crash, data: 'core done'),
    );
  }

  Future<String> start() async {
    if (_process != null) {
      await shutdown(false);
    }
    final binaryPath = activeCorePath;
    if (!File(binaryPath).existsSync()) {
      final msg = 'Core binary not found: $binaryPath';
      commonPrint.log(msg, logLevel: LogLevel.error);
      _handleInvokeCrashEvent();
      return msg;
    }
    if (system.isWindows && await system.checkIsAdmin()) {
      final isSuccess = await request.startCoreByHelper(
        _transport.address,
        corePath: binaryPath,
      );
      if (isSuccess) {
        try {
          await _transport.connectionCompleter.future.timeout(
            const Duration(seconds: 10),
          );
          return '';
        } on TimeoutException {
          commonPrint.log(
            'Helper started core but IPC connection timed out',
            logLevel: LogLevel.warning,
          );
          await request.stopCoreByHelper();
        }
      } else {
        commonPrint.log(
          'Helper rejected $binaryPath; falling back to direct process start',
          logLevel: LogLevel.warning,
        );
      }
    }
    try {
      _process = await Process.start(binaryPath, [_transport.address]);
    } catch (e) {
      final msg = 'Failed to start core process ($binaryPath): $e';
      commonPrint.log(msg, logLevel: LogLevel.error);
      _handleInvokeCrashEvent();
      return msg;
    }
    final proc = _process!;
    proc.stdout.listen((_) {});
    proc.stderr.listen((e) {
      final error = utf8.decode(e, allowMalformed: true);
      if (error.isNotEmpty) {
        commonPrint.log(error, logLevel: LogLevel.warning);
      }
    });
    final exitCompleter = Completer<int>();
    unawaited(
      proc.exitCode.then((code) {
        if (!exitCompleter.isCompleted) {
          exitCompleter.complete(code);
        }
      }),
    );
    try {
      final result = await Future.any<Object?>([
        _transport.connectionCompleter.future.then<Object?>((_) => 'ok'),
        exitCompleter.future.then<Object?>((code) => code),
      ]).timeout(const Duration(seconds: 10));
      if (result is int) {
        final msg = 'Core process exited before IPC connect (code: $result)';
        commonPrint.log(msg, logLevel: LogLevel.error);
        _process = null;
        _handleInvokeCrashEvent();
        return msg;
      }
      return '';
    } on TimeoutException {
      final msg = 'Timed out waiting for core IPC connection: $binaryPath';
      commonPrint.log(msg, logLevel: LogLevel.error);
      _process?.kill();
      _process = null;
      _handleInvokeCrashEvent();
      return msg;
    }
  }

  @override
  FutureOr<bool> destroy() async {
    await shutdown(false);
    await _transport.close();
    return true;
  }

  Future<void> sendMessage(String message) async {
    await _transport.connectionCompleter.future;
    _transport.send(message);
  }

  @override
  Future<bool> shutdown(bool isUser) async {
    _shutdownCompleter = Completer();
    if (_transport.connectionCompleter.isCompleted) {
      try {
        await invoke<bool>(
          method: ActionMethod.shutdown,
          timeout: const Duration(milliseconds: 600),
        );
      } catch (_) {}
    }
    if (system.isWindows) {
      await request.stopCoreByHelper();
    }
    _transport.disconnected();
    _process?.kill();
    _process = null;
    _clearCompleter();
    if (isUser) {
      return _shutdownCompleter.future;
    } else {
      return true;
    }
  }

  void _clearCompleter() {
    for (final completer in _callbackCompleterMap.values) {
      completer.safeCompleter(null);
    }
    _callbackCompleterMap.clear();
  }

  @override
  Future<String> preload() {
    return start();
  }

  @override
  Future<T?> invoke<T>({
    required ActionMethod method,
    dynamic data,
    Duration? timeout,
  }) async {
    final id = '${method.name}#${utils.id}';
    final completer = Completer<T?>();
    _callbackCompleterMap[id] = completer;
    sendMessage(json.encode(Action(id: id, method: method, data: data)));
    return completer.future.withTimeout(
      timeout: timeout,
      onLast: () {
        final completer = _callbackCompleterMap[id];
        completer?.safeCompleter(null);
        _callbackCompleterMap.remove(id);
      },
      tag: id,
      onTimeout: () => null,
    );
  }

  @override
  Completer get completer => _transport.connectionCompleter;

  @override
  int? get coreProcessPid => _process?.pid;
}

final coreService = system.isDesktop ? CoreService() : null;
