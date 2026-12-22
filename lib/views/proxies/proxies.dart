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
  final TextEditingController _macSearchController = TextEditingController();
  final BackdropKey _macBarBackdropKey = BackdropKey();
  bool _hasProviders = false;
  bool _macTesting = false;

  Widget _buildSearchAction(BuildContext context) {
    return IconButton(
      tooltip: context.appLocalizations.search,
      onPressed: () {
        _scaffoldKey.currentState?.handleToSearch();
      },
      icon: const Icon(QuanXIcons.search),
    );
  }

  Widget _buildViewModeAction(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final mode = ref.watch(proxiesViewModeProvider);
    return CommonPopupBox(
      targetBuilder: (open) {
        return IconButton(
          tooltip: appLocalizations.proxiesViewMode,
          onPressed: () {
            final isMobile = ref.read(isMobileViewProvider);
            open(offset: Offset(0, isMobile ? 0 : 20));
          },
          icon: const Icon(QuanXIcons.eye),
        );
      },
      popup: CommonPopupMenu(
        minWidth: 180,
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
      _buildSearchAction(context),
      IconButton(
        tooltip: appLocalizations.proxiesLocateSelected,
        onPressed: () {
          _proxiesTabKey.currentState?.scrollToGroupSelected();
        },
        icon: const Icon(QuanXIcons.locate),
      ),
      _buildViewModeAction(context),
      if (system.isDesktop)
        Tooltip(
          message: appLocalizations.proxyChainTitle,
          child: IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProxyChainsPage(),
                ),
              );
            },
            icon: const MobiusIcon(size: 19),
          ),
        ),
      CommonPopupBox(
        targetBuilder: (open) {
          return IconButton(
            onPressed: () {
              final isMobile = ref.read(isMobileViewProvider);
              open(offset: Offset(0, isMobile ? 0 : 20));
            },
            icon: const Icon(QuanXIcons.ellipsisVertical),
          );
        },
        popup: CommonPopupMenu(
          items: [
            PopupMenuItemData(
              icon: Icons.policy_outlined,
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
          if (system.isMacOS && _macSearchController.text.isNotEmpty) {
            _macSearchController.clear();
            _onSearch('');
            if (mounted) {
              setState(() {});
            }
          }
        }
      },
    );
  }

  @override
  void dispose() {
    _macSearchController.dispose();
    super.dispose();
  }

  Future<void> _handleMacDelayTest() async {
    if (_macTesting) return;
    setState(() => _macTesting = true);
    try {
      await _proxiesTabKey.currentState?.delayTestCurrentGroup();
    } finally {
      if (mounted) {
        setState(() => _macTesting = false);
      }
    }
  }

  Widget _buildMacHeaderBar(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final qx = context.quanX;
    final appLocalizations = context.appLocalizations;
    final mode = ref.watch(proxiesViewModeProvider);
    final proxiesType = ref.watch(
      proxiesStyleSettingProvider.select((state) => state.type),
    );

    return BackdropGroup(
      backdropKey: _macBarBackdropKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final compactDelayButton = maxWidth < 560;
            final searchWidth = (maxWidth - 360).clamp(110.0, 210.0);
            final segmentWidth = maxWidth < 520 ? 108.0 : 132.0;

            return Row(
              children: [
                // Shared-Backdrop Liquid Glass Search Capsule (Native SF Symbol)
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: 96,
                      maxWidth: searchWidth,
                    ),
                    child: SizedBox(
                      height: 32,
                      child: MacGlassSurface(
                        radius: MacGlassRadii.pill,
                        blur: true,
                        blurSigma: 16,
                        backdropKey: _macBarBackdropKey,
                        shadow: false,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        child: Row(
                          children: [
                            MacIcon(
                              MacSFSymbols.search,
                              fallback: QuanXIcons.search,
                              size: 13.5,
                              color: qx.textTertiary,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: TextField(
                                controller: _macSearchController,
                                onChanged: (value) {
                                  _onSearch(value);
                                  setState(() {});
                                },
                                style: Theme.of(context).textTheme.bodySmall,
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  hintText: appLocalizations.search,
                                  hintStyle: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: qx.textTertiary),
                                ),
                              ),
                            ),
                            if (_macSearchController.text.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  _macSearchController.clear();
                                  _onSearch('');
                                  setState(() {});
                                },
                                child: MacIcon(
                                  MacSFSymbols.close,
                                  fallback: QuanXIcons.x,
                                  size: 12,
                                  color: qx.textTertiary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Spring-sliding Liquid Glass View Mode Capsule (Region / All)
                SizedBox(
                  width: segmentWidth,
                  child: MacGlassSegmentedControl<ProxiesGroupMode>(
                    items: const [ProxiesGroupMode.region, ProxiesGroupMode.all],
                    selected: mode,
                    height: 30,
                    pillShape: true,
                    labelBuilder: (item) => item == ProxiesGroupMode.region
                        ? appLocalizations.proxiesViewRegion
                        : appLocalizations.proxiesViewAll,
                    onSelected: (next) {
                      ref
                          .read(proxiesViewModeProvider.notifier)
                          .updateMode(next);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                // Shared-Backdrop Liquid Glass Action Cluster (Native SF Symbols!)
                MacGlassSurface(
                  radius: MacGlassRadii.pill,
                  blur: true,
                  blurSigma: 16,
                  backdropKey: _macBarBackdropKey,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MacBarIconButton(
                        symbol: MacSFSymbols.locate,
                        fallback: QuanXIcons.locate,
                        tooltip: appLocalizations.proxiesLocateSelected,
                        onTap: () => _proxiesTabKey.currentState
                            ?.scrollToGroupSelected(),
                      ),
                      _MacBarIconButton(
                        symbol: proxiesType == ProxiesType.list
                            ? MacSFSymbols.grid
                            : MacSFSymbols.list,
                        fallback: proxiesType == ProxiesType.list
                            ? QuanXIcons.layoutDashboard
                            : QuanXIcons.list,
                        tooltip: proxiesType == ProxiesType.list
                            ? appLocalizations.macGridView
                            : appLocalizations.macListView,
                        onTap: () {
                          final nextType = proxiesType == ProxiesType.list
                              ? ProxiesType.tab
                              : ProxiesType.list;
                          ref
                              .read(proxiesStyleSettingProvider.notifier)
                              .update((s) => s.copyWith(type: nextType));
                        },
                      ),
                      _MacBarIconButton(
                        symbol: MacSFSymbols.chain,
                        fallback: QuanXIcons.waypoints,
                        tooltip: appLocalizations.proxyChainTitle,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ProxyChainsPage(),
                            ),
                          );
                        },
                      ),
                      CommonPopupBox(
                        targetBuilder: (open) {
                          return _MacBarIconButton(
                            symbol: MacSFSymbols.more,
                            fallback: QuanXIcons.ellipsisVertical,
                            tooltip: appLocalizations.more,
                            onTap: () => open(offset: const Offset(0, 12)),
                          );
                        },
                        popup: CommonPopupMenu(
                          items: [
                            PopupMenuItemData(
                              icon: Icons.policy_outlined,
                              label: appLocalizations.nodeQualityTitle,
                              onPressed: () => _openNodeQuality(context),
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
                                    builder: (_) => const ProvidersView(),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 8),
                // Shared-Backdrop Liquid Glass Delay Test Pill
                Tooltip(
                  message: appLocalizations.delayTest,
                  child: MacGlassSurface(
                    radius: MacGlassRadii.pill,
                    blur: true,
                    blurSigma: 16,
                    backdropKey: _macBarBackdropKey,
                    shadow: false,
                    accentTint: tokens.accent,
                    accentTintAlpha: tokens.isDark ? 0.20 : 0.12,
                    borderColor: tokens.accent.withValues(alpha: 0.45),
                    padding: EdgeInsets.symmetric(
                      horizontal: compactDelayButton ? 9 : 13,
                      vertical: 6,
                    ),
                    onTap: _macTesting ? null : _handleMacDelayTest,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_macTesting)
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: tokens.accent,
                            ),
                          )
                        else
                          MacIcon(
                            MacSFSymbols.delayTest,
                            fallback: QuanXIcons.zap,
                            size: 13,
                            color: tokens.accent,
                          ),
                        if (!compactDelayButton) ...[
                          const SizedBox(width: 6),
                          Text(
                            _macTesting
                                ? appLocalizations.macTestingDelay
                                : appLocalizations.delayTest,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.accent,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final proxiesType = ref.watch(
      proxiesStyleSettingProvider.select((state) => state.type),
    );
    final isLoading = ref.watch(loadingProvider(LoadingTag.proxies));
    if (system.isMacOS) {
      return CommonScaffold(
        hideTitle: true,
        hideAppBar: true,
        key: _scaffoldKey,
        isLoading: isLoading,
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        appBarBackgroundColor: Colors.transparent,
        showAppBarDivider: false,
        title: context.appLocalizations.proxies,
        body: Column(
          children: [
            _buildMacHeaderBar(context),
            Expanded(
              child: ProxiesTabView(
                key: _proxiesTabKey,
                listMode: proxiesType == ProxiesType.list,
              ),
            ),
          ],
        ),
      );
    }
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

class _MacBarIconButton extends StatefulWidget {
  const _MacBarIconButton({
    required this.symbol,
    required this.fallback,
    required this.tooltip,
    required this.onTap,
  });

  final String symbol;
  final IconData fallback;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_MacBarIconButton> createState() => _MacBarIconButtonState();
}

class _MacBarIconButtonState extends State<_MacBarIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 28,
            height: 26,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(MacGlassRadii.pill),
              color: _hovered
                  ? (tokens.isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.06))
                  : Colors.transparent,
            ),
            child: Center(
              child: MacIcon(
                widget.symbol,
                fallback: widget.fallback,
                size: 14,
                color: _hovered
                    ? context.quanX.textPrimary
                    : context.quanX.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
