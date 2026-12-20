import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/antigravity_models.dart';

class BridgeApiException implements Exception {
  const BridgeApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      statusCode != null ? 'HTTP $statusCode: $message' : message;
}

class BridgeApiClient {
  BridgeApiClient({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final http.Client _client;

  Uri _uri(HostNode host, String path, [Map<String, String>? query]) {
    final base = host.url.trim().replaceAll(RegExp(r'/+$'), '');
    final parsed = Uri.parse('$base$path');
    if (query == null || query.isEmpty) return parsed;
    return parsed.replace(queryParameters: query);
  }

  Map<String, String> _headers(HostNode host) => {
    'Content-Type': 'application/json',
    if (host.token.trim().isNotEmpty)
      'Authorization': 'Bearer ${host.token.trim()}',
  };

  Future<BridgeHealth> checkHealth(HostNode host) async {
    final watch = Stopwatch()..start();
    try {
      final resp = await _client
          .get(_uri(host, '/api/health'))
          .timeout(const Duration(seconds: 4));
      watch.stop();
      if (resp.statusCode != 200) {
        throw BridgeApiException(
          'Bridge health check failed',
          statusCode: resp.statusCode,
        );
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final modeRaw = (data['mode'] ?? 'desktop').toString();
      final surface = modeRaw == 'ide-extension'
          ? HostSurface.ideExtension
          : HostSurface.desktopApp;
      return BridgeHealth(
        hostName: (data['hostName'] ?? host.name).toString(),
        platform: (data['platform'] ?? host.platform).toString(),
        mode: surface,
        lsConfigured: data['lsConfigured'] == true,
        demo: data['demo'] == true,
        uptimeSec: (data['uptimeSec'] as num?)?.toInt() ?? 0,
        latencyMs: watch.elapsedMilliseconds,
      );
    } on BridgeApiException {
      rethrow;
    } catch (e) {
      throw BridgeApiException('Cannot reach ${host.url}: $e');
    }
  }

  Future<List<RemoteSession>> listConversations(
    HostNode host, {
    bool includeArchived = false,
  }) async {
    final resp = await _client
        .get(
          _uri(host, '/api/conversations', {
            'pageSize': '50',
            'includeArchived': includeArchived.toString(),
          }),
          headers: _headers(host),
        )
        .timeout(const Duration(seconds: 6));

    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (data['conversations'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => RemoteSession.fromBridgeJson(
            item,
            fallbackSurface: host.surface,
          ),
        )
        .toList();
  }

  Future<RemoteSession> createConversation(
    HostNode host, {
    required String title,
    required String prompt,
    String model = 'flash',
    List<String> tags = const [],
  }) async {
    final resp = await _client
        .post(
          _uri(host, '/api/conversations'),
          headers: _headers(host),
          body: jsonEncode({
            'title': title,
            'prompt': prompt,
            'model': model,
            'tags': tags,
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (resp.statusCode != 201 && resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final conv = (data['conversation'] as Map<String, dynamic>?) ?? data;
    return RemoteSession.fromBridgeJson(conv, fallbackSurface: host.surface);
  }

  Future<SessionDetailPayload> getConversationDetail(
    HostNode host,
    String conversationId,
  ) async {
    final resp = await _client
        .get(
          _uri(host, '/api/conversations/$conversationId'),
          headers: _headers(host),
        )
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return SessionDetailPayload.fromJson(data);
  }

  Stream<SessionDetailPayload> watchConversationEvents(
    HostNode host,
    String conversationId,
  ) async* {
    final client = http.Client();
    try {
      final req = http.Request(
        'GET',
        _uri(host, '/api/events', {'conversationId': conversationId}),
      );
      req.headers.addAll({
        'Accept': 'text/event-stream',
        if (host.token.trim().isNotEmpty)
          'Authorization': 'Bearer ${host.token.trim()}',
      });
      final streamed = await client.send(req).timeout(const Duration(seconds: 10));
      if (streamed.statusCode != 200) {
        throw BridgeApiException(
          'SSE stream failed',
          statusCode: streamed.statusCode,
        );
      }

      String currentEvent = 'message';
      final dataLines = <String>[];
      await for (final line in streamed.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (line.isEmpty) {
          if (dataLines.isNotEmpty) {
            final raw = dataLines.join('\n');
            dataLines.clear();
            if (currentEvent == 'session_update') {
              try {
                final parsed = jsonDecode(raw) as Map<String, dynamic>;
                yield SessionDetailPayload.fromJson(parsed);
              } catch (_) {}
            }
          }
          currentEvent = 'message';
          continue;
        }
        if (line.startsWith('event:')) {
          currentEvent = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          dataLines.add(line.substring(5).trimLeft());
        }
      }
    } finally {
      client.close();
    }
  }

  Future<FollowUpResult> sendFollowUpPrompt(
    HostNode host,
    String conversationId,
    String prompt,
  ) async {
    final resp = await _client
        .post(
          _uri(host, '/api/conversations/$conversationId/prompt'),
          headers: _headers(host),
          body: jsonEncode({'prompt': prompt}),
        )
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final status = (data['status'] ?? 'dispatched').toString();
    final reply = (data['reply'] ?? '').toString().trim();
    final threadId = (data['threadId'] ?? conversationId).toString();
    final activeId =
        (data['activeConversationId'] ?? conversationId).toString();
    return FollowUpResult(
      reply: reply.isNotEmpty ? reply : 'Prompt $status on ${host.name}.',
      status: status,
      threadId: threadId,
      activeConversationId: activeId,
      archivedPrevious: data['archivedPrevious'] == true,
    );
  }

  Future<void> updateAnnotations(
    HostNode host,
    String conversationId,
    Map<String, dynamic> annotations,
  ) async {
    final resp = await _client
        .patch(
          _uri(host, '/api/conversations/$conversationId'),
          headers: _headers(host),
          body: jsonEncode(annotations),
        )
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
  }

  Future<List<LivePreview>> listPreviews(HostNode host) async {
    final resp = await _client
        .get(_uri(host, '/api/previews'), headers: _headers(host))
        .timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (data['previews'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(LivePreview.fromBridgeJson)
        .toList();
  }

  Future<AccountUsage> updateAccountConfig(
    HostNode host,
    Map<String, dynamic> payload,
  ) async {
    final resp = await _client
        .post(
          _uri(host, '/api/account'),
          headers: _headers(host),
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    return AccountUsage.fromJson(
      jsonDecode(resp.body) as Map<String, dynamic>,
    );
  }

  Future<AccountUsage> getAccountUsage(HostNode host) async {
    final resp = await _client
        .get(_uri(host, '/api/account'), headers: _headers(host))
        .timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    return AccountUsage.fromJson(
      jsonDecode(resp.body) as Map<String, dynamic>,
    );
  }

  Future<List<DesktopProject>> listProjects(HostNode host) async {
    final resp = await _client
        .get(_uri(host, '/api/projects'), headers: _headers(host))
        .timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (data['projects'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DesktopProject.fromJson)
        .toList();
  }

  Future<String> openProjectInIde(
    HostNode host, {
    required String path,
    String app = 'antigravity',
  }) async {
    final resp = await _client
        .post(
          _uri(host, '/api/projects/open'),
          headers: _headers(host),
          body: jsonEncode({'path': path, 'app': app}),
        )
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return data['launched'] == true
        ? 'Opened in ${data['app'] ?? app}'
        : (data['message'] ?? 'IDE CLI not found').toString();
  }

  Future<EmulatorStatus> getEmulatorStatus(HostNode host) async {
    final resp = await _client
        .get(_uri(host, '/api/emulator/status'), headers: _headers(host))
        .timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
    return EmulatorStatus.fromJson(
      jsonDecode(resp.body) as Map<String, dynamic>,
    );
  }

  Future<void> launchEmulator(HostNode host, String avd) async {
    final resp = await _client
        .post(
          _uri(host, '/api/emulator/launch'),
          headers: _headers(host),
          body: jsonEncode({'avd': avd}),
        )
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
  }

  String emulatorFrameUrl(HostNode host, {int? nonce}) {
    final base = host.url.trim().replaceAll(RegExp(r'/+$'), '');
    final token = Uri.encodeQueryComponent(host.token.trim());
    final ts = nonce ?? DateTime.now().millisecondsSinceEpoch;
    return '$base/api/emulator/frame?token=$token&ts=$ts';
  }

  Future<void> deleteConversation(HostNode host, String conversationId) async {
    final resp = await _client
        .delete(
          _uri(host, '/api/conversations/$conversationId'),
          headers: _headers(host),
        )
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) {
      throw BridgeApiException(
        _extractError(resp.body),
        statusCode: resp.statusCode,
      );
    }
  }

  String _extractError(String body) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map && parsed['error'] != null) {
        return parsed['error'].toString();
      }
    } catch (_) {}
    return body.isNotEmpty ? body : 'Unexpected bridge error';
  }
}

