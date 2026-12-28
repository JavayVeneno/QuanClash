import 'package:appflow/appflow.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';

class _MockAppFlowBackend extends Mock implements AppFlowBackend {}

void main() {
  late _MockAppFlowBackend backend;
  late ProviderContainer container;

  setUp(() {
    backend = _MockAppFlowBackend();
    when(() => backend.coreProcessPid).thenReturn(4321);
    when(() => backend.closeListener(
          sessionId: any(named: 'sessionId'),
          all: any(named: 'all'),
        )).thenAnswer((_) async => true);
    when(() => backend.stopNativeSession(any())).thenAnswer((_) async => true);
    when(() => backend.stopAllNativeSessions()).thenAnswer((_) async => true);

    container = ProviderContainer(
      overrides: [
        appFlowBackendProvider.overrideWithValue(backend),
        coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
        initProvider.overrideWithBuild((_, _) => true),
        groupsProvider.overrideWithBuild(
          (_, _) => [
            const Group(
              name: 'ProxyGroupA',
              type: GroupType.Selector,
              hidden: false,
              now: 'HK-01',
              all: [
                Proxy(name: 'HK-01', type: 'Shadowsocks'),
                Proxy(name: 'JP-01', type: 'Trojan'),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  test('supports starting and stopping multiple apps concurrently', () async {
    final appsNotifier = container.read(appFlowAppsProvider.notifier);
    final appA = appsNotifier.addOrSelect(
      name: 'Chrome',
      executablePath: r'C:\Apps\chrome.exe',
      targetProxy: 'ProxyGroupA',
    );
    final appB = appsNotifier.addOrSelect(
      name: 'Discord',
      executablePath: r'C:\Apps\discord.exe',
      targetProxy: 'JP-01',
    );

    var nextPort = 51000;
    when(
      () => backend.openListener(
        sessionId: any(named: 'sessionId'),
        targetProxy: any(named: 'targetProxy'),
      ),
    ).thenAnswer((inv) async {
      final sid = inv.namedArguments[#sessionId] as String;
      final target = inv.namedArguments[#targetProxy] as String;
      final p = nextPort++;
      return AppFlowListenerGrant(
        sessionId: sid,
        targetProxy: target,
        listenAddr: '127.0.0.1',
        portV4: p,
        portV6: 0,
        username: 'u_$p',
        password: 'p_$p',
        configEpoch: 1,
      );
    });

    when(
      () => backend.startNativeSession(
        sessionId: any(named: 'sessionId'),
        executablePath: any(named: 'executablePath'),
        socksPortV4: any(named: 'socksPortV4'),
        socksPortV6: any(named: 'socksPortV6'),
        username: any(named: 'username'),
        password: any(named: 'password'),
        excludedPids: any(named: 'excludedPids'),
      ),
    ).thenAnswer((inv) async {
      final sid = inv.namedArguments[#sessionId] as String;
      return AppFlowStartResult(
        ok: true,
        snapshot: AppFlowNativeSnapshot(
          sessionId: sid,
          status: 'active',
          rootPid: 1000 + nextPort,
          rootAlive: true,
          managedProcessCount: 1,
        ),
      );
    });

    final sessionsNotifier = container.read(appFlowSessionsProvider.notifier);
    await sessionsNotifier.startApp(appA.id);
    await sessionsNotifier.startApp(appB.id);

    final afterStart = container.read(appFlowSessionsProvider);
    expect(afterStart[appA.id]?.status, AppFlowSessionStatus.active);
    expect(afterStart[appA.id]?.activeTargetProxy, 'ProxyGroupA');
    expect(afterStart[appB.id]?.status, AppFlowSessionStatus.active);
    expect(afterStart[appB.id]?.activeTargetProxy, 'JP-01');

    // Stopping App A leaves App B running independently.
    await sessionsNotifier.stopApp(appA.id);
    final afterStopA = container.read(appFlowSessionsProvider);
    expect(afterStopA[appA.id]?.status, AppFlowSessionStatus.stopped);
    expect(afterStopA[appB.id]?.status, AppFlowSessionStatus.active);
  });

  test('rolls back Mihomo listener when native hook launch fails', () async {
    final appsNotifier = container.read(appFlowAppsProvider.notifier);
    final app = appsNotifier.addOrSelect(
      name: 'AppFail',
      executablePath: r'C:\Apps\fail.exe',
      targetProxy: 'HK-01',
    );

    String? openedSessionId;
    when(
      () => backend.openListener(
        sessionId: any(named: 'sessionId'),
        targetProxy: 'HK-01',
      ),
    ).thenAnswer((inv) async {
      openedSessionId = inv.namedArguments[#sessionId] as String;
      return AppFlowListenerGrant(
        sessionId: openedSessionId!,
        targetProxy: 'HK-01',
        listenAddr: '127.0.0.1',
        portV4: 52001,
        portV6: 0,
        username: 'u',
        password: 'p',
        configEpoch: 1,
      );
    });

    when(
      () => backend.startNativeSession(
        sessionId: any(named: 'sessionId'),
        executablePath: any(named: 'executablePath'),
        socksPortV4: any(named: 'socksPortV4'),
        socksPortV6: any(named: 'socksPortV6'),
        username: any(named: 'username'),
        password: any(named: 'password'),
        excludedPids: any(named: 'excludedPids'),
      ),
    ).thenAnswer((inv) async {
      final sid = inv.namedArguments[#sessionId] as String;
      return AppFlowStartResult(
        ok: false,
        snapshot: AppFlowNativeSnapshot(
          sessionId: sid,
          status: 'failed',
          errorStage: 'init_hook',
          errorCode: 'hook_init_code_1011',
          errorMessage: 'Hook install failed',
        ),
      );
    });

    await container.read(appFlowSessionsProvider.notifier).startApp(app.id);

    final state = container.read(appFlowSessionsProvider)[app.id];
    expect(state?.status, AppFlowSessionStatus.failed);
    expect(state?.errorCode, 'hook_init_code_1011');
    verify(
      () => backend.closeListener(sessionId: openedSessionId!, all: false),
    ).called(1);
  });

  test(
    'keeps session active when root exits while managed children remain, '
    'and marks partial on child failure or uncovered UDP',
    () async {
      final appsNotifier = container.read(appFlowAppsProvider.notifier);
      final app = appsNotifier.addOrSelect(
        name: 'Launcher',
        executablePath: r'C:\Apps\launcher.exe',
        targetProxy: 'HK-01',
      );

      late String sid;
      when(
        () => backend.openListener(
          sessionId: any(named: 'sessionId'),
          targetProxy: 'HK-01',
        ),
      ).thenAnswer((inv) async {
        sid = inv.namedArguments[#sessionId] as String;
        return AppFlowListenerGrant(
          sessionId: sid,
          targetProxy: 'HK-01',
          listenAddr: '127.0.0.1',
          portV4: 53001,
          portV6: 0,
          username: 'u',
          password: 'p',
          configEpoch: 1,
        );
      });
      when(
        () => backend.startNativeSession(
          sessionId: any(named: 'sessionId'),
          executablePath: any(named: 'executablePath'),
          socksPortV4: any(named: 'socksPortV4'),
          socksPortV6: any(named: 'socksPortV6'),
          username: any(named: 'username'),
          password: any(named: 'password'),
          excludedPids: any(named: 'excludedPids'),
        ),
      ).thenAnswer((inv) async {
        return AppFlowStartResult(
          ok: true,
          snapshot: AppFlowNativeSnapshot(
            sessionId: sid,
            status: 'active',
            rootPid: 8000,
            rootAlive: true,
            managedProcessCount: 1,
          ),
        );
      });

      final notifier = container.read(appFlowSessionsProvider.notifier);
      await notifier.startApp(app.id);

      // Root exits, 2 managed descendants still running -> stays active.
      when(() => backend.getListeners()).thenAnswer(
        (_) async => AppFlowCoreListenersSnapshot(
          coreActive: true,
          configEpoch: 1,
          listeners: [
            AppFlowCoreListenerStatus(
              sessionId: sid,
              targetProxy: 'HK-01',
              portV4: 53001,
              portV6: 0,
              active: true,
            ),
          ],
        ),
      );
      when(() => backend.getAllNativeSessions()).thenAnswer(
        (_) async => [
          AppFlowNativeSnapshot(
            sessionId: sid,
            status: 'active',
            rootPid: 8000,
            rootAlive: false,
            managedProcessCount: 2,
            proxiedTcpCount: 42,
            managedChildCount: 2,
          ),
        ],
      );

      await notifier.reconcile();
      final afterRootExit = container.read(appFlowSessionsProvider)[app.id]!;
      expect(afterRootExit.status, AppFlowSessionStatus.active);
      expect(afterRootExit.rootAlive, isFalse);
      expect(afterRootExit.managedProcessCount, 2);

      // Unmanaged child failure -> transitions to partial coverage and retains events.
      when(() => backend.getAllNativeSessions()).thenAnswer(
        (_) async => [
          AppFlowNativeSnapshot(
            sessionId: sid,
            status: 'partial',
            rootPid: 8000,
            rootAlive: false,
            managedProcessCount: 2,
            proxiedTcpCount: 45,
            failedChildCount: 1,
            uncoveredUdpCount: 2,
            coverageNote: 'vswhere.exe:child_unsupported_arch',
            recentEvents: const [
              AppFlowDiagnosticEvent(
                seq: 1,
                level: 'info',
                message: 'child_enrolled pid=8001 image=worker.exe mode=remote',
              ),
              AppFlowDiagnosticEvent(
                seq: 2,
                level: 'warning',
                message:
                    'child_unmanaged pid=8002 image=vswhere.exe reason=child_unsupported_arch (non-x64)',
              ),
            ],
          ),
        ],
      );

      await notifier.reconcile();
      final afterPartial = container.read(appFlowSessionsProvider)[app.id]!;
      expect(afterPartial.status, AppFlowSessionStatus.partial);
      expect(afterPartial.failedChildCount, 1);
      expect(afterPartial.uncoveredUdpCount, 2);
      expect(afterPartial.recentEvents.length, 3);
      expect(
        afterPartial.recentEvents.any(
          (e) =>
              e.isUnmanagedChild &&
              e.image == 'vswhere.exe' &&
              e.reason == 'child_unsupported_arch',
        ),
        isTrue,
      );
      expect(
        afterPartial.recentEvents.any((e) => e.isUncoveredUdp),
        isTrue,
      );

      // Target deleted on profile reload -> fails session & stops native tree.
      when(() => backend.getListeners()).thenAnswer(
        (_) async => AppFlowCoreListenersSnapshot(
          coreActive: true,
          configEpoch: 2,
          listeners: [
            AppFlowCoreListenerStatus(
              sessionId: sid,
              targetProxy: 'HK-01',
              portV4: 0,
              portV6: 0,
              active: false,
              invalidReason: 'target_missing',
            ),
          ],
        ),
      );

      await notifier.reconcile();
      final afterTargetDeleted =
          container.read(appFlowSessionsProvider)[app.id]!;
      expect(afterTargetDeleted.status, AppFlowSessionStatus.failed);
      expect(afterTargetDeleted.errorCode, 'target_missing');
      verify(() => backend.stopNativeSession(sid)).called(1);
    },
  );
}
