import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/manager/hotkey_manager.dart';
import 'package:quanclash/manager/manager.dart';
import 'package:quanclash/panel/panel_window_manager.dart';
import 'package:quanclash/plugins/app.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'pages/pages.dart';

class Application extends ConsumerStatefulWidget {
  const Application({super.key});

  @override
  ConsumerState<Application> createState() => ApplicationState();
}

class ApplicationState extends ConsumerState<Application> {
  Timer? _autoUpdateProfilesTaskTimer;
  Timer? _speedTestTimer;
  bool _preHasVpn = false;

  final _pageTransitionsTheme = const PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: commonSharedXPageTransitions,
      TargetPlatform.windows: commonSharedXPageTransitions,
      TargetPlatform.linux: commonSharedXPageTransitions,
      TargetPlatform.macOS: commonSharedXPageTransitions,
    },
  );

  ColorScheme _getAppColorScheme({
    required Brightness brightness,
    int? primaryColor,
  }) {
    return ref.read(genColorSchemeProvider(brightness));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) async {
      if (globalState.navigatorKey.currentContext != null) {
        await globalState.attach();
      } else {
        exit(0);
      }
      if (!uiPreviewMode) {
        _autoUpdateProfilesTask();
        _initLink();
        _initSpeedTest();
        app?.initShortcuts();
        // Windows:托盘面板使用独立窗口,主窗口保持原样。
        await panelWindow.init();
      }
    });
  }

  /// 自动测速:内核就绪后测一次,切换节点后延迟再测。
  ///
  /// 测速会消耗较多流量,所以由设置里的开关(默认关闭)控制,并在连续切换
  /// 节点时用 2 秒防抖,避免每个中间节点都跑一遍。
  void _initSpeedTest() {
    ref.listenManual(speedTestTriggerProvider, (previous, next) {
      _speedTestTimer?.cancel();
      _speedTestTimer = null;
      if (next == null) {
        return;
      }
      _speedTestTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted) {
          return;
        }
        ref.read(speedTestProvider.notifier).run(target: next);
      });
    });
  }

  void _initLink() {
    linkManager.initAppLinksListen((url) async {
      final res = await globalState.showMessage(
        title: currentAppLocalizations.addProfile,
        message: TextSpan(
          children: [
            TextSpan(text: currentAppLocalizations.doYouWantToPass),
            TextSpan(
              text: ' $url ',
              style: TextStyle(
                color: context.colorScheme.primary,
                decoration: TextDecoration.underline,
                decorationColor: context.colorScheme.primary,
              ),
            ),
            TextSpan(text: currentAppLocalizations.createProfile),
          ],
        ),
      );
      if (res != true) return;
      ref.read(profilesActionProvider.notifier).addProfileFormURL(url);
    });
  }

  void _autoUpdateProfilesTask() {
    _autoUpdateProfilesTaskTimer = Timer(const Duration(minutes: 20), () async {
      await ref.read(profilesActionProvider.notifier).autoUpdateProfiles();
      _autoUpdateProfilesTask();
    });
  }

  Widget _buildPlatformState({required Widget child}) {
    if (system.isDesktop) {
      final desktopChild = uiPreviewMode
          ? child
          : HotKeyManager(child: ProxyManager(child: child));
      return WindowManager(child: TrayManager(child: desktopChild));
    }
    return AndroidManager(child: TileManager(child: child));
  }

  Widget _buildState({required Widget child}) {
    if (uiPreviewMode) {
      return child;
    }
    return AppStateManager(
      child: CoreManager(
        child: ConnectivityManager(
          onConnectivityChanged: (results) async {
            commonPrint.log('connectivityChanged ${results.toString()}');
            ref.read(systemActionProvider.notifier).updateLocalIp();
            final hasVpn = results.contains(ConnectivityResult.vpn);
            if (_preHasVpn == hasVpn) {
              ref.read(checkIpNumProvider.notifier).add();
            }
            _preHasVpn = hasVpn;
          },
          child: child,
        ),
      ),
    );
  }

  Widget _buildPlatformApp({required Widget child}) {
    if (system.isDesktop) {
      return WindowHeaderContainer(child: child);
    }
    return VpnManager(child: child);
  }

  void _syncIntlLocale(BuildContext context) {
    final locale = Intl.canonicalizedLocale(
      Localizations.localeOf(context).toString(),
    );
    if (Intl.defaultLocale != locale) {
      Intl.defaultLocale = locale;
    }
  }

  Widget _buildApp({required Widget child}) {
    return StatusManager(child: ThemeManager(child: child));
  }

  @override
  Widget build(context) {
    return Consumer(
      builder: (_, ref, child) {
        final locale = ref.watch(
          appSettingProvider.select((state) => state.locale),
        );
        final themeProps = ref.watch(themeSettingProvider);
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: globalState.navigatorKey,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) {
            // 本地化 delegate 的加载是异步的，启动或切换语言时多个 locale
            // 可能乱序完成，把 Intl.defaultLocale 留在旧语言上，导致一部分
            // 组件按错误的语言渲染。这里以组件树实际解析出的语言为准。
            _syncIntlLocale(context);
            return AppEnvManager(
              child: GlassScope(
                plain: themeProps.pureBlack,
                spatialDepth: themeProps.spatialDepth,
                child: GlassBackdrop(
                  child: _buildApp(
                    child: _buildPlatformState(
                      child: _buildState(
                        child: _buildPlatformApp(child: child!),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          scrollBehavior: BaseScrollBehavior(),
          title: appName,
          locale: utils.getLocaleForString(
            utils.getEffectiveLocaleString(locale) ??
                WidgetsBinding.instance.platformDispatcher.locale.toString(),
          ),
          supportedLocales: AppLocalizations.delegate.supportedLocales,
          themeMode: themeProps.themeMode,
          theme: quanXThemeData(
            colorScheme: quanXColorScheme(
              _getAppColorScheme(
                brightness: Brightness.light,
                primaryColor: themeProps.primaryColor,
              ),
            ),
            pageTransitionsTheme: _pageTransitionsTheme,
          ),
          darkTheme: quanXThemeData(
            colorScheme: quanXColorScheme(
              _getAppColorScheme(
                brightness: Brightness.dark,
                primaryColor: themeProps.primaryColor,
              ),
              pureBlack: themeProps.pureBlack,
            ),
            pageTransitionsTheme: _pageTransitionsTheme,
          ),
          home: child!,
        );
      },
      child: const HomePage(),
    );
  }

  @override
  Future<void> dispose() async {
    linkManager.destroy();
    _autoUpdateProfilesTaskTimer?.cancel();
    _speedTestTimer?.cancel();
    if (uiPreviewMode) {
      super.dispose();
      return;
    }
    await coreController.destroy();
    await ref.read(systemActionProvider.notifier).handleExit();
    super.dispose();
  }
}
