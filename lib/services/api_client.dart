import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef _WriteRequest = ({String method, Uri url, String? body});

class ApiClient {
  static const siteUrl =
      'https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs';
  static const baseUrl = '$siteUrl/rest';
  static const _defaultTimeout = Duration(seconds: 20);

  final http.Client _client;
  final _pendingWrites = <_WriteRequest>{};

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String>? queryParameters,
  }) => _request('GET', endpoint, queryParameters: queryParameters);

  Future<Map<String, dynamic>> post(
    String endpoint, {
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
    Duration timeout = _defaultTimeout,
  }) => _request(
    'POST',
    endpoint,
    queryParameters: queryParameters,
    body: body,
    timeout: timeout,
  );

  Future<Map<String, dynamic>> put(
    String endpoint, {
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
  }) => _request('PUT', endpoint, queryParameters: queryParameters, body: body);

  Future<Map<String, dynamic>> patch(
    String endpoint, {
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
  }) =>
      _request('PATCH', endpoint, queryParameters: queryParameters, body: body);

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, {
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
    Duration timeout = _defaultTimeout,
  }) async {
    final url = Uri.parse('$baseUrl$endpoint')
        .replace(queryParameters: queryParameters);
    final http.Response response;
    _WriteRequest? pendingWrite;
    try {
      final encodedBody = body == null ? null : jsonEncode(body);
      if (method == 'POST' || method == 'PUT' || method == 'PATCH') {
        final write = (method: method, url: url, body: encodedBody);
        if (!_pendingWrites.add(write)) {
          return {
            'success': false,
            'message': 'Este pedido ainda está a ser processado.',
          };
        }
        pendingWrite = write;
      }

      final request = http.Request(method, url);
      request.headers['Accept'] = 'application/json';
      if (encodedBody != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = encodedBody;
      }
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      return {
        'success': false,
        'timedOut': true,
        'message': 'O servidor demorou a responder. Tenta novamente.',
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Não foi possível ligar ao servidor.',
      };
    } finally {
      if (pendingWrite != null) _pendingWrites.remove(pendingWrite);
    }

    if (kDebugMode) {
      debugPrint('$method $endpoint -> HTTP ${response.statusCode}');
    }

    try {
      final data = response.body.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (data is! Map<String, dynamic>) throw const FormatException();

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {'success': true, 'data': data};
      }

      final apiResponse = data['APIResponse'];
      final nestedMessage = apiResponse is Map<String, dynamic>
          ? apiResponse['Message']
          : null;
      final message = nestedMessage is String && nestedMessage.trim().isNotEmpty
          ? nestedMessage
          : data['Message'];
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'Não foi possível concluir o pedido (HTTP ${response.statusCode}).',
      };
    } on FormatException {
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': 'O servidor devolveu uma resposta inválida.',
      };
    }
  }

  void dispose() => _client.close();
}
