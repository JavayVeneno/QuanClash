import 'package:quanclash/enum/enum.dart';

/// Client-level WebRTC leak protection rule builder for Mihomo.
///
/// Prevents browsers from leaking the local ISP IPv4/IPv6 address via WebRTC
/// ICE/STUN/TURN UDP/TCP probes without requiring any browser extension.
///
/// - [WebRtcProtectionMode.off]: No WebRTC rules are injected.
/// - [WebRtcProtectionMode.block]: Immediately rejects STUN/TURN traffic on
///   well-known STUN/TURN ports and `stun*.*` / `turn*.*` hostnames so the
///   browser cannot discover any public reflexive candidate.
/// - [WebRtcProtectionMode.proxy]: Forces STUN/TURN traffic through the active
///   proxy target so WebRTC voice/video continues working while exposing only
///   the proxy node IP. Falls back to `REJECT` if no valid proxy target can be
///   resolved, guaranteeing zero direct ISP leaks.
List<String> buildWebRtcProtectionRules({
  required WebRtcProtectionMode mode,
  String proxyTarget = '',
}) {
  if (mode == WebRtcProtectionMode.off) {
    return const [];
  }

  final String target;
  if (mode == WebRtcProtectionMode.block) {
    target = 'REJECT';
  } else {
    final trimmed = proxyTarget.trim();
    if (trimmed.isEmpty ||
        const {
          'DIRECT',
          'REJECT',
          'REJECT-DROP',
          'PASS',
        }.contains(trimmed.toUpperCase())) {
      target = 'REJECT';
    } else {
      target = trimmed;
    }
  }

  // Note: Mihomo's logic rule parser (`rules/logic/logic.go`) splits nested
  // sub-rules strictly on `(` and `)`, so DOMAIN-REGEX patterns inside `AND`
  // MUST NOT contain parentheses or commas.
  return <String>[
    'DST-PORT,3478,$target',
    'DST-PORT,3479,$target',
    'DST-PORT,5349,$target',
    'DST-PORT,5350,$target',
    'AND,((NETWORK,UDP),(DST-PORT,19302-19309)),$target',
    r'AND,((NETWORK,UDP),(DOMAIN-REGEX,^stun[0-9-]*\.)),' + target,
    r'AND,((NETWORK,UDP),(DOMAIN-REGEX,\.stun[0-9-]*\.)),' + target,
    r'AND,((NETWORK,UDP),(DOMAIN-REGEX,^turn[0-9-]*\.)),' + target,
    r'AND,((NETWORK,UDP),(DOMAIN-REGEX,\.turn[0-9-]*\.)),' + target,
  ];
}

/// Prepends WebRTC protection rules to [existingRules] without duplicating any
/// rule already present at the top.
List<String> prependWebRtcProtectionRules(
  List<String> existingRules, {
  required WebRtcProtectionMode mode,
  String proxyTarget = '',
}) {
  final injected = buildWebRtcProtectionRules(
    mode: mode,
    proxyTarget: proxyTarget,
  );
  if (injected.isEmpty) {
    return existingRules;
  }
  final injectedSet = injected.toSet();
  return <String>[
    ...injected,
    for (final rule in existingRules)
      if (!injectedSet.contains(rule)) rule,
  ];
}
