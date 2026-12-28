import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quanclash/common/log_filter.dart';
import 'package:quanclash/enum/enum.dart';

class LogFilterNotifier extends Notifier<LogFilterState> {
  @override
  LogFilterState build() => const LogFilterState();

  void setCategory(LogCategory category) {
    if (category == LogCategory.appFlow) {
      state = state.copyWith(category: category);
    } else {
      state = state.copyWith(category: category, clearAppFlowApp: true);
    }
  }

  void setAppFlowApp(String? appName) {
    final trimmed = appName?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      state = state.copyWith(
        category: LogCategory.appFlow,
        clearAppFlowApp: true,
      );
    } else {
      state = state.copyWith(
        category: LogCategory.appFlow,
        appFlowApp: trimmed,
      );
    }
  }

  void setLevel(LogLevel? level) {
    if (level == null || state.level == level) {
      state = state.copyWith(clearLevel: true);
    } else {
      state = state.copyWith(level: level);
    }
  }

  void focusAppFlowApp(String appName) {
    final trimmed = appName.trim();
    state = LogFilterState(
      category: LogCategory.appFlow,
      appFlowApp: trimmed.isEmpty ? null : trimmed,
    );
  }

  void reset() {
    state = const LogFilterState();
  }
}

final logFilterProvider = NotifierProvider<LogFilterNotifier, LogFilterState>(
  LogFilterNotifier.new,
);
