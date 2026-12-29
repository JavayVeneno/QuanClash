import 'dart:convert';

import 'package:yaml_writer/yaml_writer.dart';

const Set<String> _builtinProxyNames = {
  'DIRECT',
  'REJECT',
  'REJECT-DROP',
  'PASS',
  'COMPATIBLE',
};

/// Returns `true` for built-in mihomo policy targets that cannot be shared.
bool isBuiltinProxyName(String name) {
  return _builtinProxyNames.contains(name.trim().toUpperCase());
}

/// Result of inserting parsed proxy nodes into an existing Clash YAML config.
typedef ProxyInsertResult = ({String yaml, List<String> insertedNames});

/// Encodes a mihomo proxy map into a standard share URI when supported.
///
/// Supports `ss`, `ssr`, `vmess`, `vless`, `trojan`, `hysteria2`/`hy2`,
/// `hysteria`, `tuic`, `anytls`, `socks5`, `http`/`https`, and `wireguard`.
/// Returns `null` for protocols without a standard URI format (e.g. `snell`).
String? proxyMapToShareUri(Map<String, dynamic> proxy) {
  final type = _str(proxy['type'])?.toLowerCase();
  final name = _str(proxy['name']) ?? '';
  final server = _str(proxy['server']);
  final port = _int(proxy['port']) ?? 0;

  if (type == null || type.isEmpty || server == null || server.isEmpty) {
    return null;
  }

  final host = _formatHostForUri(server);

  switch (type) {
    case 'ss':
      final cipher = _str(proxy['cipher']);
      final password = _str(proxy['password']);
      if (port <= 0 || cipher == null || cipher.isEmpty || password == null) {
        return null;
      }
      final userInfo = _encodeBase64UrlNoPad('$cipher:$password');
      final queryParts = <String>[];
      final plugin = _str(proxy['plugin']);
      if (plugin != null && plugin.isNotEmpty) {
        final pluginParts = <String>[
          plugin == 'obfs' ? 'obfs-local' : plugin,
        ];
        final opts = _map(proxy['plugin-opts']);
        if (opts != null) {
          if (plugin == 'obfs') {
            final mode = _str(opts['mode']);
            if (mode != null && mode.isNotEmpty) {
              pluginParts.add('obfs=$mode');
            }
            final obfsHost = _str(opts['host']);
            if (obfsHost != null && obfsHost.isNotEmpty) {
              pluginParts.add('obfs-host=$obfsHost');
            }
          } else {
            final mode = _str(opts['mode']);
            if (mode != null && mode.isNotEmpty) {
              pluginParts.add('mode=$mode');
            }
            final pHost = _str(opts['host']);
            if (pHost != null && pHost.isNotEmpty) {
              pluginParts.add('host=$pHost');
            }
            final path = _str(opts['path']);
            if (path != null && path.isNotEmpty) {
              pluginParts.add('path=$path');
            }
            if (_bool(opts['tls']) == true) {
              pluginParts.add('tls');
            }
          }
        }
        queryParts.add(
          'plugin=${Uri.encodeQueryComponent(pluginParts.join(';'))}',
        );
      }
      if (_bool(proxy['udp-over-tcp']) == true) {
        queryParts.add('uot=1');
      }
      final query = queryParts.isEmpty ? '' : '?${queryParts.join('&')}';
      return 'ss://$userInfo@$host:$port$query#${_encodeFragment(name)}';

    case 'ssr':
      final cipher = _str(proxy['cipher']);
      final password = _str(proxy['password']);
      final protocol = _str(proxy['protocol']);
      final obfs = _str(proxy['obfs']);
      if (port <= 0 ||
          cipher == null ||
          cipher.isEmpty ||
          password == null ||
          protocol == null ||
          protocol.isEmpty ||
          obfs == null ||
          obfs.isEmpty) {
        return null;
      }
      final main =
          '$server:$port:$protocol:$cipher:$obfs:${_encodeBase64UrlNoPad(password)}';
      final params = <String>['remarks=${_encodeBase64UrlNoPad(name)}'];
      final obfsParam = _str(proxy['obfs-param']);
      if (obfsParam != null && obfsParam.isNotEmpty) {
        params.add('obfsparam=${_encodeBase64UrlNoPad(obfsParam)}');
      }
      final protoParam = _str(proxy['protocol-param']);
      if (protoParam != null && protoParam.isNotEmpty) {
        params.add('protoparam=${_encodeBase64UrlNoPad(protoParam)}');
      }
      return 'ssr://${_encodeBase64UrlNoPad('$main/?${params.join('&')}')}';

    case 'vmess':
      final uuid = _str(proxy['uuid']);
      if (port <= 0 || uuid == null || uuid.isEmpty) {
        return null;
      }
      final aid = _int(proxy['alterId']) ?? 0;
      final scy = _str(proxy['cipher']) ?? 'auto';
      final rawNet = (_str(proxy['network']) ?? 'tcp').toLowerCase();
      final tlsEnabled = _bool(proxy['tls']) == true;
      var net = rawNet;
      var headerType = 'none';
      var wsHost = '';
      var wsPath = '';

      switch (rawNet) {
        case 'http':
          net = 'tcp';
          headerType = 'http';
          final opts = _map(proxy['http-opts']);
          if (opts != null) {
            final paths = _strList(opts['path']);
            if (paths.isNotEmpty) {
              wsPath = paths.first;
            }
            final headers = _map(opts['headers']);
            final hosts = _strList(headers?['Host']);
            if (hosts.isNotEmpty) {
              wsHost = hosts.first;
            }
          }
          break;
        case 'h2':
          net = 'h2';
          final opts = _map(proxy['h2-opts']);
          if (opts != null) {
            wsPath = _str(opts['path']) ?? '/';
            final hosts = _strList(opts['host']);
            if (hosts.isNotEmpty) {
              wsHost = hosts.first;
            }
          }
          break;
        case 'ws':
        case 'httpupgrade':
          net = rawNet;
          final opts = _map(proxy['ws-opts']);
          if (opts != null) {
            wsPath = _str(opts['path']) ?? '/';
            final headers = _map(opts['headers']);
            wsHost = _str(headers?['Host']) ?? _str(headers?['host']) ?? '';
          }
          break;
        case 'grpc':
          net = 'grpc';
          final opts = _map(proxy['grpc-opts']);
          wsPath = _str(opts?['grpc-service-name']) ?? '';
          break;
        default:
          break;
      }

      final sni = _str(proxy['servername']) ?? _str(proxy['sni']) ?? wsHost;
      final obj = <String, Object>{
        'v': '2',
        'ps': name,
        'add': server,
        'port': '$port',
        'id': uuid,
        'aid': '$aid',
        'scy': scy,
        'net': net,
        'type': headerType,
        'host': wsHost,
        'path': wsPath,
        'tls': tlsEnabled ? 'tls' : '',
        'sni': sni,
      };
      final alpn = _strList(proxy['alpn']);
      if (alpn.isNotEmpty) {
        obj['alpn'] = alpn.join(',');
      }
      final fp = _str(proxy['client-fingerprint']);
      if (fp != null && fp.isNotEmpty) {
        obj['fp'] = fp;
      }
      final encoded = base64Encode(utf8.encode(jsonEncode(obj)));
      return 'vmess://$encoded';

    case 'vless':
      final uuid = _str(proxy['uuid']);
      if (port <= 0 || uuid == null || uuid.isEmpty) {
        return null;
      }
      final q = <MapEntry<String, String>>[
        MapEntry('encryption', _str(proxy['encryption']) ?? 'none'),
      ];
      final realityOpts = _map(proxy['reality-opts']);
      final tlsEnabled = _bool(proxy['tls']) == true;
      final pbk = _str(realityOpts?['public-key']);
      if (pbk != null && pbk.isNotEmpty) {
        q.add(const MapEntry('security', 'reality'));
        q.add(MapEntry('pbk', pbk));
        final sid = _str(realityOpts?['short-id']);
        if (sid != null && sid.isNotEmpty) {
          q.add(MapEntry('sid', sid));
        }
      } else if (tlsEnabled) {
        q.add(const MapEntry('security', 'tls'));
      } else {
        q.add(const MapEntry('security', 'none'));
      }
      final sni = _str(proxy['servername']) ?? _str(proxy['sni']);
      if (sni != null && sni.isNotEmpty) {
        q.add(MapEntry('sni', sni));
      }
      final fp = _str(proxy['client-fingerprint']);
      if (fp != null && fp.isNotEmpty) {
        q.add(MapEntry('fp', fp));
      }
      final alpn = _strList(proxy['alpn']);
      if (alpn.isNotEmpty) {
        q.add(MapEntry('alpn', alpn.join(',')));
      }
      final flow = _str(proxy['flow']);
      if (flow != null && flow.isNotEmpty) {
        q.add(MapEntry('flow', flow));
      }
      if (_bool(proxy['skip-cert-verify']) == true) {
        q.add(const MapEntry('allowInsecure', '1'));
      }
      _appendTransportQuery(proxy, q);
      return 'vless://${Uri.encodeComponent(uuid)}@$host:$port?${_buildQuery(q)}#${_encodeFragment(name)}';

    case 'trojan':
      final password = _str(proxy['password']);
      if (port <= 0 || password == null || password.isEmpty) {
        return null;
      }
      final q = <MapEntry<String, String>>[];
      final sni = _str(proxy['sni']) ?? _str(proxy['servername']);
      if (sni != null && sni.isNotEmpty) {
        q.add(MapEntry('sni', sni));
      }
      final alpn = _strList(proxy['alpn']);
      if (alpn.isNotEmpty) {
        q.add(MapEntry('alpn', alpn.join(',')));
      }
      final fp = _str(proxy['client-fingerprint']);
      if (fp != null && fp.isNotEmpty) {
        q.add(MapEntry('fp', fp));
      }
      if (_bool(proxy['skip-cert-verify']) == true) {
        q.add(const MapEntry('allowInsecure', '1'));
      }
      _appendTransportQuery(proxy, q);
      final query = q.isEmpty ? '' : '?${_buildQuery(q)}';
      return 'trojan://${Uri.encodeComponent(password)}@$host:$port$query#${_encodeFragment(name)}';

    case 'hysteria2':
    case 'hy2':
      final password = _str(proxy['password']);
      if (port <= 0 || password == null || password.isEmpty) {
        return null;
      }
      final q = <MapEntry<String, String>>[];
      final sni = _str(proxy['sni']);
      if (sni != null && sni.isNotEmpty) {
        q.add(MapEntry('sni', sni));
      }
      final obfs = _str(proxy['obfs']);
      if (obfs != null && obfs.isNotEmpty) {
        q.add(MapEntry('obfs', obfs));
        final obfsPassword = _str(proxy['obfs-password']);
        if (obfsPassword != null && obfsPassword.isNotEmpty) {
          q.add(MapEntry('obfs-password', obfsPassword));
        }
      }
      final alpn = _strList(proxy['alpn']);
      if (alpn.isNotEmpty) {
        q.add(MapEntry('alpn', alpn.join(',')));
      }
      if (_bool(proxy['skip-cert-verify']) == true) {
        q.add(const MapEntry('insecure', '1'));
      }
      final pin = _str(proxy['fingerprint']);
      if (pin != null && pin.isNotEmpty) {
        q.add(MapEntry('pinSHA256', pin));
      }
      final ports = _str(proxy['ports']);
      if (ports != null && ports.isNotEmpty) {
        q.add(MapEntry('mport', ports));
      }
      final query = q.isEmpty ? '' : '?${_buildQuery(q)}';
      return 'hysteria2://${Uri.encodeComponent(password)}@$host:$port/$query#${_encodeFragment(name)}';

    case 'hysteria':
      if (port <= 0) {
        return null;
      }
      final q = <MapEntry<String, String>>[];
      final protocol = _str(proxy['protocol']);
      if (protocol != null && protocol.isNotEmpty) {
        q.add(MapEntry('protocol', protocol));
      }
      final auth = _str(proxy['auth-str']) ?? _str(proxy['auth_str']);
      if (auth != null && auth.isNotEmpty) {
        q.add(MapEntry('auth', auth));
      }
      final sni = _str(proxy['sni']);
      if (sni != null && sni.isNotEmpty) {
        q.add(MapEntry('peer', sni));
      }
      final obfs = _str(proxy['obfs']);
      if (obfs != null && obfs.isNotEmpty) {
        q.add(MapEntry('obfs', obfs));
      }
      final alpn = _strList(proxy['alpn']);
      if (alpn.isNotEmpty) {
        q.add(MapEntry('alpn', alpn.join(',')));
      }
      final up = _str(proxy['up']);
      if (up != null && up.isNotEmpty) {
        q.add(MapEntry('upmbps', up));
      }
      final down = _str(proxy['down']);
      if (down != null && down.isNotEmpty) {
        q.add(MapEntry('downmbps', down));
      }
      if (_bool(proxy['skip-cert-verify']) == true) {
        q.add(const MapEntry('insecure', '1'));
      }
      final query = q.isEmpty ? '' : '?${_buildQuery(q)}';
      return 'hysteria://$host:$port$query#${_encodeFragment(name)}';

    case 'tuic':
      if (port <= 0) {
        return null;
      }
      final uuid = _str(proxy['uuid']);
      final password = _str(proxy['password']);
      final token = _str(proxy['token']);
      final String auth;
      if (uuid != null && uuid.isNotEmpty && password != null) {
        auth =
            '${Uri.encodeComponent(uuid)}:${Uri.encodeComponent(password)}';
      } else if (token != null && token.isNotEmpty) {
        auth = Uri.encodeComponent(token);
      } else {
        return null;
      }
      final q = <MapEntry<String, String>>[];
      final sni = _str(proxy['sni']);
      if (sni != null && sni.isNotEmpty) {
        q.add(MapEntry('sni', sni));
      }
      final alpn = _strList(proxy['alpn']);
      if (alpn.isNotEmpty) {
        q.add(MapEntry('alpn', alpn.join(',')));
      }
      final cc = _str(proxy['congestion-controller']);
      if (cc != null && cc.isNotEmpty) {
        q.add(MapEntry('congestion_control', cc));
      }
      final udpMode = _str(proxy['udp-relay-mode']);
      if (udpMode != null && udpMode.isNotEmpty) {
        q.add(MapEntry('udp_relay_mode', udpMode));
      }
      if (_bool(proxy['disable-sni']) == true) {
        q.add(const MapEntry('disable_sni', '1'));
      }
      if (_bool(proxy['skip-cert-verify']) == true) {
        q.add(const MapEntry('allow_insecure', '1'));
      }
      final query = q.isEmpty ? '' : '?${_buildQuery(q)}';
      return 'tuic://$auth@$host:$port$query#${_encodeFragment(name)}';

    case 'anytls':
      final password = _str(proxy['password']);
      if (port <= 0 || password == null || password.isEmpty) {
        return null;
      }
      final q = <MapEntry<String, String>>[];
      final sni = _str(proxy['sni']);
      if (sni != null && sni.isNotEmpty) {
        q.add(MapEntry('sni', sni));
      }
      if (_bool(proxy['skip-cert-verify']) == true) {
        q.add(const MapEntry('insecure', '1'));
      }
      final fp = _str(proxy['fingerprint']);
      if (fp != null && fp.isNotEmpty) {
        q.add(MapEntry('hpkp', fp));
      }
      final query = q.isEmpty ? '' : '?${_buildQuery(q)}';
      return 'anytls://${Uri.encodeComponent(password)}@$host:$port/$query#${_encodeFragment(name)}';

    case 'socks5':
    case 'http':
    case 'https':
      if (port <= 0) {
        return null;
      }
      final scheme =
          type == 'http' && _bool(proxy['tls']) == true ? 'https' : type;
      var auth = '';
      final user = _str(proxy['username']);
      if (user != null && user.isNotEmpty) {
        final pass = _str(proxy['password']) ?? '';
        auth = '${_encodeBase64UrlNoPad('$user:$pass')}@';
      }
      return '$scheme://$auth$host:$port#${_encodeFragment(name)}';

    case 'wireguard':
      final privateKey = _str(proxy['private-key']);
      if (port <= 0 || privateKey == null || privateKey.isEmpty) {
        return null;
      }
      final q = <MapEntry<String, String>>[];
      final pubKey = _str(proxy['public-key']);
      if (pubKey != null && pubKey.isNotEmpty) {
        q.add(MapEntry('publickey', pubKey));
      }
      final psk =
          _str(proxy['pre-shared-key']) ?? _str(proxy['preshared-key']);
      if (psk != null && psk.isNotEmpty) {
        q.add(MapEntry('psk', psk));
      }
      final addrs = <String>[];
      final ip = _str(proxy['ip']);
      if (ip != null && ip.isNotEmpty) {
        addrs.add(ip);
      }
      final ipv6 = _str(proxy['ipv6']);
      if (ipv6 != null && ipv6.isNotEmpty) {
        addrs.add(ipv6);
      }
      if (addrs.isNotEmpty) {
        q.add(MapEntry('address', addrs.join(',')));
      }
      final mtu = _int(proxy['mtu']);
      if (mtu != null && mtu > 0) {
        q.add(MapEntry('mtu', '$mtu'));
      }
      final reservedRaw = proxy['reserved'];
      if (reservedRaw is List) {
        final parts = reservedRaw
            .map(_int)
            .whereType<int>()
            .map((e) => '$e')
            .toList();
        if (parts.isNotEmpty) {
          q.add(MapEntry('reserved', parts.join(',')));
        }
      }
      final query = q.isEmpty ? '' : '?${_buildQuery(q)}';
      return 'wireguard://${Uri.encodeComponent(privateKey)}@$host:$port$query#${_encodeFragment(name)}';

    default:
      return null;
  }
}

/// Formats a single proxy configuration map as a clean Clash YAML list item.
String proxyMapToYaml(Map<String, dynamic> proxy) {
  final writer = YamlWriter();
  final clean = _pruneEmptyValues(proxy);
  return writer.convert([clean]).trimRight();
}

/// Parses clipboard text into a list of mihomo proxy maps.
///
/// Accepts single or multi-line share URIs, base64-encoded URI lists, and
/// Clash YAML proxy snippets (with or without `proxies:` header or `- `).
List<Map<String, dynamic>> parseClipboardProxyNodes(String rawText) {
  final cleaned = rawText.replaceAll('\uFEFF', '').trim();
  if (cleaned.isEmpty) {
    return const [];
  }

  // 1. Direct share URI lines.
  final uriNodes = _parseUriLines(cleaned);
  if (uriNodes.isNotEmpty) {
    return uriNodes;
  }

  // 2. Full YAML with `proxies:` section.
  final fullYaml = _parseProxiesSectionFromYaml(cleaned);
  if (fullYaml.isNotEmpty) {
    return fullYaml;
  }

  // 3. YAML snippet without `proxies:` header.
  final snippetYaml = _parseYamlProxySnippet(cleaned);
  if (snippetYaml.isNotEmpty) {
    return snippetYaml;
  }

  // 4. Base64-encoded URI list or YAML.
  final decoded = _decodeFlexibleBase64(cleaned);
  if (decoded != null) {
    final trimmedDecoded = decoded.replaceAll('\uFEFF', '').trim();
    final b64Uris = _parseUriLines(trimmedDecoded);
    if (b64Uris.isNotEmpty) {
      return b64Uris;
    }
    final b64Yaml = _parseProxiesSectionFromYaml(trimmedDecoded);
    if (b64Yaml.isNotEmpty) {
      return b64Yaml;
    }
    final b64Snippet = _parseYamlProxySnippet(trimmedDecoded);
    if (b64Snippet.isNotEmpty) {
      return b64Snippet;
    }
  }

  return const [];
}

/// Parses a single proxy share URI into a mihomo proxy map.
Map<String, dynamic>? parseProxyShareUri(String uri) {
  final trimmed = uri.trim();
  final idx = trimmed.indexOf('://');
  if (idx <= 0) {
    return null;
  }
  final scheme = trimmed.substring(0, idx).toLowerCase();
  final body = trimmed.substring(idx + 3);
  return switch (scheme) {
    'ss' => _parseSsUri(trimmed),
    'ssr' => _parseSsrUri(body),
    'vmess' => _parseVmessUri(body),
    'vless' => _parseVlessUri(trimmed),
    'trojan' => _parseTrojanUri(trimmed),
    'hysteria2' || 'hy2' => _parseHysteria2Uri(trimmed),
    'hysteria' => _parseHysteriaUri(trimmed),
    'tuic' => _parseTuicUri(trimmed),
    'anytls' => _parseAnyTlsUri(trimmed),
    'socks' || 'socks5' || 'socks5h' || 'http' || 'https' =>
      _parseSocksOrHttpUri(trimmed, scheme),
    'wireguard' || 'wg' => _parseWireGuardUri(trimmed),
    _ => null,
  };
}

/// Surgically inserts [nodes] into [baseYaml] with deduplicated names.
///
/// Appends entries to `proxies:` (handling empty `proxies: []` or missing
/// `proxies:` cleanly) and adds the new names to [targetGroupName] when it is
/// a static proxy group (not `include-all: true` / `include-all-proxies: true`),
/// otherwise falling back to the first static `select` group.
ProxyInsertResult insertProxiesIntoYaml(
  String baseYaml,
  List<Map<String, dynamic>> nodes, {
  String? targetGroupName,
}) {
  if (nodes.isEmpty) {
    return (yaml: baseYaml, insertedNames: const []);
  }

  final existingNames = _parseProxiesSectionFromYaml(
    baseYaml,
  ).map((p) => _str(p['name']) ?? '').where((n) => n.isNotEmpty).toSet();
  final usedNames = Set<String>.from(existingNames);
  final insertedNames = <String>[];
  final renderedEntries = <String>[];

  for (final node in nodes) {
    final baseName = _str(node['name']) ?? 'Node';
    final finalName = _uniqueName(baseName, usedNames);
    final updated = Map<String, dynamic>.from(node)..['name'] = finalName;
    insertedNames.add(finalName);
    renderedEntries.add(_renderYamlItem(updated, indent: 2));
  }

  final newline = baseYaml.contains('\r\n') ? '\r\n' : '\n';
  final lines = baseYaml.split(newline);

  int? proxiesHeaderIdx;
  int? proxiesEndIdx;
  var proxiesWasInline = false;
  final inlineExisting = <String>[];

  for (var i = 0; i < lines.length; i++) {
    final stripped = _stripInlineComment(lines[i]);
    final trimmed = stripped.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      continue;
    }
    final indent = _leadingSpaces(stripped);
    if (indent == 0 && !trimmed.startsWith('-')) {
      if (proxiesHeaderIdx != null) {
        proxiesEndIdx = i;
        break;
      }
      if (trimmed == 'proxies:' || trimmed.startsWith('proxies: ')) {
        proxiesHeaderIdx = i;
        final rest = trimmed.substring('proxies:'.length).trim();
        if (rest == '[]') {
          proxiesWasInline = true;
        } else if (rest.startsWith('[') && rest.endsWith(']')) {
          final inner = rest.substring(1, rest.length - 1);
          for (final piece in _splitTopLevel(inner)) {
            final t = piece.trim();
            if (t.startsWith('{') && t.endsWith('}')) {
              final map = _map(_parseFlowValue(t));
              if (map != null) {
                inlineExisting.add(_renderYamlItem(map, indent: 2));
              }
            }
          }
          proxiesWasInline = true;
        }
      }
    }
  }

  final newBlockLines = renderedEntries.join('\n').split('\n');
  if (proxiesHeaderIdx != null) {
    if (proxiesWasInline) {
      lines[proxiesHeaderIdx] = 'proxies:';
      final insertBlock = <String>[
        if (inlineExisting.isNotEmpty)
          ...inlineExisting.join('\n').split('\n'),
        ...newBlockLines,
      ];
      lines.insertAll(proxiesHeaderIdx + 1, insertBlock);
    } else {
      var insertAt = proxiesEndIdx ?? lines.length;
      while (insertAt > proxiesHeaderIdx + 1 &&
          lines[insertAt - 1].trim().isEmpty) {
        insertAt--;
      }
      lines.insertAll(insertAt, newBlockLines);
    }
  } else {
    if (lines.isNotEmpty && lines.last.trim().isNotEmpty) {
      lines.add('');
    }
    lines.add('proxies:');
    lines.addAll(newBlockLines);
  }

  final addedToTarget = _insertNamesIntoGroup(
    insertedNames,
    targetGroupName,
    lines,
  );
  if (!addedToTarget) {
    _insertNamesIntoFirstStaticSelectGroup(insertedNames, lines);
  }

  return (yaml: lines.join(newline), insertedNames: insertedNames);
}

// ---------------------------------------------------------------------------
// Internal YAML parsing & surgical group updates
// ---------------------------------------------------------------------------

List<Map<String, dynamic>> _parseUriLines(String text) {
  final results = <Map<String, dynamic>>[];
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.trim();
    if (line.isEmpty) {
      continue;
    }
    final parsed = parseProxyShareUri(line);
    if (parsed != null) {
      results.add(parsed);
    }
  }
  return results;
}

List<Map<String, dynamic>> _parseYamlProxySnippet(String text) {
  final lines = const LineSplitter().convert(text);
  String? firstLine;
  for (final raw in lines) {
    final t = _stripInlineComment(raw).trim();
    if (t.isNotEmpty && !t.startsWith('#')) {
      firstLine = t;
      break;
    }
  }
  if (firstLine == null) {
    return const [];
  }
  if (firstLine.startsWith('proxies:')) {
    return _parseProxiesSectionFromYaml(text);
  }
  if (firstLine.startsWith('- ') || firstLine == '-') {
    final wrapped = 'proxies:\n${lines.map((l) => '  $l').join('\n')}';
    return _parseProxiesSectionFromYaml(wrapped);
  }
  if (firstLine.startsWith('{') && firstLine.endsWith('}')) {
    return _parseProxiesSectionFromYaml('proxies:\n  - $firstLine');
  }
  if (firstLine.contains(':')) {
    final buf = StringBuffer('proxies:\n');
    for (var i = 0; i < lines.length; i++) {
      if (i == 0) {
        buf.writeln('  - ${lines[i].trim()}');
      } else {
        buf.writeln('    ${lines[i]}');
      }
    }
    return _parseProxiesSectionFromYaml(buf.toString());
  }
  return const [];
}

List<Map<String, dynamic>> _parseProxiesSectionFromYaml(String yaml) {
  final cleaned = yaml.replaceAll('\uFEFF', '');
  final lines = const LineSplitter().convert(cleaned);

  var inProxies = false;
  int? itemIndent;
  final blockLines = <String>[];
  final entries = <Map<String, dynamic>>[];

  void flush() {
    if (blockLines.isEmpty) {
      return;
    }
    final parsed = _parseSingleProxyBlock(blockLines);
    blockLines.clear();
    if (parsed != null) {
      entries.add(parsed);
    }
  }

  for (final rawLine in lines) {
    final stripped = _stripInlineComment(rawLine);
    final trimmed = stripped.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      continue;
    }
    final indent = _leadingSpaces(stripped);
    if (indent == 0 && !trimmed.startsWith('-')) {
      if (inProxies) {
        flush();
      }
      if (trimmed == 'proxies:' || trimmed.startsWith('proxies: ')) {
        final rest = trimmed.substring('proxies:'.length).trim();
        if (rest.startsWith('[') && rest.endsWith(']')) {
          final inner = rest.substring(1, rest.length - 1);
          for (final item in _splitTopLevel(inner)) {
            final t = item.trim();
            if (t.startsWith('{') && t.endsWith('}')) {
              final map = _map(_parseFlowValue(t));
              final valid = _validateProxyMap(map);
              if (valid != null) {
                entries.add(valid);
              }
            }
          }
          inProxies = false;
        } else {
          inProxies = true;
          itemIndent = null;
        }
      } else {
        inProxies = false;
        itemIndent = null;
      }
      continue;
    }
    if (!inProxies) {
      continue;
    }
    final isDash = trimmed == '-' || trimmed.startsWith('- ');
    if (isDash && (itemIndent == null || indent <= itemIndent)) {
      flush();
      itemIndent = indent;
      blockLines.add(rawLine);
    } else if (blockLines.isNotEmpty) {
      blockLines.add(rawLine);
    }
  }
  if (inProxies) {
    flush();
  }
  return entries;
}

Map<String, dynamic>? _parseSingleProxyBlock(List<String> lines) {
  final meaningful = lines
      .map((l) => _stripInlineComment(l).trim())
      .where((t) => t.isNotEmpty && !t.startsWith('#'))
      .toList();
  if (meaningful.isEmpty) {
    return null;
  }
  final first = meaningful.first;
  final restAfterDash = first.startsWith('- ')
      ? first.substring(2).trim()
      : (first == '-' ? '' : first);
  if (meaningful.length == 1 &&
      restAfterDash.startsWith('{') &&
      restAfterDash.endsWith('}')) {
    return _validateProxyMap(_map(_parseFlowValue(restAfterDash)));
  }

  final normalized = <({int indent, String text})>[];
  for (var i = 0; i < lines.length; i++) {
    final s = _stripInlineComment(lines[i]);
    final t = s.trim();
    if (t.isEmpty || t.startsWith('#')) {
      continue;
    }
    final ind = _leadingSpaces(s);
    if (i == 0 && t.startsWith('- ')) {
      final after = t.substring(2).trim();
      if (after.isNotEmpty) {
        normalized.add((indent: ind + 2, text: after));
      }
    } else if (i == 0 && t == '-') {
      continue;
    } else {
      normalized.add((indent: ind, text: t));
    }
  }
  if (normalized.isEmpty) {
    return null;
  }
  var minIndent = normalized.first.indent;
  for (final item in normalized) {
    if (item.indent < minIndent) {
      minIndent = item.indent;
    }
  }
  final cursor = _Cursor(0);
  final parsed = _parseBlockMap(normalized, cursor, minIndent);
  return _validateProxyMap(parsed);
}

class _Cursor {
  _Cursor(this.index);
  int index;
}

Map<String, dynamic> _parseBlockMap(
  List<({int indent, String text})> lines,
  _Cursor cursor,
  int minIndent,
) {
  final result = <String, dynamic>{};
  while (cursor.index < lines.length) {
    final current = lines[cursor.index];
    if (current.indent < minIndent) {
      break;
    }
    if (current.text == '-' || current.text.startsWith('- ')) {
      break;
    }
    final kv = _splitKeyValue(current.text);
    if (kv == null) {
      cursor.index++;
      continue;
    }
    cursor.index++;
    final valTrimmed = kv.value.trim();
    if (valTrimmed.isEmpty) {
      if (cursor.index < lines.length &&
          lines[cursor.index].indent > current.indent) {
        final next = lines[cursor.index];
        if (next.text == '-' || next.text.startsWith('- ')) {
          result[kv.key] = _parseBlockList(lines, cursor, next.indent);
        } else {
          result[kv.key] = _parseBlockMap(lines, cursor, next.indent);
        }
      } else {
        result[kv.key] = '';
      }
    } else if ((valTrimmed.startsWith('{') && valTrimmed.endsWith('}')) ||
        (valTrimmed.startsWith('[') && valTrimmed.endsWith(']'))) {
      result[kv.key] = _parseFlowValue(valTrimmed);
    } else {
      result[kv.key] = _parseScalar(valTrimmed);
    }
  }
  return result;
}

List<dynamic> _parseBlockList(
  List<({int indent, String text})> lines,
  _Cursor cursor,
  int minIndent,
) {
  final result = <dynamic>[];
  while (cursor.index < lines.length) {
    final current = lines[cursor.index];
    if (current.indent < minIndent) {
      break;
    }
    if (current.text != '-' && !current.text.startsWith('- ')) {
      break;
    }
    final rest = current.text == '-' ? '' : current.text.substring(2).trim();
    cursor.index++;
    if (rest.isEmpty) {
      if (cursor.index < lines.length &&
          lines[cursor.index].indent > current.indent) {
        final next = lines[cursor.index];
        if (next.text == '-' || next.text.startsWith('- ')) {
          result.add(_parseBlockList(lines, cursor, next.indent));
        } else {
          result.add(_parseBlockMap(lines, cursor, next.indent));
        }
      }
    } else if ((rest.startsWith('{') && rest.endsWith('}')) ||
        (rest.startsWith('[') && rest.endsWith(']'))) {
      result.add(_parseFlowValue(rest));
    } else {
      final kv = (!rest.startsWith('"') &&
              !rest.startsWith("'") &&
              !rest.contains('://'))
          ? _splitKeyValue(rest)
          : null;
      if (kv != null) {
        final itemMap = <String, dynamic>{};
        final vTrim = kv.value.trim();
        if (vTrim.isEmpty) {
          if (cursor.index < lines.length &&
              lines[cursor.index].indent > current.indent) {
            final next = lines[cursor.index];
            itemMap[kv.key] = (next.text == '-' || next.text.startsWith('- '))
                ? _parseBlockList(lines, cursor, next.indent)
                : _parseBlockMap(lines, cursor, next.indent);
          } else {
            itemMap[kv.key] = '';
          }
        } else {
          itemMap[kv.key] = _parseFlowOrScalar(vTrim);
        }
        if (cursor.index < lines.length &&
            lines[cursor.index].indent > current.indent &&
            !lines[cursor.index].text.startsWith('- ')) {
          final extra = _parseBlockMap(
            lines,
            cursor,
            lines[cursor.index].indent,
          );
          itemMap.addAll(extra);
        }
        result.add(itemMap);
      } else {
        result.add(_parseScalar(rest));
      }
    }
  }
  return result;
}

Map<String, dynamic>? _validateProxyMap(Map<String, dynamic>? raw) {
  if (raw == null) {
    return null;
  }
  final name = _str(raw['name']);
  final type = _str(raw['type']);
  if (name == null || name.isEmpty || type == null || type.isEmpty) {
    return null;
  }
  return Map<String, dynamic>.from(raw)
    ..['name'] = name
    ..['type'] = type;
}

class _GroupSpan {
  const _GroupSpan({
    required this.name,
    required this.type,
    required this.includeAll,
    required this.proxiesKeyIdx,
    required this.proxiesInline,
    required this.proxiesListEndIdx,
  });

  final String name;
  final String type;
  final bool includeAll;
  final int? proxiesKeyIdx;
  final bool proxiesInline;
  final int? proxiesListEndIdx;
}

List<_GroupSpan> _scanProxyGroups(List<String> lines) {
  var inGroups = false;
  int? groupStart;
  int? groupIndent;
  final spans = <_GroupSpan>[];

  void finalize(int endIdx) {
    final start = groupStart;
    if (start == null) {
      return;
    }
    groupStart = null;
    var gName = '';
    var gType = 'select';
    var includeAll = false;
    int? pKeyIdx;
    var pInline = false;
    int? pEndIdx;
    var pIndent = 0;
    var inPList = false;

    for (var i = start; i < endIdx; i++) {
      final s = _stripInlineComment(lines[i]);
      final t = s.trim();
      if (t.isEmpty || t.startsWith('#')) {
        continue;
      }
      final ind = _leadingSpaces(s);
      final content = (i == start && t.startsWith('- '))
          ? t.substring(2).trim()
          : t;

      if (i == start && content.startsWith('{') && content.endsWith('}')) {
        final map = _map(_parseFlowValue(content));
        if (map != null) {
          gName = _str(map['name']) ?? '';
          gType = (_str(map['type']) ?? 'select').toLowerCase();
          includeAll = _bool(map['include-all']) == true ||
              _bool(map['include-all-proxies']) == true;
          if (map.containsKey('proxies')) {
            pKeyIdx = i;
            pInline = true;
            pEndIdx = i;
          }
        }
        break;
      }

      if (inPList) {
        if (content == '-' || content.startsWith('- ')) {
          pEndIdx = i + 1;
          continue;
        } else if (ind <= pIndent) {
          inPList = false;
        }
      }

      final kv = _splitKeyValue(content);
      if (kv != null) {
        final uv = _unquoteScalar(kv.value);
        if (kv.key == 'name') {
          gName = uv;
        } else if (kv.key == 'type') {
          gType = uv.toLowerCase();
        } else if ((kv.key == 'include-all' ||
                kv.key == 'include-all-proxies') &&
            uv.toLowerCase() == 'true') {
          includeAll = true;
        } else if (kv.key == 'proxies') {
          pKeyIdx = i;
          pIndent = ind;
          final vt = kv.value.trim();
          if (vt.startsWith('[') && vt.endsWith(']')) {
            pInline = true;
            pEndIdx = i;
            inPList = false;
          } else {
            pInline = false;
            inPList = true;
            pEndIdx = i + 1;
          }
        }
      }
    }

    if (gName.isNotEmpty) {
      spans.add(
        _GroupSpan(
          name: gName,
          type: gType,
          includeAll: includeAll,
          proxiesKeyIdx: pKeyIdx,
          proxiesInline: pInline,
          proxiesListEndIdx: pEndIdx,
        ),
      );
    }
  }

  for (var i = 0; i < lines.length; i++) {
    final s = _stripInlineComment(lines[i]);
    final t = s.trim();
    if (t.isEmpty || t.startsWith('#')) {
      continue;
    }
    final ind = _leadingSpaces(s);
    if (ind == 0 && !t.startsWith('-')) {
      if (inGroups) {
        finalize(i);
        inGroups = false;
      }
      if (t.startsWith('proxy-groups:')) {
        inGroups = true;
        groupIndent = null;
      }
      continue;
    }
    if (!inGroups) {
      continue;
    }
    final isDash = t == '-' || t.startsWith('- ');
    if (isDash && (groupIndent == null || ind <= groupIndent)) {
      finalize(i);
      groupIndent = ind;
      groupStart = i;
    }
  }
  if (inGroups) {
    finalize(lines.length);
  }
  return spans;
}

bool _insertNamesIntoGroup(
  List<String> names,
  String? targetGroupName,
  List<String> lines,
) {
  if (targetGroupName == null || targetGroupName.isEmpty) {
    return false;
  }
  final spans = _scanProxyGroups(lines);
  for (final span in spans) {
    if (span.name == targetGroupName) {
      if (span.includeAll) {
        return false;
      }
      return _applyNamesToGroupSpan(names, span, lines);
    }
  }
  return false;
}

bool _insertNamesIntoFirstStaticSelectGroup(
  List<String> names,
  List<String> lines,
) {
  final spans = _scanProxyGroups(lines);
  for (final span in spans) {
    if (span.type == 'select' && !span.includeAll) {
      return _applyNamesToGroupSpan(names, span, lines);
    }
  }
  return false;
}

bool _applyNamesToGroupSpan(
  List<String> names,
  _GroupSpan span,
  List<String> lines,
) {
  final pKeyIdx = span.proxiesKeyIdx;
  if (pKeyIdx == null) {
    return false;
  }
  if (span.proxiesInline) {
    final line = lines[pKeyIdx];
    final closeBracket = line.lastIndexOf(']');
    if (closeBracket < 0) {
      return false;
    }
    final openBracket = line.lastIndexOf('[', closeBracket);
    if (openBracket < 0) {
      return false;
    }
    final existingInner = line.substring(openBracket + 1, closeBracket).trim();
    final additions = names.map(_yamlQuote).join(', ');
    final newInner = existingInner.isEmpty
        ? additions
        : '$existingInner, $additions';
    lines[pKeyIdx] =
        '${line.substring(0, openBracket + 1)}$newInner${line.substring(closeBracket)}';
    return true;
  }

  final keyIndent = _leadingSpaces(lines[pKeyIdx]);
  var itemIndent = keyIndent + 2;
  final endIdx = span.proxiesListEndIdx;
  if (endIdx != null && endIdx > pKeyIdx + 1) {
    for (var j = pKeyIdx + 1; j < endIdx; j++) {
      if (lines[j].trim().startsWith('- ')) {
        itemIndent = _leadingSpaces(lines[j]);
        break;
      }
    }
  }
  final pad = ' ' * itemIndent;
  final newLines = names.map((n) => '$pad- ${_yamlQuote(n)}').toList();
  lines.insertAll(endIdx ?? (pKeyIdx + 1), newLines);
  return true;
}

// ---------------------------------------------------------------------------
// Internal URI parsers
// ---------------------------------------------------------------------------

Map<String, dynamic>? _parseSsUri(String uri) {
  final withoutScheme = uri.substring('ss://'.length);
  final fragIdx = withoutScheme.indexOf('#');
  final beforeFrag = fragIdx >= 0
      ? withoutScheme.substring(0, fragIdx)
      : withoutScheme;
  final remark = fragIdx >= 0
      ? _safePercentDecode(withoutScheme.substring(fragIdx + 1))
      : '';
  final qIdx = beforeFrag.indexOf('?');
  final mainPart = qIdx >= 0 ? beforeFrag.substring(0, qIdx) : beforeFrag;
  final queryString = qIdx >= 0 ? beforeFrag.substring(qIdx + 1) : '';

  var cipher = '';
  var password = '';
  var hostPort = '';

  final atIdx = mainPart.lastIndexOf('@');
  if (atIdx >= 0) {
    final userPart = mainPart.substring(0, atIdx);
    hostPort = mainPart.substring(atIdx + 1);
    final decoded =
        _decodeFlexibleBase64(userPart) ?? _safePercentDecode(userPart);
    final colon = decoded.indexOf(':');
    if (colon > 0) {
      cipher = decoded.substring(0, colon);
      password = decoded.substring(colon + 1);
    }
  } else {
    final decodedAll = _decodeFlexibleBase64(mainPart);
    if (decodedAll != null) {
      final dAt = decodedAll.lastIndexOf('@');
      if (dAt >= 0) {
        final userPart = decodedAll.substring(0, dAt);
        hostPort = decodedAll.substring(dAt + 1);
        final colon = userPart.indexOf(':');
        if (colon > 0) {
          cipher = userPart.substring(0, colon);
          password = userPart.substring(colon + 1);
        }
      }
    }
  }

  final hp = _splitHostPort(hostPort);
  if (cipher.isEmpty || hp.host.isEmpty || hp.port <= 0) {
    return null;
  }
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${hp.host}:${hp.port}' : remark,
    'type': 'ss',
    'server': hp.host,
    'port': hp.port,
    'cipher': cipher,
    'password': password,
    'udp': true,
  };
  final q = _parseQueryMap(queryString);
  if (q['uot'] == '1' || q['udp-over-tcp'] == 'true') {
    result['udp-over-tcp'] = true;
  }
  final pluginRaw = q['plugin'];
  if (pluginRaw != null && pluginRaw.isNotEmpty) {
    final parts = pluginRaw.split(';');
    final pName = parts.first;
    final opts = <String, dynamic>{};
    for (var i = 1; i < parts.length; i++) {
      final pair = parts[i];
      if (pair == 'tls') {
        opts['tls'] = true;
      } else {
        final eq = pair.indexOf('=');
        if (eq > 0) {
          final k = pair.substring(0, eq);
          final v = pair.substring(eq + 1);
          if (k == 'obfs') {
            opts['mode'] = v;
          } else if (k == 'obfs-host') {
            opts['host'] = v;
          } else {
            opts[k] = v;
          }
        }
      }
    }
    result['plugin'] = pName.contains('obfs') ? 'obfs' : pName;
    if (opts.isNotEmpty) {
      result['plugin-opts'] = opts;
    }
  }
  return result;
}

Map<String, dynamic>? _parseSsrUri(String body) {
  final decoded = _decodeFlexibleBase64(body);
  if (decoded == null) {
    return null;
  }
  final parts = decoded.split('/?');
  final mainParts = parts.first.split(':');
  if (mainParts.length != 6) {
    return null;
  }
  final server = mainParts[0];
  final port = int.tryParse(mainParts[1]) ?? 0;
  if (server.isEmpty || port <= 0) {
    return null;
  }
  final protocol = mainParts[2];
  final cipher = mainParts[3];
  final obfs = mainParts[4];
  final password = _decodeFlexibleBase64(mainParts[5]) ?? '';
  final q = parts.length > 1 ? _parseQueryMap(parts[1]) : const <String, String>{};
  final remarks =
      q['remarks'] != null ? (_decodeFlexibleBase64(q['remarks']!) ?? '') : '';
  final result = <String, dynamic>{
    'name': remarks.isEmpty ? '$server:$port' : remarks,
    'type': 'ssr',
    'server': server,
    'port': port,
    'cipher': cipher,
    'password': password,
    'protocol': protocol,
    'obfs': obfs,
    'udp': true,
  };
  final obfsParam = q['obfsparam'];
  if (obfsParam != null) {
    final decodedOp = _decodeFlexibleBase64(obfsParam);
    if (decodedOp != null && decodedOp.isNotEmpty) {
      result['obfs-param'] = decodedOp;
    }
  }
  final protoParam = q['protoparam'];
  if (protoParam != null) {
    final decodedPp = _decodeFlexibleBase64(protoParam);
    if (decodedPp != null && decodedPp.isNotEmpty) {
      result['protocol-param'] = decodedPp;
    }
  }
  return result;
}

Map<String, dynamic>? _parseVmessUri(String body) {
  final jsonStr = _decodeFlexibleBase64(body);
  if (jsonStr == null) {
    return null;
  }
  final dynamic decoded;
  try {
    decoded = jsonDecode(jsonStr);
  } catch (_) {
    return null;
  }
  final obj = _map(decoded);
  final server = _str(obj?['add']);
  final uuid = _str(obj?['id']);
  if (obj == null ||
      server == null ||
      server.isEmpty ||
      uuid == null ||
      uuid.isEmpty) {
    return null;
  }
  final port = _int(obj['port']) ?? 443;
  final aid = _int(obj['aid']) ?? 0;
  final scy = _str(obj['scy']) ?? 'auto';
  final rawName = _str(obj['ps']) ?? '$server:$port';
  final tls = (_str(obj['tls'])?.toLowerCase() ?? '').endsWith('tls');
  final net = (_str(obj['net']) ?? 'tcp').toLowerCase();
  final host = _str(obj['host']) ?? '';
  final path = _str(obj['path']) ?? '/';
  final sni = _str(obj['sni']) ?? host;
  final typeField = (_str(obj['type']) ?? '').toLowerCase();

  final result = <String, dynamic>{
    'name': rawName.isEmpty ? '$server:$port' : rawName,
    'type': 'vmess',
    'server': server,
    'port': port,
    'uuid': uuid,
    'alterId': aid,
    'cipher': scy.isEmpty ? 'auto' : scy,
    'udp': true,
  };
  if (tls) {
    result['tls'] = true;
    if (sni.isNotEmpty) {
      result['servername'] = sni;
    }
    final alpn = _str(obj['alpn']);
    if (alpn != null && alpn.isNotEmpty) {
      result['alpn'] = alpn.split(',').map((e) => e.trim()).toList();
    }
    final fp = _str(obj['fp']);
    if (fp != null && fp.isNotEmpty) {
      result['client-fingerprint'] = fp;
    }
  }
  if (net == 'tcp' && typeField == 'http') {
    result['network'] = 'http';
    final httpOpts = <String, dynamic>{
      'path': [path.isEmpty ? '/' : path],
    };
    if (host.isNotEmpty) {
      httpOpts['headers'] = {
        'Host': [host],
      };
    }
    result['http-opts'] = httpOpts;
  } else if (net == 'ws' || net == 'httpupgrade') {
    result['network'] = net;
    final wsOpts = <String, dynamic>{'path': path.isEmpty ? '/' : path};
    if (host.isNotEmpty) {
      wsOpts['headers'] = {'Host': host};
    }
    result['ws-opts'] = wsOpts;
  } else if (net == 'grpc') {
    result['network'] = 'grpc';
    result['grpc-opts'] = {'grpc-service-name': path};
  } else if (net == 'h2') {
    result['network'] = 'h2';
    final h2Opts = <String, dynamic>{'path': path.isEmpty ? '/' : path};
    if (host.isNotEmpty) {
      h2Opts['host'] = [host];
    }
    result['h2-opts'] = h2Opts;
  }
  return result;
}

Map<String, dynamic>? _parseVlessUri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 443;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'vless',
    'server': parsed.host,
    'port': port,
    'uuid': _safePercentDecode(parsed.userInfo),
    'udp': true,
  };
  final enc = q['encryption'];
  if (enc != null && enc.isNotEmpty && enc != 'none') {
    result['encryption'] = enc;
  }
  final security = (q['security'] ?? '').toLowerCase();
  if (security == 'tls' || security == 'reality') {
    result['tls'] = true;
  }
  final sni = q['sni'];
  if (sni != null && sni.isNotEmpty) {
    result['servername'] = sni;
  }
  final fp = q['fp'];
  if (fp != null && fp.isNotEmpty) {
    result['client-fingerprint'] = fp;
  }
  final alpn = q['alpn'];
  if (alpn != null && alpn.isNotEmpty) {
    result['alpn'] = alpn.split(',').map((e) => e.trim()).toList();
  }
  final flow = q['flow'];
  if (flow != null && flow.isNotEmpty) {
    result['flow'] = flow;
  }
  if (_isTruthy(q['allowinsecure']) || _isTruthy(q['insecure'])) {
    result['skip-cert-verify'] = true;
  }
  final pbk = q['pbk'];
  if (security == 'reality' && pbk != null && pbk.isNotEmpty) {
    final ro = <String, dynamic>{'public-key': pbk};
    final sid = q['sid'];
    if (sid != null && sid.isNotEmpty) {
      ro['short-id'] = sid;
    }
    result['reality-opts'] = ro;
  }
  _applyTransportFields(q, result);
  return result;
}

Map<String, dynamic>? _parseTrojanUri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 443;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'trojan',
    'server': parsed.host,
    'port': port,
    'password': _safePercentDecode(parsed.userInfo),
    'udp': true,
  };
  final sni = q['sni'] ?? q['peer'];
  if (sni != null && sni.isNotEmpty) {
    result['sni'] = sni;
  }
  final alpn = q['alpn'];
  if (alpn != null && alpn.isNotEmpty) {
    result['alpn'] = alpn.split(',').map((e) => e.trim()).toList();
  }
  final fp = q['fp'];
  if (fp != null && fp.isNotEmpty) {
    result['client-fingerprint'] = fp;
  }
  if (_isTruthy(q['allowinsecure']) || _isTruthy(q['insecure'])) {
    result['skip-cert-verify'] = true;
  }
  _applyTransportFields(q, result);
  return result;
}

Map<String, dynamic>? _parseHysteria2Uri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 443;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'hysteria2',
    'server': parsed.host,
    'port': port,
    'password': _safePercentDecode(parsed.userInfo),
    'udp': true,
  };
  final sni = q['sni'];
  if (sni != null && sni.isNotEmpty) {
    result['sni'] = sni;
  }
  final obfs = q['obfs'];
  if (obfs != null && obfs.isNotEmpty) {
    result['obfs'] = obfs;
  }
  final obfsPassword = q['obfs-password'];
  if (obfsPassword != null && obfsPassword.isNotEmpty) {
    result['obfs-password'] = obfsPassword;
  }
  final alpn = q['alpn'];
  if (alpn != null && alpn.isNotEmpty) {
    result['alpn'] = alpn.split(',').map((e) => e.trim()).toList();
  }
  if (_isTruthy(q['insecure']) || _isTruthy(q['skip-cert-verify'])) {
    result['skip-cert-verify'] = true;
  }
  final pin = q['pinsha256'];
  if (pin != null && pin.isNotEmpty) {
    result['fingerprint'] = pin;
  }
  final mport = q['mport'];
  if (mport != null && mport.isNotEmpty) {
    result['ports'] = mport;
  }
  return result;
}

Map<String, dynamic>? _parseHysteriaUri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 443;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'hysteria',
    'server': parsed.host,
    'port': port,
  };
  final protocol = q['protocol'];
  if (protocol != null && protocol.isNotEmpty) {
    result['protocol'] = protocol;
  }
  final auth = q['auth'];
  if (auth != null && auth.isNotEmpty) {
    result['auth-str'] = auth;
  }
  final sni = q['peer'] ?? q['sni'];
  if (sni != null && sni.isNotEmpty) {
    result['sni'] = sni;
  }
  final obfs = q['obfs'];
  if (obfs != null && obfs.isNotEmpty) {
    result['obfs'] = obfs;
  }
  final alpn = q['alpn'];
  if (alpn != null && alpn.isNotEmpty) {
    result['alpn'] = alpn.split(',').map((e) => e.trim()).toList();
  }
  final up = q['upmbps'] ?? q['up'];
  if (up != null && up.isNotEmpty) {
    result['up'] = up;
  }
  final down = q['downmbps'] ?? q['down'];
  if (down != null && down.isNotEmpty) {
    result['down'] = down;
  }
  if (_isTruthy(q['insecure'])) {
    result['skip-cert-verify'] = true;
  }
  return result;
}

Map<String, dynamic>? _parseTuicUri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 443;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'tuic',
    'server': parsed.host,
    'port': port,
    'udp': true,
  };
  final colon = parsed.userInfo.indexOf(':');
  if (colon >= 0) {
    result['uuid'] = _safePercentDecode(parsed.userInfo.substring(0, colon));
    result['password'] = _safePercentDecode(
      parsed.userInfo.substring(colon + 1),
    );
  } else {
    result['token'] = _safePercentDecode(parsed.userInfo);
  }
  final sni = q['sni'];
  if (sni != null && sni.isNotEmpty) {
    result['sni'] = sni;
  }
  final alpn = q['alpn'];
  if (alpn != null && alpn.isNotEmpty) {
    result['alpn'] = alpn.split(',').map((e) => e.trim()).toList();
  }
  final cc = q['congestion_control'];
  if (cc != null && cc.isNotEmpty) {
    result['congestion-controller'] = cc;
  }
  final udpMode = q['udp_relay_mode'];
  if (udpMode != null && udpMode.isNotEmpty) {
    result['udp-relay-mode'] = udpMode;
  }
  if (_isTruthy(q['disable_sni'])) {
    result['disable-sni'] = true;
  }
  if (_isTruthy(q['allow_insecure']) || _isTruthy(q['insecure'])) {
    result['skip-cert-verify'] = true;
  }
  return result;
}

Map<String, dynamic>? _parseAnyTlsUri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 443;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'anytls',
    'server': parsed.host,
    'port': port,
    'password': _safePercentDecode(parsed.userInfo),
    'udp': true,
  };
  final sni = q['sni'];
  if (sni != null && sni.isNotEmpty) {
    result['sni'] = sni;
  }
  final fp = q['hpkp'];
  if (fp != null && fp.isNotEmpty) {
    result['fingerprint'] = fp;
  }
  if (_isTruthy(q['insecure'])) {
    result['skip-cert-verify'] = true;
  }
  return result;
}

Map<String, dynamic>? _parseSocksOrHttpUri(String uri, String scheme) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || !parsed.hasPort) {
    return null;
  }
  final remark = _safePercentDecode(parsed.fragment);
  final type = (scheme == 'http' || scheme == 'https') ? 'http' : 'socks5';
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:${parsed.port}' : remark,
    'type': type,
    'server': parsed.host,
    'port': parsed.port,
  };
  if (scheme == 'https') {
    result['tls'] = true;
  }
  if (parsed.userInfo.isNotEmpty) {
    final colon = parsed.userInfo.indexOf(':');
    if (colon >= 0) {
      result['username'] = _safePercentDecode(
        parsed.userInfo.substring(0, colon),
      );
      result['password'] = _safePercentDecode(
        parsed.userInfo.substring(colon + 1),
      );
    } else {
      final decoded = _decodeFlexibleBase64(parsed.userInfo);
      if (decoded != null && decoded.contains(':')) {
        final dColon = decoded.indexOf(':');
        result['username'] = decoded.substring(0, dColon);
        result['password'] = decoded.substring(dColon + 1);
      } else {
        result['username'] = _safePercentDecode(parsed.userInfo);
      }
    }
  }
  return result;
}

Map<String, dynamic>? _parseWireGuardUri(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isEmpty) {
    return null;
  }
  final port = parsed.hasPort ? parsed.port : 51820;
  final remark = _safePercentDecode(parsed.fragment);
  final q = _lowerQuery(parsed);
  final result = <String, dynamic>{
    'name': remark.isEmpty ? '${parsed.host}:$port' : remark,
    'type': 'wireguard',
    'server': parsed.host,
    'port': port,
    'private-key': _safePercentDecode(parsed.userInfo),
    'udp': true,
  };
  final pubKey = q['publickey'];
  if (pubKey != null && pubKey.isNotEmpty) {
    result['public-key'] = pubKey;
  }
  final psk = q['psk'];
  if (psk != null && psk.isNotEmpty) {
    result['pre-shared-key'] = psk;
  }
  final addr = q['address'];
  if (addr != null && addr.isNotEmpty) {
    for (final part in addr.split(',').map((e) => e.trim())) {
      if (part.contains(':')) {
        result['ipv6'] = part;
      } else if (part.isNotEmpty) {
        result['ip'] = part;
      }
    }
  }
  final mtu = int.tryParse(q['mtu'] ?? '');
  if (mtu != null && mtu > 0) {
    result['mtu'] = mtu;
  }
  final reserved = q['reserved'];
  if (reserved != null && reserved.isNotEmpty) {
    final bytes = reserved
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .toList();
    if (bytes.isNotEmpty) {
      result['reserved'] = bytes;
    }
  }
  return result;
}

// ---------------------------------------------------------------------------
// Internal helpers
// ---------------------------------------------------------------------------

void _appendTransportQuery(
  Map<String, dynamic> proxy,
  List<MapEntry<String, String>> q,
) {
  final net = (_str(proxy['network']) ?? 'tcp').toLowerCase();
  if (net != 'tcp' && net.isNotEmpty) {
    q.add(MapEntry('type', net));
  }
  switch (net) {
    case 'ws':
    case 'httpupgrade':
      final opts = _map(proxy['ws-opts']);
      final path = _str(opts?['path']);
      if (path != null && path.isNotEmpty) {
        q.add(MapEntry('path', path));
      }
      final headers = _map(opts?['headers']);
      final host = _str(headers?['Host']) ?? _str(headers?['host']);
      if (host != null && host.isNotEmpty) {
        q.add(MapEntry('host', host));
      }
      break;
    case 'grpc':
      final opts = _map(proxy['grpc-opts']);
      final svc = _str(opts?['grpc-service-name']);
      if (svc != null && svc.isNotEmpty) {
        q.add(MapEntry('serviceName', svc));
      }
      break;
    case 'h2':
      final opts = _map(proxy['h2-opts']);
      final path = _str(opts?['path']);
      if (path != null && path.isNotEmpty) {
        q.add(MapEntry('path', path));
      }
      final hosts = _strList(opts?['host']);
      if (hosts.isNotEmpty) {
        q.add(MapEntry('host', hosts.first));
      }
      break;
    case 'http':
      final opts = _map(proxy['http-opts']);
      final paths = _strList(opts?['path']);
      if (paths.isNotEmpty) {
        q.add(MapEntry('path', paths.first));
      }
      final headers = _map(opts?['headers']);
      final hosts = _strList(headers?['Host']);
      if (hosts.isNotEmpty) {
        q.add(MapEntry('host', hosts.first));
      }
      break;
    case 'xhttp':
      final opts = _map(proxy['xhttp-opts']);
      final path = _str(opts?['path']);
      if (path != null && path.isNotEmpty) {
        q.add(MapEntry('path', path));
      }
      final host = _str(opts?['host']);
      if (host != null && host.isNotEmpty) {
        q.add(MapEntry('host', host));
      }
      final mode = _str(opts?['mode']);
      if (mode != null && mode.isNotEmpty) {
        q.add(MapEntry('mode', mode));
      }
      break;
    default:
      break;
  }
}

void _applyTransportFields(
  Map<String, String> q,
  Map<String, dynamic> result,
) {
  final net = (q['type'] ?? 'tcp').toLowerCase();
  switch (net) {
    case 'ws':
    case 'httpupgrade':
      result['network'] = net;
      final wsOpts = <String, dynamic>{'path': q['path'] ?? '/'};
      final host = q['host'];
      if (host != null && host.isNotEmpty) {
        wsOpts['headers'] = {'Host': host};
      }
      result['ws-opts'] = wsOpts;
      break;
    case 'grpc':
      result['network'] = 'grpc';
      final svc = q['servicename'];
      if (svc != null && svc.isNotEmpty) {
        result['grpc-opts'] = {'grpc-service-name': svc};
      }
      break;
    case 'h2':
      result['network'] = 'h2';
      final h2Opts = <String, dynamic>{'path': q['path'] ?? '/'};
      final host = q['host'];
      if (host != null && host.isNotEmpty) {
        h2Opts['host'] = [host];
      }
      result['h2-opts'] = h2Opts;
      break;
    case 'http':
      result['network'] = 'http';
      final httpOpts = <String, dynamic>{
        'path': [q['path'] ?? '/'],
      };
      final host = q['host'];
      if (host != null && host.isNotEmpty) {
        httpOpts['headers'] = {
          'Host': [host],
        };
      }
      result['http-opts'] = httpOpts;
      break;
    case 'xhttp':
      result['network'] = 'xhttp';
      final xhttpOpts = <String, dynamic>{};
      final path = q['path'];
      if (path != null && path.isNotEmpty) {
        xhttpOpts['path'] = path;
      }
      final host = q['host'];
      if (host != null && host.isNotEmpty) {
        xhttpOpts['host'] = host;
      }
      final mode = q['mode'];
      if (mode != null && mode.isNotEmpty) {
        xhttpOpts['mode'] = mode;
      }
      if (xhttpOpts.isNotEmpty) {
        result['xhttp-opts'] = xhttpOpts;
      }
      break;
    default:
      break;
  }
}

const List<String> _preferredKeyOrder = [
  'name',
  'type',
  'server',
  'port',
  'ports',
  'uuid',
  'alterId',
  'cipher',
  'username',
  'password',
  'token',
  'private-key',
  'public-key',
  'pre-shared-key',
  'ip',
  'ipv6',
  'mtu',
  'reserved',
  'protocol',
  'protocol-param',
  'obfs',
  'obfs-param',
  'obfs-password',
  'auth-str',
  'flow',
  'encryption',
  'udp',
  'udp-over-tcp',
  'tls',
  'sni',
  'servername',
  'alpn',
  'skip-cert-verify',
  'fingerprint',
  'client-fingerprint',
  'disable-sni',
  'congestion-controller',
  'udp-relay-mode',
  'reality-opts',
  'network',
  'ws-opts',
  'grpc-opts',
  'h2-opts',
  'http-opts',
  'xhttp-opts',
  'plugin',
  'plugin-opts',
  'up',
  'down',
  'dialer-proxy',
];

List<String> _orderedKeys(Map<String, dynamic> map) {
  final keys = <String>[];
  for (final k in _preferredKeyOrder) {
    if (map.containsKey(k)) {
      keys.add(k);
    }
  }
  final rest = map.keys.where((k) => !keys.contains(k)).toList()..sort();
  keys.addAll(rest);
  return keys;
}

String _renderYamlItem(Map<String, dynamic> fields, {required int indent}) {
  final pad = ' ' * indent;
  final keys = _orderedKeys(fields);
  if (keys.isEmpty) {
    return '$pad- {}';
  }
  final lines = <String>[];
  for (var i = 0; i < keys.length; i++) {
    final key = keys[i];
    final prefix = i == 0 ? '$pad- ' : '$pad  ';
    _appendYamlEntry(key, fields[key], prefix, indent + 4, lines);
  }
  return lines.join('\n');
}

void _appendYamlEntry(
  String key,
  dynamic value,
  String prefix,
  int childIndent,
  List<String> lines,
) {
  final childPad = ' ' * childIndent;
  final renderedKey =
      (key.contains(':') || key.contains(' ') || key.contains('#'))
      ? _yamlQuote(key)
      : key;
  final mapVal = _map(value);
  if (mapVal != null) {
    if (mapVal.isEmpty) {
      lines.add('$prefix$renderedKey: {}');
    } else {
      lines.add('$prefix$renderedKey:');
      for (final ck in _orderedKeys(mapVal)) {
        _appendYamlEntry(ck, mapVal[ck], childPad, childIndent + 2, lines);
      }
    }
    return;
  }
  if (value is List) {
    if (value.isEmpty) {
      lines.add('$prefix$renderedKey: []');
    } else if (value.every((e) => e is! Map && e is! List)) {
      final inline = value.map(_renderYamlScalar).join(', ');
      lines.add('$prefix$renderedKey: [$inline]');
    } else {
      lines.add('$prefix$renderedKey:');
      for (final item in value) {
        final itemMap = _map(item);
        if (itemMap != null) {
          lines.add(_renderYamlItem(itemMap, indent: childIndent));
        } else {
          lines.add('$childPad- ${_renderYamlScalar(item)}');
        }
      }
    }
    return;
  }
  lines.add('$prefix$renderedKey: ${_renderYamlScalar(value)}');
}

String _renderYamlScalar(dynamic value) {
  if (value is bool) {
    return value ? 'true' : 'false';
  }
  if (value is num) {
    return '$value';
  }
  return _yamlQuote(value == null ? '' : '$value');
}

String _yamlQuote(String value) {
  final escaped = value
      .replaceAll('\\', '\\\\')
      .replaceAll('"', '\\"')
      .replaceAll('\n', ' ');
  return '"$escaped"';
}

Map<String, dynamic> _pruneEmptyValues(Map<String, dynamic> input) {
  final out = <String, dynamic>{};
  for (final entry in input.entries) {
    final val = entry.value;
    if (val == null) {
      continue;
    }
    if (val is Map) {
      final nested = _pruneEmptyValues(Map<String, dynamic>.from(val));
      if (nested.isNotEmpty) {
        out[entry.key] = nested;
      }
    } else if (val is List) {
      if (val.isNotEmpty) {
        out[entry.key] = val;
      }
    } else {
      out[entry.key] = val;
    }
  }
  return out;
}

String _uniqueName(String base, Set<String> used) {
  final trimmed = base.trim();
  final candidate = trimmed.isEmpty ? 'Node' : trimmed;
  if (used.add(candidate)) {
    return candidate;
  }
  var index = 2;
  while (used.contains('$candidate ($index)')) {
    index++;
  }
  final unique = '$candidate ($index)';
  used.add(unique);
  return unique;
}

String _formatHostForUri(String server) {
  if (server.contains(':') && !server.startsWith('[')) {
    return '[$server]';
  }
  return server;
}

({String host, int port}) _splitHostPort(String hostPort) {
  final trimmed = hostPort.trim().replaceAll(RegExp(r'/+$'), '');
  if (trimmed.startsWith('[')) {
    final close = trimmed.indexOf(']');
    if (close > 0) {
      final host = trimmed.substring(1, close);
      final rest = trimmed.substring(close + 1);
      final port = rest.startsWith(':')
          ? (int.tryParse(rest.substring(1)) ?? 0)
          : 0;
      return (host: host, port: port);
    }
  }
  final colon = trimmed.lastIndexOf(':');
  if (colon <= 0) {
    return (host: '', port: 0);
  }
  final host = trimmed.substring(0, colon);
  final port = int.tryParse(trimmed.substring(colon + 1)) ?? 0;
  return (host: host, port: port);
}

String _encodeBase64UrlNoPad(String value) {
  return base64Url.encode(utf8.encode(value)).replaceAll('=', '');
}

String? _decodeFlexibleBase64(String input) {
  var compact = input
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll('-', '+')
      .replaceAll('_', '/');
  if (compact.length < 4) {
    return null;
  }
  final rem = compact.length % 4;
  if (rem > 0) {
    compact += '=' * (4 - rem);
  }
  try {
    final bytes = base64.decode(compact);
    if (bytes.isEmpty) {
      return null;
    }
    return utf8.decode(bytes);
  } catch (_) {
    return null;
  }
}

String _encodeFragment(String value) {
  return Uri.encodeComponent(value);
}

String _buildQuery(List<MapEntry<String, String>> items) {
  return items
      .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');
}

Map<String, String> _lowerQuery(Uri uri) {
  final map = <String, String>{};
  uri.queryParameters.forEach((key, value) {
    map[key.toLowerCase()] = value;
  });
  return map;
}

Map<String, String> _parseQueryMap(String query) {
  final map = <String, String>{};
  for (final part in query.split('&')) {
    if (part.isEmpty) {
      continue;
    }
    final eq = part.indexOf('=');
    if (eq < 0) {
      map[part.toLowerCase()] = '';
    } else {
      final k = part.substring(0, eq).toLowerCase();
      final v = _safePercentDecode(part.substring(eq + 1));
      map[k] = v;
    }
  }
  return map;
}

String _safePercentDecode(String input) {
  try {
    return Uri.decodeComponent(input);
  } catch (_) {
    return input;
  }
}

bool _isTruthy(String? value) {
  if (value == null) {
    return false;
  }
  final lower = value.toLowerCase();
  return lower == '1' || lower == 'true' || lower == 'yes';
}

int _leadingSpaces(String line) {
  var count = 0;
  for (var i = 0; i < line.length; i++) {
    final code = line.codeUnitAt(i);
    if (code == 32) {
      count += 1;
    } else if (code == 9) {
      count += 2;
    } else {
      break;
    }
  }
  return count;
}

String _stripInlineComment(String line) {
  var inSingle = false;
  var inDouble = false;
  var prev = ' ';
  final buf = StringBuffer();
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == "'" && !inDouble) {
      inSingle = !inSingle;
    } else if (ch == '"' && !inSingle && prev != '\\') {
      inDouble = !inDouble;
    } else if (ch == '#' && !inSingle && !inDouble && prev == ' ') {
      break;
    }
    buf.write(ch);
    prev = ch;
  }
  return buf.toString();
}

({String key, String value})? _splitKeyValue(String text) {
  var inSingle = false;
  var inDouble = false;
  var prev = ' ';
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == "'" && !inDouble) {
      inSingle = !inSingle;
    } else if (ch == '"' && !inSingle && prev != '\\') {
      inDouble = !inDouble;
    } else if (ch == ':' && !inSingle && !inDouble) {
      final isBoundary =
          i + 1 == text.length || text[i + 1] == ' ' || text[i + 1] == '\t';
      if (isBoundary) {
        final key = _unquoteScalar(text.substring(0, i).trim());
        final value = text.substring(i + 1).trim();
        return key.isEmpty ? null : (key: key, value: value);
      }
    }
    prev = ch;
  }
  return null;
}

List<String> _splitTopLevel(String inner, {String separator = ','}) {
  final items = <String>[];
  final buf = StringBuffer();
  var inSingle = false;
  var inDouble = false;
  var depthBracket = 0;
  var depthBrace = 0;
  var prev = ' ';
  for (var i = 0; i < inner.length; i++) {
    final ch = inner[i];
    if (ch == "'" && !inDouble) {
      inSingle = !inSingle;
    } else if (ch == '"' && !inSingle && prev != '\\') {
      inDouble = !inDouble;
    } else if (!inSingle && !inDouble) {
      if (ch == '[') {
        depthBracket++;
      } else if (ch == ']') {
        if (depthBracket > 0) {
          depthBracket--;
        }
      } else if (ch == '{') {
        depthBrace++;
      } else if (ch == '}') {
        if (depthBrace > 0) {
          depthBrace--;
        }
      } else if (ch == separator && depthBracket == 0 && depthBrace == 0) {
        items.add(buf.toString());
        buf.clear();
        prev = ch;
        continue;
      }
    }
    buf.write(ch);
    prev = ch;
  }
  final tail = buf.toString();
  if (tail.trim().isNotEmpty) {
    items.add(tail);
  }
  return items;
}

dynamic _parseFlowValue(String raw) {
  final t = raw.trim();
  if (t.startsWith('{') && t.endsWith('}')) {
    final inner = t.substring(1, t.length - 1);
    final map = <String, dynamic>{};
    for (final piece in _splitTopLevel(inner)) {
      final kv = _splitKeyValue(piece.trim());
      if (kv != null) {
        map[kv.key] = _parseFlowOrScalar(kv.value);
      }
    }
    return map;
  }
  if (t.startsWith('[') && t.endsWith(']')) {
    final inner = t.substring(1, t.length - 1);
    return _splitTopLevel(inner).map((p) => _parseFlowOrScalar(p.trim())).toList();
  }
  return _parseScalar(t);
}

dynamic _parseFlowOrScalar(String raw) {
  final t = raw.trim();
  if ((t.startsWith('{') && t.endsWith('}')) ||
      (t.startsWith('[') && t.endsWith(']'))) {
    return _parseFlowValue(t);
  }
  return _parseScalar(t);
}

dynamic _parseScalar(String raw) {
  final t = raw.trim();
  if ((t.startsWith('"') && t.endsWith('"')) ||
      (t.startsWith("'") && t.endsWith("'"))) {
    return _unquoteScalar(t);
  }
  final lower = t.toLowerCase();
  if (lower == 'true') {
    return true;
  }
  if (lower == 'false') {
    return false;
  }
  if (lower == 'null' || lower == '~') {
    return '';
  }
  final asInt = int.tryParse(t);
  if (asInt != null) {
    return asInt;
  }
  return t;
}

String _unquoteScalar(String value) {
  final t = value.trim();
  if (t.length >= 2 && t.startsWith('"') && t.endsWith('"')) {
    return t
        .substring(1, t.length - 1)
        .replaceAll('\\"', '"')
        .replaceAll('\\\\', '\\');
  }
  if (t.length >= 2 && t.startsWith("'") && t.endsWith("'")) {
    return t.substring(1, t.length - 1).replaceAll("''", "'");
  }
  return t;
}

String? _str(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  if (value is bool || value is num) {
    return '$value';
  }
  return null;
}

int? _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

bool? _bool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower == 'true' || lower == '1' || lower == 'yes') {
      return true;
    }
    if (lower == 'false' || lower == '0' || lower == 'no') {
      return false;
    }
  }
  return null;
}

Map<String, dynamic>? _map(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(
      value.map((key, val) => MapEntry('$key', val)),
    );
  }
  return null;
}

List<String> _strList(dynamic value) {
  if (value is List) {
    return value.map(_str).whereType<String>().where((s) => s.isNotEmpty).toList();
  }
  return const [];
}
