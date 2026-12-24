import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/manager/mac_unified_shell.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/widgets/popup.dart';

List<NavigationItem> _buildTestNavItems() {
  return [
    NavigationItem(
      icon: const Icon(QuanXIcons.gauge),
      label: PageLabel.dashboard,
      builder: (_) => const SizedBox(),
    ),
    NavigationItem(
      icon: const Icon(QuanXIcons.shuffle),
      label: PageLabel.proxies,
      builder: (_) => const SizedBox(),
    ),
    NavigationItem(
      icon: const Icon(QuanXIcons.settings),
      label: PageLabel.settings,
      builder: (_) => const SizedBox(),
    ),
  ];
}

Widget _wrapShell({
  required List<NavigationItem> items,
  required int currentIndex,
  required ValueChanged<int> onSelected,
  Locale locale = const Locale('zh', 'CN'),
}) {
  return ProviderScope(
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.delegate.supportedLocales,
      theme: quanXThemeData(
        colorScheme: quanXColorScheme(
          ColorScheme.fromSeed(
            seedColor: const Color(defaultPrimaryColor),
            brightness: Brightness.light,
          ),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(),
      ),
      home: Scaffold(
        body: MacUnifiedShell(
          items: items,
          currentIndex: currentIndex,
          onSelected: onSelected,
          child: const Center(child: Text('BodyContent')),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'MacUnifiedShell omits top mode segmented control and toggles sidebar without losing the expand button',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final items = _buildTestNavItems();
      var selectedIndex = 0;

      await tester.pumpWidget(
        _wrapShell(
          items: items,
          currentIndex: selectedIndex,
          onSelected: (index) => selectedIndex = index,
        ),
      );
      await tester.pumpAndSettle();

      // Top toolbar should not render the hanging Mode segmented control.
      expect(find.byType(MacGlassSegmentedControl<Mode>), findsNothing);
      expect(find.text('BodyContent'), findsOneWidget);

      // Collapse button is visible in expanded sidebar.
      final collapseBtn = find.byTooltip('折叠侧边栏 (⌃⌘S)');
      expect(collapseBtn, findsOneWidget);

      // Tapping collapse switches to compact rail and exposes expand button in toolbar.
      await tester.tap(collapseBtn);
      await tester.pumpAndSettle();

      expect(find.byTooltip('折叠侧边栏 (⌃⌘S)'), findsNothing);
      final expandBtn = find.byTooltip('展开侧边栏 (⌃⌘S)');
      expect(expandBtn, findsOneWidget);

      // Compact sidebar width stays >= 92pt so native macOS traffic lights never clip.
      final sidebarContainer = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer).first,
      );
      expect(sidebarContainer.constraints?.maxWidth, greaterThanOrEqualTo(92));

      // Tapping expand restores the full sidebar and collapse button.
      await tester.tap(expandBtn);
      await tester.pumpAndSettle();
      expect(find.byTooltip('折叠侧边栏 (⌃⌘S)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MacUnifiedShell lays out cleanly without overflow at compact and narrow widths',
    (tester) async {
      final items = _buildTestNavItems();

      for (final size in const [
        Size(740, 700),
        Size(560, 680),
        Size(440, 640),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          _wrapShell(
            items: items,
            currentIndex: 1,
            onSelected: (_) {},
            locale: const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'Unexpected layout error at window size $size',
        );
        expect(find.byType(MacGlassSegmentedControl<Mode>), findsNothing);
      }

      // At 440px (< 660px), sidebar is hidden and navigation menu button is present.
      expect(find.byTooltip('Navigation'), findsOneWidget);

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );

  testWidgets(
    'MacUnifiedShell renders each section once and exposes toolbar Pin toggle',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fullDesktopItems = [
        NavigationItem(
          icon: const Icon(QuanXIcons.gauge),
          label: PageLabel.dashboard,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.shuffle),
          label: PageLabel.proxies,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.folder),
          label: PageLabel.profiles,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.arrowUpDown),
          label: PageLabel.requests,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.activity),
          label: PageLabel.connections,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.fileText),
          label: PageLabel.logs,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.split),
          label: PageLabel.appFlow,
          builder: (_) => const SizedBox(),
        ),
        NavigationItem(
          icon: const Icon(QuanXIcons.settings),
          label: PageLabel.settings,
          builder: (_) => const SizedBox(),
        ),
      ];

      await tester.pumpWidget(
        _wrapShell(
          items: fullDesktopItems,
          currentIndex: 0,
          onSelected: (_) {},
        ),
      );
      await tester.pumpAndSettle();

      // AppFlow belongs to System section so "主要" must appear only once.
      expect(find.text('主要'), findsOneWidget);
      expect(find.text('监控'), findsOneWidget);
      expect(find.text('系统'), findsOneWidget);

      // Pin window toggle button is exposed in the unified top toolbar.
      final pinBtn = find.byTooltip('置顶窗口');
      expect(pinBtn, findsOneWidget);
      await tester.tap(pinBtn);
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消置顶'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CommonPopupBox anchors accurately inside a nested Navigator and stays inside viewport',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final items = _buildTestNavItems();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('zh', 'CN'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.delegate.supportedLocales,
            theme: quanXThemeData(
              colorScheme: quanXColorScheme(
                ColorScheme.fromSeed(
                  seedColor: const Color(defaultPrimaryColor),
                  brightness: Brightness.light,
                ),
              ),
              pageTransitionsTheme: const PageTransitionsTheme(),
            ),
            home: Scaffold(
              body: MacUnifiedShell(
                items: items,
                currentIndex: 0,
                onSelected: (_) {},
                child: Navigator(
                  pages: [
                    MaterialPage<void>(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: CommonPopupBox(
                            targetBuilder: (open) => IconButton(
                              key: const ValueKey('nested-popup-trigger'),
                              onPressed: () => open(),
                              icon: const Icon(QuanXIcons.ellipsisVertical),
                            ),
                            popup: const SizedBox(
                              key: ValueKey('nested-popup-body'),
                              width: 180,
                              height: 120,
                              child: ColoredBox(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  onDidRemovePage: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final triggerRect = tester.getRect(
        find.byKey(const ValueKey('nested-popup-trigger')),
      );
      await tester.tap(find.byKey(const ValueKey('nested-popup-trigger')));
      await tester.pumpAndSettle();

      final popupRect = tester.getRect(
        find.byKey(const ValueKey('nested-popup-body')),
      );
      // Right edge should align near the trigger (not shifted right by sidebarWidth).
      expect(
        (popupRect.right - triggerRect.right).abs(),
        lessThan(2.0),
        reason: 'triggerRect=$triggerRect popupRect=$popupRect',
      );
      expect(popupRect.top, greaterThanOrEqualTo(triggerRect.bottom));
      expect(popupRect.right, lessThanOrEqualTo(1000));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Narrow-window navigation popup stays clear of macOS traffic lights',
    (tester) async {
      tester.view.physicalSize = const Size(520, 680);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final items = _buildTestNavItems();
      var selectedIndex = 0;

      await tester.pumpWidget(
        _wrapShell(
          items: items,
          currentIndex: selectedIndex,
          onSelected: (index) => selectedIndex = index,
        ),
      );
      await tester.pumpAndSettle();

      final navBtn = find.byTooltip('导航菜单');
      expect(navBtn, findsOneWidget);
      final btnRect = tester.getRect(navBtn);
      await tester.tap(navBtn);
      await tester.pumpAndSettle();

      final menuRect = tester.getRect(find.byType(CommonPopupMenu));
      // Must align near the trigger (x >= 80) instead of clamping to x=0 over traffic lights.
      expect(menuRect.left, greaterThanOrEqualTo(btnRect.left - 2.0));
      expect(menuRect.left, greaterThan(76.0));
      expect(menuRect.top, greaterThanOrEqualTo(btnRect.bottom));

      await tester.tap(find.text('代理'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MacGlassTokens keeps grounded canvas/cards, translucent chrome, and degrades under Reduce Transparency',
    (tester) async {
      late MacGlassTokens lightTokens;
      late MacGlassTokens darkTokens;
      late MacGlassTokens lightReduced;
      late MacGlassTokens darkReduced;
      late MacGlassTokens oledTokens;

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('mac-glass-light'),
          theme: ThemeData.light(),
          home: Builder(
            builder: (context) {
              lightTokens = MacGlassTokens.of(
                context,
                reduceTransparency: false,
              );
              lightReduced = MacGlassTokens.of(
                context,
                reduceTransparency: true,
              );
              return const SizedBox();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('mac-glass-oled'),
          theme: ThemeData.dark(),
          home: GlassScope(
            plain: true,
            child: Builder(
              builder: (context) {
                oledTokens = MacGlassTokens.of(
                  context,
                  reduceTransparency: false,
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('mac-glass-dark'),
          theme: ThemeData.dark(),
          home: Builder(
            builder: (context) {
              darkTokens = MacGlassTokens.of(
                context,
                reduceTransparency: false,
              );
              darkReduced = MacGlassTokens.of(
                context,
                reduceTransparency: true,
              );
              return const SizedBox();
            },
          ),
        ),
      );

      // Grounded canvas & crisp high-contrast content cards prevent milky gray haze.
      expect(lightTokens.canvasWash.a, greaterThanOrEqualTo(0.85));
      expect(lightTokens.canvasWash.a, lessThan(1.0));
      expect(darkTokens.canvasWash.a, greaterThanOrEqualTo(0.85));
      expect(darkTokens.canvasWash.a, lessThan(1.0));
      expect(lightTokens.contentFill.a, greaterThanOrEqualTo(0.95));
      expect(darkTokens.contentFill.a, greaterThanOrEqualTo(0.92));
      // Dark cards must use deep obsidian pigment, never low-alpha white fog.
      expect(darkTokens.contentFill.computeLuminance(), lessThan(0.05));

      // Floating navigation rail stays translucent Liquid Glass while overlays stay legible.
      expect(darkTokens.sidebarWash.a, greaterThanOrEqualTo(0.70));
      expect(darkTokens.sidebarWash.a, lessThan(0.90));
      expect(lightTokens.sidebarWash.a, greaterThanOrEqualTo(0.75));
      expect(lightTokens.sidebarWash.a, lessThan(0.95));
      expect(darkTokens.overlayFill.a, greaterThanOrEqualTo(0.90));
      expect(lightTokens.overlayFill.a, greaterThanOrEqualTo(0.90));

      // Accessibility Reduce Transparency & Pure OLED remain high-contrast opaque.
      expect(lightReduced.canvasWash.a, equals(1.0));
      expect(darkReduced.canvasWash.a, equals(1.0));
      expect(lightReduced.contentFill.a, equals(1.0));
      expect(darkReduced.contentFill.a, equals(1.0));
      expect(oledTokens.canvasWash, equals(const Color(0xFF000000)));
      expect(oledTokens.contentFill.a, equals(1.0));
    },
  );

  testWidgets(
    'MacGlassSurface and MacContentSurface render cleanly across light, dark, and Reduce Transparency states',
    (tester) async {
      addTearDown(() {
        MacWindowVisualState.reduceTransparency.value = false;
        MacWindowVisualState.isKeyWindow.value = true;
      });

      var toggled = true;
      var mode = Mode.rule;

      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final reduced in [false, true]) {
          MacWindowVisualState.reduceTransparency.value = reduced;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                backgroundColor: Colors.transparent,
                body: GlassBackdrop(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MacGlassSurface(
                          blur: true,
                          refract: true,
                          padding: const EdgeInsets.all(12),
                          onTap: () {},
                          child: const Text('LiquidChrome'),
                        ),
                        const SizedBox(height: 8),
                        MacGlassSurface(
                          blur: true,
                          overlay: true,
                          padding: const EdgeInsets.all(12),
                          child: const Text('LiquidOverlay'),
                        ),
                        const SizedBox(height: 8),
                        MacContentSurface(
                          selected: true,
                          padding: const EdgeInsets.all(12),
                          onTap: () {},
                          child: const Text('LiquidCard'),
                        ),
                        const SizedBox(height: 8),
                        MacGlassToggle(
                          value: toggled,
                          onChanged: (v) => toggled = v,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: 200,
                          child: MacGlassSegmentedControl<Mode>(
                            items: Mode.values,
                            selected: mode,
                            labelBuilder: (m) => m.name,
                            onSelected: (m) => mode = m,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('LiquidChrome'), findsOneWidget);
          expect(find.text('LiquidOverlay'), findsOneWidget);
          expect(find.text('LiquidCard'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
