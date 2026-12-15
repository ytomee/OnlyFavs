import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:onlyfavs/main.dart';
import 'package:onlyfavs/screens/publish_screen.dart';
import 'package:onlyfavs/services/api_client.dart';
import 'package:onlyfavs/services/auth_service.dart';
import 'package:onlyfavs/services/post_service.dart';
import 'package:onlyfavs/theme/app_theme.dart';
import 'package:onlyfavs/widgets/primary_button.dart';

import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  testWidgets(
    'Publicar preserva o rascunho e recarrega o perfil após sucesso',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      FlutterSecureStorage.setMockInitialValues({
        AuthService.userKey: jsonEncode(testUser),
      });
      final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
      var profileLoads = 0;
      final profiles = testProfileService((request) async {
        expect(request.url.path, '/OnlyFavs/rest/Profile/Get');
        expect(request.url.queryParameters, {'Id': '7', 'SessionUserId': '7'});
        profileLoads++;
        return jsonResponse({
          'ProfileInfo': {
            ...testProfile,
            'PublicationCount': 31 + profileLoads,
          },
        });
      });
      final firstResponse = Completer<http.Response>();
      final requests = <http.Request>[];
      final posts = PostService(
        apiClient: ApiClient(
          client: MockClient((request) async {
            if (request.url.path == '/OnlyFavs/rest/ForYou/Posts') {
              return jsonResponse({
                'APIResponse': {'Success': true},
                'PostList': [],
              });
            }
            requests.add(request);
            return requests.length == 1
                ? firstResponse.future
                : jsonResponse({'Success': true, 'Message': ''});
          }),
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        auth.dispose();
        profiles.dispose();
        posts.dispose();
      });
      await tester.pumpWidget(
        OnlyFavsApp(
          authService: auth,
          profileService: profiles,
          postService: posts,
        ),
      );
      await tester.pumpAndSettle();
      final navigation = find.byType(BottomNavigationBar);
      final publishTab = find.descendant(
        of: navigation,
        matching: find.text('Publicar'),
      );
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('32 publicações'), findsOneWidget);
      await tester.tap(find.text('Feed'));
      await tester.pumpAndSettle();
      await tester.tap(publishTab);
      await tester.pumpAndSettle();

      expect(find.text('Nova publicação'), findsOneWidget);
      final description = find.byType(TextField);
      expect(description, findsOneWidget);
      expect(
        tester.widget<TextField>(description).decoration?.labelText,
        'Descrição',
      );
      await tester.enterText(description, 'A descrição');
      final options = find.byType(ChoiceChip);
      final public = find.widgetWithText(ChoiceChip, 'Público');
      expect(
        tester
            .widgetList<ChoiceChip>(options)
            .map((chip) => (chip.label as Text).data),
        ['Subscrição + compra individual', 'Só subscrição', 'Público'],
      );
      expect(tester.widget<ChoiceChip>(options.first).selected, isTrue);
      await tester.ensureVisible(public);
      await tester.tap(public);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(public).selected, isTrue);
      expect(
        tester.widgetList<ChoiceChip>(options).where((chip) => chip.selected),
        hasLength(1),
      );

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Para ti'), findsOneWidget);
      await tester.tap(publishTab);
      await tester.pumpAndSettle();
      expect(find.text('A descrição'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(public).selected, isTrue);

      final publish = find.byType(PrimaryButton);
      await tester.ensureVisible(publish);
      await tester.tap(publish);
      await tester.tap(publish);
      await tester.pumpAndSettle();
      expect(tester.widget<PrimaryButton>(publish).text, 'Publicar');
      expect(tester.widget<PrimaryButton>(publish).onPressed, isNull);
      expect(requests, hasLength(1));
      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/OnlyFavs/rest/Posts/Create');
      expect(jsonDecode(requests.single.body), {
        'SessionUserId': 7,
        'Description': 'A descrição',
        'VisibilityId': 1,
        'AccessMode': 1,
        'Attachments': [],
      });

      firstResponse.complete(
        jsonResponse({'Success': false, 'Message': 'Não foi possível gravar.'}),
      );
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível gravar.'), findsOneWidget);
      expect(profileLoads, 1);
      expect(
        tester.widget<TextField>(description).controller?.text,
        'A descrição',
      );
      expect(tester.widget<ChoiceChip>(public).selected, isTrue);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(publish);
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      expect(requests.last.body, requests.first.body);
      expect(find.text('Publicação criada.'), findsOneWidget);
      expect(find.text('O meu perfil'), findsOneWidget);
      expect(find.text('33 publicações'), findsOneWidget);
      expect(profileLoads, 2);

      await tester.tap(publishTab);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(description).controller?.text, isEmpty);
      expect(tester.widget<ChoiceChip>(options.first).selected, isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('O meu perfil'), findsOneWidget);
      expect(profileLoads, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('limita a três anexos mesmo se a galeria devolver mais', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickMedia');
      expect(call.arguments['limit'], 3);
      return ['/a.jpg', '/b.jpg', '/c.mp4', '/d.mov'];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final posts = PostService();
    addTearDown(posts.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: PublishScreen(
            sessionUserId: 7,
            postService: posts,
            onPublished: () {},
          ),
        ),
      ),
    );
    final add = find.widgetWithText(TextButton, 'Adicionar fotos ou vídeos');
    expect(find.text('0 / 3'), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('Fotografia'), findsNWidgets(2));
    expect(find.text('Vídeo'), findsOneWidget);
    expect(tester.widget<TextButton>(add).onPressed, isNull);

    await tester.tap(find.byTooltip('Remover c.mp4'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Vídeo'), findsNothing);
    expect(tester.widget<TextButton>(add).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  test('envia três anexos em Base64 pela ordem escolhida', () async {
    final photo = Uint8List.fromList([0xff, 0xd8, 0xff]);
    final video = Uint8List.fromList([1, 2, 3]);
    final files = [
      XFile.fromData(photo, path: 'a.jpg'),
      XFile.fromData(video, path: 'b.mp4'),
      XFile.fromData(photo, path: 'c.jpg'),
    ];
    var requests = 0;
    final posts = PostService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          requests++;
          expect(jsonDecode(request.body), {
            'SessionUserId': 7,
            'Description': 'Bastidores',
            'VisibilityId': 2,
            'AccessMode': 2,
            'Attachments': [
              {'MimeType': 'image/jpeg', 'ContentBase64': base64Encode(photo)},
              {'MimeType': 'video/mp4', 'ContentBase64': base64Encode(video)},
              {'MimeType': 'image/jpeg', 'ContentBase64': base64Encode(photo)},
            ],
          });
          return jsonResponse({'Success': true, 'Message': ''});
        }),
      ),
    );
    addTearDown(posts.dispose);

    final published = await posts.createPost(
      sessionUserId: 7,
      description: ' Bastidores ',
      visibilityId: 2,
      attachments: files,
    );
    expect(published['success'], isTrue);

    final rejected = await posts.createPost(
      sessionUserId: 7,
      description: 'Bastidores',
      visibilityId: 2,
      attachments: [...files, files.first],
    );
    expect(rejected['success'], isFalse);
    expect(requests, 1);
  });
}
