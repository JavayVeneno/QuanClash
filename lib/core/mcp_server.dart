import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

class McpAuditEntry {
  const McpAuditEntry({
    required this.timestamp,
    required this.toolName,
    required this.isWrite,
    required this.status,
    required this.detail,
  });

  final DateTime timestamp;
  final String toolName;
  final bool isWrite;
  final String status; // 'ok' | 'denied' | 'error'
  final String detail;
}

class McpConfig {
  const McpConfig({
    this.enabled = false,
    this.port = 17890,
    this.allowWrite = false,
    required this.token,
  });

  final bool enabled;
  final int port;
  final bool allowWrite;
  final String token;

  static String generateToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(24, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  factory McpConfig.initial() => McpConfig(token: generateToken());

  McpConfig copyWith({
    bool? enabled,
    int? port,
    bool? allowWrite,
    String? token,
  }) {
    return McpConfig(
      enabled: enabled ?? this.enabled,
      port: port ?? this.port,
      allowWrite: allowWrite ?? this.allowWrite,
      token: token ?? this.token,
    );
  }

  factory McpConfig.fromJson(Map<String, dynamic> json) {
    final token = (json['token'] as String?)?.trim() ?? '';
    return McpConfig(
      enabled: json['enabled'] as bool? ?? false,
      port: (json['port'] as num?)?.toInt() ?? 17890,
      allowWrite: json['allowWrite'] as bool? ?? false,
      token: token.isEmpty ? generateToken() : token,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'port': port,
    'allowWrite': allowWrite,
    'token': token,
  };

  String clientConfigJson({int? activePort}) {
    final p = activePort ?? port;
    return const JsonEncoder.withIndent('  ').convert({
      'mcpServers': {
        'quanclash': {
          'url': 'http://127.0.0.1:$p/mcp',
          'headers': {
            'Authorization': 'Bearer $token',
          },
        },
      },
    });
  }
}

class McpToolDescriptor {
  const McpToolDescriptor({
    required this.name,
    required this.description,
    required this.isWrite,
    required this.inputSchema,
  });

  final String name;
  final String description;
  final bool isWrite;
  final Map<String, dynamic> inputSchema;

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'inputSchema': inputSchema,
  };
}

class McpToolFailure implements Exception {
  const McpToolFailure(this.message, {this.status = 'error'});

  final String message;
  final String status;
}

typedef McpToolHandler =
    Future<Map<String, dynamic>> Function(
      String name,
      Map<String, dynamic> args,
    );

const List<McpToolDescriptor> kQuanClashMcpTools = [
  McpToolDescriptor(
    name: 'quanclash_get_status',
    description: '获取 QuanClash 当前运行状态（内核引擎、版本、内存、模式、TUN/系统代理、当前订阅名）。绝不返回密码或订阅链接。',
    isWrite: false,
    inputSchema: {'type': 'object', 'properties': <String, dynamic>{}},
  ),
  McpToolDescriptor(
    name: 'quanclash_list_proxies',
    description: '列出当前策略组、选中的节点、成员数量与延迟。',
    isWrite: false,
    inputSchema: {'type': 'object', 'properties': <String, dynamic>{}},
  ),
  McpToolDescriptor(
    name: 'quanclash_list_chains',
    description: '列出自动发现的订阅自带链（零克隆）以及用户自建链式代理。',
    isWrite: false,
    inputSchema: {'type': 'object', 'properties': <String, dynamic>{}},
  ),
  McpToolDescriptor(
    name: 'quanclash_list_routing_packs',
    description: '列出官方内置、社区高星精选、自定义及自动发现的智能路由方案。',
    isWrite: false,
    inputSchema: {'type': 'object', 'properties': <String, dynamic>{}},
  ),
  McpToolDescriptor(
    name: 'quanclash_get_diagnostics',
    description: '获取当前 DNS 路由路径诊断与双出口分流风险提示。',
    isWrite: false,
    inputSchema: {'type': 'object', 'properties': <String, dynamic>{}},
  ),
  McpToolDescriptor(
    name: 'quanclash_list_connections',
    description: '查看当前活跃连接（可按关键词过滤，默认最多 50 条）。',
    isWrite: false,
    inputSchema: {
      'type': 'object',
      'properties': {
        'query': {'type': 'string', 'description': '域名或进程关键词'},
        'limit': {'type': 'integer', 'description': '最大返回条数（1-100）'},
      },
    },
  ),
  McpToolDescriptor(
    name: 'quanclash_test_delay',
    description: '对指定代理节点或策略组触发延迟测速。',
    isWrite: false,
    inputSchema: {
      'type': 'object',
      'required': ['proxyName'],
      'properties': {
        'proxyName': {'type': 'string', 'description': '节点或策略组名'},
      },
    },
  ),
  McpToolDescriptor(
    name: 'quanclash_switch_proxy',
    description: '切换指定策略组选中的节点（需要开启允许 MCP 写入）。',
    isWrite: true,
    inputSchema: {
      'type': 'object',
      'required': ['groupName', 'proxyName'],
      'properties': {
        'groupName': {'type': 'string'},
        'proxyName': {'type': 'string'},
      },
    },
  ),
  McpToolDescriptor(
    name: 'quanclash_switch_mode',
    description: '切换出站模式：rule / global / direct（需要开启允许 MCP 写入）。',
    isWrite: true,
    inputSchema: {
      'type': 'object',
      'required': ['mode'],
      'properties': {
        'mode': {
          'type': 'string',
          'enum': ['rule', 'global', 'direct'],
        },
      },
    },
  ),
  McpToolDescriptor(
    name: 'quanclash_activate_routing_pack',
    description: '启用指定 ID 的智能路由方案（需要开启允许 MCP 写入）。',
    isWrite: true,
    inputSchema: {
      'type': 'object',
      'required': ['packId'],
      'properties': {
        'packId': {'type': 'string'},
      },
    },
  ),
  McpToolDescriptor(
    name: 'quanclash_add_custom_rule',
    description: '向当前自定义规则方案追加一条分流规则（需要开启允许 MCP 写入）。',
    isWrite: true,
    inputSchema: {
      'type': 'object',
      'required': ['rule'],
      'properties': {
        'rule': {
          'type': 'string',
          'description': '例如 DOMAIN-SUFFIX,example.com,@exit_clean',
        },
      },
    },
  ),
  McpToolDescriptor(
    name: 'quanclash_switch_core',
    description: '切换代理内核：mihomo / seraph（需要开启允许 MCP 写入）。',
    isWrite: true,
    inputSchema: {
      'type': 'object',
      'required': ['engine'],
      'properties': {
        'engine': {
          'type': 'string',
          'enum': ['mihomo', 'seraph'],
        },
      },
    },
  ),
];

/// Loopback-only HTTP Streamable MCP server (`127.0.0.1:<port>/mcp`).
class QuanClashMcpServer {
  HttpServer? _server;
  String _token = '';
  bool _allowWrite = false;
  final List<McpAuditEntry> _auditLog = [];

  McpToolHandler? toolHandler;
  void Function(McpAuditEntry entry)? onAudit;

  bool get isRunning => _server != null;
  int get boundPort => _server?.port ?? 0;
  List<McpAuditEntry> get auditLog => List.unmodifiable(_auditLog);

  void updateSecurity({required String token, required bool allowWrite}) {
    _token = token;
    _allowWrite = allowWrite;
  }

  Future<int> start({
    required int port,
    required String token,
    required bool allowWrite,
  }) async {
    await stop();
    _token = token;
    _allowWrite = allowWrite;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server = server;
    unawaited(
      server.forEach((request) {
        unawaited(_handleRequest(request));
      }),
    );
    return server.port;
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    response.headers.contentType = ContentType.json;
    try {
      if (request.method == 'OPTIONS') {
        response.statusCode = HttpStatus.noContent;
        await response.close();
        return;
      }
      if (request.uri.path == '/health' && request.method == 'GET') {
        response.statusCode = HttpStatus.ok;
        response.write(jsonEncode({'ok': true, 'server': 'quanclash-mcp'}));
        await response.close();
        return;
      }
      if (request.uri.path != '/mcp') {
        response.statusCode = HttpStatus.notFound;
        response.write(jsonEncode({'error': 'not found'}));
        await response.close();
        return;
      }
      if (request.method != 'POST') {
        response.statusCode = HttpStatus.methodNotAllowed;
        response.write(jsonEncode({'error': 'method not allowed'}));
        await response.close();
        return;
      }

      final auth = request.headers.value(HttpHeaders.authorizationHeader) ?? '';
      final provided = auth.toLowerCase().startsWith('bearer ')
          ? auth.substring(7).trim()
          : '';
      if (_token.isEmpty || !_constantTimeEquals(provided, _token)) {
        response.statusCode = HttpStatus.unauthorized;
        response.write(jsonEncode({'error': 'unauthorized'}));
        await response.close();
        return;
      }

      final rawBody = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic> || decoded['method'] is! String) {
        response.statusCode = HttpStatus.badRequest;
        response.write(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': null,
            'error': {'code': -32700, 'message': 'Invalid JSON-RPC request'},
          }),
        );
        await response.close();
        return;
      }

      final id = decoded['id'];
      if (id == null) {
        response.statusCode = HttpStatus.accepted;
        await response.close();
        return;
      }

      final method = decoded['method'] as String;
      final params = decoded['params'] is Map
          ? Map<String, dynamic>.from(decoded['params'] as Map)
          : <String, dynamic>{};
      final result = await _dispatchRpc(id, method, params);
      response.statusCode = HttpStatus.ok;
      response.write(jsonEncode(result));
      await response.close();
    } catch (e) {
      response.statusCode = HttpStatus.internalServerError;
      response.write(jsonEncode({'error': 'internal error'}));
      await response.close();
    }
  }

  Future<Map<String, dynamic>> _dispatchRpc(
    Object id,
    String method,
    Map<String, dynamic> params,
  ) async {
    switch (method) {
      case 'initialize':
        return {
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'protocolVersion': '2024-11-05',
            'capabilities': {'tools': <String, dynamic>{}},
            'serverInfo': {'name': 'quanclash-mcp', 'version': '1.0.0'},
          },
        };
      case 'ping':
        return {'jsonrpc': '2.0', 'id': id, 'result': <String, dynamic>{}};
      case 'tools/list':
        return {
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'tools': kQuanClashMcpTools.map((t) => t.toJson()).toList(),
          },
        };
      case 'tools/call':
        final toolName = params['name'] as String?;
        McpToolDescriptor? desc;
        for (final tool in kQuanClashMcpTools) {
          if (tool.name == toolName) {
            desc = tool;
            break;
          }
        }
        if (desc == null) {
          return {
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32602, 'message': 'Unknown MCP tool'},
          };
        }
        if (desc.isWrite && !_allowWrite) {
          _recordAudit(desc.name, true, 'denied', '写入权限未开启');
          return {
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'isError': true,
              'content': [
                {
                  'type': 'text',
                  'text': '拒绝执行：请在 QuanClash 设置 → 内核与 DNS → MCP 服务中开启「允许修改配置」。',
                },
              ],
            },
          };
        }
        final handler = toolHandler;
        if (handler == null) {
          return {
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'isError': true,
              'content': [
                {'type': 'text', 'text': 'MCP handler unavailable'},
              ],
            },
          };
        }
        final args = params['arguments'] is Map
            ? Map<String, dynamic>.from(params['arguments'] as Map)
            : <String, dynamic>{};
        try {
          final payload = await handler(desc.name, args);
          _recordAudit(desc.name, desc.isWrite, 'ok', '完成');
          return {
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'content': [
                {
                  'type': 'text',
                  'text': const JsonEncoder.withIndent('  ').convert(payload),
                },
              ],
            },
          };
        } on McpToolFailure catch (err) {
          _recordAudit(desc.name, desc.isWrite, err.status, err.message);
          return {
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'isError': true,
              'content': [
                {'type': 'text', 'text': err.message},
              ],
            },
          };
        } catch (err) {
          _recordAudit(desc.name, desc.isWrite, 'error', '$err');
          return {
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'isError': true,
              'content': [
                {'type': 'text', 'text': '$err'},
              ],
            },
          };
        }
      default:
        return {
          'jsonrpc': '2.0',
          'id': id,
          'error': {'code': -32601, 'message': 'Method not found: $method'},
        };
    }
  }

  void _recordAudit(
    String toolName,
    bool isWrite,
    String status,
    String detail,
  ) {
    final entry = McpAuditEntry(
      timestamp: DateTime.now(),
      toolName: toolName,
      isWrite: isWrite,
      status: status,
      detail: detail,
    );
    _auditLog.insert(0, entry);
    if (_auditLog.length > 100) {
      _auditLog.removeRange(100, _auditLog.length);
    }
    onAudit?.call(entry);
  }

  bool _constantTimeEquals(String a, String b) {
    final ab = utf8.encode(a);
    final bb = utf8.encode(b);
    if (ab.length != bb.length) return false;
    var diff = 0;
    for (var i = 0; i < ab.length; i++) {
      diff |= ab[i] ^ bb[i];
    }
    return diff == 0;
  }
}
