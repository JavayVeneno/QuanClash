import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quanclash/common/measure.dart';
import 'package:quanclash/common/proxy_share.dart';
import 'package:quanclash/common/theme.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/mobile_v4/sheets/proxy_sheet.dart';
import 'package:quanclash/views/proxies/card.dart';
import 'package:quanclash/views/proxies/node_share.dart';
import 'package:quanclash/widgets/qr_code.dart';

void _expectAllLucideIcons(WidgetTester tester) {
  for (final icon in tester.widgetList<Icon>(find.byType(Icon))) {
    final data = icon.icon;
    if (data == null) {
      continue;
    }
    expect(
      data.fontFamily,
      'Lucide',
      reason: 'Expected QuanXIcons (Lucide) icon, found $data',
    );
  }
}

void main() {
  testWidgets(
    'ProxyCard right-click opens context menu with share & paste actions',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesStreamProvider.overrideWith((_) => Stream.value(const [])),
            globalRulesProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            scriptsProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            groupsProvider.overrideWithBuild((_, _) => const []),
            selectedMapProvider.overrideWithValue(const {}),
            currentProfileProvider.overrideWithValue(null),
            realSelectedProxyStateProvider('HK-01').overrideWith(
              (_) => const SelectedProxyState(proxyName: 'HK-01'),
            ),
          ],
          child: const _TestApp(
            child: Center(
              child: SizedBox(
                width: 240,
                height: 110,
                child: ProxyCard(
                  groupName: 'Proxy',
                  testUrl: null,
                  proxy: Proxy(name: 'HK-01', type: 'Trojan'),
                  groupType: GroupType.Selector,
                  type: ProxyCardType.expand,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byType(ProxyCard));
      final gesture = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.up();
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.current;
      expect(find.text(l10n.nodeShare), findsOneWidget);
      expect(find.text(l10n.nodeCopyLink), findsOneWidget);
      expect(find.text(l10n.nodeCopyYaml), findsOneWidget);
      expect(find.text(l10n.nodeCopyName), findsOneWidget);
      expect(find.text(l10n.nodePasteImport), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MobileV4ProxySheet long-press opens Lucide-only node action sheet',
    (tester) async {
      const group = Group(
        type: GroupType.Selector,
        name: 'Proxy',
        all: [
          Proxy(name: '🇭🇰 香港 01', type: 'Trojan'),
        ],
      );
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesStreamProvider.overrideWith((_) => Stream.value(const [])),
            globalRulesProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            scriptsProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            groupsProvider.overrideWithBuild((_, _) => [group]),
            providersProvider.overrideWithBuild((_, _) => const []),
            selectedMapProvider.overrideWithValue(const {}),
            proxiesViewModeProvider.overrideWithBuild(
              (_, _) => ProxiesGroupMode.all,
            ),
            realSelectedProxyStateProvider('🇭🇰 香港 01').overrideWith(
              (_) => const SelectedProxyState(proxyName: '🇭🇰 香港 01'),
            ),
          ],
          child: _TestApp(
            child: MobileV4ProxySheet(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('🇭🇰 香港 01'));
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.current;
      expect(find.text(l10n.nodeShare), findsOneWidget);
      expect(find.text(l10n.nodeCopyLink), findsOneWidget);
      expect(find.text(l10n.nodeCopyYaml), findsOneWidget);
      expect(find.text(l10n.nodePasteImport), findsOneWidget);
      _expectAllLucideIcons(tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'NodeShareDialog renders QR code and switches between link and YAML',
    (tester) async {
      final proxy = <String, dynamic>{
        'name': 'JP-01',
        'type': 'trojan',
        'server': 'jp.example.com',
        'port': 443,
        'password': 'secret',
        'sni': 'jp.example.com',
      };
      await tester.pumpWidget(
        _TestApp(
          child: NodeShareDialog(proxy: proxy),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrCodeView), findsOneWidget);
      expect(find.textContaining('trojan://'), findsOneWidget);
      _expectAllLucideIcons(tester);

      final l10n = AppLocalizations.current;
      await tester.tap(find.text(l10n.nodeShareYaml));
      await tester.pumpAndSettle();
      expect(find.textContaining('jp.example.com'), findsWidgets);
      expect(find.textContaining('secret'), findsOneWidget);
      expect(find.byType(QrCodeView), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProxyCard context menu anchors to click position with header, sidebar, and nested Navigator',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesStreamProvider.overrideWith((_) => Stream.value(const [])),
            globalRulesProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            scriptsProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            groupsProvider.overrideWithBuild((_, _) => const []),
            selectedMapProvider.overrideWithValue(const {}),
            currentProfileProvider.overrideWithValue(null),
            realSelectedProxyStateProvider('JP-A2').overrideWith(
              (_) => const SelectedProxyState(proxyName: 'JP-A2'),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.delegate.supportedLocales,
            builder: (context, child) {
              globalState.theme = CommonTheme.of(context, 1);
              globalState.measure = Measure.of(context, 1);
              // Simulate Windows WindowHeaderContainer adding 40px top chrome.
              return Column(
                children: [
                  const SizedBox(height: 40),
                  Expanded(child: child!),
                ],
              );
            },
            home: Row(
              children: [
                // Simulate maximized AppTopNavContainer 216px left sidebar.
                const SizedBox(width: 216),
                Expanded(
                  child: Navigator(
                    pages: [
                      const MaterialPage<void>(
                        child: Scaffold(
                          body: Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding: EdgeInsets.only(left: 24, top: 24),
                              child: SizedBox(
                                width: 240,
                                height: 110,
                                child: ProxyCard(
                                  groupName: 'Proxy',
                                  testUrl: null,
                                  proxy: Proxy(name: 'JP-A2', type: 'Vmess'),
                                  groupType: GroupType.Selector,
                                  type: ProxyCardType.expand,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    onDidRemovePage: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final clickPos = tester.getCenter(find.byType(ProxyCard));
      final gesture = await tester.startGesture(
        clickPos,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.up();
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.current;
      final shareItem = find.text(l10n.nodeShare);
      expect(shareItem, findsOneWidget);
      final menuMaterial = find.ancestor(
        of: shareItem,
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.elevation == 10,
        ),
      );
      final menuRect = tester.getRect(menuMaterial.first);
      expect((menuRect.left - clickPos.dx).abs(), lessThan(24));
      expect((menuRect.top - clickPos.dy).abs(), lessThan(24));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'resolveProxyConfigForNode finds chained proxy in runtime config.yaml',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('qc_chain_rt_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final runtimeConfig = File(p.join(tempDir.path, 'config.yaml'));
      runtimeConfig.writeAsStringSync('''
mixed-port: 7890
proxies:
  - name: "HK-Entry"
    type: trojan
    server: hk.example.com
    port: 443
    password: entrypw
  - name: "香港-日本家宽"
    type: trojan
    server: jp.example.com
    port: 443
    password: exitpw
    dialer-proxy: "HK-Entry"
''');

      WidgetRef? capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesStreamProvider.overrideWith((_) => Stream.value(const [])),
            globalRulesProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            scriptsProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            groupsProvider.overrideWithBuild((_, _) => const []),
            providersProvider.overrideWithBuild((_, _) => const []),
            selectedMapProvider.overrideWithValue(const {}),
            currentProfileProvider.overrideWithValue(null),
            realSelectedProxyStateProvider('香港-日本家宽').overrideWith(
              (_) => const SelectedProxyState(proxyName: '香港-日本家宽'),
            ),
          ],
          child: _TestApp(
            child: Consumer(
              builder: (context, ref, _) {
                capturedRef = ref;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final resolved = await tester.runAsync(
        () => resolveProxyConfigForNode(
          capturedRef!,
          '香港-日本家宽',
          runtimeConfigPathOverride: runtimeConfig.path,
        ),
      );

      expect(resolved, isNotNull);
      expect(resolved!['name'], '香港-日本家宽');
      expect(resolved['dialer-proxy'], 'HK-Entry');
      expect(proxyMapToShareUri(resolved), startsWith('trojan://'));
      expect(proxyMapToYaml(resolved), contains('dialer-proxy:'));
      expect(proxyMapToYaml(resolved), contains('HK-Entry'));
    },
  );

  testWidgets(
    'resolveProxyConfigForNode synthesizes chained proxy fallback for single and multi-exit chains',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('qc_chain_fb_');
      const profile = Profile(
        id: 42,
        label: 'Test',
        autoUpdateDuration: Duration(hours: 24),
        chainsEnabled: true,
      );
      final profilesDir = Directory(p.join(tempDir.path, 'profiles'));
      profilesDir.createSync(recursive: true);
      final profileFile = File(p.join(profilesDir.path, '42.yaml'));
      profileFile.writeAsStringSync('''
proxies:
  - name: "HK-Entry"
    type: trojan
    server: hk.example.com
    port: 443
    password: entrypw
  - name: "JP-Exit"
    type: trojan
    server: jp.example.com
    port: 443
    password: exitpw
    sni: jp.example.com
''');
      final missingRuntimePath = p.join(tempDir.path, 'missing_config.yaml');
      debugNodeShareProfileFilePathOverride = profileFile.path;
      debugNodeShareRuntimeConfigPathOverride = missingRuntimePath;
      addTearDown(() {
        debugNodeShareProfileFilePathOverride = null;
        debugNodeShareRuntimeConfigPathOverride = null;
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      const singleChain = ProxyChain(
        id: 100,
        profileId: 42,
        name: '香港-日本家宽',
        entry: ChainHop(members: ['HK-Entry']),
        exit: ChainHop(members: ['JP-Exit']),
        failurePolicy: ChainFailurePolicy.block,
      );
      const multiChain = ProxyChain(
        id: 101,
        profileId: 42,
        name: '双出口链',
        entry: ChainHop(members: ['HK-Entry', 'HK-Entry-2']),
        exit: ChainHop(members: ['JP-Exit', 'JP-Exit-2']),
        failurePolicy: ChainFailurePolicy.block,
      );

      WidgetRef? capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesStreamProvider.overrideWith(
              (_) => Stream.value(const [profile]),
            ),
            globalRulesProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            scriptsProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            groupsProvider.overrideWithBuild((_, _) => const []),
            providersProvider.overrideWithBuild((_, _) => const []),
            selectedMapProvider.overrideWithValue(const {}),
            currentProfileProvider.overrideWithValue(profile),
            profileProxyChainsProvider(42).overrideWithBuild(
              (_, _) => [singleChain, multiChain],
            ),
            realSelectedProxyStateProvider('香港-日本家宽').overrideWith(
              (_) => const SelectedProxyState(proxyName: '香港-日本家宽'),
            ),
            realSelectedProxyStateProvider('双出口链 / JP-Exit').overrideWith(
              (_) => const SelectedProxyState(proxyName: '双出口链 / JP-Exit'),
            ),
          ],
          child: _TestApp(
            child: Consumer(
              builder: (context, ref, _) {
                capturedRef = ref;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final singleResolved = await tester.runAsync(
        () => resolveProxyConfigForNode(
          capturedRef!,
          '香港-日本家宽',
          runtimeConfigPathOverride: missingRuntimePath,
        ),
      );
      final multiResolved = await tester.runAsync(
        () => resolveProxyConfigForNode(
          capturedRef!,
          '双出口链 / JP-Exit',
          runtimeConfigPathOverride: missingRuntimePath,
        ),
      );

      expect(singleResolved, isNotNull);
      expect(singleResolved!['name'], '香港-日本家宽');
      expect(singleResolved['dialer-proxy'], 'HK-Entry');
      expect(proxyMapToShareUri(singleResolved), startsWith('trojan://'));

      expect(multiResolved, isNotNull);
      expect(multiResolved!['name'], '双出口链 / JP-Exit');
      expect(multiResolved['dialer-proxy'], multiChain.entryGroupName);
      expect(proxyMapToShareUri(multiResolved), startsWith('trojan://'));
    },
  );

  testWidgets(
    'right-clicking chained ProxyCard opens NodeShareDialog with dialer-proxy YAML',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('qc_chain_dlg_');
      const profile = Profile(
        id: 77,
        label: 'ChainTest',
        autoUpdateDuration: Duration(hours: 24),
        chainsEnabled: true,
      );
      final profilesDir = Directory(p.join(tempDir.path, 'profiles'));
      profilesDir.createSync(recursive: true);
      final profileFile = File(p.join(profilesDir.path, '77.yaml'));
      profileFile.writeAsStringSync('''
proxies:
  - name: "HK-Entry"
    type: trojan
    server: hk.example.com
    port: 443
    password: entrypw
  - name: "JP-Exit"
    type: trojan
    server: jp.example.com
    port: 443
    password: exitpw
    sni: jp.example.com
''');
      final missingRuntimePath = p.join(tempDir.path, 'missing_config.yaml');
      debugNodeShareProfileFilePathOverride = profileFile.path;
      debugNodeShareRuntimeConfigPathOverride = missingRuntimePath;
      addTearDown(() {
        debugNodeShareProfileFilePathOverride = null;
        debugNodeShareRuntimeConfigPathOverride = null;
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      const chain = ProxyChain(
        id: 200,
        profileId: 77,
        name: '香港-日本家宽',
        entry: ChainHop(members: ['HK-Entry']),
        exit: ChainHop(members: ['JP-Exit']),
        failurePolicy: ChainFailurePolicy.block,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesStreamProvider.overrideWith(
              (_) => Stream.value(const [profile]),
            ),
            globalRulesProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            scriptsProvider.overrideWithBuild(
              (_, _) => Stream.value(const []),
            ),
            groupsProvider.overrideWithBuild((_, _) => const []),
            providersProvider.overrideWithBuild((_, _) => const []),
            selectedMapProvider.overrideWithValue(const {}),
            currentProfileProvider.overrideWithValue(profile),
            profileProxyChainsProvider(77).overrideWithBuild(
              (_, _) => const [chain],
            ),
            realSelectedProxyStateProvider('香港-日本家宽').overrideWith(
              (_) => const SelectedProxyState(proxyName: '香港-日本家宽'),
            ),
          ],
          child: const _TestApp(
            child: Center(
              child: SizedBox(
                width: 240,
                height: 110,
                child: ProxyCard(
                  groupName: 'Proxy',
                  testUrl: null,
                  proxy: Proxy(name: '香港-日本家宽', type: 'Trojan'),
                  groupType: GroupType.Selector,
                  type: ProxyCardType.expand,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byType(ProxyCard));
      final gesture = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.up();
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.current;
      await tester.tap(find.text(l10n.nodeShare));
      // Finish the popup menu close animation so showMenu resolves and starts
      // _openNodeShareDialogWithReader before waiting on real file I/O.
      await tester.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find.byType(NodeShareDialog).evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(find.byType(NodeShareDialog), findsOneWidget);
      expect(find.byType(QrCodeView), findsOneWidget);

      await tester.tap(find.text(l10n.nodeShareYaml));
      await tester.pumpAndSettle();
      expect(find.textContaining('dialer-proxy'), findsOneWidget);
      expect(find.textContaining('HK-Entry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _TestApp extends StatelessWidget {
  const _TestApp({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.delegate.supportedLocales,
      builder: (context, child) {
        globalState.theme = CommonTheme.of(context, 1);
        globalState.measure = Measure.of(context, 1);
        return child!;
      },
      home: Scaffold(body: child),
    );
  }
}
