import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/views/proxies/proxies_toolbar.dart';
import 'package:quanclash/views/proxies/toolbar_icons.dart';
import 'package:quanclash/widgets/mobius_icon.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('zh', 'CN'),
    supportedLocales: AppLocalizations.delegate.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

class _ToolbarHarness extends StatefulWidget {
  const _ToolbarHarness({
    super.key,
    this.hasProviders = false,
    this.testingPurity = false,
    this.purityCompleted = 0,
    this.purityTotal = 0,
    this.onBatchPurityTest,
    this.onDelayTestFuture,
  });

  final bool hasProviders;
  final bool testingPurity;
  final int purityCompleted;
  final int purityTotal;
  final VoidCallback? onBatchPurityTest;
  final Future<void> Function()? onDelayTestFuture;

  @override
  State<_ToolbarHarness> createState() => _ToolbarHarnessState();
}

class _ToolbarHarnessState extends State<_ToolbarHarness> {
  ProxiesGroupMode viewMode = ProxiesGroupMode.region;
  ProxiesType proxiesType = ProxiesType.tab;
  ProxiesSortType sortType = ProxiesSortType.none;
  bool sortAscending = true;
  bool testingDelay = false;
  String searchQuery = '';
  int delayCalls = 0;

  @override
  Widget build(BuildContext context) {
    return ProxiesGlassToolbar(
      isMobile: false,
      showChainButton: true,
      hasProviders: widget.hasProviders,
      viewMode: viewMode,
      proxiesType: proxiesType,
      sortType: sortType,
      sortAscending: sortAscending,
      testingPurity: widget.testingPurity,
      purityCompleted: widget.purityCompleted,
      purityTotal: widget.purityTotal,
      testingDelay: testingDelay,
      searchQuery: searchQuery,
      onSearchChanged: (value) => setState(() => searchQuery = value),
      onMobileSearchTap: () {},
      onLocate: () {},
      onToggleViewMode: () {
        setState(() {
          viewMode = viewMode == ProxiesGroupMode.region
              ? ProxiesGroupMode.all
              : ProxiesGroupMode.region;
        });
      },
      onToggleLayoutMode: () {
        setState(() {
          proxiesType = proxiesType == ProxiesType.tab
              ? ProxiesType.list
              : ProxiesType.tab;
        });
      },
      onSortLeftClick: () {
        setState(() {
          if (sortType == ProxiesSortType.none) {
            sortType = ProxiesSortType.delay;
            sortAscending = true;
          } else {
            sortAscending = !sortAscending;
          }
        });
      },
      onSelectSortType: (next) => setState(() => sortType = next),
      onToggleSortDirection: () {
        setState(() {
          if (sortType == ProxiesSortType.none) {
            sortType = ProxiesSortType.delay;
          }
          sortAscending = !sortAscending;
        });
      },
      onOpenChains: () {},
      onBatchPurityTest: widget.onBatchPurityTest ?? () {},
      onOpenProviders: () {},
      onDelayTest: () async {
        if (testingDelay) {
          return;
        }
        delayCalls++;
        setState(() => testingDelay = true);
        try {
          await widget.onDelayTestFuture?.call();
        } finally {
          if (mounted) {
            setState(() => testingDelay = false);
          }
        }
      },
    );
  }
}

void main() {
  testWidgets(
    'renders flattened glass ribbon buttons without dividers, inner boxes, more, or settings',
    (tester) async {
      await tester.pumpWidget(_wrap(const _ToolbarHarness()));
      await tester.pump();

      expect(find.byKey(const ValueKey('proxies_toolbar_search')), findsOneWidget);
      expect(find.byKey(const ValueKey('proxies_toolbar_locate')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('proxies_toolbar_view_mode')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('proxies_toolbar_layout_mode')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('proxies_toolbar_sort')), findsOneWidget);
      expect(find.byKey(const ValueKey('proxies_toolbar_chain')), findsOneWidget);
      expect(find.byKey(const ValueKey('proxies_toolbar_purity')), findsOneWidget);
      expect(find.byKey(const ValueKey('proxies_toolbar_delay')), findsOneWidget);
      expect(find.byKey(const ValueKey('proxies_toolbar_providers')), findsNothing);
      expect(find.byType(MobiusIcon), findsOneWidget);
      expect(find.text('设置'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(Divider), findsNothing);
      expect(find.byType(VerticalDivider), findsNothing);

      // No inner 1px divider containers or inner CustomPaint rim borders inside buttons.
      final ribbonSort = find.byKey(const ValueKey('proxies_toolbar_sort'));
      await tester.tap(ribbonSort);
      await tester.pumpAndSettle();
      expect(find.text('延迟↑'), findsOneWidget);
      final sortCustomPaints = tester.widgetList<CustomPaint>(
        find.descendant(of: ribbonSort, matching: find.byType(CustomPaint)),
      );
      // Only the vector icon itself uses CustomPaint — zero inner border frame painter.
      expect(sortCustomPaints.length, 1);
      final sortDecorations = tester
          .widgetList<AnimatedContainer>(
            find.descendant(
              of: ribbonSort,
              matching: find.byType(AnimatedContainer),
            ),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>();
      for (final deco in sortDecorations) {
        expect(deco.border, isNull);
        expect(deco.color, Colors.transparent);
      }
    },
  );

  testWidgets('toggles view mode and layout mode icons cleanly', (tester) async {
    await tester.pumpWidget(_wrap(const _ToolbarHarness()));
    await tester.pump();

    ProxiesToolbarIcon iconIn(String key) {
      return tester.widget<ProxiesToolbarIcon>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(ProxiesToolbarIcon),
        ),
      );
    }

    expect(iconIn('proxies_toolbar_view_mode').kind, ProxiesToolbarIconKind.region);
    await tester.tap(find.byKey(const ValueKey('proxies_toolbar_view_mode')));
    await tester.pumpAndSettle();
    expect(iconIn('proxies_toolbar_view_mode').kind, ProxiesToolbarIconKind.all);

    expect(iconIn('proxies_toolbar_layout_mode').kind, ProxiesToolbarIconKind.card);
    await tester.tap(find.byKey(const ValueKey('proxies_toolbar_layout_mode')));
    await tester.pumpAndSettle();
    expect(iconIn('proxies_toolbar_layout_mode').kind, ProxiesToolbarIconKind.list);
  });

  testWidgets(
    'sort button left-clicks ASC/DESC and right-clicks menu to select purity',
    (tester) async {
      await tester.pumpWidget(_wrap(const _ToolbarHarness()));
      await tester.pump();

      final sortFinder = find.byKey(const ValueKey('proxies_toolbar_sort'));

      ProxiesToolbarIcon sortIcon() {
        return tester.widget<ProxiesToolbarIcon>(
          find.descendant(
            of: sortFinder,
            matching: find.byType(ProxiesToolbarIcon),
          ),
        );
      }

      expect(sortIcon().kind, ProxiesToolbarIconKind.sortAsc);
      expect(find.text('延迟↑'), findsNothing);

      await tester.tap(sortFinder);
      await tester.pumpAndSettle();
      expect(sortIcon().kind, ProxiesToolbarIconKind.sortBareAsc);
      expect(find.text('延迟↑'), findsOneWidget);

      await tester.tap(sortFinder);
      await tester.pumpAndSettle();
      expect(sortIcon().kind, ProxiesToolbarIconKind.sortBareDesc);
      expect(find.text('延迟↓'), findsOneWidget);

      final center = tester.getCenter(sortFinder);
      await tester.tapAt(center, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(find.text('按纯净度排序'), findsOneWidget);

      await tester.tap(find.text('按纯净度排序'));
      await tester.pumpAndSettle();
      expect(sortIcon().kind, ProxiesToolbarIconKind.sortBareDesc);
      expect(find.text('纯净↓'), findsOneWidget);
    },
  );

  testWidgets(
    'batch purity button shows spinner and progress when running and invokes cancel callback',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          _ToolbarHarness(
            testingPurity: false,
            onBatchPurityTest: () => taps++,
          ),
        ),
      );
      await tester.pump();

      final purityFinder = find.byKey(const ValueKey('proxies_toolbar_purity'));
      expect(
        tester
            .widget<Tooltip>(
              find.descendant(
                of: purityFinder,
                matching: find.byType(Tooltip),
              ),
            )
            .message,
        '纯净测试',
      );
      expect(find.byTooltip('批量检测纯净度'), findsNothing);
      expect(
        tester
            .widget<ProxiesToolbarIcon>(
              find.descendant(
                of: purityFinder,
                matching: find.byType(ProxiesToolbarIcon),
              ),
            )
            .kind,
        ProxiesToolbarIconKind.quality,
      );
      expect(find.byType(ProxiesToolbarSpinner), findsNothing);

      await tester.tap(purityFinder);
      expect(taps, 1);

      await tester.pumpWidget(
        _wrap(
          _ToolbarHarness(
            testingPurity: true,
            purityCompleted: 1,
            purityTotal: 3,
            onBatchPurityTest: () => taps++,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ProxiesToolbarSpinner), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);

      await tester.tap(purityFinder);
      expect(taps, 2);
    },
  );

  testWidgets(
    'delay button shows spinner while busy and guards duplicate taps',
    (tester) async {
      final completer = Completer<void>();
      final key = GlobalKey<_ToolbarHarnessState>();
      await tester.pumpWidget(
        _wrap(
          _ToolbarHarness(
            key: key,
            onDelayTestFuture: () => completer.future,
          ),
        ),
      );
      await tester.pump();

      final delayFinder = find.byKey(const ValueKey('proxies_toolbar_delay'));
      expect(find.byType(ProxiesToolbarSpinner), findsNothing);

      await tester.tap(delayFinder);
      await tester.pump();
      expect(find.byType(ProxiesToolbarSpinner), findsOneWidget);
      expect(key.currentState!.delayCalls, 1);

      await tester.tap(delayFinder);
      await tester.pump();
      expect(key.currentState!.delayCalls, 1);

      completer.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byType(ProxiesToolbarSpinner), findsNothing);
      expect(
        tester
            .widget<ProxiesToolbarIcon>(
              find.descendant(
                of: delayFinder,
                matching: find.byType(ProxiesToolbarIcon),
              ),
            )
            .kind,
        ProxiesToolbarIconKind.bolt,
      );
    },
  );

  testWidgets('providers button visibility follows hasProviders', (tester) async {
    await tester.pumpWidget(_wrap(const _ToolbarHarness(hasProviders: true)));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('proxies_toolbar_providers')),
      findsOneWidget,
    );
  });

  testWidgets('inline search orb expands, updates query, and clears', (
    tester,
  ) async {
    final key = GlobalKey<_ToolbarHarnessState>();
    await tester.pumpWidget(_wrap(_ToolbarHarness(key: key)));
    await tester.pump();

    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byKey(const ValueKey('proxies_toolbar_search')));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), '日本');
    await tester.pump();
    expect(key.currentState!.searchQuery, '日本');

    await tester.tap(find.byKey(const ValueKey('proxies_toolbar_search_clear')));
    await tester.pumpAndSettle();
    expect(key.currentState!.searchQuery, '');
    expect(find.byType(TextField), findsNothing);
  });
}
