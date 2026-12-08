import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:onlyfavs/services/api_client.dart';

import 'auth_test_support.dart';

void main() {
  for (final method in ['POST', 'PUT', 'PATCH']) {
    test('$method bloqueia duplicados enquanto aguarda resposta', () async {
      final sent = Completer<void>();
      final response = Completer<http.Response>();
      final requests = <http.Request>[];
      final api = ApiClient(
        client: MockClient((request) async {
          requests.add(request);
          if (requests.length == 1) {
            sent.complete();
            return response.future;
          }
          return jsonResponse({});
        }),
      );
      addTearDown(api.dispose);
      final send = switch (method) {
        'POST' => api.post,
        'PUT' => api.put,
        _ => api.patch,
      };

      final pending = send('/Test', body: {'Value': 1});
      await sent.future;
      for (var attempt = 0; attempt < 2; attempt++) {
        final duplicate = await send('/Test', body: {'Value': 1});
        expect(duplicate['success'], isFalse);
      }
      expect(requests, hasLength(1));
      expect(requests.single.method, method);

      final otherWrite = await send('/Test', body: {'Value': 2});
      expect(otherWrite['success'], isTrue);
      expect(requests, hasLength(2));

      response.complete(jsonResponse({'Message': 'Pedido recusado.'}, 503));
      expect((await pending)['statusCode'], 503);

      final retry = await send('/Test', body: {'Value': 1});
      expect(retry['success'], isTrue);
      expect(requests, hasLength(3));
    });
  }
}
