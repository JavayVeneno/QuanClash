import 'dart:math';

import 'package:quanclash/common/common.dart';
import 'package:quanclash/providers/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 新版居中对话框：图标 + 标题、可滚动内容、底部操作。
///
/// 与「节点质量检测」等弹窗保持一致，用于替代旧的左侧抽屉式弹窗。
class QuanXDialog extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? bottom;
  final List<Widget> actions;
  final double maxWidth;
  final double maxHeight;

  const QuanXDialog({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    required this.child,
    this.bottom,
    this.actions = const [],
    this.maxWidth = 460,
    this.maxHeight = 560,
  });

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final dialogBody = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child:
                      system.isMacOS && MacSFSymbols.fromIconData(icon) != null
                      ? MacIcon(
                          MacSFSymbols.fromIconData(icon)!,
                          fallback: icon,
                          size: 18,
                          color: color,
                        )
                      : Icon(icon, size: 18, color: color),
                ),
              ),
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
                      style: context.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: quanX.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: MacIcon(
                  MacSFSymbols.close,
                  fallback: QuanXIcons.x,
                  size: 15,
                  color: quanX.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: quanX.separator),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: child,
          ),
        ),
        if (bottom != null) ...[
          Divider(height: 1, color: quanX.separator),
          bottom!,
        ],
        if (actions.isNotEmpty) ...[
          Divider(height: 1, color: quanX.separator),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ),
        ],
      ],
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: system.isMacOS
            ? MacGlassSurface(
                radius: MacGlassRadii.hero,
                blur: true,
                blurSigma: 20,
                overlay: true,
                enableHoverSheen: false,
                child: dialogBody,
              )
            : Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E24) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.06),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.45 : 0.12,
                      ),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: dialogBody,
              ),
      ),
    );
  }
}

class CommonDialog extends ConsumerWidget {
  final String title;
  final Widget? child;
  final List<Widget>? actions;
  final EdgeInsets? padding;
  final bool overrideScroll;
  final Color? backgroundColor;

  const CommonDialog({
    super.key,
    required this.title,
    this.actions,
    this.child,
    this.padding,
    this.overrideScroll = false,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context, ref) {
    final size = ref.watch(viewSizeProvider);
    final body = Container(
      constraints: BoxConstraints(
        maxHeight: min(size.height - 40, 500),
        maxWidth: 300,
      ),
      width: size.width - 40,
      child: !overrideScroll ? SingleChildScrollView(child: child) : child,
    );
    if (system.isMacOS) {
      final quanX = context.quanX;
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MacGlassSurface(
            radius: MacGlassRadii.hero,
            blur: true,
            blurSigma: 20,
            overlay: true,
            enableHoverSheen: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
                  child: Text(
                    title,
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                Flexible(
                  child: Padding(
                    padding:
                        padding ??
                        const EdgeInsets.fromLTRB(22, 0, 22, 16),
                    child: body,
                  ),
                ),
                if (actions != null && actions!.isNotEmpty) ...[
                  Divider(height: 1, color: quanX.separator),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: actions!,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return AlertDialog(
      title: Text(title),
      actions: actions,
      contentPadding: padding,
      backgroundColor: backgroundColor,
      content: body,
    );
  }
}

class CommonModal extends ConsumerWidget {
  final Widget? child;

  const CommonModal({super.key, this.child});

  @override
  Widget build(BuildContext context, ref) {
    final size = ref.watch(viewSizeProvider);
    return Center(
      child: Container(
        width: size.width * 0.85,
        height: size.height * 0.85,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}
