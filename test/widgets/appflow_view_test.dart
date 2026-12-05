import 'package:appflow/appflow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/views/appflow/appflow.dart';

class _MockAppFlowBackend extends Mock implements AppFlowBackend {}

class _PreloadedAppsNotifier extends AppFlowAppsNotifier {
  final List<AppFlowApp> initial;

  _PreloadedAppsNotifier(this.initial);

  @override
  List<AppFlowApp> build() => initial;
}

void main() {
  testWidgets(
    'AppFlowView displays mapping, collapsible scope with child TCP support, '
    'and stop confirmation mentioning child process tree',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final backend = _MockAppFlowBackend();
      when(() => backend.coreProcessPid).thenReturn(1111);
      when(() => backend.openListener(
            sessionId: any(named: 'sessionId'),
            targetProxy: any(named: 'targetProxy'),
          )).thenAnswer((inv) async {
        final sid = inv.namedArguments[#sessionId] as String;
        final target = inv.namedArguments[#targetProxy] as String;
        return AppFlowListenerGrant(
          sessionId: sid,
          targetProxy: target,
          listenAddr: '127.0.0.1',
          portV4: 54001,
          portV6: 0,
          username: 'u',
          password: 'p',
          configEpoch: 1,
        );
      });
      when(() => backend.startNativeSession(
            sessionId: any(named: 'sessionId'),
            executablePath: any(named: 'executablePath'),
            socksPortV4: any(named: 'socksPortV4'),
            socksPortV6: any(named: 'socksPortV6'),
            username: any(named: 'username'),
            password: any(named: 'password'),
            excludedPids: any(named: 'excludedPids'),
          )).thenAnswer((inv) async {
        final sid = inv.namedArguments[#sessionId] as String;
        return AppFlowStartResult(
          ok: true,
          snapshot: AppFlowNativeSnapshot(
            sessionId: sid,
            status: 'active',
            rootPid: 21844,
            rootAlive: true,
            managedProcessCount: 2,
            proxiedTcpCount: 12,
          ),
        );
      });
      when(() => backend.stopNativeSession(any()))
          .thenAnswer((_) async => true);
      when(() => backend.closeListener(
            sessionId: any(named: 'sessionId'),
            all: any(named: 'all'),
          )).thenAnswer((_) async => true);
      when(() => backend.getListeners()).thenAnswer(
        (_) async => const AppFlowCoreListenersSnapshot(
          coreActive: true,
          configEpoch: 1,
          listeners: [],
        ),
      );
      when(() => backend.getAllNativeSessions())
          .thenAnswer((_) async => const []);

      final initialApps = [
        const AppFlowApp(
          id: 'chrome',
          name: 'Google Chrome',
          executablePath: r'C:\Program Files\Google\Chrome\Application\chrome.exe',
          targetProxy: '节点选择',
        ),
        const AppFlowApp(
          id: 'discord',
          name: 'Discord',
          executablePath: r'C:\Users\Test\Discord\Discord.exe',
          targetProxy: '香港 01',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appFlowBackendProvider.overrideWithValue(backend),
            appFlowAppsProvider.overrideWith(
              () => _PreloadedAppsNotifier(initialApps),
            ),
            coreStatusProvider.overrideWithBuild(
              (_, _) => CoreStatus.connected,
            ),
            initProvider.overrideWithBuild((_, _) => true),
            viewSizeProvider.overrideWithBuild(
              (_, _) => const Size(1440, 900),
            ),
            groupsProvider.overrideWithBuild(
              (_, _) => [
                const Group(
                  name: '节点选择',
                  type: GroupType.Selector,
                  hidden: false,
                  now: '香港 01',
                  all: [
                    Proxy(name: '香港 01', type: 'Shadowsocks'),
                  ],
                ),
              ],
            ),
          ],
          child: MaterialApp(
            locale: const Locale('zh', 'CN'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.delegate.supportedLocales,
            theme: quanXThemeData(
              colorScheme: quanXColorScheme(
                ColorScheme.fromSeed(seedColor: const Color(defaultPrimaryColor)),
              ),
              pageTransitionsTheme: const PageTransitionsTheme(),
            ),
            home: const Scaffold(body: AppFlowView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Title, purpose, and App -> Egress mapping visible; full path stays hidden at rest.
      expect(find.text('应用流'), findsOneWidget);
      expect(find.text('为不同应用选择 Mihomo 出口。'), findsOneWidget);
      expect(find.text('Google Chrome'), findsWidgets);
      expect(find.text('节点选择'), findsWidgets);
      expect(
        find.text(r'C:\Program Files\Google\Chrome\Application\chrome.exe'),
        findsNothing,
      );
      expect(find.text('chrome.exe'), findsOneWidget);

      // Quick delay test (zap) and node purity/quality check (shield) buttons visible on egress rows.
      expect(find.byIcon(QuanXIcons.zap), findsWidgets);
      expect(find.byIcon(QuanXIcons.shield), findsWidgets);

      // Expand usage notes and verify concise TCP+UDP/QUIC support and boundaries.
      await tester.tap(find.text('使用说明'));
      await tester.pumpAndSettle();
      expect(find.textContaining('应用与子进程的新建 TCP、UDP/QUIC 连接'), findsOneWidget);
      expect(find.textContaining('UDP / QUIC 转发需上游节点支持 UDP'), findsOneWidget);

      // Start session and verify Stop opens process-tree confirmation dialog.
      await tester.tap(find.text('启动'));
      await tester.pumpAndSettle();
      expect(find.text('停止'), findsOneWidget);

      await tester.tap(find.text('停止'));
      await tester.pumpAndSettle();
      expect(find.text('停止应用流'), findsOneWidget);
      expect(find.textContaining('受管子进程树'), findsWidgets);
    },
  );
}
