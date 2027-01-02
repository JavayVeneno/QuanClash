import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/core/mcp_server.dart';

Future<(int, Map<String, dynamic>)> _postRpc({
  required int port,
  String? token,
  required Map<String, dynamic> body,
}) async {
  final client = HttpClient();
  try {
    final req = await client.postUrl(Uri.parse('http://127.0.0.1:$port/mcp'));
    req.headers.contentType = ContentType.json;
    if (token != null) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    req.write(jsonEncode(body));
    final resp = await req.close();
    final text = await utf8.decoder.bind(resp).join();
    return (resp.statusCode, jsonDecode(text) as Map<String, dynamic>);
  } finally {
    client.close();
  }
}

void main() {
  test('enforces bearer auth, serves tools/list, and guards write tools', () async {
    final server = QuanClashMcpServer();
    var writeCalled = false;
    server.toolHandler = (name, args) async {
      if (name == 'quanclash_get_status') {
        return {'engine': 'seraph', 'mode': 'rule'};
      }
      if (name == 'quanclash_switch_mode') {
        writeCalled = true;
        return {'ok': true, 'mode': args['mode']};
      }
      throw const McpToolFailure('unexpected');
    };

    const token = 'test-secret-token-123';
    final port = await server.start(
      port: 0,
      token: token,
      allowWrite: false,
    );
    addTearDown(server.stop);

    // 1. Rejects missing/wrong token
    final (unauthCode, _) = await _postRpc(
      port: port,
      token: 'wrong',
      body: {'jsonrpc': '2.0', 'id': 1, 'method': 'tools/list'},
    );
    expect(unauthCode, HttpStatus.unauthorized);

    // 2. initialize
    final (initCode, initBody) = await _postRpc(
      port: port,
      token: token,
      body: {'jsonrpc': '2.0', 'id': 2, 'method': 'initialize'},
    );
    expect(initCode, HttpStatus.ok);
    expect(initBody['result']['serverInfo']['name'], 'quanclash-mcp');

    // 3. tools/list
    final (_, listBody) = await _postRpc(
      port: port,
      token: token,
      body: {'jsonrpc': '2.0', 'id': 3, 'method': 'tools/list'},
    );
    final tools = listBody['result']['tools'] as List;
    expect(tools.length, 12);

    // 4. Read tool succeeds
    final (_, statusBody) = await _postRpc(
      port: port,
      token: token,
      body: {
        'jsonrpc': '2.0',
        'id': 4,
        'method': 'tools/call',
        'params': {'name': 'quanclash_get_status', 'arguments': {}},
      },
    );
    expect(statusBody['result']['isError'], isNull);
    final text = statusBody['result']['content'][0]['text'] as String;
    expect(jsonDecode(text)['engine'], 'seraph');

    // 5. Write tool denied when allowWrite is false
    final (_, deniedBody) = await _postRpc(
      port: port,
      token: token,
      body: {
        'jsonrpc': '2.0',
        'id': 5,
        'method': 'tools/call',
        'params': {
          'name': 'quanclash_switch_mode',
          'arguments': {'mode': 'global'},
        },
      },
    );
    expect(deniedBody['result']['isError'], isTrue);
    expect(writeCalled, isFalse);

    // 6. Write tool allowed after enabling allowWrite
    server.updateSecurity(token: token, allowWrite: true);
    final (_, allowedBody) = await _postRpc(
      port: port,
      token: token,
      body: {
        'jsonrpc': '2.0',
        'id': 6,
        'method': 'tools/call',
        'params': {
          'name': 'quanclash_switch_mode',
          'arguments': {'mode': 'global'},
        },
      },
    );
    expect(allowedBody['result']['isError'], isNull);
    expect(writeCalled, isTrue);
  });
}
