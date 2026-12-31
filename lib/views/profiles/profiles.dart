import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/dashboard/widgets/dashboard_style.dart';
import 'package:quanclash/views/profiles/edit.dart';
import 'package:quanclash/views/profiles/overwrite/overwrite.dart';
import 'package:quanclash/views/profiles/preview.dart';
import 'package:quanclash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfilesView extends StatefulWidget {
  const ProfilesView({super.key});

  @override
  State<ProfilesView> createState() => _ProfilesViewState();
}

class _ProfilesViewState extends State<ProfilesView> {
  final GlobalKey<ProfilesCarouselState> _carouselKey = GlobalKey();

  Widget _buildFAB() {
    return CommonFloatingActionButton(
      onPressed: () => _carouselKey.currentState?.startAdd(),
      icon: const Icon(QuanXIcons.plus),
      label: context.appLocalizations.addProfile,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (_, ref, _) {
        final appLocalizations = context.appLocalizations;
        final isLoading = ref.watch(loadingProvider(LoadingTag.profiles));
        final state = ref.watch(profilesStateProvider);
        final background = DashboardPalette.background(context);
        return CommonScaffold(
          hideTitle: true,
          isLoading: isLoading,
          backgroundColor: background,
          appBarBackgroundColor: background,
          showAppBarDivider: false,
          title: appLocalizations.profiles,
          floatingActionButton: _buildFAB(),
          body: ProfilesCarousel(
            key: _carouselKey,
            profiles: state.profiles,
            currentProfileId: state.currentProfileId,
          ),
        );
      },
    );
  }
}

/// 配置页的单一磨砂文件夹与弹出式卡片编辑工作台。
///
/// - 整个页面呈现一个居中的磨砂玻璃文件夹，装入所有真实配置（一卡一配置）；
/// - 当前启用的配置始终位于最表面，其余配置整齐叠放于后方，悬停可弹性扇形展开；
/// - 单击任意卡片：该卡片从文件夹弹出并放大展示完整流量统计与内联编辑表单；
/// - 双击任意卡片：直接设为当前配置并平滑移动到最前面，磨砂袋身折射色同步切换。
class ProfilesCarousel extends ConsumerStatefulWidget {
  final List<Profile> profiles;
  final int? currentProfileId;

  const ProfilesCarousel({
    super.key,
    required this.profiles,
    required this.currentProfileId,
  });

  @override
  ConsumerState<ProfilesCarousel> createState() => ProfilesCarouselState();
}

class ProfilesCarouselState extends ConsumerState<ProfilesCarousel> {
  int? _poppedProfileId;
  bool _isAddingDraft = false;
  bool _isFanPinned = false;
  Profile? _draft;

  bool get _isPopoutOpen => _isAddingDraft || _poppedProfileId != null;

  Profile? get _poppedProfile {
    final id = _poppedProfileId;
    if (id == null) {
      return null;
    }
    for (final p in widget.profiles) {
      if (p.id == id) {
        return p;
      }
    }
    return null;
  }

  @override
  void didUpdateWidget(covariant ProfilesCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_poppedProfileId != null && _poppedProfile == null) {
      _poppedProfileId = null;
    }
  }

  void startAdd() {
    if (_isAddingDraft) {
      return;
    }
    setState(() {
      _draft = const Profile(
        id: -1,
        label: '',
        url: '',
        autoUpdate: true,
        autoUpdateDuration: Duration(hours: 24),
      );
      _poppedProfileId = null;
      _isAddingDraft = true;
    });
  }

  void _closePopout() {
    if (!_isPopoutOpen) {
      return;
    }
    setState(() {
      _isAddingDraft = false;
      _draft = null;
      _poppedProfileId = null;
    });
  }

  void _openPopoutFor(Profile profile) {
    setState(() {
      _isAddingDraft = false;
      _draft = null;
      _poppedProfileId = profile.id;
    });
  }

  void _activateProfile(Profile profile) {
    ref.read(currentProfileIdProvider.notifier).value = profile.id;
  }

  Future<void> _saveDraft(
    String name,
    String url,
    bool autoUpdate,
    Duration duration,
  ) async {
    final l10n = context.appLocalizations;
    final profile = Profile.normal(
      label: name,
      url: url,
    ).copyWith(autoUpdate: autoUpdate, autoUpdateDuration: duration);
    final created = await globalState.loadingRun<Profile>(() async {
      return profile.update();
    }, tag: LoadingTag.profiles, title: l10n.addProfile);
    if (created == null || !mounted) {
      return;
    }
    ref.read(profilesActionProvider.notifier).putProfile(created);
    _closePopout();
  }

  Future<void> _saveInlineFor(
    Profile profile,
    String name,
    String url,
    bool autoUpdate,
    Duration duration,
  ) async {
    final updated = profile.copyWith(
      label: name,
      url: url,
      autoUpdate: autoUpdate,
      autoUpdateDuration: duration,
    );
    if (profile.url != url) {
      final ok = await globalState.safeRun<bool>(() async {
        await ref
            .read(profilesActionProvider.notifier)
            .updateProfile(updated, showLoading: true);
        return true;
      });
      if (ok == true && mounted) {
        _closePopout();
      }
      return;
    }
    ref.read(profilesActionProvider.notifier).putProfile(updated);
    if (mounted) {
      _closePopout();
    }
  }

  Future<void> _importFile() async {
    final before = ref.read(profilesProvider).length;
    await ref.read(profilesActionProvider.notifier).addProfileFormFile();
    if (!mounted) {
      return;
    }
    final profiles = ref.read(profilesProvider);
    if (profiles.length == before || profiles.isEmpty) {
      return;
    }
    setState(() {
      _isAddingDraft = false;
      _draft = null;
      _poppedProfileId = profiles.last.id;
    });
  }

  Future<void> _updateProfile(Profile profile) async {
    await globalState.loadingRun(() async {
      await ref
          .read(profilesActionProvider.notifier)
          .updateProfile(profile, showLoading: true);
    }, tag: LoadingTag.profiles);
  }

  void _openEditor(Profile profile) {
    final l10n = context.appLocalizations;
    showExtend(
      context,
      builder: (_) {
        return AdaptiveSheetScaffold(
          body: EditProfileView(profile: profile, context: context),
          title: l10n.edit,
        );
      },
    );
  }

  void _preview(Profile profile) {
    BaseNavigator.push<String>(
      context,
      PreviewProfileView(profile: profile),
    );
  }

  Future<void> _copyLink(Profile profile) async {
    await Clipboard.setData(ClipboardData(text: profile.url));
    if (mounted) {
      context.showNotifier(context.appLocalizations.copySuccess);
    }
  }

  Future<void> _exportFile(Profile profile) async {
    final l10n = context.appLocalizations;
    final res = await globalState.safeRun<bool>(() async {
      final mFile = await profile.file;
      final value = await picker.saveFile(
        profile.realLabel,
        mFile.readAsBytesSync(),
      );
      return value != null;
    }, title: l10n.tip);
    if (res == true && mounted) {
      context.showNotifier(l10n.exportSuccess);
    }
  }

  void _openOverwrite(Profile profile) {
    BaseNavigator.push(context, OverwriteView(profileId: profile.id));
  }

  Future<void> _deleteProfile(Profile profile) async {
    final l10n = context.appLocalizations;
    final res = await globalState.showMessage(
      title: l10n.tip,
      message: TextSpan(text: l10n.deleteTip(l10n.profile)),
    );
    if (res != true) {
      return;
    }
    if (_poppedProfileId == profile.id) {
      setState(() => _poppedProfileId = null);
    }
    await ref
        .read(profilesActionProvider.notifier)
        .deleteProfile(profile.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final isPlain = context.glassPlain;
    final activeProfileId = ref.watch(currentProfileIdProvider);
    final groups = ref.watch(groupsProvider);
    final accent = DashboardPalette.accent(context);
    final profiles = widget.profiles;

    final activeProfile = _resolveActiveProfile(profiles, activeProfileId);
    final cards = _buildOrderedCards(
      profiles: profiles,
      activeProfile: activeProfile,
      activeProfileId: activeProfileId,
      groups: groups,
      accent: accent,
      isDark: isDark,
      l10n: l10n,
    );
    final frontTone = cards.isNotEmpty
        ? cards.last.tone
        : _ProfileCardTone.of(
            index: 0,
            accent: accent,
            isDark: isDark,
            isActive: true,
          );

    final poppedTarget = _poppedProfile;
    final popoutOpen = _isAddingDraft || poppedTarget != null;

    return CustomPaint(
      painter: _DotMatrixBackdropPainter(isDark: isDark, isPlain: isPlain),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 1000.0;
          final viewportH = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : 760.0;
          final metrics = debugComputeHeroFolderMetrics(viewportW);
          final folderW = metrics.folderWidth;
          final folderH = metrics.folderHeight;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Main Clean Centered Single Hero Frosted Folder Canvas
              AnimatedScale(
                scale: popoutOpen ? 0.975 : 1.0,
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutCubic,
                child: ImageFiltered(
                  imageFilter: popoutOpen
                      ? ui.ImageFilter.blur(sigmaX: 3.0, sigmaY: 3.0)
                      : ui.ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                  child: profiles.isEmpty && !_isAddingDraft
                      ? _buildEmptyStage(
                          context: context,
                          l10n: l10n,
                          isDark: isDark,
                          isPlain: isPlain,
                          frontTone: frontTone,
                        )
                      : Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _HeroFrostedFolder(
                                  folderTitle: l10n.profiles,
                                  folderSubtitle: _folderSubtitle(
                                    count: profiles.length,
                                    activeProfile: activeProfile,
                                    l10n: l10n,
                                  ),
                                  activeBadgeLabel: l10n.profileActive,
                                  frontTone: frontTone,
                                  hasActiveProfile: activeProfile != null,
                                  isFanPinned: _isFanPinned,
                                  poppedProfileId: _poppedProfileId,
                                  folderWidth: folderW,
                                  folderHeight: folderH,
                                  sideOverflow: metrics.sideOverflow,
                                  topHeadroom: metrics.topHeadroom,
                                  bottomShadowPad: 20,
                                  isDark: isDark,
                                  isPlain: isPlain,
                                  cards: cards,
                                  onSingleTapCard: _openPopoutFor,
                                  onDoubleTapCard: _activateProfile,
                                  onToggleFan: () => setState(
                                    () => _isFanPinned = !_isFanPinned,
                                  ),
                                  onTapAddSquircle: startAdd,
                                ),
                                if (profiles.length > 1) ...[
                                  const SizedBox(height: 18),
                                  _buildProfileQuickPills(
                                    context: context,
                                    profiles: profiles,
                                    activeProfileId: activeProfileId,
                                    accent: accent,
                                    isDark: isDark,
                                    l10n: l10n,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                ),
              ),

              // Dimmed Scrim + Popped-Out Zoomed Detail & Edit Card
              if (popoutOpen)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _closePopout,
                    child: Container(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.56 : 0.24,
                      ),
                    ),
                  ),
                ),

              if (popoutOpen)
                Positioned.fill(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 24,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 660,
                          maxHeight: math.max(520.0, viewportH - 48.0),
                        ),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(
                            _isAddingDraft
                                ? 'popout-draft'
                                : 'popout-${poppedTarget!.id}',
                          ),
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 340),
                          curve: Curves.easeOutBack,
                          builder: (context, t, child) {
                            final clamped = t.clamp(0.0, 1.0);
                            return Opacity(
                              opacity: clamped,
                              child: Transform.translate(
                                offset: Offset(0, (1.0 - clamped) * 34.0),
                                child: Transform.scale(
                                  scale: 0.78 + 0.22 * t,
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: _buildPopoutCard(
                            context: context,
                            l10n: l10n,
                            isDark: isDark,
                            isPlain: isPlain,
                            accent: accent,
                            activeProfileId: activeProfileId,
                            groups: groups,
                            target: poppedTarget,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPopoutCard({
    required BuildContext context,
    required AppLocalizations l10n,
    required bool isDark,
    required bool isPlain,
    required Color accent,
    required int? activeProfileId,
    required List<Group> groups,
    required Profile? target,
  }) {
    final isDraft = _isAddingDraft || target == null;
    final profile = isDraft ? _draft! : target;
    final idx = isDraft
        ? widget.profiles.length
        : math.max(
            0,
            widget.profiles.indexWhere((p) => p.id == profile.id),
          );
    final isActive = !isDraft && activeProfileId == profile.id;
    final tone = _ProfileCardTone.of(
      index: idx,
      accent: accent,
      isDark: isDark,
      isActive: isActive || isDraft,
    );
    final data = _ProfileCardData.from(
      profile: profile,
      active: isActive,
      groups: isActive ? groups : const <Group>[],
      l10n: l10n,
    );

    return _PopoutExpandedProfileCard(
      profile: profile,
      data: data,
      tone: tone,
      isDraft: isDraft,
      isDark: isDark,
      isPlain: isPlain,
      onClose: _closePopout,
      onSetCurrent: () => _activateProfile(profile),
      onUpdateNow: () => _updateProfile(profile),
      onOpenFullEditor: () => _openEditor(profile),
      onPreview: () => _preview(profile),
      onCopyLink: () => _copyLink(profile),
      onExportFile: () => _exportFile(profile),
      onOpenOverwrite: () => _openOverwrite(profile),
      onDelete: () => _deleteProfile(profile),
      onSave: isDraft
          ? _saveDraft
          : (name, url, autoUpdate, duration) =>
                _saveInlineFor(profile, name, url, autoUpdate, duration),
      onImportFile: isDraft ? _importFile : null,
    );
  }

  Widget _buildEmptyStage({
    required BuildContext context,
    required AppLocalizations l10n,
    required bool isDark,
    required bool isPlain,
    required _ProfileCardTone frontTone,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HeroFrostedFolder(
              folderTitle: l10n.profiles,
              folderSubtitle: '00  /  EMPTY',
              activeBadgeLabel: l10n.profileActive,
              frontTone: frontTone,
              hasActiveProfile: false,
              isFanPinned: false,
              poppedProfileId: null,
              folderWidth: 420,
              folderHeight: 248,
              sideOverflow: 56,
              topHeadroom: 64,
              bottomShadowPad: 18,
              isDark: isDark,
              isPlain: isPlain,
              cards: const [],
              onSingleTapCard: (_) => startAdd(),
              onDoubleTapCard: (_) {},
              onToggleFan: startAdd,
              onTapAddSquircle: startAdd,
            ),
            const SizedBox(height: 18),
            Text(
              l10n.nullProfileDesc,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.quanX.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileQuickPills({
    required BuildContext context,
    required List<Profile> profiles,
    required int? activeProfileId,
    required Color accent,
    required bool isDark,
    required AppLocalizations l10n,
  }) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < profiles.length; i++)
          Builder(
            builder: (context) {
              final profile = profiles[i];
              final isActive = activeProfileId == profile.id;
              final tone = _ProfileCardTone.of(
                index: i,
                accent: accent,
                isDark: isDark,
                isActive: isActive,
              );
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => _openPopoutFor(profile),
                  onDoubleTap: () => _activateProfile(profile),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.white.withValues(alpha: 0.94))
                          : (isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.white.withValues(alpha: 0.64)),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isActive
                            ? tone.accent.withValues(alpha: 0.55)
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : const Color(0xFF0F172A).withValues(
                                      alpha: 0.08,
                                    )),
                        width: isActive ? 1.0 : 0.7,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: BoxDecoration(
                            color: isActive
                                ? const Color(0xFF28C840)
                                : tone.surfaceTop,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          profile.realLabel,
                          style: context.textTheme.labelMedium?.copyWith(
                            fontWeight: isActive
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: isActive
                                ? context.quanX.textPrimary
                                : context.quanX.textSecondary,
                          ),
                        ),
                        if (isActive) ...[
                          const SizedBox(width: 6),
                          Text(
                            l10n.profileActive,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: DashboardPalette.green,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Profile? _resolveActiveProfile(List<Profile> profiles, int? activeProfileId) {
    if (profiles.isEmpty) {
      return null;
    }
    if (activeProfileId != null) {
      for (final p in profiles) {
        if (p.id == activeProfileId) {
          return p;
        }
      }
    }
    return profiles.first;
  }

  String _folderSubtitle({
    required int count,
    required Profile? activeProfile,
    required AppLocalizations l10n,
  }) {
    final num = count.toString().padLeft(2, '0');
    if (activeProfile == null) {
      return '$num  /  ${l10n.profiles}';
    }
    return '$num  /  ${l10n.profileActive} · ${activeProfile.realLabel}';
  }

  List<_FolderProfileCardItem> _buildOrderedCards({
    required List<Profile> profiles,
    required Profile? activeProfile,
    required int? activeProfileId,
    required List<Group> groups,
    required Color accent,
    required bool isDark,
    required AppLocalizations l10n,
  }) {
    final back = <_FolderProfileCardItem>[];
    _FolderProfileCardItem? front;

    for (var i = 0; i < profiles.length; i++) {
      final profile = profiles[i];
      final isActive = activeProfileId == profile.id;
      final isFront = activeProfile?.id == profile.id;
      final data = _ProfileCardData.from(
        profile: profile,
        active: isActive,
        groups: isActive ? groups : const <Group>[],
        l10n: l10n,
      );
      final tone = _ProfileCardTone.of(
        index: i,
        accent: accent,
        isDark: isDark,
        isActive: isActive,
      );

      final String rightTag;
      final String leftSubline;
      final double? progress;
      if (!data.isUrl) {
        rightTag = data.nodeCount != null
            ? '${l10n.profileLocalFile} · ${data.nodeCount}'
            : l10n.profileLocalFile;
        leftSubline = l10n.profileLocalYaml;
        progress = null;
      } else if (data.hasTraffic) {
        final rem = '${data.remainingPercent.toStringAsFixed(1)}%';
        final days = data.daysLeft != null
            ? l10n.profileDaysLeftShort(data.daysLeft!)
            : l10n.infiniteTime;
        rightTag = '$rem · $days';
        final baseTraffic = '${data.used.traffic.show} / ${data.total.traffic.show}';
        leftSubline = data.nodeCount != null
            ? '$baseTraffic  ·  ${l10n.profileNodeCountValue(data.nodeCount!)}'
            : baseTraffic;
        progress = data.usedPercent / 100.0;
      } else {
        rightTag = data.nodeCount != null
            ? l10n.profileNodeCountValue(data.nodeCount!)
            : l10n.profileRemote;
        leftSubline = Uri.tryParse(profile.url)?.host ?? l10n.profileNoTrafficInfo;
        progress = null;
      }

      final item = _FolderProfileCardItem(
        profile: profile,
        title: profile.realLabel,
        rightTag: rightTag,
        leftSubline: leftSubline,
        progressFraction: progress,
        isActive: isActive,
        isFront: isFront,
        tone: tone,
      );
      if (isFront) {
        front = item;
      } else {
        back.add(item);
      }
    }

    final cappedBack = back.length > 4 ? back.sublist(0, 4) : back;
    if (front != null) {
      cappedBack.add(front);
    }
    return cappedBack;
  }
}

// MARK: - Tactile Dot-Matrix Backdrop

class _DotMatrixBackdropPainter extends CustomPainter {
  final bool isDark;
  final bool isPlain;

  const _DotMatrixBackdropPainter({
    required this.isDark,
    required this.isPlain,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final color = isDark
        ? Colors.white.withValues(alpha: isPlain ? 0.052 : 0.068)
        : const Color(0xFF1E2235).withValues(alpha: 0.062);
    final paint = Paint()..color = color;
    const step = 18.0;
    for (double y = 10; y < size.height; y += step) {
      for (double x = 10; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixBackdropPainter oldDelegate) {
    return oldDelegate.isDark != isDark || oldDelegate.isPlain != isPlain;
  }
}

// MARK: - Clean, Restrained Profile Card Tones

class _ProfileCardTone {
  final Color accent;
  final Color surfaceTop;
  final Color surfaceBottom;
  final Color glowAccent;
  final Color backPlateTop;
  final Color backPlateBottom;

  const _ProfileCardTone({
    required this.accent,
    required this.surfaceTop,
    required this.surfaceBottom,
    required this.glowAccent,
    required this.backPlateTop,
    required this.backPlateBottom,
  });

  factory _ProfileCardTone.of({
    required int index,
    required Color accent,
    required bool isDark,
    required bool isActive,
  }) {
    final slot = index % 5;
    switch (slot) {
      case 0:
        final base = isActive ? accent : const Color(0xFF6C5CE7);
        return _ProfileCardTone(
          accent: base,
          surfaceTop: base,
          surfaceBottom: const Color(0xFF9B8AF6),
          glowAccent: const Color(0xFFC5B8FF),
          backPlateTop: isDark
              ? const Color(0xFF322A46)
              : const Color(0xFFEAE6F7),
          backPlateBottom: isDark
              ? const Color(0xFF1B1829)
              : const Color(0xFFDFDAF2),
        );
      case 1:
        return _ProfileCardTone(
          accent: const Color(0xFF268A62),
          surfaceTop: const Color(0xFF237857),
          surfaceBottom: const Color(0xFF4EB687),
          glowAccent: const Color(0xFF8EE0B9),
          backPlateTop: isDark
              ? const Color(0xFF1F3630)
              : const Color(0xFFE1EFEA),
          backPlateBottom: isDark
              ? const Color(0xFF142220)
              : const Color(0xFFD5E8E2),
        );
      case 2:
        return _ProfileCardTone(
          accent: const Color(0xFF2B6CB0),
          surfaceTop: const Color(0xFF235C9B),
          surfaceBottom: const Color(0xFF4F95DC),
          glowAccent: const Color(0xFF90C8FA),
          backPlateTop: isDark
              ? const Color(0xFF1E2E46)
              : const Color(0xFFE1ECF8),
          backPlateBottom: isDark
              ? const Color(0xFF141D2E)
              : const Color(0xFFD6E4F5),
        );
      case 3:
        return _ProfileCardTone(
          accent: const Color(0xFFC25B4B),
          surfaceTop: const Color(0xFFA8483D),
          surfaceBottom: const Color(0xFFDC826E),
          glowAccent: const Color(0xFFF4B4A2),
          backPlateTop: isDark
              ? const Color(0xFF422726)
              : const Color(0xFFF3E4E0),
          backPlateBottom: isDark
              ? const Color(0xFF24161A)
              : const Color(0xFFEAD8D4),
        );
      default:
        return _ProfileCardTone(
          accent: const Color(0xFFB57B2C),
          surfaceTop: const Color(0xFF9C6923),
          surfaceBottom: const Color(0xFFD8A152),
          glowAccent: const Color(0xFFF4CE8C),
          backPlateTop: isDark
              ? const Color(0xFF3B2E1E)
              : const Color(0xFFF3ECE0),
          backPlateBottom: isDark
              ? const Color(0xFF221B14)
              : const Color(0xFFEAE0D0),
        );
    }
  }
}

class _FolderProfileCardItem {
  final Profile profile;
  final String title;
  final String rightTag;
  final String leftSubline;
  final double? progressFraction;
  final bool isActive;
  final bool isFront;
  final _ProfileCardTone tone;

  const _FolderProfileCardItem({
    required this.profile,
    required this.title,
    required this.rightTag,
    required this.leftSubline,
    required this.progressFraction,
    required this.isActive,
    required this.isFront,
    required this.tone,
  });
}

// MARK: - C1-Continuous Folder & Paper Path Builders

Path _buildBackPlatePath(Rect rect) {
  final x = rect.left;
  final y = rect.top;
  final w = rect.width;
  final h = rect.height;
  final rOuter = math.min(24.0, w * 0.052);
  final rTab = math.min(17.0, w * 0.038);
  final rShelf = math.min(18.0, w * 0.040);
  final tabStep = h * 0.080;
  final x0 = w * 0.35;
  final x1 = w * 0.455;

  return Path()
    ..moveTo(x, y + rTab)
    ..quadraticBezierTo(x, y, x + rTab, y)
    ..lineTo(x + x0, y)
    ..cubicTo(
      x + x0 + (x1 - x0) * 0.46,
      y,
      x + x1 - (x1 - x0) * 0.46,
      y + tabStep,
      x + x1,
      y + tabStep,
    )
    ..lineTo(x + w - rShelf, y + tabStep)
    ..quadraticBezierTo(x + w, y + tabStep, x + w, y + tabStep + rShelf)
    ..lineTo(x + w, y + h - rOuter)
    ..quadraticBezierTo(x + w, y + h, x + w - rOuter, y + h)
    ..lineTo(x + rOuter, y + h)
    ..quadraticBezierTo(x, y + h, x, y + h - rOuter)
    ..close();
}

Path _buildFrontPocketPath(Rect rect) {
  final x = rect.left;
  final y = rect.top;
  final w = rect.width;
  final h = rect.height;
  final rOuter = math.min(24.0, w * 0.052);
  final rLip = math.min(16.0, w * 0.036);
  final yLow = h * 0.425;
  final yHigh = h * 0.320;
  final p0 = w * 0.44;
  final p1 = w * 0.55;

  return Path()
    ..moveTo(x, y + yLow + rLip)
    ..quadraticBezierTo(x, y + yLow, x + rLip, y + yLow)
    ..lineTo(x + p0, y + yLow)
    ..cubicTo(
      x + p0 + (p1 - p0) * 0.46,
      y + yLow,
      x + p1 - (p1 - p0) * 0.46,
      y + yHigh,
      x + p1,
      y + yHigh,
    )
    ..lineTo(x + w - rLip, y + yHigh)
    ..quadraticBezierTo(x + w, y + yHigh, x + w, y + yHigh + rLip)
    ..lineTo(x + w, y + h - rOuter)
    ..quadraticBezierTo(x + w, y + h, x + w - rOuter, y + h)
    ..lineTo(x + rOuter, y + h)
    ..quadraticBezierTo(x, y + h, x, y + h - rOuter)
    ..close();
}

Path _buildPocketLipBandPath(Rect rect, double bandDepth) {
  final x = rect.left;
  final y = rect.top;
  final w = rect.width;
  final h = rect.height;
  final yLow = y + h * 0.425 - 4.0;
  final yHigh = y + h * 0.320 - 4.0;
  final p0 = x + w * 0.44;
  final p1 = x + w * 0.55;

  return Path()
    ..moveTo(x - 14, yLow)
    ..lineTo(p0, yLow)
    ..cubicTo(
      p0 + (p1 - p0) * 0.46,
      yLow,
      p1 - (p1 - p0) * 0.46,
      yHigh,
      p1,
      yHigh,
    )
    ..lineTo(x + w + 14, yHigh)
    ..lineTo(x + w + 14, yHigh + bandDepth)
    ..lineTo(p1, yHigh + bandDepth)
    ..cubicTo(
      p1 - (p1 - p0) * 0.46,
      yHigh + bandDepth,
      p0 + (p1 - p0) * 0.46,
      yLow + bandDepth,
      p0,
      yLow + bandDepth,
    )
    ..lineTo(x - 14, yLow + bandDepth)
    ..close();
}

Path _buildElasticPaperPath(
  Size size, {
  double cornerRadius = 16,
  double bend = 0,
}) {
  final w = size.width;
  final h = size.height;
  final r = math.min(cornerRadius, math.min(w, h) * 0.18);

  return Path()
    ..moveTo(0, r)
    ..quadraticBezierTo(0, 0, r, 0)
    ..quadraticBezierTo(w * 0.5, -bend, w - r, 0)
    ..quadraticBezierTo(w, 0, w, r)
    ..quadraticBezierTo(w + bend * 0.24, h * 0.44, w, h - r)
    ..quadraticBezierTo(w, h, w - r, h)
    ..lineTo(r, h)
    ..quadraticBezierTo(0, h, 0, h - r)
    ..quadraticBezierTo(-bend * 0.24, h * 0.44, 0, r)
    ..close();
}

ColorFilter _saturationColorFilter(double s) {
  const rw = 0.2126;
  const gw = 0.7152;
  const bw = 0.0722;
  final inv = 1.0 - s;
  final r = inv * rw;
  final g = inv * gw;
  final b = inv * bw;
  return ColorFilter.matrix(<double>[
    r + s, g, b, 0, 0,
    r, g + s, b, 0, 0,
    r, g, b + s, 0, 0,
    0, 0, 0, 1, 0,
  ]);
}

// MARK: - Single Hero Frosted Folder Metrics

@visibleForTesting
typedef HeroFolderMetrics = ({
  double folderWidth,
  double folderHeight,
  double sideOverflow,
  double topHeadroom,
  double canvasWidth,
  double canvasHeight,
});

@visibleForTesting
HeroFolderMetrics debugComputeHeroFolderMetrics(double viewportWidth) {
  final maxFolderW = math.min(
    (viewportWidth - 52.0) / 1.50,
    viewportWidth - 52.0 - 192.0,
  );
  final folderW = maxFolderW.clamp(300.0, 540.0).roundToDouble();
  final folderH = (folderW * 0.59).roundToDouble();
  final sideOverflow = (folderW * 0.25).roundToDouble().clamp(96.0, 140.0);
  final topHeadroom = (folderH * 0.50).roundToDouble().clamp(120.0, 164.0);
  const bottomShadowPad = 20.0;
  return (
    folderWidth: folderW,
    folderHeight: folderH,
    sideOverflow: sideOverflow,
    topHeadroom: topHeadroom,
    canvasWidth: folderW + sideOverflow * 2,
    canvasHeight: topHeadroom + folderH + bottomShadowPad,
  );
}

@visibleForTesting
List<List<Offset>> debugComputeFannedCardCorners({
  required List<Profile> profiles,
  required double viewportWidth,
  double fanProgress = 1.0,
  int? hoveredSlotIndex,
}) {
  final metrics = debugComputeHeroFolderMetrics(viewportWidth);
  final fRect = Rect.fromLTWH(
    metrics.sideOverflow,
    metrics.topHeadroom,
    metrics.folderWidth,
    metrics.folderHeight,
  );
  final sheetSize = _HeroFrostedFolderPainter.sheetSizeFor(fRect);
  final items = [
    for (var i = 0; i < profiles.length; i++)
      _FolderProfileCardItem(
        profile: profiles[i],
        title: profiles[i].realLabel,
        rightTag: '',
        leftSubline: '',
        progressFraction: null,
        isActive: i == profiles.length - 1,
        isFront: i == profiles.length - 1,
        tone: _ProfileCardTone.of(
          index: i,
          accent: const Color(0xFF6C5CE7),
          isDark: false,
          isActive: i == profiles.length - 1,
        ),
      ),
  ];
  final hoverPulls = List<double>.generate(
    items.length,
    (i) => hoveredSlotIndex == i ? 1.0 : 0.0,
  );
  final poses = _HeroFrostedFolderPainter.computePoses(
    cards: items,
    fRect: fRect,
    fanProgress: fanProgress,
    hoverPulls: hoverPulls,
    draggedProfileId: null,
    poppedProfileId: null,
    dragPullOffset: Offset.zero,
  );
  final localCorners = <Offset>[
    Offset.zero,
    Offset(sheetSize.width, 0),
    Offset(sheetSize.width, sheetSize.height),
    Offset(0, sheetSize.height),
  ];
  return [
    for (final pose in poses)
      [
        for (final corner in localCorners)
          _HeroFrostedFolderPainter.forwardTransformPoint(
            corner,
            pose: pose,
            sheetSize: sheetSize,
            fRect: fRect,
          ),
      ],
  ];
}

// MARK: - Single Hero Frosted Folder Widget

class _HeroFrostedFolder extends StatefulWidget {
  final String folderTitle;
  final String folderSubtitle;
  final String activeBadgeLabel;
  final _ProfileCardTone frontTone;
  final bool hasActiveProfile;
  final bool isFanPinned;
  final int? poppedProfileId;
  final double folderWidth;
  final double folderHeight;
  final double sideOverflow;
  final double topHeadroom;
  final double bottomShadowPad;
  final bool isDark;
  final bool isPlain;
  final List<_FolderProfileCardItem> cards;
  final ValueChanged<Profile> onSingleTapCard;
  final ValueChanged<Profile> onDoubleTapCard;
  final VoidCallback onToggleFan;
  final VoidCallback onTapAddSquircle;

  const _HeroFrostedFolder({
    required this.folderTitle,
    required this.folderSubtitle,
    required this.activeBadgeLabel,
    required this.frontTone,
    required this.hasActiveProfile,
    required this.isFanPinned,
    required this.poppedProfileId,
    required this.folderWidth,
    required this.folderHeight,
    required this.sideOverflow,
    required this.topHeadroom,
    required this.bottomShadowPad,
    required this.isDark,
    required this.isPlain,
    required this.cards,
    required this.onSingleTapCard,
    required this.onDoubleTapCard,
    required this.onToggleFan,
    required this.onTapAddSquircle,
  });

  @override
  State<_HeroFrostedFolder> createState() => _HeroFrostedFolderState();
}

class _HeroFrostedFolderState extends State<_HeroFrostedFolder>
    with TickerProviderStateMixin {
  bool _isHoveringFolder = false;
  bool _isHoveringAdd = false;
  bool _isOverPocket = false;
  int? _hoveredProfileId;
  int? _draggedProfileId;
  Offset _dragPullOffset = Offset.zero;
  Offset? _lastPointerPos;
  Offset? _lastTapDownPos;
  int? _lastTapDownProfileId;
  Offset? _lastDoubleTapDownPos;

  late final AnimationController _fanController;
  late final List<AnimationController> _pullControllers;
  late final Listenable _mergedAnimations;

  bool get _isFanned =>
      (_isHoveringFolder || _isHoveringAdd || widget.isFanPinned) &&
      widget.cards.length > 1;

  Rect get _folderRect => Rect.fromLTWH(
    widget.sideOverflow,
    widget.topHeadroom,
    widget.folderWidth,
    widget.folderHeight,
  );

  Size get _sheetSize => _HeroFrostedFolderPainter.sheetSizeFor(_folderRect);

  @override
  void initState() {
    super.initState();
    _fanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: _isFanned ? 1.0 : 0.0,
    );
    _pullControllers = List<AnimationController>.generate(
      5,
      (_) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 230),
      ),
    );
    _mergedAnimations = Listenable.merge(<Listenable>[
      _fanController,
      ..._pullControllers,
    ]);
  }

  @override
  void didUpdateWidget(covariant _HeroFrostedFolder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncFanAnimation();
    if (_lastPointerPos != null && oldWidget.cards != widget.cards) {
      _evaluateHoverAt(_lastPointerPos!, notify: false);
    }
    _syncPullAnimations();
  }

  @override
  void dispose() {
    _fanController.dispose();
    for (final controller in _pullControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _syncFanAnimation() {
    final target = _isFanned ? 1.0 : 0.0;
    if ((_fanController.value - target).abs() > 0.001) {
      _fanController.animateTo(
        target,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _syncPullAnimations() {
    for (var i = 0; i < _pullControllers.length; i++) {
      final isSlotHovered =
          i < widget.cards.length &&
          widget.cards[i].profile.id == _hoveredProfileId;
      final target = isSlotHovered ? 1.0 : 0.0;
      if ((_pullControllers[i].value - target).abs() > 0.001) {
        _pullControllers[i].animateTo(
          target,
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  List<double> _targetPullsFor(int? hoveredId) {
    return List<double>.generate(5, (i) {
      if (hoveredId == null || i >= widget.cards.length) {
        return 0.0;
      }
      return widget.cards[i].profile.id == hoveredId ? 1.0 : 0.0;
    });
  }

  List<double> get _currentPullValues =>
      _pullControllers.map((c) => c.value).toList(growable: false);

  _FolderProfileCardItem? _hitCard(
    Offset pt, {
    required bool assumeFanned,
    required int? hoveredId,
  }) {
    return _HeroFrostedFolderPainter.hitTestCard(
      canvasPt: pt,
      cards: widget.cards,
      fRect: _folderRect,
      fanProgress: assumeFanned ? 1.0 : 0.0,
      hoverPulls: _targetPullsFor(hoveredId),
      draggedProfileId: _draggedProfileId,
      poppedProfileId: widget.poppedProfileId,
      dragPullOffset: _dragPullOffset,
    );
  }

  void _evaluateHoverAt(Offset pt, {bool notify = true}) {
    _lastPointerPos = pt;
    final fRect = _folderRect;
    final canvasW = widget.folderWidth + widget.sideOverflow * 2;
    final pocketContains = _buildFrontPocketPath(fRect).contains(pt);
    final backContains = _buildBackPlatePath(fRect).contains(pt);

    final bool nextHoveringFolder;
    if (_isHoveringFolder) {
      final fannedEnvelope = Rect.fromLTWH(
        math.max(0.0, fRect.left - widget.sideOverflow * 0.90),
        math.max(0.0, fRect.top - widget.topHeadroom * 0.92),
        math.min(canvasW, fRect.width + widget.sideOverflow * 1.80),
        fRect.height + widget.topHeadroom * 0.92,
      );
      final hitWhileFanned = _hitCard(
        pt,
        assumeFanned: widget.cards.length > 1,
        hoveredId: _hoveredProfileId,
      );
      nextHoveringFolder =
          hitWhileFanned != null ||
          pocketContains ||
          backContains ||
          fannedEnvelope.contains(pt);
    } else {
      final hitResting = _hitCard(
        pt,
        assumeFanned: widget.isFanPinned && widget.cards.length > 1,
        hoveredId: _hoveredProfileId,
      );
      nextHoveringFolder = hitResting != null || pocketContains || backContains;
    }

    final effectiveFanned =
        (nextHoveringFolder || _isHoveringAdd || widget.isFanPinned) &&
        widget.cards.length > 1;
    final nextCard = _hitCard(
      pt,
      assumeFanned: effectiveFanned,
      hoveredId: _hoveredProfileId,
    );
    final nextHoveredId = nextCard?.profile.id;

    final changed =
        nextHoveringFolder != _isHoveringFolder ||
        nextHoveredId != _hoveredProfileId ||
        pocketContains != _isOverPocket;

    if (!changed) {
      return;
    }

    void apply() {
      _isHoveringFolder = nextHoveringFolder;
      _hoveredProfileId = nextHoveredId;
      _isOverPocket = pocketContains;
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
    _syncFanAnimation();
    _syncPullAnimations();
  }

  void _handlePointerExit() {
    _lastPointerPos = null;
    if (_isHoveringFolder || _hoveredProfileId != null || _isOverPocket) {
      setState(() {
        _isHoveringFolder = false;
        _hoveredProfileId = null;
        _isOverPocket = false;
      });
      _syncFanAnimation();
      _syncPullAnimations();
    }
  }

  void _handleTapDown(TapDownDetails details) {
    _lastTapDownPos = details.localPosition;
    final hit = _hitCard(
      details.localPosition,
      assumeFanned: _isFanned,
      hoveredId: _hoveredProfileId,
    );
    _lastTapDownProfileId = hit?.profile.id;
  }

  void _handleSingleTap() {
    final pt = _lastTapDownPos;
    if (pt == null) {
      return;
    }
    final hit = _hitCard(
      pt,
      assumeFanned: _isFanned,
      hoveredId: _hoveredProfileId,
    );
    if (hit != null) {
      widget.onSingleTapCard(hit.profile);
    } else if (_buildFrontPocketPath(_folderRect).contains(pt)) {
      widget.onToggleFan();
    }
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _lastDoubleTapDownPos = details.localPosition;
  }

  void _handleDoubleTap() {
    final pt = _lastDoubleTapDownPos ?? _lastTapDownPos;
    if (pt == null) {
      return;
    }
    final hit = _hitCard(
      pt,
      assumeFanned: _isFanned,
      hoveredId: _hoveredProfileId,
    );
    if (hit == null) {
      return;
    }
    if (_lastTapDownProfileId != null &&
        _lastTapDownProfileId != hit.profile.id) {
      widget.onSingleTapCard(hit.profile);
      return;
    }
    widget.onDoubleTapCard(hit.profile);
  }

  void _handlePanStart(DragStartDetails details) {
    final hit = _hitCard(
      details.localPosition,
      assumeFanned: _isFanned,
      hoveredId: _hoveredProfileId,
    );
    if (hit != null) {
      setState(() {
        _draggedProfileId = hit.profile.id;
        _hoveredProfileId = hit.profile.id;
      });
      _syncPullAnimations();
    }
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (_draggedProfileId == null) {
      return;
    }
    setState(() {
      _dragPullOffset = Offset(
        (_dragPullOffset.dx + details.delta.dx * 0.5).clamp(-52.0, 52.0),
        (_dragPullOffset.dy + details.delta.dy * 0.6).clamp(-58.0, 22.0),
      );
    });
  }

  void _handlePanEnd() {
    final dragId = _draggedProfileId;
    if (dragId == null) {
      return;
    }
    final pulledUp = _dragPullOffset.dy < -26.0;
    Profile? target;
    for (final c in widget.cards) {
      if (c.profile.id == dragId) {
        target = c.profile;
        break;
      }
    }
    setState(() {
      _draggedProfileId = null;
      _dragPullOffset = Offset.zero;
    });
    if (pulledUp && target != null) {
      widget.onSingleTapCard(target);
    }
  }

  void _handlePanCancel() {
    if (_draggedProfileId != null || _dragPullOffset != Offset.zero) {
      setState(() {
        _draggedProfileId = null;
        _dragPullOffset = Offset.zero;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canvasW = widget.folderWidth + widget.sideOverflow * 2;
    final canvasH =
        widget.topHeadroom + widget.folderHeight + widget.bottomShadowPad;
    final fRect = _folderRect;
    final sheetSize = _sheetSize;

    return SizedBox(
      width: canvasW,
      height: canvasH,
      child: AnimatedBuilder(
        animation: _mergedAnimations,
        builder: (context, _) {
          final poses = _HeroFrostedFolderPainter.computePoses(
            cards: widget.cards,
            fRect: fRect,
            fanProgress: _fanController.value,
            hoverPulls: _currentPullValues,
            draggedProfileId: _draggedProfileId,
            poppedProfileId: widget.poppedProfileId,
            dragPullOffset: _dragPullOffset,
          );

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Unified pixel-accurate hover, click, double-click & drag layer
              MouseRegion(
                cursor: (_hoveredProfileId != null || _isOverPocket)
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                onHover: (event) => _evaluateHoverAt(event.localPosition),
                onExit: (_) => _handlePointerExit(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: _handleTapDown,
                  onTap: _handleSingleTap,
                  onDoubleTapDown: _handleDoubleTapDown,
                  onDoubleTap: _handleDoubleTap,
                  onPanStart: _handlePanStart,
                  onPanUpdate: _handlePanUpdate,
                  onPanEnd: (_) => _handlePanEnd(),
                  onPanCancel: _handlePanCancel,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CustomPaint(
                        size: Size(canvasW, canvasH),
                        painter: _HeroFrostedFolderPainter(
                          folderWidth: widget.folderWidth,
                          folderHeight: widget.folderHeight,
                          sideOverflow: widget.sideOverflow,
                          topHeadroom: widget.topHeadroom,
                          isDark: widget.isDark,
                          isPlain: widget.isPlain,
                          frontTone: widget.frontTone,
                          poses: poses,
                          sheetSize: sheetSize,
                        ),
                      ),
                      // Transparent semantic anchors at each card's guaranteed exposed point
                      for (final pose in poses)
                        Positioned(
                          left: pose.exposedAnchor.dx - 8,
                          top: pose.exposedAnchor.dy - 8,
                          width: 16,
                          height: 16,
                          child: ColoredBox(
                            key: ValueKey('profile-card-${pose.card.profile.id}'),
                            color: Colors.transparent,
                          ),
                        ),
                      // Non-interactive pocket visual labels
                      Positioned(
                        left: widget.sideOverflow,
                        top: widget.topHeadroom,
                        width: widget.folderWidth,
                        height: widget.folderHeight,
                        child: IgnorePointer(
                          child: _buildPocketStaticLabels(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Interactive '+' squircle button strictly inside its 40x40 bottom-right box
              Positioned(
                left: widget.sideOverflow + widget.folderWidth - 24 - 40,
                top: widget.topHeadroom + widget.folderHeight - 20 - 40,
                width: 40,
                height: 40,
                child: _buildAddSquircleButton(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPocketStaticLabels() {
    final isDark = widget.isDark;
    return Stack(
      children: [
        Positioned(
          top: widget.folderHeight * 0.365,
          right: 18,
          child: widget.hasActiveProfile
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10.5,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0D0E14).withValues(alpha: 0.48)
                        : Colors.white.withValues(alpha: 0.84),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(
                        alpha: isDark ? 0.26 : 0.94,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF28C840),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0xA628C840),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.activeBadgeLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.95)
                              : const Color(0xFF18181D).withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Positioned(
          left: 24,
          right: 76,
          bottom: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.folderTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: isDark
                      ? const Color(0xFFF6F7FA)
                      : const Color(0xFF1C1C20),
                ),
              ),
              const SizedBox(height: 4.5),
              Text(
                widget.folderSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.55,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.68)
                      : const Color(0xFF3C3E4A).withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAddSquircleButton() {
    final isDark = widget.isDark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _isHoveringAdd = true);
        _syncFanAnimation();
      },
      onExit: (_) {
        setState(() => _isHoveringAdd = false);
        _syncFanAnimation();
      },
      child: GestureDetector(
        onTap: widget.onTapAddSquircle,
        child: AnimatedScale(
          scale: _isHoveringAdd ? 1.05 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11.5),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0xFF343646), Color(0xFF1C1D26)]
                    : const [Color(0xFF2B2B32), Color(0xFF17171B)],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.24),
                width: 0.9,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark ? 0.54 : 0.25,
                  ),
                  blurRadius: _isHoveringAdd ? 10 : 6.5,
                  offset: Offset(0, _isHoveringAdd ? 4.5 : 3),
                ),
              ],
            ),
            child: const Center(
              child: Icon(
                QuanXIcons.plus,
                size: 16,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// MARK: - Unified Partitioned-Blur Painter for Hero Frosted Folder

class _HeroCardPose {
  final _FolderProfileCardItem card;
  final int depthFromFront;
  final double pivotX;
  final double pivotY;
  final double angleRad;
  final double skewX;
  final double scaleX;
  final double scaleY;
  final double liftY;
  final double bend;
  final double opacity;
  final double hoverPull;
  final Offset exposedAnchor;

  const _HeroCardPose({
    required this.card,
    required this.depthFromFront,
    required this.pivotX,
    required this.pivotY,
    required this.angleRad,
    required this.skewX,
    required this.scaleX,
    required this.scaleY,
    required this.liftY,
    required this.bend,
    required this.opacity,
    required this.hoverPull,
    required this.exposedAnchor,
  });
}

class _HeroFrostedFolderPainter extends CustomPainter {
  final double folderWidth;
  final double folderHeight;
  final double sideOverflow;
  final double topHeadroom;
  final bool isDark;
  final bool isPlain;
  final _ProfileCardTone frontTone;
  final List<_HeroCardPose> poses;
  final Size sheetSize;

  const _HeroFrostedFolderPainter({
    required this.folderWidth,
    required this.folderHeight,
    required this.sideOverflow,
    required this.topHeadroom,
    required this.isDark,
    required this.isPlain,
    required this.frontTone,
    required this.poses,
    required this.sheetSize,
  });

  static Size sheetSizeFor(Rect fRect) {
    return Size(
      (fRect.width * 0.81).roundToDouble(),
      (fRect.height * 0.78).roundToDouble(),
    );
  }

  static Offset forwardTransformPoint(
    Offset localPt, {
    required _HeroCardPose pose,
    required Size sheetSize,
    required Rect fRect,
  }) {
    final restingTopDelta = -(fRect.height * 0.855 - 24.0);
    final x1 = localPt.dx - sheetSize.width * 0.5;
    final y1 = localPt.dy + restingTopDelta + pose.liftY;
    final x2 = x1 * pose.scaleX;
    final y2 = y1 * pose.scaleY;
    final x3 = x2 + pose.skewX * y2;
    final y3 = y2;
    final cosA = math.cos(pose.angleRad);
    final sinA = math.sin(pose.angleRad);
    final x4 = x3 * cosA - y3 * sinA;
    final y4 = x3 * sinA + y3 * cosA;
    return Offset(x4 + pose.pivotX, y4 + pose.pivotY);
  }

  static Offset inverseTransformPoint(
    Offset canvasPt, {
    required _HeroCardPose pose,
    required Size sheetSize,
    required Rect fRect,
  }) {
    final restingTopDelta = -(fRect.height * 0.855 - 24.0);
    final dx = canvasPt.dx - pose.pivotX;
    final dy = canvasPt.dy - pose.pivotY;
    final cosA = math.cos(pose.angleRad);
    final sinA = math.sin(pose.angleRad);
    final x3 = dx * cosA + dy * sinA;
    final y3 = -dx * sinA + dy * cosA;
    final x2 = x3 - pose.skewX * y3;
    final y2 = y3;
    final safeSX = pose.scaleX.abs() > 1e-4 ? pose.scaleX : 1.0;
    final safeSY = pose.scaleY.abs() > 1e-4 ? pose.scaleY : 1.0;
    final x1 = x2 / safeSX;
    final y1 = y2 / safeSY;
    return Offset(
      x1 + sheetSize.width * 0.5,
      y1 - (restingTopDelta + pose.liftY),
    );
  }

  static _FolderProfileCardItem? hitTestCard({
    required Offset canvasPt,
    required List<_FolderProfileCardItem> cards,
    required Rect fRect,
    required double fanProgress,
    required List<double> hoverPulls,
    required int? draggedProfileId,
    required int? poppedProfileId,
    required Offset dragPullOffset,
  }) {
    if (cards.isEmpty) {
      return null;
    }
    if (canvasPt.dy > fRect.bottom ||
        _buildFrontPocketPath(fRect).contains(canvasPt)) {
      return null;
    }
    final sheetSize = sheetSizeFor(fRect);
    final poses = computePoses(
      cards: cards,
      fRect: fRect,
      fanProgress: fanProgress,
      hoverPulls: hoverPulls,
      draggedProfileId: draggedProfileId,
      poppedProfileId: poppedProfileId,
      dragPullOffset: dragPullOffset,
    );

    for (var i = poses.length - 1; i >= 0; i--) {
      final pose = poses[i];
      final localPt = inverseTransformPoint(
        canvasPt,
        pose: pose,
        sheetSize: sheetSize,
        fRect: fRect,
      );
      if (localPt.dx < -2 ||
          localPt.dx > sheetSize.width + 2 ||
          localPt.dy < -pose.bend - 2 ||
          localPt.dy > sheetSize.height + 2) {
        continue;
      }
      final paperPath = _buildElasticPaperPath(
        sheetSize,
        cornerRadius: 16,
        bend: pose.bend,
      );
      if (paperPath.contains(localPt)) {
        return pose.card;
      }
    }
    return null;
  }

  static List<_HeroCardPose> computePoses({
    required List<_FolderProfileCardItem> cards,
    required Rect fRect,
    required double fanProgress,
    required List<double> hoverPulls,
    required int? draggedProfileId,
    required int? poppedProfileId,
    required Offset dragPullOffset,
  }) {
    final count = cards.length;
    if (count == 0) {
      return const [];
    }
    final sheetSize = sheetSizeFor(fRect);
    final fp = fanProgress.clamp(0.0, 1.08);
    final basePivotY = fRect.bottom - 24.0;

    return List<_HeroCardPose>.generate(count, (slotIdx) {
      final c = cards[slotIdx];
      final depth = (count - 1) - slotIdx;
      final pull = slotIdx < hoverPulls.length
          ? math.max(0.0, hoverPulls[slotIdx])
          : 0.0;
      final isDragged = draggedProfileId == c.profile.id;
      final isPopped = poppedProfileId == c.profile.id;

      // Smooth neighbor parting when an adjacent card is hovered/drawn
      var leftNudgeWeight = 0.0;
      var rightNudgeWeight = 0.0;
      final limit = math.min(count, hoverPulls.length);
      for (var otherIdx = 0; otherIdx < limit; otherIdx++) {
        if (otherIdx == slotIdx) {
          continue;
        }
        final otherPull = math.max(0.0, hoverPulls[otherIdx]);
        if (otherIdx > slotIdx) {
          leftNudgeWeight += otherPull;
        } else {
          rightNudgeWeight += otherPull;
        }
      }
      final netPartDir = rightNudgeWeight - leftNudgeWeight;
      final totalNeighborPull = math.min(1.0, leftNudgeWeight + rightNudgeWeight);

      final restScale = math.max(0.84, 1.0 - depth * 0.045);
      final restStepY = count <= 2 ? 36.0 : (count == 3 ? 31.0 : 25.0);
      final restLiftY = -depth * restStepY;

      final double fanAngleDeg;
      final double fanShiftX;
      final double fanLiftY;
      final double fanSkewX;
      if (count == 1) {
        fanAngleDeg = 0;
        fanShiftX = 0;
        fanLiftY = -12;
        fanSkewX = 0;
      } else if (count == 2) {
        fanAngleDeg = slotIdx == 0 ? -9.0 : 5.5;
        fanShiftX = slotIdx == 0 ? -fRect.width * 0.115 : fRect.width * 0.060;
        fanLiftY = slotIdx == 0 ? -46.0 : -14.0;
        fanSkewX = slotIdx == 0 ? -0.036 : 0.026;
      } else {
        final frac = slotIdx / (count - 1);
        fanAngleDeg = -13.5 + frac * 21.5;
        fanShiftX = (-0.152 + frac * 0.252) * fRect.width;
        final archLift = -60.0 + (1.0 - (frac - 0.35).abs()) * -6.0;
        fanLiftY = slotIdx == count - 1 ? -10.0 : archLift + slotIdx * 3.0;
        fanSkewX = -0.045 + frac * 0.078;
      }

      final partShiftX = netPartDir * 6.0 * (0.35 + 0.65 * fp);
      final partAngleDeg = netPartDir * 1.5 * fp;
      final partDipY = totalNeighborPull * 5.0;

      final angleDeg = fanAngleDeg * fp + partAngleDeg;
      final shiftX = fanShiftX * fp + partShiftX;
      final baseLiftY = restLiftY + (fanLiftY - restLiftY) * fp + partDipY;
      final skew = fanSkewX * fp;
      final baseBend = (count > 1 ? 2.4 : 1.4) * fp;

      // Tactile card-draw slide outward strictly along this card's own axis
      final hoverDrawY = (depth == 0 ? -28.0 : -40.0) * pull;
      final hoverExtraBend = 3.4 * pull;

      final dragX = isDragged ? dragPullOffset.dx : 0.0;
      final dragY = isDragged ? dragPullOffset.dy : 0.0;
      final dragAngleDeg = isDragged ? dragPullOffset.dx * 0.10 : 0.0;
      final dragBend = isDragged
          ? math.min(3.6, dragPullOffset.dy.abs() * 0.07)
          : 0.0;
      final poppedLift = isPopped ? -54.0 : 0.0;

      final scaleX = restScale + (0.985 - restScale) * fp + 0.032 * pull;
      final scaleY = 1.0 + 0.032 * pull;

      final pivotX = fRect.center.dx + shiftX + dragX;

      final tempPose = _HeroCardPose(
        card: c,
        depthFromFront: depth,
        pivotX: pivotX,
        pivotY: basePivotY,
        angleRad: (angleDeg + dragAngleDeg) * math.pi / 180.0,
        skewX: skew,
        scaleX: scaleX,
        scaleY: scaleY,
        liftY: baseLiftY + hoverDrawY + dragY + poppedLift,
        bend: baseBend + hoverExtraBend + dragBend,
        opacity: isPopped ? 0.18 : 1.0,
        hoverPull: pull,
        exposedAnchor: Offset.zero,
      );

      final localAnchor = depth == 0
          ? Offset(sheetSize.width * 0.48, 28.0)
          : Offset(sheetSize.width * 0.18, 12.0);
      final exposedAnchor = forwardTransformPoint(
        localAnchor,
        pose: tempPose,
        sheetSize: sheetSize,
        fRect: fRect,
      );

      return _HeroCardPose(
        card: c,
        depthFromFront: depth,
        pivotX: pivotX,
        pivotY: basePivotY,
        angleRad: tempPose.angleRad,
        skewX: skew,
        scaleX: scaleX,
        scaleY: scaleY,
        liftY: tempPose.liftY,
        bend: tempPose.bend,
        opacity: tempPose.opacity,
        hoverPull: pull,
        exposedAnchor: exposedAnchor,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fRect = Rect.fromLTWH(
      sideOverflow,
      topHeadroom,
      folderWidth,
      folderHeight,
    );

    // LAYER 1 — Back Folder Plate
    final backPath = _buildBackPlatePath(fRect);
    canvas.drawPath(
      backPath.shift(const Offset(0, 16)),
      Paint()
        ..color = frontTone.accent.withValues(alpha: isDark ? 0.24 : 0.13)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
    );
    canvas.drawPath(
      backPath.shift(const Offset(0, 10)),
      Paint()
        ..color = isDark
            ? Colors.black.withValues(alpha: 0.62)
            : const Color(0xFF1C2038).withValues(alpha: 0.115)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawPath(
      backPath.shift(const Offset(0, 3)),
      Paint()
        ..color = isDark
            ? Colors.black.withValues(alpha: 0.36)
            : const Color(0xFF1C2038).withValues(alpha: 0.055)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    canvas.save();
    canvas.clipPath(backPath);
    canvas.drawRect(
      fRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [frontTone.backPlateTop, frontTone.backPlateBottom],
        ).createShader(fRect),
    );
    canvas.drawRect(
      fRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.centerRight,
          stops: const [0.0, 0.26, 0.52],
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.22 : 0.54),
            Colors.white.withValues(alpha: isDark ? 0.06 : 0.16),
            Colors.transparent,
          ],
        ).createShader(fRect),
    );
    canvas.drawRect(
      fRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: isDark ? 0.34 : 0.05),
          ],
        ).createShader(fRect),
    );
    canvas.restore();

    canvas.drawPath(
      backPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.40, 0.78],
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.46 : 0.88),
            Colors.white.withValues(alpha: isDark ? 0.12 : 0.32),
            Colors.transparent,
          ],
        ).createShader(fRect),
    );

    // LAYER 2 — Crisp Exposed Real Profile Cards
    canvas.save();
    final bottomClip = Path()
      ..addRect(
        Rect.fromLTRB(
          -size.width,
          -size.height,
          size.width * 2,
          fRect.bottom - 24,
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(fRect.left, fRect.bottom - 48, fRect.width, 48),
          const Radius.circular(24),
        ),
      );
    canvas.clipPath(bottomClip);
    _drawProfileCards(canvas, fRect, drawText: true);
    canvas.restore();

    // LAYER 3 — Partitioned Zoned Frosted Glass Pocket
    final pocketPath = _buildFrontPocketPath(fRect);
    canvas.save();
    canvas.clipPath(pocketPath);

    canvas.drawRect(
      fRect,
      Paint()
        ..color = frontTone.backPlateBottom.withValues(
          alpha: isDark ? 0.70 : 0.56,
        ),
    );

    // ZONE A — Deep Pocket Body (large-radius Gaussian blur)
    canvas.saveLayer(
      fRect.inflate(48),
      Paint()
        ..colorFilter = _saturationColorFilter(isDark ? 1.38 : 1.28)
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: 28,
          sigmaY: 28,
          tileMode: ui.TileMode.clamp,
        ),
    );
    _drawProfileCards(canvas, fRect, drawText: false);
    canvas.restore();

    final topVeil = isDark
        ? const Color(0xFF1C1A24).withValues(alpha: 0.36)
        : Colors.white.withValues(alpha: 0.40);
    final midVeil = isDark
        ? (isPlain ? const Color(0xFF0D0D12) : const Color(0xFF161620))
              .withValues(alpha: isPlain ? 0.68 : 0.66)
        : Colors.white.withValues(alpha: 0.68);
    final bottomVeil = isDark
        ? (isPlain ? const Color(0xFF09090D) : const Color(0xFF12121A))
              .withValues(alpha: isPlain ? 0.88 : 0.86)
        : const Color(0xFFFBFAFD).withValues(alpha: 0.88);

    canvas.drawRect(
      fRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.44, 1.0],
          colors: [topVeil, midVeil, bottomVeil],
        ).createShader(
          Rect.fromLTRB(
            fRect.left,
            fRect.top + fRect.height * 0.30,
            fRect.right,
            fRect.bottom,
          ),
        ),
    );

    // ZONE B — Contour-following Pocket Lip (light blur masked with dstIn ribbon)
    final lipBandPath = _buildPocketLipBandPath(fRect, 34);
    canvas.saveLayer(fRect, Paint());
    canvas.saveLayer(
      fRect.inflate(16),
      Paint()
        ..colorFilter = _saturationColorFilter(1.14)
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: 4.5,
          sigmaY: 4.5,
          tileMode: ui.TileMode.clamp,
        ),
    );
    _drawProfileCards(canvas, fRect, drawText: false);
    canvas.restore();
    canvas.drawRect(
      fRect,
      Paint()
        ..color = isDark
            ? const Color(0xFF191722).withValues(alpha: 0.24)
            : Colors.white.withValues(alpha: 0.25),
    );
    canvas.saveLayer(
      fRect.inflate(24),
      Paint()..blendMode = BlendMode.dstIn,
    );
    canvas.drawPath(
      lipBandPath,
      Paint()
        ..color = Colors.white
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );
    canvas.restore();
    canvas.restore();

    // Subtle top-down glass sheen
    canvas.drawRect(
      fRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.42, 1.0],
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.11 : 0.36),
            Colors.transparent,
            Colors.black.withValues(alpha: isDark ? 0.18 : 0.025),
          ],
        ).createShader(
          Rect.fromLTRB(
            fRect.left,
            fRect.top + fRect.height * 0.30,
            fRect.right,
            fRect.bottom,
          ),
        ),
    );
    canvas.restore();

    // Crisp 1.3px Directional Specular Rim Highlight
    canvas.drawPath(
      pocketPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: isDark
              ? const [0.0, 0.38, 0.72, 1.0]
              : const [0.0, 0.36, 0.72, 1.0],
          colors: isDark
              ? [
                  Colors.white.withValues(alpha: 0.76),
                  Colors.white.withValues(alpha: 0.36),
                  Colors.white.withValues(alpha: 0.16),
                  Colors.white.withValues(alpha: 0.30),
                ]
              : [
                  Colors.white.withValues(alpha: 0.98),
                  Colors.white.withValues(alpha: 0.86),
                  Colors.white.withValues(alpha: 0.60),
                  Colors.white.withValues(alpha: 0.90),
                ],
        ).createShader(
          Rect.fromLTRB(
            fRect.left,
            fRect.top + fRect.height * 0.30,
            fRect.right,
            fRect.bottom,
          ),
        ),
    );

    canvas.drawPath(
      pocketPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF0F172A).withValues(alpha: 0.07),
    );
  }

  void _drawProfileCards(
    Canvas canvas,
    Rect fRect, {
    required bool drawText,
  }) {
    final w = sheetSize.width;
    final h = sheetSize.height;
    final restingTopDelta = -(fRect.height * 0.855 - 24.0);

    for (final pose in poses) {
      final c = pose.card;
      final t = c.tone;
      final pull = pose.hoverPull.clamp(0.0, 1.0);
      final paperPath = _buildElasticPaperPath(
        sheetSize,
        cornerRadius: 16,
        bend: pose.bend,
      );

      final needsOpacity = pose.opacity < 0.99;
      if (needsOpacity) {
        canvas.saveLayer(
          null,
          Paint()..color = Colors.white.withValues(alpha: pose.opacity),
        );
      } else {
        canvas.save();
      }

      canvas.translate(pose.pivotX, pose.pivotY);
      canvas.rotate(pose.angleRad);
      canvas.transform(
        Float64List.fromList(<double>[
          1, 0, 0, 0,
          pose.skewX, 1, 0, 0,
          0, 0, 1, 0,
          0, 0, 0, 1,
        ]),
      );
      canvas.scale(pose.scaleX, pose.scaleY);
      canvas.translate(-w * 0.5, restingTopDelta + pose.liftY);

      if (drawText) {
        canvas.drawPath(
          paperPath.shift(Offset(0, 3.0 + 5.0 * pull)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.18 + 0.16 * pull)
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              7.0 + 9.0 * pull,
            ),
        );
      }

      canvas.save();
      canvas.clipPath(paperPath);

      final rect = Offset.zero & sheetSize;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [t.surfaceTop, t.surfaceBottom],
          ).createShader(rect),
      );

      final softBloom = Rect.fromLTWH(w * 0.26, h * 0.34, w * 0.86, h * 0.82);
      canvas.drawOval(
        softBloom,
        Paint()
          ..shader = RadialGradient(
            colors: [
              t.glowAccent.withValues(alpha: 0.62 + 0.14 * pull),
              Colors.transparent,
            ],
          ).createShader(softBloom),
      );

      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0.0, 0.44, 1.0],
            colors: [
              Colors.white.withValues(
                alpha: (pose.bend > 0.2 ? 0.18 : 0.11) + 0.12 * pull,
              ),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.10),
            ],
          ).createShader(rect),
      );

      if (drawText) {
        var titleStartX = 17.0;
        if (c.isActive) {
          canvas.drawCircle(
            const Offset(20.5, 17.0),
            3.5,
            Paint()..color = const Color(0xFF39E568),
          );
          titleStartX = 30.0;
        }

        final titlePainter = TextPainter(
          text: TextSpan(
            text: c.title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: w * 0.52);
        titlePainter.paint(
          canvas,
          Offset(titleStartX, 17.0 - titlePainter.height * 0.5),
        );

        final tagPainter = TextPainter(
          text: TextSpan(
            text: c.rightTag,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: w * 0.44);
        tagPainter.paint(
          canvas,
          Offset(w - 17.0 - tagPainter.width, 17.0 - tagPainter.height * 0.5),
        );

        // Front card left-aligned metadata + slim progress bar above left pocket cutout
        if (pose.depthFromFront == 0) {
          final subPainter = TextPainter(
            text: TextSpan(
              text: c.leftSubline,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.84),
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout(maxWidth: w * 0.54);
          subPainter.paint(
            canvas,
            Offset(17.0, 42.0 - subPainter.height * 0.5),
          );

          if (c.progressFraction != null) {
            final barW = w * 0.44;
            const barY = 56.0;
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(17.0, barY, barW, 4),
                const Radius.circular(2),
              ),
              Paint()..color = Colors.white.withValues(alpha: 0.24),
            );
            final fillW = math.max(
              6.0,
              barW * c.progressFraction!.clamp(0.0, 1.0),
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(17.0, barY, fillW, 4),
                const Radius.circular(2),
              ),
              Paint()..color = Colors.white.withValues(alpha: 0.92),
            );
          }
        }
      }

      canvas.restore();

      canvas.drawPath(
        paperPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.95 + 0.65 * pull
          ..color = Colors.white.withValues(alpha: 0.30 + 0.54 * pull),
      );

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _HeroFrostedFolderPainter oldDelegate) {
    return oldDelegate.poses != poses ||
        oldDelegate.isDark != isDark ||
        oldDelegate.isPlain != isPlain ||
        oldDelegate.folderWidth != folderWidth ||
        oldDelegate.folderHeight != folderHeight ||
        oldDelegate.frontTone.accent != frontTone.accent;
  }
}

// MARK: - Pop-Out Expanded Profile Detail & Direct Inline Edit Card

class _PopoutExpandedProfileCard extends StatefulWidget {
  final Profile profile;
  final _ProfileCardData data;
  final _ProfileCardTone tone;
  final bool isDraft;
  final bool isDark;
  final bool isPlain;
  final VoidCallback onClose;
  final VoidCallback onSetCurrent;
  final VoidCallback onUpdateNow;
  final VoidCallback onOpenFullEditor;
  final VoidCallback onPreview;
  final VoidCallback onCopyLink;
  final VoidCallback onExportFile;
  final VoidCallback onOpenOverwrite;
  final VoidCallback onDelete;
  final Future<void> Function(
    String name,
    String url,
    bool autoUpdate,
    Duration duration,
  )
  onSave;
  final VoidCallback? onImportFile;

  const _PopoutExpandedProfileCard({
    required this.profile,
    required this.data,
    required this.tone,
    required this.isDraft,
    required this.isDark,
    required this.isPlain,
    required this.onClose,
    required this.onSetCurrent,
    required this.onUpdateNow,
    required this.onOpenFullEditor,
    required this.onPreview,
    required this.onCopyLink,
    required this.onExportFile,
    required this.onOpenOverwrite,
    required this.onDelete,
    required this.onSave,
    this.onImportFile,
  });

  @override
  State<_PopoutExpandedProfileCard> createState() =>
      _PopoutExpandedProfileCardState();
}

class _PopoutExpandedProfileCardState
    extends State<_PopoutExpandedProfileCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late bool _autoUpdate;
  late Duration _duration;
  late bool _showUrl;
  bool _saving = false;

  static const _intervalOptions = <Duration>[
    Duration(hours: 6),
    Duration(hours: 12),
    Duration(hours: 24),
    Duration(hours: 48),
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.label);
    _urlController = TextEditingController(text: widget.profile.url);
    _autoUpdate = widget.profile.autoUpdate;
    _duration = widget.profile.autoUpdateDuration;
    _showUrl = widget.isDraft;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final l10n = context.appLocalizations;
    final name = _nameController.text.trim();
    final url = _urlController.text.trim();
    if (_saving) {
      return;
    }
    if (widget.isDraft && url.isEmpty) {
      globalState.showNotifier(l10n.profileUrlRequired);
      return;
    }
    if (!widget.isDraft && name.isEmpty) {
      return;
    }
    setState(() => _saving = true);
    await widget.onSave(name, url, _autoUpdate, _duration);
    if (mounted) {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final quanX = context.quanX;
    final isDark = widget.isDark;
    final isPlain = widget.isPlain;
    final tone = widget.tone;
    final isUrl = widget.isDraft || widget.profile.type == ProfileType.url;
    final options = <Duration>[
      ..._intervalOptions,
      if (!_intervalOptions.contains(_duration)) _duration,
    ];
    final radius = BorderRadius.circular(24);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.65 : 0.22),
            blurRadius: 42,
            offset: const Offset(0, 22),
          ),
          BoxShadow(
            color: tone.accent.withValues(alpha: isDark ? 0.22 : 0.14),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? (isPlain
                          ? const [Color(0xFF14151E), Color(0xFF0C0D12)]
                          : const [Color(0xFF1F2230), Color(0xFF151722)])
                    : [
                        Colors.white.withValues(alpha: 0.96),
                        const Color(0xFFFBFBFF).withValues(alpha: 0.98),
                      ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: isDark ? 0.20 : 0.96),
                width: 1.2,
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildChromaticHeader(context, l10n),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!widget.isDraft) ...[
                          _buildTelemetrySection(context, l10n, quanX, isDark),
                          const SizedBox(height: 14),
                          Divider(
                            height: 1,
                            thickness: 0.6,
                            color: quanX.separator,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Text(
                          widget.isDraft
                              ? l10n.addProfile
                              : l10n.profileEditTitle,
                          style: context.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: quanX.textSecondary,
                          ),
                        ),
                        if (widget.isDraft) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.profileDraftHint,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: quanX.textTertiary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: _EditField(
                                label: l10n.name,
                                child: TextField(
                                  controller: _nameController,
                                  style: context.textTheme.bodySmall,
                                  decoration: _inputDecoration(context),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: isUrl
                                  ? _buildUrlField(context, l10n, quanX)
                                  : _buildLocalFileField(context, l10n, quanX),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildFooterRow(
                          context,
                          l10n,
                          quanX,
                          isUrl,
                          options,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChromaticHeader(BuildContext context, AppLocalizations l10n) {
    final tone = widget.tone;
    final data = widget.data;
    final isUrl = widget.isDraft || widget.profile.type == ProfileType.url;
    final titleText = _nameController.text.trim().isEmpty
        ? (widget.isDraft ? l10n.addProfile : widget.profile.realLabel)
        : _nameController.text.trim();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tone.surfaceTop, tone.surfaceBottom],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HeaderWhitePill(
                      label: widget.isDraft
                          ? l10n.profileNew
                          : (isUrl
                                ? l10n.profileSubscription
                                : l10n.profileLocalFile),
                    ),
                    if (!widget.isDraft) ...[
                      _HeaderWhitePill(
                        label: data.active
                            ? l10n.profileActive
                            : l10n.profileInactive,
                        dotColor: data.active ? const Color(0xFF39E568) : null,
                      ),
                      LastUpdateTimeText(
                        lastUpdateDate: widget.profile.lastUpdateDate,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!widget.isDraft) ...[
                if (!data.active) ...[
                  Material(
                    color: Colors.white.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      onTap: widget.onSetCurrent,
                      borderRadius: BorderRadius.circular(999),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              QuanXIcons.check,
                              size: 12,
                              color: Color(0xFF18181D),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.profileSetCurrent,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF18181D),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (isUrl)
                  Consumer(
                    builder: (context, ref, _) {
                      final updating = ref.watch(
                        isUpdatingProvider(widget.profile.updatingKey),
                      );
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            onTap: updating ? null : widget.onUpdateNow,
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (updating)
                                    const SizedBox(
                                      width: 11,
                                      height: 11,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                        color: Colors.white,
                                      ),
                                    )
                                  else
                                    const Icon(
                                      QuanXIcons.refreshCw,
                                      size: 11.5,
                                      color: Colors.white,
                                    ),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.profileUpdateNow,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                CommonPopupBox(
                  targetBuilder: (open) {
                    return _HeaderCircleButton(
                      icon: QuanXIcons.ellipsisVertical,
                      onTap: () => open(offset: const Offset(0, 12)),
                    );
                  },
                  popup: CommonPopupMenu(
                    minWidth: 170,
                    items: [
                      PopupMenuItemData(
                        icon: QuanXIcons.eye,
                        label: l10n.preview,
                        onPressed: widget.onPreview,
                      ),
                      PopupMenuItemData(
                        icon: QuanXIcons.puzzle,
                        label: l10n.override,
                        onPressed: widget.onOpenOverwrite,
                      ),
                      if (isUrl)
                        PopupMenuItemData(
                          icon: QuanXIcons.copy,
                          label: l10n.copyLink,
                          onPressed: widget.onCopyLink,
                        ),
                      PopupMenuItemData(
                        icon: QuanXIcons.copy,
                        label: l10n.exportFile,
                        onPressed: widget.onExportFile,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
              ],
              _HeaderCircleButton(
                icon: QuanXIcons.x,
                darkFill: true,
                onTap: widget.onClose,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  titleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (!widget.isDraft && data.nodeCount != null)
                Text(
                  l10n.profileNodeCountValue(data.nodeCount!),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.86),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetrySection(
    BuildContext context,
    AppLocalizations l10n,
    QuanXColors quanX,
    bool isDark,
  ) {
    final data = widget.data;
    final tone = widget.tone;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!data.isUrl)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: tone.accent.withValues(alpha: isDark ? 0.11 : 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: tone.accent.withValues(alpha: 0.18),
                width: 0.7,
              ),
            ),
            child: Row(
              children: [
                DashboardIconTile(
                  icon: QuanXIcons.fileText,
                  color: tone.accent,
                  size: 34,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.profileLocalYaml,
                        style: context.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${l10n.profileNodeCountValue(data.nodeCount ?? 0)} · ${widget.profile.lastUpdateDate?.getLastUpdateTimeDesc(context) ?? l10n.unknown}',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: quanX.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (data.hasTraffic)
          _UsageOverview(
            used: data.used,
            total: data.total,
            usedPercent: data.usedPercent,
            remainingPercent: data.remainingPercent,
            expireDate: data.expireDate,
            daysLeft: data.daysLeft,
            lastUpdateDate: widget.profile.lastUpdateDate,
            accent: tone.accent,
            accentEnd: tone.surfaceBottom,
            l10n: l10n,
          )
        else
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: quanX.surfaceElevated.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: quanX.separator),
            ),
            child: Row(
              children: [
                Icon(QuanXIcons.info, size: 14, color: quanX.textTertiary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.profileNoTrafficInfo,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: quanX.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: QuanXIcons.globe,
                color: tone.accent,
                label: l10n.profileNodeCount,
                value: data.nodeCount?.toString() ?? '—',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatTile(
                icon: QuanXIcons.locate,
                color: DashboardPalette.green,
                label: l10n.profileCurrentNode,
                value: data.currentNode ?? '—',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatTile(
                icon: QuanXIcons.list,
                color: DashboardPalette.blue,
                label: l10n.profileStrategyGroup,
                value: data.group?.name ?? '—',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatTile(
                icon: QuanXIcons.clock,
                color: DashboardPalette.orange,
                label: l10n.profileAutoUpdate,
                value: data.autoUpdateText,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUrlField(
    BuildContext context,
    AppLocalizations l10n,
    QuanXColors quanX,
  ) {
    final masked = !widget.isDraft && !_showUrl;
    return _EditField(
      label: l10n.profileSubscriptionUrl,
      child: Row(
        children: [
          Expanded(
            child: masked
                ? GestureDetector(
                    onTap: () => setState(() => _showUrl = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: quanX.surfaceElevated.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: quanX.separator),
                      ),
                      child: Text(
                        _maskUrl(_urlController.text),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          fontFamily: 'JetBrainsMono',
                          color: quanX.textSecondary,
                        ),
                      ),
                    ),
                  )
                : TextField(
                    controller: _urlController,
                    style: context.textTheme.bodySmall?.copyWith(
                      fontFamily: 'JetBrainsMono',
                    ),
                    decoration: _inputDecoration(context),
                  ),
          ),
          if (!widget.isDraft) ...[
            const SizedBox(width: 4),
            _IconAction(
              icon: masked ? QuanXIcons.eyeOff : QuanXIcons.eye,
              tooltip: masked ? l10n.profileShowLink : l10n.profileHideLink,
              onPressed: () => setState(() => _showUrl = !_showUrl),
            ),
          ],
          const SizedBox(width: 4),
          _MiniButton(
            label: l10n.copy,
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: _urlController.text),
              );
              if (context.mounted) {
                context.showNotifier(l10n.copySuccess);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLocalFileField(
    BuildContext context,
    AppLocalizations l10n,
    QuanXColors quanX,
  ) {
    return _EditField(
      label: l10n.profileLocalFile,
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: quanX.surfaceElevated.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: quanX.separator),
              ),
              child: Text(
                widget.profile.realLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodySmall?.copyWith(
                  color: quanX.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _MiniButton(
            label: l10n.profileOpenEditor,
            onPressed: widget.onOpenFullEditor,
          ),
        ],
      ),
    );
  }

  Widget _buildFooterRow(
    BuildContext context,
    AppLocalizations l10n,
    QuanXColors quanX,
    bool isUrl,
    List<Duration> options,
  ) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isUrl) ...[
              Text(
                l10n.profileAutoUpdate,
                style: context.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: quanX.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Switch.adaptive(
                value: _autoUpdate,
                onChanged: (value) => setState(() => _autoUpdate = value),
              ),
              const SizedBox(width: 4),
              DropdownButton<Duration>(
                value: _duration,
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(10),
                style: context.textTheme.bodySmall?.copyWith(
                  color: quanX.textPrimary,
                ),
                items: [
                  for (final duration in options)
                    DropdownMenuItem(
                      value: duration,
                      child: Text(_intervalLabel(l10n, duration)),
                    ),
                ],
                onChanged: _autoUpdate
                    ? (value) {
                        if (value == null) return;
                        setState(() => _duration = value);
                      }
                    : null,
              ),
            ],
            if (widget.isDraft && widget.onImportFile != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: _saving ? null : widget.onImportFile,
                icon: const Icon(QuanXIcons.fileText, size: 14),
                label: Text(l10n.profileImportFile),
              ),
            ] else if (!widget.isDraft) ...[
              const SizedBox(width: 6),
              _TextAction(
                icon: QuanXIcons.puzzle,
                label: l10n.override,
                onPressed: widget.onOpenOverwrite,
                quanX: quanX,
              ),
              _TextAction(
                icon: QuanXIcons.trash2,
                label: l10n.delete,
                onPressed: widget.onDelete,
                danger: true,
                quanX: quanX,
              ),
            ],
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: _saving ? null : widget.onClose,
              child: Text(l10n.cancel),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: _saving ? null : _handleSave,
              style: FilledButton.styleFrom(
                backgroundColor: widget.tone.accent,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.isDraft
                          ? l10n.addProfile
                          : l10n.profileSaveChanges,
                    ),
            ),
          ],
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(BuildContext context) {
    final quanX = context.quanX;
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: quanX.surfaceElevated.withValues(alpha: 0.78),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: quanX.separator),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: quanX.separator),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: widget.tone.accent.withValues(alpha: 0.65),
        ),
      ),
    );
  }

  String _intervalLabel(AppLocalizations l10n, Duration duration) {
    if (duration.inHours >= 1) {
      return l10n.profileEveryHours(duration.inHours);
    }
    return l10n.profileEveryMinutes(duration.inMinutes);
  }
}

class _HeaderWhitePill extends StatelessWidget {
  final String label;
  final Color? dotColor;

  const _HeaderWhitePill({required this.label, this.dotColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  final IconData icon;
  final bool darkFill;
  final VoidCallback onTap;

  const _HeaderCircleButton({
    required this.icon,
    required this.onTap,
    this.darkFill = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: darkFill
          ? Colors.black.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.20),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 13, color: Colors.white),
        ),
      ),
    );
  }
}

// MARK: - Profile Data Model & Shared Telemetry Primitives

class _ProfileCardData {
  final bool active;
  final bool isUrl;
  final bool hasTraffic;
  final int used;
  final int total;
  final double usedPercent;
  final double remainingPercent;
  final DateTime? expireDate;
  final int? daysLeft;
  final int? nodeCount;
  final Group? group;
  final String? currentNode;
  final String autoUpdateText;

  const _ProfileCardData({
    required this.active,
    required this.isUrl,
    required this.hasTraffic,
    required this.used,
    required this.total,
    required this.usedPercent,
    required this.remainingPercent,
    required this.expireDate,
    required this.daysLeft,
    required this.nodeCount,
    required this.group,
    required this.currentNode,
    required this.autoUpdateText,
  });

  factory _ProfileCardData.from({
    required Profile profile,
    required bool active,
    required List<Group> groups,
    required AppLocalizations l10n,
  }) {
    final isUrl = profile.type == ProfileType.url;
    final info = profile.subscriptionInfo;
    final total = info?.total ?? 0;
    final used = (info?.upload ?? 0) + (info?.download ?? 0);
    final hasTraffic = total > 0;
    final usedPercent = hasTraffic
        ? (used / total * 100).clamp(0.0, 100.0).toDouble()
        : 0.0;
    final expire = info?.expire ?? 0;
    final expireDate = expire > 0
        ? DateTime.fromMillisecondsSinceEpoch(expire * 1000)
        : null;
    final daysLeft = expireDate == null
        ? null
        : math.max(0, expireDate.difference(DateTime.now()).inDays);
    final nodeCount = active ? _countNodes(groups) : null;
    final group = active
        ? _currentGroup(groups, profile.currentGroupName)
        : null;
    return _ProfileCardData(
      active: active,
      isUrl: isUrl,
      hasTraffic: hasTraffic,
      used: used,
      total: total,
      usedPercent: usedPercent,
      remainingPercent: hasTraffic ? 100 - usedPercent : 0,
      expireDate: expireDate,
      daysLeft: daysLeft,
      nodeCount: nodeCount,
      group: group,
      currentNode: group?.now,
      autoUpdateText: _autoUpdateText(profile, l10n),
    );
  }
}

class _UsageOverview extends StatelessWidget {
  final int used;
  final int total;
  final double usedPercent;
  final double remainingPercent;
  final DateTime? expireDate;
  final int? daysLeft;
  final DateTime? lastUpdateDate;
  final Color accent;
  final Color accentEnd;
  final AppLocalizations l10n;

  const _UsageOverview({
    required this.used,
    required this.total,
    required this.usedPercent,
    required this.remainingPercent,
    required this.expireDate,
    required this.daysLeft,
    required this.lastUpdateDate,
    required this.accent,
    required this.accentEnd,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.11 : 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accent.withValues(alpha: 0.18),
          width: 0.7,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${used.traffic.show} / ${total.traffic.show}',
                style: context.textTheme.bodyMedium?.copyWith(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${l10n.profileRemainingTraffic} ${remainingPercent.toStringAsFixed(1)}% · ${l10n.profileUsedPercent(usedPercent.toStringAsFixed(1))}',
                style: context.textTheme.labelSmall?.copyWith(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 6,
              color: accent.withValues(alpha: 0.16),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (usedPercent / 100).clamp(0.02, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      colors: [accent, accentEnd],
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _MetaItem(
                label: l10n.profileExpire,
                value: Text(
                  expireDate == null
                      ? l10n.infiniteTime
                      : _formatDate(expireDate!),
                  style: context.textTheme.bodySmall?.copyWith(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w600,
                    color: quanX.textPrimary,
                  ),
                ),
                quanX: quanX,
              ),
              _MetaItem(
                label: l10n.profileRemainingDays,
                value: Text(
                  expireDate == null
                      ? l10n.infiniteTime
                      : l10n.profileDaysCount(daysLeft ?? 0),
                  style: context.textTheme.bodySmall?.copyWith(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w600,
                    color: quanX.textPrimary,
                  ),
                ),
                quanX: quanX,
              ),
              _MetaItem(
                label: l10n.profileLastUpdate,
                value: LastUpdateTimeText(
                  lastUpdateDate: lastUpdateDate,
                  style: context.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: quanX.textPrimary,
                  ),
                ),
                quanX: quanX,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final String label;
  final Widget value;
  final QuanXColors quanX;

  const _MetaItem({
    required this.label,
    required this.value,
    required this.quanX,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: context.textTheme.labelSmall?.copyWith(
            color: quanX.textTertiary,
          ),
        ),
        const SizedBox(width: 4),
        value,
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.28)
            : const Color(0xFF0F172A).withValues(alpha: 0.042),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          DashboardIconTile(icon: icon, color: color, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    color: quanX.textTertiary,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool danger;
  final QuanXColors quanX;

  const _TextAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.quanX,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? quanX.danger : quanX.textTertiary;
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 13),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _MiniButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    return Material(
      color: DashboardPalette.surface(context),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: quanX.separator),
          ),
          child: Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: quanX.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _EditField extends StatelessWidget {
  final String label;
  final Widget child;

  const _EditField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: context.quanX.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;

  const _IconAction({required this.icon, this.tooltip, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: 15,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        foregroundColor: context.quanX.textTertiary,
      ),
    );
  }
}

class LastUpdateTimeText extends StatelessWidget {
  final DateTime? lastUpdateDate;
  final TextStyle? style;

  const LastUpdateTimeText({
    super.key,
    required this.lastUpdateDate,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    if (lastUpdateDate == null) {
      return Text('', style: style);
    }
    return TickBuilder(
      duration: const Duration(minutes: 1),
      builder: (context, _) {
        return Text(
          lastUpdateDate!.getLastUpdateTimeDesc(context),
          style: style,
        );
      },
    );
  }
}

String _maskUrl(String url) {
  final uri = Uri.tryParse(url);
  final scheme = (uri != null && uri.scheme.isNotEmpty)
      ? '${uri.scheme}://'
      : '';
  return '$scheme${'•' * 24}';
}

String _formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)}';
}

String _autoUpdateText(Profile profile, AppLocalizations l10n) {
  if (!profile.autoUpdate) {
    return l10n.profileOff;
  }
  final duration = profile.autoUpdateDuration;
  if (duration.inHours >= 1) {
    return l10n.profileEveryHours(duration.inHours);
  }
  return l10n.profileEveryMinutes(duration.inMinutes);
}

const _pseudoNodeNames = {
  'DIRECT',
  'REJECT',
  'GLOBAL',
  'PASS',
  'COMPATIBLE',
};

int _countNodes(List<Group> groups) {
  final groupNames = groups.map((group) => group.name).toSet();
  final names = <String>{};
  for (final group in groups) {
    for (final proxy in group.all) {
      final name = proxy.name;
      if (name.isEmpty || groupNames.contains(name)) {
        continue;
      }
      if (_pseudoNodeNames.contains(name.toUpperCase())) {
        continue;
      }
      names.add(name);
    }
  }
  return names.length;
}

Group? _currentGroup(List<Group> groups, String? name) {
  if (name != null && name.isNotEmpty) {
    final group = groups.getGroup(name);
    if (group != null) {
      return group;
    }
  }
  for (final group in groups) {
    if (group.type == GroupType.Selector && (group.now?.isNotEmpty ?? false)) {
      return group;
    }
  }
  return null;
}
