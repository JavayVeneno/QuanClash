import 'package:quanclash/common/common.dart';
import 'package:quanclash/common/theme.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/providers/config.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/settings/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'settings supports macOS visual modes, custom color, 3D depth, WebRTC, and nested subpages',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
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
              return child!;
            },
            home: const SettingsView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.current;

      // 3 visual miniature-window cards switch Light / Dark / Pure Black OLED.
      await tester.tap(find.byKey(const ValueKey('theme-card-oled')));
      await tester.pumpAndSettle();
      expect(container.read(themeSettingProvider).themeMode, ThemeMode.dark);
      expect(container.read(themeSettingProvider).pureBlack, isTrue);

      await tester.tap(find.byKey(const ValueKey('theme-card-light')));
      await tester.pumpAndSettle();
      expect(container.read(themeSettingProvider).themeMode, ThemeMode.light);
      expect(container.read(themeSettingProvider).pureBlack, isFalse);

      // Sculpted 3D glass accent orb updates accent color.
      await tester.tap(find.byKey(const ValueKey('accent-orb-4279286145')));
      await tester.pumpAndSettle();
      expect(
        container.read(themeSettingProvider).primaryColor,
        equals(0xFF10B981),
      );

      // Custom color picker orb opens modal and applies hex color.
      await tester.tap(find.byKey(const ValueKey('accent-orb-custom')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('custom-color-hex-input')),
        '#14B8A6',
      );
      await tester.tap(find.text(l10n.settingsCustomColorApply));
      await tester.pumpAndSettle();
      expect(
        container.read(themeSettingProvider).primaryColor,
        equals(0xFF14B8A6),
      );

      // 3D Spatial Depth toggle works.
      expect(container.read(themeSettingProvider).spatialDepth, isTrue);
      await tester.tap(
        find.byKey(const ValueKey('settings-spatial-depth-switch')),
      );
      await tester.pumpAndSettle();
      expect(container.read(themeSettingProvider).spatialDepth, isFalse);

      // Switch to Network & TUN via the macOS-style sidebar sub-menu.
      await tester.tap(find.byKey(const ValueKey('settings-nav-network')));
      await tester.pumpAndSettle();

      // Toggle WebRTC Leak Prevention to Strict Block without forcing TUN on.
      expect(
        find.byKey(const ValueKey('settings-webrtc-segment')),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.webRtcModeBlock));
      await tester.pumpAndSettle();
      expect(
        container.read(networkSettingProvider).webRtcProtectionMode,
        equals(WebRtcProtectionMode.block),
      );
      expect(container.read(patchClashConfigProvider).tun.enable, isFalse);

      // Open Basic Config as a nested subpage and push Hosts on top.
      await tester.scrollUntilVisible(
        find.text(l10n.basicConfig),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(l10n.basicConfig));
      await tester.pumpAndSettle();
      expect(find.text(l10n.basicConfig), findsOneWidget);

      await tester.tap(find.text('Hosts'));
      await tester.pumpAndSettle();
      expect(find.text('Hosts'), findsOneWidget);
      expect(find.text(l10n.add), findsOneWidget);
      expect(find.text(l10n.basicConfig), findsNothing);

      await tester.tap(find.byIcon(QuanXIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(find.text(l10n.basicConfig), findsOneWidget);

      await tester.tap(find.byIcon(QuanXIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-webrtc-segment')),
        findsOneWidget,
      );

      // Switch to Core & DNS and verify optional core engine selector on desktop.
      await tester.tap(find.byKey(const ValueKey('settings-nav-core')));
      await tester.pumpAndSettle();
      if (system.isDesktop) {
        expect(
          find.byKey(const ValueKey('settings-core-engine-segment')),
          findsOneWidget,
        );
        expect(find.text(CoreEngine.mihomo.displayName), findsOneWidget);
        expect(find.text(CoreEngine.seraph.displayName), findsOneWidget);
      }
    },
  );
}
