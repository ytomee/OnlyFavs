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
import 'package:onlyfavs/main.dart';
import 'package:onlyfavs/models/profile_post.dart';
import 'package:onlyfavs/models/user_profile.dart';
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
import 'package:visibility_detector/visibility_detector.dart';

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
    BarcodeCapture(barcodes: [
      Barcode(format: BarcodeFormat.qrCode, rawValue: value),
    ]),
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
    final controller = VisibilityDetectorController.instance;
    final updateInterval = controller.updateInterval;
    controller.updateInterval = Duration.zero;
    addTearDown(() => controller.updateInterval = updateInterval);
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
    final firstSave = Completer<http.Response>();
    var saveRequests = 0;
    final savedProfile = <String, dynamic>{
      ...testProfile,
      'MonthlyPrice': 8.50,
      'DefaultPostPrice': 4,
    };
    final profiles = testProfileService((request) async {
      if (request.method == 'PUT') {
        expect(request.url.path, '/OnlyFavs/rest/Profile/UpdateAccess');
        saveRequests++;
        if (saveRequests == 1) return firstSave.future;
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
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    expect(saveRequests, 1);
    firstSave.complete(
      jsonResponse({'Message': 'Não foi possível guardar agora.'}, 503),
    );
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
          if (id == 42) ...{
            'MonthlyPrice': 12.5,
            'IsSubscribed': isSubscribed,
          },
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
      tester.widgetList<EditableText>(find.byType(EditableText)).map(
        (field) => field.controller.text,
      ),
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
