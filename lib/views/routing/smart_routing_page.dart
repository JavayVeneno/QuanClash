import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/common/smart_routing.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/providers/smart_routing.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/dashboard/widgets/dashboard_style.dart';
import 'package:quanclash/widgets/widgets.dart';

class SmartRoutingPage extends ConsumerStatefulWidget {
  const SmartRoutingPage({super.key});

  @override
  ConsumerState<SmartRoutingPage> createState() => _SmartRoutingPageState();
}

class _SmartRoutingPageState extends ConsumerState<SmartRoutingPage> {
  bool _autoExpanded = true;

  Future<void> _activate(String packId, String displayName) async {
    await ref.read(smartRoutingProvider.notifier).activatePack(packId);
    globalState.showNotifier('已启用路由方案：$displayName');
    ref.read(setupActionProvider.notifier).applyProfileDebounce(force: true);
  }

  Future<void> _forkAndEdit(RoutingPack source) async {
    final forked = await ref.read(smartRoutingProvider.notifier).forkPack(source);
    if (!mounted) return;
    await _openEditor(forked);
  }

  Future<void> _openEditor(RoutingPack pack) async {
    final updated = await showDialog<RoutingPack>(
      context: context,
      builder: (_) => _RoutingPackEditorDialog(initial: pack),
    );
    if (updated == null) return;
    await ref.read(smartRoutingProvider.notifier).saveCustomPack(updated);
    if (ref.read(smartRoutingProvider).activePackId == updated.id) {
      ref.read(setupActionProvider.notifier).applyProfileDebounce(force: true);
    }
    globalState.showNotifier('已保存：${updated.name}');
  }

  Future<void> _openAddGitHubDialog() async {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从 GitHub / URL 订阅规则'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: '名称',
                  hintText: '例如：我的自定义智能路由',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Raw YAML / 规则列表 URL',
                  hintText: 'https://raw.githubusercontent.com/...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('拉取并添加'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final url = urlCtrl.text.trim();
    nameCtrl.dispose();
    urlCtrl.dispose();
    if (ok != true || url.isEmpty) return;
    final pack = await ref
        .read(smartRoutingProvider.notifier)
        .addGitHubRuleUrl(name: name, url: url);
    globalState.showNotifier('已添加：${pack.name}');
  }

  Future<void> _createBlankPack() async {
    final blank = RoutingPack(
      id: 'custom-${snowflake.id}',
      name: '新建自定义规则',
      description: '支持 @exit_clean / @entry_fast / @proxy / @direct / @reject 角色占位符',
      source: RoutingPackSource.custom,
      tier: 'custom',
      bypassLocalLoopback: true,
      fallbackRole: RoutingRole.autoCleanExit,
      rawRules: const [
        'GEOSITE,private,DIRECT',
        'GEOIP,LAN,DIRECT,no-resolve',
        'GEOSITE,cn,DIRECT',
        'GEOIP,CN,DIRECT',
        'MATCH,@exit_clean',
      ],
    );
    await _openEditor(blank);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(smartRoutingProvider);
    final quanX = context.quanX;
    final background = DashboardPalette.background(context);
    final isFollowSub = state.activePackId == followSubscriptionRoutingPackId;

    return CommonScaffold(
      hideTitle: true,
      backgroundColor: background,
      appBarBackgroundColor: background,
      title: '智能路由',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '智能路由',
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '官方内置（GitHub 热更）· 精选社区高星 · 自动发现订阅规则 · 复制自由编辑',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: quanX.textTertiary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              OutlinedButton.icon(
                icon: state.syncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(QuanXIcons.refreshCw, size: 15),
                label: const Text('同步 GitHub'),
                onPressed: state.syncing
                    ? null
                    : () async {
                        final ok = await ref
                            .read(smartRoutingProvider.notifier)
                            .syncFromGitHub();
                        await ref
                            .read(smartRoutingProvider.notifier)
                            .refreshAutoDiscovered();
                        globalState.showNotifier(
                          ok ? '已从 GitHub 同步最新规则目录' : '同步失败，已保留离线快照',
                        );
                      },
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: '新建或导入规则',
                onSelected: (value) {
                  if (value == 'github') {
                    _openAddGitHubDialog();
                  } else if (value == 'blank') {
                    _createBlankPack();
                  } else if (value == 'fork-official' &&
                      state.officialPacks.isNotEmpty) {
                    _forkAndEdit(state.officialPacks.first);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'github', child: Text('从 GitHub / URL 订阅规则')),
                  PopupMenuItem(value: 'fork-official', child: Text('复制官方模板并编辑')),
                  PopupMenuItem(value: 'blank', child: Text('空白新建自定义规则')),
                ],
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: quanX.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(QuanXIcons.plus, size: 16, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        '新建 / 导入',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (state.lastError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: quanX.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: quanX.warning.withValues(alpha: 0.35)),
              ),
              child: Text(
                state.lastError!,
                style: TextStyle(fontSize: 12, color: quanX.warning),
              ),
            ),
          ],
          const SizedBox(height: 16),
          // Active follow-subscription baseline pill
          _PackCard(
            title: '跟随当前订阅原规则',
            subtitle: '零侵入：完全保留当前订阅自带的 rules 与 proxy-groups（默认）',
            badge: isFollowSub ? '生效中' : '默认基线',
            active: isFollowSub,
            onActivate: () => _activate(followSubscriptionRoutingPackId, '跟随当前订阅原规则'),
          ),
          const SizedBox(height: 18),
          _SectionTitle(
            title: 'QuanClash 官方内置',
            trailing: 'GitHub · JavayVeneno/QuanClash/rules',
          ),
          const SizedBox(height: 8),
          for (final pack in state.officialPacks) ...[
            _PackCard(
              title: pack.name,
              subtitle: pack.description,
              badge: pack.stars ?? '官方内置',
              active: state.activePackId == pack.id,
              chips: [
                for (final g in pack.groups)
                  '${g.name} → ${_roleLabel(g.defaultRole)}',
              ],
              onActivate: () => _activate(pack.id, pack.name),
              onFork: () => _forkAndEdit(pack),
              onCache: () async {
                final n = await ref
                    .read(smartRoutingProvider.notifier)
                    .cacheRuleSetsForPack(pack);
                globalState.showNotifier(
                  n > 0 ? '已缓存 $n 个规则集到本地' : '未下载到规则集，将使用内置 Geo 兜底',
                );
              },
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          const _SectionTitle(
            title: '社区高星精选',
            trailing: '1 个默认官方推荐 + 2 个次高星',
          ),
          const SizedBox(height: 8),
          for (final pack in state.communityPacks) ...[
            _PackCard(
              title: pack.name,
              subtitle: pack.description,
              badge: pack.tier == 'default' ? (pack.stars ?? '默认推荐') : (pack.stars ?? '精选'),
              active: state.activePackId == pack.id,
              highlightDefault: pack.tier == 'default',
              onActivate: () => _activate(pack.id, pack.name),
              onFork: () => _forkAndEdit(pack),
              onCache: () async {
                final n = await ref
                    .read(smartRoutingProvider.notifier)
                    .cacheRuleSetsForPack(pack);
                globalState.showNotifier(
                  n > 0 ? '已缓存 $n 个规则集到本地' : '未下载到规则集，将使用内置 Geo 兜底',
                );
              },
            ),
            const SizedBox(height: 8),
          ],
          if (state.customPacks.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionTitle(
              title: '我的自定义与 GitHub 订阅',
              trailing: '${state.customPacks.length}',
            ),
            const SizedBox(height: 8),
            for (final pack in state.customPacks) ...[
              _PackCard(
                title: pack.name,
                subtitle: pack.upstreamUrl?.isNotEmpty == true
                    ? '${pack.description}\n${pack.upstreamUrl}'
                    : pack.description,
                badge: pack.source == RoutingPackSource.githubUrl ? 'GitHub' : '自定义',
                active: state.activePackId == pack.id,
                onActivate: () => _activate(pack.id, pack.name),
                onEdit: () => _openEditor(pack),
                onDelete: () async {
                  await ref
                      .read(smartRoutingProvider.notifier)
                      .deleteCustomPack(pack.id);
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
          const SizedBox(height: 12),
          // Magpie-inspired collapsible auto-discovery section
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _autoExpanded = !_autoExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  Text(
                    'QuanClash 自动发现',
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: quanX.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: quanX.surfaceElevated,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${state.autoDiscoveredPacks.length}',
                      style: TextStyle(fontSize: 11, color: quanX.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _autoExpanded ? QuanXIcons.chevronDown : QuanXIcons.chevronRight,
                    size: 16,
                    color: quanX.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          if (_autoExpanded) ...[
            if (state.autoDiscoveredPacks.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  '暂未从已导入订阅中发现规则，点击右上角「同步 GitHub」可重新扫描。',
                  style: TextStyle(fontSize: 12, color: quanX.textTertiary),
                ),
              )
            else
              for (final pack in state.autoDiscoveredPacks) ...[
                _PackCard(
                  title: pack.name,
                  subtitle: pack.description,
                  badge: pack.hasDualExitWarning ? '⚠️ 双出口分流' : 'auto',
                  active: state.activePackId == pack.id,
                  warning: pack.hasDualExitWarning,
                  onActivate: () => _activate(pack.id, pack.name),
                  onFork: () => _forkAndEdit(pack),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ],
      ),
    );
  }
}

String _roleLabel(RoutingRole role) => switch (role) {
  RoutingRole.autoCleanExit => '纯净落地',
  RoutingRole.autoFastEntry => '高速前置',
  RoutingRole.autoPrimary => '主代理',
  RoutingRole.direct => '直连',
  RoutingRole.reject => '拦截',
};

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    return Row(
      children: [
        Text(
          title,
          style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 10),
        Text(
          trailing,
          style: TextStyle(fontSize: 11, color: quanX.textTertiary),
        ),
      ],
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.active,
    this.highlightDefault = false,
    this.warning = false,
    this.chips = const [],
    required this.onActivate,
    this.onFork,
    this.onEdit,
    this.onDelete,
    this.onCache,
  });

  final String title;
  final String subtitle;
  final String badge;
  final bool active;
  final bool highlightDefault;
  final bool warning;
  final List<String> chips;
  final VoidCallback onActivate;
  final VoidCallback? onFork;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onCache;

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    final borderColor = active
        ? quanX.accent
        : warning
        ? quanX.warning.withValues(alpha: 0.45)
        : highlightDefault
        ? quanX.accent.withValues(alpha: 0.4)
        : quanX.separator;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: quanX.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: active ? 1.4 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: (warning
                                ? quanX.warning
                                : active
                                ? quanX.accent
                                : quanX.surfaceElevated)
                            .withValues(alpha: active || warning ? 0.16 : 1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: warning
                              ? quanX.warning
                              : active
                              ? quanX.accent
                              : quanX.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onCache != null)
                TextButton(onPressed: onCache, child: const Text('缓存规则集')),
              if (onFork != null)
                TextButton(onPressed: onFork, child: const Text('复制编辑')),
              if (onEdit != null)
                TextButton(onPressed: onEdit, child: const Text('编辑')),
              if (onDelete != null)
                IconButton(
                  tooltip: '删除',
                  icon: Icon(QuanXIcons.trash2, size: 16, color: quanX.danger),
                  onPressed: onDelete,
                ),
              const SizedBox(width: 4),
              active
                  ? FilledButton.tonal(
                      onPressed: null,
                      child: const Text('生效中'),
                    )
                  : FilledButton(
                      onPressed: onActivate,
                      child: const Text('启用'),
                    ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: quanX.textSecondary, height: 1.4),
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final chip in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: quanX.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      chip,
                      style: TextStyle(fontSize: 11, color: quanX.textSecondary),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RoutingPackEditorDialog extends StatefulWidget {
  const _RoutingPackEditorDialog({required this.initial});

  final RoutingPack initial;

  @override
  State<_RoutingPackEditorDialog> createState() =>
      _RoutingPackEditorDialogState();
}

class _RoutingPackEditorDialogState extends State<_RoutingPackEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _rulesCtrl;
  late bool _bypassLoopback;
  late RoutingRole _fallbackRole;
  late List<SmartRouteGroup> _groups;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial.name);
    _rulesCtrl = TextEditingController(text: widget.initial.rawRules.join('\n'));
    _bypassLoopback = widget.initial.bypassLocalLoopback;
    _fallbackRole = widget.initial.fallbackRole;
    _groups = List<SmartRouteGroup>.from(widget.initial.groups);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rulesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('编辑路由方案'),
      content: SizedBox(
        width: 620,
        height: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: '方案名称'),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('绕过本机回环（Magpie / Ollama / 本地 MCP）'),
                value: _bypassLoopback,
                onChanged: (v) => setState(() => _bypassLoopback = v),
              ),
              Row(
                children: [
                  const Text('默认兜底出口（MATCH）'),
                  const Spacer(),
                  DropdownButton<RoutingRole>(
                    value: _fallbackRole,
                    items: [
                      for (final role in RoutingRole.values)
                        DropdownMenuItem(
                          value: role,
                          child: Text(_roleLabel(role)),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _fallbackRole = v);
                    },
                  ),
                ],
              ),
              if (_groups.isNotEmpty) ...[
                const Divider(height: 20),
                const Text(
                  '场景路由组',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < _groups.length; i++)
                  Row(
                    children: [
                      Checkbox(
                        value: _groups[i].enabled,
                        onChanged: (v) {
                          setState(() {
                            _groups[i] = _groups[i].copyWith(enabled: v ?? false);
                          });
                        },
                      ),
                      Expanded(child: Text(_groups[i].name)),
                      DropdownButton<RoutingRole>(
                        value: _groups[i].defaultRole,
                        items: [
                          for (final role in RoutingRole.values)
                            DropdownMenuItem(
                              value: role,
                              child: Text(_roleLabel(role)),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _groups[i] = _groups[i].copyWith(defaultRole: v);
                            });
                          }
                        },
                      ),
                    ],
                  ),
              ],
              const Divider(height: 20),
              const Text(
                '附加 / 自定义规则（每行一条，支持 @exit_clean / @entry_fast / @proxy）',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _rulesCtrl,
                maxLines: 8,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'DOMAIN-SUFFIX,example.com,@exit_clean',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final rules = _rulesCtrl.text
                .split('\n')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
            Navigator.of(context).pop(
              widget.initial.copyWith(
                name: _nameCtrl.text.trim().isEmpty
                    ? widget.initial.name
                    : _nameCtrl.text.trim(),
                bypassLocalLoopback: _bypassLoopback,
                fallbackRole: _fallbackRole,
                groups: _groups,
                rawRules: rules,
              ),
            );
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
