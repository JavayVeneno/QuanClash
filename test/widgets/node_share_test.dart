import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/measure.dart';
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
