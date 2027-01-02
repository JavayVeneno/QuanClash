import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/state.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/dashboard/widgets/dashboard_style.dart';
import 'package:quanclash/views/proxies/providers.dart';
import 'package:quanclash/widgets/widgets.dart';

import 'chains/chains_page.dart';
import 'common.dart' as proxies_common;
import 'proxies_toolbar.dart';
import 'tab.dart';

class ProxiesView extends ConsumerStatefulWidget {
  const ProxiesView({super.key});

  @override
  ConsumerState<ProxiesView> createState() => _ProxiesViewState();
}

class _ProxiesViewState extends ConsumerState<ProxiesView> {
  final GlobalKey<CommonScaffoldState> _scaffoldKey = GlobalKey();
  final GlobalKey<ProxiesTabViewState> _proxiesTabKey = GlobalKey();
  final GlobalKey<ProxiesGlassToolbarState> _toolbarKey = GlobalKey();
  bool _hasProviders = false;
  bool _testingDelay = false;
  bool _testingPurity = false;
  int _purityCompleted = 0;
  int _purityTotal = 0;
  int _purityRunToken = 0;

  @override
  void dispose() {
    _purityRunToken++;
    super.dispose();
  }

  void _handleToggleViewMode() {
    final current = ref.read(proxiesViewModeProvider);
    final next = current == ProxiesGroupMode.region
        ? ProxiesGroupMode.all
        : ProxiesGroupMode.region;
    ref.read(proxiesViewModeProvider.notifier).updateMode(next);
  }

  void _handleToggleLayoutMode() {
    ref.read(proxiesStyleSettingProvider.notifier).update((state) {
      final next = state.type == ProxiesType.list
          ? ProxiesType.tab
          : ProxiesType.list;
      return state.copyWith(type: next);
    });
  }

  void _handleSortLeftClick() {
    ref.read(proxiesStyleSettingProvider.notifier).update((state) {
      if (state.sortType == ProxiesSortType.none) {
        return state.copyWith(
          sortType: ProxiesSortType.delay,
          sortAscending: true,
        );
      }
      return state.copyWith(sortAscending: !state.sortAscending);
    });
  }

  void _handleSelectSortType(ProxiesSortType sortType) {
    ref.read(proxiesStyleSettingProvider.notifier).update((state) {
      return state.copyWith(sortType: sortType);
    });
  }

  void _handleToggleSortDirection() {
    ref.read(proxiesStyleSettingProvider.notifier).update((state) {
      final nextType = state.sortType == ProxiesSortType.none
          ? ProxiesSortType.delay
          : state.sortType;
      return state.copyWith(
        sortType: nextType,
        sortAscending: !state.sortAscending,
      );
    });
  }

  Future<void> _handleDelayTest() async {
    if (_testingDelay) {
      return;
    }
    setState(() => _testingDelay = true);
    try {
      await _proxiesTabKey.currentState?.delayTestCurrentGroup();
    } finally {
      if (mounted) {
        setState(() => _testingDelay = false);
      }
    }
  }

  Future<void> _handleBatchPurityTest() async {
    if (_testingPurity) {
      _purityRunToken++;
      return;
    }
    final l10n = context.appLocalizations;
    if (ref.read(coreStatusProvider) != CoreStatus.connected ||
        !ref.read(initProvider)) {
      globalState.showNotifier(l10n.nodeQualityInactive);
      return;
    }
    final targets = proxies_common.resolveBatchPurityTargets(
      proxies: _proxiesTabKey.currentState?.currentGroupProxies ?? const [],
      existingResults: ref.read(nodeQualityResultsProvider),
    );
    if (targets.isEmpty) {
      globalState.showNotifier(l10n.proxiesBatchPurityEmpty);
      return;
    }
    final token = ++_purityRunToken;
    setState(() {
      _testingPurity = true;
      _purityCompleted = 0;
      _purityTotal = targets.length;
    });
    final summary = await proxies_common.runBatchPurityTest(
      targets: targets,
      probe: (name) => coreController.testNodeQuality(
        name,
        includeNetwork: false,
        includeRisk: true,
        riskApiUrl: '',
      ),
      onResult: (result) {
        if (!mounted) {
          return;
        }
        ref.read(nodeQualityResultsProvider.notifier).put(result);
      },
      onProgress: (completed, total) {
        if (mounted && _purityRunToken == token) {
          setState(() {
            _purityCompleted = completed;
            _purityTotal = total;
          });
        }
      },
      isCancelled: () => !mounted || _purityRunToken != token,
    );
    if (!mounted) {
      return;
    }
    if (_purityRunToken == token) {
      setState(() => _testingPurity = false);
    }
    if (summary.succeeded > 0) {
      ref.read(sortNumProvider.notifier).add();
    }
    if (summary.cancelled) {
      globalState.showNotifier(
        l10n.proxiesBatchPurityCancelled(summary.succeeded, summary.completed),
      );
      return;
    }
    globalState.showNotifier(
      l10n.proxiesBatchPurityDone(summary.succeeded, summary.total),
    );
  }

  List<Widget> _buildLeadingActions(BuildContext context) {
    final isMobile = ref.watch(isMobileViewProvider);
    final viewMode = ref.watch(proxiesViewModeProvider);
    final style = ref.watch(
      proxiesStyleSettingProvider.select(
        (state) => (state.type, state.sortType, state.sortAscending),
      ),
    );
    final searchQuery = ref.watch(queryProvider(QueryTag.proxies));

    return [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ProxiesGlassToolbar(
            key: _toolbarKey,
            isMobile: isMobile,
            showChainButton: system.isDesktop,
            hasProviders: _hasProviders,
            viewMode: viewMode,
            proxiesType: style.$1,
            sortType: style.$2,
            sortAscending: style.$3,
            testingPurity: _testingPurity,
            purityCompleted: _purityCompleted,
            purityTotal: _purityTotal,
            testingDelay: _testingDelay,
            searchQuery: searchQuery,
            onSearchChanged: _onSearch,
            onMobileSearchTap: () {
              _scaffoldKey.currentState?.handleToSearch();
            },
            onLocate: () {
              _proxiesTabKey.currentState?.scrollToGroupSelected();
            },
            onToggleViewMode: _handleToggleViewMode,
            onToggleLayoutMode: _handleToggleLayoutMode,
            onSortLeftClick: _handleSortLeftClick,
            onSelectSortType: _handleSelectSortType,
            onToggleSortDirection: _handleToggleSortDirection,
            onOpenChains: () {
              if (system.isDesktop) {
                ref
                    .read(currentPageLabelProvider.notifier)
                    .toPage(PageLabel.proxyChains);
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProxyChainsPage(),
                ),
              );
            },
            onBatchPurityTest: _handleBatchPurityTest,
            onOpenProviders: () {
              showExtend(
                context,
                builder: (_) => const ProvidersView(),
              );
            },
            onDelayTest: _handleDelayTest,
          ),
        ),
      ),
    ];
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
          _toolbarKey.currentState?.collapseSearch();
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
