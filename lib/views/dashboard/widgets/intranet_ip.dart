import 'package:quanclash/common/common.dart';
import 'package:quanclash/providers/app.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dashboard_style.dart';

class IntranetIP extends ConsumerWidget {
  const IntranetIP({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final localIp = ref.watch(localIpProvider);
    final canCopy = localIp != null && localIp.isNotEmpty;
    return SizedBox(
      height: 96.ap,
      child: Tooltip(
        message: canCopy ? appLocalizations.macTapToCopyIp : '',
        child: DashboardCard(
          onPressed: canCopy
              ? () {
                  Clipboard.setData(ClipboardData(text: localIp));
                  globalState.showNotifier(appLocalizations.copySuccess);
                }
              : null,
          padding: EdgeInsets.all(12.ap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardCardTitle(
                icon: QuanXIcons.monitorSmartphone,
                color: DashboardPalette.primary,
                title: appLocalizations.intranetIP,
                trailing: canCopy
                    ? MacIcon(
                        MacSFSymbols.copy,
                        fallback: QuanXIcons.copy,
                        size: 13.5,
                        color: context.quanX.textTertiary,
                      )
                    : null,
              ),
              const Spacer(),
              FadeThroughBox(
                child: localIp != null
                    ? TooltipText(
                        text: Text(
                          localIp.isNotEmpty
                              ? localIp
                              : appLocalizations.noNetwork,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.titleMedium?.copyWith(
                            fontFamily: 'JetBrainsMono',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(2),
                        child: const AspectRatio(
                          aspectRatio: 1,
                          child: CommonCircleLoading(),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
