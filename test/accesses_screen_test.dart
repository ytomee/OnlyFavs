import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:onlyfavs/screens/accesses_screen.dart';
import 'package:onlyfavs/screens/purchase_screen.dart';
import 'package:onlyfavs/services/api_client.dart';
import 'package:onlyfavs/services/post_service.dart';
import 'package:onlyfavs/services/purchase_service.dart';
import 'package:onlyfavs/widgets/profile_avatar.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  test('lê a mensagem de erro de Purchases/Mine em APIResponse', () async {
    final purchases = PurchaseService(
      apiClient: ApiClient(
        client: MockClient(
          (_) async => jsonResponse({
            'AccessList': [],
            'APIResponse': {'Success': false, 'Message': 'Sessão inválida.'},
          }),
        ),
      ),
    );
    addTearDown(purchases.dispose);

    final result = await purchases.getMine(sessionUserId: 42);
    expect(result.accesses, isEmpty);
    expect(result.error, 'Sessão inválida.');
  });

  testWidgets('mostra o criador, separa por validade e permite renovar', (
    tester,
  ) async {
    final controller = VisibilityDetectorController.instance;
    final interval = controller.updateInterval;
    controller.updateInterval = Duration.zero;
    addTearDown(() => controller.updateInterval = interval);
    final now = DateTime.now().toUtc();
    final activeEnd = now.add(const Duration(days: 20)).toIso8601String();
    final expiredEnd = now.subtract(const Duration(days: 3)).toIso8601String();
    const avatar =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGN4yikCAALZAQOelIxcAAAAAElFTkSuQmCC';
    var loads = 0;
    final purchases = PurchaseService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/OnlyFavs/rest/Purchases/Mine');
          expect(request.url.queryParameters, {'SessionUserId': '42'});
          loads++;
          return jsonResponse({
            'AccessList': [
              {
                'ProfileId': 7,
                'PostId': 0,
                'Title': 'Subscrição',
                'AccountName': 'Leonor Silva',
                'AvatarBinary': avatar,
                'Amount': 9.99,
                'EndsAt': activeEnd,
              },
              {
                'ProfileId': 7,
                'PostId': 45,
                'Title': 'Bastidores da aventura',
                'AccountName': 'Leonor Silva',
                'AvatarBinary': avatar,
                'Amount': 3.99,
                'EndsAt': activeEnd,
              },
              if (loads == 1)
                {
                  'ProfileId': 0,
                  'PostId': 5,
                  'Title': 'Publicação com perfil em falta',
                  'AccountName': 'Perfil',
                  'EndsAt': activeEnd,
                },
              {
                'ProfileId': 7,
                'PostId': 46,
                'Title': 'Diário de criação',
                'Amount': 3.99,
                'EndsAt': loads == 1 ? expiredEnd : activeEnd,
                if (loads == 1) 'RenewalAmount': 4.99,
              },
            ],
            'APIResponse': {'Success': true, 'Message': ''},
          });
        }),
      ),
    );
    final profiles = testProfileService((request) async {
      expect(request.url.queryParameters, {'Id': '7', 'SessionUserId': '42'});
      return jsonResponse({
        'ProfileInfo': testProfile,
        'PostOutput': [
          {
            'PostQuery': {
              'Id': 45,
              'IsVisible': true,
              'Description': 'Conteúdo comprado.',
            },
          },
          {
            'PostQuery': {'Id': 46, 'IsVisible': false},
          },
        ],
      });
    });
    final posts = PostService();
    addTearDown(purchases.dispose);
    addTearDown(profiles.dispose);
    addTearDown(posts.dispose);
    final openedProfiles = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AccessesScreen(
          sessionUserId: 42,
          profileService: profiles,
          postService: posts,
          purchaseService: purchases,
          onOpenProfile: (id) async => openedProfiles.add(id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Os meus acessos'), findsOneWidget);
    expect(find.text('Subscrição'), findsOneWidget);
    expect(find.text('Leonor Silva'), findsNWidgets(2));
    expect(find.text('Diário de criação'), findsNothing);
    expect(
      tester
          .widgetList<ProfileAvatar>(find.byType(ProfileAvatar))
          .take(2)
          .map((widget) => widget.image),
      everyElement(base64Decode(avatar)),
    );
    expect(find.text('Restam 20 dias'), findsAtLeastNWidgets(2));
    await tester.tap(find.text('Ver perfil'));
    await tester.pumpAndSettle();
    expect(openedProfiles, [7]);

    final openPost = find.widgetWithText(FilledButton, 'Ver publicação').first;
    await tester.scrollUntilVisible(openPost, 150);
    await tester.pumpAndSettle();
    await tester.tap(openPost);
    await tester.pumpAndSettle();
    expect(find.text('Conteúdo comprado.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final unavailable = find.text('Perfil do criador indisponível.');
    await tester.scrollUntilVisible(unavailable, 150);
    expect(find.text('Publicação com perfil em falta'), findsOneWidget);
    expect(unavailable, findsOneWidget);

    final history = find.text('Histórico');
    await tester.scrollUntilVisible(history, -150);
    await tester.pumpAndSettle();
    await tester.tap(history);
    await tester.pumpAndSettle();
    expect(find.text('Subscrição'), findsNothing);
    expect(find.text('Diário de criação'), findsOneWidget);
    expect(find.textContaining('Expirado em'), findsOneWidget);
    expect(find.text('Ver publicação'), findsNothing);
    await tester.tap(find.text('Renovar manualmente'));
    await tester.pumpAndSettle();
    final checkout = find.byType(PurchaseScreen);
    expect(tester.widget<PurchaseScreen>(checkout).postId, 46);
    expect(tester.widget<PurchaseScreen>(checkout).amount, 4.99);
    Navigator.of(tester.element(checkout)).pop(true);
    await tester.pumpAndSettle();
    expect(loads, 2);
    final active = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Ativos'),
    );
    expect(active.selected, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
