import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/common.dart';
import 'package:quanclash/models/state.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/dashboard/widgets/dashboard_style.dart';
import 'package:quanclash/views/proxies/providers.dart';
import 'package:quanclash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chains/chains_page.dart';
import 'common.dart' as proxies_common;
import 'node_quality.dart';
import 'setting.dart';
import 'tab.dart';

class ProxiesView extends ConsumerStatefulWidget {
  const ProxiesView({super.key});

  @override
  ConsumerState<ProxiesView> createState() => _ProxiesViewState();
}

class _ProxiesViewState extends ConsumerState<ProxiesView> {
  final GlobalKey<CommonScaffoldState> _scaffoldKey = GlobalKey();
  final GlobalKey<ProxiesTabViewState> _proxiesTabKey = GlobalKey();
  bool _hasProviders = false;

  Widget _buildSearchOrb(BuildContext context) {
    return _LiquidToolbarOrb(
      tooltip: context.appLocalizations.search,
      onTap: () {
        _scaffoldKey.currentState?.handleToSearch();
      },
      child: const Icon(QuanXIcons.search, size: 15.5),
    );
  }

  Widget _buildViewModeClusterButton(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final mode = ref.watch(proxiesViewModeProvider);
    return CommonPopupBox(
      targetBuilder: (open) {
        return _LiquidClusterIconButton(
          tooltip: appLocalizations.proxiesViewMode,
          onTap: () {
            final isMobile = ref.read(isMobileViewProvider);
            open(offset: Offset(0, isMobile ? 8 : 28));
          },
          child: Icon(
            mode == ProxiesGroupMode.region
                ? QuanXIcons.globe
                : QuanXIcons.list,
            size: 15.5,
          ),
        );
      },
      popup: CommonPopupMenu(
        minWidth: 176,
        items: [
          PopupMenuItemData(
            icon: mode == ProxiesGroupMode.all
                ? QuanXIcons.check
                : QuanXIcons.list,
            label: appLocalizations.proxiesViewAll,
            onPressed: () {
              ref
                  .read(proxiesViewModeProvider.notifier)
                  .updateMode(ProxiesGroupMode.all);
            },
          ),
          PopupMenuItemData(
            icon: mode == ProxiesGroupMode.region
                ? QuanXIcons.check
                : QuanXIcons.globe,
            label: appLocalizations.proxiesViewRegion,
            onPressed: () {
              ref
                  .read(proxiesViewModeProvider.notifier)
                  .updateMode(ProxiesGroupMode.region);
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLeadingActions(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return [
      Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSearchOrb(context),
            const SizedBox(width: 8),
            _LiquidToolbarCluster(
              children: [
                _LiquidClusterIconButton(
                  tooltip: appLocalizations.proxiesLocateSelected,
                  onTap: () {
                    _proxiesTabKey.currentState?.scrollToGroupSelected();
                  },
                  child: const Icon(QuanXIcons.locate, size: 15.5),
                ),
                _buildViewModeClusterButton(context),
                if (system.isDesktop) ...[
                  const _LiquidClusterDivider(),
                  _LiquidClusterIconButton(
                    tooltip: appLocalizations.proxyChainTitle,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProxyChainsPage(),
                        ),
                      );
                    },
                    child: const MobiusIcon(size: 16.5),
                  ),
                ],
                const _LiquidClusterDivider(),
                CommonPopupBox(
                  targetBuilder: (open) {
                    return _LiquidClusterIconButton(
                      tooltip: appLocalizations.more,
                      onTap: () {
                        final isMobile = ref.read(isMobileViewProvider);
                        open(offset: Offset(0, isMobile ? 8 : 28));
                      },
                      child: const Icon(
                        QuanXIcons.ellipsisVertical,
                        size: 15.5,
                      ),
                    );
                  },
                  popup: CommonPopupMenu(
                    minWidth: 184,
                    items: [
                      PopupMenuItemData(
                        icon: QuanXIcons.shield,
                        label: appLocalizations.nodeQualityTitle,
                        onPressed: () {
                          _openNodeQuality(context);
                        },
                      ),
                      PopupMenuItemData(
                        icon: QuanXIcons.slidersHorizontal,
                        label: appLocalizations.settings,
                        onPressed: () {
                          showDialog<void>(
                            context: context,
                            builder: (_) => const ProxiesSettingDialog(),
                          );
                        },
                      ),
                      if (_hasProviders)
                        PopupMenuItemData(
                          icon: QuanXIcons.listChecks,
                          label: appLocalizations.providers,
                          onPressed: () {
                            showExtend(
                              context,
                              builder: (_) {
                                return const ProvidersView();
                              },
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  void _openNodeQuality(BuildContext context) {
    final groupName = proxies_common.getCurrentGroupName();
    final selectedName = groupName == null
        ? null
        : ref.read(selectedProxyNameProvider(groupName));
    final proxyName = selectedName == null || selectedName.isEmpty
        ? ''
        : ref.read(realSelectedProxyStateProvider(selectedName)).proxyName;
    if (proxyName.isEmpty) {
      globalState.showNotifier(context.appLocalizations.nodeQualityPickNode);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (_) => NodeQualityDialog(proxyName: proxyName),
    );
  }

  Widget? _buildFAB() {
    return DelayTestButton(
      onClick: () async {
        await _proxiesTabKey.currentState?.delayTestCurrentGroup();
      },
    );
  }

  void _onSearch(String value) {
    ref.read(queryProvider(QueryTag.proxies).notifier).value = value;
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual(providersProvider.select((state) => state.isNotEmpty), (
      prev,
      next,
    ) {
      if (prev != next) {
        setState(() {
          _hasProviders = next;
        });
      }
    }, fireImmediately: true);
    ref.listenManual(
      currentPageLabelProvider.select((state) => state == PageLabel.proxies),
      (prev, next) {
        if (prev != next && next == false) {
          _scaffoldKey.currentState?.handleExitSearching();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final proxiesType = ref.watch(
      proxiesStyleSettingProvider.select((state) => state.type),
    );
    final isLoading = ref.watch(loadingProvider(LoadingTag.proxies));
    final background = DashboardPalette.background(context);
    return CommonScaffold(
      hideTitle: true,
      key: _scaffoldKey,
      isLoading: isLoading,
      resizeToAvoidBottomInset: false,
      backgroundColor: background,
      appBarBackgroundColor: background,
      showAppBarDivider: false,
      floatingActionButton: _buildFAB(),
      leadingActions: _buildLeadingActions(context),
      title: context.appLocalizations.proxies,
      searchState: AppBarSearchState(onSearch: _onSearch, autoAddSearch: false),
      body: ProxiesTabView(
        key: _proxiesTabKey,
        listMode: proxiesType == ProxiesType.list,
      ),
    );
  }
}

/// Detached circular Liquid Glass search button matching the iOS 26 / glass-kit
/// floating Search orb aesthetic.
class _LiquidToolbarOrb extends StatefulWidget {
  const _LiquidToolbarOrb({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_LiquidToolbarOrb> createState() => _LiquidToolbarOrbState();
}

class _LiquidToolbarOrbState extends State<_LiquidToolbarOrb> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final accent = DashboardPalette.accent(context);
    final quanX = context.quanX;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _hovered
                  ? Color.alphaBlend(
                      accent.withValues(alpha: isDark ? 0.22 : 0.10),
                      isDark ? const Color(0xFF1F2230) : Colors.white,
                    )
                  : (isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : Colors.white.withValues(alpha: 0.82)),
              border: Border.all(
                color: _hovered
                    ? accent.withValues(alpha: 0.35)
                    : (isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.06)),
                width: 0.85,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconTheme(
              data: IconThemeData(
                size: 15.5,
                color: _hovered ? accent : quanX.textSecondary,
              ),
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cohesive Liquid Glass capsule cluster unifying toolbar actions into a single
/// calm frosted pill with consistent optical stroke weight.
class _LiquidToolbarCluster extends StatelessWidget {
  const _LiquidToolbarCluster({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.06),
          width: 0.85,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _LiquidClusterIconButton extends StatefulWidget {
  const _LiquidClusterIconButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_LiquidClusterIconButton> createState() =>
      _LiquidClusterIconButtonState();
}

class _LiquidClusterIconButtonState extends State<_LiquidClusterIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = DashboardPalette.accent(context);
    final quanX = context.quanX;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 30,
            height: 24,
            decoration: BoxDecoration(
              color: _hovered
                  ? accent.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconTheme(
              data: IconThemeData(
                size: 15.5,
                color: _hovered ? accent : quanX.textSecondary,
              ),
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidClusterDivider extends StatelessWidget {
  const _LiquidClusterDivider();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    return Container(
      width: 1,
      height: 13,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: isDark
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.black.withValues(alpha: 0.08),
    );
  }
}
