import 'dart:io';

import 'package:animations/animations.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/manager/window_manager.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/mcp.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/access.dart';
import 'package:quanclash/views/config/advanced.dart';
import 'package:quanclash/views/config/config.dart';
import 'package:quanclash/views/resources.dart';
import 'package:quanclash/views/settings/settings_modals.dart';
import 'package:quanclash/views/settings/settings_style.dart';
import 'package:quanclash/views/settings/settings_subpages.dart';
import 'package:quanclash/views/settings/spatial_color_picker.dart';
import 'package:quanclash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path/path.dart' show basename, dirname, join;

typedef SettingsSubpageOpener = SubpagePush;

class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key});

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<int> _subpageDepth = ValueNotifier(0);
  late final NavigatorObserver _navigatorObserver;

  @override
  void initState() {
    super.initState();
    _navigatorObserver = _SettingsNavigatorObserver(_subpageDepth);
  }

  @override
  void dispose() {
    _subpageDepth.dispose();
    super.dispose();
  }

  void _selectSubPage(SettingsSubPage page) {
    final navigator = _navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }
    ref.read(currentSettingsSubPageProvider.notifier).value = page;
  }

  Future<Object?> _openSubpage(String title, String? subtitle, Widget child) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) {
      return Future<Object?>.value();
    }
    return navigator.push<Object?>(_buildSubpageRoute(title, subtitle, child));
  }

  Route<Object?> _buildSubpageRoute(
    String title,
    String? subtitle,
    Widget child,
  ) {
    return PageRouteBuilder<Object?>(
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, animation, secondaryAnimation) {
        return SpatialCrystalCard(
          borderRadius: 22,
          child: _SettingsSubpage(
            title: title,
            subtitle: subtitle,
            push: _openSubpage,
            child: child,
          ),
        );
      },
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SharedAxisTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          transitionType: SharedAxisTransitionType.horizontal,
          fillColor: Colors.transparent,
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final currentSubPage = ref.watch(currentSettingsSubPageProvider);
    final shellShowsSidebar =
        system.isDesktop && ref.watch(isMaximizedProvider);

    return CommonScaffold(
      hideAppBar: true,
      title: l10n.settings,
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showInternalRail =
                !shellShowsSidebar && constraints.maxWidth >= 680;
            final showCompactPills =
                !shellShowsSidebar && constraints.maxWidth < 680;
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showCompactPills) ...[
                    _SettingsCompactNavBar(
                      current: currentSubPage,
                      onSelect: _selectSubPage,
                    ),
                    const SizedBox(height: 14),
                  ],
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showInternalRail) ...[
                          _SettingsInternalSidebar(
                            current: currentSubPage,
                            onSelect: _selectSubPage,
                          ),
                          const SizedBox(width: 18),
                        ],
                        Expanded(child: _buildNavigator(context)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildNavigator(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _subpageDepth,
      builder: (context, depth, _) {
        return PopScope(
          canPop: depth == 0,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) {
              return;
            }
            final navigator = _navigatorKey.currentState;
            if (navigator != null && navigator.canPop()) {
              navigator.maybePop();
            }
          },
          child: Navigator(
            key: _navigatorKey,
            observers: [_navigatorObserver],
            onGenerateRoute: (settings) {
              return PageRouteBuilder(
                settings: settings,
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
                pageBuilder: (context, animation, secondaryAnimation) {
                  return _SettingsMainContent(onOpenSubpage: _openSubpage);
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _SettingsMainContent extends ConsumerWidget {
  final SettingsSubpageOpener onOpenSubpage;

  const _SettingsMainContent({required this.onOpenSubpage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currentSettingsSubPageProvider);
    final l10n = context.appLocalizations;
    final (title, subtitle) = switch (current) {
      SettingsSubPage.appearance => (
        l10n.settingsSubAppearance,
        l10n.settingsAccentColorDesc,
      ),
      SettingsSubPage.network => (
        l10n.settingsSubNetwork,
        l10n.webRtcProtectionDesc,
      ),
      SettingsSubPage.core => (l10n.settingsSubCore, l10n.dnsSafetyModeDesc),
      SettingsSubPage.sync => (
        l10n.settingsSubSync,
        l10n.backupAndRestoreDesc,
      ),
      SettingsSubPage.about => (l10n.settingsSubAbout, l10n.settingsAboutApp),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.35,
                  color: SettingsPalette.text1(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: SettingsPalette.text3(context),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(
              key: ValueKey(current),
              child: switch (current) {
                SettingsSubPage.appearance => _AppearanceSettingsPage(
                  onOpenSubpage: onOpenSubpage,
                ),
                SettingsSubPage.network => _NetworkSettingsPage(
                  onOpenSubpage: onOpenSubpage,
                ),
                SettingsSubPage.core => _CoreDnsSettingsPage(
                  onOpenSubpage: onOpenSubpage,
                ),
                SettingsSubPage.sync => const _SyncSettingsPage(),
                SettingsSubPage.about => const _AboutSettingsPage(),
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Left macOS-style Settings sub-menu panel shown when the main window is not
/// maximized (so the outer left sidebar is collapsed into the top bar).
class _SettingsInternalSidebar extends StatelessWidget {
  final SettingsSubPage current;
  final ValueChanged<SettingsSubPage> onSelect;

  const _SettingsInternalSidebar({
    required this.current,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final accent = SettingsPalette.accent(context);
    final items = <(SettingsSubPage, String)>[
      (SettingsSubPage.appearance, l10n.settingsSubAppearance),
      (SettingsSubPage.network, l10n.settingsSubNetwork),
      (SettingsSubPage.core, l10n.settingsSubCore),
      (SettingsSubPage.sync, l10n.settingsSubSync),
      (SettingsSubPage.about, l10n.settingsSubAbout),
    ];

    return SizedBox(
      width: 200,
      child: SpatialCrystalCard(
        borderRadius: 20,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 8, 12),
                child: Row(
                  children: [
                    const AppIcon(size: 24),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        l10n.settings,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: SettingsPalette.text1(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: SettingsPalette.borderColor(context), height: 1),
              const SizedBox(height: 10),
              for (final (page, label) in items) ...[
                _SettingsSidebarNavTile(
                  key: ValueKey('settings-nav-${page.name}'),
                  label: label,
                  selected: current == page,
                  accent: accent,
                  onTap: () => onSelect(page),
                ),
                const SizedBox(height: 3),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSidebarNavTile extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _SettingsSidebarNavTile({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accent.withValues(alpha: 0.11) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        hoverColor: SettingsPalette.hover(context),
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? accent : SettingsPalette.text2(context),
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.45),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsCompactNavBar extends StatelessWidget {
  final SettingsSubPage current;
  final ValueChanged<SettingsSubPage> onSelect;

  const _SettingsCompactNavBar({
    required this.current,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final items = <(SettingsSubPage, String)>[
      (SettingsSubPage.appearance, l10n.settingsSubAppearance),
      (SettingsSubPage.network, l10n.settingsSubNetwork),
      (SettingsSubPage.core, l10n.settingsSubCore),
      (SettingsSubPage.sync, l10n.settingsSubSync),
      (SettingsSubPage.about, l10n.settingsSubAbout),
    ];
    final accent = SettingsPalette.accent(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (page, label) in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Material(
                color: current == page
                    ? accent.withValues(alpha: 0.14)
                    : SettingsPalette.surface(context),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: ValueKey('settings-nav-${page.name}'),
                  onTap: () => onSelect(page),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: current == page
                            ? accent.withValues(alpha: 0.35)
                            : SettingsPalette.borderColor(context),
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: current == page
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: current == page
                            ? accent
                            : SettingsPalette.text2(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SettingsNavigatorObserver extends NavigatorObserver {
  final ValueNotifier<int> depth;

  _SettingsNavigatorObserver(this.depth);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) {
      depth.value++;
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null && depth.value > 0) {
      depth.value--;
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null && depth.value > 0) {
      depth.value--;
    }
  }
}

class _SettingsSubpage extends StatefulWidget {
  final String title;
  final String? subtitle;
  final SubpagePush push;
  final Widget child;

  const _SettingsSubpage({
    required this.title,
    this.subtitle,
    required this.push,
    required this.child,
  });

  @override
  State<_SettingsSubpage> createState() => _SettingsSubpageState();
}

class _SettingsSubpageState extends State<_SettingsSubpage> {
  final ValueNotifier<List<Widget>> _actions = ValueNotifier(const []);

  @override
  void dispose() {
    _actions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SubpageScope(
      push: widget.push,
      setActions: (actions) {
        if (!mounted) {
          return;
        }
        _actions.value = List<Widget>.unmodifiable(actions);
      },
      child: Column(
        children: [
          SettingsSubpageHeader(
            title: widget.title,
            subtitle: widget.subtitle,
            actions: _actions,
            onBack: () {
              Navigator.of(context).maybePop();
            },
          ),
          Expanded(child: SettingsSubpageTheme(child: widget.child)),
        ],
      ),
    );
  }
}

enum _VisualAppearanceMode { light, dark, oled }

/// 1. 外观与空间 (macOS 3-Card Visual Preview + 3D Glass Accent Orbs + Custom Picker + 3D Depth)
class _AppearanceSettingsPage extends ConsumerStatefulWidget {
  final SettingsSubpageOpener onOpenSubpage;

  const _AppearanceSettingsPage({required this.onOpenSubpage});

  @override
  ConsumerState<_AppearanceSettingsPage> createState() =>
      _AppearanceSettingsPageState();
}

class _AppearanceSettingsPageState
    extends ConsumerState<_AppearanceSettingsPage> {
  double _parallaxX = 0;
  double _parallaxY = 0;

  _VisualAppearanceMode _resolvedMode(
    BuildContext context,
    ThemeProps themeProps,
  ) {
    if (themeProps.pureBlack && themeProps.themeMode != ThemeMode.light) {
      return _VisualAppearanceMode.oled;
    }
    if (themeProps.themeMode == ThemeMode.light) {
      return _VisualAppearanceMode.light;
    }
    if (themeProps.themeMode == ThemeMode.dark) {
      return _VisualAppearanceMode.dark;
    }
    return Theme.brightnessOf(context) == Brightness.dark
        ? _VisualAppearanceMode.dark
        : _VisualAppearanceMode.light;
  }

  void _applyVisualMode(_VisualAppearanceMode mode) {
    ref.read(themeSettingProvider.notifier).update((state) {
      return switch (mode) {
        _VisualAppearanceMode.light => state.copyWith(
          themeMode: ThemeMode.light,
          pureBlack: false,
        ),
        _VisualAppearanceMode.dark => state.copyWith(
          themeMode: ThemeMode.dark,
          pureBlack: false,
        ),
        _VisualAppearanceMode.oled => state.copyWith(
          themeMode: ThemeMode.dark,
          pureBlack: true,
        ),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final themeProps = ref.watch(themeSettingProvider);
    final setting = ref.watch(appSettingProvider);
    final locale = setting.locale;
    final languageLabel = locale == null
        ? l10n.defaultText
        : Intl.message(locale);
    final selectedColor = themeProps.primaryColor ?? defaultPrimaryColor;
    final isCustomColor = !kMacOsAccentPresets.contains(selectedColor);
    final activeVisualMode = _resolvedMode(context, themeProps);
    final accent = SettingsPalette.accent(context);
    final spatialDepth = themeProps.spatialDepth;

    void updateApp(AppSettingProps Function(AppSettingProps) builder) {
      ref.read(appSettingProvider.notifier).update(builder);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return MouseRegion(
          onHover: (event) {
            if (!spatialDepth) {
              return;
            }
            final w = constraints.maxWidth.clamp(1.0, double.infinity);
            final h = constraints.maxHeight.clamp(1.0, double.infinity);
            final nx = (event.localPosition.dx / w) - 0.5;
            final ny = (event.localPosition.dy / h) - 0.5;
            setState(() {
              _parallaxX = nx * 0.045;
              _parallaxY = -ny * 0.032;
            });
          },
          onExit: (_) {
            if (_parallaxX != 0 || _parallaxY != 0) {
              setState(() {
                _parallaxX = 0;
                _parallaxY = 0;
              });
            }
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              // macOS 3-Card Spatial Theme Miniature Windows
              TweenAnimationBuilder<Offset>(
                tween: Tween<Offset>(
                  end: spatialDepth
                      ? Offset(_parallaxX, _parallaxY)
                      : Offset.zero,
                ),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                builder: (context, tilt, child) {
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..rotateY(tilt.dx)
                      ..rotateX(tilt.dy),
                    child: child,
                  );
                },
                child: Row(
                  children: [
                    Expanded(
                      child: _ThemeMiniWindowCard(
                        key: const ValueKey('theme-card-light'),
                        mode: _VisualAppearanceMode.light,
                        title: l10n.light,
                        selected:
                            activeVisualMode == _VisualAppearanceMode.light,
                        onTap: () =>
                            _applyVisualMode(_VisualAppearanceMode.light),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _ThemeMiniWindowCard(
                        key: const ValueKey('theme-card-dark'),
                        mode: _VisualAppearanceMode.dark,
                        title: l10n.dark,
                        selected:
                            activeVisualMode == _VisualAppearanceMode.dark,
                        onTap: () =>
                            _applyVisualMode(_VisualAppearanceMode.dark),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _ThemeMiniWindowCard(
                        key: const ValueKey('theme-card-oled'),
                        mode: _VisualAppearanceMode.oled,
                        title: l10n.settingsThemeOled,
                        selected:
                            activeVisualMode == _VisualAppearanceMode.oled,
                        onTap: () =>
                            _applyVisualMode(_VisualAppearanceMode.oled),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Main Crystal Preference Panel (clean icon-free rows matching macOS)
              SpatialCrystalCard(
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Accent Color row: 5 3D Glass Spheres + 6th Rainbow Custom Picker Orb
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: SettingsPalette.borderColor(context),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.settingsAccentColor,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                                color: SettingsPalette.text1(context),
                              ),
                            ),
                          ),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final colorValue in kMacOsAccentPresets)
                                SpatialAccentOrb(
                                  key: ValueKey('accent-orb-$colorValue'),
                                  color: Color(colorValue),
                                  selected: selectedColor == colorValue,
                                  onTap: () {
                                    ref
                                        .read(themeSettingProvider.notifier)
                                        .update(
                                          (state) => state.copyWith(
                                            primaryColor: colorValue,
                                          ),
                                        );
                                  },
                                ),
                              CustomColorOrbButton(
                                key: const ValueKey('accent-orb-custom'),
                                currentColor: Color(selectedColor),
                                isCustomActive: isCustomColor,
                                onColorSelected: (colorValue) {
                                  ref
                                      .read(themeSettingProvider.notifier)
                                      .update(
                                        (state) => state.copyWith(
                                          primaryColor: colorValue,
                                        ),
                                      );
                                },
                                onResetDefault: () {
                                  ref
                                      .read(themeSettingProvider.notifier)
                                      .update(
                                        (state) => state.copyWith(
                                          primaryColor: defaultPrimaryColor,
                                        ),
                                      );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // 3D Spatial Depth toggle (aligned with macOS)
                    SettingsRow(
                      title: l10n.settingsSpatialDepth,
                      subtitle: l10n.settingsSpatialDepthDesc,
                      trailing: SettingsSwitch(
                        key: const ValueKey('settings-spatial-depth-switch'),
                        value: spatialDepth,
                        onChanged: (value) {
                          ref
                              .read(themeSettingProvider.notifier)
                              .update(
                                (state) => state.copyWith(spatialDepth: value),
                              );
                        },
                      ),
                    ),

                    // Text scale slider (clean, no icon)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: SettingsPalette.borderColor(context),
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                l10n.settingsTextScale,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: SettingsPalette.text1(context),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${(themeProps.textScale.scale * 100).round()}%',
                                style: TextStyle(
                                  fontFamily: 'JetBrainsMono',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                          SettingsSlider(
                            value: themeProps.textScale.scale,
                            onChanged: (value) {
                              ref
                                  .read(themeSettingProvider.notifier)
                                  .update(
                                    (state) => state.copyWith(
                                      textScale: TextScale(
                                        enable: true,
                                        scale: value,
                                      ),
                                    ),
                                  );
                            },
                          ),
                        ],
                      ),
                    ),

                    SettingsRow(
                      title: l10n.language,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SettingsValue(value: languageLabel),
                          const SizedBox(width: 6),
                          const SettingsChevron(),
                        ],
                      ),
                      onTap: () => showLanguageSettingsModal(context),
                    ),

                    if (system.isDesktop) ...[
                      SettingsRow(
                        title: l10n.autoLaunch,
                        subtitle: l10n.autoLaunchDesc,
                        trailing: SettingsSwitch(
                          value: setting.autoLaunch,
                          onChanged: (value) {
                            updateApp(
                              (state) => state.copyWith(autoLaunch: value),
                            );
                          },
                        ),
                      ),
                      SettingsRow(
                        title: l10n.silentLaunch,
                        subtitle: l10n.silentLaunchDesc,
                        trailing: SettingsSwitch(
                          value: setting.silentLaunch,
                          onChanged: (value) {
                            updateApp(
                              (state) => state.copyWith(silentLaunch: value),
                            );
                          },
                        ),
                      ),
                    ],
                    SettingsRow(
                      title: l10n.autoCheckUpdate,
                      subtitle: l10n.autoCheckUpdateDesc,
                      trailing: SettingsSwitch(
                        value: setting.autoCheckUpdate,
                        onChanged: (value) {
                          updateApp(
                            (state) => state.copyWith(autoCheckUpdate: value),
                          );
                        },
                      ),
                    ),
                    SettingsRow(
                      title: l10n.application,
                      subtitle: l10n.applicationDesc,
                      trailing: const SettingsChevron(),
                      showDivider: system.isDesktop,
                      onTap: () => widget.onOpenSubpage(
                        l10n.application,
                        l10n.applicationDesc,
                        const ApplicationSettingsPage(),
                      ),
                    ),
                    if (system.isDesktop)
                      SettingsRow(
                        title: l10n.hotkeyManagement,
                        subtitle: l10n.hotkeyManagementDesc,
                        trailing: const SettingsChevron(),
                        showDivider: false,
                        onTap: () => widget.onOpenSubpage(
                          l10n.hotkeyManagement,
                          l10n.hotkeyManagementDesc,
                          const HotkeySettingsPage(),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Miniature macOS-style desktop window sculpture for Light / Dark / OLED modes.
class _ThemeMiniWindowCard extends StatelessWidget {
  final _VisualAppearanceMode mode;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeMiniWindowCard({
    super.key,
    required this.mode,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SettingsPalette.accent(context);
    final bgColors = switch (mode) {
      _VisualAppearanceMode.light => [
        Colors.white,
        Color.alphaBlend(accent.withValues(alpha: 0.08), const Color(0xFFF6F6FC)),
      ],
      _VisualAppearanceMode.dark => const [
        Color(0xFF1E2230),
        Color(0xFF10121B),
      ],
      _VisualAppearanceMode.oled => const [
        Color(0xFF14151E),
        Colors.black,
      ],
    };
    final sideColor = switch (mode) {
      _VisualAppearanceMode.light => const Color(0xFFF6F6FC),
      _VisualAppearanceMode.dark => const Color(0xFF151722),
      _VisualAppearanceMode.oled => const Color(0xFF08090D),
    };
    final miniTile = mode == _VisualAppearanceMode.light
        ? Colors.white
        : Colors.white.withValues(alpha: 0.09);

    return SpatialCrystalCard(
      borderRadius: 20,
      selectedAccent: selected ? accent : null,
      hoverFloat: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 92,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.10),
                  width: 0.7,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.14),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  Container(
                    width: 42,
                    color: sideColor,
                    padding: const EdgeInsets.all(7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF5F57),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFEBC2E),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 7,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 22,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 17,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: bgColors,
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            height: 22,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              gradient: LinearGradient(
                                colors: [
                                  accent.withValues(alpha: 0.34),
                                  accent.withValues(alpha: 0.10),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Expanded(
                            child: Row(
                              children: [
                                for (var i = 0; i < 3; i++) ...[
                                  if (i != 0) const SizedBox(width: 5),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: miniTile,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: SettingsPalette.text1(context),
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? accent : Colors.transparent,
                    border: selected
                        ? null
                        : Border.all(
                            color: Colors.grey.withValues(alpha: 0.42),
                            width: 1.1,
                          ),
                  ),
                  child: selected
                      ? const Icon(
                          QuanXIcons.check,
                          size: 11,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. 网络与虚拟网卡 (Network & TUN + WebRTC Leak Prevention, clean icon-free rows)
class _NetworkSettingsPage extends ConsumerWidget {
  final SettingsSubpageOpener onOpenSubpage;

  const _NetworkSettingsPage({required this.onOpenSubpage});

  void _handleWebRtcModeChanged(
    WidgetRef ref,
    WebRtcProtectionMode mode,
  ) {
    ref
        .read(networkSettingProvider.notifier)
        .update((state) => state.copyWith(webRtcProtectionMode: mode));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.appLocalizations;
    final network = ref.watch(networkSettingProvider);
    final patch = ref.watch(patchClashConfigProvider);
    final riskApiUrl = ref.watch(
      appSettingProvider.select((state) => state.riskApiUrl),
    );
    final webRtcMode = network.webRtcProtectionMode;
    final webRtcStatus = switch (webRtcMode) {
      WebRtcProtectionMode.off => l10n.webRtcStatusOff,
      WebRtcProtectionMode.proxy => l10n.webRtcStatusProxy,
      WebRtcProtectionMode.block => l10n.webRtcStatusBlock,
    };

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        SpatialCrystalCard(
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsRow(
                title: l10n.outboundMode,
                subtitle: l10n.mode,
                trailing: SizedBox(
                  width: 248,
                  child: LiquidSlidingSegment<Mode>(
                    value: patch.mode,
                    expand: true,
                    height: 34,
                    items: [
                      for (final mode in Mode.values)
                        LiquidSegmentItem(
                          value: mode,
                          label: Intl.message(mode.name),
                        ),
                    ],
                    onChanged: (value) {
                      ref
                          .read(patchClashConfigProvider.notifier)
                          .update((state) => state.copyWith(mode: value));
                    },
                  ),
                ),
              ),
              SettingsRow(
                title: l10n.systemProxy,
                subtitle: '${l10n.port} ${patch.mixedPort}',
                trailing: SettingsSwitch(
                  value: network.systemProxy,
                  onChanged: (value) {
                    ref
                        .read(networkSettingProvider.notifier)
                        .update((state) => state.copyWith(systemProxy: value));
                  },
                ),
              ),
              SettingsRow(
                title: l10n.tun,
                subtitle: patch.tun.stack.name,
                trailing: SettingsSwitch(
                  value: patch.tun.enable,
                  onChanged: (value) {
                    ref
                        .read(patchClashConfigProvider.notifier)
                        .update((state) => state.copyWith.tun(enable: value));
                  },
                ),
              ),
              SettingsRow(
                title: l10n.stackMode,
                subtitle: patch.tun.stack.name,
                trailing: SizedBox(
                  width: 248,
                  child: LiquidSlidingSegment<TunStack>(
                    value: patch.tun.stack,
                    expand: true,
                    height: 34,
                    items: [
                      for (final stack in TunStack.values)
                        LiquidSegmentItem(value: stack, label: stack.name),
                    ],
                    onChanged: (value) {
                      ref
                          .read(patchClashConfigProvider.notifier)
                          .update((state) => state.copyWith.tun(stack: value));
                    },
                  ),
                ),
              ),
              SettingsRow(
                title: l10n.webRtcProtection,
                subtitle:
                    webRtcMode != WebRtcProtectionMode.off &&
                        system.isDesktop &&
                        !patch.tun.enable
                    ? '$webRtcStatus · ${l10n.webRtcNeedsTunHint}'
                    : webRtcStatus,
                trailing: SizedBox(
                  width: 268,
                  child: LiquidSlidingSegment<WebRtcProtectionMode>(
                    key: const ValueKey('settings-webrtc-segment'),
                    value: webRtcMode,
                    expand: true,
                    height: 34,
                    items: [
                      LiquidSegmentItem(
                        value: WebRtcProtectionMode.off,
                        label: l10n.webRtcModeOff,
                      ),
                      LiquidSegmentItem(
                        value: WebRtcProtectionMode.proxy,
                        label: l10n.webRtcModeProxy,
                      ),
                      LiquidSegmentItem(
                        value: WebRtcProtectionMode.block,
                        label: l10n.webRtcModeBlock,
                      ),
                    ],
                    onChanged: (value) => _handleWebRtcModeChanged(ref, value),
                  ),
                ),
              ),
              SettingsRow(
                title: l10n.autoSpeedTest,
                subtitle: l10n.autoSpeedTestDesc,
                trailing: SettingsSwitch(
                  value: network.autoSpeedTest,
                  onChanged: (value) {
                    ref
                        .read(networkSettingProvider.notifier)
                        .update(
                          (state) => state.copyWith(autoSpeedTest: value),
                        );
                  },
                ),
              ),
              SettingsRow(
                title: l10n.basicConfig,
                subtitle: l10n.basicConfigDesc,
                trailing: const SettingsChevron(),
                onTap: () {
                  onOpenSubpage(
                    l10n.basicConfig,
                    l10n.basicConfigDesc,
                    const ConfigView(),
                  );
                },
              ),
              SettingsRow(
                title: l10n.riskApiUrl,
                subtitle: riskApiUrl.isEmpty
                    ? l10n.riskApiUrlDefault
                    : riskApiUrl,
                trailing: const SettingsChevron(),
                onTap: () => _editRiskApiUrl(context, ref, riskApiUrl),
              ),
              SettingsRow(
                title: l10n.advancedConfig,
                subtitle: l10n.advancedConfigDesc,
                trailing: const SettingsChevron(),
                showDivider: system.isWindows || system.isAndroid,
                onTap: () {
                  onOpenSubpage(
                    l10n.advancedConfig,
                    l10n.advancedConfigDesc,
                    const AdvancedConfigView(),
                  );
                },
              ),
              if (system.isWindows)
                SettingsRow(
                  title: l10n.loopback,
                  subtitle: l10n.loopbackDesc,
                  trailing: const SettingsChevron(),
                  showDivider: system.isAndroid,
                  onTap: () {
                    windows?.runas(
                      '"${join(dirname(Platform.resolvedExecutable), "EnableLoopback.exe")}"',
                      '',
                    );
                  },
                ),
              if (system.isAndroid)
                SettingsRow(
                  title: l10n.accessControl,
                  subtitle: l10n.accessControlDesc,
                  trailing: const SettingsChevron(),
                  showDivider: false,
                  onTap: () {
                    onOpenSubpage(
                      l10n.accessControl,
                      l10n.accessControlDesc,
                      const AccessView(),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editRiskApiUrl(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final l10n = context.appLocalizations;
    final value = await globalState.showCommonDialog<String>(
      child: InputDialog(
        title: l10n.riskApiUrl,
        value: current,
        resetValue: '',
        hintText: 'https://ip.net.coffee/api/iprisk/{ip}',
        maxLength: TextInputLimits.url,
        description: l10n.riskApiUrlDesc,
        validator: (value) {
          final text = value?.trim() ?? '';
          if (text.isEmpty) return null;
          if (!utils.isValidRiskApiUrl(text)) return l10n.riskApiUrlInvalid;
          return null;
        },
      ),
    );
    if (value == null) return;
    ref
        .read(appSettingProvider.notifier)
        .update((state) => state.copyWith(riskApiUrl: value.trim()));
  }
}

/// 3. 内核与 DNS (Core & DNS, clean icon-free rows)
class _CoreDnsSettingsPage extends ConsumerWidget {
  final SettingsSubpageOpener onOpenSubpage;

  const _CoreDnsSettingsPage({required this.onOpenSubpage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.appLocalizations;
    final coreStatus = ref.watch(coreStatusProvider);
    final runningCoreVersion =
        ref.watch(coreRuntimeVersionProvider).value ?? '';
    final appSetting = ref.watch(appSettingProvider);
    final selectedEngine = appSetting.coreEngine;
    final customCorePath = appSetting.customCorePaths[selectedEngine.name];
    final resolvedCorePath = system.isDesktop
        ? appPath.resolveCorePath(selectedEngine, customPath: customCorePath)
        : null;
    final developerMode = appSetting.developerMode;
    final network = ref.watch(networkSettingProvider);
    final mcpState = system.isDesktop ? ref.watch(mcpProvider) : null;
    final statusLabel = switch (coreStatus) {
      CoreStatus.connected => l10n.connected,
      CoreStatus.connecting => l10n.connecting,
      _ => l10n.disconnected,
    };
    final coreBinarySubtitle = customCorePath != null &&
            customCorePath.trim().isNotEmpty
        ? basename(customCorePath)
        : resolvedCorePath != null
        ? '${l10n.settingsCoreBundled} · ${basename(resolvedCorePath)}'
        : l10n.settingsCoreBinaryNotFound;

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        SpatialCrystalCard(
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (system.isDesktop)
                SettingsRow(
                  title: l10n.settingsCoreEngine,
                  subtitle: l10n.settingsCoreEngineDesc,
                  trailing: SizedBox(
                    width: 210,
                    child: LiquidSlidingSegment<CoreEngine>(
                      key: const ValueKey('settings-core-engine-segment'),
                      value: selectedEngine,
                      expand: true,
                      height: 34,
                      items: [
                        for (final engine in CoreEngine.values)
                          LiquidSegmentItem(
                            value: engine,
                            label: engine.displayName,
                          ),
                      ],
                      onChanged: (value) {
                        if (value == selectedEngine) {
                          return;
                        }
                        ref
                            .read(coreActionProvider.notifier)
                            .switchCoreEngine(value);
                      },
                    ),
                  ),
                ),
              if (system.isDesktop &&
                  (selectedEngine == CoreEngine.seraph ||
                      resolvedCorePath == null ||
                      (customCorePath != null &&
                          customCorePath.trim().isNotEmpty)))
                SettingsRow(
                  title: l10n.settingsCoreBinary,
                  subtitle: coreBinarySubtitle,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (customCorePath != null &&
                          customCorePath.trim().isNotEmpty) ...[
                        SettingsGhostButton(
                          label: l10n.settingsCoreResetBinary,
                          onPressed: () {
                            ref
                                .read(coreActionProvider.notifier)
                                .switchCoreEngine(
                                  selectedEngine,
                                  clearCustomPath: true,
                                );
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      SettingsGhostButton(
                        label: l10n.settingsCoreSelectBinary,
                        onPressed: () async {
                          final picked = await picker.pickerFile();
                          final pickedPath = picked?.path;
                          if (pickedPath == null || pickedPath.isEmpty) {
                            return;
                          }
                          await ref
                              .read(coreActionProvider.notifier)
                              .switchCoreEngine(
                                selectedEngine,
                                customPath: pickedPath,
                              );
                        },
                      ),
                    ],
                  ),
                ),
              SettingsRow(
                title: l10n.settingsCurrentCore,
                subtitle: system.isDesktop
                    ? '${selectedEngine.displayName} · $statusLabel'
                    : statusLabel,
                trailing: SettingsValue(
                  value: runningCoreVersion.isEmpty ? '—' : runningCoreVersion,
                ),
              ),
              SettingsRow(
                title: l10n.resources,
                subtitle: l10n.resourcesDesc,
                trailing: const SettingsChevron(),
                onTap: () {
                  onOpenSubpage(
                    l10n.resources,
                    l10n.resourcesDesc,
                    const ResourcesView(),
                  );
                },
              ),
              SettingsRow(
                title: l10n.settingsOpenLogs,
                subtitle: l10n.logsDesc,
                trailing: const SettingsChevron(),
                onTap: () {
                  ref
                      .read(currentPageLabelProvider.notifier)
                      .toPage(PageLabel.logs);
                },
              ),
              if (system.isWindows || system.isMacOS)
                SettingsRow(
                  title: l10n.autoSetSystemDns,
                  subtitle: l10n.autoSetSystemDnsDesc,
                  trailing: SettingsSwitch(
                    value: network.autoSetSystemDns,
                    onChanged: (value) {
                      ref
                          .read(networkSettingProvider.notifier)
                          .update(
                            (state) => state.copyWith(autoSetSystemDns: value),
                          );
                    },
                  ),
                ),
              SettingsRow(
                title: l10n.dnsSafetyMode,
                subtitle: l10n.dnsSafetyModeDesc,
                trailing: SizedBox(
                  width: 268,
                  child: LiquidSlidingSegment<DnsSafetyMode>(
                    value: network.dnsSafetyMode,
                    expand: true,
                    height: 34,
                    items: [
                      LiquidSegmentItem(
                        value: DnsSafetyMode.compatible,
                        label: l10n.dnsSafetyModeCompatible,
                      ),
                      LiquidSegmentItem(
                        value: DnsSafetyMode.proxyOnly,
                        label: l10n.dnsSafetyModeProxyOnly,
                      ),
                      LiquidSegmentItem(
                        value: DnsSafetyMode.custom,
                        label: l10n.dnsSafetyModeCustom,
                      ),
                    ],
                    onChanged: (value) {
                      ref
                          .read(networkSettingProvider.notifier)
                          .update(
                            (state) => state.copyWith(dnsSafetyMode: value),
                          );
                    },
                  ),
                ),
              ),
              if (network.dnsSafetyMode == DnsSafetyMode.proxyOnly)
                SettingsRow(
                  title: l10n.dnsProxyTarget,
                  subtitle: network.dnsProxyTarget.isEmpty
                      ? l10n.dnsProxyTargetDesc
                      : network.dnsProxyTarget,
                  trailing: const SettingsChevron(),
                  onTap: () => _editDnsProxyTarget(
                    context,
                    ref,
                    network.dnsProxyTarget,
                  ),
                ),
              SettingsRow(
                title: l10n.developerMode,
                subtitle: l10n.settingsDesc,
                showDivider: system.isDesktop,
                trailing: SettingsSwitch(
                  value: developerMode,
                  onChanged: (value) {
                    ref
                        .read(appSettingProvider.notifier)
                        .update((state) => state.copyWith(developerMode: value));
                  },
                ),
              ),
              if (system.isDesktop && mcpState != null) ...[
                SettingsRow(
                  title: 'MCP 服务（AI Agent 控制面）',
                  subtitle: mcpState.running
                      ? '运行中 · http://127.0.0.1:${mcpState.boundPort}/mcp'
                      : (mcpState.lastError ?? '未启动 · 仅监听本机回环并启用 Bearer Token'),
                  trailing: SettingsSwitch(
                    value: mcpState.config.enabled,
                    onChanged: (value) {
                      ref.read(mcpProvider.notifier).setEnabled(value);
                    },
                  ),
                ),
                SettingsRow(
                  title: '允许 MCP 修改配置',
                  subtitle: '默认仅只读诊断；开启后允许 AI 切换节点、模式与追加规则',
                  trailing: SettingsSwitch(
                    value: mcpState.config.allowWrite,
                    onChanged: (value) {
                      ref.read(mcpProvider.notifier).setAllowWrite(value);
                    },
                  ),
                ),
                SettingsRow(
                  title: 'MCP 客户端接入配置',
                  subtitle: '复制 JSON 到 Claude Code / Cursor / Antigravity',
                  showDivider: false,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SettingsGhostButton(
                        label: '重置 Token',
                        onPressed: () {
                          ref.read(mcpProvider.notifier).regenerateToken();
                          globalState.showNotifier('已重置 MCP Bearer Token');
                        },
                      ),
                      const SizedBox(width: 8),
                      SettingsGhostButton(
                        label: '复制配置 JSON',
                        onPressed: () {
                          final activePort = mcpState.running
                              ? mcpState.boundPort
                              : mcpState.config.port;
                          Clipboard.setData(
                            ClipboardData(
                              text: mcpState.config.clientConfigJson(
                                activePort: activePort,
                              ),
                            ),
                          );
                          globalState.showNotifier('已复制 MCP 接入配置 JSON');
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editDnsProxyTarget(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final l10n = context.appLocalizations;
    final value = await globalState.showCommonDialog<String>(
      child: InputDialog(
        title: l10n.dnsProxyTarget,
        value: current,
        resetValue: '',
        description: l10n.dnsProxyTargetDesc,
      ),
    );
    if (value == null) return;
    ref
        .read(networkSettingProvider.notifier)
        .update((state) => state.copyWith(dnsProxyTarget: value.trim()));
  }
}

/// 4. 云端同步 (Cloud Sync wrapped inside SpatialCrystalCard)
class _SyncSettingsPage extends StatelessWidget {
  const _SyncSettingsPage();

  @override
  Widget build(BuildContext context) {
    return const SpatialCrystalCard(
      borderRadius: 22,
      child: BackupSettingsPage(),
    );
  }
}

/// 5. 关于 QuanClash (VisionOS Hover-Expanding Medallion + Clean Links)
class _AboutSettingsPage extends ConsumerStatefulWidget {
  const _AboutSettingsPage();

  @override
  ConsumerState<_AboutSettingsPage> createState() => _AboutSettingsPageState();
}

class _AboutSettingsPageState extends ConsumerState<_AboutSettingsPage> {
  bool _medallionHovered = false;

  Future<void> _checkUpdate(BuildContext context) async {
    final data = await globalState.safeRun<Map<String, dynamic>?>(
      request.checkForUpdate,
      title: context.appLocalizations.checkUpdate,
    );
    globalState.container
        .read(commonActionProvider.notifier)
        .checkUpdateResultHandle(data: data, isUser: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    const version = appVersion;
    final accent = SettingsPalette.accent(context);

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        SpatialCrystalCard(
          borderRadius: 24,
          hoverFloat: true,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                MouseRegion(
                  onEnter: (_) => setState(() => _medallionHovered = true),
                  onExit: (_) => setState(() => _medallionHovered = false),
                  child: AnimatedScale(
                    scale: _medallionHovered ? 1.07 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: const AppIcon(size: 62),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appName,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: SettingsPalette.text1(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v$version',
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
                SettingsGhostButton(
                  label: l10n.checkUpdate,
                  onPressed: () => _checkUpdate(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SpatialCrystalCard(
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsRow(
                title: l10n.openReleases,
                subtitle: 'github.com/$repository/releases',
                trailing: const SettingsChevron(),
                onTap: () {
                  globalState.openUrl(
                    'https://github.com/$repository/releases/latest',
                  );
                },
              ),
              SettingsRow(
                title: l10n.project,
                subtitle: 'github.com/$repository',
                trailing: const SettingsChevron(),
                onTap: () {
                  globalState.openUrl('https://github.com/$repository');
                },
              ),
              SettingsRow(
                title: l10n.licenses,
                subtitle: l10n.settingsAboutApp,
                trailing: const SettingsChevron(),
                onTap: () {
                  showLicensePage(
                    context: context,
                    applicationName: appName,
                    applicationVersion: version,
                  );
                },
              ),
              SettingsRow(
                title: l10n.disclaimer,
                subtitle: l10n.settingsAboutApp,
                trailing: const SettingsChevron(),
                showDivider: false,
                onTap: () async {
                  final accepted = await globalState.showDisclaimer();
                  if (!accepted) {
                    await ref.read(systemActionProvider.notifier).handleExit();
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
