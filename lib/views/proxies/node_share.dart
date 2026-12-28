import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/widgets/widgets.dart';

Future<Map<String, dynamic>?> resolveProxyConfigForNode(
  WidgetRef ref,
  String proxyName,
) async {
  if (isBuiltinProxyName(proxyName)) return null;
  final profile = ref.read(currentProfileProvider);
  if (profile == null) return null;
  try {
    final config = await coreController.getConfig(profile.id);
    final raw = config['proxies'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map && item['name'] == proxyName) {
          return Map<String, dynamic>.from(item);
        }
      }
    }
  } catch (_) {
    return null;
  }
  return null;
}

Future<void> copyNodeName(String name) async {
  await Clipboard.setData(ClipboardData(text: name));
  globalState.showNotifier('已复制节点名称');
}

Future<void> copyNodeShareLink(WidgetRef ref, String name) async {
  final proxy = await resolveProxyConfigForNode(ref, name);
  final link = proxy == null ? null : proxyMapToShareUri(proxy);
  if (link == null) {
    if (proxy != null) {
      await Clipboard.setData(ClipboardData(text: proxyMapToYaml(proxy)));
      globalState.showNotifier('该协议暂无标准分享链接，已复制 YAML');
    } else {
      globalState.showNotifier('无法获取该节点的详细配置');
    }
    return;
  }
  await Clipboard.setData(ClipboardData(text: link));
  globalState.showNotifier('已复制节点分享链接');
}

Future<void> copyNodeYaml(WidgetRef ref, String name) async {
  final proxy = await resolveProxyConfigForNode(ref, name);
  if (proxy == null) {
    globalState.showNotifier('无法获取该节点的详细配置');
    return;
  }
  await Clipboard.setData(ClipboardData(text: proxyMapToYaml(proxy)));
  globalState.showNotifier('已复制节点 YAML 配置');
}

Future<void> openNodeShareDialog(
  BuildContext context,
  WidgetRef ref,
  String name,
) async {
  final proxy = await resolveProxyConfigForNode(ref, name);
  if (proxy == null) {
    globalState.showNotifier('无法获取该节点的详细配置');
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => NodeShareDialog(proxy: proxy),
  );
}

Future<void> showDesktopNodeContextMenu(
  BuildContext context,
  WidgetRef ref,
  String name,
  Offset position,
) async {
  final selected = await showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(position.dx, position.dy, position.dx, position.dy),
    items: [
      const PopupMenuItem(value: 'share', child: Text('分享节点')),
      const PopupMenuItem(value: 'link', child: Text('复制分享链接')),
      const PopupMenuItem(value: 'yaml', child: Text('复制节点配置 (YAML)')),
      const PopupMenuItem(value: 'name', child: Text('复制节点名称')),
    ],
  );
  switch (selected) {
    case 'share':
      await openNodeShareDialog(context, ref, name);
    case 'link':
      await copyNodeShareLink(ref, name);
    case 'yaml':
      await copyNodeYaml(ref, name);
    case 'name':
      await copyNodeName(name);
    default:
      break;
  }
}

class NodeShareDialog extends StatefulWidget {
  const NodeShareDialog({super.key, required this.proxy});

  final Map<String, dynamic> proxy;

  @override
  State<NodeShareDialog> createState() => _NodeShareDialogState();
}

class _NodeShareDialogState extends State<NodeShareDialog> {
  bool _yaml = false;

  @override
  Widget build(BuildContext context) {
    final link = proxyMapToShareUri(widget.proxy);
    final payload = _yaml || link == null ? proxyMapToYaml(widget.proxy) : link;
    final matrix = QrCodeEncoder.encode(payload);
    return QuanXDialog(
      icon: QuanXIcons.qrCode,
      color: Theme.of(context).colorScheme.primary,
      title: '${widget.proxy['name'] ?? '节点'}',
      subtitle: '${widget.proxy['type'] ?? ''} · ${widget.proxy['server'] ?? ''}',
      child: Column(
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('分享链接')),
              ButtonSegment(value: true, label: Text('Clash YAML')),
            ],
            selected: {_yaml},
            onSelectionChanged: (v) => setState(() => _yaml = v.first),
          ),
          const SizedBox(height: 16),
          if (matrix != null) QrCodeView(matrix: matrix),
          const SizedBox(height: 12),
          SelectableText(payload),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: payload));
              if (mounted) Navigator.of(context).pop();
            },
            icon: const Icon(QuanXIcons.copy),
            label: const Text('复制'),
          ),
        ],
      ),
    );
  }
}

Future<void> pasteNodesFromClipboard(WidgetRef ref, {String? groupName}) async {
  final data = await Clipboard.getData('text/plain');
  final text = data?.text?.trim();
  if (text == null || text.isEmpty) {
    globalState.showNotifier('剪贴板为空');
    return;
  }
  final nodes = parseClipboardProxyNodes(text);
  final profile = ref.read(currentProfileProvider);
  if (nodes.isEmpty || profile == null) {
    globalState.showNotifier('未识别到有效节点或当前没有配置');
    return;
  }
  final yamlFile = await profile.file;
  final base = await yamlFile.readAsString();
  final result = insertProxiesIntoYaml(base, nodes, targetGroupName: groupName);
  final saved = await profile.saveFile(Uint8List.fromList(utf8.encode(result.yaml)));
  ref.read(profilesActionProvider.notifier).setProfileAndAutoApply(saved);
  globalState.showNotifier('已导入 ${result.insertedNames.length} 个节点');
}

Future<void> showMobileV4NodeActionSheet(
  BuildContext context,
  WidgetRef ref,
  String name,
) async {
  await showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(QuanXIcons.qrCode),
            title: const Text('分享节点'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              openNodeShareDialog(context, ref, name);
            },
          ),
          ListTile(
            leading: const Icon(QuanXIcons.link),
            title: const Text('复制分享链接'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              copyNodeShareLink(ref, name);
            },
          ),
          ListTile(
            leading: const Icon(QuanXIcons.copy),
            title: const Text('复制节点名称'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              copyNodeName(name);
            },
          ),
        ],
      ),
    ),
  );
}
