import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlyfavs/main.dart';
import 'package:onlyfavs/screens/profile_screen.dart';
import 'package:onlyfavs/screens/share_profile_screen.dart';
import 'package:onlyfavs/services/auth_service.dart';
import 'package:onlyfavs/services/profile_service.dart';
import 'package:onlyfavs/theme/app_theme.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode(testUser),
    });
  });

  testWidgets('navbar mantém-se e perfil mostra dados da API, fora da sessão', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode({...testUser, 'Id': 10}),
    });
    var requests = 0;
    final auth = testAuth(
      (_) async => throw StateError('Pedido de autenticação inesperado'),
    );
    final profiles = testProfileService((request) async {
      requests++;
      expect(request.method, 'GET');
      expect(request.url.queryParameters, {'Id': '10'});
      expect(request.body, isEmpty);
      return jsonResponse({
        'ProfileInfo': {...testProfile, 'Id': 10},
      });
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
    expect(requests, 0);
    expect(auth.sessionUserId, 10);

    final navbar = find.byType(BottomNavigationBar);
    expect(
      tester
          .widget<BottomNavigationBar>(navbar)
          .items
          .map((item) => item.label),
      ['Feed', 'Procurar', 'Publicar', 'Perfil'],
    );
    for (final tab in ['Publicar', 'Perfil']) {
      await tester.tap(find.descendant(of: navbar, matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(navbar, findsOneWidget);
    }

    final profile = tester.widget<ProfileScreen>(find.byType(ProfileScreen));
    expect(profile.userId, 10);
    expect(profile.sessionUserId, 10);
    expect(find.text('Maria Pinto'), findsOneWidget);
    expect(find.text('@maria'), findsOneWidget);
    expect(find.text('Tomás'), findsNothing);
    expect(find.text(testProfile['Biography'] as String), findsOneWidget);
    expect(find.text('32 publicações'), findsOneWidget);
    expect(find.text('18 fotografias'), findsOneWidget);
    expect(find.text('9 vídeos'), findsOneWidget);
    final images = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as AssetImage).assetName);
    expect(
      images,
      containsAll(['assets/images/user.png', 'assets/images/banner.jpg']),
    );

    final edit = find.widgetWithText(FilledButton, 'Editar perfil');
    final share = find.widgetWithText(FilledButton, 'Partilhar');
    final configure = find.widgetWithText(
      TextButton,
      'Configurar acesso e preços',
    );
    expect(tester.widget<FilledButton>(edit).onPressed, isNotNull);
    expect(tester.widget<FilledButton>(share).onPressed, isNotNull);
    expect(tester.widget<TextButton>(configure).onPressed, isNotNull);
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(find.byType(ShareProfileScreen), findsOneWidget);
    final link = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(link.semanticsLabel, 'Código QR do perfil de Maria Pinto');
    MethodCall? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') clipboard = call;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final copy = find.text('Copiar ligação do perfil');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(clipboard?.arguments, {
      'text': 'https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/SharedProfile?Id=10',
    });
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(requests, 1);
  });

  testWidgets('a janela do perfil valida e guarda a configuração de acesso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
    final updates = <Map<String, dynamic>>[];
    var failNextSave = true;
    final savedProfile = <String, dynamic>{
      ...testProfile,
      'MonthlyPrice': 8.50,
      'DefaultPostPrice': 4,
    };
    final profiles = testProfileService((request) async {
      if (request.method == 'PUT') {
        expect(request.url.path, '/OnlyFavs/rest/Profile/UpdateAccess');
        if (failNextSave) {
          failNextSave = false;
          return jsonResponse({
            'Message': 'Não foi possível guardar agora.',
          }, 503);
        }
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        updates.add(payload);
        savedProfile['IsPublic'] = payload['IsPublic'];
        if (payload['IsPublic'] == false) {
          savedProfile['MonthlyPrice'] = payload['MonthlyPrice'];
          savedProfile['DefaultPostPrice'] = payload['DefaultPostPrice'];
        }
        return jsonResponse({'Success': true});
      }
      return jsonResponse({'ProfileInfo': savedProfile});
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
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    final navbar = find.byType(BottomNavigationBar);
    final barPosition = tester.getRect(navbar);
    final dialog = find.byType(AlertDialog);
    final configure = find.text('Configurar acesso e preços');
    Future<void> openSettings() async {
      await tester.ensureVisible(configure);
      await tester.tap(configure);
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
    }

    await openSettings();
    final fields = find.descendant(
      of: dialog,
      matching: find.byType(TextFormField),
    );
    expect(fields, findsNothing);
    final protected = find.widgetWithText(
      RadioListTile<bool>,
      'Perfil protegido',
    );
    await tester.ensureVisible(protected);
    await tester.tap(protected);
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(fields.first).controller!.text, '8,50');
    await tester.ensureVisible(fields.first);
    await tester.enterText(fields.first, ' 9,99 ');
    await tester.ensureVisible(fields.last);
    await tester.enterText(fields.last, ' ');
    final save = find.widgetWithText(FilledButton, 'Guardar');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Introduz um preço.'), findsOneWidget);
    expect(updates, isEmpty);
    expect(tester.getRect(navbar), barPosition);
    await tester.enterText(fields.last, ' 3.99 ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível guardar agora.').hitTestable(),
      findsOneWidget,
    );
    expect(updates, isEmpty);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Configuração guardada.'), findsOneWidget);
    expect(dialog, findsNothing);
    final badge = tester.widget<Chip>(
      find.widgetWithText(Chip, 'Perfil protegido'),
    );
    expect(badge.labelStyle?.color, AppTheme.primaryRed);
    expect(badge.backgroundColor, AppTheme.lightRed);
    expect(find.textContaining('Subscrever'), findsNothing);
    await openSettings();
    expect(tester.widget<TextFormField>(fields.first).controller!.text, '9,99');
    expect(tester.widget<TextFormField>(fields.last).controller!.text, '3,99');
    final public = find.widgetWithText(RadioListTile<bool>, 'Perfil público');
    await tester.ensureVisible(public);
    await tester.tap(public);
    await tester.pumpAndSettle();
    expect(fields, findsNothing);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(find.widgetWithText(Chip, 'Perfil público'), findsOneWidget);
    expect(updates, [
      {
        'SessionUserId': 7,
        'Id': 7,
        'IsPublic': false,
        'MonthlyPrice': 9.99,
        'DefaultPostPrice': 3.99,
      },
      {'SessionUserId': 7, 'Id': 7, 'IsPublic': true},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'outro perfil só mostra os dados e o próprio mostra os controlos',
    (tester) async {
      final requestedIds = <int>[];
      final profiles = testProfileService((request) async {
        expect(request.method, 'GET');
        expect(request.body, isEmpty);
        final id = int.parse(request.url.queryParameters['Id']!);
        requestedIds.add(id);
        return jsonResponse({
          'ProfileInfo': {
            ...testProfile,
            'Id': id,
            'Name': id == 7 ? 'Maria Pinto' : 'João Silva',
            'Username': id == 7 ? 'maria' : 'joao',
            'Biography': '',
            'MonthlyPrice': 9.99,
            'PublicationCount': 0,
            'PhotoCount': 0,
            'VideoCount': 0,
          },
        });
      });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        profiles.dispose();
      });

      Widget page(int userId, int sessionUserId) => MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            userId: userId,
            sessionUserId: sessionUserId,
            profileService: profiles,
            onTabSelected: (_) {},
          ),
        ),
      );

      await tester.pumpWidget(page(42, 7));
      await tester.pumpAndSettle();
      expect(find.text('João Silva'), findsOneWidget);
      expect(find.text('@joao'), findsOneWidget);
      expect(find.text('Publicações'), findsOneWidget);
      expect(find.text('Perfil público'), findsOneWidget);
      expect(find.textContaining('Subscrever'), findsNothing);
      expect(find.text('Ainda não há biografia.'), findsOneWidget);
      expect(find.text('Ainda não há publicações.'), findsOneWidget);
      expect(find.text('Editar perfil'), findsNothing);
      expect(find.text('Partilhar'), findsNothing);
      expect(find.text('Configurar acesso e preços'), findsNothing);

      // A mesma página passa a carregar o próprio perfil quando muda o ID.
      await tester.pumpWidget(page(7, 7));
      await tester.pumpAndSettle();
      expect(find.text('Maria Pinto'), findsOneWidget);
      expect(find.text('João Silva'), findsNothing);
      expect(find.text('As minhas publicações'), findsOneWidget);
      expect(find.text('Editar perfil'), findsOneWidget);
      expect(find.text('Partilhar'), findsOneWidget);
      expect(requestedIds, [42, 7]);

      // A identidade da sessão é independente do ID do perfil apresentado.
      await tester.pumpWidget(page(7, 99));
      await tester.pumpAndSettle();
      expect(find.text('Maria Pinto'), findsOneWidget);
      expect(find.text('Editar perfil'), findsNothing);
      expect(find.text('Partilhar'), findsNothing);
      expect(requestedIds, [42, 7]);
    },
  );

  testWidgets('ligação partilhada abre o perfil protegido como visitante', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
    final requestedIds = <int>[];
    final profiles = testProfileService((request) async {
      final id = int.parse(request.url.queryParameters['Id']!);
      requestedIds.add(id);
      return jsonResponse({
        'ProfileInfo': {
          ...testProfile,
          'Id': id,
          'Name': 'Leonor Silva',
          'Username': 'leonor.cria',
          'IsPublic': false,
          if (id == 42) 'MonthlyPrice': 12.5,
        },
      });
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

    final openShared = find.text('Abrir perfil partilhado');
    final open = find.widgetWithText(FilledButton, 'Abrir');
    final linkField = find.byType(TextFormField);
    await tester.tap(openShared);
    await tester.pumpAndSettle();
    await tester.enterText(
      linkField,
      'https://exemplo.com/SharedProfile?Id=42',
    );
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(
      find.text('Introduz uma ligação de perfil do OnlyFavs.'),
      findsOneWidget,
    );
    expect(requestedIds, isEmpty);

    await tester.enterText(linkField, ProfileService.shareLink(42).toString());
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(requestedIds, [42]);
    expect(find.text('Perfil do criador'), findsOneWidget);
    expect(find.text('Leonor Silva'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image == const AssetImage('assets/images/user.png'),
      ),
      findsOneWidget,
    );
    final badge = tester.widget<Chip>(
      find.widgetWithText(Chip, 'Perfil protegido'),
    );
    expect(badge.labelStyle?.color, AppTheme.primaryRed);
    expect(badge.backgroundColor, AppTheme.lightRed);
    expect(find.text('12,50 €'), findsOneWidget);
    expect(find.text('Publicações reservadas'), findsOneWidget);
    expect(find.text('Conteúdo reservado'), findsOneWidget);
    expect(find.text('Editar perfil'), findsNothing);

    final subscribe = find.widgetWithText(
      ElevatedButton,
      'Subscrever por 12,50 €',
    );
    await tester.ensureVisible(subscribe);
    await tester.tap(subscribe);
    await tester.pumpAndSettle();
    expect(
      find.text('As subscrições ainda não estão disponíveis.'),
      findsOneWidget,
    );

    final navbar = find.byType(BottomNavigationBar);
    await tester.tap(find.descendant(of: navbar, matching: find.text('Feed')));
    await tester.pumpAndSettle();
    await tester.tap(openShared);
    await tester.pumpAndSettle();
    await tester.enterText(linkField, ProfileService.shareLink(43).toString());
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(requestedIds, [42, 43]);
    expect(find.text('Conteúdo reservado'), findsOneWidget);
    expect(find.textContaining('Subscrever por'), findsNothing);
    expect(
      find.text('A subscrição ainda não está disponível para este perfil.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('perfil faz scroll sem mover a navbar e mantém a posição', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = testAuth((_) async => jsonResponse({}));
    final profiles = testProfileService(
      (_) async => jsonResponse({'ProfileInfo': testProfile}),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
      profiles.dispose();
    });
    await tester.pumpWidget(
      OnlyFavsApp(authService: auth, profileService: profiles),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();

    final navbar = find.byType(BottomNavigationBar);
    final navbarPosition = tester.getRect(navbar);
    final scrollable = find.descendant(
      of: find.byType(ProfileScreen),
      matching: find.byType(Scrollable),
    );
    final scrollState = tester.state<ScrollableState>(scrollable);
    expect(scrollState.position.physics, isA<ClampingScrollPhysics>());

    await tester.drag(scrollable, const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(tester.getRect(navbar), navbarPosition);
    expect(
      find.text('As publicações vão aparecer aqui.').hitTestable(),
      findsOneWidget,
    );
    final offset = scrollState.position.pixels;
    expect(offset, greaterThan(0));
    // Tentar ultrapassar o fim mantém o conteúdo dentro dos seus limites.
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(scrollState.position.pixels, scrollState.position.maxScrollExtent);
    expect(tester.getRect(navbar), navbarPosition);

    await tester.tap(find.text('Feed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(scrollState.position.pixels, offset);
    expect(tester.takeException(), isNull);

    // Verifica também a disposição em paisagem num ecrã baixo.
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpAndSettle();
    expect(navbar, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
