import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/dashboard/widgets/dashboard_style.dart';
import 'package:quanclash/views/mobile_v4/theme.dart';
import 'package:quanclash/views/proxies/common.dart';
import 'package:quanclash/views/proxies/node_quality.dart';
import 'package:quanclash/widgets/widgets.dart';

typedef _ProviderReader = T Function<T>(ProviderListenable<T> provider);

@visibleForTesting
String? debugNodeShareRuntimeConfigPathOverride;

@visibleForTesting
String? debugNodeShareProfileFilePathOverride;

/// Resolves the raw mihomo proxy map for [proxyName], unwrapping nested proxy
/// groups via [realSelectedProxyStateProvider], checking the active profile,
/// the generated runtime `config.yaml` (which includes synthesized proxy chain
/// nodes), external `proxy-providers`, and finally synthesizing from an active
/// [ProxyChain] definition when runtime YAML is unavailable.
Future<Map<String, dynamic>?> resolveProxyConfigForNode(
  WidgetRef ref,
  String proxyName, {
  @visibleForTesting String? runtimeConfigPathOverride,
}) {
  return _resolveProxyConfigWithReader(
    ref.read,
    proxyName,
    runtimeConfigPathOverride: runtimeConfigPathOverride,
  );
}

Future<Map<String, dynamic>?> _resolveProxyConfigWithReader(
  _ProviderReader read,
  String proxyName, {
  String? runtimeConfigPathOverride,
}) async {
  // Capture all Riverpod state synchronously before any await so callers stay
  // safe even if a card rebuilds or unmounts mid-lookup.
  final resolved = read(realSelectedProxyStateProvider(proxyName)).proxyName;
  final targetName = resolved.isNotEmpty ? resolved : proxyName;
  if (targetName.isEmpty || isBuiltinProxyName(targetName)) {
    return null;
  }

  final profile = read(currentProfileProvider);
  final providers = read(providersProvider);
  final chains = profile == null
      ? const <ProxyChain>[]
      : read(profileProxyChainsProvider(profile.id));
  final chainsEnabled = profile?.chainsEnabled ?? true;
  final coreConnected = read(coreStatusProvider) == CoreStatus.connected;

  Map<String, dynamic>? rawProfileConfig;
  List<Map<String, dynamic>>? rawProfileYamlProxies;
  final providerConfigs = <Map<String, dynamic>>[];
  final providerYamlProxies = <List<Map<String, dynamic>>>[];

  // 1. Raw active profile (via core IPC config map, then raw YAML file).
  if (profile != null) {
    if (coreConnected) {
      try {
        final config = await coreController.getConfig(profile.id);
        rawProfileConfig = config;
        final hit = _findProxyInConfigMap(config, targetName);
        if (hit != null) {
          return hit;
        }
      } catch (_) {
        // Fall through to raw profile YAML / runtime config lookup.
      }
    }

    try {
      final profilePathOverride = debugNodeShareProfileFilePathOverride;
      final file = profilePathOverride != null
          ? File(profilePathOverride)
          : await profile.file;
      if (await file.exists()) {
        final rawYaml = await file.readAsString();
        final parsed = parseClipboardProxyNodes(rawYaml);
        rawProfileYamlProxies = parsed;
        final hit = _findProxyInList(parsed, targetName);
        if (hit != null) {
          return hit;
        }
      }
    } catch (_) {
      // Fall through to runtime config.yaml.
    }
  }

  // 2. Generated runtime config.yaml (contains applyProxyChains output).
  String? runtimeConfigPath =
      runtimeConfigPathOverride ?? debugNodeShareRuntimeConfigPathOverride;
  if (runtimeConfigPath == null) {
    try {
      runtimeConfigPath = await appPath.configFilePath;
    } catch (_) {
      runtimeConfigPath = null;
    }
  }
  if (runtimeConfigPath != null && runtimeConfigPath.isNotEmpty) {
    if (coreConnected) {
      try {
        final config = await coreController.getConfigByPath(runtimeConfigPath);
        final hit = _findProxyInConfigMap(config, targetName);
        if (hit != null) {
          return hit;
        }
      } catch (_) {
        // Fall through to direct YAML parsing of runtime config.yaml.
      }
    }

    try {
      final file = File(runtimeConfigPath);
      if (await file.exists()) {
        final content = await file.readAsString();
        final parsed = parseClipboardProxyNodes(content);
        final hit = _findProxyInList(parsed, targetName);
        if (hit != null) {
          return hit;
        }
      }
    } catch (_) {
      // Fall through to external providers.
    }
  }

  // 3. External proxy-providers.
  for (final provider in providers) {
    final path = provider.path;
    if (path == null || path.isEmpty) {
      continue;
    }
    if (coreConnected) {
      try {
        final config = await coreController.getConfigByPath(path);
        providerConfigs.add(config);
        final hit = _findProxyInConfigMap(config, targetName);
        if (hit != null) {
          return hit;
        }
      } catch (_) {
        // Provider file may be a base64 / URI list rather than Clash YAML.
      }
    }

    try {
      final file = File(path);
      if (await file.exists()) {
        final content = await file.readAsString();
        final parsed = parseClipboardProxyNodes(content);
        providerYamlProxies.add(parsed);
        final hit = _findProxyInList(parsed, targetName);
        if (hit != null) {
          return hit;
        }
      }
    } catch (_) {
      // Continue checking remaining providers.
    }
  }

  // 4. Active ProxyChain synthesis fallback when runtime config.yaml is absent.
  final activeChain = resolveActiveProxyChain(
    chains,
    proxyName: targetName,
    groupNow: proxyName,
    chainsEnabled: chainsEnabled,
  );
  if (activeChain != null && activeChain.exit.members.isNotEmpty) {
    final baseMember = activeChain.exit.members.firstWhere(
      (m) =>
          activeChain.exitCopyName(m) == targetName ||
          activeChain.exitDirectCopyName(m) == targetName ||
          m == targetName,
      orElse: () => activeChain.exit.members.first,
    );
    Map<String, dynamic>? baseProxy;
    if (rawProfileConfig != null) {
      baseProxy = _findProxyInConfigMap(rawProfileConfig, baseMember);
    }
    baseProxy ??= rawProfileYamlProxies == null
        ? null
        : _findProxyInList(rawProfileYamlProxies, baseMember);
    if (baseProxy == null) {
      for (final config in providerConfigs) {
        baseProxy = _findProxyInConfigMap(config, baseMember);
        if (baseProxy != null) {
          break;
        }
      }
    }
    if (baseProxy == null) {
      for (final parsed in providerYamlProxies) {
        baseProxy = _findProxyInList(parsed, baseMember);
        if (baseProxy != null) {
          break;
        }
      }
    }
    if (baseProxy != null) {
      final cloned = Map<String, dynamic>.from(baseProxy);
      final isDirectFallbackClone =
          activeChain.exitDirectCopyName(baseMember) == targetName;
      if (isDirectFallbackClone) {
        cloned['name'] = activeChain.exitDirectCopyName(baseMember);
        cloned.remove('dialer-proxy');
      } else {
        cloned['name'] = activeChain.exitCopyName(baseMember);
        cloned['dialer-proxy'] = activeChain.entry.members.length == 1
            ? activeChain.entry.members.first
            : activeChain.entryGroupName;
      }
      return cloned;
    }
  }

  return null;
}

Map<String, dynamic>? _findProxyInList(
  List<Map<String, dynamic>> proxies,
  String targetName,
) {
  for (final item in proxies) {
    if (item['name'] == targetName) {
      return Map<String, dynamic>.from(item);
    }
  }
  return null;
}

Map<String, dynamic>? _findProxyInConfigMap(
  Map<String, dynamic> config,
  String targetName,
) {
  final raw = config['proxies'];
  if (raw is! List) {
    return null;
  }
  for (final item in raw) {
    if (item is Map && item['name'] == targetName) {
      return Map<String, dynamic>.from(
        item.map((key, value) => MapEntry('$key', value)),
      );
    }
  }
  return null;
}

Future<void> copyNodeName(String name) async {
  await Clipboard.setData(ClipboardData(text: name));
  globalState.showNotifier(currentAppLocalizations.nodeNameCopied);
}

Future<void> copyNodeShareLink(WidgetRef ref, String proxyName) {
  return _copyNodeShareLinkWithReader(ref.read, proxyName);
}

Future<void> _copyNodeShareLinkWithReader(
  _ProviderReader read,
  String proxyName,
) async {
  final proxy = await _resolveProxyConfigWithReader(read, proxyName);
  if (proxy == null) {
    globalState.showNotifier(currentAppLocalizations.nodeShareNotAvailable);
    return;
  }
  final link = proxyMapToShareUri(proxy);
  if (link == null) {
    await Clipboard.setData(ClipboardData(text: proxyMapToYaml(proxy)));
    globalState.showNotifier(currentAppLocalizations.nodeShareUnsupportedUri);
    return;
  }
  await Clipboard.setData(ClipboardData(text: link));
  globalState.showNotifier(currentAppLocalizations.nodeLinkCopied);
}

Future<void> copyNodeYaml(WidgetRef ref, String proxyName) {
  return _copyNodeYamlWithReader(ref.read, proxyName);
}

Future<void> _copyNodeYamlWithReader(
  _ProviderReader read,
  String proxyName,
) async {
  final proxy = await _resolveProxyConfigWithReader(read, proxyName);
  if (proxy == null) {
    globalState.showNotifier(currentAppLocalizations.nodeShareNotAvailable);
    return;
  }
  await Clipboard.setData(ClipboardData(text: proxyMapToYaml(proxy)));
  globalState.showNotifier(currentAppLocalizations.nodeYamlCopied);
}

Future<void> pasteNodesFromClipboard(
  WidgetRef ref, {
  String? groupName,
}) {
  return _pasteNodesFromClipboardWithReader(ref.read, groupName: groupName);
}

Future<void> _pasteNodesFromClipboardWithReader(
  _ProviderReader read, {
  String? groupName,
}) async {
  final profile = read(currentProfileProvider);
  final data = await Clipboard.getData('text/plain');
  final text = data?.text?.trim() ?? '';
  if (text.isEmpty) {
    globalState.showNotifier(currentAppLocalizations.nodePasteEmpty);
    return;
  }
  if (profile == null) {
    globalState.showNotifier(currentAppLocalizations.nodePasteNoProfile);
    return;
  }
  final nodes = parseClipboardProxyNodes(text);
  if (nodes.isEmpty) {
    globalState.showNotifier(currentAppLocalizations.nodePasteInvalid);
    return;
  }
  try {
    final yamlFile = await profile.file;
    final baseYaml = await yamlFile.exists()
        ? await yamlFile.readAsString()
        : '';
    final result = insertProxiesIntoYaml(
      baseYaml,
      nodes,
      targetGroupName: groupName,
    );
    if (result.insertedNames.isEmpty) {
      globalState.showNotifier(currentAppLocalizations.nodePasteInvalid);
      return;
    }
    final saved = await profile.saveFile(
      Uint8List.fromList(utf8.encode(result.yaml)),
    );
    read(profilesActionProvider.notifier).setProfileAndAutoApply(saved);
    globalState.showNotifier(
      '${currentAppLocalizations.nodePasteSuccess} (${result.insertedNames.length})',
    );
  } catch (e) {
    globalState.showNotifier('$e');
  }
}

Future<void> openNodeShareDialog(
  BuildContext context,
  WidgetRef ref,
  String proxyName, {
  bool mobileV4Style = false,
}) {
  return _openNodeShareDialogWithReader(
    context,
    ref.read,
    proxyName,
    mobileV4Style: mobileV4Style,
  );
}

Future<void> _openNodeShareDialogWithReader(
  BuildContext context,
  _ProviderReader read,
  String proxyName, {
  bool mobileV4Style = false,
}) async {
  final proxy = await _resolveProxyConfigWithReader(read, proxyName);
  if (proxy == null) {
    globalState.showNotifier(currentAppLocalizations.nodeShareNotAvailable);
    return;
  }
  if (!context.mounted) {
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (_) => NodeShareDialog(
      proxy: proxy,
      mobileV4Style: mobileV4Style,
    ),
  );
}

enum _NodeMenuAction {
  share,
  copyLink,
  copyYaml,
  copyName,
  pasteImport,
  testDelay,
  quality,
}

/// Anchored right-click / long-press context menu for desktop [ProxyCard] and
/// [ProxyRow].
Future<void> showDesktopNodeContextMenu({
  required BuildContext context,
  required WidgetRef ref,
  required Proxy proxy,
  required String groupName,
  required Offset globalPosition,
  String? testUrl,
}) async {
  final l10n = context.appLocalizations;
  final quanX = context.quanX;
  final isDark = Theme.brightnessOf(context) == Brightness.dark;
  final container = ProviderScope.containerOf(context, listen: false);
  final overlay =
      Overlay.of(context, rootOverlay: true).context.findRenderObject()
          as RenderBox?;
  if (overlay == null) {
    return;
  }
  final localPosition = overlay.globalToLocal(globalPosition);
  final position = RelativeRect.fromRect(
    Rect.fromLTWH(localPosition.dx, localPosition.dy, 1, 1),
    Offset.zero & overlay.size,
  );
  final canShare = !isBuiltinProxyName(proxy.name);

  PopupMenuItem<_NodeMenuAction> buildItem(
    _NodeMenuAction value,
    IconData icon,
    String label,
  ) {
    return PopupMenuItem<_NodeMenuAction>(
      value: value,
      height: 36,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: quanX.textSecondary),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: quanX.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  final items = <PopupMenuEntry<_NodeMenuAction>>[
    if (canShare) ...[
      buildItem(_NodeMenuAction.share, QuanXIcons.qrCode, l10n.nodeShare),
      buildItem(_NodeMenuAction.copyLink, QuanXIcons.link, l10n.nodeCopyLink),
      buildItem(
        _NodeMenuAction.copyYaml,
        QuanXIcons.fileText,
        l10n.nodeCopyYaml,
      ),
    ],
    buildItem(_NodeMenuAction.copyName, QuanXIcons.copy, l10n.nodeCopyName),
    const PopupMenuDivider(height: 8),
    buildItem(
      _NodeMenuAction.pasteImport,
      QuanXIcons.clipboardPaste,
      l10n.nodePasteImport,
    ),
    const PopupMenuDivider(height: 8),
    buildItem(_NodeMenuAction.testDelay, QuanXIcons.zap, l10n.nodeTestDelay),
    buildItem(
      _NodeMenuAction.quality,
      QuanXIcons.shield,
      l10n.nodeQualityTitle,
    ),
  ];

  final selected = await showMenu<_NodeMenuAction>(
    context: context,
    position: position,
    useRootNavigator: true,
    constraints: const BoxConstraints(minWidth: 210, maxWidth: 320),
    elevation: 10,
    color: isDark ? const Color(0xFF1E1E26) : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.07),
      ),
    ),
    items: items,
  );
  if (selected == null) {
    return;
  }

  switch (selected) {
    case _NodeMenuAction.share:
      if (!context.mounted) {
        return;
      }
      await _openNodeShareDialogWithReader(context, container.read, proxy.name);
    case _NodeMenuAction.copyLink:
      await _copyNodeShareLinkWithReader(container.read, proxy.name);
    case _NodeMenuAction.copyYaml:
      await _copyNodeYamlWithReader(container.read, proxy.name);
    case _NodeMenuAction.copyName:
      await copyNodeName(proxy.name);
    case _NodeMenuAction.pasteImport:
      await _pasteNodesFromClipboardWithReader(
        container.read,
        groupName: groupName,
      );
    case _NodeMenuAction.testDelay:
      await proxyDelayTest(proxy, testUrl);
    case _NodeMenuAction.quality:
      if (!context.mounted) {
        return;
      }
      final name = container
          .read(realSelectedProxyStateProvider(proxy.name))
          .proxyName;
      await showDialog<void>(
        context: context,
        builder: (_) => NodeQualityDialog(proxyName: name),
      );
  }
}

/// Mobile v4 glass bottom action sheet triggered by long-press or right-click
/// on a proxy node row. Uses exclusively Lucide [QuanXIcons].
Future<void> showMobileV4NodeActionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required Proxy proxy,
  required String groupName,
  String? testUrl,
  required VoidCallback onInspectQuality,
}) async {
  final l10n = context.appLocalizations;
  final container = ProviderScope.containerOf(context, listen: false);
  final canShare = !isBuiltinProxyName(proxy.name);

  final selected = await showModalBottomSheet<_NodeMenuAction>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      final p = MobileV4Palette.of(sheetContext);
      final bottomPad = MediaQuery.paddingOf(sheetContext).bottom;

      Widget actionTile({
        required _NodeMenuAction action,
        required IconData icon,
        required String label,
        Color? iconColor,
      }) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(sheetContext).pop(action);
          },
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: (iconColor ?? p.accent).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      icon,
                      size: 15,
                      color: iconColor ?? p.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: p.text,
                      ),
                    ),
                  ),
                  Icon(QuanXIcons.chevronRight, size: 14, color: p.faint),
                ],
              ),
            ),
          ),
        );
      }

      Widget cardGroup(List<Widget> rows) {
        return Container(
          decoration: BoxDecoration(
            color: p.cardFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.lineSoft),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 0.6, color: p.lineSoft),
                rows[i],
              ],
            ],
          ),
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: p.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: p.sheetTopBorder)),
        ),
        padding: EdgeInsets.fromLTRB(18, 10, 18, 18 + bottomPad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: p.sheetHandle,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        proxy.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                      if (proxy.type.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          proxy.type,
                          style: TextStyle(fontSize: 11.5, color: p.muted),
                        ),
                      ],
                    ],
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(sheetContext).pop(),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: p.closeBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.closeBorder),
                    ),
                    child: Icon(QuanXIcons.x, size: 14, color: p.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            cardGroup([
              if (canShare) ...[
                actionTile(
                  action: _NodeMenuAction.share,
                  icon: QuanXIcons.qrCode,
                  label: l10n.nodeShare,
                ),
                actionTile(
                  action: _NodeMenuAction.copyLink,
                  icon: QuanXIcons.link,
                  label: l10n.nodeCopyLink,
                ),
                actionTile(
                  action: _NodeMenuAction.copyYaml,
                  icon: QuanXIcons.fileText,
                  label: l10n.nodeCopyYaml,
                ),
              ],
              actionTile(
                action: _NodeMenuAction.copyName,
                icon: QuanXIcons.copy,
                label: l10n.nodeCopyName,
              ),
            ]),
            const SizedBox(height: 10),
            cardGroup([
              actionTile(
                action: _NodeMenuAction.pasteImport,
                icon: QuanXIcons.clipboardPaste,
                label: l10n.nodePasteImport,
                iconColor: p.signal,
              ),
              actionTile(
                action: _NodeMenuAction.testDelay,
                icon: QuanXIcons.zap,
                label: l10n.nodeTestDelay,
                iconColor: p.warn,
              ),
              actionTile(
                action: _NodeMenuAction.quality,
                icon: QuanXIcons.shield,
                label: l10n.nodeQualityTitle,
                iconColor: p.accent,
              ),
            ]),
          ],
        ),
      );
    },
  );

  if (selected == null) {
    return;
  }
  switch (selected) {
    case _NodeMenuAction.share:
      if (!context.mounted) {
        return;
      }
      await _openNodeShareDialogWithReader(
        context,
        container.read,
        proxy.name,
        mobileV4Style: true,
      );
    case _NodeMenuAction.copyLink:
      await _copyNodeShareLinkWithReader(container.read, proxy.name);
    case _NodeMenuAction.copyYaml:
      await _copyNodeYamlWithReader(container.read, proxy.name);
    case _NodeMenuAction.copyName:
      await copyNodeName(proxy.name);
    case _NodeMenuAction.pasteImport:
      await _pasteNodesFromClipboardWithReader(
        container.read,
        groupName: groupName,
      );
    case _NodeMenuAction.testDelay:
      await proxyDelayTest(proxy, testUrl);
    case _NodeMenuAction.quality:
      onInspectQuality();
  }
}

/// Modal dialog showing a scannable QR code and copyable Share Link / Clash YAML
/// for a single proxy node. Uses exclusively Lucide [QuanXIcons].
class NodeShareDialog extends StatefulWidget {
  const NodeShareDialog({
    super.key,
    required this.proxy,
    this.mobileV4Style = false,
  });

  final Map<String, dynamic> proxy;
  final bool mobileV4Style;

  @override
  State<NodeShareDialog> createState() => _NodeShareDialogState();
}

class _NodeShareDialogState extends State<NodeShareDialog> {
  late final String? _shareUri;
  late final String _yamlText;
  late bool _showYaml;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _shareUri = proxyMapToShareUri(widget.proxy);
    _yamlText = proxyMapToYaml(widget.proxy);
    _showYaml = _shareUri == null;
  }

  String get _activePayload =>
      (_showYaml || _shareUri == null) ? _yamlText : _shareUri;

  String get _subtitle {
    final type = '${widget.proxy['type'] ?? ''}'.toUpperCase();
    final server = '${widget.proxy['server'] ?? ''}';
    final port = widget.proxy['port'];
    final endpoint = server.isNotEmpty
        ? (port != null ? '$server:$port' : server)
        : '';
    if (type.isNotEmpty && endpoint.isNotEmpty) {
      return '$type · $endpoint';
    }
    return type.isNotEmpty ? type : endpoint;
  }

  Future<void> _copyActive() async {
    final l10n = context.appLocalizations;
    await Clipboard.setData(ClipboardData(text: _activePayload));
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
    globalState.showNotifier(
      (_showYaml || _shareUri == null)
          ? l10n.nodeYamlCopied
          : l10n.nodeLinkCopied,
    );
    Future<void>.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  Widget _buildModeSwitch({
    required Color accent,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required String linkLabel,
    required String yamlLabel,
  }) {
    Widget tabButton(bool isYaml, String label) {
      final selected = _showYaml == isYaml;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_showYaml != isYaml) {
              setState(() {
                _showYaml = isYaml;
                _copied = false;
              });
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? accent : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? Colors.white : textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          tabButton(false, linkLabel),
          tabButton(true, yamlLabel),
        ],
      ),
    );
  }

  Widget _buildBody({
    required Color accent,
    required Color wellFill,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required Color warnColor,
    required bool isDark,
  }) {
    final l10n = context.appLocalizations;
    final matrix = QrCodeEncoder.encode(_activePayload);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_shareUri != null)
            _buildModeSwitch(
              accent: accent,
              surface: wellFill,
              border: border,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              linkLabel: l10n.nodeShareLink,
              yamlLabel: l10n.nodeShareYaml,
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: warnColor.withValues(alpha: isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(QuanXIcons.info, size: 15, color: warnColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.nodeShareUnsupportedUri,
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (matrix != null)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: QrCodeView(
                matrix: matrix,
                size: 204,
                borderRadius: 10,
              ),
            )
          else
            Container(
              width: 224,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: BoxDecoration(
                color: wellFill,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(QuanXIcons.qrCode, size: 32, color: textSecondary),
                  const SizedBox(height: 10),
                  Text(
                    l10n.nodeShareQrTooLong,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 112),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: wellFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                _activePayload,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 11.5,
                  height: 1.4,
                  color: textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final title = '${widget.proxy['name'] ?? ''}';
    final copyLabel = _copied
        ? l10n.copySuccess
        : ((_showYaml || _shareUri == null)
              ? l10n.nodeCopyYaml
              : l10n.nodeCopyLink);

    if (widget.mobileV4Style) {
      final p = MobileV4Palette.of(context);
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            decoration: BoxDecoration(
              color: p.sheet,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          QuanXIcons.qrCode,
                          size: 18,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                            if (_subtitle.isNotEmpty)
                              Text(
                                _subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: p.muted),
                              ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(context).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(QuanXIcons.x, size: 16, color: p.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.lineSoft),
                Flexible(
                  child: SingleChildScrollView(
                    child: _buildBody(
                      accent: p.accent,
                      wellFill: p.cardFill,
                      border: p.lineSoft,
                      textPrimary: p.text,
                      textSecondary: p.muted,
                      warnColor: p.warn,
                      isDark: p.isDark,
                    ),
                  ),
                ),
                Divider(height: 1, color: p.lineSoft),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _copyActive,
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _copied ? p.signal : p.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _copied ? QuanXIcons.check : QuanXIcons.copy,
                                  size: 15,
                                  color: p.onAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  copyLabel,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: p.onAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final accent = DashboardPalette.accent(context);
    final quanX = context.quanX;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final wellFill = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.04);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);

    return QuanXDialog(
      icon: QuanXIcons.qrCode,
      color: accent,
      title: title,
      subtitle: _subtitle.isNotEmpty ? _subtitle : null,
      maxWidth: 440,
      maxHeight: 600,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: _copyActive,
          style: FilledButton.styleFrom(
            backgroundColor: _copied ? DashboardPalette.green : accent,
            foregroundColor: Colors.white,
          ),
          icon: Icon(_copied ? QuanXIcons.check : QuanXIcons.copy, size: 15),
          label: Text(copyLabel),
        ),
      ],
      child: _buildBody(
        accent: accent,
        wellFill: wellFill,
        border: border,
        textPrimary: quanX.textPrimary,
        textSecondary: quanX.textTertiary,
        warnColor: DashboardPalette.orange,
        isDark: isDark,
      ),
    );
  }
}
