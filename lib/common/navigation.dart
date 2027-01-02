import 'package:quanclash/common/context.dart';
import 'package:quanclash/common/quanx_icons.dart';
import 'package:quanclash/common/system.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/views/proxies/chains/chains_page.dart';
import 'package:quanclash/views/routing/smart_routing_page.dart';
import 'package:quanclash/views/views.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String navigationLabelText(BuildContext context, PageLabel label) {
  if (label == PageLabel.proxyChains) {
    return context.appLocalizations.proxyChainTitle;
  }
  if (label == PageLabel.routing) {
    return '智能路由';
  }
  return Intl.message(label.name);
}

class Navigation {
  static Navigation? _instance;

  List<NavigationItem> getItems({
    bool openLogs = false,
    bool hasProxies = true,
  }) {
    return [
      NavigationItem(
        keep: false,
        icon: const Icon(QuanXIcons.gauge),
        label: PageLabel.dashboard,
        builder: (_) =>
            const DashboardView(key: GlobalObjectKey(PageLabel.dashboard)),
      ),
      NavigationItem(
        icon: const Icon(QuanXIcons.waypoints),
        label: PageLabel.proxies,
        builder: (_) =>
            const ProxiesView(key: GlobalObjectKey(PageLabel.proxies)),
        modes: [NavigationItemMode.mobile, NavigationItemMode.desktop],
      ),
      if (system.isDesktop)
        NavigationItem(
          icon: const Icon(QuanXIcons.infinity),
          label: PageLabel.proxyChains,
          builder: (_) =>
              const ProxyChainsPage(key: GlobalObjectKey(PageLabel.proxyChains)),
          modes: [NavigationItemMode.desktop],
        ),
      if (system.isDesktop)
        NavigationItem(
          icon: const Icon(QuanXIcons.slidersHorizontal),
          label: PageLabel.routing,
          builder: (_) =>
              const SmartRoutingPage(key: GlobalObjectKey(PageLabel.routing)),
          modes: [NavigationItemMode.desktop],
        ),
      NavigationItem(
        icon: const Icon(QuanXIcons.folderOpen),
        label: PageLabel.profiles,
        builder: (_) =>
            const ProfilesView(key: GlobalObjectKey(PageLabel.profiles)),
      ),
      NavigationItem(
        icon: const Icon(QuanXIcons.activity),
        label: PageLabel.requests,
        builder: (_) =>
            const RequestsView(key: GlobalObjectKey(PageLabel.requests)),
        description: 'requestsDesc',
        modes: [NavigationItemMode.desktop, NavigationItemMode.more],
      ),
      NavigationItem(
        icon: const Icon(QuanXIcons.cable),
        label: PageLabel.connections,
        builder: (_) =>
            const ConnectionsView(key: GlobalObjectKey(PageLabel.connections)),
        description: 'connectionsDesc',
        modes: [NavigationItemMode.desktop, NavigationItemMode.more],
      ),
      NavigationItem(
        icon: const Icon(QuanXIcons.scrollText),
        label: PageLabel.logs,
        builder: (_) => const LogsView(key: GlobalObjectKey(PageLabel.logs)),
        description: 'logsDesc',
        modes: openLogs
            ? [NavigationItemMode.desktop, NavigationItemMode.more]
            : [],
      ),
      if (system.isWindows)
        NavigationItem(
          icon: const Icon(QuanXIcons.split),
          label: PageLabel.appFlow,
          builder: (_) =>
              const AppFlowView(key: GlobalObjectKey(PageLabel.appFlow)),
          modes: [NavigationItemMode.desktop],
        ),
      NavigationItem(
        icon: const Icon(QuanXIcons.settings),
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
