import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:onlyfavs/models/profile_post.dart';
import 'package:onlyfavs/models/user_profile.dart';

import 'auth_test_support.dart';
import 'profile_test_support.dart';

void main() {
  test('GET envia os dois IDs e lê o perfil e as publicações', () async {
    final service = testProfileService((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/OnlyFavs/rest/Profile/Get');
      expect(request.url.queryParameters, {'Id': '7', 'SessionUserId': '42'});
      expect(request.body, isEmpty);
      return jsonResponse({
        'ProfileInfo': {
          ...testProfile,
          'Avatar': 'AQID',
          'Banner': 'BAUG',
          'IsSubscribed': true,
        },
        'PostOutput': [
          {
            'PostQuery': {
              'Id': 1234567891234567,
              'Description': 'Vista da serra',
              'ProfilePicture': 'BAUG',
              'AccountName': 'Maria Pinto',
              'CreatedOn': '2014-12-31T23:59:59.938Z',
              'IsAvailableToPurchase': false,
              'IsVisible': true,
              'Likes': 12,
              'IsLikedByMe': true,
            },
            'Attachments': [
              {'PostId': 1234567891234567, 'Content': 'AQID'},
            ],
            'Comments': [
              {
                'PostId': 1234567891234567,
                'Name': 'Ana Martins',
                'Content': 'Que vista incrível!',
                'CreatedOn': '2015-01-01T12:00:00Z',
              },
            ],
          },
        ],
        'APIResponse': {'Success': true},
      });
    });
    addTearDown(service.dispose);
    final result = await service.getProfile(userId: 7, sessionUserId: 42);
    expect(result['success'], isTrue);
    final profile = result['profile'] as UserProfile;
    expect(profile.id, 7);
    expect(profile.name, 'Maria Pinto');
    expect(profile.username, 'maria');
    expect(profile.biography, testProfile['Biography']);
    expect(profile.isPublic, isTrue);
    expect(profile.isSubscribed, isTrue);
    expect(profile.publicationCount, 32);
    expect(profile.photoCount, 18);
    expect(profile.videoCount, 9);
    expect(profile.avatar, [1, 2, 3]);
    expect(profile.banner, [4, 5, 6]);
    final post = (result['posts'] as List<ProfilePost>).single;
    expect(post.id, 1234567891234567);
    expect(post.likesCount, 12);
    expect(post.isLikedByMe, isTrue);
    expect(post.description, 'Vista da serra');
    expect(post.accountName, 'Maria Pinto');
    expect(post.profilePicture, [4, 5, 6]);
    expect(post.createdOn, DateTime.utc(2014, 12, 31, 23, 59, 59, 938));
    expect(post.attachments.single.decoded.bytes, [1, 2, 3]);
    final comment = post.comments.single;
    expect(comment.name, 'Ana Martins');
    expect(comment.content, 'Que vista incrível!');
    expect(comment.createdOn, DateTime.utc(2015, 1, 1, 12));
  });

  test('só oferece compra individual em posts reservados com preço', () async {
    final service = testProfileService(
      (_) async => jsonResponse({
        'ProfileInfo': {...testProfile, 'IsPublic': false, 'PostPrice': 3.99},
        'PostOutput': [
          for (final (id, available, price) in [
            (1, true, 5.50),
            (2, true, null),
            (3, false, 5.50),
            (4, true, 0),
          ])
            {
              'PostQuery': {
                'Id': id,
                'IsVisible': false,
                'IsAvailableToPurchase': available,
                if (price != null) 'IndividualPrice': price,
              },
            },
        ],
      }),
    );
    addTearDown(service.dispose);
    final result = await service.getProfile(userId: 7, sessionUserId: 42);
    expect(result['success'], isTrue);
    final posts = result['posts'] as List<ProfilePost>;
    expect(posts.map((post) => post.purchasePrice), [5.50, 3.99, null, null]);
  });

  test('PUT envia os dois IDs e os dados editáveis no body', () async {
    final service = testProfileService((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/OnlyFavs/rest/Profile/Update');
      expect(request.url.query, isEmpty);
      expect(request.headers['Content-Type'], contains('application/json'));
      expect(jsonDecode(request.body), {
        'SessionUserId': 7,
        'Id': 7,
        'Name': 'Maria Inês',
        'Username': 'maria.ines',
        'Biography': '',
      });
      return jsonResponse({'Success': true, 'Message': ''});
    });
    addTearDown(service.dispose);
    final result = await service.updateProfile(
      sessionUserId: 7,
      userId: 7,
      name: ' Maria Inês ',
      username: ' @maria.ines ',
      biography: '  ',
    );
    expect(result['success'], isTrue);
  });

  for (final field in ['Avatar', 'Banner']) {
    test('PUT inclui $field e omite a imagem que não mudou', () async {
      final service = testProfileService((request) async {
        expect(request.method, 'PUT');
        expect(request.url.path, '/OnlyFavs/rest/Profile/Update');
        expect(jsonDecode(request.body), {
          'SessionUserId': 7,
          'Id': 7,
          'Name': 'Maria Pinto',
          'Username': 'maria',
          'Biography': '',
          field: 'AQID',
        });
        return jsonResponse({'Success': true});
      });
      addTearDown(service.dispose);
      final image = Uint8List.fromList([1, 2, 3]);
      final result = await service.updateProfile(
        sessionUserId: 7,
        userId: 7,
        name: 'Maria Pinto',
        username: 'maria',
        biography: '',
        avatar: field == 'Avatar' ? image : null,
        banner: field == 'Banner' ? image : null,
      );
      expect(result['success'], isTrue);
    });
  }

  for (final response in [
    {'Success': true},
    {'Success': true, 'Message': null},
    {'Success': true, 'Message': 'Perfil atualizado.'},
  ]) {
    test('PUT usa Success mesmo sem uma Message: $response', () async {
      final service = testProfileService((_) async => jsonResponse(response));
      addTearDown(service.dispose);
      final result = await service.updateProfile(
        sessionUserId: 7,
        userId: 7,
        name: 'Maria',
        username: 'maria',
        biography: '',
      );
      expect(result['success'], isTrue);
    });
  }

  test('PUT apresenta Message quando Success é false com HTTP 200', () async {
    final service = testProfileService(
      (_) async => jsonResponse({
        'Success': false,
        'Message': 'Não foi possível guardar a biografia.',
      }),
    );
    addTearDown(service.dispose);
    final result = await service.updateProfile(
      sessionUserId: 7,
      userId: 7,
      name: 'Maria',
      username: 'maria',
      biography: '',
    );
    expect(result['success'], isFalse);
    expect(result['message'], 'Não foi possível guardar a biografia.');
  });

  test(
    'PUT sem confirmação de Success não é tratado como uma gravação',
    () async {
      final service = testProfileService(
        (_) async => jsonResponse({'Message': ''}),
      );
      addTearDown(service.dispose);
      final result = await service.updateProfile(
        sessionUserId: 7,
        userId: 7,
        name: 'Maria',
        username: 'maria',
        biography: '',
      );
      expect(result['success'], isFalse);
      expect(result['message'], 'Não foi possível guardar as alterações.');
    },
  );

  test('aceita a resposta do GET sem biografia e visibilidade', () async {
    final service = testProfileService((request) async {
      expect(request.url.queryParameters, {'Id': '10', 'SessionUserId': '10'});
      return jsonResponse({
        'ProfileInfo': {
          'Id': 10,
          'Name': 'Utilizador de teste',
          'Username': 'utilizador',
          'PublicationCount': 3,
          'PhotoCount': 2,
          'VideoCount': 1,
        },
      });
    });
    addTearDown(service.dispose);
    final result = await service.getProfile(userId: 10, sessionUserId: 10);
    expect(result['success'], isTrue);
    final profile = result['profile'] as UserProfile;
    expect(profile.id, 10);
    expect(profile.biography, isEmpty);
    expect(profile.isPublic, isFalse);
    expect(profile.isSubscribed, isFalse);
    expect(profile.publicationCount, 3);
    expect(profile.photoCount, 2);
    expect(profile.videoCount, 1);
  });

  test(
    'campos opcionais omitidos ou nulos usam os valores por defeito',
    () async {
      final service = testProfileService(
        (_) async => jsonResponse({
          'ProfileInfo': {
            'Id': 7,
            'Name': 'Utilizador de teste',
            'Username': 'utilizador',
            'Biography': null,
            'IsPublic': null,
            'Avatar': null,
          },
        }),
      );
      addTearDown(service.dispose);
      final result = await service.getProfile(userId: 7, sessionUserId: 7);
      expect(result['success'], isTrue);
      final profile = result['profile'] as UserProfile;
      expect(profile.biography, isEmpty);
      expect(profile.isPublic, isFalse);
      expect(profile.publicationCount, 0);
      expect(profile.photoCount, 0);
      expect(profile.videoCount, 0);
      expect(profile.avatar, isNull);
      expect(profile.banner, isNull);
    },
  );

  test(
    'IDs diferentes impedem editar outro perfil sem enviar um pedido',
    () async {
      var requests = 0;
      final service = testProfileService((_) async {
        requests++;
        return jsonResponse({'ProfileInfo': testProfile});
      });
      addTearDown(service.dispose);
      final result = await service.updateProfile(
        sessionUserId: 7,
        userId: 8,
        name: 'Outro utilizador',
        username: 'outro',
        biography: '',
      );
      expect(result['success'], isFalse);
      expect(result['message'], 'Só podes editar o teu perfil.');
      expect(requests, 0);
    },
  );

  for (final status in [400, 403, 404, 409]) {
    test('mantém a mensagem do servidor em HTTP $status', () async {
      final service = testProfileService(
        (_) async =>
            jsonResponse({'Message': 'Não foi possível guardar.'}, status),
      );
      addTearDown(service.dispose);
      final result = await service.updateProfile(
        sessionUserId: 7,
        userId: 7,
        name: 'Maria',
        username: 'maria',
        biography: '',
      );
      expect(result['success'], isFalse);
      expect(result['message'], 'Não foi possível guardar.');
    });
  }

  test('aceita erro de negócio com HTTP 200', () async {
    final service = testProfileService(
      (_) async => jsonResponse({
        'Success': false,
        'Message': 'Este username já está a ser utilizado.',
      }),
    );
    addTearDown(service.dispose);
    final result = await service.getProfile(userId: 7, sessionUserId: 7);
    expect(result['success'], isFalse);
    expect(result['message'], 'Este username já está a ser utilizado.');
  });

  for (final status in [200, 404]) {
    test('GET lê o erro de APIResponse com HTTP $status', () async {
      final service = testProfileService(
        (_) async => jsonResponse({
          'ProfileInfo': testProfile,
          'PostOutput': [],
          'APIResponse': {'Success': false, 'Message': 'Perfil indisponível.'},
        }, status),
      );
      addTearDown(service.dispose);
      final result = await service.getProfile(userId: 7, sessionUserId: 7);
      expect(result['success'], isFalse);
      expect(result['message'], 'Perfil indisponível.');
    });
  }

  for (final user in [
    null,
    <String, dynamic>{},
    {...testProfile, 'Id': 0},
  ]) {
    test(
      'GET mostra Message quando o servidor não devolve um perfil válido: $user',
      () async {
        final service = testProfileService(
          (_) async => jsonResponse({
            'ProfileInfo': user,
            'Message': 'Utilizador não encontrado.',
          }),
        );
        addTearDown(service.dispose);
        final result = await service.getProfile(userId: 7, sessionUserId: 7);
        expect(result['success'], isFalse);
        expect(result['message'], 'Utilizador não encontrado.');
      },
    );
  }

  test('GET preserva Message de um erro HTTP', () async {
    final service = testProfileService(
      (_) async => jsonResponse({
        'ProfileInfo': null,
        'Message': 'Utilizador não encontrado.',
      }, 404),
    );
    addTearDown(service.dispose);
    final result = await service.getProfile(userId: 7, sessionUserId: 7);
    expect(result['success'], isFalse);
    expect(result['message'], 'Utilizador não encontrado.');
  });

  for (final invalid in [
    <String, dynamic>{},
    {
      'ProfileInfo': {...testProfile, 'Id': 8},
    },
    {
      'ProfileInfo': {...testProfile, 'Biography': 123},
    },
    {
      'ProfileInfo': {...testProfile, 'PublicationCount': -1},
    },
    {
      'ProfileInfo': {...testProfile, 'IsPublic': 'true'},
    },
  ]) {
    test('rejeita resposta de perfil inválida: $invalid', () async {
      final service = testProfileService((_) async => jsonResponse(invalid));
      addTearDown(service.dispose);
      final result = await service.getProfile(userId: 7, sessionUserId: 7);
      expect(result['success'], isFalse);
    });
  }

  test('rede e timeout devolvem mensagens para nova tentativa', () async {
    final service = testProfileService((request) async {
      if (request.method == 'GET') throw http.ClientException('Sem rede');
      throw TimeoutException('Timeout');
    });
    addTearDown(service.dispose);
    expect(
      (await service.getProfile(userId: 7, sessionUserId: 7))['message'],
      contains('ligar ao servidor'),
    );
    final result = await service.updateProfile(
      sessionUserId: 7,
      userId: 7,
      name: 'Maria',
      username: 'maria',
      biography: '',
    );
    expect(result['success'], isFalse);
    expect(result['message'], contains('demorou'));
  });
}
