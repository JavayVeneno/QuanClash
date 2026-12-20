import 'dart:io';

import 'package:quanclash/common/tray.dart';
import 'package:test/test.dart';

void main() {
  group('Tray.getTryIcon', () {
    final tray = Tray();
    final suffix = tray.trayIconSuffix;

    test('returns idle icon when core is not started', () {
      expect(
        tray.getTryIcon(isStart: false, tunEnable: false),
        Platform.isMacOS
            ? 'assets/images/icon/macos_status_1.png'
            : 'assets/images/icon/status_1.$suffix',
      );
    });

    test('returns normal mode icon when core is started without TUN', () {
      expect(
        tray.getTryIcon(isStart: true, tunEnable: false),
        Platform.isMacOS
            ? 'assets/images/icon/macos_status_2.png'
            : 'assets/images/icon/status_2.$suffix',
      );
    });

    test('returns enhanced mode icon when core is started with TUN', () {
      expect(
        tray.getTryIcon(isStart: true, tunEnable: true),
        Platform.isMacOS
            ? 'assets/images/icon/macos_status_3.png'
            : 'assets/images/icon/status_3.$suffix',
      );
    });
  });
}
