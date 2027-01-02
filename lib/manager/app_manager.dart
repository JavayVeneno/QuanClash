import 'dart:async';

import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/controller.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/mcp.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/providers/smart_routing.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/widgets/liquid_controls.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'window_manager.dart';

class AppStateManager extends ConsumerStatefulWidget {
  final Widget child;

  const AppStateManager({super.key, required this.child});

  @override
  ConsumerState<AppStateManager> createState() => _AppStateManagerState();
}

class _AppStateManagerState extends ConsumerState<AppStateManager>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(checkIpProvider, (prev, next) {
      if (prev != next && next.a && next.c) {
        ref.read(networkDetectionProvider.notifier).startCheck();
      }
    });
    ref.listenManual(configProvider, (prev, next) {
      if (prev != next) {
        globalState.container
            .read(storeActionProvider.notifier)
            .savePreferencesDebounce();
      }
    });
    ref.listenManual(needUpdateGroupsProvider, (prev, next) {
      if (prev != next) {
        globalState.container
            .read(proxiesActionProvider.notifier)
            .updateGroupsDebounce();
      }
    });
    ref.listenManual(suspendProvider, (prev, next) {
      final isStart = ref.read(isStartProvider);
      if (prev != next && isStart) {
        debouncer.call(FunctionTag.suspend, () async {
          if (next == true) {
            await coreController.stopListener();
          } else {
            await coreController.startListener();
          }
          ref.read(checkIpNumProvider.notifier).add();
        });
      }
    });
    if (system.isDesktop) {
      ref.read(smartRoutingProvider);
      ref.read(mcpProvider);
    }
    if (system.isMacOS) {
      ref.listenManual(autoSetSystemDnsStateProvider, (prev, next) async {
        if (prev == next) {
          return;
        }
        if (next.a == true && next.b == true) {
          macOS?.updateDns(false);
        } else {
          macOS?.updateDns(true);
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    commonPrint.log('$state');
    if (state == AppLifecycleState.resumed) {
      permissions.check();
      render?.resume();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ref = globalState.container;
        ref.read(setupActionProvider.notifier).tryCheckIp();
        if (system.isAndroid) {
          ref.read(coreActionProvider.notifier).tryStartCore();
        }
      });
    }
  }

  @override
  void didChangePlatformBrightness() {
    globalState.container.read(themeActionProvider.notifier).updateBrightness();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerHover: (_) {
        render?.resume();
      },
      child: widget.child,
    );
  }
}

class AppEnvManager extends StatelessWidget {
  final Widget child;

  const AppEnvManager({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!system.isDesktop) {
      return child;
    }
    if (kDebugMode) {
      if (globalState.isPre) {
        return Banner(
          message: 'DEBUG',
          location: BannerLocation.topEnd,
          child: child,
        );
      }
    }
    if (globalState.isPre) {
      return Banner(
        message: 'PRE',
        location: BannerLocation.topEnd,
        child: child,
      );
    }
    return child;
  }
}

class AppTopNavContainer extends ConsumerStatefulWidget {
  final Widget child;

  const AppTopNavContainer({super.key, required this.child});

  @override
  ConsumerState<AppTopNavContainer> createState() => _AppTopNavContainerState();
}

class _AppTopNavContainerState extends ConsumerState<AppTopNavContainer> {
  void _handleToPage(PageLabel pageLabel) {
    final pageContext = GlobalObjectKey(pageLabel).currentContext;
    if (pageContext != null) {
      final navigator = Navigator.maybeOf(pageContext);
      if (navigator != null && navigator.canPop()) {
        navigator.popUntil((route) => route.isFirst);
      }
    }
    globalState.container
        .read(currentPageLabelProvider.notifier)
        .toPage(pageLabel);
  }

  @override
  Widget build(BuildContext context) {
    final navigationState = ref.watch(navigationStateProvider);
    final navigationItems = navigationState.navigationItems;
    final isMobileView = navigationState.viewMode == ViewMode.mobile;
    if (isMobileView) {
      return widget.child;
    }
    final currentIndex = navigationState.currentIndex;
    // 最大化时导航切到左侧，否则保留顶部导航。
    final useSideNav =
        system.isDesktop && ref.watch(isMaximizedProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final targetWidth = useSideNav ? _sideNavWidth : 0.0;
      if (ref.read(sideWidthProvider) != targetWidth) {
        ref.read(sideWidthProvider.notifier).value = targetWidth;
      }
    });
    final currentSettingsSubPage = ref.watch(currentSettingsSubPageProvider);
    // 根结构保持 Row + 固定槽位，最大化切换时只替换槽位内容，
    // 避免把带 GlobalKey 的页面子树在 Column/Row 之间重新挂载。
    return Row(
      children: [
        if (useSideNav)
          _SideNavBar(
            items: navigationItems,
            currentIndex: currentIndex,
            currentSettingsSubPage: currentSettingsSubPage,
            onSelected: (index) {
              _handleToPage(navigationItems[index].label);
            },
            onSelectSettingsSubPage: (subPage) {
              ref.read(currentSettingsSubPageProvider.notifier).value = subPage;
              _handleToPage(PageLabel.settings);
            },
          )
        else
          const SizedBox.shrink(),
        Expanded(
          child: Column(
            children: [
              if (!useSideNav)
                _TopNavBar(
                  items: navigationItems,
                  currentIndex: currentIndex,
                  onSelected: (index) {
                    _handleToPage(navigationItems[index].label);
                  },
                )
              else
                const SizedBox.shrink(),
              Expanded(child: ClipRect(child: widget.child)),
            ],
          ),
        ),
      ],
    );
  }
}

const _sideNavWidth = 216.0;

class _SideNavBar extends StatefulWidget {
  final List<NavigationItem> items;
  final int currentIndex;
  final SettingsSubPage currentSettingsSubPage;
  final ValueChanged<int> onSelected;
  final ValueChanged<SettingsSubPage> onSelectSettingsSubPage;

  const _SideNavBar({
    required this.items,
    required this.currentIndex,
    required this.currentSettingsSubPage,
    required this.onSelected,
    required this.onSelectSettingsSubPage,
  });

  @override
  State<_SideNavBar> createState() => _SideNavBarState();
}

class _SideNavBarState extends State<_SideNavBar> {
  bool _settingsExpanded = true;

  @override
  void didUpdateWidget(covariant _SideNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isSettingsActive =
        widget.currentIndex >= 0 &&
        widget.currentIndex < widget.items.length &&
        widget.items[widget.currentIndex].label == PageLabel.settings;
    if (isSettingsActive && !_settingsExpanded) {
      _settingsExpanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Container(
      width: _sideNavWidth,
      decoration: BoxDecoration(
        color: glass.tintStrong,
        border: Border(right: BorderSide(color: glass.divider)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: _SideNavBrand(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                children: _buildItems(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sectionOf(BuildContext context, PageLabel label) {
    final appLocalizations = context.appLocalizations;
    return switch (label) {
      PageLabel.dashboard ||
          PageLabel.proxies ||
          PageLabel.proxyChains ||
          PageLabel.routing ||
          PageLabel.profiles => appLocalizations.sectionMain,
      PageLabel.appFlow || PageLabel.tools || PageLabel.settings =>
        appLocalizations.sectionSystem,
      _ => appLocalizations.sectionMonitor,
    };
  }

  List<(SettingsSubPage, String)> _settingsSubItems(BuildContext context) {
    final l10n = context.appLocalizations;
    return [
      (SettingsSubPage.appearance, l10n.settingsSubAppearance),
      (SettingsSubPage.network, l10n.settingsSubNetwork),
      (SettingsSubPage.core, l10n.settingsSubCore),
      (SettingsSubPage.sync, l10n.settingsSubSync),
      (SettingsSubPage.about, l10n.settingsSubAbout),
    ];
  }

  List<Widget> _buildItems(BuildContext context) {
    final children = <Widget>[];
    String? currentSection;
    for (int i = 0; i < widget.items.length; i++) {
      final item = widget.items[i];
      final section = _sectionOf(context, item.label);
      if (section != currentSection) {
        if (currentSection != null) {
          children.add(const SizedBox(height: 6));
        }
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              section,
              style: context.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: context.quanX.textTertiary,
              ),
            ),
          ),
        );
        currentSection = section;
      }
      final isSelected = i == widget.currentIndex;
      if (item.label == PageLabel.settings) {
        children.add(
          _SideNavItem(
            icon: item.icon,
            label: navigationLabelText(context, item.label),
            selected: isSelected,
            trailing: AnimatedRotation(
              turns: _settingsExpanded ? 0.0 : -0.25,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Icon(
                QuanXIcons.chevronDown,
                size: 14,
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : context.quanX.textTertiary,
              ),
            ),
            onPressed: () {
              if (isSelected) {
                setState(() => _settingsExpanded = !_settingsExpanded);
              } else {
                setState(() => _settingsExpanded = true);
                widget.onSelected(i);
              }
            },
          ),
        );
        children.add(
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            sizeCurve: Curves.easeOutCubic,
            crossFadeState: _settingsExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.only(left: 16, top: 2, bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (subPage, subLabel) in _settingsSubItems(context))
                    _SideNavSubItem(
                      key: ValueKey('side-settings-${subPage.name}'),
                      label: subLabel,
                      selected:
                          isSelected && widget.currentSettingsSubPage == subPage,
                      onPressed: () => widget.onSelectSettingsSubPage(subPage),
                    ),
                ],
              ),
            ),
            secondChild: const SizedBox.shrink(),
          ),
        );
      } else {
        children.add(
          _SideNavItem(
            icon: item.icon,
            label: navigationLabelText(context, item.label),
            selected: isSelected,
            onPressed: () {
              widget.onSelected(i);
            },
          ),
        );
      }
    }
    return children;
  }
}

class _SideNavBrand extends StatelessWidget {
  const _SideNavBrand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AppIcon(size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _SideNavItem extends StatelessWidget {
  final Widget icon;
  final String label;
  final bool selected;
  final Widget? trailing;
  final VoidCallback onPressed;

  const _SideNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final accent = colorScheme.primary;
    final foreground = selected ? accent : colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? accent.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          hoverColor: colorScheme.onSurface.withValues(alpha: 0.06),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  IconTheme(
                    data: IconThemeData(size: 18, color: foreground),
                    child: icon,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodyMedium?.copyWith(
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: foreground,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SideNavSubItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  const _SideNavSubItem({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final accent = colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? accent.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          hoverColor: colorScheme.onSurface.withValues(alpha: 0.05),
          child: SizedBox(
            height: 34,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected
                            ? accent
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.45),
                            blurRadius: 6,
                          ),
                        ],
                      ),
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

class _TopNavBar extends StatelessWidget {
  final List<NavigationItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  const _TopNavBar({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassTopNavBar(
      items: [
        for (final item in items)
          LiquidNavTabItem(
            icon: item.icon,
            label: navigationLabelText(context, item.label),
          ),
      ],
      currentIndex: currentIndex,
      onSelected: onSelected,
    );
  }
}
