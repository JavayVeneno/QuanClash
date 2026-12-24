import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:window_manager/window_manager.dart';

Future<void> showMacCommandPalette(
  BuildContext context, {
  VoidCallback? onToggleSidebar,
}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Command Palette',
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, _, _) =>
        _MacCommandPaletteDialog(onToggleSidebar: onToggleSidebar),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

enum _PaletteItemKind { action, page, proxy, app }

class _PaletteEntry {
  const _PaletteEntry({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onExecute,
    this.trailingText,
    this.accentColor,
    this.searchBlob = '',
  });

  final _PaletteItemKind kind;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onExecute;
  final String? trailingText;
  final Color? accentColor;
  final String searchBlob;
}

class _MacCommandPaletteDialog extends ConsumerStatefulWidget {
  const _MacCommandPaletteDialog({this.onToggleSidebar});

  final VoidCallback? onToggleSidebar;

  @override
  ConsumerState<_MacCommandPaletteDialog> createState() =>
      _MacCommandPaletteDialogState();
}

class _MacCommandPaletteDialogState
    extends ConsumerState<_MacCommandPaletteDialog> {
  final TextEditingController _queryController = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  int _selectedIndex = 0;
  bool _alwaysOnTop = false;

  @override
  void initState() {
    super.initState();
    _loadPinState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  Future<void> _loadPinState() async {
    try {
      final pinned = await windowManager.isAlwaysOnTop();
      if (mounted && pinned != _alwaysOnTop) {
        setState(() => _alwaysOnTop = pinned);
      }
    } catch (_) {
      // Ignore platform channel errors in headless widget tests.
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  List<_PaletteEntry> _buildEntries(BuildContext context) {
    final l10n = context.appLocalizations;
    final tokens = MacGlassTokens.of(context);
    final isStart = ref.watch(isStartProvider);
    final tunEnable = ref.watch(
      patchClashConfigProvider.select((s) => s.tun.enable),
    );
    final systemProxy = ref.watch(
      networkSettingProvider.select((s) => s.systemProxy),
    );
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final groups = ref.watch(groupsProvider);
    final selectedMap = ref.watch(selectedMapProvider);
    final currentProfile = ref.watch(currentProfileProvider);
    final delayMap = ref.watch(delayDataSourceProvider);
    final defaultTestUrlVal = ref.watch(
      appSettingProvider.select((s) => s.testUrl),
    );
    final appFlowApps = ref.watch(appFlowAppsProvider);
    final navItems = ref.watch(navigationStateProvider).navigationItems;

    final entries = <_PaletteEntry>[];

    // 1. High-frequency quick actions
    entries.add(
      _PaletteEntry(
        kind: _PaletteItemKind.action,
        title: isStart ? l10n.stop : l10n.start,
        subtitle: 'Mihomo Core',
        icon: isStart ? QuanXIcons.pause : QuanXIcons.play,
        accentColor: isStart ? const Color(0xFF34C759) : tokens.accent,
        searchBlob: 'start stop core proxy toggle 启动 停止 核心',
        onExecute: () {
          ref.read(commonActionProvider.notifier).updateStart();
        },
      ),
    );
    entries.add(
      _PaletteEntry(
        kind: _PaletteItemKind.action,
        title: '${l10n.tun} (VIF · utun)',
        subtitle: tunEnable ? 'On → Off' : 'Off → On',
        icon: QuanXIcons.shield,
        trailingText: '⇧⌘T',
        accentColor: const Color(0xFF34C759),
        searchBlob: 'tun vif utun virtual network 虚拟网卡 增强模式',
        onExecute: () {
          ref.read(systemActionProvider.notifier).updateTun();
        },
      ),
    );
    entries.add(
      _PaletteEntry(
        kind: _PaletteItemKind.action,
        title: l10n.systemProxy,
        subtitle: systemProxy ? 'On → Off' : 'Off → On',
        icon: QuanXIcons.globe,
        trailingText: '⇧⌘P',
        accentColor: tokens.accent,
        searchBlob: 'system proxy http socks 系统代理',
        onExecute: () {
          ref.read(systemActionProvider.notifier).updateSystemProxy();
        },
      ),
    );
    entries.add(
      _PaletteEntry(
        kind: _PaletteItemKind.action,
        title: _alwaysOnTop ? l10n.macUnpinWindow : l10n.macPinWindow,
        subtitle: _alwaysOnTop ? 'On → Off' : 'Off → On',
        icon: QuanXIcons.pin,
        accentColor: _alwaysOnTop ? tokens.accent : null,
        searchBlob: 'pin always on top float window 置顶 窗口',
        onExecute: () async {
          try {
            final current = await windowManager.isAlwaysOnTop();
            await windowManager.setAlwaysOnTop(!current);
          } catch (_) {
            // Ignore platform channel errors in headless widget tests.
          }
        },
      ),
    );
    if (widget.onToggleSidebar != null) {
      entries.add(
        _PaletteEntry(
          kind: _PaletteItemKind.action,
          title: l10n.macToggleSidebar,
          subtitle: 'Sidebar',
          icon: Icons.view_sidebar_outlined,
          trailingText: '⌃⌘S',
          searchBlob: 'sidebar collapse expand toggle 侧边栏 折叠 展开',
          onExecute: widget.onToggleSidebar!,
        ),
      );
    }
    for (final targetMode in Mode.values) {
      if (targetMode == mode) continue;
      entries.add(
        _PaletteEntry(
          kind: _PaletteItemKind.action,
          title: '${l10n.outboundMode}: ${Intl.message(targetMode.name)}',
          subtitle: targetMode.name.toUpperCase(),
          icon: QuanXIcons.waypoints,
          searchBlob: 'mode ${targetMode.name} ${Intl.message(targetMode.name)} 模式',
          onExecute: () {
            ref.read(setupActionProvider.notifier).changeMode(targetMode);
          },
        ),
      );
    }

    // 2. Navigation pages
    for (var i = 0; i < navItems.length; i++) {
      final item = navItems[i];
      final labelText = Intl.message(item.label.name);
      final shortcut = item.label == PageLabel.settings
          ? '⌘,'
          : (i < 7 ? '⌘${i + 1}' : null);
      entries.add(
        _PaletteEntry(
          kind: _PaletteItemKind.page,
          title: labelText,
          subtitle: item.label.name,
          icon: item.icon.icon ?? QuanXIcons.gauge,
          trailingText: shortcut,
          searchBlob: 'page nav $labelText ${item.label.name}',
          onExecute: () {
            globalState.container
                .read(currentPageLabelProvider.notifier)
                .toPage(item.label);
          },
        ),
      );
    }

    // 3. Active group proxy nodes
    final currentGroup = computeCurrentGroup(
      groups,
      preferredName: currentProfile?.currentGroupName,
      selectedMap: selectedMap,
      mode: mode,
    );
    if (currentGroup != null) {
      final testUrl = currentGroup.testUrl.takeFirstValid([defaultTestUrlVal]);
      for (final proxy in currentGroup.all.take(60)) {
        final delay = delayMap[testUrl]?[proxy.name];
        final isSelected =
            ref.read(selectedProxyNameProvider(currentGroup.name)) == proxy.name;
        entries.add(
          _PaletteEntry(
            kind: _PaletteItemKind.proxy,
            title: proxy.name,
            subtitle: currentGroup.name,
            icon: isSelected ? QuanXIcons.check : QuanXIcons.waypoints,
            accentColor: isSelected ? const Color(0xFF34C759) : null,
            trailingText: delay != null && delay > 0 ? '${delay}ms' : null,
            searchBlob: 'node proxy ${proxy.name} ${currentGroup.name}',
            onExecute: () {
              ref
                  .read(profilesActionProvider.notifier)
                  .updateCurrentSelectedMap(currentGroup.name, proxy.name);
              ref
                  .read(proxiesActionProvider.notifier)
                  .changeProxy(
                    groupName: currentGroup.name,
                    proxyName: proxy.name,
                  );
            },
          ),
        );
      }
    }

    // 4. Configured AppFlow apps
    for (final app in appFlowApps) {
      entries.add(
        _PaletteEntry(
          kind: _PaletteItemKind.app,
          title: app.name,
          subtitle: app.targetProxy?.isNotEmpty == true
              ? 'AppFlow → ${app.targetProxy}'
              : 'AppFlow',
          icon: QuanXIcons.split,
          searchBlob: 'appflow app ${app.name} ${app.targetProxy ?? ''}',
          onExecute: () {
            ref.read(appFlowSelectedAppIdProvider.notifier).select(app.id);
            globalState.container
                .read(currentPageLabelProvider.notifier)
                .toPage(PageLabel.appFlow);
          },
        ),
      );
    }

    return entries;
  }

  List<_PaletteEntry> _filter(List<_PaletteEntry> all, String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return all.take(14).toList();
    }
    final terms = trimmed.split(RegExp(r'\s+'));
    return all.where((entry) {
      final hay =
          '${entry.title} ${entry.subtitle} ${entry.searchBlob}'.toLowerCase();
      return terms.every(hay.contains);
    }).take(24).toList();
  }

  void _runEntry(_PaletteEntry entry) {
    Navigator.of(context).pop();
    scheduleMicrotask(entry.onExecute);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final allEntries = _buildEntries(context);
    final filtered = _filter(allEntries, _queryController.text);
    final clampedIndex = filtered.isEmpty
        ? 0
        : _selectedIndex.clamp(0, filtered.length - 1);

    return Align(
      alignment: const Alignment(0, -0.25),
      child: Material(
        type: MaterialType.transparency,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              Navigator.of(context).pop();
            },
            const SingleActivator(LogicalKeyboardKey.arrowDown): () {
              if (filtered.isEmpty) return;
              setState(() {
                _selectedIndex = (clampedIndex + 1) % filtered.length;
              });
            },
            const SingleActivator(LogicalKeyboardKey.arrowUp): () {
              if (filtered.isEmpty) return;
              setState(() {
                _selectedIndex =
                    (clampedIndex - 1 + filtered.length) % filtered.length;
              });
            },
            const SingleActivator(LogicalKeyboardKey.enter): () {
              if (filtered.isNotEmpty) {
                _runEntry(filtered[clampedIndex]);
              }
            },
          },
          child: SizedBox(
            width: 560,
            height: 400,
            child: MacGlassSurface(
              radius: MacGlassRadii.popover,
              blur: true,
              blurSigma: 20,
              overlay: true,
              enableHoverSheen: false,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tokens.overlayFill,
                  tokens.overlayFill.withValues(alpha: tokens.isDark ? 0.88 : 0.90),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                    child: Row(
                      children: [
                        Icon(
                          QuanXIcons.search,
                          size: 18,
                          color: tokens.isDark
                              ? Colors.white.withValues(alpha: 0.65)
                              : const Color(0xFF646B76),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _queryController,
                            focusNode: _inputFocus,
                            autofocus: true,
                            onChanged: (_) => setState(() => _selectedIndex = 0),
                            onSubmitted: (_) {
                              if (filtered.isNotEmpty) {
                                _runEntry(filtered[clampedIndex]);
                              }
                            },
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontSize: 15),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText:
                                  context.appLocalizations.macCommandPaletteHint,
                              hintStyle: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.quanX.textTertiary,
                                  ),
                            ),
                          ),
                        ),
                        MacGlassPill(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          child: Text(
                            'ESC',
                            style: macMonoStyle(
                              Theme.of(context).textTheme.labelSmall,
                              fontSize: 10,
                              color: context.quanX.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: tokens.hairlineBorder),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              context.appLocalizations.macNoResults,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: context.quanX.textTertiary),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final entry = filtered[index];
                              final selected = index == clampedIndex;
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                onEnter: (_) {
                                  if (_selectedIndex != index) {
                                    setState(() => _selectedIndex = index);
                                  }
                                },
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _runEntry(entry),
                                  child: Container(
                                    height: 40,
                                    margin: const EdgeInsets.only(bottom: 2),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        MacGlassRadii.nav,
                                      ),
                                      color: selected
                                          ? tokens.accent.withValues(
                                              alpha: tokens.isDark ? 0.28 : 0.14,
                                            )
                                          : Colors.transparent,
                                      border: selected
                                          ? Border.all(
                                              color: tokens.accent.withValues(
                                                alpha: 0.35,
                                              ),
                                              width: 0.75,
                                            )
                                          : null,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          entry.icon,
                                          size: 16,
                                          color: entry.accentColor ??
                                              (selected
                                                  ? tokens.accent
                                                  : context.quanX.textSecondary),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            entry.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  fontWeight: selected
                                                      ? FontWeight.w600
                                                      : FontWeight.w500,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          entry.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: context.quanX.textTertiary,
                                              ),
                                        ),
                                        if (entry.trailingText != null) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            entry.trailingText!,
                                            style: macMonoStyle(
                                              Theme.of(context)
                                                  .textTheme
                                                  .labelSmall,
                                              fontSize: 11,
                                              color: selected
                                                  ? tokens.accent
                                                  : context.quanX.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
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
