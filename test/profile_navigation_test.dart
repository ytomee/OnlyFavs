import 'dart:async';
import 'dart:convert';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:onlyfavs/screens/profile_screen.dart';
import 'package:onlyfavs/screens/purchase_screen.dart';
import 'package:onlyfavs/screens/share_profile_screen.dart';
import 'package:onlyfavs/services/api_client.dart';
import 'package:onlyfavs/services/auth_service.dart';
import 'package:onlyfavs/services/post_service.dart';
import 'package:onlyfavs/services/profile_service.dart';
import 'package:onlyfavs/theme/app_theme.dart';
import 'package:onlyfavs/widgets/profile_avatar.dart';
import 'package:onlyfavs/widgets/profile_banner.dart';
import 'package:onlyfavs/widgets/profile_post_card.dart';
import 'package:onlyfavs/widgets/reserved_post_content.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'app_test_support.dart';
import 'auth_test_support.dart';
import 'profile_test_support.dart';

class _TestQrCamera extends MobileScannerPlatform {
  final captures = StreamController<BarcodeCapture?>.broadcast();

  @override
  Stream<BarcodeCapture?> get barcodesStream => captures.stream;

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    expect(options.formats, [BarcodeFormat.qrCode]);
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(360, 640),
    );
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}

  void scan(String value) => captures.add(
    BarcodeCapture(
      barcodes: [Barcode(format: BarcodeFormat.qrCode, rawValue: value)],
    ),
  );
}

_TestQrCamera _mockQrCamera() {
  final previous = MobileScannerPlatform.instance;
  final camera = _TestQrCamera();
  MobileScannerPlatform.instance = camera;
  addTearDown(() async {
    MobileScannerPlatform.instance = previous;
    await camera.captures.close();
  });
  return camera;
}

Future<void> _openQrScanner(WidgetTester tester) async {
  await tester.tap(find.text('Perfil'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Menu do perfil'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ler QR Code'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    useImmediatePostVisibility();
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
      expect(request.url.queryParameters, {'Id': '10', 'SessionUserId': '10'});
      expect(request.body, isEmpty);
      return jsonResponse({
        'ProfileInfo': {...testProfile, 'Id': 10},
      });
    });
    await mountTestApp(tester, auth: auth, profiles: profiles);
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

  testWidgets(
    'outro perfil só mostra os dados e o próprio mostra os controlos',
    (tester) async {
      final requests = <(int, int)>[];
      final profiles = testProfileService((request) async {
        expect(request.method, 'GET');
        expect(request.body, isEmpty);
        final id = int.parse(request.url.queryParameters['Id']!);
        final sessionId = int.parse(
          request.url.queryParameters['SessionUserId']!,
        );
        requests.add((id, sessionId));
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

      final posts = PostService();
      addTearDown(posts.dispose);
      Widget page(int userId, int sessionUserId) => MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            userId: userId,
            sessionUserId: sessionUserId,
            profileService: profiles,
            postService: posts,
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
      expect(requests, [(42, 7), (7, 7)]);

      // A identidade da sessão é independente do ID do perfil apresentado.
      await tester.pumpWidget(page(7, 99));
      await tester.pumpAndSettle();
      expect(find.text('Maria Pinto'), findsOneWidget);
      expect(find.text('Editar perfil'), findsNothing);
      expect(find.text('Partilhar'), findsNothing);
      expect(requests, [(42, 7), (7, 7), (7, 99)]);
    },
  );

  testWidgets('QR da app abre o perfil protegido como visitante', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
    final camera = _mockQrCamera();
    final requestedIds = <int>[];
    var isSubscribed = false;
    final profiles = testProfileService((request) async {
      final id = int.parse(request.url.queryParameters['Id']!);
      expect(request.url.queryParameters['SessionUserId'], '7');
      if (id == 7) return jsonResponse({'ProfileInfo': testProfile});
      requestedIds.add(id);
      return jsonResponse({
        'ProfileInfo': {
          ...testProfile,
          'Id': id,
          'Name': 'Leonor Silva',
          'Username': 'leonor.cria',
          'IsPublic': false,
          if (id == 42) ...{'MonthlyPrice': 12.5, 'IsSubscribed': isSubscribed},
        },
      });
    });
    await mountTestApp(tester, auth: auth, profiles: profiles);

    await _openQrScanner(tester);
    for (final invalid in [
      'https://exemplo.com/SharedProfile?Id=42',
      '${ProfileService.shareLink(42)}&Id=43',
      '${ProfileService.shareLink(42)}&next=https://exemplo.com',
      '${ProfileService.shareLink(42)}#section',
    ]) {
      camera.scan(invalid);
      await tester.pumpAndSettle();
      expect(
        find.text('Usa um código QR de partilha de perfil do OnlyFavs.'),
        findsOneWidget,
      );
      expect(requestedIds, isEmpty);
    }

    camera.scan(ProfileService.shareLink(42).toString());
    await tester.pumpAndSettle();
    expect(requestedIds, [42]);
    expect(find.text('Perfil do criador'), findsOneWidget);
    expect(find.byTooltip('Menu do perfil'), findsNothing);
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
    expect(find.text('Comprar subscrição'), findsOneWidget);
    expect(find.text('Leonor Silva'), findsOneWidget);
    expect(find.byType(ProfileBanner), findsOneWidget);
    expect(find.byType(ProfileAvatar), findsOneWidget);
    expect(find.text('12,50 €'), findsOneWidget);
    expect(find.text('Número do cartão de teste'), findsOneWidget);
    final pay = find.widgetWithText(ElevatedButton, 'Realizar pagamento');
    await tester.ensureVisible(pay);
    expect(tester.widget<ElevatedButton>(pay).onPressed, isNotNull);
    final checkout = tester.widget<PurchaseScreen>(find.byType(PurchaseScreen));
    expect(checkout.sessionUserId, 7);
    expect(checkout.profile.id, 42);
    expect(checkout.postId, isNull);
    expect(checkout.amount, 12.5);
    expect(requestedIds, [42]);

    isSubscribed = true;
    Navigator.of(tester.element(find.byType(PurchaseScreen))).pop(true);
    await tester.pumpAndSettle();
    expect(requestedIds, [42, 42]);
    expect(find.text('Perfil do criador'), findsOneWidget);
    expect(subscribe, findsNothing);
    expect(find.text('12,50 €'), findsNothing);

    await _openQrScanner(tester);
    camera.scan(ProfileService.shareLink(43).toString());
    await tester.pumpAndSettle();
    expect(requestedIds, [42, 42, 43]);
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
    var loads = 0;
    final reload = Completer<void>();
    final profiles = testProfileService((request) async {
      expect(request.url.path, '/OnlyFavs/rest/Profile/Get');
      final load = ++loads;
      if (load == 2) await reload.future;
      return jsonResponse({
        'ProfileInfo': {...testProfile, 'PublicationCount': 31 + load},
      });
    });
    await mountTestApp(tester, auth: auth, profiles: profiles);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(loads, 1);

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
    await tester.pump();
    expect(loads, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    reload.complete();
    await tester.pumpAndSettle();
    expect(find.text('33 publicações'), findsOneWidget);
    expect(tester.state<ScrollableState>(scrollable).position.pixels, offset);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(loads, 3);
    expect(find.text('34 publicações'), findsOneWidget);
    expect(tester.state<ScrollableState>(scrollable).position.pixels, offset);
    expect(tester.takeException(), isNull);

    // Verifica também a disposição em paisagem num ecrã baixo.
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpAndSettle();
    expect(navbar, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'regista cinco segundos de visualização no perfil e nos comentários',
    (tester) async {
      tester.view.physicalSize = const Size(400, 460);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const postId = 1234567891234567;
      const description = 'Publicação da Leonor.';
      final auth = testAuth((_) async => throw StateError('Pedido inesperado'));
      final camera = _mockQrCamera();
      final profiles = testProfileService((request) async {
        if (request.url.queryParameters['Id'] == '7') {
          return jsonResponse({'ProfileInfo': testProfile});
        }
        expect(request.url.queryParameters, {'Id': '42', 'SessionUserId': '7'});
        return jsonResponse({
          'ProfileInfo': {...testProfile, 'Id': 42},
          'PostOutput': [
            {
              'PostQuery': {
                'Id': 1,
                'IsVisible': false,
                'Description': 'Publicação reservada.',
              },
            },
            {
              'PostQuery': {
                'Id': postId,
                'IsVisible': true,
                'Description': description,
              },
            },
          ],
        });
      });
      final views = <http.Request>[];
      final posts = PostService(
        apiClient: ApiClient(
          client: MockClient((request) async {
            if (request.url.path == '/OnlyFavs/rest/ForYou/Posts') {
              return jsonResponse({
                'APIResponse': {'Success': true},
                'PostList': [],
              });
            }
            views.add(request);
            return jsonResponse({'Success': views.length == 1});
          }),
        ),
      );
      await mountTestApp(tester, auth: auth, profiles: profiles, posts: posts);
      await _openQrScanner(tester);
      camera.scan(ProfileService.shareLink(42).toString());
      await tester.pumpAndSettle();
      expect(find.text('Perfil do criador'), findsOneWidget);

      final post = find.widgetWithText(ProfilePostCard, description);
      final reserved = find.byType(ReservedPostContent);
      await tester.ensureVisible(reserved);
      await tester.pump();
      expect(find.text(description).hitTestable(), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      expect(views, isEmpty);

      await tester.ensureVisible(post);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.ensureVisible(reserved);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(views, isEmpty);

      await tester.ensureVisible(post);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 4999));
      expect(views, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(views, hasLength(1));
      await tester.pump(const Duration(seconds: 6));
      expect(views, hasLength(1));

      await tester.tap(
        find.descendant(
          of: post,
          matching: find.widgetWithIcon(
            TextButton,
            FluentIcons.comment_24_regular,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Comentários'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      final lifecycle =
          tester.binding.lifecycleState ?? AppLifecycleState.resumed;
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(lifecycle),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 6));
      expect(views, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 4999));
      expect(views, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(views, hasLength(2));
      expect(find.byType(SnackBar), findsNothing);
      for (final request in views) {
        expect(request.method, 'POST');
        expect(request.url.path, '/OnlyFavs/rest/Posts/Seen');
        expect(request.url.queryParameters, {
          'SessionUserId': '7',
          'PostId': '$postId',
        });
        expect(request.body, isEmpty);
      }
    },
  );
}
