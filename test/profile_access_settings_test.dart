import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:onlyfavs/services/auth_service.dart';
import 'package:onlyfavs/theme/app_theme.dart';

import 'app_test_support.dart';
import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  setUp(() {
    useImmediatePostVisibility();
    FlutterSecureStorage.setMockInitialValues({
      AuthService.userKey: jsonEncode(testUser),
    });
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
    await mountTestApp(tester, auth: auth, profiles: profiles);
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
}
