import 'package:quanclash/common/mac_icons.dart';
import 'package:quanclash/common/quanx_icons.dart';
import 'package:quanclash/common/system.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/views/views.dart';
import 'package:flutter/material.dart';

class Navigation {
  static Navigation? _instance;

  List<NavigationItem> getItems({
    bool openLogs = false,
    bool hasProxies = false,
  }) {
    return [
      NavigationItem(
        keep: false,
        icon: const MacIcon(
          MacSFSymbols.dashboard,
          fallback: QuanXIcons.gauge,
        ),
        label: PageLabel.dashboard,
        builder: (_) =>
            const DashboardView(key: GlobalObjectKey(PageLabel.dashboard)),
      ),
      NavigationItem(
        icon: const MacIcon(
          MacSFSymbols.proxies,
          fallback: QuanXIcons.waypoints,
        ),
        label: PageLabel.proxies,
        builder: (_) =>
            const ProxiesView(key: GlobalObjectKey(PageLabel.proxies)),
        modes: hasProxies
            ? [NavigationItemMode.mobile, NavigationItemMode.desktop]
            : [],
      ),
      NavigationItem(
        icon: const MacIcon(
          MacSFSymbols.profiles,
          fallback: QuanXIcons.folderOpen,
        ),
        label: PageLabel.profiles,
        builder: (_) =>
            const ProfilesView(key: GlobalObjectKey(PageLabel.profiles)),
      ),
      NavigationItem(
        icon: const MacIcon(
          MacSFSymbols.requests,
          fallback: QuanXIcons.activity,
        ),
        label: PageLabel.requests,
        builder: (_) =>
            const RequestsView(key: GlobalObjectKey(PageLabel.requests)),
        description: 'requestsDesc',
        modes: [NavigationItemMode.desktop, NavigationItemMode.more],
      ),
      NavigationItem(
        icon: const MacIcon(
          MacSFSymbols.connections,
          fallback: QuanXIcons.cable,
        ),
        label: PageLabel.connections,
        builder: (_) =>
            const ConnectionsView(key: GlobalObjectKey(PageLabel.connections)),
        description: 'connectionsDesc',
        modes: [NavigationItemMode.desktop, NavigationItemMode.more],
      ),
      NavigationItem(
        icon: const MacIcon(
          MacSFSymbols.logs,
          fallback: QuanXIcons.scrollText,
        ),
        label: PageLabel.logs,
        builder: (_) => const LogsView(key: GlobalObjectKey(PageLabel.logs)),
        description: 'logsDesc',
        modes: openLogs
            ? [NavigationItemMode.desktop, NavigationItemMode.more]
            : [],
      ),
      if (system.isWindows || system.isMacOS)
        NavigationItem(
          icon: const MacIcon(
            MacSFSymbols.appFlow,
            fallback: QuanXIcons.split,
          ),
          label: PageLabel.appFlow,
          builder: (_) =>
              const AppFlowView(key: GlobalObjectKey(PageLabel.appFlow)),
          modes: [NavigationItemMode.desktop],
        ),
      NavigationItem(
        icon: const MacIcon(
          MacSFSymbols.settings,
          fallback: QuanXIcons.settings,
        ),
        label: PageLabel.settings,
        builder: (_) =>
            const SettingsView(key: GlobalObjectKey(PageLabel.settings)),
        modes: [NavigationItemMode.desktop, NavigationItemMode.mobile],
      ),
      NavigationItem(
        icon: const Icon(QuanXIcons.wrench),
        label: PageLabel.tools,
        builder: (_) => const ToolsView(key: GlobalObjectKey(PageLabel.tools)),
        modes: [NavigationItemMode.mobile],
      ),
    ];
  }

  Navigation._internal();

  factory Navigation() {
    _instance ??= Navigation._internal();
    return _instance!;
  }
}

final navigation = Navigation();
