import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/navigation.dart';
import 'package:quanclash/common/system.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/state.dart';

void main() {
  group('resolveVisibleGroups', () {
    const groups = [
      Group(name: 'GLOBAL', type: GroupType.Selector, now: 'DIRECT'),
      Group(name: 'Proxy', type: GroupType.Selector, hidden: null, now: 'NodeA'),
      Group(name: 'Auto', type: GroupType.URLTest, hidden: false, now: 'NodeA'),
      Group(name: 'Secret', type: GroupType.Selector, hidden: true, now: 'NodeA'),
      Group(
        name: 'ChainA · 入口',
        type: GroupType.Fallback,
        hidden: null,
        now: 'NodeA',
      ),
      Group(
        name: 'ChainB · 入口',
        type: GroupType.Fallback,
        hidden: false,
        now: 'NodeA',
      ),
    ];

    test('rule mode keeps hidden null/false groups and hides GLOBAL, hidden true, and implicit chain entries', () {
      final result = resolveVisibleGroups(groups, Mode.rule);
      expect(
        result.map((g) => g.name).toList(),
        ['Proxy', 'Auto', 'ChainB · 入口'],
      );
    });

    test('direct mode keeps visible non-GLOBAL groups instead of returning empty', () {
      final result = resolveVisibleGroups(groups, Mode.direct);
      expect(
        result.map((g) => g.name).toList(),
        ['Proxy', 'Auto', 'ChainB · 入口'],
      );
    });

    test('global mode includes GLOBAL while still excluding hidden groups', () {
      final result = resolveVisibleGroups(groups, Mode.global);
      expect(
        result.map((g) => g.name).toList(),
        ['GLOBAL', 'Proxy', 'Auto', 'ChainB · 入口'],
      );
    });

    test('respects explicit hiddenGroupNames when kernel omits hidden', () {
      final result = resolveVisibleGroups(
        groups,
        Mode.rule,
        hiddenGroupNames: const {'Proxy'},
      );
      expect(
        result.map((g) => g.name).toList(),
        ['Auto', 'ChainB · 入口'],
      );
    });
  });

  group('navigation.getItems', () {
    test('always exposes proxies page even when hasProxies is false', () {
      final items = navigation.getItems(hasProxies: false);
      final proxiesItem = items.firstWhere(
        (item) => item.label == PageLabel.proxies,
      );
      expect(
        proxiesItem.modes,
        containsAll([NavigationItemMode.mobile, NavigationItemMode.desktop]),
      );

      final hasProxyChains = items.any(
        (item) => item.label == PageLabel.proxyChains,
      );
      expect(hasProxyChains, system.isDesktop);
    });
  });
}
