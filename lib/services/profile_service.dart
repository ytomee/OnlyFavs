import 'dart:convert';
import 'dart:typed_data';

import '../models/profile_post.dart';
import '../models/search_user.dart';
import '../models/user_profile.dart';
import 'api_client.dart';

class ProfileService {
  final ApiClient _apiClient;

  ProfileService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  static Uri shareLink(int userId) =>
      Uri.parse('${ApiClient.siteUrl}/SharedProfile')
          .replace(queryParameters: {'Id': userId.toString()});

  static int? sharedProfileId(String link) {
    final sharedProfile = shareLink(1);
    final uri = Uri.tryParse(link.trim());
    if (uri == null ||
        uri.scheme != sharedProfile.scheme ||
        uri.authority != sharedProfile.authority ||
        uri.path != sharedProfile.path ||
        uri.hasFragment) {
      return null;
    }
    try {
      final parameters = uri.queryParametersAll;
      final ids = parameters['Id'];
      if (parameters.length != 1 || ids == null || ids.length != 1) return null;
      final id = int.tryParse(ids.single, radix: 10);
      return id != null && id > 0 && ids.single == id.toString() ? id : null;
    } on FormatException {
      return null;
    }
  }

  Future<Map<String, dynamic>> getProfile({
    required int userId,
    required int sessionUserId,
  }) async {
    final result = await _apiClient.get(
      '/Profile/Get',
      queryParameters: {'Id': '$userId', 'SessionUserId': '$sessionUserId'},
    );
    return _readProfile(result, userId);
  }

  Future<Map<String, dynamic>> searchProfiles({
    required int sessionUserId,
    required String query,
  }) async {
    final result = await _apiClient.get(
      '/Search/GetUsers',
      queryParameters: {'SessionUserId': '$sessionUserId', 'Query': query},
    );
    if (result['success'] != true) return result;
    final data = result['data'] as Map<String, dynamic>;
    final status = data['APIResponse'];
    if (status is! Map<String, dynamic> || status['Success'] != true) {
      final message = _readMessage(status);
      return {
        'success': false,
        'message': message.isNotEmpty
            ? message
            : 'Não foi possível carregar os utilizadores.',
      };
    }
    try {
      final entries = data['UsersList'] ?? const [];
      if (entries is! List) throw const FormatException();
      final users = <SearchUser>[];
      final usernames = <String>{};
      for (final entry in entries) {
        if (entry is! Map<String, dynamic>) throw const FormatException();
        final user = SearchUser.fromJson(entry);
        if (user.id != sessionUserId &&
            usernames.add(user.username.toLowerCase())) {
          users.add(user);
        }
        if (users.length == 15) break;
      }
      return {'success': true, 'users': users};
    } on FormatException {
      return {
        'success': false,
        'message': 'O servidor devolveu uma lista de utilizadores inválida.',
      };
    }
  }

  Future<Map<String, dynamic>> updateProfile({
    required int sessionUserId,
    required int userId,
    required String name,
    required String username,
    required String biography,
    Uint8List? avatar,
    Uint8List? banner,
  }) => _update(
    endpoint: '/Profile/Update',
    sessionUserId: sessionUserId,
    userId: userId,
    fields: {
      'Name': name.trim(),
      'Username': username.trim().replaceFirst(RegExp(r'^@+'), '').trim(),
      'Biography': biography.trim(),
      if (avatar != null) 'Avatar': base64Encode(avatar),
      if (banner != null) 'Banner': base64Encode(banner),
    },
  );

  Future<Map<String, dynamic>> updateAccess({
    required int sessionUserId,
    required bool isPublic,
    num? monthlyPrice,
    num? defaultPostPrice,
  }) => _update(
    endpoint: '/Profile/UpdateAccess',
    sessionUserId: sessionUserId,
    userId: sessionUserId,
    fields: {
      'IsPublic': isPublic,
      if (!isPublic) ...{
        'MonthlyPrice': monthlyPrice,
        'DefaultPostPrice': defaultPostPrice,
      },
    },
  );

  Future<Map<String, dynamic>> _update({
    required String endpoint,
    required int sessionUserId,
    required int userId,
    required Map<String, dynamic> fields,
  }) async {
    if (sessionUserId != userId) {
      return {'success': false, 'message': 'Só podes editar o teu perfil.'};
    }
    final result = await _apiClient.put(
      endpoint,
      body: {'SessionUserId': sessionUserId, 'Id': userId, ...fields},
    );
    if (result['success'] != true) return result;
    final data = result['data'];
    final message = _readMessage(data);
    if (data is! Map<String, dynamic> || data['Success'] != true) {
      return {
        'success': false,
        'message': message.isNotEmpty
            ? message
            : 'Não foi possível guardar as alterações.',
      };
    }
    return {'success': true};
  }

  Map<String, dynamic> _readProfile(Map<String, dynamic> result, int userId) {
    if (result['success'] != true) return result;
    final data = result['data'];
    final status = data is Map<String, dynamic> ? data['APIResponse'] : null;
    final statusMessage = _readMessage(status);
    final message = statusMessage.isEmpty ? _readMessage(data) : statusMessage;
    if ((data is Map<String, dynamic> && data['Success'] == false) ||
        (status is Map<String, dynamic> && status['Success'] == false)) {
      return {
        'success': false,
        'message': message.isNotEmpty
            ? message
            : 'Não foi possível concluir o pedido.',
      };
    }
    try {
      if (data is! Map<String, dynamic> ||
          data['ProfileInfo'] is! Map<String, dynamic>) {
        throw const FormatException();
      }
      final profile = UserProfile.fromJson(
        data['ProfileInfo'] as Map<String, dynamic>,
      );
      if (profile.id != userId) throw const FormatException();
      return {
        'success': true,
        'profile': profile,
        'posts': ProfilePost.readOutput(
          data['PostOutput'],
          defaultPostPrice: profile.defaultPostPrice,
        ),
      };
    } on FormatException {
      return {
        'success': false,
        'message': message.isNotEmpty
            ? message
            : 'O servidor devolveu dados de perfil inválidos.',
      };
    }
  }

  String _readMessage(dynamic data) =>
      data is Map<String, dynamic> && data['Message'] is String
      ? (data['Message'] as String).trim()
      : '';

  void dispose() => _apiClient.dispose();
}
