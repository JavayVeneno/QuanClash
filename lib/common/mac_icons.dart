import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:window_ext/window_ext.dart';

import 'quanx_icons.dart';
import 'system.dart';

/// Native macOS SF Symbols rendered directly by AppKit (`NSImage(systemSymbolName:)`)
/// at 2× Retina and tinted with Flutter `BlendMode.srcIn` so every icon matches
/// Apple macOS 26 Tahoe optical stroke weight and geometry.
class MacSFSymbols {
  const MacSFSymbols._();

  static const String dashboard = 'speedometer';
  static const String proxies = 'globe';
  static const String profiles = 'folder';
  static const String appFlow = 'arrow.triangle.branch';
  static const String connections = 'waveform.path.ecg';
  static const String requests = 'arrow.up.arrow.down';
  static const String logs = 'doc.text';
  static const String settings = 'gearshape';
  static const String sidebar = 'sidebar.left';
  static const String search = 'magnifyingglass';
  static const String delayTest = 'bolt.fill';
  static const String locate = 'scope';
  static const String viewMode = 'eye';
  static const String grid = 'square.grid.2x2';
  static const String list = 'list.bullet';
  static const String chain = 'link';
  static const String quality = 'checkmark.shield';
  static const String sliders = 'slider.horizontal.3';
  static const String more = 'ellipsis';
  static const String network = 'network';
  static const String power = 'power';
  static const String play = 'play.fill';
  static const String pause = 'pause.fill';
  static const String plus = 'plus';
  static const String close = 'xmark';
  static const String check = 'checkmark';
  static const String trash = 'trash';

  /// Maps legacy `QuanXIcons` / Material `IconData` to crisp native SF Symbols
  /// so shared widgets (Dashboard tiles, dialogs, popups) automatically upgrade
  /// on macOS without touching Windows/Android.
  static String? fromIconData(IconData icon) {
    if (icon == QuanXIcons.search) return search;
    if (icon == QuanXIcons.zap) return delayTest;
    if (icon == QuanXIcons.locate) return locate;
    if (icon == QuanXIcons.eye) return viewMode;
    if (icon == QuanXIcons.ellipsisVertical) return more;
    if (icon == QuanXIcons.slidersHorizontal) return sliders;
    if (icon == QuanXIcons.shield) return quality;
    if (icon == QuanXIcons.chartLine) return network;
    if (icon == QuanXIcons.shuffle) return proxies;
    if (icon == QuanXIcons.globe) return proxies;
    if (icon == QuanXIcons.gauge) return dashboard;
    if (icon == QuanXIcons.activity) return connections;
    if (icon == QuanXIcons.split) return appFlow;
    if (icon == QuanXIcons.settings) return settings;
    if (icon == QuanXIcons.x) return close;
    if (icon == QuanXIcons.check) return check;
    if (icon == QuanXIcons.list) return list;
    if (icon == QuanXIcons.listChecks) return list;
    if (icon == QuanXIcons.plus) return plus;
    if (icon == QuanXIcons.trash2) return trash;
    return null;
  }
}

class _SFSymbolCache {
  static final Map<String, Uint8List?> _bytes = {};
  static final Map<String, Future<Uint8List?>> _pending = {};

  static Uint8List? getSync(String key) => _bytes[key];

  static bool hasKey(String key) => _bytes.containsKey(key);

  static Future<Uint8List?> load(
    String name,
    double size,
    String weight,
  ) {
    final key = '${name}_${size.round()}_$weight';
    if (_bytes.containsKey(key)) {
      return Future.value(_bytes[key]);
    }
    return _pending.putIfAbsent(key, () async {
      final bytes = await windowExtManager.renderSFSymbol(
        name,
        size: size,
        weight: weight,
      );
      _bytes[key] = bytes;
      _pending.remove(key);
      return bytes;
    });
  }
}

/// Renders a crisp native macOS SF Symbol on macOS, automatically inheriting
/// `IconTheme` color and size, with instant fallback to [fallback] on non-macOS
/// platforms or during the 1-frame async load.
class MacIcon extends StatefulWidget {
  const MacIcon(
    this.symbol, {
    super.key,
    required this.fallback,
    this.size,
    this.color,
    this.weight = 'medium',
  });

  final String symbol;
  final IconData fallback;
  final double? size;
  final Color? color;
  final String weight;

  @override
  State<MacIcon> createState() => _MacIconState();
}

class _MacIconState extends State<MacIcon> {
  Uint8List? _bytes;

  String _cacheKey(double effectiveSize) =>
      '${widget.symbol}_${effectiveSize.round()}_${widget.weight}';

  void _ensureLoaded(double effectiveSize) {
    if (!system.isMacOS) return;
    final key = _cacheKey(effectiveSize);
    if (_SFSymbolCache.hasKey(key)) {
      _bytes = _SFSymbolCache.getSync(key);
      return;
    }
    _SFSymbolCache.load(widget.symbol, effectiveSize, widget.weight).then((
      data,
    ) {
      if (mounted && data != null) {
        setState(() => _bytes = data);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MacIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol != widget.symbol ||
        oldWidget.size != widget.size ||
        oldWidget.weight != widget.weight) {
      _bytes = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final effectiveSize = widget.size ?? iconTheme.size ?? 16.0;
    final effectiveColor = widget.color ?? iconTheme.color;

    if (!system.isMacOS) {
      return Icon(widget.fallback, size: effectiveSize, color: effectiveColor);
    }

    final key = _cacheKey(effectiveSize);
    final bytes = _bytes ?? _SFSymbolCache.getSync(key);
    if (bytes == null) {
      _ensureLoaded(effectiveSize);
      return Icon(widget.fallback, size: effectiveSize, color: effectiveColor);
    }

    final boxSize = effectiveSize + 4.0;
    return SizedBox(
      width: effectiveSize,
      height: effectiveSize,
      child: OverflowBox(
        maxWidth: boxSize,
        maxHeight: boxSize,
        child: Image.memory(
          bytes,
          width: boxSize,
          height: boxSize,
          color: effectiveColor,
          colorBlendMode: BlendMode.srcIn,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}
