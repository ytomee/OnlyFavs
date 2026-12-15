import 'dart:async';
import 'dart:convert';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:onlyfavs/models/profile_post.dart';
import 'package:onlyfavs/models/user_profile.dart';
import 'package:onlyfavs/screens/profile_screen.dart';
import 'package:onlyfavs/screens/purchase_screen.dart';
import 'package:onlyfavs/services/api_client.dart';
import 'package:onlyfavs/services/post_service.dart';
import 'package:onlyfavs/theme/app_theme.dart';
import 'package:onlyfavs/widgets/profile_post_card.dart';
import 'package:onlyfavs/widgets/reserved_post_content.dart';

import 'app_test_support.dart';
import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  setUp(useImmediatePostVisibility);

  testWidgets('uma resposta antiga não substitui o perfil mais recente', (
    tester,
  ) async {
    final oldProfile = Completer<http.Response>();
    final currentProfile = Completer<http.Response>();
    final requestedIds = <String>[];
    final profiles = testProfileService((request) async {
      final id = request.url.queryParameters['Id']!;
      requestedIds.add(id);
      return id == '42' ? oldProfile.future : currentProfile.future;
    });
    final posts = PostService();
    addTearDown(profiles.dispose);
    addTearDown(posts.dispose);

    Widget showProfile(int userId) => MaterialApp(
      home: Scaffold(
        body: ProfileScreen(
          userId: userId,
          sessionUserId: 7,
          profileService: profiles,
          postService: posts,
          onTabSelected: (_) {},
        ),
      ),
    );

    await tester.pumpWidget(showProfile(42));
    await tester.pump();
    await tester.pumpWidget(showProfile(7));
    await tester.pump();
    expect(requestedIds, ['42', '7']);

    currentProfile.complete(jsonResponse({'ProfileInfo': testProfile}));
    await tester.pumpAndSettle();
    oldProfile.complete(
      jsonResponse({
        'ProfileInfo': {...testProfile, 'Id': 42, 'Name': 'Perfil anterior'},
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Maria Pinto'), findsOneWidget);
    expect(find.text('Perfil anterior'), findsNothing);
  });

  testWidgets('perfil só substitui os anexos das publicações reservadas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const photo =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGN4yikCAALZAQOelIxcAAAAAElFTkSuQmCC';
    const banner =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGPgFH0KAAEuAQT73RiFAAAAAElFTkSuQmCC';
    final now = DateTime.now().toUtc();
    final commentDate = now.subtract(const Duration(minutes: 6, seconds: 30));
    final postDate = now.subtract(const Duration(days: 24));
    final profiles = testProfileService(
      (_) async => jsonResponse({
        'ProfileInfo': {
          ...testProfile,
          'IsPublic': false,
          'PostPrice': 3.99,
          'Avatar': photo,
          'Banner': banner,
        },
        'PostOutput': [
          {
            'PostQuery': {
              'Id': 3,
              'IsVisible': true,
              'IsAvailableToPurchase': true,
              'Description': 'Uma vista da Serra da Estrela.',
              'ProfilePicture': photo,
              'AccountName': 'Leonor Silva',
              'CreatedOn': postDate.toIso8601String(),
            },
            'Attachments': [
              {'PostId': 3, 'Content': photo},
              {'PostId': 3, 'Content': 'data:image/png;base64,$photo'},
            ],
            'Comments': [
              {
                'PostId': 3,
                'Name': 'Leonor Silva',
                'Content': 'Que vista incrível!',
                'CreatedOn': commentDate.toIso8601String(),
                'IsAuthor': true,
              },
              {
                'PostId': 3,
                'Name': 'João Silva',
                'Content': 'Vale muito a pena.',
              },
            ],
          },
          {
            'PostQuery': {
              'Id': 2,
              'IsVisible': false,
              'IsAvailableToPurchase': true,
              'Description': 'Descrição reservada.',
              'AccountName': 'Autora do post reservado',
              'Likes': 5,
              'IsLikedByMe': true,
            },
            'Attachments': [
              {'PostId': 2, 'Content': photo},
            ],
            'Comments': [
              {
                'PostId': 2,
                'Name': 'Ana Martins',
                'Content': 'Comentário do post reservado.',
              },
            ],
          },
          {
            'PostQuery': {
              'Id': 1,
              'IsVisible': true,
              'Description': 'Outra publicação.',
            },
            'Attachments': [
              {'PostId': 1, 'Content': photo},
            ],
            'Comments': [],
          },
        ],
        'APIResponse': {'Success': true},
      }),
    );
    addTearDown(profiles.dispose);
    final posts = PostService();
    addTearDown(posts.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            userId: 7,
            sessionUserId: 42,
            profileService: profiles,
            postService: posts,
            onTabSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final description = find.text('Uma vista da Serra da Estrela.');
    final gallery = find.byType(PageView).first;
    final reserved = find.byType(ReservedPostContent);
    final reservedLabel = find.text('Conteúdo reservado');
    final lock = find.byIcon(FluentIcons.lock_closed_24_regular);
    final reservedDescription = find.text('Descrição reservada.');
    final buyButtons = find.widgetWithText(
      ElevatedButton,
      'Comprar post - 3,99 €',
    );
    final blur = find.descendant(
      of: reserved,
      matching: find.byType(ImageFiltered),
    );
    final background = find.descendant(of: blur, matching: find.byType(Image));
    expect(reservedLabel, findsOneWidget);
    expect(find.descendant(of: reserved, matching: lock), findsOneWidget);
    expect(find.descendant(of: reserved, matching: buyButtons), findsOneWidget);
    expect(
      (tester.widget<Image>(background).image as MemoryImage).bytes,
      base64Decode(banner),
    );
    expect(
      tester.getBottomLeft(lock).dy,
      lessThan(tester.getTopLeft(reservedLabel).dy),
    );
    expect(
      tester.getTopLeft(buyButtons).dy,
      greaterThan(tester.getBottomLeft(reservedLabel).dy),
    );
    expect(
      tester.getBottomLeft(buyButtons).dy,
      lessThan(tester.getBottomLeft(reserved).dy),
    );
    expect(reservedDescription, findsOneWidget);
    expect(find.text('Autora do post reservado'), findsOneWidget);
    expect(find.byType(PageView), findsNWidgets(2));
    expect(find.byType(Divider), findsNothing);
    expect(find.text('5'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(FluentIcons.heart_24_filled)).color,
      AppTheme.primaryRed,
    );
    expect(find.text('Leonor Silva'), findsOneWidget);
    expect(find.text('há 3 semanas'), findsOneWidget);
    expect(
      tester.getTopLeft(description).dy,
      greaterThan(tester.getBottomLeft(gallery).dy),
    );
    expect(
      tester.getTopLeft(reservedDescription).dy,
      greaterThan(tester.getBottomLeft(reserved).dy),
    );
    final counter = find.text('1 / 2');
    final mediaBounds = tester.getRect(gallery);
    final counterBounds = tester.getRect(counter);
    expect(counterBounds.top, greaterThan(mediaBounds.center.dy));
    expect(counterBounds.bottom, lessThan(mediaBounds.bottom));
    expect(counterBounds.left, greaterThan(mediaBounds.center.dx));
    expect(counterBounds.right, lessThan(mediaBounds.right));
    expect(tester.widget<Text>(counter).style?.color, Colors.white);
    expect(find.text('1 / 1'), findsNothing);

    await tester.ensureVisible(buyButtons);
    await tester.tap(buyButtons);
    await tester.pumpAndSettle();
    expect(find.text('Comprar post'), findsOneWidget);
    expect(reserved, findsOneWidget);
    expect(lock, findsOneWidget);
    expect(buyButtons, findsNothing);
    expect(
      find.text('Acesso a esta publicação durante 1 mês.'),
      findsOneWidget,
    );
    expect(find.text('3,99 €'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));
    expect(find.byType(EditableText), findsNWidgets(4));
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((field) => field.controller.text),
      everyElement(isEmpty),
    );
    final pay = find.widgetWithText(ElevatedButton, 'Realizar pagamento');
    await tester.ensureVisible(pay);
    expect(tester.widget<ElevatedButton>(pay).onPressed, isNotNull);
    final checkout = tester.widget<PurchaseScreen>(find.byType(PurchaseScreen));
    expect(checkout.sessionUserId, 42);
    expect(checkout.postId, 2);
    expect(checkout.amount, 3.99);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(gallery);
    await tester.drag(gallery, const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);

    final commentButtons = find.widgetWithIcon(
      TextButton,
      FluentIcons.comment_24_regular,
    );
    expect(commentButtons, findsNWidgets(3));
    expect(find.byIcon(FluentIcons.heart_24_regular), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.data == '0' &&
            widget.semanticsLabel == '0 gostos',
      ),
      findsNWidgets(2),
    );
    final comments = commentButtons.first;
    expect(
      find.descendant(of: comments, matching: find.text('2')),
      findsOneWidget,
    );
    await tester.ensureVisible(comments);
    await tester.tap(comments);
    await tester.pumpAndSettle();
    expect(find.text('Comentários'), findsOneWidget);
    expect(find.text('Leonor Silva'), findsNWidgets(2));
    expect(description, findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    expect(
      find.descendant(of: gallery, matching: find.byType(Image)),
      findsWidgets,
    );
    expect(commentButtons, findsNothing);
    expect(find.text('2 comentários'), findsOneWidget);
    expect(find.text('João Silva'), findsOneWidget);
    expect(find.text('há 6 minutos'), findsOneWidget);
    final tag = find.text('Autor');
    final authorHeader = find.ancestor(of: tag, matching: find.byType(Wrap));
    expect(tag, findsOneWidget);
    expect(
      find.descendant(of: authorHeader, matching: find.text('Leonor Silva')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: authorHeader, matching: find.text('há 6 minutos')),
      findsOneWidget,
    );
    final authorTile = find.ancestor(
      of: find.text('Que vista incrível!'),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == AppTheme.lightRed,
      ),
    );
    expect(authorTile, findsOneWidget);

    final firstComment = tester.getTopLeft(find.text('Que vista incrível!'));
    final secondComment = tester.getTopLeft(find.text('Vale muito a pena.'));
    expect(firstComment.dy, greaterThan(tester.getBottomLeft(description).dy));
    expect(secondComment.dx, firstComment.dx);
    expect(secondComment.dy, greaterThan(firstComment.dy));
    expect(find.text('Comentário do post reservado.'), findsNothing);
    expect(find.text('Responder'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final reservedComments = commentButtons.at(1);
    expect(
      find.descendant(of: reservedComments, matching: find.text('1')),
      findsOneWidget,
    );
    await tester.ensureVisible(reservedComments);
    await tester.tap(reservedComments);
    await tester.pumpAndSettle();
    expect(reservedDescription, findsOneWidget);
    expect(reserved, findsOneWidget);
    expect(
      (tester.widget<Image>(background).image as MemoryImage).bytes,
      base64Decode(banner),
    );
    expect(find.descendant(of: reserved, matching: buyButtons), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    expect(find.text('Comentário do post reservado.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final emptyComments = commentButtons.last;
    expect(
      find.descendant(of: emptyComments, matching: find.text('0')),
      findsOneWidget,
    );
    await tester.ensureVisible(emptyComments);
    await tester.tap(emptyComments);
    await tester.pumpAndSettle();
    final emptyMessage = find.text(
      'Ainda não há comentários, sê o primeiro a comentar.',
    );
    expect(find.text('Outra publicação.'), findsOneWidget);
    expect(emptyMessage, findsOneWidget);
    expect(find.text('Que vista incrível!'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('conteúdo reservado usa a foto ou o fundo preto sem banner', (
    tester,
  ) async {
    const avatar =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGN4yikCAALZAQOelIxcAAAAAElFTkSuQmCC';
    Future<void> showReserved(String? profilePhoto) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReservedPostContent(
              profile: UserProfile.fromJson({
                ...testProfile,
                'Avatar': profilePhoto,
              }),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await showReserved(avatar);
    final background = find.descendant(
      of: find.byType(ImageFiltered),
      matching: find.byType(Image),
    );
    expect(
      (tester.widget<Image>(background).image as MemoryImage).bytes,
      base64Decode(avatar),
    );

    await showReserved(null);
    expect(find.byType(ImageFiltered), findsNothing);
    final reserved = find.byType(ReservedPostContent);
    final backgroundColor = find.descendant(
      of: reserved,
      matching: find.byType(ColoredBox),
    );
    expect(tester.widget<ColoredBox>(backgroundColor).color, Colors.black);
    expect(tester.takeException(), isNull);
  });

  testWidgets('galeria adapta a altura à foto e mostra retratos inteiros', (
    tester,
  ) async {
    const portrait =
        'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAKCAIAAAAGpYjXAAAAEUlEQVR4nGPgaDiDFTEMdwkAp/dqQUWPiEcAAAAASUVORK5CYII=';
    const tallPortrait =
        'iVBORw0KGgoAAAANSUhEUgAAAAkAAAAQCAIAAABLKsIUAAAAE0lEQVR4nGPgaDiDCzGMyg16OQD1Or9Baa5aWgAAAABJRU5ErkJggg==';
    const landscape =
        'iVBORw0KGgoAAAANSUhEUgAAABAAAAAJCAIAAAC0SDtlAAAAFElEQVR4nGPgaDhDEmIY1TAoNAAAV7W/QTpC570AAAAASUVORK5CYII=';
    final post = ProfilePost.readOutput([
      {
        'PostQuery': {'Id': 3, 'IsVisible': true},
        'Attachments': [
          for (final photo in [portrait, tallPortrait, landscape])
            {'Content': photo},
        ],
      },
    ]).single;
    final ratios = await tester.runAsync(
      () =>
          Future.wait(post.attachments.map((photo) => photo.imageAspectRatio)),
    );
    expect(ratios, [4 / 5, 9 / 16, 16 / 9]);

    final posts = PostService();
    addTearDown(posts.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 300,
              child: ProfilePostCard(
                post: post,
                profile: UserProfile.fromJson(testProfile),
                sessionUserId: 42,
                postService: posts,
                isActive: false,
                onLikePressed: null,
                onCommentsPressed: null,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gallery = find.byType(PageView);
    final image = find.descendant(of: gallery, matching: find.byType(Image));
    expect(tester.getSize(gallery), const Size(300, 375));
    expect(tester.widget<Image>(image).fit, BoxFit.contain);

    await tester.drag(gallery, const Offset(-290, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    expect(tester.getSize(gallery), const Size(300, 400));
    expect(tester.widget<Image>(image).fit, BoxFit.contain);

    await tester.drag(gallery, const Offset(-290, 0));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(tester.getSize(gallery), const Size(300, 168.75));
    expect(tester.takeException(), isNull);
  });

  testWidgets('comentário bloqueia envios repetidos e atualiza o post', (
    tester,
  ) async {
    const postId = 1234567891234567;
    const comment = 'Ótima publicação! & mais 😊';
    var profileLoads = 0;
    var saved = false;
    final profiles = testProfileService((request) async {
      expect(request.url.queryParameters, {'Id': '7', 'SessionUserId': '42'});
      profileLoads++;
      return jsonResponse({
        'ProfileInfo': testProfile,
        'PostOutput': [
          {
            'PostQuery': {
              'Id': postId,
              'IsVisible': true,
              'Description': 'O post da Maria.',
            },
            'Comments': [
              if (saved)
                {'PostId': postId, 'Name': 'Tomás', 'Content': comment},
            ],
          },
        ],
      });
    });
    final firstResponse = Completer<http.Response>();
    final requests = <http.Request>[];
    final posts = PostService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          requests.add(request);
          if (requests.length == 1) return firstResponse.future;
          saved = true;
          return jsonResponse({'Success': true});
        }),
      ),
    );
    addTearDown(profiles.dispose);
    addTearDown(posts.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            userId: 7,
            sessionUserId: 42,
            profileService: profiles,
            postService: posts,
            onTabSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final comments = find.widgetWithIcon(
      TextButton,
      FluentIcons.comment_24_regular,
    );
    await tester.ensureVisible(comments);
    await tester.tap(comments);
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    final send = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Enviar comentário',
    );
    await tester.enterText(input, '   ');
    await tester.pump();
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    expect(requests, isEmpty);

    await tester.enterText(input, ' $comment ');
    await tester.pump();
    await tester.tap(send);
    await tester.tap(send);
    await tester.pump();
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    expect(find.byIcon(FluentIcons.arrow_up_24_regular), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(requests, hasLength(1));
    expect(profileLoads, 1);

    firstResponse.complete(
      jsonResponse({'Success': false, 'Message': 'Comentário recusado.'}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Comentário recusado.'), findsOneWidget);
    expect(tester.widget<TextField>(input).controller?.text, ' $comment ');
    expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    expect(profileLoads, 1);

    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('Comentários'), findsNothing);
    expect(find.text('O post da Maria.'), findsOneWidget);
    expect(find.text('Comentário publicado.'), findsOneWidget);
    expect(
      find.descendant(of: comments, matching: find.text('1')),
      findsOneWidget,
    );
    expect(profileLoads, 2);
    expect(requests, hasLength(2));
    for (final request in requests) {
      expect(request.method, 'POST');
      expect(request.url.path, '/OnlyFavs/rest/Posts/Comment');
      expect(request.url.queryParameters, {
        'SessionUserId': '42',
        'PostId': '$postId',
        'Comment': comment,
      });
      expect(request.body, isEmpty);
    }

    await tester.ensureVisible(comments);
    await tester.tap(comments);
    await tester.pumpAndSettle();
    expect(find.text('1 comentário'), findsOneWidget);
    expect(find.text(comment), findsOneWidget);
    expect(tester.widget<TextField>(input).controller?.text, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gosto usa a contagem confirmada e mostra apenas os erros', (
    tester,
  ) async {
    const postId = 1234567891234567;
    final profiles = testProfileService(
      (_) async => jsonResponse({
        'ProfileInfo': testProfile,
        'PostOutput': [
          {
            'PostQuery': {
              'Id': postId,
              'IsVisible': true,
              'Likes': 4,
              'IsLikedByMe': false,
            },
          },
        ],
      }),
    );
    final requests = <http.Request>[];
    final firstResponse = Completer<http.Response>();
    final posts = PostService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          requests.add(request);
          return switch (requests.length) {
            1 => firstResponse.future,
            2 => jsonResponse({
              'PostId': postId,
              'LikesCount': 0,
              'IsLikedByMe': false,
              'APIResponse': {'Success': true, 'Message': 'Gosto removido.'},
            }),
            _ => jsonResponse({
              'PostId': postId,
              'LikesCount': 99,
              'IsLikedByMe': true,
              'APIResponse': {'Success': false, 'Message': 'Pedido recusado.'},
            }),
          };
        }),
      ),
    );
    addTearDown(profiles.dispose);
    addTearDown(posts.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            userId: 7,
            sessionUserId: 42,
            profileService: profiles,
            postService: posts,
            onTabSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final like = find.widgetWithIcon(TextButton, FluentIcons.heart_24_regular);
    final unlike = find.widgetWithIcon(TextButton, FluentIcons.heart_24_filled);
    expect(find.descendant(of: like, matching: find.text('4')), findsOneWidget);
    await tester.ensureVisible(like);
    await tester.tap(like);
    await tester.tap(like);
    await tester.pump();
    expect(tester.widget<TextButton>(like).onPressed, isNull);
    expect(requests, hasLength(1));
    expect(find.descendant(of: like, matching: find.text('4')), findsOneWidget);
    firstResponse.complete(
      jsonResponse({
        'PostId': postId,
        'LikesCount': 12,
        'IsLikedByMe': true,
        'APIResponse': {'Success': true, 'Message': 'Gosto guardado.'},
      }),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: unlike, matching: find.text('12')),
      findsOneWidget,
    );
    expect(
      tester.widget<Icon>(find.byIcon(FluentIcons.heart_24_filled)).color,
      AppTheme.primaryRed,
    );
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(unlike);
    await tester.pumpAndSettle();
    expect(find.descendant(of: like, matching: find.text('0')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(like);
    await tester.pumpAndSettle();
    expect(find.text('Pedido recusado.'), findsOneWidget);
    expect(find.descendant(of: like, matching: find.text('0')), findsOneWidget);
    expect(unlike, findsNothing);

    for (final request in requests) {
      expect(request.method, 'PUT');
      expect(request.url.path, '/OnlyFavs/rest/Posts/SetLike');
      expect(request.body, isEmpty);
    }
    expect(requests.map((request) => request.url.queryParameters), [
      {
        'SessionUserId': '42',
        'PostId': '$postId',
        'DesiredLike': 'true',
        'LikesCount': '4',
        'IsLikedByMe': 'false',
      },
      {
        'SessionUserId': '42',
        'PostId': '$postId',
        'DesiredLike': 'false',
        'LikesCount': '12',
        'IsLikedByMe': 'true',
      },
      {
        'SessionUserId': '42',
        'PostId': '$postId',
        'DesiredLike': 'true',
        'LikesCount': '0',
        'IsLikedByMe': 'false',
      },
    ]);
  });
}
