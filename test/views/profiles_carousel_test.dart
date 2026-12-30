import 'package:quanclash/common/measure.dart';
import 'package:quanclash/common/theme.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/profiles/profiles.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _urlProfile(int id, String label) {
  final now = DateTime.now();
  return Profile(
    id: id,
    label: label,
    url: 'https://$label.example.com/subscribe',
    lastUpdateDate: now,
    autoUpdateDuration: const Duration(hours: 24),
    subscriptionInfo: SubscriptionInfo(
      upload: 50 * 1024 * 1024 * 1024,
      download: 50 * 1024 * 1024 * 1024,
      total: 200 * 1024 * 1024 * 1024,
      expire: now.add(const Duration(days: 365)).millisecondsSinceEpoch ~/ 1000,
    ),
  );
}

Profile _fileProfile(int id, String label) {
  return Profile(
    id: id,
    label: label,
    autoUpdateDuration: const Duration(hours: 24),
    lastUpdateDate: DateTime.now(),
  );
}

final _profiles = [
  _urlProfile(1, 'Alpha'),
  _fileProfile(2, 'Beta'),
  _urlProfile(3, 'Gamma'),
  _urlProfile(4, 'Delta'),
];

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  List<Profile>? profiles,
  int currentId = 1,
  Brightness brightness = Brightness.light,
  GlobalKey<ProfilesCarouselState>? carouselKey,
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      currentProfileIdProvider.overrideWithBuild((_, _) => currentId),
      groupsProvider.overrideWithBuild((_, _) => []),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: _TestApp(
        brightness: brightness,
        child: ProfilesCarousel(
          key: carouselKey,
          profiles: profiles ?? _profiles,
          currentProfileId: currentId,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('single-clicking a card pops out expanded edit view and closes', (
    tester,
  ) async {
    await _pump(tester);
    final l10n = AppLocalizations.current;
    expect(find.byKey(const ValueKey('profile-card-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-card-2')), findsOneWidget);
    expect(find.text(l10n.profileEditTitle), findsNothing);

    await tester.tap(find.byKey(const ValueKey('profile-card-1')));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileEditTitle), findsOneWidget);
    expect(find.text(l10n.profileSaveChanges), findsOneWidget);
    expect(find.textContaining(l10n.profileRemainingTraffic), findsWidgets);
    expect(find.text(l10n.profileNodeCount), findsOneWidget);
    expect(find.text(l10n.profileSubscriptionUrl), findsOneWidget);

    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(find.text(l10n.profileEditTitle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('double-clicking a card sets it active without opening editor', (
    tester,
  ) async {
    final container = await _pump(tester);
    final l10n = AppLocalizations.current;
    final card3 = find.byKey(const ValueKey('profile-card-3'));

    await tester.tap(card3);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(card3);
    await tester.pumpAndSettle();

    expect(container.read(currentProfileIdProvider), 3);
    expect(find.text(l10n.profileEditTitle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('single-clicking a file profile pops out local YAML editor', (
    tester,
  ) async {
    await _pump(tester);
    final l10n = AppLocalizations.current;
    await tester.tap(find.byKey(const ValueKey('profile-card-2')));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileLocalYaml), findsOneWidget);
    expect(find.text(l10n.profileOpenEditor), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('subscription URL is masked inside popout until revealed', (
    tester,
  ) async {
    await _pump(tester);
    final l10n = AppLocalizations.current;
    await tester.tap(find.byKey(const ValueKey('profile-card-1')));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.textContaining('•'), findsWidgets);
    expect(find.text(_profiles.first.url), findsNothing);

    await tester.tap(find.byTooltip(l10n.profileShowLink));
    await tester.pumpAndSettle();
    expect(find.text(_profiles.first.url), findsOneWidget);
    expect(find.byTooltip(l10n.profileHideLink), findsOneWidget);
  });

  testWidgets('startAdd pops out a draft card with an inline form', (
    tester,
  ) async {
    final key = GlobalKey<ProfilesCarouselState>();
    await _pump(tester, carouselKey: key);
    final l10n = AppLocalizations.current;
    key.currentState!.startAdd();
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileNew), findsOneWidget);
    expect(find.text(l10n.addProfile), findsWidgets);
    expect(find.text(l10n.profileImportFile), findsOneWidget);

    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(find.text(l10n.profileNew), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders dark theme single frosted folder without errors', (
    tester,
  ) async {
    await _pump(tester, brightness: Brightness.dark);
    expect(find.byKey(const ValueKey('profile-card-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hovering fanned cards targets each exact back card cleanly', (
    tester,
  ) async {
    await _pump(tester);
    final l10n = AppLocalizations.current;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    // Hover back card Gamma to fan the folder & draw Gamma outward
    final card3 = find.byKey(const ValueKey('profile-card-3'));
    await gesture.moveTo(tester.getCenter(card3));
    await tester.pumpAndSettle();

    // Tap the drawn card Gamma — opens Gamma's popout editor (NOT Alpha!)
    await tester.tap(card3);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(find.text(l10n.profileEditTitle), findsOneWidget);
    expect(find.text('Gamma'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fanned 4 and 5 profiles keep every card corner inside canvas', (
    tester,
  ) async {
    final fiveProfiles = [..._profiles, _urlProfile(5, 'Epsilon')];
    for (final list in [_profiles, fiveProfiles]) {
      for (final viewportW in [540.0, 900.0, 1400.0]) {
        final metrics = debugComputeHeroFolderMetrics(viewportW);
        final cornersByCard = debugComputeFannedCardCorners(
          profiles: list,
          viewportWidth: viewportW,
          fanProgress: 1.0,
          hoveredSlotIndex: 0,
        );
        for (final corners in cornersByCard) {
          for (final corner in corners) {
            expect(
              corner.dx,
              greaterThanOrEqualTo(0.0),
              reason:
                  'Left edge clipped for ${list.length} cards at viewport $viewportW',
            );
            expect(
              corner.dx,
              lessThanOrEqualTo(metrics.canvasWidth),
              reason:
                  'Right edge clipped for ${list.length} cards at viewport $viewportW',
            );
            expect(
              corner.dy,
              greaterThanOrEqualTo(0.0),
              reason:
                  'Top edge clipped for ${list.length} cards at viewport $viewportW',
            );
            expect(
              corner.dy,
              lessThanOrEqualTo(metrics.canvasHeight),
              reason:
                  'Bottom edge clipped for ${list.length} cards at viewport $viewportW',
            );
          }
        }
      }
    }

    await _pump(tester, profiles: fiveProfiles, currentId: 5);
    final l10n = AppLocalizations.current;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    // Hover and tap the leftmost back card (Alpha, id=1) cleanly.
    final leftmost = find.byKey(const ValueKey('profile-card-1'));
    await gesture.moveTo(tester.getCenter(leftmost));
    await tester.pumpAndSettle();
    await tester.tap(leftmost);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileEditTitle), findsOneWidget);
    expect(find.text('Alpha'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

class _TestApp extends StatelessWidget {
  const _TestApp({
    required this.child,
    this.brightness = Brightness.light,
  });

  final Widget child;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('en'),
      theme: ThemeData(
        brightness: brightness,
        useMaterial3: true,
      ),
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
