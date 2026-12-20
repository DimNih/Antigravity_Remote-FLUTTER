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

