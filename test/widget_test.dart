import 'dart:async';
import 'dart:convert';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:onlyfavs/screens/home_screen.dart';
import 'package:onlyfavs/screens/login_screen.dart';
import 'package:onlyfavs/screens/profile_screen.dart';
import 'package:onlyfavs/screens/welcome_screen.dart';
import 'package:onlyfavs/services/api_client.dart';
import 'package:onlyfavs/services/auth_service.dart';
import 'package:onlyfavs/services/post_service.dart';
import 'package:onlyfavs/widgets/profile_post_card.dart';

import 'app_test_support.dart';
import 'auth_test_support.dart';
import 'profile_test_support.dart';

Future<void> openApp(
  WidgetTester tester,
  AuthService auth, {
  Future<http.Response> Function(http.Request)? postHandler,
}) async {
  final profiles = testProfileService(
    (_) async => jsonResponse({'ProfileInfo': testProfile}),
  );
  final posts = PostService(
    apiClient: ApiClient(
      client: MockClient(
        postHandler ??
            (_) async => jsonResponse({
              'PostList': [],
              'APIResponse': {'Success': true},
            }),
      ),
    ),
  );
  await mountTestApp(tester, auth: auth, profiles: profiles, posts: posts);
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('sem User abre boas-vindas e valida o login', (tester) async {
    var requests = 0;
    final auth = testAuth((_) async {
      requests++;
      return jsonResponse({});
    });
    await openApp(tester, auth);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);
    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('LOGIN'));
    await tester.tap(find.text('LOGIN'));
    await tester.pumpAndSettle();
    expect(find.text('Introduz o teu email.'), findsOneWidget);
    expect(find.text('Introduz a tua palavra-passe.'), findsOneWidget);
    expect(requests, 0);
  });

  testWidgets('receber User abre Home; sair impede voltar à conta', (
    tester,
  ) async {
    var requests = 0;
    final response = Completer<http.Response>();
    final auth = testAuth((request) async {
      requests++;
      expect(request.url.path, endsWith('/Users/Login'));
      return response.future;
    });
    await openApp(tester, auth);
    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'tomas@exemplo.com');
    await tester.enterText(find.byType(TextField).at(1), 'palavra-passe');
    final submit = find.widgetWithText(ElevatedButton, 'LOGIN');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
    expect(requests, 1);
    response.complete(jsonResponse({'User': testUser}));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Para ti'), findsOneWidget);
    expect(find.text('Ainda não há publicações.'), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(tester.widget<ProfileScreen>(find.byType(ProfileScreen)).userId, 7);
    await tester.tap(find.text('Feed'));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
    expect(find.text('Sair da conta'), findsNothing);
    expect(find.text('Abrir perfil partilhado'), findsNothing);
    expect(find.byTooltip('Menu do perfil'), findsNothing);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu do perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Acessos'), findsOneWidget);
    expect(find.text('Ler QR Code'), findsOneWidget);
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(navigator.canPop(), isFalse);
    expect(auth.token, isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  testWidgets('User guardado reabre a Home sem rede', (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode(testUser),
    });
    var requests = 0;
    final auth = testAuth((_) async {
      requests++;
      throw http.ClientException('Sem rede');
    });
    await openApp(
      tester,
      auth,
      postHandler: (_) async => throw http.ClientException('Sem rede'),
    );
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Para ti'), findsOneWidget);
    expect(find.text('Tentar novamente'), findsOneWidget);
    expect(auth.token, isNotNull);
    expect(requests, 0);
  });

  testWidgets('Para ti apresenta PostList e permite gostar e comentar', (
    tester,
  ) async {
    useImmediatePostVisibility();
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode(testUser),
    });
    final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
    const postId = 1234567891234567;
    var loads = 0;
    var liked = false;
    var commented = false;
    const existingComment = {'Name': 'Rita', 'Content': 'Que bom!'};
    await openApp(
      tester,
      auth,
      postHandler: (request) async {
        expect(request.url.queryParameters['SessionUserId'], '7');
        switch (request.url.path) {
          case '/OnlyFavs/rest/ForYou/Posts':
            expect(request.method, 'GET');
            expect(request.url.queryParameters, {'SessionUserId': '7'});
            if (++loads == 1) {
              return jsonResponse({
                'APIResponse': {
                  'Success': false,
                  'Message': 'Feed indisponível.',
                },
              });
            }
            return jsonResponse({
              'PostList': [
                {
                  'PostQuery': {
                    'Id': postId,
                    'AccountName': 'Rita',
                    'Description': 'Uma publicação no feed',
                    'CreatedOn': '2026-01-01T10:00:00Z',
                    'IsVisible': true,
                    'Likes': liked ? 5 : 4,
                    'IsLikedByMe': liked,
                  },
                  'Comments': [
                    existingComment,
                    if (commented) {'Name': 'Tomás', 'Content': 'Gostei!'},
                  ],
                },
                {
                  'PostQuery': {
                    'Id': 12,
                    'AccountName': 'Maria',
                    'IsVisible': false,
                    'IsAvailableToPurchase': true,
                  },
                  'Attachments': [
                    {'PostId': 12, 'Content': 'AAAA'},
                  ],
                },
              ],
              'APIResponse': {'Success': true},
            });
          case '/OnlyFavs/rest/Posts/SetLike':
            expect(request.method, 'PUT');
            expect(request.url.queryParameters['PostId'], '$postId');
            expect(request.url.queryParameters['DesiredLike'], 'true');
            liked = true;
            return jsonResponse({
              'PostId': postId,
              'LikesCount': 5,
              'IsLikedByMe': true,
              'APIResponse': {'Success': true},
            });
          case '/OnlyFavs/rest/Posts/Comment':
            expect(request.method, 'POST');
            expect(request.url.queryParameters['PostId'], '$postId');
            expect(request.url.queryParameters['Comment'], 'Gostei!');
            commented = true;
            return jsonResponse({'Success': true});
          default:
            throw StateError('Pedido inesperado: ${request.url.path}');
        }
      },
    );

    expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isTrue);
    expect(find.text('Feed indisponível.'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    final cards = find.byType(ProfilePostCard);
    expect(
      tester
          .widgetList<ProfilePostCard>(cards)
          .map((card) => card.post.accountName),
      ['Rita', 'Maria'],
    );
    expect(find.text('Conteúdo reservado'), findsOneWidget);
    expect(
      tester.widget<ProfilePostCard>(cards.last).post.attachments,
      isEmpty,
    );

    final first = find.widgetWithText(
      ProfilePostCard,
      'Uma publicação no feed',
    );
    await tester.tap(
      find.descendant(of: first, matching: find.byTooltip('Gostar')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<ProfilePostCard>(first).post.likesCount, 5);
    await tester.tap(
      find.descendant(
        of: first,
        matching: find.widgetWithIcon(
          TextButton,
          FluentIcons.comment_24_regular,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Que bom!'), findsOneWidget);
    expect(
      tester
          .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
          .currentIndex,
      0,
    );
    await tester.enterText(find.byType(TextField), 'Gostei!');
    await tester.pump();
    await tester.tap(find.byTooltip('Enviar comentário'));
    await tester.pumpAndSettle();
    expect(find.text('Para ti'), findsOneWidget);
    expect(tester.widget<ProfilePostCard>(first).post.comments, hasLength(2));
    expect(loads, 3);
  });

  testWidgets('puxar Para ti a partir do topo volta a pedir as publicações', (
    tester,
  ) async {
    useImmediatePostVisibility();
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode(testUser),
    });

    final refresh = Completer<http.Response>();
    var loads = 0;
    await openApp(
      tester,
      testAuth((_) async => throw StateError('Pedido inesperado')),
      postHandler: (request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/OnlyFavs/rest/ForYou/Posts');
        expect(request.url.queryParameters, {'SessionUserId': '7'});
        if (++loads > 1) return refresh.future;
        return jsonResponse({
          'PostList': [
            for (var index = 1; index <= 16; index++)
              {
                'PostQuery': {
                  'Id': index,
                  'IsVisible': true,
                  'Description': 'Publicação $index',
                },
              },
          ],
          'APIResponse': {'Success': true},
        });
      },
    );

    final feed = find.byType(CustomScrollView);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    await tester.drag(feed, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.drag(feed, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(position.minScrollExtent));
    expect(loads, 1);

    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();
    await tester.drag(feed, const Offset(0, 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(loads, 2);
    expect(find.text('Publicação 1'), findsOneWidget);

    refresh.complete(
      jsonResponse({
        'PostList': [
          {
            'PostQuery': {
              'Id': 17,
              'IsVisible': true,
              'Description': 'Nova publicação no feed',
            },
          },
        ],
        'APIResponse': {'Success': true},
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nova publicação no feed'), findsOneWidget);
    expect(find.text('Publicação 1'), findsNothing);
    expect(loads, 2);
  });

  testWidgets('password errada mantém o ecrã de login', (tester) async {
    final auth = testAuth(
      (_) async => jsonResponse({'Message': 'Credenciais incorretas'}, 401),
    );
    await openApp(tester, auth);
    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'tomas@exemplo.com');
    await tester.enterText(find.byType(TextField).at(1), 'errada');
    await tester.ensureVisible(find.text('LOGIN'));
    await tester.tap(find.text('LOGIN'));
    await tester.pumpAndSettle();
    expect(find.text('Email ou palavra-passe incorretos.'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('o formulário envia a palavra-passe sem espaços nas pontas', (
    tester,
  ) async {
    final auth = testAuth((request) async {
      expect(jsonDecode(request.body), {
        'Email': 'tomas@exemplo.com',
        'Password': 'palavra-passe',
      });
      return jsonResponse({'User': testUser});
    });
    await openApp(tester, auth);
    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), ' TOMAS@exemplo.com ');
    await tester.enterText(find.byType(TextField).at(1), ' palavra-passe ');
    final submit = find.widgetWithText(ElevatedButton, 'LOGIN');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('registo vazio não faz pedidos ao servidor', (tester) async {
    var requests = 0;
    final auth = testAuth((_) async {
      requests++;
      return jsonResponse({});
    });
    await openApp(tester, auth);
    await tester.tap(find.text('Criar conta'));
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(ElevatedButton, 'Criar conta');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('Introduz o teu nome.'), findsOneWidget);
    expect(find.text('Introduz o teu nome de utilizador.'), findsOneWidget);
    expect(find.text('Introduz o teu email.'), findsOneWidget);
    expect(find.text('Introduz a tua palavra-passe.'), findsOneWidget);
    expect(find.text('Confirma a tua palavra-passe.'), findsOneWidget);
    expect(requests, 0);
  });

  testWidgets('criar conta envia os dados e regressa ao login', (tester) async {
    var requests = 0;
    final response = Completer<http.Response>();
    final auth = testAuth((request) async {
      requests++;
      expect(request.url.path, endsWith('/Users/Register'));
      expect(jsonDecode(request.body), {
        'Name': 'Tomás',
        'Username': 'tomas',
        'Email': 'tomas@exemplo.com',
        'Password': 'palavra-passe',
      });
      return response.future;
    });
    await openApp(tester, auth);
    await tester.tap(find.text('Criar conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), ' Tomás ');
    await tester.enterText(find.byType(TextField).at(1), ' tomas ');
    await tester.enterText(find.byType(TextField).at(2), ' TOMAS@exemplo.com ');
    await tester.enterText(find.byType(TextField).at(3), ' palavra-passe ');
    await tester.enterText(find.byType(TextField).at(4), 'palavra-passe');
    final submit = find.widgetWithText(ElevatedButton, 'Criar conta');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();

    expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
    expect(requests, 1);

    response.complete(jsonResponse({}));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Conta criada com sucesso.'), findsOneWidget);
    expect(auth.user, isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });
}
