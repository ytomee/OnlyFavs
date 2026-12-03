import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:onlyfavs/main.dart';
import 'package:onlyfavs/screens/profile_screen.dart';
import 'package:onlyfavs/services/auth_service.dart';

import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  testWidgets('Procurar usa GetUsers para a lista inicial e para os resultados', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode(testUser),
    });
    final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
    final queries = <String>[];
    final previousSearch = Completer<http.Response>();
    const avatarContent =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGPgbkgBAAGJAPApLaNKAAAAAElFTkSuQmCC';
    final leonor = {
      'Id': 42,
      'Name': 'Leonor Silva',
      'Username': 'leonor.cria',
    };
    http.Response searchResponse(List<Map<String, dynamic>> users) =>
        jsonResponse({
          'APIResponse': {'Success': true, 'Message': ''},
          'UsersList': users,
        });
    final profiles = testProfileService((request) async {
      expect(request.method, 'GET');
      expect(request.body, isEmpty);
      if (request.url.path.endsWith('/Get')) {
        expect(request.url.queryParameters, {'Id': '42', 'SessionUserId': '7'});
        return jsonResponse({
          'ProfileInfo': {...testProfile, ...leonor, 'IsPublic': false},
        });
      }
      expect(request.url.path, '/OnlyFavs/rest/Search/GetUsers');
      expect(request.url.queryParameters['SessionUserId'], '7');
      final query = request.url.queryParameters['Query']!;
      queries.add(query);
      return switch (query) {
        '' => searchResponse([
          testProfile,
          for (var i = 1; i <= 16; i++)
            {
              'Id': 100 + i,
              'Name': 'Criador $i',
              'Username': '@criador$i',
              if (i == 1) 'Content': avatarContent,
              if (i == 3) 'Content': '!',
            },
        ]),
        'leo' => previousSearch.future,
        'leonor' => searchResponse([leonor]),
        'sem resultados' => searchResponse([]),
        'erro' => jsonResponse({
          'APIResponse': {
            'Success': false,
            'Message': 'Pesquisa indisponível.',
          },
        }),
        _ => throw StateError('Pesquisa inesperada: $query'),
      };
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
      profiles.dispose();
    });
    await tester.pumpWidget(
      OnlyFavsApp(authService: auth, profileService: profiles),
    );
    await tester.pumpAndSettle();
    expect(queries, isEmpty);

    final navbar = find.byType(BottomNavigationBar);
    await tester.tap(
      find.descendant(of: navbar, matching: find.text('Procurar')),
    );
    await tester.pumpAndSettle();
    expect(queries, ['']);
    expect(find.text('Nome ou nome de utilizador'), findsOneWidget);
    expect(find.text('Criador 1'), findsOneWidget);
    expect(find.text('criador1'), findsOneWidget);
    expect(find.text('@criador1'), findsNothing);
    expect(find.text('Maria Pinto'), findsNothing);
    CircleAvatar avatarFor(String name) => tester.widget<CircleAvatar>(
      find.descendant(
        of: find.widgetWithText(ListTile, name),
        matching: find.byType(CircleAvatar),
      ),
    );
    final avatarImage = avatarFor('Criador 1').foregroundImage as ResizeImage;
    expect(
      (avatarImage.imageProvider as MemoryImage).bytes,
      base64Decode(avatarContent),
    );
    expect(avatarFor('Criador 2').foregroundImage, isNull);
    expect(avatarFor('Criador 3').foregroundImage, isNull);
    expect(
      avatarFor('Criador 2').backgroundImage,
      const AssetImage('assets/images/user.png'),
    );
    expect(
      tester.getTopLeft(find.byWidget(avatarFor('Criador 1'))).dx,
      lessThan(tester.getTopLeft(find.text('Criador 1')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Criador 1')).dy,
      lessThan(tester.getTopLeft(find.text('criador1')).dy),
    );
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Criador 1')).onTap,
      isNotNull,
    );
    final field = find.byType(TextField);
    final fieldPosition = tester.getTopLeft(field);
    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.text('Criador 15'),
      220,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Criador 15').hitTestable(), findsOneWidget);
    expect(find.text('Criador 16'), findsNothing);
    expect(tester.getTopLeft(field), fieldPosition);

    await tester.enterText(field, 'l');
    await tester.pump(const Duration(milliseconds: 200));
    expect(queries, ['']);
    await tester.enterText(field, 'leo');
    await tester.pump(const Duration(milliseconds: 300));
    expect(queries, ['', 'leo']);
    await tester.enterText(field, ' leonor ');
    await tester.pumpAndSettle();
    expect(queries, ['', 'leo', 'leonor']);
    expect(find.text('leonor.cria'), findsOneWidget);
    previousSearch.complete(
      searchResponse([
        {'Id': 80, 'Name': 'Resultado antigo', 'Username': 'leo'},
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Resultado antigo'), findsNothing);

    await tester.tap(find.text('Leonor Silva'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil do criador'), findsOneWidget);
    expect(tester.widget<ProfileScreen>(find.byType(ProfileScreen)).userId, 42);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('leonor.cria'), findsOneWidget);

    await tester.enterText(field, 'sem resultados');
    await tester.pumpAndSettle();
    expect(find.text('Não foram encontrados utilizadores.'), findsOneWidget);
    await tester.enterText(field, 'erro');
    await tester.pumpAndSettle();
    expect(find.text('Pesquisa indisponível.'), findsOneWidget);
    await tester.tap(find.byTooltip('Limpar pesquisa'));
    await tester.pumpAndSettle();
    expect(queries, ['', 'leo', 'leonor', 'sem resultados', 'erro', '']);
    expect(find.text('Criador 1').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
