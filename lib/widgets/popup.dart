import 'package:quanclash/common/common.dart';
import 'package:quanclash/models/common.dart';
import 'package:flutter/material.dart';

import 'animated_cross_slide.dart';

class CommonPopupRoute<T> extends PopupRoute<T> {
  final WidgetBuilder builder;
  final ValueNotifier<Rect> targetRectNotifier;
  final Offset extraOffset;

  CommonPopupRoute({
    required this.barrierLabel,
    required this.builder,
    required this.targetRectNotifier,
    this.extraOffset = Offset.zero,
  });

  @override
  String? barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final safePadding = MediaQuery.paddingOf(context);
    final curveAnimation = animation
        .drive(Tween(begin: 0.0, end: 1.0))
        .drive(CurveTween(curve: Curves.easeOutCubic));
    return ValueListenableBuilder<Rect>(
      valueListenable: targetRectNotifier,
      builder: (_, targetRect, animatedChild) {
        return CustomSingleChildLayout(
          delegate: OverflowAwareLayoutDelegate(
            targetRect: targetRect,
            extraOffset: extraOffset,
            safePadding: safePadding,
          ),
          child: animatedChild,
        );
      },
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, innerChild) {
          return FadeTransition(
            opacity: curveAnimation,
            child: ScaleTransition(
              alignment: Alignment.topCenter,
              scale: curveAnimation.drive(Tween(begin: 0.96, end: 1.0)),
              child: innerChild,
            ),
          );
        },
        child: child,
      ),
    );
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);
}

class PopupController extends ValueNotifier<bool> {
  PopupController() : super(false);

  void open() {
    value = true;
  }

  void close() {
    value = false;
  }
}

typedef PopupOpen = Function({Offset offset});

class CommonPopupBox extends StatefulWidget {
  final Widget Function(PopupOpen open) targetBuilder;
  final Widget popup;

  const CommonPopupBox({
    super.key,
    required this.targetBuilder,
    required this.popup,
  });

  @override
  State<CommonPopupBox> createState() => _CommonPopupBoxState();
}

class _CommonPopupBoxState extends State<CommonPopupBox> {
  bool _isOpen = false;
  final _targetRectNotifier = ValueNotifier<Rect>(Rect.zero);
  Offset _offset = Offset.zero;

  @override
  void dispose() {
    _targetRectNotifier.dispose();
    super.dispose();
  }

  void _open({Offset offset = Offset.zero}) {
    _offset = offset;
    _updateTargetRect();
    _isOpen = true;
    Navigator.of(context, rootNavigator: true)
        .push(
          CommonPopupRoute(
            barrierLabel: utils.id,
            builder: (BuildContext context) {
              return widget.popup;
            },
            targetRectNotifier: _targetRectNotifier,
            extraOffset: _offset,
          ),
        )
        .then((_) {
          _isOpen = false;
        });
  }

  void _updateTargetRect() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.attached) {
      return;
    }
    final rootOverlay = Navigator.of(context, rootNavigator: true).overlay;
    final overlayBox = rootOverlay?.context.findRenderObject() as RenderBox?;
    final origin = renderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    _targetRectNotifier.value = origin & renderBox.size;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_isOpen && mounted) {
            _updateTargetRect();
          }
        });
        return widget.targetBuilder(_open);
      },
    );
  }
}

class OverflowAwareLayoutDelegate extends SingleChildLayoutDelegate {
  final Rect targetRect;
  final Offset extraOffset;
  final EdgeInsets safePadding;

  OverflowAwareLayoutDelegate({
    required this.targetRect,
    this.extraOffset = Offset.zero,
    this.safePadding = EdgeInsets.zero,
  });

  @override
  Size getSize(BoxConstraints constraints) {
    return Size(constraints.maxWidth, constraints.maxHeight);
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    const margin = 12.0;
    final maxWidth =
        (constraints.maxWidth - safePadding.horizontal - margin * 2).clamp(
          0.0,
          double.infinity,
        );
    final maxHeight =
        (constraints.maxHeight - safePadding.vertical - margin * 2).clamp(
          0.0,
          double.infinity,
        );
    return BoxConstraints.loose(Size(maxWidth, maxHeight));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const margin = 12.0;
    final minX = safePadding.left + margin;
    final maxX = (size.width - safePadding.right - margin - childSize.width)
        .clamp(minX, double.infinity);
    final minY = safePadding.top + margin;
    final maxY = (size.height - safePadding.bottom - margin - childSize.height)
        .clamp(minY, double.infinity);

    // Prefer right-aligning to the target's trailing edge (standard for action
    // icons); when the target sits near the left edge (e.g. sidebar or compact
    // toolbar menu), flip cleanly to left-align so the popup never hugs x=0 or
    // overlaps macOS traffic lights.
    final rightAlignedX = targetRect.right - childSize.width + extraOffset.dx;
    final leftAlignedX = targetRect.left + extraOffset.dx;
    final preferredX = rightAlignedX >= minX ? rightAlignedX : leftAlignedX;
    final double x = preferredX.clamp(minX, maxX);

    // Open below the trigger when space permits; otherwise flip cleanly above
    // (or when caller requests a negative vertical offset).
    const verticalGap = 6.0;
    final belowY = targetRect.bottom + verticalGap;
    final aboveY = targetRect.top - childSize.height - verticalGap;
    final fitsBelow =
        belowY + childSize.height <= size.height - safePadding.bottom - margin;
    final preferAbove = extraOffset.dy < 0 || (!fitsBelow && aboveY >= minY);
    final preferredY = preferAbove ? aboveY : belowY;
    final double y = preferredY.clamp(minY, maxY);

    return Offset(x, y);
  }

  @override
  bool shouldRelayout(covariant OverflowAwareLayoutDelegate oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.extraOffset != extraOffset ||
        oldDelegate.safePadding != safePadding;
  }
}

class CommonPopupMenu extends StatelessWidget {
  final List<PopupMenuItemData> items;
  final double minWidth;
  final double minItemVerticalPadding;
  final double fontSize;

  const CommonPopupMenu({
    super.key,
    required this.items,
    this.minWidth = 200,
    this.minItemVerticalPadding = 16,
    this.fontSize = 15,
  });

  @override
  Widget build(BuildContext context) {
    if (system.isMacOS) {
      return MacGlassSurface(
        radius: MacGlassRadii.popover,
        blur: true,
        blurSigma: 18,
        overlay: true,
        enableHoverSheen: true,
        child: IntrinsicWidth(
          child: _CommonPopupMenuItems(
            items: items,
            minWidth: minWidth,
            minItemVerticalPadding: minItemVerticalPadding,
            fontSize: fontSize,
          ),
        ),
      );
    }
    return GlassPanel(
      radius: 16,
      blurSigma: 20,
      child: IntrinsicWidth(
        child: _CommonPopupMenuItems(
          items: items,
          minWidth: minWidth,
          minItemVerticalPadding: minItemVerticalPadding,
          fontSize: fontSize,
        ),
      ),
    );
  }
}

class _CommonPopupMenuItems extends StatefulWidget {
  final List<PopupMenuItemData> items;
  final double minWidth;
  final double minItemVerticalPadding;
  final double fontSize;

  const _CommonPopupMenuItems({
    required this.items,
    required this.minWidth,
    required this.minItemVerticalPadding,
    required this.fontSize,
  });

  @override
  State<_CommonPopupMenuItems> createState() => _CommonPopupMenuItemsState();
}

class _CommonPopupMenuItemsState extends State<_CommonPopupMenuItems> {
  List<PopupMenuItemData> _nextItems = [];
  String? _subTitle;
  bool _status = false;

  Widget _popupMenuItem(
    BuildContext context, {
    required PopupMenuItemData item,
    required int index,
  }) {
    final onPressed = item.subItems.isNotEmpty
        ? () {
            _nextItems = item.subItems;
            _subTitle = item.label;
            setState(() {
              _status = true;
            });
          }
        : item.onPressed;
    final disabled = onPressed == null;
    final color = item.danger
        ? context.colorScheme.onError
        : context.colorScheme.onSurface;
    final foregroundColor = disabled ? color.opacity30 : color;
    final backgroundColor = item.danger
        ? context.colorScheme.error.opacity80
        : Colors.transparent;
    return TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        shape: LinearBorder.none,
        foregroundColor: foregroundColor,
        backgroundColor: backgroundColor,
      ),
      onPressed: onPressed != null
          ? () {
              if (item.subItems.isEmpty) {
                Navigator.of(context).pop();
              }
              onPressed();
            }
          : null,
      child: Container(
        constraints: BoxConstraints(minWidth: widget.minWidth),
        padding: EdgeInsets.only(
          left: 16,
          right: 64,
          top: widget.minItemVerticalPadding,
          bottom: widget.minItemVerticalPadding,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            if (item.icon != null) ...[
              if (system.isMacOS &&
                  MacSFSymbols.fromIconData(item.icon!) != null)
                MacIcon(
                  MacSFSymbols.fromIconData(item.icon!)!,
                  fallback: item.icon!,
                  size: widget.fontSize + 1,
                  color: foregroundColor,
                )
              else
                Icon(
                  item.icon,
                  size: widget.fontSize + 4,
                  color: foregroundColor,
                ),
              const SizedBox(width: 14),
            ],
            Flexible(
              child: Text(
                item.label,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: foregroundColor,
                  fontSize: widget.fontSize,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItems(List<PopupMenuItemData> items) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items.asMap().entries) ...[
          _popupMenuItem(context, item: item.value, index: item.key),
          if (item.value != items.last) const Divider(height: 0),
        ],
      ],
    );
  }

  Widget _buildSubMenu() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 6, bottom: 2),
          child: Row(
            spacing: 4,
            children: [
              IconButton(
                icon: Icon(
                  QuanXIcons.arrowLeft,
                  color: context.colorScheme.onSurfaceVariant.opacity80,
                ),
                onPressed: () {
                  setState(() {
                    _status = false;
                  });
                },
                iconSize: 18,
                style: const ButtonStyle(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: WidgetStatePropertyAll(Size.zero),
                  padding: WidgetStatePropertyAll(EdgeInsets.all(8)),
                ),
              ),
              if (_subTitle != null)
                Text(
                  _subTitle!,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurfaceVariant.opacity80,
                  ),
                ),
            ],
          ),
        ),
        _CommonPopupMenuItems(
          items: _nextItems,
          minWidth: widget.minWidth,
          minItemVerticalPadding: widget.minItemVerticalPadding,
          fontSize: widget.fontSize,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedCrossSlide(
      secondCurve: Curves.easeOut,
      firstChild: _buildItems(widget.items),
      secondChild: _nextItems.isEmpty ? Container() : _buildSubMenu(),
      crossSlideState: _status
          ? CrossSlideState.showSecond
          : CrossSlideState.showFirst,
      duration: const Duration(milliseconds: 250),
    );
  }
}
