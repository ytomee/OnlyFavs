import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:onlyfavs/models/user_profile.dart';
import 'package:onlyfavs/screens/purchase_screen.dart';
import 'package:onlyfavs/services/api_client.dart';
import 'package:onlyfavs/services/purchase_service.dart';

import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  final profile = UserProfile.fromJson(testProfile);
  final fields = find.byType(TextFormField);
  final pay = find.widgetWithText(ElevatedButton, 'Realizar pagamento');
  final year = ((DateTime.now().year + 1) % 100).toString().padLeft(2, '0');

  Finder cardLogo(String brand) => find.byWidgetPredicate(
    (widget) => widget is Image && widget.semanticLabel == brand,
  );

  Future<void> openCheckout(WidgetTester tester, PurchaseScreen screen) async {
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/checkout',
        routes: {
          '/': (_) => const Scaffold(body: Text('Perfil')),
          '/checkout': (_) => screen,
        },
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('valida o cartão de teste e envia o ID e preço do post', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final requests = <http.Request>[];
    final service = PurchaseService(
      apiClient: ApiClient(
        client: MockClient((request) {
          requests.add(request);
          return response.future;
        }),
      ),
    );
    addTearDown(service.dispose);
    await openCheckout(
      tester,
      PurchaseScreen.post(
        profile: profile,
        amount: 3.99,
        sessionUserId: 42,
        postId: 12,
        purchaseService: service,
      ),
    );

    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    expect(find.text('Introduz o nome no cartão.'), findsOneWidget);

    final number = fields.at(1);
    for (final (prefix, brand) in [
      ('4', 'Visa'),
      ('51', 'Mastercard'),
      ('55', 'Mastercard'),
      ('50', null),
      ('56', null),
      ('2220', null),
      ('2221', 'Mastercard'),
      ('2720', 'Mastercard'),
      ('2721', null),
    ]) {
      await tester.enterText(number, prefix);
      await tester.pumpAndSettle();
      expect(cardLogo('Visa'), brand == 'Visa' ? findsOneWidget : findsNothing);
      expect(
        cardLogo('Mastercard'),
        brand == 'Mastercard' ? findsOneWidget : findsNothing,
      );
    }

    await tester.enterText(fields.at(0), 'Cartão de teste');
    await tester.enterText(number, '2221 0000x0000 0000 999');
    await tester.enterText(fields.at(2), '13$year');
    await tester.enterText(fields.at(3), 'a1234');
    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    expect(find.text('Mês inválido.'), findsOneWidget);

    await tester.enterText(fields.at(2), '12/$year');
    final values = tester.widgetList<EditableText>(find.byType(EditableText));
    expect(values.map((field) => field.controller.text), [
      'Cartão de teste',
      '2221000000000000',
      '12/$year',
      '123',
    ]);

    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pump();
    final processing = find.widgetWithText(
      ElevatedButton,
      'A processar pagamento…',
    );
    expect(tester.widget<ElevatedButton>(processing).onPressed, isNull);
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/OnlyFavs/rest/Purchases/Confirm');
    expect(jsonDecode(request.body), {
      'SessionUserId': 42,
      'PostId': 12,
      'Amount': 3.99,
    });

    response.complete(jsonResponse({'Success': true, 'Message': ''}));
    await tester.pumpAndSettle();
    expect(find.text('Pagamento confirmado.'), findsOneWidget);
    expect(find.byType(PurchaseScreen), findsNothing);
  });

  testWidgets('envia o ID do perfil e preço e apresenta a recusa da API', (
    tester,
  ) async {
    final payloads = <dynamic>[];
    final service = PurchaseService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          payloads.add(jsonDecode(request.body));
          return jsonResponse({
            'Success': false,
            'Message': 'Pagamento recusado.',
          });
        }),
      ),
    );
    addTearDown(service.dispose);
    await openCheckout(
      tester,
      PurchaseScreen.subscription(
        profile: profile,
        amount: 12.5,
        sessionUserId: 42,
        purchaseService: service,
      ),
    );

    await tester.enterText(fields.at(0), 'Cartão de teste');
    await tester.enterText(fields.at(1), '4242 4242 4242 4242');
    await tester.enterText(fields.at(2), '12$year');
    await tester.enterText(fields.at(3), '123');
    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pumpAndSettle();

    expect(payloads, [
      {'SessionUserId': 42, 'ProfileId': 7, 'Amount': 12.5},
    ]);
    expect(find.text('Pagamento recusado.'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(pay).onPressed, isNotNull);
  });
}
