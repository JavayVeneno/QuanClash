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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          // Inline Liquid Glass Search Field
          SizedBox(
            width: 220,
            height: 32,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: tokens.sunkenWell,
                borderRadius: BorderRadius.circular(MacGlassRadii.control),
                border: Border.all(color: tokens.hairlineBorder, width: 0.75),
              ),
              child: Row(
                children: [
                  Icon(QuanXIcons.search, size: 13.5, color: qx.textTertiary),
                  const SizedBox(width: 6),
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
                        hintStyle: Theme.of(context).textTheme.bodySmall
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
                      child: Icon(
                        QuanXIcons.x,
                        size: 13,
                        color: qx.textTertiary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Region / All View Mode Segmented Control
          SizedBox(
            width: 132,
            child: MacGlassSegmentedControl<ProxiesGroupMode>(
              items: const [ProxiesGroupMode.region, ProxiesGroupMode.all],
              selected: mode,
              height: 30,
              labelBuilder: (item) => item == ProxiesGroupMode.region
                  ? appLocalizations.proxiesViewRegion
                  : appLocalizations.proxiesViewAll,
              onSelected: (next) {
                ref.read(proxiesViewModeProvider.notifier).updateMode(next);
              },
            ),
          ),
          const SizedBox(width: 8),
          MacGlassPill(
            onTap: () => _proxiesTabKey.currentState?.scrollToGroupSelected(),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Tooltip(
              message: appLocalizations.proxiesLocateSelected,
              child: Icon(QuanXIcons.locate, size: 14, color: qx.textSecondary),
            ),
          ),
          const SizedBox(width: 6),
          MacGlassPill(
            onTap: () {
              final nextType = proxiesType == ProxiesType.list
                  ? ProxiesType.tab
                  : ProxiesType.list;
              ref
                  .read(proxiesStyleSettingProvider.notifier)
                  .update((s) => s.copyWith(type: nextType));
            },
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Tooltip(
              message: proxiesType == ProxiesType.list ? '网格视图' : '列表视图',
              child: Icon(
                proxiesType == ProxiesType.list
                    ? QuanXIcons.layoutDashboard
                    : QuanXIcons.list,
                size: 14,
                color: qx.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          MacGlassPill(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProxyChainsPage(),
                ),
              );
            },
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Tooltip(
              message: appLocalizations.proxyChainTitle,
              child: MobiusIcon(size: 14, color: qx.textSecondary),
            ),
          ),
          const SizedBox(width: 6),
          CommonPopupBox(
            targetBuilder: (open) {
              return MacGlassPill(
                onTap: () => open(offset: const Offset(0, 12)),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                child: Icon(
                  QuanXIcons.slidersHorizontal,
                  size: 14,
                  color: qx.textSecondary,
                ),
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
          const Spacer(),
          // Crisp macOS Liquid Glass Delay Test Pill (replaces Android FAB)
          MacGlassPill(
            accentTint: tokens.accent,
            onTap: _macTesting ? null : _handleMacDelayTest,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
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
                  Icon(QuanXIcons.zap, size: 13.5, color: tokens.accent),
                const SizedBox(width: 6),
                Text(
                  _macTesting ? '测速中…' : appLocalizations.delayTest,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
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
