import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';

import '../models/profile_post.dart';
import 'api_client.dart';

class PostService {
  static const maxAttachments = 3;

  final ApiClient _apiClient;

  PostService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<({List<ProfilePost> posts, String? error})> getForYouPosts({
    required int sessionUserId,
  }) async {
    final result = await _apiClient.get(
      '/ForYou/Posts',
      queryParameters: {'SessionUserId': '$sessionUserId'},
    );
    if (result['success'] != true) {
      return (posts: const <ProfilePost>[], error: result['message'] as String);
    }

    final data = result['data'] as Map<String, dynamic>;
    final status = data['APIResponse'];
    if (status is! Map<String, dynamic> || status['Success'] != true) {
      return (
        posts: const <ProfilePost>[],
        error:
            readApiMessage(status) ??
            'Não foi possível carregar as publicações.',
      );
    }

    final posts = data['PostList'] ?? const [];
    if (posts is! List) {
      return (
        posts: const <ProfilePost>[],
        error: 'O servidor devolveu uma lista de publicações inválida.',
      );
    }
    return (posts: ProfilePost.readOutput(posts), error: null);
  }

  Future<void> markSeen({
    required int sessionUserId,
    required int postId,
  }) async {
    await _apiClient.post(
      '/Posts/Seen',
      queryParameters: {'SessionUserId': '$sessionUserId', 'PostId': '$postId'},
    );
  }

  Future<Map<String, dynamic>> setLike({
    required int sessionUserId,
    required int postId,
    required bool desiredLike,
    required int likesCount,
    required bool isLikedByMe,
  }) async {
    final result = await _apiClient.put(
      '/Posts/SetLike',
      queryParameters: {
        'SessionUserId': '$sessionUserId',
        'PostId': '$postId',
        'DesiredLike': '$desiredLike',
        'LikesCount': '$likesCount',
        'IsLikedByMe': '$isLikedByMe',
      },
    );
    if (result['success'] != true) return result;

    final data = result['data'] as Map<String, dynamic>;
    final status = data['APIResponse'];
    if (status is! Map<String, dynamic> || status['Success'] != true) {
      return _failure(status, 'Não foi possível atualizar o gosto.');
    }

    final count = data['LikesCount'];
    final liked = data['IsLikedByMe'];
    if (data['PostId'] != postId ||
        count is! int ||
        count < 0 ||
        liked is! bool) {
      return {
        'success': false,
        'message': 'O servidor devolveu uma resposta inválida.',
      };
    }
    return {'success': true, 'likesCount': count, 'isLikedByMe': liked};
  }

  Future<Map<String, dynamic>> addComment({
    required int sessionUserId,
    required int postId,
    required String comment,
  }) async {
    final result = await _apiClient.post(
      '/Posts/Comment',
      queryParameters: {
        'SessionUserId': '$sessionUserId',
        'PostId': '$postId',
        'Comment': comment.trim(),
      },
    );
    if (result['timedOut'] == true) {
      return {
        'success': false,
        'message': 'O servidor demorou a responder. Confirma se o comentário foi publicado antes de voltar a enviar.',
      };
    }
    return _readWriteResult(result, 'Não foi possível publicar o comentário.');
  }

  Future<Map<String, dynamic>> createPost({
    required int sessionUserId,
    required String description,
    required int visibilityId,
    required List<XFile> attachments,
  }) async {
    if (attachments.length > maxAttachments) {
      return {
        'success': false,
        'message': 'Podes adicionar até $maxAttachments anexos.',
      };
    }

    final encodedAttachments = <Map<String, String>>[];
    for (final file in attachments) {
      try {
        final bytes = await file.readAsBytes();
        final mimeType =
            lookupMimeType(file.name, headerBytes: bytes) ?? file.mimeType;
        if (bytes.isEmpty ||
            mimeType == null ||
            !(mimeType.startsWith('image/') || mimeType.startsWith('video/'))) {
          return {
            'success': false,
            'message':
                'O anexo ${file.name} está vazio ou tem um formato inválido.',
          };
        }
        encodedAttachments.add({
          'MimeType': mimeType,
          'ContentBase64': base64Encode(bytes),
        });
      } catch (_) {
        return {
          'success': false,
          'message': 'Não foi possível ler o anexo ${file.name}.',
        };
      }
    }

    final result = await _apiClient.post(
      '/Posts/Create',
      timeout: const Duration(minutes: 2),
      body: {
        'SessionUserId': sessionUserId,
        'Description': description.trim(),
        'VisibilityId': visibilityId,
        // A versão publicada do OutSystems ainda lê este campo.
        'AccessMode': visibilityId,
        'Attachments': encodedAttachments,
      },
    );
    if (result['timedOut'] == true) {
      return {
        'success': false,
        'message': 'O servidor demorou a responder. Confirma se a publicação foi criada antes de voltar a enviar.',
      };
    }
    return _readWriteResult(result, 'Não foi possível criar a publicação.');
  }

  Map<String, dynamic> _readWriteResult(
    Map<String, dynamic> result,
    String fallbackMessage,
  ) {
    if (result['success'] != true) return result;

    final data = result['data'] as Map<String, dynamic>;
    if (data['Success'] == true) return {'success': true};
    return _failure(data, fallbackMessage);
  }

  Map<String, dynamic> _failure(Object? response, String fallbackMessage) => {
    'success': false,
    'message': readApiMessage(response) ?? fallbackMessage,
  };

  void dispose() => _apiClient.dispose();
}
