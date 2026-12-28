import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Computes the exact 3-stop sculpted HSB palette used by the macOS native
/// `DynamicBrandIconRenderer.macOSSquircle` so Windows icons match macOS 1:1.
({Color top, Color mid, Color bottom, Color glint, double luminance})
computeMacOsIconPalette(Color accent) {
  final baseHsv = HSVColor.fromColor(accent);
  final luminance =
      0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b;

  final effVal = luminance > 0.80
      ? (baseHsv.value * 0.78).clamp(0.62, 1.0)
      : baseHsv.value;
  final effSat = luminance > 0.80
      ? (baseHsv.saturation < 0.32 ? 0.32 : baseHsv.saturation)
      : baseHsv.saturation;

  double wrapHue(double deg) {
    var x = deg % 360.0;
    if (x < 0) x += 360.0;
    return x;
  }

  final top = HSVColor.fromAHSV(
    1.0,
    wrapHue(baseHsv.hue - 10.0),
    (effSat * 0.86).clamp(0.06, 1.0),
    (effVal * 1.18 > effVal + 0.13 ? effVal * 1.18 : effVal + 0.13)
        .clamp(0.0, 1.0),
  ).toColor();

  final mid = HSVColor.fromAHSV(1.0, baseHsv.hue, effSat, effVal).toColor();

  final bottom = HSVColor.fromAHSV(
    1.0,
    wrapHue(baseHsv.hue + 11.5),
    (effSat * 1.12).clamp(0.0, 1.0),
    (effVal * 0.66).clamp(0.18, 1.0),
  ).toColor();

  final normHue = baseHsv.hue / 360.0;
  final isWarm = (normHue < 0.16 || normHue > 0.88) && effSat > 0.30;
  final glint = isWarm
      ? const Color.fromRGBO(255, 245, 219, 0.56)
      : const Color.fromRGBO(255, 199, 92, 0.62);

  return (
    top: top,
    mid: mid,
    bottom: bottom,
    glint: glint,
    luminance: luminance,
  );
}

/// Dynamically renders the macOS-aligned squircle QuanClash icon tinted with
/// the active accent color and applies it live to the Windows window/taskbar
/// icon (`WM_SETICON`) so changing the accent updates the taskbar icon too.
class WindowsTaskbarIconSync {
  WindowsTaskbarIconSync._();

  static int? _lastSyncedArgb;
  static int _lastBigIcon = 0;
  static int _lastSmallIcon = 0;
  static ui.Image? _cachedSourceIcon;
  static Timer? _debounce;

  static void scheduleSync(Color accent) {
    if (!Platform.isWindows || Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    final argb = accent.toARGB32();
    if (_lastSyncedArgb == argb) {
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 90), () {
      _apply(accent);
    });
  }

  static Future<void> _apply(Color accent) async {
    try {
      final argb = accent.toARGB32();
      final source = await _loadSourceIcon();
      if (source == null) {
        return;
      }
      final pngBytes = await _renderSquirclePng(accent, source, 256);
      if (pngBytes == null) {
        return;
      }
      final icoBytes = _wrapPngAsIco(pngBytes);
      final tempPath = p.join(
        Directory.systemTemp.path,
        'quanclash_accent_${argb.toRadixString(16)}.ico',
      );
      await File(tempPath).writeAsBytes(icoBytes, flush: true);
      if (_setWindowIconsFromFile(tempPath)) {
        _lastSyncedArgb = argb;
      }
    } catch (_) {
      // Never block UI if taskbar icon refresh fails in headless/test runs.
    }
  }

  static Future<ui.Image?> _loadSourceIcon() async {
    if (_cachedSourceIcon != null) {
      return _cachedSourceIcon;
    }
    try {
      final data = await rootBundle.load('assets/images/icon.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      _cachedSourceIcon = frame.image;
      return _cachedSourceIcon;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List?> _renderSquirclePng(
    Color accent,
    ui.Image source,
    int side,
  ) async {
    final s = side.toDouble();
    final pal = computeMacOsIconPalette(accent);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, s, s));

    final inset = s * 0.04;
    final body = Rect.fromLTWH(inset, inset, s - inset * 2, s - inset * 2);
    final rrect = RRect.fromRectAndRadius(
      body,
      Radius.circular(body.width * 0.2237),
    );

    canvas.save();
    canvas.clipRRect(rrect);

    // 1. Sculpted 3-stop diagonal gradient
    canvas.drawRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(body.left + body.width * 0.14, body.top),
          Offset(body.right - body.width * 0.12, body.bottom),
          [pal.top, pal.mid, pal.bottom],
          const [0.0, 0.48, 1.0],
        ),
    );

    // 2. Top-left optical specular bloom
    final bloomCenter = Offset(
      body.left + body.width * 0.28,
      body.top + body.height * 0.24,
    );
    canvas.drawRect(
      body,
      Paint()
        ..shader = ui.Gradient.radial(
          bloomCenter,
          body.width * 0.62,
          [
            const Color.fromRGBO(255, 255, 255, 0.28),
            const Color.fromRGBO(255, 255, 255, 0.0),
          ],
        ),
    );

    // 3. Top-right warm/champagne ambient sunlight glint
    final glintCenter = Offset(
      body.right - body.width * 0.08,
      body.top + body.height * 0.08,
    );
    canvas.drawRect(
      body,
      Paint()
        ..shader = ui.Gradient.radial(
          glintCenter,
          body.width * 0.42,
          [pal.glint, pal.glint.withValues(alpha: 0.0)],
        ),
    );

    // 4. Crisp pure-white cloud extracted from assets/images/icon.png
    final cloudMaskClip = Rect.fromCenter(
      center: body.center.translate(0, body.height * 0.01),
      width: body.width * 0.84,
      height: body.height * 0.84,
    );
    final cloudDraw = body
        .inflate(body.width * 0.075)
        .translate(0, body.height * 0.01);
    final srcRect = Rect.fromLTWH(
      0,
      0,
      source.width.toDouble(),
      source.height.toDouble(),
    );

    // Soft dark lift shadow behind cloud
    canvas.save();
    canvas.clipPath(
      Path()..addOval(cloudMaskClip.translate(0, body.height * 0.025)),
    );
    canvas.drawImageRect(
      source,
      srcRect,
      cloudDraw.translate(0, body.height * 0.025),
      Paint()
        ..filterQuality = FilterQuality.high
        ..imageFilter = ui.ImageFilter.blur(sigmaX: s * 0.022, sigmaY: s * 0.022)
        ..colorFilter = ColorFilter.matrix(<double>[
          0, 0, 0, 0, 0,
          0, 0, 0, 0, 0,
          0, 0, 0, 0, 0,
          0, pal.luminance > 0.74 ? 0.50 : 0.38, 0, 0, -28,
        ]),
    );
    canvas.restore();

    // Pure white cloud silhouette
    canvas.save();
    canvas.clipPath(Path()..addOval(cloudMaskClip));
    canvas.drawImageRect(
      source,
      srcRect,
      cloudDraw,
      Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = const ColorFilter.matrix(<double>[
          0, 0, 0, 0, 255,
          0, 0, 0, 0, 255,
          0, 0, 0, 0, 255,
          0, 1.85, 0, 0, -118,
        ]),
    );
    canvas.restore();

    // 5. Crisp inner glass bevel rim
    canvas.drawRRect(
      rrect.deflate(s * 0.006),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (body.width * 0.012).clamp(1.0, 4.0)
        ..color = const Color.fromRGBO(255, 255, 255, 0.28),
    );
    canvas.restore();

    final picture = recorder.endRecording();
    final image = await picture.toImage(side, side);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return byteData?.buffer.asUint8List();
  }

  /// Wraps a 256×256 PNG payload into a valid Windows `.ico` container.
  static Uint8List _wrapPngAsIco(Uint8List pngBytes) {
    final header = ByteData(22);
    header.setUint16(0, 0, Endian.little); // Reserved
    header.setUint16(2, 1, Endian.little); // Type = 1 (ICO)
    header.setUint16(4, 1, Endian.little); // Count = 1 image
    header.setUint8(6, 0); // Width 0 => 256px
    header.setUint8(7, 0); // Height 0 => 256px
    header.setUint8(8, 0); // Color count
    header.setUint8(9, 0); // Reserved
    header.setUint16(10, 1, Endian.little); // Color planes
    header.setUint16(12, 32, Endian.little); // Bits per pixel
    header.setUint32(14, pngBytes.length, Endian.little); // Payload size
    header.setUint32(18, 22, Endian.little); // Offset to PNG bytes
    final out = Uint8List(22 + pngBytes.length);
    out.setRange(0, 22, header.buffer.asUint8List());
    out.setRange(22, out.length, pngBytes);
    return out;
  }

  static bool _setWindowIconsFromFile(String icoPath) {
    final user32 = DynamicLibrary.open('user32.dll');
    final findWindowW = user32.lookupFunction<
      IntPtr Function(Pointer<Utf16>, Pointer<Utf16>),
      int Function(Pointer<Utf16>, Pointer<Utf16>)
    >('FindWindowW');
    final loadImageW = user32.lookupFunction<
      IntPtr Function(IntPtr, Pointer<Utf16>, Uint32, Int32, Int32, Uint32),
      int Function(int, Pointer<Utf16>, int, int, int, int)
    >('LoadImageW');
    final sendMessageW = user32.lookupFunction<
      IntPtr Function(IntPtr, Uint32, IntPtr, IntPtr),
      int Function(int, int, int, int)
    >('SendMessageW');
    final destroyIcon = user32.lookupFunction<
      Int32 Function(IntPtr),
      int Function(int)
    >('DestroyIcon');

    final classPtr = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16();
    final titlePtr = 'QuanClash'.toNativeUtf16();
    final pathPtr = icoPath.toNativeUtf16();
    try {
      var hwnd = findWindowW(classPtr, titlePtr);
      if (hwnd == 0) {
        hwnd = findWindowW(nullptr, titlePtr);
      }
      if (hwnd == 0) {
        return false;
      }
      const imageIcon = 1;
      const lrLoadFromFile = 0x00000010;
      const wmSetIcon = 0x0080;
      const iconSmall = 0;
      const iconBig = 1;

      final hBig = loadImageW(0, pathPtr, imageIcon, 64, 64, lrLoadFromFile);
      final hSmall = loadImageW(0, pathPtr, imageIcon, 32, 32, lrLoadFromFile);
      if (hBig != 0) {
        sendMessageW(hwnd, wmSetIcon, iconBig, hBig);
        if (_lastBigIcon != 0) destroyIcon(_lastBigIcon);
        _lastBigIcon = hBig;
      }
      if (hSmall != 0) {
        sendMessageW(hwnd, wmSetIcon, iconSmall, hSmall);
        if (_lastSmallIcon != 0) destroyIcon(_lastSmallIcon);
        _lastSmallIcon = hSmall;
      }
      return hBig != 0 || hSmall != 0;
    } finally {
      calloc.free(classPtr);
      calloc.free(titlePtr);
      calloc.free(pathPtr);
    }
  }
}
