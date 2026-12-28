import 'dart:ui' as ui;

import 'package:quanclash/common/common.dart';
import 'package:quanclash/widgets/liquid_controls.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 设置页设计令牌：品牌紫、浅紫底座与浅灰紫背景。
class SettingsPalette {
  const SettingsPalette._();

  static const primary = Color(0xFF7B61FF);
  static const primarySoft = Color(0xFFF5F3FF);
  static const background = Color(0xFFF9FAFB);
  static const backgroundTop = Color(0xFFF4F1FF);
  static const border = Color(0xFFF1F1F5);
  static const field = Color(0xFFF3F4F6);
  static const textPrimary = Color(0xFF1C1C1E);
  static const textSecondary = Color(0xFF6B6B70);
  static const textTertiary = Color(0xFF8E8E93);
  static const textQuaternary = Color(0xFFA0A0A8);
  static const darkBackground = Color(0xFF0F0F12);
  static const darkSurface = Color(0xFF1E1E24);
  static const darkBorder = Color(0xFF2A2A32);
  static const darkField = Color(0xFF26262E);

  /// 动态全局强调色：跟随主题强调色实时联动。
  static Color accent(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  static bool isDark(BuildContext context) =>
      Theme.brightnessOf(context) == Brightness.dark;

  static Color surface(BuildContext context) =>
      isDark(context) ? darkSurface : Colors.white;

  static Color pageBackground(BuildContext context) =>
      isDark(context) ? darkBackground : background;

  static Color pageGradientTop(BuildContext context) => Color.alphaBlend(
    accent(context).withValues(alpha: isDark(context) ? 0.12 : 0.06),
    pageBackground(context),
  );

  static Color borderColor(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color soft(BuildContext context) =>
      accent(context).withValues(alpha: isDark(context) ? 0.18 : 0.10);

  static Color fieldColor(BuildContext context) =>
      isDark(context) ? darkField : field;

  static Color text1(BuildContext context) =>
      isDark(context) ? const Color(0xFFF2F3F5) : textPrimary;

  static Color text2(BuildContext context) =>
      isDark(context) ? const Color(0xFFB4B4BC) : textSecondary;

  static Color text3(BuildContext context) =>
      isDark(context) ? const Color(0xFF8A8A94) : textTertiary;

  static Color text4(BuildContext context) =>
      isDark(context) ? const Color(0xFF6E6E78) : textQuaternary;

  static Color hover(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.04)
      : const Color(0xFFFAFAFC);

  static const radiusCard = 20.0;
  static const radiusControl = 8.0;
  static const rowHeight = 64.0;
}

/// 把设置页设计令牌注入旧页面，让嵌入卡片内的二级页面沿用同一套配色。
///
/// 旧页面大量使用 [ListTile] / [Divider] / [Switch]，这里统一覆盖为：
/// 浅紫图标底座、13.5/11 的两级文字、`#FAFAFC` 悬停、`#F1F1F5` 分割线。
class SettingsSubpageTheme extends StatelessWidget {
  final Widget child;

  const SettingsSubpageTheme({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text1 = SettingsPalette.text1(context);
    final text2 = SettingsPalette.text2(context);
    final text3 = SettingsPalette.text3(context);
    final hover = SettingsPalette.hover(context);
    final soft = SettingsPalette.soft(context);
    final border = SettingsPalette.borderColor(context);
    final inactiveTrack = SettingsPalette.isDark(context)
        ? const Color(0xFF3A3A42)
        : const Color(0xFFE5E5EA);

    final accent = SettingsPalette.accent(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primaryContainer: soft,
          onPrimaryContainer: accent,
        ),
        dividerTheme: DividerThemeData(
          color: border,
          thickness: 1,
          space: 1,
        ),
        hoverColor: hover,
        highlightColor: hover,
        focusColor: soft,
        splashColor: soft,
        iconTheme: theme.iconTheme.copyWith(color: text2),
        listTileTheme: ListTileThemeData(
          tileColor: Colors.transparent,
          textColor: text1,
          iconColor: text2,
          selectedColor: accent,
          selectedTileColor: soft,
          titleTextStyle: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            color: text1,
          ),
          subtitleTextStyle: TextStyle(fontSize: 11, color: text3),
          leadingAndTrailingTextStyle: TextStyle(
            fontSize: 12,
            color: text3,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          horizontalTitleGap: 14,
          minLeadingWidth: 32,
          minVerticalPadding: 10,
          minTileHeight: SettingsPalette.rowHeight,
          titleAlignment: ListTileTitleAlignment.center,
        ),
        switchTheme: SwitchThemeData(
          thumbColor: const WidgetStatePropertyAll(Colors.white),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return accent;
            }
            return inactiveTrack;
          }),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      child: child,
    );
  }
}

class SettingsIconTile extends StatelessWidget {
  final IconData icon;
  final double size;

  const SettingsIconTile({super.key, required this.icon, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: SettingsPalette.soft(context),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: SettingsPalette.accent(context),
      ),
    );
  }
}

class SettingsSectionLabel extends StatelessWidget {
  final String label;

  const SettingsSectionLabel({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: SettingsPalette.text4(context),
        ),
      ),
    );
  }
}

/// 设置行：可选前缀图标 + 标题/说明 + 右侧控件（默认无图标，保持 macOS 级极简清爽）。
class SettingsRow extends StatefulWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;

  const SettingsRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showDivider = true,
  });

  @override
  State<SettingsRow> createState() => _SettingsRowState();
}

class _SettingsRowState extends State<SettingsRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(
              minHeight: 56,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            decoration: BoxDecoration(
              color: _hovered
                  ? SettingsPalette.hover(context)
                  : Colors.transparent,
              border: widget.showDivider
                  ? Border(
                      bottom: BorderSide(
                        color: SettingsPalette.borderColor(context),
                      ),
                    )
                  : null,
            ),
            child: Row(
              children: [
                if (widget.icon != null) ...[
                  SettingsIconTile(icon: widget.icon!),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                          color: SettingsPalette.text1(context),
                        ),
                      ),
                      if (widget.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: SettingsPalette.text3(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.trailing != null) ...[
                  const SizedBox(width: 12),
                  widget.trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// VisionOS / macOS 风格光学晶透卡片：支持 3D 景深光学描边、悬停微浮起与鼠标跟随高光。
class SpatialCrystalCard extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final Color? selectedAccent;
  final bool hoverFloat;
  final VoidCallback? onTap;

  const SpatialCrystalCard({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.selectedAccent,
    this.hoverFloat = false,
    this.onTap,
  });

  @override
  State<SpatialCrystalCard> createState() => _SpatialCrystalCardState();
}

class _SpatialCrystalCardState extends State<SpatialCrystalCard> {
  bool _hovered = false;
  Offset? _hoverPos;

  @override
  Widget build(BuildContext context) {
    final isDark = SettingsPalette.isDark(context);
    final accent = SettingsPalette.accent(context);
    final rimTint = widget.selectedAccent ?? accent;
    final useDepth = context.glassSpatialDepth;
    final radius = BorderRadius.circular(widget.borderRadius);

    final bgGradient = useDepth
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    const Color(0xFF232738).withValues(alpha: 0.78),
                    const Color(0xFF141622).withValues(alpha: 0.90),
                  ]
                : [
                    Colors.white.withValues(alpha: 0.88),
                    const Color(0xFFF8F9FF).withValues(alpha: 0.76),
                  ],
          )
        : null;

    final borderColor = widget.selectedAccent != null
        ? widget.selectedAccent!.withValues(alpha: isDark ? 0.78 : 0.65)
        : (useDepth
              ? (isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.92))
              : SettingsPalette.borderColor(context));

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(
        0,
        (widget.hoverFloat && _hovered) ? (useDepth ? -2.5 : -1.0) : 0,
        0,
      ),
      decoration: BoxDecoration(
        color: useDepth ? null : SettingsPalette.surface(context),
        gradient: bgGradient,
        borderRadius: radius,
        border: Border.all(
          color: borderColor,
          width: widget.selectedAccent != null ? 1.4 : (useDepth ? 1.05 : 0.8),
        ),
        boxShadow: [
          if (widget.selectedAccent != null)
            BoxShadow(
              color: widget.selectedAccent!.withValues(
                alpha: isDark ? 0.28 : 0.18,
              ),
              blurRadius: 20,
              offset: const Offset(0, 8),
            )
          else if (useDepth)
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.44)
                  : rimTint.withValues(alpha: _hovered ? 0.14 : 0.08),
              blurRadius: _hovered ? 22 : 16,
              offset: Offset(0, _hovered ? 10 : 7),
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.26 : 0.045),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              if (useDepth)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.center,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            rimTint.withValues(alpha: isDark ? 0.10 : 0.045),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (useDepth && widget.hoverFloat && _hoverPos != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(
                            ((_hoverPos!.dx /
                                        constraints.maxWidth.clamp(1, 9999)) *
                                    2) -
                                1,
                            ((_hoverPos!.dy /
                                        constraints.maxHeight.clamp(1, 9999)) *
                                    2) -
                                1,
                          ),
                          radius: 0.85,
                          colors: [
                            Colors.white.withValues(
                              alpha: isDark ? 0.09 : 0.52,
                            ),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              widget.child,
            ],
          );
        },
      ),
    );

    if (!widget.hoverFloat && widget.onTap == null) {
      return card;
    }

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onHover: (e) {
        if (widget.hoverFloat && useDepth) {
          setState(() => _hoverPos = e.localPosition);
        }
      },
      onExit: (_) => setState(() {
        _hovered = false;
        _hoverPos = null;
      }),
      child: widget.onTap != null
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: card,
            )
          : card,
    );
  }
}

class SettingsChevron extends StatelessWidget {
  const SettingsChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return Icon(
      QuanXIcons.chevronRight,
      size: 16,
      color: SettingsPalette.text4(context),
    );
  }
}

class SettingsValue extends StatelessWidget {
  final String value;

  const SettingsValue({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: SettingsPalette.text3(context)),
    );
  }
}

class SettingsSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const SettingsSwitch({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSwitch(
      value: value,
      onChanged: onChanged,
      activeColor: SettingsPalette.accent(context),
    );
  }
}

class SettingsSelectOption<T> {
  final T value;
  final String label;

  const SettingsSelectOption(this.value, this.label);
}

/// 浅灰底 + 8px 圆角的极简下拉框。
class SettingsSelect<T> extends StatelessWidget {
  final T value;
  final List<SettingsSelectOption<T>> options;
  final ValueChanged<T>? onChanged;
  final double minWidth;

  const SettingsSelect({
    super.key,
    required this.value,
    required this.options,
    this.onChanged,
    this.minWidth = 124,
  });

  @override
  Widget build(BuildContext context) {
    final current = options.firstWhere(
      (option) => option.value == value,
      orElse: () => options.first,
    );
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(
          SettingsPalette.surface(context),
        ),
        elevation: const WidgetStatePropertyAll(12),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(5)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: SettingsPalette.borderColor(context)),
          ),
        ),
        minimumSize: WidgetStatePropertyAll(Size(minWidth, 0)),
      ),
      menuChildren: [
        for (final option in options)
          MenuItemButton(
            onPressed: onChanged == null
                ? null
                : () => onChanged!(option.value),
            style: ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(
                option.value == value
                    ? SettingsPalette.soft(context)
                    : Colors.transparent,
              ),
              minimumSize: const WidgetStatePropertyAll(Size(0, 34)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 10),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: option.value == value
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: option.value == value
                          ? SettingsPalette.accent(context)
                          : SettingsPalette.text2(context),
                    ),
                  ),
                ),
                if (option.value == value)
                  Icon(
                    QuanXIcons.check,
                    size: 13,
                    color: SettingsPalette.accent(context),
                  ),
              ],
            ),
          ),
      ],
      builder: (context, controller, _) {
        return InkWell(
          onTap: onChanged == null
              ? null
              : () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
          borderRadius: BorderRadius.circular(SettingsPalette.radiusControl),
          child: Container(
            height: 34,
            constraints: BoxConstraints(minWidth: minWidth),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: SettingsPalette.fieldColor(context),
              borderRadius: BorderRadius.circular(
                SettingsPalette.radiusControl,
              ),
              border: Border.all(color: SettingsPalette.borderColor(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    current.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: SettingsPalette.text1(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  QuanXIcons.chevronDown,
                  size: 12,
                  color: SettingsPalette.text3(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class SettingsGhostButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool soft;

  const SettingsGhostButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.soft = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SettingsPalette.accent(context);
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: soft ? SettingsPalette.soft(context) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SettingsPalette.radiusControl),
          side: BorderSide(
            color: soft
                ? Colors.transparent
                : accent.withValues(alpha: 0.28),
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(SettingsPalette.radiusControl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 13, color: accent),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: accent,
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

class SettingsOptionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  const SettingsOptionRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? SettingsPalette.soft(context)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: SettingsPalette.hover(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              SettingsIconTile(icon: icon, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: SettingsPalette.text1(context),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: SettingsPalette.text3(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (selected)
                Icon(
                  QuanXIcons.check,
                  size: 18,
                  color: SettingsPalette.accent(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsPageHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;

  const SettingsPageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: 9,
            fontWeight: FontWeight.w600,
            letterSpacing: 2.2,
            color: SettingsPalette.accent(context),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: SettingsPalette.text1(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: SettingsPalette.text3(context),
          ),
        ),
      ],
    );
  }
}

class SettingsSubpageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback onBack;

  /// 旧页面通过 `CommonScaffold.actions` 提供的操作按钮。
  final ValueListenable<List<Widget>>? actions;

  const SettingsSubpageHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.onBack,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: SettingsPalette.borderColor(context)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              _BackButton(onPressed: onBack),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: SettingsPalette.text1(context),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: SettingsPalette.text3(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (actions != null)
                ValueListenableBuilder<List<Widget>>(
                  valueListenable: actions!,
                  builder: (_, value, _) {
                    if (value.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * 0.45,
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: value,
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _BackButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            QuanXIcons.arrowLeft,
            size: 17,
            color: SettingsPalette.text2(context),
          ),
        ),
      ),
    );
  }
}

class SettingsSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final ValueChanged<double>? onChanged;

  const SettingsSlider({
    super.key,
    required this.value,
    this.min = 0.8,
    this.max = 1.3,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SettingsPalette.accent(context);
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: accent,
        inactiveTrackColor: SettingsPalette.isDark(context)
            ? const Color(0xFF33333C)
            : const Color(0xFFF1F1F5),
        thumbColor: Colors.white,
        overlayColor: accent.withValues(alpha: 0.10),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
        thumbShape: _RingThumbShape(accentColor: accent),
        trackShape: const RoundedRectSliderTrackShape(),
      ),
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        onChanged: onChanged,
      ),
    );
  }
}

class _RingThumbShape extends SliderComponentShape {
  final Color accentColor;

  const _RingThumbShape({required this.accentColor});

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(18, 18);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(center, 9, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accentColor,
    );
  }
}

/// 居中毛玻璃设置弹窗。
Future<T?> showSettingsModal<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  double width = 460,
  required Widget child,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) {
      final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.08)),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: width,
                maxHeight: maxHeight,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: SettingsPalette.surface(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: SettingsPalette.isDark(context)
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: SettingsPalette.isDark(context) ? 0.45 : 0.14,
                      ),
                      blurRadius: 40,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                      color: SettingsPalette.text1(context),
                                    ),
                                  ),
                                  if (subtitle != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: SettingsPalette.text3(context),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(QuanXIcons.x),
                              iconSize: 18,
                              color: SettingsPalette.text3(context),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}
