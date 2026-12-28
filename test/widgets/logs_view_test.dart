import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/views/logs.dart';

class _PreloadedAppsNotifier extends AppFlowAppsNotifier {
  final List<AppFlowApp> initial;

  _PreloadedAppsNotifier(this.initial);

  @override
  List<AppFlowApp> build() => initial;
}

void main() {
  testWidgets(
    'LogsView supports filtering by category tag, AppFlow app, and level',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final seededLogs = FixedList<Log>(100)
        ..add(
          const Log(
            logLevel: LogLevel.info,
            payload: '[TCP] 127.0.0.1:5000 --> example.com:443',
            dateTime: '2026-12-28 09:00:00',
          ),
        )
        ..add(
          const Log(
            logLevel: LogLevel.info,
            payload: '[APP] setup ===> 1',
            dateTime: '2026-12-28 09:00:01',
          ),
        )
        ..add(
          const Log(
            logLevel: LogLevel.warning,
            payload:
                '[APP] [AppFlow][Antigravity] child_unmanaged pid=4201 image=vswhere.exe reason=child_unsupported_arch (non-x64)',
            dateTime: '2026-12-28 09:00:02',
          ),
        )
        ..add(
          const Log(
            logLevel: LogLevel.info,
            payload:
                '[APP] [AppFlow][Antigravity] child_enrolled pid=4202 image=language_server.exe mode=remote',
            dateTime: '2026-12-28 09:00:03',
          ),
        )
        ..add(
          const Log(
            logLevel: LogLevel.info,
            payload:
                '[APP] [AppFlow][Google Chrome] started pid=9001 -> DE-Node',
            dateTime: '2026-12-28 09:00:04',
          ),
        );

      final initialApps = [
        const AppFlowApp(
          id: 'edge',
          name: 'Microsoft Edge',
          executablePath: r'C:\Program Files\Edge\msedge.exe',
        ),
        const AppFlowApp(
          id: 'antigravity',
          name: 'Antigravity',
          executablePath: r'C:\Users\Test\Antigravity\Antigravity.exe',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            logsProvider.overrideWithBuild((_, _) => seededLogs),
            appFlowAppsProvider.overrideWith(
              () => _PreloadedAppsNotifier(initialApps),
            ),
            viewSizeProvider.overrideWithBuild(
              (_, _) => const Size(1280, 800),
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
                ColorScheme.fromSeed(
                  seedColor: const Color(defaultPrimaryColor),
                ),
              ),
              pageTransitionsTheme: const PageTransitionsTheme(),
            ),
            home: const Scaffold(body: LogsView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // All logs visible initially; AppFlow app sub-bar is hidden.
      expect(find.textContaining('example.com:443'), findsOneWidget);
      expect(find.textContaining('vswhere.exe'), findsOneWidget);
      expect(find.byKey(const Key('log_appflow_app_all')), findsNothing);

      // Select AppFlow tag -> only AppFlow logs shown & per-app chips appear.
      await tester.tap(find.byKey(const Key('log_tag_appflow')));
      await tester.pumpAndSettle();
      expect(find.textContaining('example.com:443'), findsNothing);
      expect(find.textContaining('vswhere.exe'), findsOneWidget);
      expect(find.textContaining('DE-Node'), findsOneWidget);
      expect(find.byKey(const Key('log_appflow_app_all')), findsOneWidget);
      expect(
        find.byKey(const Key('log_appflow_app_Antigravity')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('log_appflow_app_Google Chrome')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('log_appflow_app_Microsoft Edge')),
        findsOneWidget,
      );

      // Select Antigravity app chip -> hides Google Chrome logs.
      await tester.tap(find.byKey(const Key('log_appflow_app_Antigravity')));
      await tester.pumpAndSettle();
      expect(find.textContaining('vswhere.exe'), findsOneWidget);
      expect(find.textContaining('language_server.exe'), findsOneWidget);
      expect(find.textContaining('DE-Node'), findsNothing);

      // Stack warning level filter -> leaves only the warning entry.
      await tester.tap(find.byKey(const Key('log_level_warning')));
      await tester.pumpAndSettle();
      expect(find.textContaining('vswhere.exe'), findsOneWidget);
      expect(find.textContaining('language_server.exe'), findsNothing);

      // Switch to Core tag -> resets level only if user changes it, hides app sub-bar.
      await tester.tap(find.byKey(const Key('log_level_all')));
      await tester.tap(find.byKey(const Key('log_tag_core')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('log_appflow_app_all')), findsNothing);
      expect(find.textContaining('example.com:443'), findsOneWidget);
      expect(find.textContaining('vswhere.exe'), findsNothing);
    },
  );
}
