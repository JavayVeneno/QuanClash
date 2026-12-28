import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/common.dart';

enum LogCategory { all, appFlow, core, app }

class LogFilterState {
  final LogCategory category;
  final String? appFlowApp;
  final LogLevel? level;

  const LogFilterState({
    this.category = LogCategory.all,
    this.appFlowApp,
    this.level,
  });

  bool get hasActiveFilter =>
      category != LogCategory.all || appFlowApp != null || level != null;

  LogFilterState copyWith({
    LogCategory? category,
    String? appFlowApp,
    bool clearAppFlowApp = false,
    LogLevel? level,
    bool clearLevel = false,
  }) {
    return LogFilterState(
      category: category ?? this.category,
      appFlowApp: clearAppFlowApp ? null : (appFlowApp ?? this.appFlowApp),
      level: clearLevel ? null : (level ?? this.level),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LogFilterState &&
        other.category == category &&
        other.appFlowApp == appFlowApp &&
        other.level == level;
  }

  @override
  int get hashCode => Object.hash(category, appFlowApp, level);
}

final RegExp _appFlowPrefixRegExp = RegExp(
  r'^(?:\[APP\]\s*)?\[AppFlow\](?:\[([^\]]+)\])?\s*',
);

/// Extracts the application name from an AppFlow log payload such as
/// `[APP] [AppFlow][Antigravity] child_unmanaged ...`.
String? extractAppFlowAppName(String payload) {
  final match = _appFlowPrefixRegExp.firstMatch(payload);
  final raw = match?.group(1)?.trim();
  if (raw == null || raw.isEmpty) {
    return null;
  }
  return raw;
}

/// Strips the `[APP] [AppFlow][<App>] ` prefix for compact row rendering while
/// leaving non-AppFlow messages unchanged.
String stripAppFlowLogPrefix(String payload) {
  final match = _appFlowPrefixRegExp.firstMatch(payload);
  if (match == null) {
    return payload;
  }
  final stripped = payload.substring(match.end).trimLeft();
  return stripped.isEmpty ? payload : stripped;
}

bool isAppFlowLog(Log log) => _appFlowPrefixRegExp.hasMatch(log.payload);

LogCategory classifyLog(Log log) {
  if (isAppFlowLog(log)) {
    return LogCategory.appFlow;
  }
  if (log.payload.startsWith('[APP]')) {
    return LogCategory.app;
  }
  return LogCategory.core;
}

List<String> collectAppFlowAppNames({
  required List<Log> logs,
  Iterable<String> configuredAppNames = const [],
}) {
  final seen = <String>{};
  final names = <String>[];
  void add(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final key = trimmed.toLowerCase();
    if (seen.add(key)) {
      names.add(trimmed);
    }
  }

  for (final name in configuredAppNames) {
    add(name);
  }
  for (final log in logs) {
    final extracted = extractAppFlowAppName(log.payload);
    if (extracted != null) {
      add(extracted);
    }
  }
  return names;
}

Map<LogCategory, int> countLogCategories(List<Log> logs) {
  var appFlowCount = 0;
  var coreCount = 0;
  var appCount = 0;
  for (final log in logs) {
    switch (classifyLog(log)) {
      case LogCategory.appFlow:
        appFlowCount++;
      case LogCategory.core:
        coreCount++;
      case LogCategory.app:
        appCount++;
      case LogCategory.all:
        break;
    }
  }
  return {
    LogCategory.all: logs.length,
    LogCategory.appFlow: appFlowCount,
    LogCategory.core: coreCount,
    LogCategory.app: appCount,
  };
}

Map<String, int> countAppFlowApps(List<Log> logs) {
  final counts = <String, int>{};
  for (final log in logs) {
    final name = extractAppFlowAppName(log.payload);
    if (name == null) {
      continue;
    }
    final key = name.toLowerCase();
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return counts;
}

List<Log> filterLogs({
  required List<Log> logs,
  required LogFilterState filter,
  String query = '',
}) {
  final lowQuery = query.trim().toLowerCase();
  final targetAppLower = filter.appFlowApp?.trim().toLowerCase();
  return logs.where((log) {
    if (filter.category != LogCategory.all &&
        classifyLog(log) != filter.category) {
      return false;
    }
    if (filter.category == LogCategory.appFlow &&
        targetAppLower != null &&
        targetAppLower.isNotEmpty) {
      final appName = extractAppFlowAppName(log.payload)?.toLowerCase();
      if (appName != targetAppLower) {
        return false;
      }
    }
    if (filter.level != null && log.logLevel != filter.level) {
      return false;
    }
    if (lowQuery.isEmpty) {
      return true;
    }
    final levelName = log.logLevel.name.toLowerCase();
    return log.payload.toLowerCase().contains(lowQuery) ||
        levelName.contains(lowQuery);
  }).toList();
}
