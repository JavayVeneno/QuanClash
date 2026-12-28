import 'dart:math' as math;

import 'package:quanclash/common/common.dart';
import 'package:quanclash/manager/window_manager.dart';
import 'package:quanclash/views/settings/settings_style.dart';
import 'package:flutter/material.dart';

/// 5 curated macOS accent presets matching the native macOS client 1:1.
const List<int> kMacOsAccentPresets = [
  0xFF6C5CE7, // Indigo
  0xFF007AFF, // Ocean Blue
  0xFF10B981, // Emerald
  0xFFF97316, // Sunset Orange
  0xFFEC4899, // Rose Pink
];

/// Sculpted 3D refractive glass sphere matching macOS Settings accent orbs.
class SpatialAccentOrb extends StatefulWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const SpatialAccentOrb({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  State<SpatialAccentOrb> createState() => _SpatialAccentOrbState();
}

class _SpatialAccentOrbState extends State<SpatialAccentOrb> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _hovered ? 1.10 : 1.0,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.selected)
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.color,
                        width: 2.0,
                      ),
                    ),
                  ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.36, -0.44),
                      radius: 0.92,
                      colors: [
                        Colors.white.withValues(alpha: 0.78),
                        widget.color,
                        Color.lerp(widget.color, Colors.black, 0.34)!,
                      ],
                      stops: const [0.0, 0.48, 1.0],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.color.withValues(
                          alpha: widget.selected ? 0.52 : 0.34,
                        ),
                        blurRadius: widget.selected ? 10 : 7,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
                // Specular glass catchlight ellipse
                Transform.translate(
                  offset: const Offset(-4.5, -7.2),
                  child: Transform.rotate(
                    angle: -24 * math.pi / 180,
                    child: Container(
                      width: 10.5,
                      height: 5.5,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.86),
                            Colors.white.withValues(alpha: 0.05),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 6th chromatic rainbow `+` glass orb triggering the Spatial Custom Color Picker.
class CustomColorOrbButton extends StatefulWidget {
  final Color currentColor;
  final bool isCustomActive;
  final ValueChanged<int> onColorSelected;
  final VoidCallback onResetDefault;

  const CustomColorOrbButton({
    super.key,
    required this.currentColor,
    required this.isCustomActive,
    required this.onColorSelected,
    required this.onResetDefault,
  });

  @override
  State<CustomColorOrbButton> createState() => _CustomColorOrbButtonState();
}

class _CustomColorOrbButtonState extends State<CustomColorOrbButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    return Tooltip(
      message: l10n.settingsCustomColor,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: () {
            showSpatialColorPickerModal(
              context,
              initialColor: widget.currentColor,
              isCustomActive: widget.isCustomActive,
              onChanged: widget.onColorSelected,
              onReset: widget.onResetDefault,
            );
          },
          child: AnimatedScale(
            scale: _hovered ? 1.10 : 1.0,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (widget.isCustomActive)
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            Color(0xFFFF5F6D),
                            Color(0xFFF59E0B),
                            Color(0xFF10B981),
                            Color(0xFF0EA5E9),
                            Color(0xFF8B5CF6),
                            Color(0xFFEC4899),
                            Color(0xFFFF5F6D),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: SettingsPalette.surface(context),
                          ),
                        ),
                      ),
                    ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: widget.isCustomActive
                          ? RadialGradient(
                              center: const Alignment(-0.36, -0.44),
                              radius: 0.92,
                              colors: [
                                Colors.white.withValues(alpha: 0.78),
                                widget.currentColor,
                                Color.lerp(
                                  widget.currentColor,
                                  Colors.black,
                                  0.32,
                                )!,
                              ],
                              stops: const [0.0, 0.48, 1.0],
                            )
                          : const SweepGradient(
                              colors: [
                                Color(0xFFFF5F6D),
                                Color(0xFFFFC371),
                                Color(0xFF34D399),
                                Color(0xFF38BDF8),
                                Color(0xFF6366F1),
                                Color(0xFFEC4899),
                                Color(0xFFFF5F6D),
                              ],
                            ),
                      boxShadow: [
                        BoxShadow(
                          color: (widget.isCustomActive
                                  ? widget.currentColor
                                  : SettingsPalette.accent(context))
                              .withValues(alpha: 0.36),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: widget.isCustomActive
                        ? null
                        : Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: const Alignment(-0.36, -0.44),
                                radius: 0.92,
                                colors: [
                                  Colors.white.withValues(alpha: 0.55),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.22),
                                ],
                              ),
                            ),
                          ),
                  ),
                  // Specular glass catchlight
                  Transform.translate(
                    offset: const Offset(-4.5, -7.2),
                    child: Transform.rotate(
                      angle: -24 * math.pi / 180,
                      child: Container(
                        width: 10,
                        height: 5.2,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.84),
                              Colors.white.withValues(alpha: 0.05),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!widget.isCustomActive)
                    const Icon(
                      QuanXIcons.plus,
                      size: 13,
                      color: Colors.white,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the interactive macOS-aligned HSB + Hex custom accent color picker modal.
Future<void> showSpatialColorPickerModal(
  BuildContext context, {
  required Color initialColor,
  required bool isCustomActive,
  required ValueChanged<int> onChanged,
  required VoidCallback onReset,
}) {
  final l10n = context.appLocalizations;
  return showSettingsModal(
    context,
    title: l10n.settingsCustomColor,
    subtitle: l10n.settingsAccentColorDesc,
    width: 340,
    child: _SpatialColorPickerBody(
      initialColor: initialColor,
      isCustomActive: isCustomActive,
      onChanged: onChanged,
      onReset: onReset,
    ),
  );
}

class _SpatialColorPickerBody extends StatefulWidget {
  final Color initialColor;
  final bool isCustomActive;
  final ValueChanged<int> onChanged;
  final VoidCallback onReset;

  const _SpatialColorPickerBody({
    required this.initialColor,
    required this.isCustomActive,
    required this.onChanged,
    required this.onReset,
  });

  @override
  State<_SpatialColorPickerBody> createState() =>
      _SpatialColorPickerBodyState();
}

class _SpatialColorPickerBodyState extends State<_SpatialColorPickerBody> {
  static const _curatedSwatches = <int>[
    0xFF5856D6,
    0xFF007AFF,
    0xFF06B6D4,
    0xFF14B8A6,
    0xFF10B981,
    0xFFF59E0B,
    0xFFF43F5E,
    0xFFEC4899,
  ];

  late HSVColor _hsv;
  late final TextEditingController _hexController;
  bool _hexInvalid = false;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
    _hexController = TextEditingController(text: _formatHex(_hsv.toColor()));
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  String _formatHex(Color c) {
    final rgb = c.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Color? _parseHex(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('#')) {
      cleaned = cleaned.substring(1);
    }
    if (cleaned.length == 3) {
      cleaned = cleaned.split('').map((c) => '$c$c').join();
    }
    if (cleaned.length != 6) {
      return null;
    }
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) {
      return null;
    }
    return Color(0xFF000000 | value);
  }

  void _updateHsv(HSVColor next) {
    setState(() {
      _hsv = next;
      _hexInvalid = false;
      final hex = _formatHex(next.toColor());
      if (_hexController.text != hex) {
        _hexController.text = hex;
      }
    });
    widget.onChanged(next.toColor().toARGB32());
  }

  void _commitHex() {
    final parsed = _parseHex(_hexController.text);
    if (parsed == null) {
      setState(() => _hexInvalid = true);
      return;
    }
    _updateHsv(HSVColor.fromColor(parsed));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final activeColor = _hsv.toColor();
    final pureHueColor = HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live AppIcon + Hex preview + Reset
        Row(
          children: [
            AppIcon(size: 38, accentColor: activeColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatHex(activeColor),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: SettingsPalette.text1(context),
                    ),
                  ),
                  Text(
                    l10n.settingsCustomColor,
                    style: TextStyle(
                      fontSize: 11,
                      color: SettingsPalette.text3(context),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.isCustomActive)
              SettingsGhostButton(
                label: l10n.settingsCustomColorReset,
                onPressed: () {
                  widget.onReset();
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
        const SizedBox(height: 14),

        // 2D Saturation × Brightness Canvas
        SizedBox(
          height: 150,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth.clamp(1.0, double.infinity);
              final h = constraints.maxHeight.clamp(1.0, double.infinity);
              void handlePoint(Offset local) {
                final s = (local.dx / w).clamp(0.0, 1.0);
                final v = (1.0 - local.dy / h).clamp(0.0, 1.0);
                _updateHsv(_hsv.withSaturation(s).withValue(v));
              }

              return GestureDetector(
                onPanDown: (d) => handlePoint(d.localPosition),
                onPanUpdate: (d) => handlePoint(d.localPosition),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: pureHueColor)),
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.white, Color(0x00FFFFFF)],
                            ),
                          ),
                        ),
                      ),
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: (_hsv.saturation * w - 9).clamp(0.0, w - 18),
                        top: ((1.0 - _hsv.value) * h - 9).clamp(0.0, h - 18),
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: activeColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.38),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Continuous Rainbow Hue Slider
        SizedBox(
          height: 22,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth.clamp(1.0, double.infinity);
              void handleHue(Offset local) {
                final hue = ((local.dx / w).clamp(0.0, 0.999)) * 360.0;
                _updateHsv(_hsv.withHue(hue));
              }

              final thumbX = ((_hsv.hue / 360.0) * w).clamp(9.0, w - 9.0);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanDown: (d) => handleHue(d.localPosition),
                onPanUpdate: (d) => handleHue(d.localPosition),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 12,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFFF0000),
                            Color(0xFFFFFF00),
                            Color(0xFF00FF00),
                            Color(0xFF00FFFF),
                            Color(0xFF0000FF),
                            Color(0xFFFF00FF),
                            Color(0xFFFF0000),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.10),
                          width: 0.6,
                        ),
                      ),
                    ),
                    Positioned(
                      left: thumbX - 9,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: pureHueColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 4,
                              offset: const Offset(0, 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // 8 Curated Quick Swatches
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final swatch in _curatedSwatches)
              GestureDetector(
                onTap: () => _updateHsv(HSVColor.fromColor(Color(swatch))),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Color(swatch),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: activeColor.toARGB32() == swatch
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.35),
                      width: activeColor.toARGB32() == swatch ? 2 : 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(swatch).withValues(alpha: 0.35),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Direct HEX Input + Apply Button
        Row(
          children: [
            Text(
              'HEX',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: SettingsPalette.text3(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey('custom-color-hex-input'),
                controller: _hexController,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12.5,
                  color: SettingsPalette.text1(context),
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  filled: true,
                  fillColor: SettingsPalette.fieldColor(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(
                      color: _hexInvalid
                          ? context.quanX.danger
                          : SettingsPalette.borderColor(context),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(
                      color: _hexInvalid
                          ? context.quanX.danger
                          : SettingsPalette.borderColor(context),
                    ),
                  ),
                ),
                onSubmitted: (_) => _commitHex(),
                onChanged: (value) {
                  final parsed = _parseHex(value);
                  if (parsed != null) {
                    setState(() {
                      _hsv = HSVColor.fromColor(parsed);
                      _hexInvalid = false;
                    });
                    widget.onChanged(parsed.toARGB32());
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () {
                _commitHex();
                if (!_hexInvalid) {
                  Navigator.of(context).pop();
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: activeColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: Text(l10n.settingsCustomColorApply),
            ),
          ],
        ),
      ],
    );
  }
}
