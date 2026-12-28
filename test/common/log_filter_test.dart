import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/log_filter.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';

void main() {
  group('Log filtering and classification', () {
    const coreLog = Log(
      logLevel: LogLevel.info,
      payload: '[TCP] 127.0.0.1:52000 --> example.com:443 match Proxy',
      dateTime: '2026-12-28 09:00:00',
    );
    const appLog = Log(
      logLevel: LogLevel.info,
      payload: '[APP] setup ===> 1',
      dateTime: '2026-12-28 09:00:01',
    );
    const antigravityWarn = Log(
      logLevel: LogLevel.warning,
      payload:
          '[APP] [AppFlow][Antigravity] child_unmanaged pid=4201 image=vswhere.exe reason=child_unsupported_arch (non-x64)',
      dateTime: '2026-12-28 09:00:02',
    );
    const antigravityInfo = Log(
      logLevel: LogLevel.info,
      payload:
          '[APP] [AppFlow][Antigravity] child_enrolled pid=4202 image=language_server.exe mode=remote',
      dateTime: '2026-12-28 09:00:03',
    );
    const chromeInfo = Log(
      logLevel: LogLevel.info,
      payload:
          '[APP] [AppFlow][Google Chrome] started pid=9001 -> DE-Node (socks5 127.0.0.1:54000)',
      dateTime: '2026-12-28 09:00:04',
    );
    final allLogs = [
      coreLog,
      appLog,
      antigravityWarn,
      antigravityInfo,
      chromeInfo,
    ];

    test('classifies core, app, and appFlow logs accurately', () {
      expect(classifyLog(coreLog), LogCategory.core);
      expect(classifyLog(appLog), LogCategory.app);
      expect(classifyLog(antigravityWarn), LogCategory.appFlow);
      expect(classifyLog(chromeInfo), LogCategory.appFlow);
    });

    test('extracts and strips AppFlow app prefixes', () {
      expect(extractAppFlowAppName(antigravityWarn.payload), 'Antigravity');
      expect(extractAppFlowAppName(chromeInfo.payload), 'Google Chrome');
      expect(extractAppFlowAppName(coreLog.payload), isNull);
      expect(extractAppFlowAppName(appLog.payload), isNull);
      expect(
        stripAppFlowLogPrefix(antigravityWarn.payload),
        startsWith('child_unmanaged pid=4201'),
      );
      expect(stripAppFlowLogPrefix(coreLog.payload), coreLog.payload);
    });

    test('collects unique app names from configured apps and logs', () {
      final names = collectAppFlowAppNames(
        logs: allLogs,
        configuredAppNames: const ['Microsoft Edge', 'antigravity'],
      );
      expect(names, ['Microsoft Edge', 'antigravity', 'Google Chrome']);
    });

    test('counts categories and per-app AppFlow logs', () {
      final categoryCounts = countLogCategories(allLogs);
      expect(categoryCounts[LogCategory.all], 5);
      expect(categoryCounts[LogCategory.appFlow], 3);
      expect(categoryCounts[LogCategory.core], 1);
      expect(categoryCounts[LogCategory.app], 1);

      final appCounts = countAppFlowApps(allLogs);
      expect(appCounts['antigravity'], 2);
      expect(appCounts['google chrome'], 1);
    });

    test('filters by category, specific app, level, and search query', () {
      expect(
        filterLogs(
          logs: allLogs,
          filter: const LogFilterState(category: LogCategory.core),
        ),
        [coreLog],
      );
      expect(
        filterLogs(
          logs: allLogs,
          filter: const LogFilterState(
            category: LogCategory.appFlow,
            appFlowApp: 'Antigravity',
          ),
        ),
        [antigravityWarn, antigravityInfo],
      );
      expect(
        filterLogs(
          logs: allLogs,
          filter: const LogFilterState(
            category: LogCategory.appFlow,
            appFlowApp: 'Antigravity',
            level: LogLevel.warning,
          ),
        ),
        [antigravityWarn],
      );
      expect(
        filterLogs(
          logs: allLogs,
          filter: const LogFilterState(category: LogCategory.appFlow),
          query: 'vswhere',
        ),
        [antigravityWarn],
      );
    });
  });

  group('AppFlowEventRecord parsing', () {
    test('parses child_unmanaged fields including spaces in image name', () {
      const ev = AppFlowEventRecord(
        seq: 5,
        level: 'warning',
        message:
            'child_unmanaged pid=12345 image=My Helper.exe stage=inject reason=child_hook_failed win32=5',
      );
      expect(ev.isUnmanagedChild, isTrue);
      expect(ev.isIssue, isTrue);
      expect(ev.pid, 12345);
      expect(ev.image, 'My Helper.exe');
      expect(ev.stage, 'inject');
      expect(ev.reason, 'child_hook_failed');
      expect(ev.win32Error, '5');
    });

    test('parses child_unsupported_arch and child_enrolled', () {
      const unmanaged = AppFlowEventRecord(
        seq: 1,
        level: 'warning',
        message:
            'child_unmanaged pid=7001 image=vswhere.exe reason=child_unsupported_arch (non-x64)',
      );
      expect(unmanaged.isUnmanagedChild, isTrue);
      expect(unmanaged.isIssue, isTrue);
      expect(unmanaged.image, 'vswhere.exe');
      expect(unmanaged.pid, 7001);
      expect(unmanaged.reason, 'child_unsupported_arch');

      const enrolled = AppFlowEventRecord(
        seq: 2,
        level: 'info',
        message: 'child_enrolled pid=7002 image=Antigravity.exe mode=apc_fallback',
      );
      expect(enrolled.isEnrolledChild, isTrue);
      expect(enrolled.isIssue, isFalse);
      expect(enrolled.image, 'Antigravity.exe');
      expect(enrolled.pid, 7002);
      expect(enrolled.mode, 'apc_fallback');
    });
  });
}
