import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'window_ext_listener.dart';

class MacOSWindowVisualState {
  const MacOSWindowVisualState({
    required this.isKeyWindow,
    required this.reduceTransparency,
    this.osMajorVersion = 15,
    this.windowCornerRadius = 12.0,
  });

  final bool isKeyWindow;
  final bool reduceTransparency;
  final int osMajorVersion;
  final double windowCornerRadius;
}

class WindowExtManager {
  WindowExtManager._() {
    _channel.setMethodCallHandler(_methodCallHandler);
  }

  static final WindowExtManager instance = WindowExtManager._();

  final MethodChannel _channel = const MethodChannel('window_ext');

  final ObserverList<WindowExtListener> _listeners =
      ObserverList<WindowExtListener>();

  Future<void> _methodCallHandler(MethodCall call) async {
    for (final WindowExtListener listener in _listeners) {
      switch (call.method) {
        case "taskbarCreated":
          listener.onTaskbarCreated();
          break;
        case "shouldTerminate":
          listener.onShouldTerminate();
          break;
        case "windowKeyStateChanged":
          final args = call.arguments as Map<Object?, Object?>?;
          final isKey = (args?['isKeyWindow'] as bool?) ?? true;
          listener.onWindowKeyStateChanged(isKey);
          break;
        case "reduceTransparencyChanged":
          final args = call.arguments as Map<Object?, Object?>?;
          final reduced = (args?['reduceTransparency'] as bool?) ?? false;
          listener.onReduceTransparencyChanged(reduced);
          break;
      }
    }
  }

  bool get hasListeners {
    return _listeners.isNotEmpty;
  }

  void addListener(WindowExtListener listener) {
    _listeners.add(listener);
  }

  void removeListener(WindowExtListener listener) {
    _listeners.remove(listener);
  }

  Future<void> setWindowCornerPreference({required bool round}) async {
    await _channel.invokeMethod('setWindowCornerPreference', {
      'round': round,
    });
  }

  Future<bool> configureMacOSGlass({
    double titlebarHeight = 52,
    double sidebarWidth = 220,
    double? railMargin,
    String material = 'underWindowBackground',
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('configureMacOSGlass', {
        'titlebarHeight': titlebarHeight,
        'sidebarWidth': sidebarWidth,
        if (railMargin != null) 'railMargin': railMargin,
        'material': material,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setSidebarWidth(double width) async {
    try {
      await _channel.invokeMethod('setSidebarWidth', {'width': width});
    } catch (_) {}
  }

  Future<void> setWindowMaterial({
    String material = 'underWindowBackground',
    String sidebarMaterial = 'sidebar',
    bool alwaysActive = false,
  }) async {
    try {
      await _channel.invokeMethod('setWindowMaterial', {
        'material': material,
        'sidebarMaterial': sidebarMaterial,
        'alwaysActive': alwaysActive,
      });
    } catch (_) {}
  }

  Future<MacOSWindowVisualState> getWindowVisualState() async {
    try {
      final res = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getWindowVisualState',
      );
      return MacOSWindowVisualState(
        isKeyWindow: (res?['isKeyWindow'] as bool?) ?? true,
        reduceTransparency: (res?['reduceTransparency'] as bool?) ?? false,
        osMajorVersion: (res?['osMajorVersion'] as num?)?.toInt() ?? 15,
        windowCornerRadius:
            (res?['windowCornerRadius'] as num?)?.toDouble() ?? 12.0,
      );
    } catch (_) {
      return const MacOSWindowVisualState(
        isKeyWindow: true,
        reduceTransparency: false,
      );
    }
  }

  Future<Uint8List?> renderSFSymbol(
    String name, {
    double size = 16,
    String weight = 'medium',
  }) async {
    try {
      return await _channel.invokeMethod<Uint8List>('renderSFSymbol', {
        'name': name,
        'size': size,
        'weight': weight,
      });
    } catch (_) {
      return null;
    }
  }

  Future<Rect?> getMenuBarAnchor({
    required double width,
    required double height,
    double topOffset = 6,
  }) async {
    try {
      final res = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getMenuBarAnchor',
        {
          'width': width,
          'height': height,
          'topOffset': topOffset,
        },
      );
      if (res == null) return null;
      final x = (res['x'] as num?)?.toDouble();
      final y = (res['y'] as num?)?.toDouble();
      final w = (res['width'] as num?)?.toDouble();
      final h = (res['height'] as num?)?.toDouble();
      if (x == null || y == null || w == null || h == null) return null;
      return Rect.fromLTWH(x, y, w, h);
    } catch (_) {
      return null;
    }
  }
}

final windowExtManager = WindowExtManager.instance;
